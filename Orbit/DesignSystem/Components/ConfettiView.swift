import SwiftUI

/// Конфетти поверх экрана (финал онбординга, позже — 100 % дня).
/// Цвета — из темы (кольца, диаграммы, акцент). При «Уменьшении движения» не рисуется.
struct ConfettiView: View {
    var duration: TimeInterval = 3.2
    var particleCount = 140

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var particles: [ConfettiParticle] = []

    var body: some View {
        if !reduceMotion {
            TimelineView(.animation) { context in
                let elapsed = context.date.timeIntervalSince(start)
                Canvas { canvas, size in
                    guard elapsed < duration else { return }
                    let palette = colors
                    let fade = min(max((duration - elapsed) / 0.8, 0), 1)
                    for particle in particles {
                        let frame = particle.frame(at: elapsed, in: size)
                        guard frame.position.y < size.height + 40 else { continue }
                        var ctx = canvas
                        ctx.opacity = fade
                        ctx.translateBy(x: frame.position.x, y: frame.position.y)
                        ctx.rotate(by: .radians(frame.rotation))
                        // Вращение «лепестка» вокруг своей оси — сжатие по ширине.
                        ctx.scaleBy(x: frame.flip, y: 1)
                        let rect = CGRect(x: -particle.size.width / 2, y: -particle.size.height / 2,
                                          width: particle.size.width, height: particle.size.height)
                        let color = palette[particle.colorIndex % max(palette.count, 1)]
                        let path = particle.isRound ? Path(ellipseIn: rect)
                                                    : Path(roundedRect: rect, cornerRadius: 1.5)
                        ctx.fill(path, with: .color(color))
                    }
                }
            }
            .allowsHitTesting(false)
            .ignoresSafeArea()
            .accessibilityHidden(true)
            .onAppear {
                start = Date()
                particles = (0..<particleCount).map { _ in ConfettiParticle.random() }
            }
        }
    }

    private var colors: [Color] {
        let hexes = theme.chartColors + [theme.accent, theme.ringTasks[1], theme.ringPhone[1], theme.ringFocus[1]]
        return hexes.map(\.color)
    }
}

/// Одна частица: вылет из верхней части экрана веером, гравитация, сопротивление воздуха.
struct ConfettiParticle: Sendable {
    var origin: CGPoint          // доли экрана
    var velocity: CGVector       // доли экрана в секунду
    var spin: Double             // рад/с
    var flipSpeed: Double        // рад/с
    var size: CGSize
    var colorIndex: Int
    var isRound: Bool

    struct Frame {
        var position: CGPoint
        var rotation: Double
        var flip: CGFloat
    }

    static func random() -> ConfettiParticle {
        ConfettiParticle(
            origin: CGPoint(x: .random(in: 0.1...0.9), y: .random(in: -0.15...0.05)),
            velocity: CGVector(dx: .random(in: -0.25...0.25), dy: .random(in: -0.45...0.05)),
            spin: .random(in: -6...6),
            flipSpeed: .random(in: 4...10),
            size: CGSize(width: .random(in: 6...10), height: .random(in: 8...14)),
            colorIndex: .random(in: 0..<16),
            isRound: Int.random(in: 0..<5) == 0
        )
    }

    func frame(at t: TimeInterval, in size: CGSize) -> Frame {
        let gravity = 0.9      // доли экрана / с²
        let drag = 0.6
        let damp = (1 - exp(-drag * t)) / drag
        let x: Double = Double(origin.x) + Double(velocity.dx) * damp + sin(t * 2 + spin) * 0.015
        let y: Double = Double(origin.y) + Double(velocity.dy) * damp + 0.5 * gravity * t * t * 0.6
        return Frame(position: CGPoint(x: x * Double(size.width), y: y * Double(size.height)),
                     rotation: spin * t,
                     flip: CGFloat(cos(flipSpeed * t)))
    }
}

#Preview("Конфетти") {
    ZStack {
        ThemedBackground()
        ConfettiView()
    }
    .environment(\.theme, BuiltInThemes.claudeLight)
}

#Preview("Конфетти — тёмная") {
    ZStack {
        ThemedBackground()
        ConfettiView()
    }
    .environment(\.theme, BuiltInThemes.neon)
    .preferredColorScheme(.dark)
}
