import SwiftUI

/// Тройные кольца §6.2: снаружи выполнение, затем телефон, внутри фокус.
/// Выбранная метрика толще и ярче, остальные приглушены до 30 %.
struct StatsActivityRings: View {
    let rings: StatsRings
    let selected: StatsMetric

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let layout = StatsRingLayout.geometry(selected: selected)
        ZStack {
            ForEach(StatsRingLayout.order, id: \.self) { metric in
                if let geometry = layout[metric] {
                    let ring = rings.ring(for: metric)
                    StatsRingView(progress: ring.hasData ? ring.progress : 0,
                                  radius: geometry.radius,
                                  lineWidth: geometry.lineWidth,
                                  colors: colors(for: metric),
                                  lapColors: lapColors(for: metric, ring: ring))
                        .opacity(geometry.opacity)
                        .brightness(geometry.isSelected ? StatsRingTokens.selectedBrightness : 0)
                        .accessibilityElement()
                        .accessibilityLabel(StatsValueText.name(metric))
                        .accessibilityValue(StatsValueText.accessibility(metric, ring: ring))
                        .accessibilityAddTraits(geometry.isSelected ? .isSelected : [])
                }
            }
        }
        .frame(width: StatsRingTokens.diameter, height: StatsRingTokens.diameter)
        .animation(reduceMotion ? nil : Motion.metricSpring, value: selected)
        .animation(reduceMotion ? nil : Motion.gaugeChange, value: rings)
    }

    private func colors(for metric: StatsMetric) -> [Color] {
        StatsRingPalette.colors(metric, theme: theme)
    }

    private func lapColors(for metric: StatsMetric, ring: StatsRing) -> [Color] {
        if metric == .phone, ring.isOverGoal { return StatsRingTokens.phoneOverflow.map(\.color) }
        return colors(for: metric)
    }
}

/// Цвета колец из темы (§9): два цвета градиента на метрику.
enum StatsRingPalette {
    static func colors(_ metric: StatsMetric, theme: Theme) -> [Color] {
        let hex: [HexColor]
        switch metric {
        case .completion: hex = theme.ringTasks
        case .phone: hex = theme.ringPhone
        case .focus: hex = theme.ringFocus
        }
        let colors = hex.map(\.color)
        return colors.isEmpty ? [theme.accent.color] : colors
    }
}

/// Одно кольцо: дорожка, основной круг с угловым градиентом по ходу,
/// второй круг поверх него с тенью у «головы». Анимируется прогресс и толщина.
struct StatsRingView: View, Animatable {
    var progress: Double
    var radius: CGFloat
    var lineWidth: CGFloat
    let colors: [Color]
    let lapColors: [Color]

    var animatableData: AnimatablePair<Double, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(progress, AnimatablePair(radius, lineWidth)) }
        set {
            progress = newValue.first
            radius = newValue.second.first
            lineWidth = newValue.second.second
        }
    }

    var body: some View {
        let sweep = StatsRingSweep(progress: progress)
        let start = colors.first ?? .clear
        ZStack {
            Circle()
                .stroke(start.opacity(StatsRingTokens.trackOpacity), lineWidth: lineWidth)
            if sweep.base > 0 {
                arc(sweep.base, colors: colors, shadow: false)
            }
            if let lap = sweep.lap {
                arc(lap, colors: lapColors, shadow: true)
            }
        }
        .frame(width: radius * 2, height: radius * 2)
    }

    /// Дуга с плоскими концами и круглыми «шапками» отдельными кружками: так у начала
    /// не появляется цвет конца градиента, который даёт скруглённый край на стыке 0°/360°.
    private func arc(_ fraction: Double, colors: [Color], shadow: Bool) -> some View {
        let start = colors.first ?? .clear
        let end = colors.last ?? start
        let center = CGPoint(x: radius, y: radius)
        return ZStack {
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(AngularGradient(colors: [start, end], center: .center,
                                        startAngle: .zero, endAngle: .degrees(360 * fraction)),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                .rotationEffect(.degrees(-90))
            cap(at: 0, color: start, center: center)
            head(at: fraction, color: end, center: center, shadow: shadow)
        }
    }

    private func cap(at fraction: Double, color: Color, center: CGPoint) -> some View {
        let spot = StatsRingLayout.point(fraction: fraction, radius: radius, center: center)
        return Circle()
            .fill(color)
            .frame(width: lineWidth, height: lineWidth)
            .position(spot.point)
    }

    @ViewBuilder
    private func head(at fraction: Double, color: Color, center: CGPoint, shadow: Bool) -> some View {
        if shadow {
            let spot = StatsRingLayout.point(fraction: fraction, radius: radius, center: center)
            let shift = lineWidth * StatsRingTokens.headShadowOffset
            cap(at: fraction, color: color, center: center)
                .shadow(color: .black.opacity(StatsRingTokens.headShadowOpacity),
                        radius: StatsRingTokens.headShadowRadius,
                        x: spot.tangent.dx * shift, y: spot.tangent.dy * shift)
                // Тень ложится только на само кольцо, не на фон вокруг.
                .mask { Circle().stroke(lineWidth: lineWidth) }
        } else {
            cap(at: fraction, color: color, center: center)
        }
    }
}

#Preview("Кольца") {
    let rings = StatsRings(completion: StatsRing(value: 62, goal: 100, hasData: true),
                           phone: StatsRing(value: 312, goal: 240, hasData: true),
                           focus: StatsRing(value: 150, goal: 180, hasData: true))
    return ZStack {
        ThemedBackground()
        StatsActivityRings(rings: rings, selected: .phone)
    }
}
