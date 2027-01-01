import Foundation

/// Одна капсула стиля «Сегменты» (§10.1-5).
struct GaugeSegmentSlot: Hashable, Sendable {
    /// Заполнение 0…1: выполненная — 1, частичная — её процент, у текущей задачи — прошедшая часть.
    var fill: Double
    /// Цвет категории; `nil` — цвет градиента темы в этом месте дуги.
    var color: HexColor?
    /// Идёт сейчас: плавная заливка + shimmer.
    var isCurrent: Bool
    /// Пропущенная: незаполненная часть капсулы заштрихована.
    var isMissed: Bool

    static let empty = GaugeSegmentSlot(fill: 0, color: nil, isCurrent: false, isMissed: false)
}

/// Раскладка «Сегментов»: сколько капсул, чем каждая залита и где лежит на дуге 270°.
///
/// - Текущая задача — 12 сегментов по её времени, цвет категории задачи.
/// - День (следующая / итог) — по сегменту на задачу; больше 12 задач — 12 сегментов,
///   задачи идут по порядку подряд группами почти поровну (13 → 1 + … + 1 + 2).
/// - «Свободный день» — 12 пустых капсул (под «дыхание»).
struct GaugeSegmentLayout: Hashable, Sendable {
    static let maxCount = 12
    static let timeCount = 12
    static let gapDegrees: Double = 4

    var slots: [GaugeSegmentSlot]
    /// «Свободный день»: капсулы пустые, только мягкое свечение.
    var isFreeDay: Bool

    var count: Int { slots.count }

    /// `progress` — значение дуги, которое сейчас рисуется (у текущей задачи — анимируемое).
    static func make(state: GaugeState, progress: Double) -> GaugeSegmentLayout {
        switch state.mode {
        case .freeDay:
            return GaugeSegmentLayout(slots: Array(repeating: .empty, count: timeCount), isFreeDay: true)
        case .currentTask:
            let color = state.segments.first(where: \.isCurrent)?.color
            return GaugeSegmentLayout(slots: timeSlots(progress: progress, color: color), isFreeDay: false)
        case .upcoming, .dayOverview:
            guard !state.segments.isEmpty else {
                return GaugeSegmentLayout(slots: Array(repeating: .empty, count: timeCount), isFreeDay: true)
            }
            return GaugeSegmentLayout(slots: daySlots(state.segments), isFreeDay: false)
        }
    }

    /// 12 сегментов по времени задачи: целиком заполненные, один текущий (частично), пустые.
    static func timeSlots(progress: Double, color: HexColor?) -> [GaugeSegmentSlot] {
        let p = progress.isFinite ? min(max(progress, 0), 1) : 0
        let scaled = p * Double(timeCount)
        let current = p < 1 ? min(Int(scaled.rounded(.down)), timeCount - 1) : nil
        return (0..<timeCount).map { index in
            GaugeSegmentSlot(fill: min(max(scaled - Double(index), 0), 1), color: color,
                             isCurrent: index == current, isMissed: false)
        }
    }

    /// По сегменту на задачу; больше 12 — группы подряд.
    static func daySlots(_ segments: [GaugeSegment]) -> [GaugeSegmentSlot] {
        groups(count: segments.count).map { range in
            slot(for: Array(segments[range]))
        }
    }

    /// Разбиение `count` задач на не больше 12 групп подряд, размеры отличаются не больше чем на 1.
    static func groups(count: Int, maxCount: Int = maxCount) -> [Range<Int>] {
        guard count > 0 else { return [] }
        let buckets = min(count, maxCount)
        return (0..<buckets).map { bucket in
            (bucket * count / buckets)..<((bucket + 1) * count / buckets)
        }
    }

    /// Капсула группы: заполнение — среднее, цвет — первой задачи с заливкой (иначе первой),
    /// текущая — если в группе есть текущая, штриховка — если есть пропущенная.
    static func slot(for group: [GaugeSegment]) -> GaugeSegmentSlot {
        guard let first = group.first else { return .empty }
        let fill = group.map(\.fill).reduce(0, +) / Double(group.count)
        let color = (group.first(where: { $0.fill > 0 }) ?? first).color
        return GaugeSegmentSlot(fill: fill, color: color,
                                isCurrent: group.contains(where: \.isCurrent),
                                isMissed: group.contains(where: { $0.status == .missed }))
    }

    // MARK: Геометрия

    /// Угловые границы капсул в градусах от начала дуги (0…270), между соседними — зазор 4°.
    static func spans(count: Int, gapDegrees: Double = gapDegrees,
                      sweep: Double = GaugeGeometry.sweepDegrees) -> [ClosedRange<Double>] {
        guard count > 0 else { return [] }
        let gap = count > 1 ? min(gapDegrees, sweep / Double(count - 1) / 2) : 0
        let length = (sweep - gap * Double(count - 1)) / Double(count)
        return (0..<count).map { index in
            let start = Double(index) * (length + gap)
            return start...(start + length)
        }
    }

    /// Сколько градусов занимает скруглённый торец капсулы толщиной `lineWidth` на радиусе `radius`.
    static func capDegrees(lineWidth: Double, radius: Double) -> Double {
        guard radius > 0 else { return 0 }
        return (lineWidth / 2) / radius * 180 / .pi
    }

    /// Осевая линия капсулы: штрих со скруглёнными торцами по ней целиком укладывается в `span`
    /// (зазор между капсулами виден ровно 4°). Слишком короткая капсула сжимается в точку посередине.
    static func strokeRange(for span: ClosedRange<Double>, lineWidth: Double, radius: Double) -> ClosedRange<Double> {
        let cap = capDegrees(lineWidth: lineWidth, radius: radius)
        let start = span.lowerBound + cap
        let end = span.upperBound - cap
        guard start < end else {
            let middle = (span.lowerBound + span.upperBound) / 2
            return middle...middle
        }
        return start...end
    }

    /// Граница заливки внутри капсулы (градусы от начала дуги): заливка идёт от начала капсулы.
    static func fillEnd(in span: ClosedRange<Double>, fill: Double) -> Double {
        let f = fill.isFinite ? min(max(fill, 0), 1) : 0
        return span.lowerBound + (span.upperBound - span.lowerBound) * f
    }

    /// Положение блика shimmer в момент `time`: доли капсулы, блик шириной `width`
    /// пробегает от «до начала» до «после конца» за `period` секунд и повторяется.
    static func shimmerBand(at time: TimeInterval, period: Double, width: Double) -> ClosedRange<Double> {
        guard period > 0 else { return -width...0 }
        let phase = (time.truncatingRemainder(dividingBy: period) + period)
            .truncatingRemainder(dividingBy: period) / period
        let center = -width / 2 + phase * (1 + width)
        return (center - width / 2)...(center + width / 2)
    }
}

/// Заполнения капсул для плавной анимации (выполнили задачу — капсула заливается пружиной).
/// Векторная арифметика поэлементно; разная длина — недостающие считаются нулями.
struct GaugeFillVector: Hashable, Sendable, AdditiveArithmetic {
    var values: [Double]

    init(_ values: [Double]) { self.values = values }

    static var zero: GaugeFillVector { GaugeFillVector([]) }

    subscript(index: Int) -> Double { index < values.count ? values[index] : 0 }

    static func + (lhs: GaugeFillVector, rhs: GaugeFillVector) -> GaugeFillVector {
        combine(lhs, rhs, +)
    }

    static func - (lhs: GaugeFillVector, rhs: GaugeFillVector) -> GaugeFillVector {
        combine(lhs, rhs, -)
    }

    mutating func scale(by rhs: Double) {
        values = values.map { $0 * rhs }
    }

    var magnitudeSquared: Double { values.reduce(0) { $0 + $1 * $1 } }

    /// Равенство без учёта хвостовых нулей: [0.5] == [0.5, 0].
    static func == (lhs: GaugeFillVector, rhs: GaugeFillVector) -> Bool {
        let count = max(lhs.values.count, rhs.values.count)
        return (0..<count).allSatisfy { lhs[$0] == rhs[$0] }
    }

    func hash(into hasher: inout Hasher) {
        var trimmed = values
        while trimmed.last == 0 { trimmed.removeLast() }
        hasher.combine(trimmed)
    }

    private static func combine(_ lhs: GaugeFillVector, _ rhs: GaugeFillVector,
                                _ op: (Double, Double) -> Double) -> GaugeFillVector {
        let count = max(lhs.values.count, rhs.values.count)
        return GaugeFillVector((0..<count).map { op(lhs[$0], rhs[$0]) })
    }
}
