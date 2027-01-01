import Foundation

/// Уровни тепловой карты §6.6 по трём метрикам: 0 — нет данных, 1…5 — от светлого к тёмному.
/// Сетку рисует уже готовый `HeatmapGrid.make(today:days:levels:)`.
enum StatsHeatmap {
    /// Уровни за дни `days` (начала дней). Будущие дни — 0.
    static func levels(_ metric: StatsMetric, days: [Date], data: StatsData, now: Date,
                       calendar: OrbitCalendar = .current) -> [Date: Int] {
        let today = calendar.startOfDay(now)
        let tasksByDay = Dictionary(grouping: data.tasks) { calendar.startOfDay($0.day) }
        var result: [Date: Int] = [:]
        for raw in days {
            let day = calendar.startOfDay(raw)
            guard day <= today else { result[day] = 0; continue }
            let dayTasks = tasksByDay[day] ?? []
            switch metric {
            case .completion:
                let outcome = DayProgressCalculator.outcome(for: dayTasks.map(\.scoreInput))
                result[day] = DayProgressCalculator.heatmapLevel(for: outcome)
            case .phone:
                let minutes = StatsCalculator.phoneMinutes(data.screenDays, from: day,
                                                           to: calendar.addingDays(1, to: day), calendar: calendar)
                result[day] = phoneLevel(minutes: minutes, limit: data.goals.phoneLimitMinutes)
            case .focus:
                let minutes = StatsCalculator.focusMinutes(data.focusSessions, from: day,
                                                           to: calendar.addingDays(1, to: day), now: now)
                let hasData = !dayTasks.isEmpty || minutes > 0
                result[day] = hasData ? focusLevel(minutes: minutes, goal: data.goals.focusGoalMinutes) : 0
            }
        }
        return result
    }

    /// Телефон: чем меньше, тем лучше и светлее, относительно лимита.
    /// ≤ 25 % лимита → 1, ≤ 50 % → 2, ≤ 75 % → 3, ≤ 100 % → 4, больше лимита → 5; без показаний → 0.
    static func phoneLevel(minutes: Int?, limit: Int) -> Int {
        guard let minutes else { return 0 }
        guard limit > 0 else { return minutes > 0 ? 5 : 1 }
        let fraction = Double(minutes) / Double(limit)
        switch fraction {
        case ...0.25: return 1
        case ...0.5: return 2
        case ...0.75: return 3
        case ...1.0: return 4
        default: return 5
        }
    }

    /// Фокус: чем больше, тем темнее, относительно цели, как у выполнения:
    /// 0 мин → 1, до 25 % → 2, до 50 % → 3, до 75 % → 4, больше → 5.
    static func focusLevel(minutes: Double, goal: Int) -> Int {
        guard minutes >= 1 else { return 1 }
        guard goal > 0 else { return 5 }
        let percent = minutes / Double(goal) * 100
        switch percent {
        case ...25: return 2
        case ...50: return 3
        case ...75: return 4
        default: return 5
        }
    }
}
