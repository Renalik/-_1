import SwiftUI

/// Огонёк стрика (§9) — пока простой анимированный: мерцает через `TimelineView`,
/// градиент снизу светлее, сверху темнее. Полноценные уровни, трещина и эффекты — подэтап 4.6
/// (меняется только реализация этого вью, интерфейс остаётся).
struct StreakFlameView: View {
    /// 0…1: размер и яркость свечения (на онбординге растёт вместе с порогом).
    var intensity: Double = 1
    /// Потухший (серый) огонёк.
    var isExtinguished = false

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion || isExtinguished)) { context in
            let t = (reduceMotion || isExtinguished) ? 0 : context.date.timeIntervalSinceReferenceDate
            let flicker = CGFloat(sin(t * 7.1) * 0.55 + sin(t * 11.3) * 0.3)
            let breath = 1 + CGFloat(sin(t * 4.7)) * 0.03
            let level = CGFloat(0.7 + 0.3 * min(max(intensity, 0), 1))

            ZStack(alignment: .bottom) {
                FlameShape(flicker: flicker)
                    .fill(LinearGradient(colors: outerColors, startPoint: .bottom, endPoint: .top))
                FlameShape(flicker: -flicker * 0.7)
                    .fill(LinearGradient(colors: coreColors, startPoint: .bottom, endPoint: .top))
                    .scaleEffect(x: 0.5, y: 0.55, anchor: .bottom)
                    .opacity(isExtinguished ? 0 : 1)
            }
            .scaleEffect(x: level, y: level * breath, anchor: .bottom)
            .shadow(color: glowColor.opacity(isExtinguished ? 0 : FlameTokens.glowOpacity * level),
                    radius: Spacing.l * level)
        }
        .accessibilityElement()
        .accessibilityLabel(Text(loc: "streak.flame"))
    }

    private var outerColors: [Color] {
        isExtinguished
            ? [theme.textSecondary.color, theme.textSecondary.color.opacity(0.6)]
            : FlameTokens.base.map(\.color)
    }

    private var coreColors: [Color] { FlameTokens.core.map(\.color) }

    private var glowColor: Color { FlameTokens.base[1].color }
}

/// Капля пламени. `flicker` −1…1 качает кончик и бока.
struct FlameShape: Shape {
    var flicker: CGFloat

    var animatableData: CGFloat {
        get { flicker }
        set { flicker = newValue }
    }

    func path(in r: CGRect) -> Path {
        let w = r.width, h = r.height
        let sway = flicker * w * 0.08
        let tip = CGPoint(x: r.midX + sway, y: r.minY)
        var p = Path()
        p.move(to: tip)
        p.addCurve(to: CGPoint(x: r.maxX - w * 0.04, y: r.minY + h * 0.66),
                   control1: CGPoint(x: r.midX + w * 0.14 + sway, y: r.minY + h * 0.24),
                   control2: CGPoint(x: r.maxX + sway * 0.3, y: r.minY + h * 0.40))
        p.addCurve(to: CGPoint(x: r.midX, y: r.maxY),
                   control1: CGPoint(x: r.maxX - w * 0.02, y: r.minY + h * 0.90),
                   control2: CGPoint(x: r.midX + w * 0.30, y: r.maxY))
        p.addCurve(to: CGPoint(x: r.minX + w * 0.04, y: r.minY + h * 0.66),
                   control1: CGPoint(x: r.midX - w * 0.30, y: r.maxY),
                   control2: CGPoint(x: r.minX + w * 0.02, y: r.minY + h * 0.90))
        p.addCurve(to: tip,
                   control1: CGPoint(x: r.minX - sway * 0.3, y: r.minY + h * 0.40),
                   control2: CGPoint(x: r.midX - w * 0.14 + sway, y: r.minY + h * 0.24))
        p.closeSubpath()
        return p
    }
}

#Preview("Огонёк") {
    HStack(spacing: Spacing.xl) {
        StreakFlameView(intensity: 0.2)
        StreakFlameView(intensity: 1)
        StreakFlameView(isExtinguished: true)
    }
    .frame(height: Sizes.onboardingFlame.height)
    .padding()
    .environment(\.theme, BuiltInThemes.claudeLight)
}

#Preview("Огонёк — тёмная") {
    StreakFlameView(intensity: 0.7)
        .frame(width: Sizes.onboardingFlame.width, height: Sizes.onboardingFlame.height)
        .padding()
        .background(BuiltInThemes.midnight.background.primaryColor.color)
        .environment(\.theme, BuiltInThemes.midnight)
        .preferredColorScheme(.dark)
}
