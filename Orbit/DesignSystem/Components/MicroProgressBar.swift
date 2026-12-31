import SwiftUI

/// Тонкая полоска прогресса (блок «Статистика», лимит экранного времени §4.3–4.4):
/// трек `textPrimary` 8 % и заливка градиентом из пары цветов темы.
struct MicroProgressBar: View {
    /// 0…1.
    var fraction: Double
    var colors: [HexColor]
    var height: CGFloat = Sizes.microBarHeight

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let value = min(max(fraction, 0), 1)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(theme.textPrimary.color.opacity(Opacity.track))
                Capsule()
                    .fill(LinearGradient(gradient: theme.gradient(colors), startPoint: .leading, endPoint: .trailing))
                    // Ненулевое значение — хотя бы кружок, чтобы было видно, что прогресс есть.
                    .frame(width: value > 0 ? max(proxy.size.width * value, height) : 0)
            }
        }
        .frame(height: height)
        .animation(Motion.standard(reduceMotion: reduceMotion), value: fraction)
        .accessibilityHidden(true)
    }
}

#Preview("Полоски — светлая") {
    VStack(spacing: Spacing.m) {
        MicroProgressBar(fraction: 0, colors: BuiltInThemes.claudeLight.ringTasks)
        MicroProgressBar(fraction: 0.02, colors: BuiltInThemes.claudeLight.ringTasks)
        MicroProgressBar(fraction: 0.62, colors: BuiltInThemes.claudeLight.ringTasks)
        MicroProgressBar(fraction: 1, colors: BuiltInThemes.claudeLight.ringPhone)
    }
    .padding()
    .environment(\.theme, BuiltInThemes.claudeLight)
}

#Preview("Полоски — тёмная") {
    VStack(spacing: Spacing.m) {
        MicroProgressBar(fraction: 0.62, colors: BuiltInThemes.midnight.ringTasks)
        MicroProgressBar(fraction: 1, colors: BuiltInThemes.midnight.ringPhone)
    }
    .padding()
    .background(BuiltInThemes.midnight.background.primaryColor.color)
    .environment(\.theme, BuiltInThemes.midnight)
    .preferredColorScheme(.dark)
}
