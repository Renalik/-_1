import CoreGraphics
import Foundation

/// Сколько рисовать у кольца (§6.2): основной круг до 100 % и второй круг поверх него.
/// 135 % → полный круг + 0.35 второго; 200 % → два полных; пустое кольцо → 0.
struct StatsRingSweep: Hashable, Sendable {
    /// Основной круг, 0…1.
    let base: Double
    /// Второй круг поверх основного, 0 < lap ≤ 1; `nil`, если цель не превышена.
    let lap: Double?

    init(progress: Double) {
        let p = progress.isFinite ? max(progress, 0) : 0
        if p <= 1 {
            base = p
            lap = nil
        } else {
            base = 1
            let fraction = p - p.rounded(.down)
            lap = fraction == 0 ? 1 : fraction
        }
    }

    /// Конец видимой дуги в долях круга (где рисуется «голова» с тенью).
    var head: Double { lap ?? base }
}

/// Размещение трёх колец от внешнего к внутреннему: выполнение, телефон, фокус.
/// Внешний край всегда на месте, выбранное кольцо толще, остальные сдвигаются внутрь.
struct StatsRingGeometry: Hashable, Sendable {
    /// Радиус средней линии кольца.
    let radius: CGFloat
    let lineWidth: CGFloat
    let opacity: Double
    let isSelected: Bool
}

enum StatsRingLayout {
    static let order: [StatsMetric] = [.completion, .phone, .focus]

    static func geometry(diameter: CGFloat = StatsRingTokens.diameter,
                         lineWidth: CGFloat = StatsRingTokens.lineWidth,
                         gap: CGFloat = StatsRingTokens.gap,
                         selected: StatsMetric,
                         selectedScale: CGFloat = StatsRingTokens.selectedScale,
                         dimmedOpacity: Double = StatsRingTokens.dimmedOpacity) -> [StatsMetric: StatsRingGeometry] {
        var result: [StatsMetric: StatsRingGeometry] = [:]
        var outerEdge = diameter / 2
        for metric in order {
            let isSelected = metric == selected
            let width = isSelected ? lineWidth * selectedScale : lineWidth
            result[metric] = StatsRingGeometry(radius: max(outerEdge - width / 2, 0), lineWidth: width,
                                               opacity: isSelected ? 1 : dimmedOpacity, isSelected: isSelected)
            outerEdge -= width + gap
        }
        return result
    }

    /// Радиус пустого круга в центре (должен оставаться > 0 при любом выборе).
    static func innerHoleRadius(diameter: CGFloat = StatsRingTokens.diameter,
                                lineWidth: CGFloat = StatsRingTokens.lineWidth,
                                gap: CGFloat = StatsRingTokens.gap,
                                selectedScale: CGFloat = StatsRingTokens.selectedScale) -> CGFloat {
        let widths = lineWidth * CGFloat(order.count - 1) + lineWidth * selectedScale
        return diameter / 2 - widths - gap * CGFloat(order.count - 1)
    }

    /// Точка на средней линии кольца и направление движения по часовой стрелке
    /// (доля 0 — верх круга). Нужны для «головы» второго круга и её тени.
    static func point(fraction: Double, radius: CGFloat, center: CGPoint) -> (point: CGPoint, tangent: CGVector) {
        let angle = fraction * 2 * .pi
        let s = CGFloat(sin(angle)), c = CGFloat(cos(angle))
        return (CGPoint(x: center.x + radius * s, y: center.y - radius * c), CGVector(dx: c, dy: s))
    }
}
