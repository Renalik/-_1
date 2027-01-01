import SwiftUI

/// Стиль 1 «Ореол» (§10.1), по умолчанию.
/// - толстая дуга 22 pt со скруглёнными концами;
/// - трек — та же дуга, `textPrimary` 8 %;
/// - заполнение — `AngularGradient` от `ringTasks[0]` к `ringTasks[1]` вдоль дуги;
/// - свечение — копия заполнения под ним, `blur(18)`, 0.6 (на светлой теме 0.35);
/// - голова — белая светящаяся точка 10 pt с мягким пульсом 1 → 1.25 за 1.6 с;
/// - под всей дугой едва заметное отражение (тот же цвет, blur 40, 15 %).
struct HaloGaugeStyle: OrbitGaugeStyle {
    var lineWidth: CGFloat { GaugeTokens.haloLineWidth }

    func makeBody(configuration: OrbitGaugeConfiguration) -> some View {
        HaloGaugeBody(configuration: configuration)
    }
}

private struct HaloGaugeBody: View {
    let configuration: OrbitGaugeConfiguration

    private var geometry: GaugeGeometry { configuration.geometry }
    private var palette: GaugePalette { configuration.palette }
    private var isFreeDay: Bool { configuration.state.mode.isFreeDay }
    private var glowOpacity: Double {
        palette.isDark ? GaugeTokens.haloGlowOpacityDark : GaugeTokens.haloGlowOpacityLight
    }

    var body: some View {
        let side = geometry.side
        ZStack {
            // Отражение под всей дугой: перевёрнутая и сжатая копия заполнения, сильно размытая.
            GaugeFilledArc(progress: configuration.progress, geometry: geometry, palette: palette)
                .scaleEffect(x: 1, y: -GaugeTokens.haloReflectionScaleY, anchor: .bottom)
                .blur(radius: GaugeTokens.haloReflectionBlur)
                .opacity(GaugeTokens.haloReflectionOpacity)

            // Трек.
            GaugeArcShape(geometry: geometry)
                .stroke(palette.track.color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))

            if isFreeDay {
                GaugeFreeDayGlow(geometry: geometry, palette: palette,
                                 animated: configuration.allowsAmbientMotion)
                    .transition(.opacity)
            }

            // Свечение под заполнением.
            GaugeFilledArc(progress: configuration.progress, geometry: geometry, palette: palette)
                .blur(radius: GaugeTokens.haloGlowBlur)
                .opacity(glowOpacity)

            // Заполнение.
            GaugeFilledArc(progress: configuration.progress, geometry: geometry, palette: palette)

            if !isFreeDay {
                GaugeHead(progress: configuration.progress, geometry: geometry,
                          glow: palette.end, pulses: configuration.allowsAmbientMotion)
                    .transition(.opacity)
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }

    private var lineWidth: CGFloat { geometry.lineWidth }
}

// MARK: - Общие части дуги (переиспользуются стилями 2.4–2.5)

/// Дуга `from…to` (доли 0…1 от 270°) по средней линии геометрии. Анимируемая.
struct GaugeArcShape: Shape {
    var geometry: GaugeGeometry
    var from: Double = 0
    var to: Double = 1
    /// Другой радиус (блик «Стекла» у внешнего края); `nil` — средняя линия геометрии.
    var radius: CGFloat? = nil

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(from, to) }
        set { from = newValue.first; to = newValue.second }
    }

    func path(in rect: CGRect) -> Path {
        let start = GaugeGeometry.degrees(for: from)
        let end = GaugeGeometry.degrees(for: max(to, from))
        var path = Path()
        // Квадрат геометрии — по центру `rect`.
        let origin = CGPoint(x: rect.midX - geometry.side / 2, y: rect.midY - geometry.side / 2)
        let center = CGPoint(x: origin.x + geometry.center.x, y: origin.y + geometry.center.y)
        path.addArc(center: center, radius: radius ?? geometry.radius,
                    startAngle: .degrees(start), endAngle: .degrees(end), clockwise: false)
        return path
    }
}

/// Заполненная часть дуги 0…`progress` с градиентом вдоль неё и круглыми концами.
///
/// Градиент растянут на заполненную часть: в начале `fill[0]`, у головы `fill[1]` — так он виден целиком
/// при любом прогрессе. Сама дуга рисуется с плоскими концами, а круглые концы — отдельными кругами
/// своего цвета: у `AngularGradient` за пределами диапазона углов цвет не определён, и скругление
/// стыка у начала иначе окрасилось бы в цвет конца. Чтобы углы не переходили через 360°,
/// дуга строится от 0° и поворачивается на 135°.
struct GaugeFilledArc: View, Animatable {
    var progress: Double
    let geometry: GaugeGeometry
    let palette: GaugePalette

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    /// Меньше — не рисуем (иначе на нуле остаётся точка начала).
    private static let visibleThreshold = 0.0005

    var body: some View {
        let p = min(max(progress, 0), 1)
        let side = geometry.side
        let lineWidth = geometry.lineWidth
        let sweep = GaugeGeometry.sweepDegrees * p
        let localGeometry = LocalArc(geometry: geometry)

        ZStack {
            if p > Self.visibleThreshold {
                LocalArcShape(geometry: geometry, sweepDegrees: sweep)
                    .stroke(AngularGradient(gradient: Gradient(colors: [palette.start.color, palette.end.color]),
                                            center: .center,
                                            startAngle: .degrees(0),
                                            endAngle: .degrees(max(sweep, 0.01))),
                            style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                Circle()
                    .fill(palette.start.color)
                    .frame(width: lineWidth, height: lineWidth)
                    .position(localGeometry.point(atDegrees: 0))
                Circle()
                    .fill(palette.end.color)
                    .frame(width: lineWidth, height: lineWidth)
                    .position(localGeometry.point(atDegrees: sweep))
            }
        }
        .frame(width: side, height: side)
        .rotationEffect(.degrees(GaugeGeometry.startDegrees))
    }
}

/// Дуга от 0° до `sweepDegrees` в локальных углах (до поворота на 135°).
private struct LocalArcShape: Shape {
    let geometry: GaugeGeometry
    var sweepDegrees: Double

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addArc(center: CGPoint(x: rect.midX, y: rect.midY), radius: geometry.radius,
                    startAngle: .degrees(0), endAngle: .degrees(sweepDegrees), clockwise: false)
        return path
    }
}

/// Точки на дуге в локальных углах (0° = начало дуги).
private struct LocalArc {
    let geometry: GaugeGeometry
    func point(atDegrees degrees: Double) -> CGPoint {
        geometry.point(atDegrees: degrees, radius: geometry.radius)
    }
}

/// Голова дуги: белая светящаяся точка 10 pt с мягким пульсом (§10.1).
/// Положение анимируется вдоль дуги (а не по прямой) — через `Animatable`.
struct GaugeHead: View, Animatable {
    var progress: Double
    let geometry: GaugeGeometry
    let glow: HexColor
    let pulses: Bool

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        GaugeHeadDot(glow: glow, pulses: pulses)
            .position(geometry.point(for: progress))
            .frame(width: geometry.side, height: geometry.side)
    }
}

private struct GaugeHeadDot: View {
    let glow: HexColor
    let pulses: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !pulses)) { context in
            let scale = pulses ? Self.scale(at: context.date.timeIntervalSinceReferenceDate) : 1
            Circle()
                .fill(GaugeTokens.headColor.color)
                .frame(width: GaugeTokens.headDot, height: GaugeTokens.headDot)
                .shadow(color: glow.color.opacity(GaugeTokens.headGlowOpacity), radius: GaugeTokens.headGlowRadius)
                .shadow(color: GaugeTokens.headColor.color.opacity(GaugeTokens.headGlowOpacity / 2),
                        radius: GaugeTokens.headGlowRadius / 2)
                .scaleEffect(scale)
        }
    }

    /// 1 → 1.25 → 1 за период 1.6 с, плавно (косинус).
    static func scale(at time: TimeInterval) -> CGFloat {
        let phase = time.truncatingRemainder(dividingBy: GaugeTokens.headPulsePeriod) / GaugeTokens.headPulsePeriod
        let wave = (1 - cos(phase * 2 * .pi)) / 2
        return 1 + (GaugeTokens.headPulseScale - 1) * CGFloat(wave)
    }
}

/// «Свободный день»: пустая дуга с мягким «дышащим» свечением цвета заполнения.
struct GaugeFreeDayGlow: View {
    let geometry: GaugeGeometry
    let palette: GaugePalette
    let animated: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !animated)) { context in
            GaugeArcShape(geometry: geometry)
                .stroke(AngularGradient(gradient: Gradient(colors: [palette.start.color, palette.end.color,
                                                                     palette.start.color]),
                                        center: .center),
                        style: StrokeStyle(lineWidth: geometry.lineWidth, lineCap: .round))
                .blur(radius: GaugeTokens.haloGlowBlur)
                .opacity(opacity(at: context.date.timeIntervalSinceReferenceDate))
        }
        .frame(width: geometry.side, height: geometry.side)
    }

    private func opacity(at time: TimeInterval) -> Double {
        Self.breathingOpacity(at: time, animated: animated)
    }

    /// «Дыхание» свечения свободного дня (14–30 %, 4 с); общее для всех стилей.
    nonisolated static func breathingOpacity(at time: TimeInterval, animated: Bool) -> Double {
        let range = GaugeTokens.freeGlowOpacityRange
        guard animated else { return (range.lowerBound + range.upperBound) / 2 }
        let phase = time.truncatingRemainder(dividingBy: GaugeTokens.freeGlowBreathPeriod) / GaugeTokens.freeGlowBreathPeriod
        let wave = (1 - cos(phase * 2 * .pi)) / 2
        return range.lowerBound + (range.upperBound - range.lowerBound) * wave
    }
}
