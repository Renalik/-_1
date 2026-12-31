import Foundation

/// Часть суток для приветствия на главной (§4.1):
/// 05–12 утро, 12–17 день, 17–23 вечер, 23–05 ночь.
enum DayPeriod: String, CaseIterable, Sendable {
    case morning
    case afternoon
    case evening
    case night

    /// Границы в минутах от полуночи (начало включительно).
    static let morningStart = 5 * 60
    static let afternoonStart = 12 * 60
    static let eveningStart = 17 * 60
    static let nightStart = 23 * 60

    static func at(minuteOfDay minute: Int) -> DayPeriod {
        let m = ((minute % 1440) + 1440) % 1440
        switch m {
        case morningStart..<afternoonStart: return .morning
        case afternoonStart..<eveningStart: return .afternoon
        case eveningStart..<nightStart: return .evening
        default: return .night
        }
    }

    static func at(_ date: Date, calendar: OrbitCalendar = .current) -> DayPeriod {
        at(minuteOfDay: calendar.minuteOfDay(date))
    }
}

/// Приветствие: ключ строки и имя для подстановки. Сами строки — в String Catalog.
struct DayGreeting: Equatable, Sendable {
    var period: DayPeriod
    /// Имя без лишних пробелов или `nil`, если имени нет.
    var name: String?

    init(period: DayPeriod, rawName: String) {
        self.period = period
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.name = trimmed.isEmpty ? nil : trimmed
    }

    /// `home.greeting.morning` («Доброе утро, %@») или `home.greeting.morning.noName` («Доброе утро»).
    var key: String {
        name == nil ? "home.greeting.\(period.rawValue).noName" : "home.greeting.\(period.rawValue)"
    }
}
