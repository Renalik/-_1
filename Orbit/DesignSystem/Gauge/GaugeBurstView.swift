import SwiftUI

/// Вспышка частиц из головы дуги при 100 % дня (§4.2). Общая для всех стилей.
/// Запускается сменой `trigger`; при «Уменьшении движения» не рисуется (остаются хаптика и звук).
struct GaugeBurstView: View {
    /// Каждое изменение — новая вспышка.
    let trigger: Int
    /// Точка вылета в координатах квадрата прогресс-бара.
    let origin: CGPoint
    let side: CGFloat
    let colors: [HexColor]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var startedAt: Date?
    @State private var particles: [GaugeBurstParticle] = []

    /// Поле шире квадрата, чтобы частицы у края не обрезались.
    private var margin: CGFloat { GaugeTokens.burstDistance.upperBound + GaugeTokens.burstParticleSize.upperBound }

    var body: some View {
        ZStack {
            if let startedAt, !reduceMotion {
                TimelineView(.animation) { context in
                    let elapsed = context.date.timeIntervalSince(startedAt)
                    Canvas { canvas, _ in
                        draw(in: &canvas, elapsed: elapsed)
                    }
                }
                .frame(width: side + margin * 2, height: side + margin * 2)
            }
        }
        .frame(width: side, height: side)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: trigger) {
            guard !reduceMotion else { return }
            particles = (0..<GaugeTokens.burstParticleCount).map { _ in GaugeBurstParticle.random(colorCount: colors.count) }
            startedAt = Date()
        }
        .task(id: startedAt) {
            guard startedAt != nil else { return }
            try? await Task.sleep(for: .seconds(GaugeTokens.burstDuration))
            startedAt = nil
        }
    }

    private func draw(in canvas: inout GraphicsContext, elapsed: TimeInterval) {
        let t = elapsed / GaugeTokens.burstDuration
        guard t < 1 else { return }
        let center = CGPoint(x: origin.x + margin, y: origin.y + margin)

        // Короткая белая вспышка в точке головы.
        let flashT = min(t / 0.35, 1)
        let flashSize = GaugeTokens.burstFlashSize * CGFloat(0.4 + 0.6 * flashT)
        let flashRect = CGRect(x: center.x - flashSize / 2, y: center.y - flashSize / 2, width: flashSize, height: flashSize)
        canvas.fill(Path(ellipseIn: flashRect),
                    with: .radialGradient(Gradient(colors: [GaugeTokens.headColor.color.opacity(0.9 * (1 - flashT)),
                                                            GaugeTokens.headColor.color.opacity(0)]),
                                          center: center, startRadius: 0, endRadius: flashSize / 2))

        for particle in particles {
            let frame = particle.frame(at: t)
            let color = particle.colorIndex < colors.count ? colors[particle.colorIndex] : GaugeTokens.headColor
            let size = particle.size * frame.scale
            let point = CGPoint(x: center.x + frame.offset.width, y: center.y + frame.offset.height)
            let rect = CGRect(x: point.x - size / 2, y: point.y - size / 2, width: size, height: size)
            var ctx = canvas
            ctx.opacity = frame.opacity
            ctx.addFilter(.shadow(color: color.color.opacity(0.8), radius: size))
            ctx.fill(Path(ellipseIn: rect), with: .color(color.color))
        }
    }
}

/// Частица вспышки: разлёт с замедлением, лёгкая гравитация, затухание. Чистая математика.
struct GaugeBurstParticle: Sendable {
    /// Направление, радианы.
    var angle: Double
    /// Дальность разлёта, pt.
    var distance: CGFloat
    var size: CGFloat
    /// Индекс цвета; за пределами палитры — белая искра.
    var colorIndex: Int
    /// Доля времени, через которую частица начинает гаснуть.
    var fadeStart: Double

    struct Frame {
        var offset: CGSize
        var opacity: Double
        var scale: CGFloat
    }

    static func random(colorCount: Int) -> GaugeBurstParticle {
        GaugeBurstParticle(angle: .random(in: 0..<(2 * .pi)),
                           distance: .random(in: GaugeTokens.burstDistance),
                           size: .random(in: GaugeTokens.burstParticleSize),
                           colorIndex: .random(in: 0...(colorCount + 1)),
                           fadeStart: .random(in: 0.35...0.65))
    }

    /// Положение на доле времени `t` 0…1: ease-out по дальности + падение вниз к концу.
    func frame(at t: Double) -> Frame {
        let t = min(max(t, 0), 1)
        let eased = 1 - pow(1 - t, 3)
        let gravity = CGFloat(t * t) * distance * 0.35
        let offset = CGSize(width: CGFloat(cos(angle)) * distance * CGFloat(eased),
                            height: CGFloat(sin(angle)) * distance * CGFloat(eased) + gravity)
        let opacity = t < fadeStart ? 1 : max(1 - (t - fadeStart) / (1 - fadeStart), 0)
        let scale = CGFloat(1 - 0.5 * t)
        return Frame(offset: offset, opacity: opacity, scale: scale)
    }
}
