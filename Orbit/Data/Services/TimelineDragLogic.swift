import CoreGraphics
import Foundation

// Логика жестов на шкале дня (§5.1, подэтап 3.2): привязка к сетке, перенос, растяжение,
// создание протяжкой, автопрокрутка у краёв и попадание пальца в блок. Без SwiftUI, чтобы тестировать.

/// Привязка минут к сетке шкалы.
enum TimelineSnap {
    /// Ближайшая минута, кратная `step`; половина шага округляется вверх (9:02:30 → 9:05).
    static func snap(_ minute: Double, step: Int = ScheduleTokens.snapStep) -> Int {
        guard step > 0 else { return Int(minute.rounded()) }
        return Int((minute / Double(step)).rounded(.toNearestOrAwayFromZero)) * step
    }
}

/// Что делает палец на шкале.
enum TimelineDragKind: Hashable, Sendable {
    /// Протяжка по пустому месту: окно новой задачи.
    case create
    /// Перенос задачи целиком, длительность не меняется.
    case move(id: UUID)
    /// Нижний край: меняется только конец.
    case resize(id: UUID)

    var taskID: UUID? {
        switch self {
        case .create: nil
        case .move(let id), .resize(let id): id
        }
    }
}

/// Состояние одного жеста: откуда начали и какое окно сейчас (уже с привязкой).
struct TimelineDrag: Hashable, Sendable {
    var kind: TimelineDragKind
    /// Окно задачи до жеста; у `.create` пустое в точке касания.
    var original: MinuteSpan
    /// Минута под пальцем в начале жеста, без привязки.
    var anchorMinute: Double
    /// Окно, которое сейчас показывает шкала.
    var span: MinuteSpan
    var step: Int
    var minDuration: Int
    var defaultDuration: Int

    static func begin(_ kind: TimelineDragKind, original: MinuteSpan? = nil, at minute: Double,
                      step: Int = ScheduleTokens.snapStep,
                      minDuration: Int = NewTaskTokens.minDuration,
                      defaultDuration: Int = NewTaskTokens.defaultDuration) -> TimelineDrag {
        let start: MinuteSpan
        if let original {
            start = original
        } else {
            let point = min(max(TimelineSnap.snap(minute, step: step), 0), dayMinutes)
            start = MinuteSpan(start: point, end: point)
        }
        var drag = TimelineDrag(kind: kind, original: start, anchorMinute: minute, span: start,
                                step: step, minDuration: minDuration, defaultDuration: defaultDuration)
        if kind == .create { drag.span = drag.span(at: minute) }
        return drag
    }

    /// Сдвигает палец на `minute`. Возвращает `true`, если окно сменилось: это шаг сетки, на нём щелчок.
    @discardableResult
    mutating func update(to minute: Double) -> Bool {
        let next = span(at: minute)
        guard next != span else { return false }
        span = next
        return true
    }

    /// Окно для пальца на минуте `minute`.
    func span(at minute: Double) -> MinuteSpan {
        let delta = minute - anchorMinute
        let shortest = max(minDuration, step, 1)
        switch kind {
        case .move:
            let duration = original.duration
            let start = TimelineSnap.snap(Double(original.start) + delta, step: step)
            let clamped = min(max(start, 0), max(Self.dayMinutes - duration, 0))
            return MinuteSpan(start: clamped, end: clamped + duration)
        case .resize:
            let end = TimelineSnap.snap(Double(original.end) + delta, step: step)
            let lower = min(original.start + shortest, Self.dayMinutes)
            return MinuteSpan(start: original.start, end: min(max(end, lower), Self.dayMinutes))
        case .create:
            return Self.createSpan(anchor: original.start,
                                   current: TimelineSnap.snap(minute, step: step),
                                   shortest: shortest, defaultDuration: defaultDuration)
        }
    }

    /// Жест что-то поменял (для `.create` — всегда: лист откроется и без протяжки).
    var hasChanges: Bool { kind == .create || span != original }

    static let dayMinutes = 24 * 60

    /// Без протяжки — длительность по умолчанию от точки касания; с протяжкой — между касанием и пальцем
    /// в любую сторону, не короче `shortest`. Всё внутри дня.
    static func createSpan(anchor: Int, current: Int, shortest: Int, defaultDuration: Int) -> MinuteSpan {
        let anchor = min(max(anchor, 0), dayMinutes)
        let current = min(max(current, 0), dayMinutes)
        if current == anchor {
            let duration = min(max(defaultDuration, shortest), dayMinutes)
            let start = min(anchor, dayMinutes - duration)
            return MinuteSpan(start: start, end: start + duration)
        }
        var start = min(anchor, current)
        var end = max(anchor, current)
        if end - start < shortest {
            if current > anchor {
                end = min(start + shortest, dayMinutes)
                start = end - shortest
            } else {
                start = max(end - shortest, 0)
                end = start + shortest
            }
        }
        return MinuteSpan(start: start, end: end)
    }

    /// Даты начала и конца окна на дне `day`; конец 24:00 — полночь следующего дня.
    static func dates(for span: MinuteSpan, on day: Date, calendar: OrbitCalendar) -> (start: Date, end: Date) {
        (calendar.date(on: day, minute: span.start), calendar.date(on: day, minute: span.end))
    }

    /// Окно, сдвинутое на `minutes` целиком (для VoiceOver: «раньше / позже на 15 минут»), внутри дня.
    static func shifted(_ span: MinuteSpan, by minutes: Int) -> MinuteSpan {
        let duration = span.duration
        let start = min(max(span.start + minutes, 0), max(dayMinutes - duration, 0))
        return MinuteSpan(start: start, end: start + duration)
    }
}

/// Автопрокрутка, пока палец с блоком стоит у верхнего или нижнего края видимой части.
enum TimelineEdgeScroll {
    /// Скорость в точках в секунду: минус — вверх. Растёт линейно от границы зоны до края.
    /// `visibleTop` / `visibleBottom` и `fingerY` — в координатах содержимого.
    static func velocity(fingerY: CGFloat, visibleTop: CGFloat, visibleBottom: CGFloat,
                         zone: CGFloat = ScheduleTokens.edgeScrollZone,
                         maxSpeed: CGFloat = ScheduleTokens.edgeScrollMaxSpeed) -> CGFloat {
        let height = visibleBottom - visibleTop
        guard height > 0, zone > 0, maxSpeed > 0 else { return 0 }
        let zone = min(zone, height / 3)
        let top = visibleTop + zone - fingerY
        if top > 0 { return -maxSpeed * min(top / zone, 1) }
        let bottom = fingerY - (visibleBottom - zone)
        if bottom > 0 { return maxSpeed * min(bottom / zone, 1) }
        return 0
    }
}

/// Блок на шкале в координатах содержимого: по нему решаем, куда попал палец.
struct TimelinePlacedBlock: Hashable, Sendable {
    var id: UUID
    var frame: CGRect
    /// Задачи, выходящие за границы дня, не двигаем: на шкале видна только их часть.
    var isMovable: Bool
}

/// Куда попал палец в начале долгого нажатия.
enum TimelineHit: Hashable, Sendable {
    case empty
    case block(UUID)
    case resizeHandle(UUID)
    /// Блок, который двигать нельзя: жест не начинается.
    case locked(UUID)

    /// Нижняя зона растяжения — не больше трети блока, чтобы у низких блоков оставалось место для переноса.
    static func at(_ point: CGPoint, in blocks: [TimelinePlacedBlock],
                   handleZone: CGFloat = ScheduleTokens.resizeHandleZone) -> TimelineHit {
        guard let block = blocks.last(where: { $0.frame.contains(point) }) else { return .empty }
        guard block.isMovable else { return .locked(block.id) }
        let zone = min(handleZone, block.frame.height / 3)
        return point.y >= block.frame.maxY - zone ? .resizeHandle(block.id) : .block(block.id)
    }
}
