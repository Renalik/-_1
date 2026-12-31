#if DEBUG
import Foundation

/// Детерминированный генератор случайных чисел (SplitMix64): одинаковый seed — одинаковые данные.
struct SeededGenerator: RandomNumberGenerator, Sendable {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func uuid() -> UUID {
        let a = next(), b = next()
        let bytes = (0..<8).map { UInt8(truncatingIfNeeded: a >> ($0 * 8)) }
            + (0..<8).map { UInt8(truncatingIfNeeded: b >> ($0 * 8)) }
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }

    /// `true` с вероятностью `p`.
    mutating func chance(_ p: Double) -> Bool { Double.random(in: 0..<1, using: &self) < p }
}

/// Задача отладочного набора. `titleKey` — ключ String Catalog, переводит запись в базу.
struct DebugTaskSpec: Hashable, Sendable {
    var id: UUID
    var titleKey: String
    var categoryID: UUID?
    var day: Date
    var start: Date
    var end: Date
    var isAllDay: Bool
    var source: TaskSourceKind
    var templateID: UUID?
    var status: TaskStatus
    var partialPercent: Int?
    var completedAt: Date?
    var focusLinked: Bool

    var scoreInput: TaskScoreInput { TaskScoreInput(status: status, partialPercent: partialPercent) }
}

struct DebugScreenTimeSpec: Hashable, Sendable {
    var day: Date
    var autoMinutes: Int?
    var manualMinutes: Int?
    /// 8 бакетов по 3 часа; сумма = `autoMinutes` (или нули без авто).
    var buckets: [Int]

    var reading: ScreenTimeReading { ScreenTimeReading(autoMinutes: autoMinutes, manualMinutes: manualMinutes) }
}

struct DebugFocusSpec: Hashable, Sendable {
    var id: UUID
    var start: Date
    var end: Date
    var taskID: UUID?
    var pausedIntervals: [PausedInterval]
}

/// Полный отладочный набор: шаблон недели, задачи со всеми статусами, дни без задач,
/// экранное время с бакетами, фокус-сессии и стрик, посчитанный `StreakEngine`.
struct DebugDataset: Sendable {
    var templates: [TemplateSpec]
    var overrides: [OverrideSpec]
    var tasks: [DebugTaskSpec]
    var screenTime: [DebugScreenTimeSpec]
    var focusSessions: [DebugFocusSpec]
    var streak: StreakSnapshot
    /// Прошедшие дни, где задач нет совсем (шаблон пропущен).
    var emptyDays: [Date]
    var firstDay: Date
    var today: Date
}

/// Генератор тестовых данных для отладочного экрана (§15: только DEBUG).
struct DebugDataGenerator: Sendable {

    var calendar: OrbitCalendar = .current
    var seed: UInt64 = 2026

    static let defaultDays = 90

    /// Роли категорий; ID берутся из существующих категорий по кругу.
    enum Role: Int, CaseIterable { case sport, study, work, games, rest }

    private struct TaskBlueprint {
        var titleKey: String
        var role: Role
        var startMinute: Int?
        var endMinute: Int?
        var focusLinked = false
    }

    private static let oneOffPool: [TaskBlueprint] = [
        .init(titleKey: "debug.task.email", role: .work, startMinute: 9 * 60, endMinute: 9 * 60 + 30),
        .init(titleKey: "debug.task.project", role: .study, startMinute: 15 * 60, endMinute: 17 * 60, focusLinked: true),
        .init(titleKey: "debug.task.walk", role: .rest, startMinute: 18 * 60, endMinute: 19 * 60),
        .init(titleKey: "debug.task.games", role: .games, startMinute: 20 * 60 + 30, endMinute: 22 * 60),
        .init(titleKey: "debug.task.dentist", role: .rest, startMinute: 16 * 60, endMinute: 17 * 60),
    ]

    /// - Parameters:
    ///   - categoryIDs: существующие категории (по порядку: спорт, учёба, работа, игры, отдых); пусто — без категорий.
    ///   - threshold: порог стрика из настроек.
    func make(now: Date, days: Int = defaultDays, categoryIDs: [UUID], threshold: Int) -> DebugDataset {
        var rng = SeededGenerator(seed: seed)
        let today = calendar.startOfDay(now)
        let dayCount = max(days, 2)
        let firstDay = calendar.addingDays(-(dayCount - 1), to: today)
        let nowMinute = calendar.minuteOfDay(now)

        func category(_ role: Role) -> UUID? {
            categoryIDs.isEmpty ? nil : categoryIDs[role.rawValue % categoryIDs.count]
        }

        // 1. Шаблон недели.
        func template(_ key: String, _ role: Role, _ weekdays: Set<Int>, _ start: Int?, _ end: Int?,
                      focus: Bool = false) -> TemplateSpec {
            TemplateSpec(id: rng.uuid(), title: key, categoryID: category(role), weekdays: weekdays,
                         startMinute: start, endMinute: end, focusLinked: focus, remindersOn: true,
                         isActive: true, createdAt: firstDay)
        }
        let templates = [
            template("debug.task.workout", .sport, [1, 2, 3, 4, 5], 7 * 60, 7 * 60 + 30),
            template("debug.task.deepWork", .work, [1, 2, 3, 4, 5], 10 * 60, 13 * 60, focus: true),
            template("debug.task.standup", .work, [1, 3, 5], 14 * 60, 14 * 60 + 30),
            template("debug.task.english", .study, [2, 4], 19 * 60, 20 * 60, focus: true),
            template("debug.task.gym", .sport, [6], 11 * 60, 12 * 60 + 30),
            template("debug.task.reading", .rest, [1, 2, 3, 4, 5, 6, 7], 22 * 60, 22 * 60 + 30),
            template("debug.task.groceries", .rest, [7], nil, nil),
        ]
        let deepWorkID = templates[1].id

        // 2. Дни без задач: ~8 % прошедших дней (не вчера и не сегодня) — все шаблоны пропущены.
        var emptyDays: [Date] = []
        for offset in 2..<dayCount {
            if rng.chance(0.08) { emptyDays.append(calendar.addingDays(-offset, to: today)) }
        }
        if emptyDays.isEmpty { emptyDays.append(calendar.addingDays(-3, to: today)) }
        let emptySet = Set(emptyDays)

        var overrides: [OverrideSpec] = []
        var tasks: [DebugTaskSpec] = []
        var screenTime: [DebugScreenTimeSpec] = []
        var focusSessions: [DebugFocusSpec] = []
        let generator = TemplateTaskGenerator(calendar: calendar)

        for offset in 0..<dayCount {
            let day = calendar.addingDays(offset, to: firstDay)
            let isToday = day == today
            let weekday = calendar.weekday(day)

            if emptySet.contains(day) {
                for t in templates where t.weekdays.contains(weekday) {
                    overrides.append(OverrideSpec(templateID: t.id, date: day, action: .skip))
                }
            } else if !isToday, rng.chance(0.06), templates[1].weekdays.contains(weekday) {
                // Изредка «Глубокая работа» сдвинута на час.
                overrides.append(OverrideSpec(templateID: deepWorkID, date: day, action: .modify,
                                              startMinute: 11 * 60, endMinute: 14 * 60))
            }

            // 3. Задачи дня: экземпляры шаблона + разовые.
            var blueprints: [(TaskBlueprint, UUID?)] = []
            if !emptySet.contains(day) {
                for g in generator.instances(for: day, templates: templates, overrides: overrides) {
                    let spec = templates.first { $0.id == g.templateID }!
                    blueprints.append((TaskBlueprint(titleKey: g.title, role: .rest,
                                                     startMinute: g.isAllDay ? nil : calendar.minuteOfDay(g.start),
                                                     endMinute: g.isAllDay ? nil : minuteOfDayEnd(g.end, day: day),
                                                     focusLinked: spec.focusLinked), g.templateID))
                }
                let oneOffs: [TaskBlueprint]
                if isToday {
                    // Сегодня — все разовые, чтобы были и текущая, и следующая задача.
                    oneOffs = Self.oneOffPool
                } else {
                    let count = Int.random(in: 0...2, using: &rng)
                    oneOffs = Array(Self.oneOffPool.shuffled(using: &rng).prefix(count))
                }
                blueprints += oneOffs.map { ($0, nil) }
            }

            let quality = Double.random(in: 0.35...1.0, using: &rng)
            var dayTasks: [DebugTaskSpec] = []
            for (index, (bp, templateID)) in blueprints.enumerated() {
                let isAllDay = bp.startMinute == nil || bp.endMinute == nil
                let start = isAllDay ? day : calendar.date(on: day, minute: bp.startMinute!)
                let end = isAllDay ? calendar.addingDays(1, to: day) : calendar.date(on: day, minute: bp.endMinute!)
                let categoryID = templateID.flatMap { id in templates.first { $0.id == id }?.categoryID }
                    ?? category(bp.role)

                var status: TaskStatus = .pending
                var partial: Int?
                var completedAt: Date?

                if isToday {
                    let finished = !isAllDay && (bp.endMinute ?? 0) <= nowMinute
                    if index == blueprints.count - 1 {
                        status = .cancelled // одна отменённая сегодня
                    } else if finished {
                        let r = Double.random(in: 0..<1, using: &rng)
                        if r < 0.6 { status = .done } else if r < 0.8 { status = .partial }
                    }
                } else {
                    let r = Double.random(in: 0..<1, using: &rng)
                    if r < 0.06 { status = .cancelled }
                    else if r < 0.06 + 0.94 * quality * 0.85 { status = .done }
                    else if rng.chance(0.4) { status = .partial }
                    else { status = .missed }
                }
                if status == .partial {
                    partial = PartialPercent.clamp(Int.random(in: 1...19, using: &rng) * 5)
                }
                if status == .done || status == .partial {
                    let delay = TimeInterval(Int.random(in: 0...30, using: &rng) * 60)
                    completedAt = min(end.addingTimeInterval(delay), isToday ? now : end.addingTimeInterval(delay))
                }

                dayTasks.append(DebugTaskSpec(
                    id: rng.uuid(), titleKey: bp.titleKey, categoryID: categoryID, day: day,
                    start: start, end: end, isAllDay: isAllDay,
                    source: templateID == nil ? .oneOff : .template, templateID: templateID,
                    status: status, partialPercent: partial, completedAt: completedAt,
                    focusLinked: bp.focusLinked))
            }
            tasks += dayTasks

            // 4. Фокус-сессии по задачам с фокусом, которые были сделаны.
            for task in dayTasks where task.focusLinked && !task.isAllDay
                && (task.status == .done || task.status == .partial) && task.end <= now {
                let length = task.end.timeIntervalSince(task.start)
                let begin = task.start.addingTimeInterval(TimeInterval(Int.random(in: 0...10, using: &rng) * 60))
                let worked = length * Double.random(in: 0.5...1.0, using: &rng)
                var paused: [PausedInterval] = []
                var finish = begin.addingTimeInterval(worked)
                if rng.chance(0.3) {
                    let pauseStart = begin.addingTimeInterval(worked / 2)
                    let pauseLength = TimeInterval(Int.random(in: 5...10, using: &rng) * 60)
                    paused.append(PausedInterval(start: pauseStart, end: pauseStart.addingTimeInterval(pauseLength)))
                    finish = finish.addingTimeInterval(pauseLength)
                }
                focusSessions.append(DebugFocusSpec(id: rng.uuid(), start: begin, end: min(finish, now),
                                                    taskID: task.id, pausedIntervals: paused))
            }

            // 5. Экранное время.
            screenTime += screenTimeDay(day, isToday: isToday, nowMinute: nowMinute, rng: &rng)
        }

        tasks = Self.ensureAllStatuses(tasks, today: today, rng: &rng)

        // 6. Стрик: все завершившиеся дни по порядку, затем проверка окна восстановления.
        let rules = StreakRules(threshold: threshold)
        let engine = StreakEngine(rules: rules, calendar: calendar)
        let byDay = Dictionary(grouping: tasks.filter { $0.day < today }, by: \.day)
        let outcomes: [(day: Date, outcome: DayOutcome)] = (0..<(dayCount - 1)).map { offset in
            let day = calendar.addingDays(offset, to: firstDay)
            return (day, DayProgressCalculator.outcome(for: (byDay[day] ?? []).map(\.scoreInput)))
        }
        let streak = engine.refresh(engine.evaluate(StreakSnapshot(), days: outcomes), now: now)

        return DebugDataset(templates: templates, overrides: overrides, tasks: tasks, screenTime: screenTime,
                            focusSessions: focusSessions, streak: streak, emptyDays: emptyDays.sorted(),
                            firstDay: firstDay, today: today)
    }

    /// Минуты конца с учётом полуночи (1440).
    private func minuteOfDayEnd(_ end: Date, day: Date) -> Int {
        calendar.isSameDay(end, day) ? calendar.minuteOfDay(end) : 24 * 60
    }

    /// Вес 3-часовых бакетов: ночью почти ноль, вечером больше всего.
    private static let bucketWeights: [Double] = [0.03, 0.0, 0.04, 0.14, 0.2, 0.19, 0.24, 0.16]

    private func screenTimeDay(_ day: Date, isToday: Bool, nowMinute: Int,
                               rng: inout SeededGenerator) -> [DebugScreenTimeSpec] {
        if !isToday, rng.chance(0.05) { return [] } // нет записи вовсе
        let manualOnly = !isToday && rng.chance(0.06)
        let fullDay = Int.random(in: 120...380, using: &rng)
        let fraction = isToday ? Double(nowMinute) / 1440 : 1
        let total = Int((Double(fullDay) * fraction).rounded())

        var auto: Int? = manualOnly ? nil : total
        var buckets = Array(repeating: 0, count: 8)
        if let autoTotal = auto {
            let lastBucket = isToday ? min(nowMinute / 180, 7) : 7
            let weights = Self.bucketWeights.enumerated().map { index, w in
                index <= lastBucket ? w * Double.random(in: 0.7...1.3, using: &rng) : 0
            }
            buckets = Self.distribute(autoTotal, weights: weights)
            auto = buckets.reduce(0, +)
        }
        var manual: Int?
        if manualOnly {
            manual = fullDay
        } else if !isToday, rng.chance(0.15) {
            manual = ScreenTimeReading.clampManual(total + Int.random(in: -40...40, using: &rng))
        }
        return [DebugScreenTimeSpec(day: day, autoMinutes: auto, manualMinutes: manual, buckets: buckets)]
    }

    /// Разложить целое по весам так, чтобы сумма совпала точно (метод наибольших остатков).
    static func distribute(_ total: Int, weights: [Double]) -> [Int] {
        let sum = weights.reduce(0, +)
        guard total > 0, sum > 0 else { return Array(repeating: 0, count: weights.count) }
        let exact = weights.map { Double(total) * $0 / sum }
        var parts = exact.map { Int($0.rounded(.down)) }
        var rest = total - parts.reduce(0, +)
        let order = exact.indices.sorted { (exact[$0] - Double(parts[$0])) > (exact[$1] - Double(parts[$1])) }
        for index in order where rest > 0 && weights[index] > 0 {
            parts[index] += 1
            rest -= 1
        }
        return parts
    }

    /// Гарантия, что в прошлых днях есть все статусы done/partial/missed/cancelled (а pending есть сегодня).
    private static func ensureAllStatuses(_ tasks: [DebugTaskSpec], today: Date,
                                          rng: inout SeededGenerator) -> [DebugTaskSpec] {
        var result = tasks
        let needed: [TaskStatus] = [.done, .partial, .missed, .cancelled]
        for status in needed where !result.contains(where: { $0.day < today && $0.status == status }) {
            let doneByDay = Dictionary(grouping: result.filter { $0.status == .done }, by: \.day).mapValues(\.count)
            guard let index = result.indices.first(where: { i in
                let task = result[i]
                return task.day < today && !task.isAllDay && task.status == .done && (doneByDay[task.day] ?? 0) > 1
            }) else { continue }
            result[index].status = status
            result[index].partialPercent = status == .partial ? 50 : nil
            result[index].completedAt = status == .partial ? result[index].end : nil
        }
        return result
    }
}
#endif
