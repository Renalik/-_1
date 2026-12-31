import Foundation

/// Цвета прогресс-бара из темы (§4.2): `ringTasks` или `blockOverrides[.homeGauge]`.
struct GaugePalette: Equatable, Sendable {
    /// Градиент заполнения [начало, конец].
    var fill: [HexColor]
    /// Трек: `textPrimary` 8 % (§10.1).
    var track: HexColor
    var textPrimary: HexColor
    var textSecondary: HexColor
    var isDark: Bool

    init(theme: Theme) {
        if let override = theme.override(for: .homeGauge) {
            fill = Theme.pair([override], fallback: override)
        } else {
            fill = Theme.pair(theme.ringTasks, fallback: theme.accent)
        }
        track = theme.textPrimary.withAlpha(theme.textPrimary.alpha * Opacity.track)
        textPrimary = theme.textPrimary
        textSecondary = theme.textSecondary
        isDark = theme.isDark
    }

    var start: HexColor { fill[0] }
    var end: HexColor { fill[fill.count - 1] }

    /// Цвет заполнения в точке `t` 0…1 вдоль дуги.
    func fillColor(at t: Double) -> HexColor { start.mixed(with: end, amount: t) }
}
