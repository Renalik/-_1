import Foundation

/// Одно кольцо §6.2: значение и цель. Прогресс может быть больше 1 (второй круг).
struct StatsRing: Hashable, Sendable {
    /// Выполнение — проценты 0…100, телефон и фокус — минуты.
    var value: Double
    /// Выполнение — 100, телефон — лимит × дни, фокус — цель × дни.
    var goal: Double
    /// Были ли данные за период: без них кольцо пустое, а легенда пишет «нет данных».
    var hasData: Bool

    /// Доля цели; `> 1` — превышение, рисуется вторым кругом.
    var progress: Double { goal > 0 ? value / goal : 0 }
    var isOverGoal: Bool { progress > 1 }
    /// Часть второго круга: 0…1 за каждый следующий круг (0.35 при 135 %).
    var overflow: Double { max(progress - 1, 0) }
}

/// Тройные кольца §6.2.
struct StatsRings: Hashable, Sendable {
    var completion: StatsRing
    var phone: StatsRing
    var focus: StatsRing

    func ring(for metric: StatsMetric) -> StatsRing {
        switch metric {
        case .completion: return completion
        case .phone: return phone
        case .focus: return focus
        }
    }
}

/// Базовые расчёты статистики (§3, §6): проценты дней, экранное время, фокус, кольца.
enum StatsCalculator {
    /// Процент каждого дня с задачами (§3): ключ — начало дня. Дни без задач не попадают.
    /// Дни после `today` не считаются: их задачи ещё не наступили и тянули бы процент к нулю.
    static func dayPercents(_ tasks: [StatsTask], today: Date,
                            calendar: OrbitCalendar = .current) -> [Date: Double] {
        let last = calendar.startOfDay(today)
        let grouped = Dictionary(grouping: tasks) { calendar.startOfDay($0.day) }
        var result: [Date: Double] = [:]
        for (day, dayTasks) in grouped where day <= last {
            if let percent = DayProgressCalculator.percent(for: dayTasks.map(\.scoreInput)) {
                result[day] = percent
            }
        }
        return result
    }

    /// Процент выполнения за `[from, to)` = среднее процентов дней с задачами.
    /// Дни без задач в среднее не входят (§3); `nil` — данных нет.
    static func completionPercent(_ tasks: [StatsTask], from: Date, to: Date, today: Date,
                                  calendar: OrbitCalendar = .current) -> Double? {
        let values = dayPercents(tasks, today: today, calendar: calendar)
            .filter { $0.key >= from && $0.key < to }
            .map(\.value)
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    /// Экранное время за `[from, to)`: сумма по дням с показаниями (ручное важнее авто).
    /// `nil` — ни одного показания.
    static func phoneMinutes(_ days: [StatsScreenDay], from: Date, to: Date,
                             calendar: OrbitCalendar = .current) -> Int? {
        let values = days.filter {
            let day = calendar.startOfDay($0.day)
            return day >= from && day < to
        }.compactMap(\.effectiveMinutes)
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +)
    }

    /// Минуты фокуса в окне `[from, to)`, точно по сессиям без пауз.
    static func focusMinutes(_ sessions: [StatsFocusSession], from: Date, to: Date, now: Date) -> Double {
        sessions.reduce(0) { $0 + $1.minutes(from: from, to: to, now: now) }
    }

    /// Кольца за период. Цели телефона и фокуса умножаются на наступившие дни периода:
    /// у прошлой недели на 7, у текущей на число дней по сегодня включительно.
    static func rings(for period: StatsPeriod, data: StatsData, now: Date,
                      calendar: OrbitCalendar = .current) -> StatsRings {
        let days = Double(period.elapsedDayCount(today: now, calendar: calendar))
        let completion = completionPercent(data.tasks, from: period.start, to: period.end, today: now,
                                           calendar: calendar)
        let phone = phoneMinutes(data.screenDays, from: period.start, to: period.end, calendar: calendar)
        let focus = focusMinutes(data.focusSessions, from: period.start, to: period.end, now: now)
        return StatsRings(
            completion: StatsRing(value: completion ?? 0, goal: 100, hasData: completion != nil),
            phone: StatsRing(value: Double(phone ?? 0), goal: Double(data.goals.phoneLimitMinutes) * days,
                             hasData: phone != nil),
            focus: StatsRing(value: focus, goal: Double(data.goals.focusGoalMinutes) * days,
                             hasData: focus > 0 || days > 0)
        )
    }

    /// 3-часовое окно дня (0…7) для момента; 00–03 = 0, 21–24 = 7.
    static func window(of date: Date, calendar: OrbitCalendar = .current) -> Int {
        min(max(calendar.minuteOfDay(date) / StatsChartLayout.windowMinutes, 0), StatsChartLayout.windowCount - 1)
    }
}

/// Сетка дневной диаграммы §6.4: 8 окон по 3 часа.
enum StatsChartLayout {
    static let windowCount = 8
    static let windowMinutes = 180
}
