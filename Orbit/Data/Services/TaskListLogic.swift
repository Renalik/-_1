import Foundation

// MARK: - Действие над статусом (§4.5)

/// Что пользователь сделал с задачей в списке дня: чекбокс, контекстное меню, свайп.
enum TaskStatusAction: Hashable, Sendable {
    /// «Выполнено» (тап по пустому чекбоксу, свайп вправо).
    case done
    /// «Частично…» — процент из листа со слайдером (5–95, шаг 5).
    case partial(Int)
    /// «Не выполнено» (свайп влево).
    case missed
    /// «Сбросить» — обратно в `pending`.
    case reset
}

/// Новый статус задачи после действия: статус, процент частичного и время выполнения.
struct TaskStatusChange: Hashable, Sendable {
    var status: TaskStatus
    var partialPercent: Int?
    var completedAt: Date?

    /// Применить действие. Процент частичного зажимается в 5–95 с шагом 5;
    /// `completedAt` ставится для «Выполнено» и «Частично» (время отметки), иначе сбрасывается.
    static func applying(_ action: TaskStatusAction, at now: Date) -> TaskStatusChange {
        switch action {
        case .done:
            TaskStatusChange(status: .done, partialPercent: nil, completedAt: now)
        case .partial(let percent):
            TaskStatusChange(status: .partial, partialPercent: PartialPercent.clamp(percent), completedAt: now)
        case .missed:
            TaskStatusChange(status: .missed, partialPercent: nil, completedAt: nil)
        case .reset:
            TaskStatusChange(status: .pending, partialPercent: nil, completedAt: nil)
        }
    }

    /// Действие тапа по чекбоксу: пустой → «Выполнено», любой отмеченный → «Сбросить».
    static func checkboxAction(for status: TaskStatus) -> TaskStatusAction {
        status == .pending ? .done : .reset
    }
}

// MARK: - Порядок списка (§4.5, §5.4)

/// Строка списка для сортировки — без SwiftData.
struct TaskListEntry: Hashable, Sendable {
    var id: UUID
    var start: Date
    var end: Date
    var isAllDay: Bool
    var status: TaskStatus
    var title: String
}

/// Раскладка списка задач дня: «весь день» отдельно сверху, затем по времени;
/// выполненные и отменённые уезжают вниз (в своём разделе тоже по времени).
struct TaskListLayout: Hashable, Sendable {
    var allDay: [UUID]
    var timed: [UUID]

    var isEmpty: Bool { allDay.isEmpty && timed.isEmpty }

    /// Закрытые статусы, которые уезжают вниз (§4.5). Пропущенные остаются на своём времени.
    static func isSettled(_ status: TaskStatus) -> Bool {
        status == .done || status == .cancelled
    }

    /// `holding` — задачи, которые только что отметили: 0.4 с они стоят на месте
    /// (видно галочку и зачёркивание), потом уезжают.
    static func make(_ entries: [TaskListEntry], holding: Set<UUID> = []) -> TaskListLayout {
        func settled(_ entry: TaskListEntry) -> Bool {
            isSettled(entry.status) && !holding.contains(entry.id)
        }
        func ordered(_ list: [TaskListEntry]) -> [UUID] {
            list.sorted { a, b in
                let sa = settled(a), sb = settled(b)
                if sa != sb { return !sa }
                if a.start != b.start { return a.start < b.start }
                if a.end != b.end { return a.end < b.end }
                if a.title != b.title { return a.title.localizedStandardCompare(b.title) == .orderedAscending }
                return a.id.uuidString < b.id.uuidString
            }
            .map(\.id)
        }
        return TaskListLayout(allDay: ordered(entries.filter(\.isAllDay)),
                              timed: ordered(entries.filter { !$0.isAllDay }))
    }
}

// MARK: - Время задачи (§4.5)

/// Текст времени строки: `14:00–15:30` или в 12-часовом формате `2:00–3:30 PM`
/// (AM/PM один раз, если у начала и конца он общий: `11:30 AM–12:30 PM`).
enum TaskTimeText {

    static func range(start: Date, end: Date, use24Hour: Bool,
                      calendar: OrbitCalendar = .current) -> String {
        let (sh, sm) = hourMinute(start, calendar: calendar)
        let (eh, em) = hourMinute(end, calendar: calendar, isEnd: true, start: start)
        if use24Hour {
            return "\(twoDigits(sh)):\(twoDigits(sm))\u{2013}\(twoDigits(eh)):\(twoDigits(em))"
        }
        let startMeridiem = meridiem(sh), endMeridiem = meridiem(eh)
        let startText = "\(hour12(sh)):\(twoDigits(sm))"
        let endText = "\(hour12(eh)):\(twoDigits(em)) \(endMeridiem)"
        return startMeridiem == endMeridiem
            ? "\(startText)\u{2013}\(endText)"
            : "\(startText) \(startMeridiem)\u{2013}\(endText)"
    }

    /// Часы и минуты. Конец ровно в полночь следующего дня показывается как 24:00 (12:00 AM).
    static func hourMinute(_ date: Date, calendar: OrbitCalendar, isEnd: Bool = false,
                           start: Date? = nil) -> (Int, Int) {
        let minute = calendar.minuteOfDay(date)
        if isEnd, minute == 0, let start, date > start, !calendar.isSameDay(date, start) {
            return (24, 0)
        }
        return (minute / 60, minute % 60)
    }

    static func hour12(_ hour: Int) -> Int {
        let h = hour % 12
        return h == 0 ? 12 : h
    }

    static func meridiem(_ hour: Int) -> String {
        (hour % 24) < 12 ? "AM" : "PM"
    }

    private static func twoDigits(_ value: Int) -> String {
        value < 10 ? "0\(value)" : "\(value)"
    }
}

// MARK: - Стрик «с учётом сегодня» (§9)

/// Стрик в шапке пересчитывается сразу при отметке: если сегодняшний процент уже дотянул до порога,
/// сегодня засчитывается заранее (в базу засчитанный день пишется только после полуночи, `DayMaintenance`).
struct StreakPreview: Hashable, Sendable {
    var count: Int
    /// Сегодня уже засчитан (процент ≥ порога).
    var countsToday: Bool
    var isBroken: Bool

    static func make(state: StreakSnapshot, todayOutcome: DayOutcome, now: Date,
                     engine: StreakEngine) -> StreakPreview {
        let today = engine.calendar.startOfDay(now)
        let counted = engine.isCounted(todayOutcome) == true
        // Сегодня уже обработан (так бывает только после перевода часов) — показываем как есть.
        if let last = state.lastCountedDate, engine.calendar.startOfDay(last) >= today {
            return StreakPreview(count: state.current, countsToday: counted, isBroken: state.isBroken)
        }
        guard counted else {
            return StreakPreview(count: state.current, countsToday: false, isBroken: state.isBroken)
        }
        let projected = engine.evaluate(state, day: today, outcome: todayOutcome)
        return StreakPreview(count: projected.current, countsToday: true, isBroken: projected.isBroken)
    }

    /// Сегодня только что засчитался — повод для хаптики `success` и звука `streakUp`.
    static func didLevelUp(from old: StreakPreview?, to new: StreakPreview) -> Bool {
        guard let old else { return false }
        return !old.countsToday && new.countsToday && new.count > old.count
    }
}

// MARK: - Догоняющий подсчёт стрика после полуночи (§9)

extension StreakEngine {

    /// Прошедшие дни, которые ещё не обработаны стриком: после `lastCountedDate`
    /// (или с первого дня с задачами) по вчерашний включительно. Не больше `limit` последних дней.
    func daysToEvaluate(lastCounted: Date?, firstTaskDay: Date?, now: Date, limit: Int = 366) -> [Date] {
        let today = calendar.startOfDay(now)
        let first: Date
        if let lastCounted {
            first = calendar.addingDays(1, to: calendar.startOfDay(lastCounted))
        } else if let firstTaskDay {
            first = calendar.startOfDay(firstTaskDay)
        } else {
            return []
        }
        let count = calendar.daysBetween(first, today)
        guard count > 0 else { return [] }
        let skip = max(count - limit, 0)
        return (skip..<count).map { calendar.addingDays($0, to: first) }
    }
}
