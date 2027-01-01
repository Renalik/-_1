import CoreGraphics
import Foundation

// MARK: - Шкала (§5.1)

/// Вертикальная шкала дня 00:00–24:00: минуты ↔ точки, масштаб, прокрутка.
/// Координата `y` отсчитывается от верха содержимого, включая отступ `inset` над 00:00.
struct TimelineScale: Hashable, Sendable {
    static let minutesPerDay = 24 * 60

    let hourHeight: CGFloat
    let inset: CGFloat

    init(hourHeight: CGFloat = ScheduleTokens.hourHeight, inset: CGFloat = ScheduleTokens.timelineInset) {
        self.hourHeight = Self.clamped(hourHeight)
        self.inset = inset
    }

    /// Масштаб щипком держится в пределах 40–120 pt на час.
    static func clamped(_ hourHeight: CGFloat) -> CGFloat {
        let range = ScheduleTokens.hourHeightRange
        return min(max(hourHeight, range.lowerBound), range.upperBound)
    }

    /// Высота содержимого: сутки плюс отступы сверху и снизу.
    var contentHeight: CGFloat { hourHeight * 24 + inset * 2 }

    func y(forMinute minute: Double) -> CGFloat {
        inset + CGFloat(minute) / 60 * hourHeight
    }

    func minute(forY y: CGFloat) -> Double {
        let minute = Double((y - inset) / hourHeight * 60)
        return min(max(minute, 0), Double(Self.minutesPerDay))
    }

    /// Сколько минут занимает высота `height` — для минимальной высоты блока.
    func minutes(forHeight height: CGFloat) -> Int {
        Int((height / hourHeight * 60).rounded(.up))
    }

    /// Смещение прокрутки, при котором минута стоит на `anchor` высоты окна (0 — верх).
    func scrollOffset(toShow minute: Double, viewportHeight: CGFloat,
                      anchor: CGFloat = ScheduleTokens.autoscrollAnchor) -> CGFloat {
        clampedOffset(y(forMinute: minute) - viewportHeight * anchor, viewportHeight: viewportHeight)
    }

    /// Смещение при щипке: минута под пальцами остаётся на той же высоте окна `viewportY`.
    func scrollOffset(keeping minute: Double, atViewportY viewportY: CGFloat, viewportHeight: CGFloat) -> CGFloat {
        clampedOffset(y(forMinute: minute) - viewportY, viewportHeight: viewportHeight)
    }

    func clampedOffset(_ offset: CGFloat, viewportHeight: CGFloat) -> CGFloat {
        min(max(offset, 0), max(0, contentHeight - viewportHeight))
    }

    /// Подпись часа: `00:00`…`24:00` или `12 AM`…`11 PM`, `12 AM`.
    static func hourLabel(_ hour: Int, use24Hour: Bool) -> String {
        if use24Hour { return hour < 10 ? "0\(hour):00" : "\(hour):00" }
        return "\(TaskTimeText.hour12(hour)) \(TaskTimeText.meridiem(hour))"
    }
}

// MARK: - Отрезок задачи на шкале

/// Минуты задачи внутри дня; конец 24:00 — полночь следующего дня.
struct TimelineSpan: Hashable, Sendable {
    let startMinute: Int
    let endMinute: Int

    var duration: Int { endMinute - startMinute }

    /// `nil`, если задача не задевает день.
    static func make(start: Date, end: Date, day: Date, calendar: OrbitCalendar = .current) -> TimelineSpan? {
        let dayStart = calendar.startOfDay(day)
        let dayEnd = calendar.addingDays(1, to: dayStart)
        guard start < dayEnd, end >= dayStart, !(end == dayStart && start < end) else { return nil }
        let startMinute = start <= dayStart ? 0 : calendar.minuteOfDay(start)
        let endMinute = end >= dayEnd ? TimelineScale.minutesPerDay : calendar.minuteOfDay(end)
        return TimelineSpan(startMinute: startMinute, endMinute: max(startMinute, endMinute))
    }

    /// Задача целиком внутри дня: начинается не раньше его полуночи и кончается не позже следующей (3.2).
    static func isInside(start: Date, end: Date, day: Date, calendar: OrbitCalendar = .current) -> Bool {
        let dayStart = calendar.startOfDay(day)
        let dayEnd = calendar.addingDays(1, to: dayStart)
        return start >= dayStart && end <= dayEnd && start <= end
    }

    /// То же окно в виде `MinuteSpan` — им считают пересечения и свободные окна.
    var minuteSpan: MinuteSpan { MinuteSpan(start: startMinute, end: endMinute) }
}

// MARK: - Раскладка пересечений

/// Место блока на шкале: колонка, сколько колонок он занимает вправо, сколько колонок в группе.
struct TimelineSlot: Hashable, Sendable {
    let column: Int
    let span: Int
    let columnCount: Int

    /// Левая граница и ширина в долях ширины шкалы.
    var fraction: (x: CGFloat, width: CGFloat) {
        let unit = 1 / CGFloat(max(columnCount, 1))
        return (CGFloat(column) * unit, CGFloat(span) * unit)
    }
}

/// Пересекающиеся задачи встают рядом, а не друг на друга (§5.1).
/// Группа — задачи, связанные пересечениями; внутри группы каждая занимает первую свободную колонку,
/// потом растягивается вправо, пока соседние колонки свободны. Пересечение считается по видимой
/// высоте блока: короткая задача тянется до `minimumMinutes`, чтобы влезла строка текста.
enum TimelineLayout {
    struct Item: Hashable, Sendable {
        let id: UUID
        let span: TimelineSpan
    }

    static func slots(for items: [Item], minimumMinutes: Int = 0) -> [UUID: TimelineSlot] {
        struct Placed { let id: UUID; let start: Int; let end: Int; let column: Int }

        let sorted = items.map { item in
            (id: item.id, start: item.span.startMinute,
             end: max(item.span.endMinute, item.span.startMinute + max(minimumMinutes, 1)))
        }.sorted {
            if $0.start != $1.start { return $0.start < $1.start }
            if $0.end != $1.end { return $0.end > $1.end }
            return $0.id.uuidString < $1.id.uuidString
        }

        var result: [UUID: TimelineSlot] = [:]
        var group: [Placed] = []
        var columnEnds: [Int] = []
        var groupEnd = Int.min

        func flush() {
            let count = columnEnds.count
            for placed in group {
                var span = 1
                for column in (placed.column + 1)..<max(count, placed.column + 1) {
                    let blocked = group.contains { $0.column == column && $0.start < placed.end && placed.start < $0.end }
                    if blocked { break }
                    span += 1
                }
                result[placed.id] = TimelineSlot(column: placed.column, span: span, columnCount: count)
            }
            group.removeAll()
            columnEnds.removeAll()
        }

        for item in sorted {
            if item.start >= groupEnd { flush() }
            let column = columnEnds.firstIndex { $0 <= item.start } ?? columnEnds.count
            if column == columnEnds.count { columnEnds.append(item.end) } else { columnEnds[column] = item.end }
            group.append(Placed(id: item.id, start: item.start, end: item.end, column: column))
            groupEnd = group.count == 1 ? item.end : max(groupEnd, item.end)
        }
        flush()
        return result
    }
}

// MARK: - Автоскролл

/// Куда прокрутить шкалу при открытии дня: сегодня — к «сейчас»,
/// другой день — к первой задаче со временем, без задач — к 08:00.
enum TimelineAutoscroll {
    static func minute(day: Date, now: Date, firstStartMinute: Int?, calendar: OrbitCalendar = .current) -> Int {
        if calendar.isSameDay(day, now) { return calendar.minuteOfDay(now) }
        return firstStartMinute ?? ScheduleTokens.defaultScrollMinute
    }
}
