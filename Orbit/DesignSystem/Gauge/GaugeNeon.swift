import Foundation

/// Раскладка стиля «Неон» (§10.1-4): две концентрические дуги и комета на голове внешней.
struct GaugeNeonLayout: Equatable, Sendable {
    static let tailDegrees: Double = 30

    /// Радиус осевой линии внешней дуги (процент дня или задачи).
    var outerRadius: Double
    /// Радиус осевой линии внутренней дуги (доля прошедших суток).
    var innerRadius: Double

    /// Внутренняя дуга лежит внутри внешней: между краями — `gap`.
    init(geometry: GaugeGeometry, innerLineWidth: Double, gap: Double) {
        innerRadius = max(Double(geometry.radius) - Double(geometry.lineWidth) / 2 - gap - innerLineWidth / 2, 0)
        outerRadius = Double(geometry.radius)
    }

    /// Хвост кометы: доли дуги от «хвоста» до головы. В начале дуги хвост короче — не заходит за 0.
    static func tail(progress: Double, tailDegrees: Double = tailDegrees,
                     sweep: Double = GaugeGeometry.sweepDegrees) -> ClosedRange<Double> {
        let head = progress.isFinite ? min(max(progress, 0), 1) : 0
        let length = sweep > 0 ? tailDegrees / sweep : 0
        return max(head - length, 0)...head
    }

    /// Яркость хвоста по его длине: 0 у конца хвоста → 1 у головы, затухание квадратичное (как у кометы).
    static func tailOpacity(at position: Double) -> Double {
        let t = position.isFinite ? min(max(position, 0), 1) : 0
        return t * t
    }
}
