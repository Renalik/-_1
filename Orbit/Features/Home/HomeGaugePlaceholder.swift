import SwiftUI

/// Место под прогресс-бар 270° (§4.2): ~72 % ширины экрана, по центру, вырез вниз.
/// Заглушка до подэтапа 2.3 — только трек дуги, чтобы вёрстка главной не прыгнула.
struct HomeGaugePlaceholder: View {
    @Environment(\.theme) private var theme

    /// Дуга 270°: от 135° до 405° по часовой (0° = 3 часа).
    static let arcFraction: CGFloat = 0.75
    static let startAngle: Angle = .degrees(135)

    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: Self.arcFraction)
                .rotation(Self.startAngle)
                .stroke(theme.color(for: .homeGauge, default: theme.textPrimary).color.opacity(Opacity.track),
                        style: StrokeStyle(lineWidth: Sizes.gaugePlaceholderLineWidth, lineCap: .round))
                .padding(Sizes.gaugePlaceholderLineWidth / 2)

            Text(loc: "home.gauge.placeholder")
                .font(.footnote)
                .foregroundStyle(theme.textSecondary.color)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Sizes.gaugePlaceholderLineWidth * 2)
        }
        .aspectRatio(1, contentMode: .fit)
        .containerRelativeFrame(.horizontal) { width, _ in width * Sizes.gaugeWidthFraction }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Gauge-заглушка — светлая") {
    ScrollView { HomeGaugePlaceholder() }
        .background { ThemedBackground() }
        .environment(\.theme, BuiltInThemes.claudeLight)
}

#Preview("Gauge-заглушка — тёмная") {
    ScrollView { HomeGaugePlaceholder() }
        .background { ThemedBackground() }
        .environment(\.theme, BuiltInThemes.midnight)
        .preferredColorScheme(.dark)
}
