import SwiftUI

/// Стиль 2 «Стекло» (§10.1):
/// - дуга-трубка 28 pt из настоящего Liquid Glass (`glassEffect` в форме дуги): преломление фона
///   даёт система, блик сверху — своя тонкая линия у внешнего края;
/// - внутри трубки «жидкость» цвета `ringTasks`, заполняет до прогресса;
/// - на голове жидкости лёгкая волна (синусоида, амплитуда 2 pt, бежит по времени);
/// - при изменении прогресса жидкость «доливается» с пружиной и маленьким пузырьком.
struct GlassGaugeStyle: OrbitGaugeStyle {
    var lineWidth: CGFloat { GaugeTokens.glassLineWidth }

    func makeBody(configuration: OrbitGaugeConfiguration) -> some View {
        GlassGaugeBody(configuration: configuration)
    }
}

private struct GlassGaugeBody: View {
    let configuration: OrbitGaugeConfiguration

    @State private var bubbleTrigger = 0
    @State private var lastBubbleAt: TimeInterval?

    private var geometry: GaugeGeometry { configuration.geometry }
    private var palette: GaugePalette { configuration.palette }
    private var isFreeDay: Bool { configuration.state.mode.isFreeDay }

    var body: some View {
        let reduceMotion = configuration.reduceMotion
        ZStack {
            // Свободный день: «дышащее» свечение под трубкой — стекло его преломляет.
            if isFreeDay {
                GaugeFreeDayGlow(geometry: geometry, palette: palette, animated: configuration.allowsAmbientMotion)
                    .transition(.opacity)
            }

            GaugeGlassTube(geometry: geometry, theme: configuration.theme)

            GaugeGlassLiquid(progress: configuration.progress, geometry: geometry, palette: palette,
                             waving: configuration.allowsAmbientMotion)
                // Любое изменение прогресса — «долив» пружиной (и ход времени, и смена задачи).
                // Без анимации (первый показ) и при «Уменьшении движения» решает контейнер.
                .transaction(value: configuration.progress) { transaction in
                    guard !reduceMotion, transaction.animation != nil else { return }
                    transaction.animation = Motion.gaugePour
                }

            GaugeGlassBubble(trigger: bubbleTrigger, progress: configuration.progress, geometry: geometry)

            GaugeGlassHighlight(geometry: geometry)
        }
        .frame(width: geometry.side, height: geometry.side)
        .accessibilityHidden(true)
        .onChange(of: configuration.progress) { old, new in
            guard configuration.allowsAmbientMotion, !isFreeDay else { return }
            let now = Date.timeIntervalSinceReferenceDate
            guard GaugeBubblePolicy.shouldSpawn(previous: old, current: new, lastSpawn: lastBubbleAt, now: now,
                                                minInterval: GaugeTokens.glassBubbleMinInterval) else { return }
            lastBubbleAt = now
            bubbleTrigger += 1
        }
    }
}

// MARK: - Трубка

/// Контур трубки: дуга 270° толщиной `lineWidth` со скруглёнными концами — форма для `glassEffect`.
struct GaugeTubeShape: Shape {
    let geometry: GaugeGeometry

    func path(in rect: CGRect) -> Path {
        GaugeArcShape(geometry: geometry).path(in: rect)
            .strokedPath(StrokeStyle(lineWidth: geometry.lineWidth, lineCap: .round))
    }
}

/// Стеклянная трубка: настоящий Liquid Glass в форме дуги (тонировка — из темы, как у карточек).
/// Стиль «Стекло» всегда стеклянный, даже если блоки темы — сплошная заливка.
private struct GaugeGlassTube: View {
    let geometry: GaugeGeometry
    let theme: Theme

    var body: some View {
        Color.clear
            .frame(width: geometry.side, height: geometry.side)
            .glassEffect(glass, in: GaugeTubeShape(geometry: geometry))
    }

    private var glass: Glass {
        if let tint = theme.glassTint, theme.glassTintOpacity > 0 {
            return Glass.regular.tint(tint.color.opacity(theme.glassTintOpacity))
        }
        return Glass.regular
    }
}

/// Блик сверху: тонкая светлая линия у внешнего края трубки, ярче всего наверху, к низу исчезает.
/// Лежит поверх жидкости — так она выглядит налитой внутрь стекла.
private struct GaugeGlassHighlight: View {
    let geometry: GaugeGeometry

    var body: some View {
        let radius = geometry.radius + geometry.lineWidth / 2 - GaugeTokens.glassHighlightInset
        let light = GaugeTokens.glassLightColor.color
        GaugeArcShape(geometry: geometry, radius: radius)
            .stroke(LinearGradient(stops: [
                        .init(color: light.opacity(GaugeTokens.glassHighlightOpacity), location: 0),
                        .init(color: light.opacity(0), location: GaugeTokens.glassHighlightFade),
                    ], startPoint: .top, endPoint: .bottom),
                    style: StrokeStyle(lineWidth: GaugeTokens.glassHighlightWidth, lineCap: .round))
            .frame(width: geometry.side, height: geometry.side)
            .allowsHitTesting(false)
    }
}

// MARK: - Жидкость

/// «Жидкость» внутри трубки 0…`progress`: градиент `ringTasks` вдоль налитой части, круглое дно у начала,
/// волна на голове и тонкий глянец. Анимируется вдоль дуги через `Animatable`.
///
/// Как у «Ореола», рисуется в локальных углах от 0° и поворачивается на 135°: у `AngularGradient`
/// нет перехода через 360°, а цвет за пределами диапазона углов не определён.
struct GaugeGlassLiquid: View, Animatable {
    var progress: Double
    let geometry: GaugeGeometry
    let palette: GaugePalette
    /// Волна бежит (нет «Уменьшения движения» и энергосбережения); иначе застывает.
    let waving: Bool

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    private static let visibleThreshold = 0.0005

    var body: some View {
        // Пружина может на миг «перелить» за края — зажимаем.
        let p = min(max(progress, 0), 1)
        let sweep = GaugeGeometry.sweepDegrees * p
        let width = max(geometry.lineWidth - 2 * GaugeTokens.glassLiquidInset, 0)
        let radius = geometry.radius
        // Насколько волна выходит вперёд за голову, градусы (для диапазона градиента и глянца).
        let waveDegrees = Double(GaugeTokens.glassWaveAmplitude / max(radius - width / 2, 1)) * 180 / .pi
        let center = CGPoint(x: geometry.side / 2, y: geometry.side / 2)

        ZStack {
            if p > Self.visibleThreshold {
                TimelineView(.animation(minimumInterval: nil, paused: !waving)) { context in
                    let phase = waving
                        ? GaugeLiquidWave.phase(at: context.date.timeIntervalSinceReferenceDate,
                                                period: GaugeTokens.glassWavePeriod)
                        : 0
                    GaugeLiquidShape(sweepDegrees: sweep, phase: phase, radius: radius, width: width,
                                     amplitude: GaugeTokens.glassWaveAmplitude, samples: GaugeTokens.glassWaveSamples)
                        .fill(AngularGradient(gradient: Gradient(colors: [palette.start.color, palette.end.color]),
                                              center: .center,
                                              startAngle: .degrees(0),
                                              endAngle: .degrees(max(sweep + waveDegrees, 0.01))))
                }

                // Круглое дно у начала трубки — цветом начала.
                Circle()
                    .fill(palette.start.color)
                    .frame(width: width, height: width)
                    .position(x: center.x + radius, y: center.y)

                // Глянец: тонкая светлая линия ближе к внешнему краю, не доходит до волны.
                GaugeLocalArcShape(radius: radius + width / 4,
                                   sweepDegrees: max(sweep - waveDegrees * 3, 0))
                    .stroke(GaugeTokens.glassLightColor.color.opacity(GaugeTokens.glassSheenOpacity),
                            style: StrokeStyle(lineWidth: GaugeTokens.glassSheenWidth, lineCap: .round))
            }
        }
        .frame(width: geometry.side, height: geometry.side)
        .rotationEffect(.degrees(GaugeGeometry.startDegrees))
    }
}

/// Дуга от 0° до `sweepDegrees` заданного радиуса в локальных углах (до поворота на 135°).
private struct GaugeLocalArcShape: Shape {
    let radius: CGFloat
    var sweepDegrees: Double

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard sweepDegrees > 0 else { return path }
        path.addArc(center: CGPoint(x: rect.midX, y: rect.midY), radius: radius,
                    startAngle: .degrees(0), endAngle: .degrees(sweepDegrees), clockwise: false)
        return path
    }
}

/// Налитая часть трубки в локальных углах: плоское начало на 0°, внешняя дуга до головы,
/// голова — синусоида поперёк трубки (сдвиг вдоль дуги, `GaugeLiquidWave`), внутренняя дуга назад.
struct GaugeLiquidShape: Shape {
    var sweepDegrees: Double
    var phase: Double
    let radius: CGFloat
    /// Толщина жидкости поперёк трубки.
    let width: CGFloat
    let amplitude: CGFloat
    let samples: Int

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outer = radius + width / 2
        let inner = max(radius - width / 2, 0)
        let sweep = sweepDegrees * .pi / 180

        func point(_ r: CGFloat, _ angle: Double) -> CGPoint {
            CGPoint(x: center.x + r * CGFloat(cos(angle)), y: center.y + r * CGFloat(sin(angle)))
        }
        func ringRadius(_ across: Double) -> CGFloat { outer - (outer - inner) * CGFloat(across) }
        /// Угол поверхности в точке поперёк трубки: сдвиг волны (pt) переводится в угол на своём радиусе.
        func headAngle(_ across: Double) -> Double {
            let offset = GaugeLiquidWave.offset(across: across, phase: phase, amplitude: Double(amplitude))
            return max(sweep + offset / Double(max(ringRadius(across), 1)), 0)
        }

        var path = Path()
        path.move(to: point(inner, 0))
        path.addLine(to: point(outer, 0))
        path.addArc(center: center, radius: outer, startAngle: .radians(0), endAngle: .radians(headAngle(0)),
                    clockwise: false)
        let count = max(samples, 2)
        for i in 1...count {
            let across = Double(i) / Double(count)
            path.addLine(to: point(ringRadius(across), headAngle(across)))
        }
        path.addArc(center: center, radius: inner, startAngle: .radians(headAngle(1)), endAngle: .radians(0),
                    clockwise: true)
        path.closeSubpath()
        return path
    }
}

// MARK: - Пузырёк

/// Маленький пузырёк при доливе: рождается в жидкости чуть позади головы, всплывает к «верху» трубки
/// (внешнему краю), растёт и лопается. Запускается сменой `trigger`.
private struct GaugeGlassBubble: View {
    let trigger: Int
    let progress: Double
    let geometry: GaugeGeometry

    @State private var startedAt: Date?
    @State private var spawnProgress: Double = 0

    var body: some View {
        ZStack {
            if let startedAt {
                TimelineView(.animation) { context in
                    let t = context.date.timeIntervalSince(startedAt) / GaugeTokens.glassBubbleDuration
                    let motion = GaugeBubbleMotion.at(t)
                    bubble
                        .scaleEffect(motion.scale)
                        .opacity(motion.opacity)
                        .position(position(rise: motion.rise))
                }
            }
        }
        .frame(width: geometry.side, height: geometry.side)
        .allowsHitTesting(false)
        .onChange(of: trigger) {
            spawnProgress = progress
            startedAt = Date()
        }
        .task(id: startedAt) {
            guard startedAt != nil else { return }
            do {
                try await Task.sleep(for: .seconds(GaugeTokens.glassBubbleDuration))
                startedAt = nil
            } catch {}
        }
    }

    private var bubble: some View {
        let light = GaugeTokens.glassLightColor.color
        return Circle()
            .fill(light.opacity(GaugeTokens.glassBubbleFillOpacity))
            .overlay {
                Circle().stroke(light.opacity(GaugeTokens.glassBubbleStrokeOpacity),
                                lineWidth: GaugeTokens.glassBubbleLineWidth)
            }
            .frame(width: GaugeTokens.glassBubbleSize, height: GaugeTokens.glassBubbleSize)
    }

    private func position(rise: Double) -> CGPoint {
        let width = max(geometry.lineWidth - 2 * GaugeTokens.glassLiquidInset, 0)
        let margin = GaugeTokens.glassBubbleSize / 2 + 1
        let inner = geometry.radius - width / 2 + margin
        let outer = geometry.radius + width / 2 - margin
        let radius = inner + (outer - inner) * CGFloat(rise)
        let head = GaugeGeometry.degrees(for: spawnProgress)
        let degrees = max(head - GaugeTokens.glassBubbleTrailDegrees + GaugeTokens.glassBubbleDriftDegrees * rise,
                          GaugeGeometry.startDegrees)
        return geometry.point(atDegrees: degrees, radius: radius)
    }
}

// MARK: - Превью

#if DEBUG
#Preview("Стекло — текущая задача — светлая") {
    GaugePreview(state: GaugePreviewData.current, styleKind: .glass, theme: BuiltInThemes.claudeLight)
}
#Preview("Стекло — текущая задача — тёмная") {
    GaugePreview(state: GaugePreviewData.current, styleKind: .glass, theme: BuiltInThemes.midnight)
}
#Preview("Стекло — следующая — светлая") {
    GaugePreview(state: GaugePreviewData.upcoming, styleKind: .glass, theme: BuiltInThemes.sky)
}
#Preview("Стекло — следующая — тёмная") {
    GaugePreview(state: GaugePreviewData.upcoming, styleKind: .glass, theme: BuiltInThemes.claudeDark)
}
#Preview("Стекло — итог дня — светлая") {
    GaugePreview(state: GaugePreviewData.overview, styleKind: .glass, theme: BuiltInThemes.mint)
}
#Preview("Стекло — итог дня — тёмная") {
    GaugePreview(state: GaugePreviewData.overview, styleKind: .glass, theme: BuiltInThemes.neon)
}
#Preview("Стекло — свободный день — светлая") {
    GaugePreview(state: GaugePreviewData.freeDay, styleKind: .glass, theme: BuiltInThemes.claudeLight)
}
#Preview("Стекло — свободный день — тёмная") {
    GaugePreview(state: GaugePreviewData.freeDay, styleKind: .glass, theme: BuiltInThemes.midnight)
}
#Preview("Стекло — 100 % — тёмная") {
    GaugePreview(state: GaugePreviewData.complete, styleKind: .glass, theme: BuiltInThemes.aurora)
}
#Preview("Стекло — живое переключение — светлая") {
    GaugePlayground(styleKind: .glass, theme: BuiltInThemes.claudeLight)
}
#Preview("Стекло — живое переключение — тёмная") {
    GaugePlayground(styleKind: .glass, theme: BuiltInThemes.ember)
}
#endif
