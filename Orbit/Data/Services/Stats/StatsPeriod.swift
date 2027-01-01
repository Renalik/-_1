import Foundation

/// Период статистики (§6.1): день, неделя Пн–Вс или календарный месяц (§3).
enum StatsPeriodKind: String, CaseIterable, Hashable, Sendable {
    case day
    case week
    case month
}

/// Конкретный период: начало первого дня и начало дня после последнего.
/// Чистая логика, без SwiftData и интерфейса (4.1).
struct StatsPeriod: Hashable, Sendable {
    let kind: StatsPeriodKind
    /// Начало первого дня периода.
    let start: Date
    /// Начало дня после последнего (граница не входит).
    let end: Date

    /// Период вида `kind`, в который входит `date`.
    init(_ kind: StatsPeriodKind, containing date: Date, calendar: OrbitCalendar = .current) {
        self.kind = kind
        switch kind {
        case .day:
            start = calendar.startOfDay(date)
            end = calendar.addingDays(1, to: start)
        case .week:
            start = calendar.startOfWeek(date)
            end = calendar.addingDays(7, to: start)
        case .month:
            let interval = calendar.calendar.dateInterval(of: .month, for: date)
            start = calendar.startOfDay(interval?.start ?? date)
            end = calendar.startOfDay(interval?.end ?? calendar.addingDays(30, to: start))
        }
    }

    /// Все дни периода по порядку (начала дней).
    func days(calendar: OrbitCalendar = .current) -> [Date] {
        var result: [Date] = []
        var day = start
        while day < end {
            result.append(day)
            day = calendar.addingDays(1, to: day)
        }
        return result
    }

    func dayCount(calendar: OrbitCalendar = .current) -> Int {
        calendar.daysBetween(start, end)
    }

    func contains(_ date: Date) -> Bool {
        date >= start && date < end
    }

    /// Соседний период: `-1` назад, `+1` вперёд. Месяц сдвигается календарно, а не на 30 дней.
    func shifted(by offset: Int, calendar: OrbitCalendar = .current) -> StatsPeriod {
        switch kind {
        case .day:
            return StatsPeriod(.day, containing: calendar.addingDays(offset, to: start), calendar: calendar)
        case .week:
            return StatsPeriod(.week, containing: calendar.addingDays(offset * 7, to: start), calendar: calendar)
        case .month:
            let moved = calendar.calendar.date(byAdding: .month, value: offset, to: start) ?? start
            return StatsPeriod(.month, containing: moved, calendar: calendar)
        }
    }

    func previous(calendar: OrbitCalendar = .current) -> StatsPeriod { shifted(by: -1, calendar: calendar) }
    func next(calendar: OrbitCalendar = .current) -> StatsPeriod { shifted(by: 1, calendar: calendar) }

    /// Вперёд можно, только пока период не дошёл до сегодняшнего: будущее в статистике пустое.
    func canGoForward(today: Date) -> Bool {
        end <= today
    }

    /// Тот же момент в другом виде периода (при переключении «День | Неделя | Месяц»):
    /// если сегодня внутри — остаёмся на сегодня, иначе на первый день текущего периода.
    func switched(to kind: StatsPeriodKind, today: Date, calendar: OrbitCalendar = .current) -> StatsPeriod {
        let anchor = contains(today) ? today : start
        return StatsPeriod(kind, containing: anchor, calendar: calendar)
    }

    /// Дни периода, которые уже наступили (по сегодня включительно): по ним считаются цели
    /// телефона и фокуса. Прошлый период — все дни, будущий — ни одного.
    func elapsedDayCount(today: Date, calendar: OrbitCalendar = .current) -> Int {
        let todayStart = calendar.startOfDay(today)
        if todayStart >= end { return dayCount(calendar: calendar) }
        if todayStart < start { return 0 }
        return calendar.daysBetween(start, todayStart) + 1
    }

    /// Недели Пн–Вс, которые пересекаются с периодом, включая неполные (для месяца: 4–6 штук).
    func weekSlices(calendar: OrbitCalendar = .current) -> [StatsWeekSlice] {
        var slices: [StatsWeekSlice] = []
        var weekStart = calendar.startOfWeek(start)
        while weekStart < end {
            let weekEnd = calendar.addingDays(7, to: weekStart)
            let from = max(weekStart, start)
            let to = min(weekEnd, end)
            slices.append(StatsWeekSlice(weekStart: weekStart, start: from, end: to,
                                         dayCount: calendar.daysBetween(from, to)))
            weekStart = weekEnd
        }
        return slices
    }
}

/// Часть недели внутри периода: у неполной недели подпись «3 дн.» (§6.4).
struct StatsWeekSlice: Hashable, Sendable {
    /// Понедельник недели (может быть до начала месяца).
    let weekStart: Date
    /// Первый день недели внутри периода.
    let start: Date
    /// Начало дня после последнего дня недели внутри периода.
    let end: Date
    let dayCount: Int

    var isPartial: Bool { dayCount < 7 }

    func contains(_ date: Date) -> Bool { date >= start && date < end }
}
