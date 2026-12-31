import SwiftUI
import Combine

/// Анимированный mesh-градиент из цветов темы (онбординг, §13).
/// Медленно «дышит»; при «Уменьшении движения» и в энергосбережении — неподвижный (§14).
/// При смене темы перекрашивается плавно.
struct AnimatedMeshBackground: View {
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    private var isStatic: Bool { reduceMotion || lowPower }

    var body: some View {
        let colors = MeshPalette.colors(for: theme).map(\.color)
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: isStatic)) { context in
            let time = isStatic ? 0 : context.date.timeIntervalSinceReferenceDate
            MeshGradient(width: 3, height: 3,
                         points: MeshPalette.points(time: time, amplitude: isStatic ? 0 : 0.12),
                         colors: colors,
                         smoothsColors: true)
        }
        .ignoresSafeArea()
        .animation(Motion.standard(reduceMotion: reduceMotion), value: theme)
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)
            .receive(on: DispatchQueue.main)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .accessibilityHidden(true)
    }
}

#Preview("Mesh — светлая") {
    AnimatedMeshBackground()
        .environment(\.theme, BuiltInThemes.sakura)
}

#Preview("Mesh — тёмная") {
    AnimatedMeshBackground()
        .environment(\.theme, BuiltInThemes.aurora)
        .preferredColorScheme(.dark)
}
