import SwiftUI

/// Стиль 5 «Сегменты» (§10.1): дуга из капсул с зазором 4°, рисуется одним `Canvas`.
/// - день — по капсуле на задачу (больше 12 — 12 капсул с группами задач подряд);
/// - выполненная — залита цветом категории (без категории — градиент темы в этом месте);
/// - частичная — залита на свой процент; пропущенная — незаполненная часть заштрихована;
/// - текущая задача — 12 капсул по её времени: текущая заливается плавно, по залитому бежит shimmer;
/// - «Свободный день» — 12 пустых капсул с мягким «дыханием».
///
/// Заполнения капсул анимируются вектором: выполнили задачу — капсула заливается той же пружиной,
/// что и остальной прибор. У текущей задачи капсулы считаются из анимируемого `progress`,
/// поэтому заливаются по очереди, а не все сразу.
struct SegmentsGaugeStyle: OrbitGaugeStyle {
    var lineWidth: CGFloat { GaugeTokens.segmentsLineWidth }

    func makeBody(configuration: OrbitGaugeConfiguration) -> some View {
        let layout = GaugeSegmentLayout.make(state: configuration.state, progress: configuration.progress)
        SegmentsGaugeBody(configuration: configuration, layout: layout,
                          progress: configuration.progress,
                          fills: GaugeFillVector(layout.slots.map(\.fill)))
    }
}

extension GaugeFillVector: VectorArithmetic {}

private struct SegmentsGaugeBody: View, Animatable {
    let configuration: OrbitGaugeConfiguration
    let layout: GaugeSegmentLayout
    var progress: Double
    var fills: GaugeFillVector

    var animatableData: AnimatablePair<Double, GaugeFillVector> {
        get { AnimatablePair(progress, fills) }
        set { progress = newValue.first; fills = newValue.second }
    }

    private var geometry: GaugeGeometry { configuration.geometry }
    private var palette: GaugePalette { configuration.palette }

    /// Капсулы с анимированными заполнениями.
    private var slots: [GaugeSegmentSlot] {
        if case .currentTask = configuration.state.mode {
            let color = layout.slots.first?.color
            return GaugeSegmentLayout.timeSlots(progress: progress, color: color)
        }
        return layout.slots.enumerated().map { index, slot in
            var slot = slot
            slot.fill = min(max(fills[index], 0), 1)
            return slot
        }
    }

    /// Кадры нужны только под shimmer или «дыхание»; иначе холст перерисовывается лишь при изменениях.
    private var needsFrames: Bool {
        guard configuration.allowsAmbientMotion else { return false }
        return layout.isFreeDay || layout.slots.contains { $0.isCurrent && $0.fill > 0 }
    }

    var body: some View {
        let side = geometry.side
        let margin = GaugeTokens.segmentsCanvasMargin
        let slots = slots
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !needsFrames)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            Canvas { canvas, size in
                SegmentsPainter(geometry: geometry, palette: palette, slots: slots,
                                isFreeDay: layout.isFreeDay, time: time,
                                animated: configuration.allowsAmbientMotion,
                                center: CGPoint(x: size.width / 2, y: size.height / 2))
                    .paint(in: &canvas)
            }
        }
        .frame(width: side + margin * 2, height: side + margin * 2)
        .frame(width: side, height: side)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Рисование капсул: чистая функция от состояния и времени кадра.
private struct SegmentsPainter {
    let geometry: GaugeGeometry
    let palette: GaugePalette
    let slots: [GaugeSegmentSlot]
    let isFreeDay: Bool
    let time: TimeInterval
    let animated: Bool
    let center: CGPoint

    private var lineWidth: CGFloat { GaugeTokens.segmentsLineWidth }
    private var radius: CGFloat { geometry.radius }
    private var spans: [ClosedRange<Double>] { GaugeSegmentLayout.spans(count: slots.count) }

    func paint(in canvas: inout GraphicsContext) {
        let spans = spans
        let capsules = spans.map(capsule)

        // Треки.
        for path in capsules {
            canvas.fill(path, with: .color(palette.track.color))
        }

        if isFreeDay {
            paintBreathing(capsules: capsules, spans: spans, in: &canvas)
            return
        }

        // Свечение под заливкой.
        let glowOpacity = palette.isDark ? GaugeTokens.segmentsGlowOpacityDark : GaugeTokens.segmentsGlowOpacityLight
        canvas.drawLayer { layer in
            layer.addFilter(.blur(radius: GaugeTokens.segmentsGlowBlur))
            layer.opacity = glowOpacity
            paintFills(capsules: capsules, spans: spans, in: &layer)
        }

        paintFills(capsules: capsules, spans: spans, in: &canvas)

        for index in slots.indices {
            let slot = slots[index]
            if slot.isMissed && slot.fill < 1 {
                paintHatch(capsule: capsules[index], span: spans[index], fill: slot.fill, in: &canvas)
            }
            if slot.isCurrent && slot.fill > 0 && animated {
                paintShimmer(capsule: capsules[index], span: spans[index], fill: slot.fill, in: &canvas)
            }
        }
    }

    // MARK: Слои

    private func paintFills(capsules: [Path], spans: [ClosedRange<Double>], in canvas: inout GraphicsContext) {
        for index in slots.indices where slots[index].fill > 0 {
            let span = spans[index]
            let end = GaugeSegmentLayout.fillEnd(in: span, fill: slots[index].fill)
            canvas.drawLayer { layer in
                layer.clip(to: capsules[index])
                layer.fill(wedge(from: span.lowerBound, to: end), with: .color(color(of: index, span: span)))
            }
        }
    }

    /// Незаполненная часть пропущенной капсулы — диагональная штриховка.
    private func paintHatch(capsule: Path, span: ClosedRange<Double>, fill: Double, in canvas: inout GraphicsContext) {
        let start = GaugeSegmentLayout.fillEnd(in: span, fill: fill)
        let bounds = capsule.boundingRect
        let spacing = GaugeTokens.segmentsHatchSpacing
        var lines = Path()
        var x = bounds.minX - bounds.height
        while x < bounds.maxX + spacing {
            lines.move(to: CGPoint(x: x, y: bounds.maxY))
            lines.addLine(to: CGPoint(x: x + bounds.height, y: bounds.minY))
            x += spacing
        }
        let color = palette.textPrimary.withAlpha(palette.textPrimary.alpha * GaugeTokens.segmentsHatchOpacity)
        canvas.drawLayer { layer in
            layer.clip(to: capsule)
            layer.clip(to: wedge(from: start, to: span.upperBound))
            layer.stroke(lines, with: .color(color.color), lineWidth: GaugeTokens.segmentsHatchWidth)
        }
    }

    /// Блик, бегущий по залитой части текущей капсулы.
    private func paintShimmer(capsule: Path, span: ClosedRange<Double>, fill: Double, in canvas: inout GraphicsContext) {
        let end = GaugeSegmentLayout.fillEnd(in: span, fill: fill)
        let band = GaugeSegmentLayout.shimmerBand(at: time, period: GaugeTokens.segmentsShimmerPeriod,
                                                  width: GaugeTokens.segmentsShimmerWidth)
        let length = end - span.lowerBound
        let from = span.lowerBound + length * band.lowerBound
        let to = span.lowerBound + length * band.upperBound
        canvas.drawLayer { layer in
            layer.clip(to: capsule)
            layer.clip(to: wedge(from: span.lowerBound, to: end))
            layer.addFilter(.blur(radius: lineWidth / 4))
            layer.fill(wedge(from: from, to: to),
                       with: .color(GaugeTokens.headColor.color.opacity(GaugeTokens.segmentsShimmerOpacity)))
        }
    }

    /// «Свободный день»: пустые капсулы мягко светятся цветами темы.
    private func paintBreathing(capsules: [Path], spans: [ClosedRange<Double>], in canvas: inout GraphicsContext) {
        let opacity = GaugeFreeDayGlow.breathingOpacity(at: time, animated: animated)
        canvas.drawLayer { layer in
            layer.opacity = opacity
            for index in capsules.indices {
                layer.fill(capsules[index], with: .color(color(of: index, span: spans[index])))
            }
        }
    }

    // MARK: Геометрия

    private func color(of index: Int, span: ClosedRange<Double>) -> Color {
        if let color = slots[index].color { return color.color }
        let middle = (span.lowerBound + span.upperBound) / 2 / GaugeGeometry.sweepDegrees
        return palette.fillColor(at: middle).color
    }

    private func screenAngle(_ degrees: Double) -> Angle {
        .degrees(GaugeGeometry.startDegrees + degrees)
    }

    /// Контур капсулы: штрих со скруглёнными торцами по осевой дуге, целиком внутри `span`.
    private func capsule(_ span: ClosedRange<Double>) -> Path {
        let axis = GaugeSegmentLayout.strokeRange(for: span, lineWidth: lineWidth, radius: radius)
        var path = Path()
        path.addArc(center: center, radius: radius, startAngle: screenAngle(axis.lowerBound),
                    endAngle: screenAngle(max(axis.upperBound, axis.lowerBound + 0.01)), clockwise: false)
        return path.strokedPath(StrokeStyle(lineWidth: lineWidth, lineCap: .round))
    }

    /// Сектор от центра, накрывающий капсулы между углами (градусы от начала дуги).
    private func wedge(from: Double, to: Double) -> Path {
        var path = Path()
        guard to > from else { return path }
        path.move(to: center)
        path.addArc(center: center, radius: radius + lineWidth, startAngle: screenAngle(from),
                    endAngle: screenAngle(to), clockwise: false)
        path.closeSubpath()
        return path
    }
}

// MARK: - Превью

#if DEBUG
#Preview("Сегменты — текущая задача — светлая") {
    GaugePreview(state: GaugePreviewData.current, styleKind: .segments, theme: BuiltInThemes.claudeLight)
}
#Preview("Сегменты — текущая задача — тёмная") {
    GaugePreview(state: GaugePreviewData.current, styleKind: .segments, theme: BuiltInThemes.midnight)
}
#Preview("Сегменты — следующая — светлая") {
    GaugePreview(state: GaugePreviewData.upcoming, styleKind: .segments, theme: BuiltInThemes.sky)
}
#Preview("Сегменты — следующая — тёмная") {
    GaugePreview(state: GaugePreviewData.upcoming, styleKind: .segments, theme: BuiltInThemes.claudeDark)
}
#Preview("Сегменты — итог дня — светлая") {
    GaugePreview(state: GaugePreviewData.overview, styleKind: .segments, theme: BuiltInThemes.mint)
}
#Preview("Сегменты — итог дня — тёмная") {
    GaugePreview(state: GaugePreviewData.overview, styleKind: .segments, theme: BuiltInThemes.neon)
}
#Preview("Сегменты — свободный день — светлая") {
    GaugePreview(state: GaugePreviewData.freeDay, styleKind: .segments, theme: BuiltInThemes.claudeLight)
}
#Preview("Сегменты — свободный день — тёмная") {
    GaugePreview(state: GaugePreviewData.freeDay, styleKind: .segments, theme: BuiltInThemes.midnight)
}
#Preview("Сегменты — 100 % — тёмная") {
    GaugePreview(state: GaugePreviewData.complete, styleKind: .segments, theme: BuiltInThemes.aurora)
}
#Preview("Сегменты — 14 задач, пропущенные — светлая") {
    GaugePreview(state: GaugePreviewData.busy, styleKind: .segments, theme: BuiltInThemes.sky)
}
#Preview("Сегменты — 14 задач, пропущенные — тёмная") {
    GaugePreview(state: GaugePreviewData.busy, styleKind: .segments, theme: BuiltInThemes.claudeDark)
}
#Preview("Сегменты — живое переключение — светлая") {
    GaugePlayground(styleKind: .segments, theme: BuiltInThemes.claudeLight)
}
#Preview("Сегменты — живое переключение — тёмная") {
    GaugePlayground(styleKind: .segments, theme: BuiltInThemes.ember)
}
#endif
