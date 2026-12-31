import Foundation

/// Итог дня для блока «Статистика» на главной (§4.3): «Выполнено 5 из 8 · 62%» и доля для микро-полоски.
/// Проценты — по правилам §3 (`DayProgressCalculator`): частичные дают свой процент, но в «выполнено» не входят.
struct DaySummary: Equatable, Sendable {
    var done: Int
    var total: Int
    /// Процент дня 0…100 или `nil`, если задач нет.
    var percent: Int?

    init(done: Int, total: Int, percent: Int?) {
        self.done = done
        self.total = total
        self.percent = percent
    }

    init(tasks: [TaskScoreInput]) {
        let counts = DayProgressCalculator.counts(for: tasks)
        self.init(done: counts.done, total: counts.total,
                  percent: DayProgressCalculator.displayPercent(for: tasks))
    }

    var hasTasks: Bool { total > 0 }

    /// Доля для полоски, 0…1 (без задач — 0).
    var fraction: Double {
        guard let percent else { return 0 }
        return min(max(Double(percent) / 100, 0), 1)
    }
}
