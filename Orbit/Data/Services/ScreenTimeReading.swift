import Foundation

/// Экранное время за день (§4.4, §12.4): ручное значение важнее автоматического.
/// Чистая логика над полями `ScreenTimeDay` — без SwiftData.
struct ScreenTimeReading: Equatable, Sendable {

    /// Что показывать подписью источника.
    enum DisplaySource: String, Sendable {
        /// Авто-подсчёт (приблизительно, «≈»).
        case auto
        /// Введено вручную барабаном.
        case manual
    }

    var autoMinutes: Int?
    var manualMinutes: Int?

    /// Предел ручного ввода: барабан 0–23 ч, 0–59 мин.
    static let maxManualMinutes = 23 * 60 + 59

    init(autoMinutes: Int? = nil, manualMinutes: Int? = nil) {
        self.autoMinutes = autoMinutes.map { max($0, 0) }
        self.manualMinutes = manualMinutes.map(Self.clampManual)
    }

    static func clampManual(_ minutes: Int) -> Int {
        min(max(minutes, 0), maxManualMinutes)
    }

    /// Ручное важнее авто.
    var effectiveMinutes: Int? { manualMinutes ?? autoMinutes }

    var displaySource: DisplaySource? {
        if manualMinutes != nil { return .manual }
        if autoMinutes != nil { return .auto }
        return nil
    }

    /// Что записать в `ScreenTimeDay.source`: оба значения — `mixed`, только ручное — `manual`, иначе `auto`.
    var storedSource: ScreenTimeSource {
        switch (autoMinutes, manualMinutes) {
        case (.some, .some): return .mixed
        case (.none, .some): return .manual
        default: return .auto
        }
    }

    var hasManual: Bool { manualMinutes != nil }

    /// «Сохранить» в листе барабана.
    mutating func setManual(_ minutes: Int) {
        manualMinutes = Self.clampManual(minutes)
    }

    /// «Сбросить на авто».
    mutating func resetToAuto() {
        manualMinutes = nil
    }

    /// Доля от лимита для мини-полоски, 0…1.
    func limitFraction(limitMinutes: Int) -> Double {
        guard let value = effectiveMinutes, limitMinutes > 0 else { return 0 }
        return min(Double(value) / Double(limitMinutes), 1)
    }

    /// Лимит превышен (строго больше).
    func isOverLimit(limitMinutes: Int) -> Bool {
        guard let value = effectiveMinutes, limitMinutes > 0 else { return false }
        return value > limitMinutes
    }
}
