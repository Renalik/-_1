import Foundation

// MARK: - Полоса недели (§5.1)

/// Листание полосы недели. Недели нумеруются смещением от опорной — недели «сегодня»
/// на момент открытия экрана; листать можно на `span` недель в каждую сторону.
struct WeekPaging: Sendable {
    /// Понедельник опорной недели.
    let anchorMonday: Date
    let span: Int
    let calendar: OrbitCalendar

    init(today: Date, span: Int = ScheduleTokens.weekPagingSpan, calendar: OrbitCalendar = .current) {
        self.anchorMonday = calendar.startOfWeek(today)
        self.span = max(0, span)
        self.calendar = calendar
    }

    var offsets: ClosedRange<Int> { -span...span }

    /// Понедельник недели со смещением `offset`.
    func monday(at offset: Int) -> Date {
        calendar.addingDays(7 * offset, to: anchorMonday)
    }

    /// Семь дней недели, Пн–Вс (начала дней).
    func days(at offset: Int) -> [Date] {
        let monday = monday(at: offset)
        return (0..<7).map { calendar.addingDays($0, to: monday) }
    }

    /// Смещение недели, в которую входит дата (может выходить за `offsets`).
    func offset(of date: Date) -> Int {
        let days = calendar.daysBetween(anchorMonday, calendar.startOfWeek(date))
        return Int((Double(days) / 7).rounded(.down))
    }

    func contains(_ date: Date) -> Bool {
        offsets.contains(offset(of: date))
    }

    /// Дата в пределах листания: за краем — первый или последний доступный день.
    func clamped(_ date: Date) -> Date {
        let offset = offset(of: date)
        if offset < offsets.lowerBound { return monday(at: offsets.lowerBound) }
        if offset > offsets.upperBound { return calendar.addingDays(6, to: monday(at: offsets.upperBound)) }
        return calendar.startOfDay(date)
    }

    /// При листании выбранный день переезжает на тот же день недели в новой неделе.
    func day(_ selected: Date, movedTo offset: Int) -> Date {
        let clampedOffset = min(max(offset, offsets.lowerBound), offsets.upperBound)
        return calendar.addingDays(calendar.weekday(selected) - 1, to: monday(at: clampedOffset))
    }
}

// MARK: - Сетка месяца

/// Месяц, раскрытый из полосы недели: недели Пн–Вс, дни соседних месяцев по краям.
/// Строк столько, сколько недель задевает месяц (4–6).
struct MonthGrid: Hashable, Sendable {
    /// Первое число месяца (начало дня).
    let month: Date
    let weeks: [[Date]]

    static func make(containing date: Date, calendar: OrbitCalendar = .current) -> MonthGrid {
        let first = firstOfMonth(date, calendar: calendar)
        let dayCount = calendar.calendar.range(of: .day, in: .month, for: first)?.count ?? 30
        let last = calendar.addingDays(dayCount - 1, to: first)
        var monday = calendar.startOfWeek(first)
        let lastMonday = calendar.startOfWeek(last)
        var weeks: [[Date]] = []
        while monday <= lastMonday {
            weeks.append((0..<7).map { calendar.addingDays($0, to: monday) })
            monday = calendar.addingDays(7, to: monday)
        }
        return MonthGrid(month: first, weeks: weeks)
    }

    /// Первое число месяца, в который входит дата.
    static func firstOfMonth(_ date: Date, calendar: OrbitCalendar = .current) -> Date {
        let parts = calendar.calendar.dateComponents([.year, .month], from: date)
        return calendar.calendar.date(from: parts).map(calendar.startOfDay) ?? calendar.startOfDay(date)
    }

    /// Первое число месяца на `months` вперёд (назад — отрицательное).
    static func shiftMonth(_ month: Date, by months: Int, calendar: OrbitCalendar = .current) -> Date {
        let first = firstOfMonth(month, calendar: calendar)
        let shifted = calendar.calendar.date(byAdding: .month, value: months, to: first) ?? first
        return firstOfMonth(shifted, calendar: calendar)
    }

    func contains(_ day: Date, calendar: OrbitCalendar = .current) -> Bool {
        calendar.calendar.isDate(day, equalTo: month, toGranularity: .month)
    }
}

// MARK: - Точки-индикаторы

/// Задача для точек под числом дня.
struct DayIndicatorInput: Hashable, Sendable {
    let day: Date
    let start: Date
    let isAllDay: Bool
    let categoryID: UUID?
    let isCancelled: Bool
}

/// Точки под числом дня (§5.1): до `limit` цветов категорий задач дня — «весь день» первыми,
/// дальше по началу, без повторов; отменённые не считаются. Нет задач — нет точек.
enum DayIndicators {
    /// Категория точки; `nil` — задачи без категории.
    typealias Dot = UUID?

    static func make(_ items: [DayIndicatorInput], limit: Int = ScheduleTokens.dotLimit,
                     calendar: OrbitCalendar = .current) -> [Date: [Dot]] {
        let active = items.filter { !$0.isCancelled }.sorted {
            if $0.isAllDay != $1.isAllDay { return $0.isAllDay }
            return $0.start < $1.start
        }
        var result: [Date: [Dot]] = [:]
        for item in active {
            let day = calendar.startOfDay(item.day)
            var dots = result[day] ?? []
            guard dots.count < limit, !dots.contains(item.categoryID) else { continue }
            dots.append(item.categoryID)
            result[day] = dots
        }
        return result
    }
}

// MARK: - Подписи

/// Подписи календаря на языке приложения: «Пн», «Январь 2027», «Понедельник, 4 января».
enum CalendarText {
    /// Короткий день недели для полосы: «Пн» / «Mon». `weekday`: 1 = Пн … 7 = Вс.
    static func shortWeekday(_ weekday: Int, locale: Locale, calendar: OrbitCalendar = .current) -> String {
        var cal = calendar.calendar
        cal.locale = locale
        let symbols = cal.shortStandaloneWeekdaySymbols // с воскресенья
        guard symbols.count == 7 else { return "" }
        return capitalized(symbols[weekday % 7], locale: locale)
    }

    /// Полное имя дня недели (1 = понедельник … 7 = воскресенье): «Понедельник» / «Monday».
    static func longWeekday(_ weekday: Int, locale: Locale, calendar: OrbitCalendar = .current) -> String {
        var cal = calendar.calendar
        cal.locale = locale
        let symbols = cal.standaloneWeekdaySymbols // с воскресенья
        guard symbols.count == 7 else { return "" }
        return capitalized(symbols[weekday % 7], locale: locale)
    }

    /// Заголовок месяца: «Январь 2027» / «January 2027» (без «г.»).
    static func monthTitle(_ date: Date, locale: Locale, calendar: OrbitCalendar = .current) -> String {
        var cal = calendar.calendar
        cal.locale = locale
        let parts = cal.dateComponents([.year, .month], from: date)
        let symbols = cal.standaloneMonthSymbols
        guard let month = parts.month, let year = parts.year, symbols.indices.contains(month - 1) else { return "" }
        return "\(capitalized(symbols[month - 1], locale: locale)) \(year)"
    }

    /// Полная дата для VoiceOver: «Понедельник, 4 января».
    static func fullDay(_ date: Date, locale: Locale, calendar: OrbitCalendar = .current) -> String {
        var cal = calendar.calendar
        cal.locale = locale
        let style = Date.FormatStyle(date: .omitted, time: .omitted, locale: locale,
                                     calendar: cal, timeZone: calendar.timeZone)
            .weekday(.wide)
            .day()
            .month(.wide)
        return capitalized(date.formatted(style), locale: locale)
    }

    private static func capitalized(_ text: String, locale: Locale) -> String {
        guard let first = text.first else { return text }
        return String(first).uppercased(with: locale) + text.dropFirst()
    }
}
