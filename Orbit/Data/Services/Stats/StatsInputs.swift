import Foundation

/// Входные данные статистики без SwiftData: сервисы 4.1 считают только по ним,
/// а экраны 4.2+ собирают их из моделей (`TaskItem.statsInput` и т. п.).

/// Задача для статистики.
struct StatsTask: Hashable, Sendable {
    var id: UUID = UUID()
    var categoryID: UUID?
    /// День задачи (начало дня).
    var day: Date
    var start: Date
    var end: Date
    var isAllDay: Bool = false
    var status: TaskStatus
    var partialPercent: Int?

    var scoreInput: TaskScoreInput { TaskScoreInput(status: status, partialPercent: partialPercent) }
    /// Балл 0…100 или `nil` для отменённой (§3).
    var score: Double? { DayProgressCalculator.score(of: scoreInput) }
    /// Длительность в минутах; у задачи без времени 0 — в часы категорий она не входит.
    var plannedMinutes: Double {
        guard !isAllDay, status != .cancelled else { return 0 }
        return max(end.timeIntervalSince(start), 0) / 60
    }
}

/// Экранное время за день (§12.4).
struct StatsScreenDay: Hashable, Sendable {
    var day: Date
    var autoMinutes: Int?
    var manualMinutes: Int?
    /// 8 авто-бакетов по 3 часа (00–03 … 21–24); пустой массив или все нули = почасовых данных нет.
    var buckets: [Int] = []

    /// Ручное важнее авто (§4.4).
    var effectiveMinutes: Int? { ScreenTimeReading(autoMinutes: autoMinutes, manualMinutes: manualMinutes).effectiveMinutes }
}

/// Фокус-сессия (§8). Открытая сессия (`end == nil`) длится до «сейчас».
struct StatsFocusSession: Hashable, Sendable {
    var start: Date
    var end: Date?
    var pausedIntervals: [PausedInterval] = []

    /// Минуты фокуса внутри окна `[from, to)` без пауз; `now` закрывает открытую сессию.
    func minutes(from: Date, to: Date, now: Date) -> Double {
        let sessionEnd = min(end ?? now, now)
        let s = max(start, from)
        let e = min(sessionEnd, to)
        guard e > s else { return 0 }
        var seconds = e.timeIntervalSince(s)
        for pause in pausedIntervals {
            let ps = max(pause.start, s)
            let pe = min(pause.end ?? sessionEnd, e)
            if pe > ps { seconds -= pe.timeIntervalSince(ps) }
        }
        return max(seconds, 0) / 60
    }
}

/// Цели из настроек (§11): лимит телефона и цель фокуса в минутах на день, порог стрика в процентах.
struct StatsGoals: Hashable, Sendable {
    var phoneLimitMinutes: Int = 240
    var focusGoalMinutes: Int = 120
    var streakThreshold: Int = 70
}

/// Всё, что нужно расчётам за период.
struct StatsData: Sendable {
    var tasks: [StatsTask] = []
    var screenDays: [StatsScreenDay] = []
    var focusSessions: [StatsFocusSession] = []
    var goals = StatsGoals()
}

/// Метрика переключателя под кольцами (§6.3).
enum StatsMetric: String, CaseIterable, Hashable, Sendable {
    case completion
    case phone
    case focus
}
