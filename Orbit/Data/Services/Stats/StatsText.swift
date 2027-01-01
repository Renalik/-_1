import Foundation

/// Подписи экрана «Статистика» (§6.1, §6.2): заголовок периода и значения в легенде колец.
/// Без SwiftUI, чтобы проверять тестами.
enum StatsPeriodText {
    /// «29 декабря», «22–28 дек», «29 дек – 4 янв», «Декабрь 2026».
    /// Год у дня и недели пишется, только если он не совпадает с годом `today`.
    static func title(_ period: StatsPeriod, today: Date, locale: Locale = .current,
                      calendar: OrbitCalendar = .current) -> String {
        switch period.kind {
        case .day: return dayTitle(period.start, today: today, locale: locale, calendar: calendar)
        case .week: return weekTitle(period, today: today, locale: locale, calendar: calendar)
        case .month: return CalendarText.monthTitle(period.start, locale: locale, calendar: calendar)
        }
    }

    private static func dayTitle(_ date: Date, today: Date, locale: Locale, calendar: OrbitCalendar) -> String {
        let style = Date.FormatStyle(date: .omitted, time: .omitted, locale: locale,
                                     calendar: calendar.calendar, timeZone: calendar.timeZone)
        let sameYear = year(date, calendar) == year(today, calendar)
        return sameYear ? date.formatted(style.day().month(.wide))
                        : date.formatted(style.day().month(.wide).year())
    }

    private static func weekTitle(_ period: StatsPeriod, today: Date, locale: Locale,
                                  calendar: OrbitCalendar) -> String {
        let cal = calendar.calendar
        let first = period.start
        let last = cal.date(byAdding: .day, value: -1, to: period.end) ?? period.start
        let d1 = cal.component(.day, from: first), d2 = cal.component(.day, from: last)
        let m1 = monthAbbreviation(first, locale: locale, calendar: calendar)
        let m2 = monthAbbreviation(last, locale: locale, calendar: calendar)
        let dayFirst = isDayFirst(locale)

        func part(_ d: Int, _ m: String, _ date: Date, withYear: Bool) -> String {
            let core = dayFirst ? "\(d) \(m)" : "\(m) \(d)"
            return withYear ? "\(core) \(year(date, calendar))" : core
        }

        if m1 == m2, year(first, calendar) == year(last, calendar) {
            let span = "\(d1)–\(d2)"
            let core = dayFirst ? "\(span) \(m1)" : "\(m1) \(span)"
            return year(first, calendar) == year(today, calendar) ? core : "\(core) \(year(first, calendar))"
        }
        let crossYear = year(first, calendar) != year(last, calendar)
            || year(first, calendar) != year(today, calendar)
        return "\(part(d1, m1, first, withYear: crossYear)) – \(part(d2, m2, last, withYear: crossYear))"
    }

    /// Короткое название месяца без точки: «дек», «янв», «Dec».
    static func monthAbbreviation(_ date: Date, locale: Locale, calendar: OrbitCalendar) -> String {
        var cal = calendar.calendar
        cal.locale = locale
        let index = cal.component(.month, from: date) - 1
        let symbols = cal.shortStandaloneMonthSymbols
        guard symbols.indices.contains(index) else { return "" }
        return symbols[index].trimmingCharacters(in: CharacterSet(charactersIn: "."))
    }

    /// Идёт ли число перед месяцем в этой локали («22 дек» против «Dec 22»).
    static func isDayFirst(_ locale: Locale) -> Bool {
        let pattern = DateFormatter.dateFormat(fromTemplate: "dMMM", options: 0, locale: locale) ?? "d MMM"
        guard let d = pattern.firstIndex(of: "d"), let m = pattern.firstIndex(of: "M") else { return true }
        return d < m
    }

    private static func year(_ date: Date, _ calendar: OrbitCalendar) -> Int {
        calendar.calendar.component(.year, from: date)
    }
}

/// Значения колец в легенде и для VoiceOver.
enum StatsValueText {
    /// Компактная длительность для легенды: «3 ч 12», «4 ч», «45 мин».
    static func compact(minutes: Double) -> String {
        let total = max(0, Int(minutes.rounded()))
        let parts = DurationParts(totalMinutes: total)
        switch (parts.hours, parts.minutes) {
        case (0, let m): return L10n.format("duration.minutes", m)
        case (let h, 0): return L10n.format("duration.hours", h)
        case (let h, let m): return L10n.format("stats.duration.compact", h, m)
        }
    }

    /// Строка легенды: «62%», «3 ч 12 / 4 ч», «2 ч 30 / 3 ч». Нет данных: «—» или «— / 4 ч».
    static func legend(_ metric: StatsMetric, ring: StatsRing) -> String {
        let none = L10n.string("stats.value.none")
        switch metric {
        case .completion:
            return ring.hasData ? L10n.format("stats.value.percent", Int(ring.value.rounded())) : none
        case .phone, .focus:
            guard ring.goal > 0 else { return ring.hasData ? compact(minutes: ring.value) : none }
            let value = ring.hasData ? compact(minutes: ring.value) : none
            return L10n.format("stats.value.ofGoal", value, compact(minutes: ring.goal))
        }
    }

    /// Значение для VoiceOver: «62 %», «3 ч 12 мин из 4 ч, сверх лимита на 1 ч».
    static func accessibility(_ metric: StatsMetric, ring: StatsRing) -> String {
        guard ring.hasData else { return L10n.string("stats.a11y.noData") }
        switch metric {
        case .completion:
            return L10n.format("stats.a11y.percent", Int(ring.value.rounded()))
        case .phone, .focus:
            let value = DurationText.short(minutes: Int(ring.value.rounded()))
            guard ring.goal > 0 else { return value }
            let base = L10n.format("stats.a11y.ofGoal", value, DurationText.short(minutes: Int(ring.goal.rounded())))
            guard metric == .phone, ring.isOverGoal else { return base }
            let over = DurationText.short(minutes: Int((ring.value - ring.goal).rounded()))
            return base + ", " + L10n.format("stats.a11y.overLimit", over)
        }
    }

    /// Название метрики: «Выполнение», «Телефон», «Фокус».
    static func name(_ metric: StatsMetric) -> String {
        L10n.string("stats.metric.\(metric.rawValue)")
    }
}
