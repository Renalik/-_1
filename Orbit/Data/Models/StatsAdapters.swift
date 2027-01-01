import Foundation

/// Модели → входные данные статистики (4.1). Сервисы `Data/Services/Stats` про SwiftData не знают.

extension TaskItem {
    var statsInput: StatsTask {
        StatsTask(id: id, categoryID: categoryID, day: date, start: start, end: end, isAllDay: isAllDay,
                  status: status, partialPercent: partialPercent)
    }
}

extension ScreenTimeDay {
    var statsInput: StatsScreenDay {
        StatsScreenDay(day: date, autoMinutes: autoMinutes, manualMinutes: manualMinutes, buckets: buckets)
    }
}

extension FocusSession {
    var statsInput: StatsFocusSession {
        StatsFocusSession(start: start, end: end, pausedIntervals: pausedIntervals)
    }
}

extension AppSettings {
    var statsGoals: StatsGoals {
        StatsGoals(phoneLimitMinutes: phoneLimitMinutes, focusGoalMinutes: focusGoalMinutes,
                   streakThreshold: streakThreshold)
    }
}
