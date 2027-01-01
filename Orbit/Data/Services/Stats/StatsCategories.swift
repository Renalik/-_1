import Foundation

/// Строка «Категорий» §6.5: часы план/факт и процент выполнения.
struct CategoryStatsRow: Hashable, Sendable, Identifiable {
    /// `nil` — задачи без категории (или с удалённой категорией).
    var categoryID: UUID?
    /// Часы по плану: длительность задач со временем, кроме отменённых (минуты).
    var plannedMinutes: Double
    /// Часы по факту: план × балл задачи (выполнена 100 %, частично по проценту, пропущена 0).
    var doneMinutes: Double
    /// Процент выполнения = среднее баллов задач (§3), как у процента дня.
    var percent: Double?
    /// Задачи без отменённых (у задач без времени часы 0, но в процент они входят).
    var taskCount: Int

    var id: String { categoryID?.uuidString ?? "none" }
}

/// Балл за группу задач: среднее и число задач.
struct StatsScoreGroup<Key: Hashable & Sendable>: Hashable, Sendable {
    var key: Key
    var percent: Double
    var taskCount: Int
}

/// Точка дневного графика категории.
struct CategoryDayPoint: Hashable, Sendable {
    var day: Date
    var percent: Double?
    var plannedMinutes: Double
    var doneMinutes: Double
}

/// Подробности категории §6.5: по дням периода, слабые дни недели и время дня.
struct CategoryDetail: Hashable, Sendable {
    var row: CategoryStatsRow
    var daily: [CategoryDayPoint]
    /// Средний балл по дням недели (1 = Пн … 7 = Вс), только дни с задачами.
    var weekdays: [StatsScoreGroup<Int>]
    /// Средний балл по 3-часовым окнам начала задачи (0 = 00–03 … 7 = 21–24).
    var windows: [StatsScoreGroup<Int>]
    /// Дни недели заметно хуже среднего категории: худшие сначала, не больше двух.
    var problemWeekdays: [StatsScoreGroup<Int>]
    /// Окна дня заметно хуже среднего категории: худшие сначала, не больше двух.
    var problemWindows: [StatsScoreGroup<Int>]
}

enum CategoryStatsBuilder {
    /// Сколько задач нужно в группе, чтобы называть её проблемной: одна неудача ещё не закономерность.
    static let minTasksForProblem = 2
    /// На сколько процентных пунктов группа должна быть хуже среднего категории.
    static let problemGap: Double = 10
    static let maxProblems = 2

    /// Задачи периода, которые учитываются: день в периоде, не позже сегодня, не отменённые.
    /// Категория, которой больше нет (`knownIDs`), считается «Без категории».
    static func counted(_ tasks: [StatsTask], period: StatsPeriod, today: Date, knownIDs: Set<UUID>?,
                        calendar: OrbitCalendar = .current) -> [StatsTask] {
        let last = calendar.startOfDay(today)
        return tasks.compactMap { task in
            let day = calendar.startOfDay(task.day)
            guard period.contains(day), day <= last, task.status != .cancelled else { return nil }
            var copy = task
            if let id = task.categoryID, let knownIDs, !knownIDs.contains(id) { copy.categoryID = nil }
            return copy
        }
    }

    /// Строки категорий: больше всего часов по плану сверху; при равенстве — порядок категорий,
    /// «Без категории» в конце.
    static func rows(_ tasks: [StatsTask], period: StatsPeriod, today: Date,
                     order: [UUID: Int] = [:], knownIDs: Set<UUID>? = nil,
                     calendar: OrbitCalendar = .current) -> [CategoryStatsRow] {
        let list = counted(tasks, period: period, today: today, knownIDs: knownIDs, calendar: calendar)
        let grouped = Dictionary(grouping: list, by: \.categoryID)
        return grouped.map { id, group in row(id, group) }.sorted { a, b in
            if a.plannedMinutes != b.plannedMinutes { return a.plannedMinutes > b.plannedMinutes }
            let ao = a.categoryID.flatMap { order[$0] } ?? Int.max
            let bo = b.categoryID.flatMap { order[$0] } ?? Int.max
            if ao != bo { return ao < bo }
            return a.id < b.id
        }
    }

    static func row(_ id: UUID?, _ tasks: [StatsTask]) -> CategoryStatsRow {
        let scored = tasks.compactMap { task in task.score.map { (task, $0) } }
        let planned = scored.reduce(0) { $0 + $1.0.plannedMinutes }
        let done = scored.reduce(0) { $0 + $1.0.plannedMinutes * $1.1 / 100 }
        let percent = scored.isEmpty ? nil : scored.reduce(0) { $0 + $1.1 } / Double(scored.count)
        return CategoryStatsRow(categoryID: id, plannedMinutes: planned, doneMinutes: done,
                                percent: percent, taskCount: scored.count)
    }

    /// Подробности категории. График по дням — за `period`; слабые дни недели и время дня —
    /// по всей переданной истории `history` (экран 4.3 передаёт, например, последние 12 недель),
    /// потому что за один день или неделю закономерность не видна.
    static func detail(for categoryID: UUID?, tasks: [StatsTask], history: [StatsTask], period: StatsPeriod,
                       today: Date, knownIDs: Set<UUID>? = nil,
                       calendar: OrbitCalendar = .current) -> CategoryDetail {
        let mine = counted(tasks, period: period, today: today, knownIDs: knownIDs, calendar: calendar)
            .filter { $0.categoryID == categoryID }
        let byDay = Dictionary(grouping: mine) { calendar.startOfDay($0.day) }
        let daily = period.days(calendar: calendar).map { day -> CategoryDayPoint in
            let r = row(categoryID, byDay[day] ?? [])
            return CategoryDayPoint(day: day, percent: r.percent, plannedMinutes: r.plannedMinutes,
                                    doneMinutes: r.doneMinutes)
        }

        let last = calendar.startOfDay(today)
        let past = history.filter { task in
            let id = task.categoryID.flatMap { id in (knownIDs?.contains(id) ?? true) ? id : nil }
            return id == categoryID && task.status != .cancelled && calendar.startOfDay(task.day) <= last
        }
        let overall = row(categoryID, past).percent ?? 0
        let weekdays = groups(past) { calendar.weekday($0.day) }
        let windows = groups(past.filter { !$0.isAllDay }) { StatsCalculator.window(of: $0.start, calendar: calendar) }

        return CategoryDetail(row: row(categoryID, mine), daily: daily, weekdays: weekdays, windows: windows,
                              problemWeekdays: problems(weekdays, overall: overall),
                              problemWindows: problems(windows, overall: overall))
    }

    private static func groups(_ tasks: [StatsTask], key: (StatsTask) -> Int) -> [StatsScoreGroup<Int>] {
        Dictionary(grouping: tasks, by: key).compactMap { key, group -> StatsScoreGroup<Int>? in
            let scores = group.compactMap(\.score)
            guard !scores.isEmpty else { return nil }
            return StatsScoreGroup(key: key, percent: scores.reduce(0, +) / Double(scores.count),
                                   taskCount: scores.count)
        }.sorted { $0.key < $1.key }
    }

    /// Группы заметно хуже среднего: не меньше `minTasksForProblem` задач и на `problemGap` п. п. ниже.
    static func problems(_ groups: [StatsScoreGroup<Int>], overall: Double) -> [StatsScoreGroup<Int>] {
        groups
            .filter { $0.taskCount >= minTasksForProblem && $0.percent <= overall - problemGap }
            .sorted { $0.percent != $1.percent ? $0.percent < $1.percent : $0.key < $1.key }
            .prefix(maxProblems)
            .map { $0 }
    }
}
