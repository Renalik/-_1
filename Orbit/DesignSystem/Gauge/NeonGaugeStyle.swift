import SwiftUI

/// Стиль 4 «Неон» (§10.1):
/// - тонкая внешняя дуга 6 pt — процент (дня или задачи);
/// - под ней внутренняя дуга 2 pt — доля прошедших суток 00:00 → 24:00, приглушённая;
/// - bloom: три размытые копии заполнения (blur 4 / 10 / 22), по центру — светящаяся «нить»;
/// - на голове комета: яркая точка с затухающим хвостом 30°;
/// - на светлых темах bloom заменён мягкой тенью цвета заполнения (неон на белом не светится).
///
/// Всё тело анимируемое по `progress`: голова, хвост и «нить» идут за дугой одной пружиной.
struct NeonGaugeStyle: OrbitGaugeStyle {
    var lineWidth: CGFloat { GaugeTokens.neonLineWidth }

    func makeBody(configuration: OrbitGaugeConfiguration) -> some View {
        NeonGaugeBody(configuration: configuration, progress: configuration.progress)
    }
}

private struct NeonGaugeBody: View, Animatable {
    let configuration: OrbitGaugeConfiguration
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    private static let visibleThreshold = 0.0005

    private var geometry: GaugeGeometry { configuration.geometry }
    private var palette: GaugePalette { configuration.palette }
    private var isFreeDay: Bool { configuration.state.mode.isFreeDay }
    private var layout: GaugeNeonLayout {
        GaugeNeonLayout(geometry: geometry, innerLineWidth: GaugeTokens.neonInnerLineWidth,
                        gap: GaugeTokens.neonInnerGap)
    }

    var body: some View {
        let side = geometry.side
        let p = isFreeDay ? 0 : min(max(progress, 0), 1)
        let sweep = GaugeGeometry.sweepDegrees * p
        let hasFill = p > Self.visibleThreshold

        ZStack {
            // Треки: внешний и внутренний.
            local {
                NeonArc(radius: layout.outerRadius, to: GaugeGeometry.sweepDegrees)
                    .stroke(palette.track.color, style: StrokeStyle(lineWidth: GaugeTokens.neonLineWidth, lineCap: .round))
                NeonArc(radius: layout.innerRadius, to: GaugeGeometry.sweepDegrees)
                    .stroke(palette.track.color, style: StrokeStyle(lineWidth: GaugeTokens.neonInnerLineWidth, lineCap: .round))
            }

            // Внутренняя дуга — доля суток, приглушённая.
            innerArc

            if isFreeDay {
                GaugeFreeDayGlow(geometry: geometry, palette: palette, animated: configuration.allowsAmbientMotion)
                    .transition(.opacity)
            }

            if hasFill {
                if palette.isDark {
                    bloom(sweep: sweep)
                } else {
                    local { outerFill(sweep: sweep) }
                        .shadow(color: palette.end.withAlpha(palette.end.alpha * GaugeTokens.neonShadowOpacity).color,
                                radius: GaugeTokens.neonShadowRadius, y: GaugeTokens.neonShadowY)
                }
                local {
                    outerFill(sweep: sweep)
                    core(sweep: sweep)
                }
                comet(progress: p)
                    .transition(.opacity)
            }
        }
        .frame(width: side, height: side)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Слои

    /// Локальная рамка: 0° — начало дуги (135° на экране), дуга идёт до 270°.
    private func local<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ZStack { content() }
            .frame(width: geometry.side, height: geometry.side)
            .rotationEffect(.degrees(GaugeGeometry.startDegrees))
    }

    private func gradient(sweep: Double, colors: [Color]) -> AngularGradient {
        AngularGradient(gradient: Gradient(colors: colors), center: .center,
                        startAngle: .degrees(0), endAngle: .degrees(max(sweep, 0.01)))
    }

    private func outerFill(sweep: Double) -> some View {
        NeonArc(radius: layout.outerRadius, to: sweep)
            .stroke(gradient(sweep: sweep, colors: [palette.start.color, palette.end.color]),
                    style: StrokeStyle(lineWidth: GaugeTokens.neonLineWidth, lineCap: .round))
    }

    /// Светящаяся «нить» по центру заполнения — светлее самой дуги.
    private func core(sweep: Double) -> some View {
        let colors = [palette.start, palette.end].map {
            $0.mixed(with: GaugeTokens.headColor, amount: GaugeTokens.neonCoreWhiten).color
        }
        return NeonArc(radius: layout.outerRadius, to: sweep)
            .stroke(gradient(sweep: sweep, colors: colors),
                    style: StrokeStyle(lineWidth: GaugeTokens.neonCoreWidth, lineCap: .round))
    }

    /// Bloom на тёмной теме: размытые копии заполнения, от узкой яркой к широкой слабой.
    private func bloom(sweep: Double) -> some View {
        let layers = Array(zip(GaugeTokens.neonBloomRadii, GaugeTokens.neonBloomOpacities))
            .prefix(configuration.lowPower ? GaugeTokens.neonBloomLayersLowPower : GaugeTokens.neonBloomRadii.count)
        return ZStack {
            ForEach(Array(layers.enumerated()), id: \.offset) { _, layer in
                local { outerFill(sweep: sweep) }
                    .blur(radius: layer.0)
                    .opacity(layer.1)
            }
        }
    }

    private var innerArc: some View {
        let dayTime = min(max(configuration.state.dayTimeProgress, 0), 1)
        let sweep = GaugeGeometry.sweepDegrees * dayTime
        return local {
            if dayTime > Self.visibleThreshold {
                NeonArc(radius: layout.innerRadius, to: sweep)
                    .stroke(gradient(sweep: sweep, colors: [palette.start.color, palette.end.color]),
                            style: StrokeStyle(lineWidth: GaugeTokens.neonInnerLineWidth, lineCap: .round))
                    .opacity(GaugeTokens.neonInnerOpacity)
            }
        }
    }

    /// Комета: хвост 30° затухает к концу, на голове — белая точка с ореолом цвета конца градиента.
    private func comet(progress: Double) -> some View {
        let tail = GaugeNeonLayout.tail(progress: progress)
        let from = GaugeGeometry.sweepDegrees * tail.lowerBound
        let to = GaugeGeometry.sweepDegrees * tail.upperBound
        let bright = palette.end.mixed(with: GaugeTokens.headColor, amount: GaugeTokens.neonCoreWhiten)
        let samples = 6
        let stops = (0...samples).map { index -> Gradient.Stop in
            let location = Double(index) / Double(samples)
            return Gradient.Stop(color: bright.color.opacity(GaugeNeonLayout.tailOpacity(at: location)), location: location)
        }
        let tailGradient = AngularGradient(gradient: Gradient(stops: stops), center: .center,
                                           startAngle: .degrees(from), endAngle: .degrees(max(to, from + 0.01)))
        let glow = palette.isDark ? GaugeTokens.headGlowOpacity : GaugeTokens.neonShadowOpacity
        let head = geometry.point(atDegrees: to, radius: layout.outerRadius)

        return local {
            NeonArc(radius: layout.outerRadius, from: from, to: to)
                .stroke(tailGradient, style: StrokeStyle(lineWidth: GaugeTokens.neonCometTailWidth, lineCap: .butt))
            Circle()
                .fill(GaugeTokens.headColor.color)
                .frame(width: GaugeTokens.neonCometDot, height: GaugeTokens.neonCometDot)
                .shadow(color: palette.end.color.opacity(glow), radius: GaugeTokens.neonCometGlowRadius)
                .shadow(color: palette.end.color.opacity(glow), radius: GaugeTokens.neonCometGlowRadius / 2)
                .position(head)
        }
    }
}

/// Дуга в локальной рамке стиля (0° — начало дуги): `from…to` в градусах, свой радиус.
private struct NeonArc: Shape {
    var radius: Double
    var from: Double = 0
    var to: Double

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addArc(center: CGPoint(x: rect.midX, y: rect.midY), radius: radius,
                    startAngle: .degrees(from), endAngle: .degrees(max(to, from)), clockwise: false)
        return path
    }
}

// MARK: - Превью

#if DEBUG
#Preview("Неон — текущая задача — светлая") {
    GaugePreview(state: GaugePreviewData.current, styleKind: .neon, theme: BuiltInThemes.claudeLight)
}
#Preview("Неон — текущая задача — тёмная") {
    GaugePreview(state: GaugePreviewData.current, styleKind: .neon, theme: BuiltInThemes.midnight)
}
#Preview("Неон — следующая — светлая") {
    GaugePreview(state: GaugePreviewData.upcoming, styleKind: .neon, theme: BuiltInThemes.sky)
}
#Preview("Неон — следующая — тёмная") {
    GaugePreview(state: GaugePreviewData.upcoming, styleKind: .neon, theme: BuiltInThemes.claudeDark)
}
#Preview("Неон — итог дня — светлая") {
    GaugePreview(state: GaugePreviewData.overview, styleKind: .neon, theme: BuiltInThemes.mint)
}
#Preview("Неон — итог дня — тёмная") {
    GaugePreview(state: GaugePreviewData.overview, styleKind: .neon, theme: BuiltInThemes.neon)
}
#Preview("Неон — свободный день — светлая") {
    GaugePreview(state: GaugePreviewData.freeDay, styleKind: .neon, theme: BuiltInThemes.claudeLight)
}
#Preview("Неон — свободный день — тёмная") {
    GaugePreview(state: GaugePreviewData.freeDay, styleKind: .neon, theme: BuiltInThemes.midnight)
}
#Preview("Неон — 100 % — тёмная") {
    GaugePreview(state: GaugePreviewData.complete, styleKind: .neon, theme: BuiltInThemes.aurora)
}
#Preview("Неон — живое переключение — светлая") {
    GaugePlayground(styleKind: .neon, theme: BuiltInThemes.claudeLight)
}
#Preview("Неон — живое переключение — тёмная") {
    GaugePlayground(styleKind: .neon, theme: BuiltInThemes.ember)
}
#endif
