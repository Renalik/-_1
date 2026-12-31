import Foundation

/// Экраны онбординга по порядку (§13).
enum OnboardingPage: Int, CaseIterable, Identifiable, Sendable {
    case name
    case theme
    case ai
    case streak
    case goals

    var id: Int { rawValue }

    /// «Пропустить» есть на всех экранах, кроме имени.
    var canSkip: Bool { self != .name }

    var isFirst: Bool { self == Self.allCases.first }
    var isLast: Bool { self == Self.allCases.last }

    var next: OnboardingPage? { OnboardingPage(rawValue: rawValue + 1) }
    var previous: OnboardingPage? { OnboardingPage(rawValue: rawValue - 1) }

    /// Номер для индикатора «Шаг N из 5» (с единицы).
    var number: Int { rawValue + 1 }
    static var count: Int { allCases.count }
}

/// Правила и значения по умолчанию онбординга. Без UI — покрыты тестами.
enum OnboardingRules {

    static let maxNameLength = 40

    /// Имя без пробелов по краям, не длиннее `maxNameLength`.
    static func normalizedName(_ raw: String) -> String {
        String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxNameLength))
    }

    /// «Далее» на экране имени активна только при непустом имени.
    static func isValidName(_ raw: String) -> Bool {
        !normalizedName(raw).isEmpty
    }

    // MARK: Порог стрика (§9, экран 4)

    static let thresholdStep = 5
    static var defaultThreshold: Int { StreakRules().threshold }
    static var thresholdRange: ClosedRange<Int> { StreakRules.thresholdRange }

    /// Значение слайдера → порог: шаг 5, в пределах 50…100.
    static func snappedThreshold(_ value: Double) -> Int {
        let stepped = Int((value / Double(thresholdStep)).rounded()) * thresholdStep
        return min(max(stepped, thresholdRange.lowerBound), thresholdRange.upperBound)
    }

    // MARK: Цели (экран 5)

    static let defaultPhoneLimitMinutes = 4 * 60
    static let defaultFocusGoalMinutes = 2 * 60
    /// Барабан: часы 0…16, минуты шагом 5.
    static let goalMaxHours = 16
    static let goalMinuteStep = 5
}
