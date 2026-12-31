import Foundation

/// Задача дня глазами прогресс-бара 270° (§4.2, §10.1): без SwiftData, чтобы считать в тестах.
struct GaugeTaskInput: Hashable, Sendable, Identifiable {
    var id: UUID
    var title: String
    /// SF Symbol категории (`nil` — без категории).
    var categoryIcon: String?
    /// Цвет категории (для стиля «Сегменты»); `nil` — стиль возьмёт цвет темы.
    var categoryColor: HexColor?
    var start: Date
    var end: Date
    var isAllDay: Bool
    var status: TaskStatus
    var partialPercent: Int?

    init(id: UUID = UUID(), title: String, categoryIcon: String? = nil, categoryColor: HexColor? = nil,
         start: Date, end: Date, isAllDay: Bool = false, status: TaskStatus = .pending, partialPercent: Int? = nil) {
        self.id = id
        self.title = title
        self.categoryIcon = categoryIcon
        self.categoryColor = categoryColor
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
        self.status = status
        self.partialPercent = partialPercent
    }

    var scoreInput: TaskScoreInput { TaskScoreInput(status: status, partialPercent: partialPercent) }

    /// Участвует в режимах «текущая» / «следующая»: со временем, ещё не отмечена.
    var isSchedulable: Bool { !isAllDay && status == .pending && end > start }
}

/// Идущая сейчас задача.
struct GaugeCurrentTask: Hashable, Sendable {
    var id: UUID
    var title: String
    var categoryIcon: String?
    /// Прошло / осталось, секунды.
    var elapsed: TimeInterval
    var remaining: TimeInterval
}

/// Следующая задача (текущей нет).
struct GaugeUpcomingTask: Hashable, Sendable {
    var id: UUID
    var title: String
    var categoryIcon: String?
    /// Минут до начала, с округлением вверх (≥ 1).
    var minutesUntil: Int
}

/// Счётчики дня под дугой: «выполнено 3» / «осталось 5».
struct GaugeDayCounts: Hashable, Sendable {
    /// Задачи со статусом `done`.
    var done: Int
    /// Ещё не отмеченные (`pending`). Частичные и пропущенные — ни там, ни там.
    var left: Int
}

/// Что показывает прогресс-бар (§4.2).
enum GaugeMode: Hashable, Sendable {
    /// Есть текущая задача: дуга — её прогресс по времени.
    case currentTask(GaugeCurrentTask)
    /// Текущей нет, есть следующая: дуга — процент дня.
    case upcoming(GaugeUpcomingTask, counts: GaugeDayCounts)
    /// Задачи сегодня есть, но ни текущей, ни следующей (день прошёл или остались только задачи без времени):
    /// дуга — процент дня, под ней те же счётчики.
    case dayOverview(counts: GaugeDayCounts)
    /// Задач нет: пустая дуга со свечением и «Свободный день».
    case freeDay

    var isFreeDay: Bool { self == .freeDay }

    var counts: GaugeDayCounts? {
        switch self {
        case .upcoming(_, let counts), .dayOverview(let counts): counts
        case .currentTask, .freeDay: nil
        }
    }
}

/// Один сегмент «ленты дня» (стиль «Сегменты», §10.1-5): задача дня по порядку времени.
struct GaugeSegment: Hashable, Sendable, Identifiable {
    var id: UUID
    var status: TaskStatus
    var partialPercent: Int?
    var color: HexColor?
    /// Идёт сейчас.
    var isCurrent: Bool
    /// Доля заполнения 0…1: done = 1, partial = %, остальные = 0.
    var fill: Double {
        switch status {
        case .done: 1
        case .partial: Double(PartialPercent.clamp(partialPercent ?? PartialPercent.range.lowerBound)) / 100
        case .pending, .missed, .cancelled: 0
        }
    }
}

/// Состояние прогресс-бара на момент `now`. Единственный источник для всех пяти стилей.
struct GaugeState: Hashable, Sendable {
    var mode: GaugeMode
    /// Значение дуги 0…1 (задача по времени или процент дня).
    var progress: Double
    /// Процент дня 0…100 (`nil` — задач нет).
    var dayPercent: Int?
    /// Доля прошедших суток 00:00 → 24:00, 0…1 (внутренняя дуга «Неона»).
    var dayTimeProgress: Double
    /// Задачи дня по времени, без отменённых (стиль «Сегменты»).
    var segments: [GaugeSegment]

    /// Крупные проценты в центре: у задачи — вниз (100 % только в самом конце), у дня — по правилам §3.
    var displayPercent: Int {
        switch mode {
        case .currentTask: Int((progress * 100).rounded(.down))
        case .upcoming, .dayOverview: dayPercent ?? 0
        case .freeDay: 0
        }
    }

    /// Ключ «что показываем»: при его смене дуга едет пружиной, а не линейно со временем.
    var identity: String {
        switch mode {
        case .currentTask(let task): "task-\(task.id.uuidString)"
        case .upcoming: "day"
        case .dayOverview: "day"
        case .freeDay: "free"
        }
    }

    /// Пустой день (превью, нет данных).
    static let empty = GaugeState(mode: .freeDay, progress: 0, dayPercent: nil, dayTimeProgress: 0, segments: [])
}

extension GaugeState {

    /// Режим и значения на момент `now`.
    ///
    /// - Текущая задача — `pending`, со временем, `start ≤ now < end`; из нескольких — начавшаяся позже
    ///   (при равенстве — раньше заканчивающаяся).
    /// - Следующая — ближайшая `pending` со временем, начинающаяся после `now`.
    /// - «Свободный день» — нет ни одной задачи, кроме отменённых.
    static func make(tasks: [GaugeTaskInput], now: Date, calendar: OrbitCalendar = .current) -> GaugeState {
        let active = tasks.filter { $0.status != .cancelled }
        let dayTime = dayTimeProgress(now: now, calendar: calendar)
        let percent = DayProgressCalculator.displayPercent(for: active.map(\.scoreInput))

        guard !active.isEmpty else {
            return GaugeState(mode: .freeDay, progress: 0, dayPercent: nil, dayTimeProgress: dayTime, segments: [])
        }

        let current = currentTask(in: active, now: now)
        let segments = active
            .sorted { ($0.isAllDay ? 0 : 1, $0.start, $0.end) < ($1.isAllDay ? 0 : 1, $1.start, $1.end) }
            .map { GaugeSegment(id: $0.id, status: $0.status, partialPercent: $0.partialPercent,
                                color: $0.categoryColor, isCurrent: $0.id == current?.id) }
        let dayFraction = Double(percent ?? 0) / 100

        if let current {
            let duration = current.end.timeIntervalSince(current.start)
            let elapsed = min(max(now.timeIntervalSince(current.start), 0), duration)
            let task = GaugeCurrentTask(id: current.id, title: current.title, categoryIcon: current.categoryIcon,
                                        elapsed: elapsed, remaining: duration - elapsed)
            return GaugeState(mode: .currentTask(task), progress: clamp01(elapsed / duration),
                              dayPercent: percent, dayTimeProgress: dayTime, segments: segments)
        }

        let counts = GaugeDayCounts(done: active.filter { $0.status == .done }.count,
                                    left: active.filter { $0.status == .pending }.count)

        if let next = nextTask(in: active, now: now) {
            let upcoming = GaugeUpcomingTask(id: next.id, title: next.title, categoryIcon: next.categoryIcon,
                                             minutesUntil: minutesUntil(next.start, from: now))
            return GaugeState(mode: .upcoming(upcoming, counts: counts), progress: clamp01(dayFraction),
                              dayPercent: percent, dayTimeProgress: dayTime, segments: segments)
        }

        return GaugeState(mode: .dayOverview(counts: counts), progress: clamp01(dayFraction),
                          dayPercent: percent, dayTimeProgress: dayTime, segments: segments)
    }

    static func currentTask(in tasks: [GaugeTaskInput], now: Date) -> GaugeTaskInput? {
        tasks
            .filter { $0.isSchedulable && $0.start <= now && now < $0.end }
            .max { a, b in
                if a.start != b.start { return a.start < b.start }
                return a.end > b.end
            }
    }

    static func nextTask(in tasks: [GaugeTaskInput], now: Date) -> GaugeTaskInput? {
        tasks
            .filter { $0.isSchedulable && $0.start > now }
            .min { ($0.start, $0.end) < ($1.start, $1.end) }
    }

    /// Минуты до начала, вверх: 24 мин 10 с → 25. Не меньше 1.
    static func minutesUntil(_ start: Date, from now: Date) -> Int {
        max(Int((start.timeIntervalSince(now) / 60).rounded(.up)), 1)
    }

    /// Доля прошедших суток с учётом перехода на летнее время (длина дня — по календарю).
    static func dayTimeProgress(now: Date, calendar: OrbitCalendar) -> Double {
        let start = calendar.startOfDay(now)
        let end = calendar.addingDays(1, to: start)
        let length = end.timeIntervalSince(start)
        guard length > 0 else { return 0 }
        return clamp01(now.timeIntervalSince(start) / length)
    }

    /// Как часто пересчитывать дугу: у задачи — так, чтобы процент менялся по одному
    /// (длительность / 200, от 1 до 30 с); в режимах дня — раз в 30 с (минуты до следующей).
    var refreshInterval: TimeInterval {
        switch mode {
        case .currentTask(let task):
            let duration = task.elapsed + task.remaining
            return min(max(duration / 200, 1), 30)
        case .upcoming, .dayOverview, .freeDay:
            return 30
        }
    }

    private static func clamp01(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(max(value, 0), 1)
    }
}

/// Тексты прогресс-бара, которые не зависят от языка.
enum GaugeClockText {
    /// `H:MM`: 0:42, 1:05, 12:00. «Прошло» — вниз по минутам, «осталось» — вверх, чтобы в сумме была длительность.
    static func hoursMinutes(_ seconds: TimeInterval, roundingUp: Bool = false) -> String {
        let minutes = wholeMinutes(seconds, roundingUp: roundingUp)
        let m = minutes % 60
        return "\(minutes / 60):" + (m < 10 ? "0\(m)" : "\(m)")
    }

    static func wholeMinutes(_ seconds: TimeInterval, roundingUp: Bool = false) -> Int {
        let raw = max(seconds, 0) / 60
        // Допуск на погрешность Double: 18 мин ровно не должны стать 19.
        let value = roundingUp ? (raw - 1e-6).rounded(.up) : (raw + 1e-6).rounded(.down)
        return max(Int(value), 0)
    }
}

/// «100 % дня» (§4.2): вспышка, хаптика и звук — только в момент перехода к 100,
/// а не при каждом открытии уже завершённого дня.
enum GaugeCelebration {
    static func shouldCelebrate(previous: Int?, current: Int?) -> Bool {
        guard let previous, let current else { return false }
        return previous < 100 && current >= 100
    }
}
