import Foundation
import Testing
@testable import Orbit

@Suite("Прогресс-бар: стили «Неон» и «Сегменты»")
struct GaugeNeonSegmentsTests {

    // MARK: «Неон» — хвост кометы и кольца (§10.1-4)

    @Test("Хвост кометы — 30° за головой, в начале дуги не заходит за 0, за пределами зажимается")
    func neonTail() {
        let length = 30.0 / 270
        let half = GaugeNeonLayout.tail(progress: 0.5)
        #expect(abs(half.upperBound - 0.5) < 1e-9)
        #expect(abs(half.lowerBound - (0.5 - length)) < 1e-9)
        #expect(GaugeNeonLayout.tail(progress: 0.05) == 0...0.05)
        #expect(GaugeNeonLayout.tail(progress: 0) == 0...0)
        #expect(GaugeNeonLayout.tail(progress: 1.3).upperBound == 1)
        #expect(GaugeNeonLayout.tail(progress: -0.2) == 0...0)
        #expect(GaugeNeonLayout.tail(progress: .nan) == 0...0)
    }

    @Test("Яркость хвоста: 0 у конца, 1 у головы, растёт квадратично")
    func neonTailOpacity() {
        #expect(GaugeNeonLayout.tailOpacity(at: 0) == 0)
        #expect(GaugeNeonLayout.tailOpacity(at: 1) == 1)
        #expect(abs(GaugeNeonLayout.tailOpacity(at: 0.5) - 0.25) < 1e-9)
        #expect(GaugeNeonLayout.tailOpacity(at: 2) == 1)
        #expect(GaugeNeonLayout.tailOpacity(at: .nan) == 0)
        let values = stride(from: 0.0, through: 1, by: 0.1).map(GaugeNeonLayout.tailOpacity(at:))
        #expect(zip(values, values.dropFirst()).allSatisfy { $0 < $1 })
    }

    @Test("Внутреннее кольцо лежит внутри внешнего с зазором и не уходит в минус")
    func neonRings() {
        let geometry = GaugeGeometry(side: 240, lineWidth: 18)
        let layout = GaugeNeonLayout(geometry: geometry, innerLineWidth: 4, gap: 6)
        #expect(abs(layout.outerRadius - 111) < 1e-9)
        // 111 − 9 (половина внешней) − 6 (зазор) − 2 (половина внутренней) = 94.
        #expect(abs(layout.innerRadius - 94) < 1e-9)
        let tiny = GaugeNeonLayout(geometry: GaugeGeometry(side: 20, lineWidth: 18), innerLineWidth: 4, gap: 6)
        #expect(tiny.innerRadius == 0)
    }

    // MARK: «Сегменты» — разбиение (§10.1-5)

    @Test("До 12 задач — по сегменту на задачу")
    func segmentGroupsSmall() {
        #expect(GaugeSegmentLayout.groups(count: 0).isEmpty)
        #expect(GaugeSegmentLayout.groups(count: 1) == [0..<1])
        #expect(GaugeSegmentLayout.groups(count: 5) == (0..<5).map { $0..<($0 + 1) })
        #expect(GaugeSegmentLayout.groups(count: 12).count == 12)
    }

    @Test("Больше 12 задач — 12 групп подряд, без пропусков, размеры отличаются не больше чем на 1")
    func segmentGroupsLarge() {
        for count in [13, 14, 17, 24, 25, 40] {
            let groups = GaugeSegmentLayout.groups(count: count)
            #expect(groups.count == 12)
            #expect(groups.first?.lowerBound == 0)
            #expect(groups.last?.upperBound == count)
            #expect(zip(groups, groups.dropFirst()).allSatisfy { $0.upperBound == $1.lowerBound })
            let sizes = groups.map(\.count)
            #expect(sizes.allSatisfy { $0 >= 1 })
            #expect((sizes.max() ?? 0) - (sizes.min() ?? 0) <= 1)
        }
        #expect(GaugeSegmentLayout.groups(count: 24).allSatisfy { $0.count == 2 })
    }

    @Test("Капсула группы: среднее заполнение, штриховка при пропущенной, текущая — если есть текущая")
    func segmentGroupSlot() {
        let group = [
            segment(.done, color: "#34C759"),
            segment(.missed, color: "#FF9F0A"),
        ]
        let slot = GaugeSegmentLayout.slot(for: group)
        #expect(abs(slot.fill - 0.5) < 1e-9)
        #expect(slot.isMissed)
        #expect(!slot.isCurrent)
        #expect(slot.color == "#34C759")

        let pending = GaugeSegmentLayout.slot(for: [segment(.pending, color: nil), segment(.pending, color: "#0A84FF", isCurrent: true)])
        #expect(pending.fill == 0)
        #expect(pending.isCurrent)
        #expect(!pending.isMissed)
        #expect(pending.color == nil)
        #expect(GaugeSegmentLayout.slot(for: []) == .empty)
    }

    // MARK: «Сегменты» — режимы

    @Test("Свободный день — 12 пустых капсул")
    func segmentsFreeDay() {
        let state = GaugeState(mode: .freeDay, progress: 0, dayPercent: 0, dayTimeProgress: 0.4, segments: [])
        let layout = GaugeSegmentLayout.make(state: state, progress: 0)
        #expect(layout.isFreeDay)
        #expect(layout.count == 12)
        #expect(layout.slots.allSatisfy { $0 == .empty })
    }

    @Test("Итог дня — по капсуле на задачу со статусами")
    func segmentsDayOverview() {
        let segments = [segment(.done, color: "#34C759"), segment(.partial, color: nil, partial: 50),
                        segment(.missed, color: "#FF9F0A")]
        let state = GaugeState(mode: .dayOverview(counts: GaugeDayCounts(done: 1, left: 0)), progress: 0.5,
                               dayPercent: 50, dayTimeProgress: 0.9, segments: segments)
        let layout = GaugeSegmentLayout.make(state: state, progress: 0.5)
        #expect(!layout.isFreeDay)
        #expect(layout.slots.map(\.fill) == [1, 0.5, 0])
        #expect(layout.slots.map(\.isMissed) == [false, false, true])
    }

    @Test("Текущая задача — 12 капсул по её времени, цвет — категории текущей")
    func segmentsCurrentTask() {
        let task = GaugeCurrentTask(id: UUID(), title: "Зал", categoryIcon: nil, elapsed: 1800, remaining: 1800)
        let state = GaugeState(mode: .currentTask(task), progress: 0.55, dayPercent: 20, dayTimeProgress: 0.5,
                               segments: [segment(.done, color: "#34C759"),
                                          segment(.pending, color: "#BF5AF2", isCurrent: true)])
        let layout = GaugeSegmentLayout.make(state: state, progress: 0.55)
        #expect(layout.count == 12)
        #expect(layout.slots.allSatisfy { $0.color == "#BF5AF2" })
        #expect(layout.slots.prefix(6).allSatisfy { $0.fill == 1 && !$0.isCurrent })
        #expect(abs(layout.slots[6].fill - 0.6) < 1e-9)
        #expect(layout.slots[6].isCurrent)
        #expect(layout.slots.suffix(5).allSatisfy { $0.fill == 0 && !$0.isCurrent })
    }

    @Test("Время задачи: 0 — текущая первая, 100 % — все полные и текущей нет, мусор — как 0")
    func segmentsTimeEdges() {
        let start = GaugeSegmentLayout.timeSlots(progress: 0, color: nil)
        #expect(start.allSatisfy { $0.fill == 0 })
        #expect(start.firstIndex(where: \.isCurrent) == 0)
        let done = GaugeSegmentLayout.timeSlots(progress: 1, color: nil)
        #expect(done.allSatisfy { $0.fill == 1 && !$0.isCurrent })
        #expect(GaugeSegmentLayout.timeSlots(progress: 1.7, color: nil) == done)
        #expect(GaugeSegmentLayout.timeSlots(progress: .nan, color: nil) == start)
    }

    // MARK: «Сегменты» — геометрия

    @Test("Капсулы на 270° с зазором 4°: первая с 0, последняя до 270, все равной длины")
    func segmentSpans() {
        let spans = GaugeSegmentLayout.spans(count: 12)
        #expect(spans.count == 12)
        #expect(spans.first?.lowerBound == 0)
        #expect(abs((spans.last?.upperBound ?? 0) - 270) < 1e-9)
        let length = (270.0 - 4 * 11) / 12
        #expect(spans.allSatisfy { abs(($0.upperBound - $0.lowerBound) - length) < 1e-9 })
        #expect(zip(spans, spans.dropFirst()).allSatisfy { abs(($1.lowerBound - $0.upperBound) - 4) < 1e-9 })
        #expect(GaugeSegmentLayout.spans(count: 1) == [0...270])
        #expect(GaugeSegmentLayout.spans(count: 0).isEmpty)
    }

    @Test("Скруглённые торцы не съедают зазор; короткая капсула — точка посередине")
    func segmentStrokeRange() {
        let cap = GaugeSegmentLayout.capDegrees(lineWidth: 18, radius: 100)
        #expect(abs(cap - 9.0 / 100 * 180 / .pi) < 1e-9)
        let range = GaugeSegmentLayout.strokeRange(for: 0...20, lineWidth: 18, radius: 100)
        #expect(abs(range.lowerBound - cap) < 1e-9)
        #expect(abs(range.upperBound - (20 - cap)) < 1e-9)
        #expect(GaugeSegmentLayout.strokeRange(for: 0...5, lineWidth: 18, radius: 100) == 2.5...2.5)
        #expect(GaugeSegmentLayout.capDegrees(lineWidth: 18, radius: 0) == 0)
    }

    @Test("Заливка идёт от начала капсулы и зажимается")
    func segmentFillEnd() {
        #expect(abs(GaugeSegmentLayout.fillEnd(in: 10...20, fill: 0.3) - 13) < 1e-9)
        #expect(GaugeSegmentLayout.fillEnd(in: 10...20, fill: -1) == 10)
        #expect(GaugeSegmentLayout.fillEnd(in: 10...20, fill: 4) == 20)
        #expect(GaugeSegmentLayout.fillEnd(in: 10...20, fill: .nan) == 10)
    }

    @Test("Блик shimmer пробегает капсулу за период и повторяется")
    func segmentShimmer() {
        let start = GaugeSegmentLayout.shimmerBand(at: 0, period: 2, width: 0.4)
        #expect(abs(start.lowerBound + 0.4) < 1e-9)
        #expect(abs(start.upperBound) < 1e-9)
        let middle = GaugeSegmentLayout.shimmerBand(at: 1, period: 2, width: 0.4)
        #expect(abs(middle.lowerBound - 0.3) < 1e-9)
        #expect(abs(middle.upperBound - 0.7) < 1e-9)
        let again = GaugeSegmentLayout.shimmerBand(at: 3, period: 2, width: 0.4)
        #expect(abs(again.lowerBound - middle.lowerBound) < 1e-9)
        let negative = GaugeSegmentLayout.shimmerBand(at: -1, period: 2, width: 0.4)
        #expect(abs(negative.lowerBound - middle.lowerBound) < 1e-9)
    }

    // MARK: «Сегменты» — анимация заполнения

    @Test("Вектор заполнений складывается поэлементно, недостающие — нули")
    func fillVector() {
        let sum = GaugeFillVector([1, 2]) + GaugeFillVector([0.5])
        #expect(sum == GaugeFillVector([1.5, 2]))
        #expect(GaugeFillVector([0.5]) == GaugeFillVector([0.5, 0]))
        #expect(GaugeFillVector([0.5]).hashValue == GaugeFillVector([0.5, 0]).hashValue)
        #expect(GaugeFillVector([1]) - GaugeFillVector([1, 1]) == GaugeFillVector([0, -1]))
        var scaled = GaugeFillVector([1, 0.5])
        scaled.scale(by: 0.5)
        #expect(scaled == GaugeFillVector([0.5, 0.25]))
        #expect(GaugeFillVector.zero + GaugeFillVector([0.3]) == GaugeFillVector([0.3]))
        #expect(abs(GaugeFillVector([3, 4]).magnitudeSquared - 25) < 1e-9)
    }

    @Test("Реестр: все пять стилей на месте, без заглушек")
    func registry() {
        #expect(GaugeStyleKind.allCases.count == 5)
        #expect(GaugeStyleKind.allCases.contains(.neon))
        #expect(GaugeStyleKind.allCases.contains(.segments))
    }

    // MARK: Помощники

    private func segment(_ status: TaskStatus, color: HexColor?, partial: Int? = nil,
                         isCurrent: Bool = false) -> GaugeSegment {
        GaugeSegment(id: UUID(), status: status, partialPercent: partial, color: color, isCurrent: isCurrent)
    }
}
