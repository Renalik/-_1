import Foundation

/// Цвета анимированного mesh-градиента (онбординг, §13), выведенные из темы:
/// фон темы, слегка подкрашенный акцентом и цветами колец. Свои цвета не вводятся.
enum MeshPalette {

    /// 9 цветов сетки 3×3 (построчно).
    static func colors(for theme: Theme) -> [HexColor] {
        let bg = theme.background.primaryColor
        let strength = theme.isDark ? 0.38 : 0.28
        let tasks = theme.ringTasks.first ?? theme.accent
        let phone = theme.ringPhone.first ?? theme.accent
        let focus = theme.ringFocus.first ?? theme.accent
        let accent = theme.accent
        return [
            bg.mixed(with: tasks, amount: strength * 0.7), bg, bg.mixed(with: focus, amount: strength * 0.5),
            bg.mixed(with: phone, amount: strength * 0.6), bg.mixed(with: accent, amount: strength), bg,
            bg, bg.mixed(with: focus, amount: strength * 0.8), bg.mixed(with: accent, amount: strength * 0.7),
        ]
    }

    /// Точки сетки 3×3 в момент `time` (секунды): углы неподвижны, края скользят вдоль своей стороны,
    /// центр плавает. Амплитуда `amplitude` в долях экрана.
    static func points(time: Double, amplitude: Float = 0.12) -> [SIMD2<Float>] {
        func wave(_ speed: Double, _ phase: Double) -> Float { Float(sin(time * speed + phase)) * amplitude }
        return [
            [0, 0], [0.5 + wave(0.42, 0), 0], [1, 0],
            [0, 0.5 + wave(0.37, 1.3)], [0.5 + wave(0.31, 2.1), 0.5 + wave(0.29, 0.7)], [1, 0.5 + wave(0.33, 3.4)],
            [0, 1], [0.5 + wave(0.39, 4.2), 1], [1, 1],
        ]
    }
}
