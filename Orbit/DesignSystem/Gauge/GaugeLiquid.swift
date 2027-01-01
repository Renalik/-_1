import Foundation

/// Волна на голове «жидкости» стиля «Стекло» (§10.1-2): синусоида поперёк трубки,
/// амплитуда 2 pt, бежит по времени. Чистый тип — считается в тестах.
enum GaugeLiquidWave {
    /// Сдвиг поверхности вдоль дуги (pt) в точке поперёк трубки `across` 0…1
    /// (0 — внешний край, 1 — внутренний). На ширину трубки — одна полная волна.
    static func offset(across: Double, phase: Double, amplitude: Double) -> Double {
        amplitude * sin(2 * .pi * across + phase)
    }

    /// Фаза 0…2π в момент `time`: полный пробег волны за `period` секунд.
    static func phase(at time: TimeInterval, period: TimeInterval) -> Double {
        guard period > 0, time.isFinite else { return 0 }
        let t = time.truncatingRemainder(dividingBy: period)
        return 2 * .pi * (t < 0 ? t + period : t) / period
    }
}

/// Когда пускать пузырёк при «доливе» жидкости (§10.1-2): только при росте
/// (не при уменьшении и не при первом показе) и не чаще `minInterval`, чтобы короткие задачи,
/// у которых процент растёт раз в секунду, не превращались в газировку.
enum GaugeBubblePolicy {
    /// Рост меньше этого — погрешность, не долив.
    static let minimumRise = 0.0005

    static func shouldSpawn(previous: Double, current: Double,
                            lastSpawn: TimeInterval?, now: TimeInterval, minInterval: TimeInterval) -> Bool {
        guard previous.isFinite, current.isFinite, current - previous > minimumRise else { return false }
        guard let lastSpawn else { return true }
        // Допуск на погрешность Double: 10 − 8.8 не должно стать «меньше 1.2».
        return now - lastSpawn + 1e-9 >= minInterval
    }
}

/// Полёт пузырька: от внутренней стороны жидкости к внешней (к «верху» трубки), растёт, лопается.
/// `t` — доля времени жизни 0…1.
struct GaugeBubbleMotion: Equatable, Sendable {
    /// Радиальное положение: 0 — у внутреннего края жидкости, 1 — у внешнего.
    var rise: Double
    var scale: Double
    var opacity: Double

    /// Доля жизни, за которую пузырёк появляется.
    static let appearFraction = 0.2
    /// С какой доли жизни пузырёк лопается (растёт и тает).
    static let popFraction = 0.75

    static func at(_ t: Double) -> GaugeBubbleMotion {
        let t = min(max(t.isFinite ? t : 1, 0), 1)
        // Подъём с замедлением к концу (easeOut).
        let rise = 1 - (1 - t) * (1 - t)
        if t < appearFraction {
            let k = t / appearFraction
            return GaugeBubbleMotion(rise: rise, scale: 0.5 + 0.5 * k, opacity: k)
        }
        if t < popFraction {
            return GaugeBubbleMotion(rise: rise, scale: 1, opacity: 1)
        }
        let k = (t - popFraction) / (1 - popFraction)
        return GaugeBubbleMotion(rise: rise, scale: 1 + 0.35 * k, opacity: 1 - k)
    }
}
