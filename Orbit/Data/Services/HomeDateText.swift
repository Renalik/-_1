import Foundation

/// Дата в шапке главной (§4.1): `Вт, 29 декабря` / `Tue, December 29`.
/// Через `Date.FormatStyle` с локалью; первая буква — заглавная (в русском день недели строчный).
enum HomeDateText {
    static func string(_ date: Date, locale: Locale, calendar: OrbitCalendar = .current) -> String {
        var cal = calendar.calendar
        cal.locale = locale
        let style = Date.FormatStyle(date: .omitted, time: .omitted, locale: locale,
                                     calendar: cal, timeZone: calendar.timeZone)
            .weekday(.abbreviated)
            .day()
            .month(.wide)
        let text = date.formatted(style)
        guard let first = text.first else { return text }
        return String(first).uppercased(with: locale) + text.dropFirst()
    }
}
