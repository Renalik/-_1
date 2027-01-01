import Foundation

// Пересечения задач и поиск свободного окна (§5.5). Чистые типы: минуты от полуночи, без SwiftData.

/// Отрезок дня в минутах от полуночи, `[start, end)`; 1440 — полночь следующего дня.
struct MinuteSpan: Hashable, Sendable {
    var start: Int
    var end: Int

    init(start: Int, end: Int) {
        self.start = start
        self.end = max(start, end)
    }

    var duration: Int { end - start }
    var isEmpty: Bool { end <= start }

    /// Пересекаются, если делят хоть одну минуту: 14:00–15:00 и 15:00–16:00 не пересекаются.
    func overlaps(_ other: MinuteSpan) -> Bool {
        start < other.end && other.start < end && !isEmpty && !other.isEmpty
    }

    func moved(to newStart: Int) -> MinuteSpan {
        MinuteSpan(start: newStart, end: newStart + duration)
    }
}

/// Задача, которая занимает время, глазами проверки пересечений.
struct BusyTask: Hashable, Sendable, Identifiable {
    var id: UUID
    var title: String
    var span: MinuteSpan
    var isAllDay: Bool = false
    var status: TaskStatus = .pending
    /// Можно ли переставить задачу в другое окно этого дня. Хвост задачи прошлого дня (через полночь)
    /// и задачи шаблона с другими днями переносом «на окно этого дня» не двигаются (3.4).
    var isMovable: Bool = true

    /// Занимает ли время: задачи «весь день», отменённые и уже закрытые не мешают.
    var blocksTime: Bool {
        !isAllDay && !span.isEmpty && (status == .pending || status == .partial)
    }

    /// Часть задачи [start, end), попадающая в день `dayStart`, в минутах дня (0…1440), или `nil`, если не попадает.
    /// Задача через полночь занимает хвост своего дня и начало следующего.
    static func clippedSpan(start: Date, end: Date, dayStart: Date, calendar: OrbitCalendar) -> MinuteSpan? {
        let nextDay = calendar.addingDays(1, to: dayStart)
        guard end > dayStart, start < nextDay, end > start else { return nil }
        let from = start <= dayStart ? 0 : calendar.minuteOfDay(start)
        let to = end >= nextDay ? 24 * 60 : calendar.minuteOfDay(end)
        guard to > from else { return nil }
        return MinuteSpan(start: from, end: to)
    }
}

/// Поиск пересечений новой задачи с задачами дня.
enum TaskConflictDetector {
    /// Задачи, с которыми пересекается `span`, по времени начала. `excluding` — сама задача при переносе.
    static func conflicts(for span: MinuteSpan, in tasks: [BusyTask], excluding: UUID? = nil) -> [BusyTask] {
        tasks
            .filter { $0.id != excluding && $0.blocksTime && $0.span.overlaps(span) }
            .sorted { ($0.span.start, $0.span.end, $0.title) < ($1.span.start, $1.span.end, $1.title) }
    }
}

// MARK: - Свободное окно

/// Свободное окно, предложенное вместо занятого времени.
struct FreeSlot: Hashable, Sendable, Identifiable {
    var span: MinuteSpan
    /// Процент выполнения в это время дня по истории (для объяснения «обычно 85 %»), если истории хватает.
    var usualPercent: Int?
    /// Почему предложено это окно (объяснение под временем в «Спросить ИИ»).
    var reason: SlotReason = .nearest

    var id: Int { span.start * 10_000 + span.end }
}

/// Объяснение предложенного окна (3.4). Настоящий ИИ на 5.9 вернёт свой текст — `.text`.
enum SlotReason: Hashable, Sendable {
    /// «Обычно в это время ты выполняешь N %».
    case usualPercent(Int)
    /// «Ближайшее свободное окно».
    case nearest
    /// «На N минут раньше задуманного».
    case earlier(minutes: Int)
    /// «На N минут позже задуманного».
    case later(minutes: Int)
    /// Готовый текст от внешнего советчика.
    case text(String)

    /// Объяснение для окна: хорошая история важнее, потом — первое (ближайшее) окно, потом — сдвиг.
    static func make(slot: MinuteSpan, preferredStart: Int, usualPercent: Int?, isFirst: Bool,
                     goodPercent: Int = TaskConflictTokens.goodHistoryPercent) -> SlotReason {
        if let usualPercent, usualPercent >= goodPercent { return .usualPercent(usualPercent) }
        if isFirst { return .nearest }
        let shift = slot.start - preferredStart
        return shift < 0 ? .earlier(minutes: -shift) : .later(minutes: shift)
    }
}

/// Что нужно, чтобы найти окно.
struct FreeSlotRequest: Hashable, Sendable {
    /// Длительность окна в минутах.
    var duration: Int
    /// Желаемое начало: окно ищется ближайшее к нему, при равенстве — позже.
    var preferredStart: Int
    /// Занятое время дня (без самой переносимой задачи).
    var busy: [MinuteSpan]
    /// Где искать: для сегодня — от «сейчас», иначе весь день.
    var window: MinuteSpan
    /// Шаг сетки начала окна, минуты.
    var step: Int = TaskConflictTokens.slotStep
    /// Сколько окон вернуть.
    var limit: Int = 1
}

/// Ближайшие свободные окна той же длительности (§5.5 «Перенести на ближайшее свободное окно»).
enum FreeSlotFinder {
    /// Свободные промежутки окна поиска после вычета занятого.
    static func gaps(busy: [MinuteSpan], within window: MinuteSpan) -> [MinuteSpan] {
        guard !window.isEmpty else { return [] }
        let sorted = busy
            .map { MinuteSpan(start: max($0.start, window.start), end: min($0.end, window.end)) }
            .filter { !$0.isEmpty }
            .sorted { ($0.start, $0.end) < ($1.start, $1.end) }
        var result: [MinuteSpan] = []
        var cursor = window.start
        for span in sorted {
            if span.start > cursor { result.append(MinuteSpan(start: cursor, end: span.start)) }
            cursor = max(cursor, span.end)
        }
        if cursor < window.end { result.append(MinuteSpan(start: cursor, end: window.end)) }
        return result
    }

    /// Ближайшие к желаемому началу окна: по одному на свободный промежуток, начало — на сетке `step`.
    /// При равном расстоянии раньше идёт более позднее окно (переносить вперёд привычнее).
    static func slots(for request: FreeSlotRequest) -> [MinuteSpan] {
        let duration = request.duration
        guard duration > 0, request.limit > 0 else { return [] }
        let step = max(1, request.step)
        var candidates: [MinuteSpan] = []
        for gap in gaps(busy: request.busy, within: request.window) where gap.duration >= duration {
            let latest = gap.end - duration
            let first = roundUp(gap.start, to: step)
            guard first <= latest else { continue }
            let clamped = min(max(request.preferredStart, first), latest)
            // Ближайшая точка сетки к желаемому началу внутри промежутка.
            let down = first + ((clamped - first) / step) * step
            let up = down + step
            var start = down
            if up <= latest, abs(up - request.preferredStart) <= abs(down - request.preferredStart) { start = up }
            candidates.append(MinuteSpan(start: start, end: start + duration))
        }
        return Array(candidates
            .sorted { lhs, rhs in
                let dl = abs(lhs.start - request.preferredStart), dr = abs(rhs.start - request.preferredStart)
                return dl != dr ? dl < dr : lhs.start > rhs.start
            }
            .prefix(request.limit))
    }

    /// Одно ближайшее окно или `nil`, если в окне поиска места нет.
    static func nearest(for request: FreeSlotRequest) -> MinuteSpan? {
        var single = request
        single.limit = 1
        return slots(for: single).first
    }

    static func roundUp(_ minute: Int, to step: Int) -> Int {
        guard step > 1 else { return minute }
        let remainder = ((minute % step) + step) % step
        return remainder == 0 ? minute : minute + (step - remainder)
    }

    /// Окно поиска: весь день, а для сегодняшнего дня — от текущей минуты (по сетке).
    static func searchWindow(isToday: Bool, nowMinute: Int, step: Int = TaskConflictTokens.slotStep) -> MinuteSpan {
        let dayEnd = 24 * 60
        guard isToday else { return MinuteSpan(start: 0, end: dayEnd) }
        return MinuteSpan(start: min(roundUp(max(0, nowMinute), to: step), dayEnd), end: dayEnd)
    }
}

// MARK: - «Спросить ИИ»

/// Прошлая задача для статистики «в это время ты обычно выполняешь N %».
struct HistoryTask: Hashable, Sendable {
    var startMinute: Int
    var score: TaskScoreInput
}

/// Кто предлагает окна по «Спросить ИИ». Настоящий ИИ подключается на 5.9; до тех пор — алгоритм.
protocol ConflictSlotAdvisor: Sendable {
    func suggestions(for request: FreeSlotRequest, history: [HistoryTask]) async -> [FreeSlot]
}

/// Алгоритм вместо ИИ: 1–3 ближайших окна, лучшие по истории выполнения в это время дня — выше.
struct AlgorithmicSlotAdvisor: ConflictSlotAdvisor {
    func suggestions(for request: FreeSlotRequest, history: [HistoryTask]) async -> [FreeSlot] {
        Self.suggest(for: request, history: history)
    }

    static func suggest(for request: FreeSlotRequest, history: [HistoryTask]) -> [FreeSlot] {
        var wide = request
        wide.limit = max(request.limit, TaskConflictTokens.advisorCandidates)
        let candidates = FreeSlotFinder.slots(for: wide)
        let scored = candidates.enumerated().map { index, span in
            (index: index, slot: FreeSlot(span: span, usualPercent: usualPercent(at: span.start, history: history)))
        }
        // Окна с хорошей историей (≥ порога) — вперёд, внутри — по близости к желаемому времени.
        let threshold = TaskConflictTokens.goodHistoryPercent
        let picked = scored
            .sorted { lhs, rhs in
                let gl = (lhs.slot.usualPercent ?? 0) >= threshold, gr = (rhs.slot.usualPercent ?? 0) >= threshold
                return gl != gr ? gl : lhs.index < rhs.index
            }
            .prefix(max(1, min(request.limit, TaskConflictTokens.advisorMaxSlots)))
        return picked.map { item in
            var slot = item.slot
            slot.reason = SlotReason.make(slot: slot.span, preferredStart: request.preferredStart,
                                          usualPercent: slot.usualPercent, isFirst: item.index == 0,
                                          goodPercent: threshold)
            return slot
        }
    }

    /// Средний процент выполнения задач, начинавшихся в пределах ±`radius` минут от `minute`.
    /// `nil`, если таких задач меньше `minSamples` (объяснение тогда не показывается).
    static func usualPercent(at minute: Int, history: [HistoryTask],
                             radius: Int = TaskConflictTokens.historyRadius,
                             minSamples: Int = TaskConflictTokens.historyMinSamples) -> Int? {
        let near = history
            .filter { abs($0.startMinute - minute) <= radius }
            .map(\.score)
        guard near.count >= minSamples, let percent = DayProgressCalculator.percent(for: near) else { return nil }
        return Int(percent.rounded())
    }
}
