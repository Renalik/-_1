import Foundation

/// Столбик диаграммы §6.4.
struct StatsBar: Hashable, Sendable, Identifiable {
    /// Порядковый номер: окно дня 0…7, день недели 0…6 (Пн…Вс), неделя месяца 0…5.
    var index: Int
    var start: Date
    var end: Date
    /// Выполнение — проценты, телефон и фокус — минуты. `nil` — нет данных (столбик не рисуется).
    var value: Double?
    /// Цель для пунктирной линии этого столбика (порог стрика / лимит / цель фокуса).
    var goal: Double?
    /// Сколько дней в столбике: у неполной недели месяца подпись «3 дн.».
    var dayCount: Int = 1
    var isPartial: Bool = false

    var id: Int { index }
}

/// Диаграмма за период по одной метрике.
struct StatsChart: Hashable, Sendable {
    var metric: StatsMetric
    var kind: StatsPeriodKind
    var bars: [StatsBar]
    /// Экранное время дня без почасовых данных: столбиков нет, показать `totalMinutes` и подпись.
    var noHourlyData: Bool = false
    var totalMinutes: Int?

    /// Одна линия цели, если у всех столбиков она одинакова (у месяца телефон и фокус зависят от числа дней).
    var goalLine: Double? {
        let goals = Set(bars.compactMap(\.goal))
        return goals.count == 1 && bars.allSatisfy({ $0.goal != nil }) ? goals.first : nil
    }

    var hasData: Bool { noHourlyData || bars.contains { $0.value != nil } }
}

enum StatsChartBuilder {
    static func chart(_ metric: StatsMetric, period: StatsPeriod, data: StatsData, now: Date,
                      calendar: OrbitCalendar = .current) -> StatsChart {
        switch period.kind {
        case .day: return dayChart(metric, day: period.start, data: data, now: now, calendar: calendar)
        case .week: return weekChart(metric, period: period, data: data, now: now, calendar: calendar)
        case .month: return monthChart(metric, period: period, data: data, now: now, calendar: calendar)
        }
    }

    // MARK: День: 8 окон по 3 часа

    private static func dayChart(_ metric: StatsMetric, day: Date, data: StatsData, now: Date,
                                 calendar: OrbitCalendar) -> StatsChart {
        let windows = (0..<StatsChartLayout.windowCount).map { index in
            (index,
             calendar.date(on: day, minute: index * StatsChartLayout.windowMinutes),
             calendar.date(on: day, minute: (index + 1) * StatsChartLayout.windowMinutes))
        }
        switch metric {
        case .completion:
            let dayTasks = data.tasks.filter {
                calendar.isSameDay($0.day, day) && !$0.isAllDay && calendar.startOfDay(day) <= calendar.startOfDay(now)
            }
            let bars = windows.map { index, start, end in
                let inWindow = dayTasks.filter { $0.start >= start && $0.start < end }
                return StatsBar(index: index, start: start, end: end,
                                value: DayProgressCalculator.percent(for: inWindow.map(\.scoreInput)),
                                goal: Double(data.goals.streakThreshold))
            }
            return StatsChart(metric: metric, kind: .day, bars: bars)

        case .phone:
            let reading = data.screenDays.first { calendar.isSameDay($0.day, day) }
            let hourly = reading.flatMap(hourlyPhone)
            let bars = windows.map { index, start, end in
                StatsBar(index: index, start: start, end: end,
                         value: start > now ? nil : hourly.map { Double($0[index]) })
            }
            let noHourly = hourly == nil && reading?.effectiveMinutes != nil
            return StatsChart(metric: metric, kind: .day, bars: bars, noHourlyData: noHourly,
                              totalMinutes: reading?.effectiveMinutes)

        case .focus:
            let bars = windows.map { index, start, end in
                StatsBar(index: index, start: start, end: end,
                         value: start > now ? nil
                             : StatsCalculator.focusMinutes(data.focusSessions, from: start, to: end, now: now))
            }
            return StatsChart(metric: metric, kind: .day, bars: bars)
        }
    }

    // MARK: Неделя: 7 дней Пн–Вс

    private static func weekChart(_ metric: StatsMetric, period: StatsPeriod, data: StatsData, now: Date,
                                  calendar: OrbitCalendar) -> StatsChart {
        let percents = StatsCalculator.dayPercents(data.tasks, today: now, calendar: calendar)
        let today = calendar.startOfDay(now)
        let bars = period.days(calendar: calendar).enumerated().map { index, day -> StatsBar in
            let end = calendar.addingDays(1, to: day)
            var bar = StatsBar(index: index, start: day, end: end)
            switch metric {
            case .completion:
                bar.value = percents[day]
                bar.goal = Double(data.goals.streakThreshold)
            case .phone:
                bar.value = StatsCalculator.phoneMinutes(data.screenDays, from: day, to: end, calendar: calendar)
                    .map(Double.init)
                bar.goal = Double(data.goals.phoneLimitMinutes)
            case .focus:
                bar.value = day > today ? nil
                    : StatsCalculator.focusMinutes(data.focusSessions, from: day, to: end, now: now)
                bar.goal = Double(data.goals.focusGoalMinutes)
            }
            return bar
        }
        return StatsChart(metric: metric, kind: .week, bars: bars)
    }

    // MARK: Месяц: недели, пересекающиеся с месяцем

    private static func monthChart(_ metric: StatsMetric, period: StatsPeriod, data: StatsData, now: Date,
                                   calendar: OrbitCalendar) -> StatsChart {
        let today = calendar.startOfDay(now)
        let bars = period.weekSlices(calendar: calendar).enumerated().map { index, slice -> StatsBar in
            var bar = StatsBar(index: index, start: slice.start, end: slice.end,
                               dayCount: slice.dayCount, isPartial: slice.isPartial)
            let days = Double(slice.dayCount)
            switch metric {
            case .completion:
                bar.value = StatsCalculator.completionPercent(data.tasks, from: slice.start, to: slice.end,
                                                              today: now, calendar: calendar)
                bar.goal = Double(data.goals.streakThreshold)
            case .phone:
                bar.value = StatsCalculator.phoneMinutes(data.screenDays, from: slice.start, to: slice.end,
                                                         calendar: calendar).map(Double.init)
                bar.goal = Double(data.goals.phoneLimitMinutes) * days
            case .focus:
                bar.value = slice.start > today ? nil
                    : StatsCalculator.focusMinutes(data.focusSessions, from: slice.start, to: slice.end, now: now)
                bar.goal = Double(data.goals.focusGoalMinutes) * days
            }
            return bar
        }
        return StatsChart(metric: metric, kind: .month, bars: bars)
    }

    // MARK: Экранное время по окнам

    /// Минуты телефона по 8 окнам дня (§6.4). Авто-бакеты масштабируются к итогу дня
    /// (ручное важнее авто), сумма окон всегда равна итогу. `nil` — почасовых данных нет
    /// (бакетов нет или все нули): тогда показывается одна сумма за день.
    static func hourlyPhone(_ day: StatsScreenDay) -> [Int]? {
        var buckets = Array(day.buckets.prefix(StatsChartLayout.windowCount)).map { max($0, 0) }
        buckets += Array(repeating: 0, count: StatsChartLayout.windowCount - buckets.count)
        let autoSum = buckets.reduce(0, +)
        guard autoSum > 0 else { return nil }
        let total = day.effectiveMinutes ?? autoSum
        guard total != autoSum else { return buckets }
        return distribute(total: total, weights: buckets)
    }

    /// Делит целое `total` пропорционально весам методом наибольшего остатка: сумма ровно `total`.
    static func distribute(total: Int, weights: [Int]) -> [Int] {
        let sum = weights.reduce(0, +)
        guard sum > 0, total > 0 else { return weights.map { _ in 0 } }
        let exact = weights.map { Double($0) * Double(total) / Double(sum) }
        var result = exact.map { Int($0.rounded(.down)) }
        var rest = total - result.reduce(0, +)
        let order = exact.indices.sorted {
            let a = exact[$0] - exact[$0].rounded(.down), b = exact[$1] - exact[$1].rounded(.down)
            return a != b ? a > b : $0 < $1
        }
        for index in order where rest > 0 {
            result[index] += 1
            rest -= 1
        }
        return result
    }
}
