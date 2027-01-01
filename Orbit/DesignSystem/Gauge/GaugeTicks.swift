import Foundation

/// Раскладка делений стиля «Деления» (§10.1-3): 54 радиальных деления по дуге 270°.
/// Чистый тип — считается в тестах.
struct GaugeTickLayout: Equatable, Sendable {
    /// Число делений по ТЗ.
    static let standardCount = 54
    static let standard = GaugeTickLayout(count: standardCount)

    let count: Int

    init(count: Int) {
        self.count = max(count, 2)
    }

    /// Положение деления вдоль дуги 0…1: первое — в начале, последнее — в конце.
    func position(of index: Int) -> Double {
        Double(min(max(index, 0), count - 1)) / Double(count - 1)
    }

    /// Угол деления, градусы (в системе `GaugeGeometry`: 135°…405°).
    func degrees(of index: Int) -> Double {
        GaugeGeometry.degrees(for: position(of: index))
    }

    /// Деления-маркеры на 0, 25, 50, 75 и 100 %. Берётся деление не дальше четверти,
    /// чтобы маркер загорался ровно тогда, когда прогресс дошёл до неё (25 % → деление 13).
    var markerIndices: [Int] {
        [0, 0.25, 0.5, 0.75, 1].map { Int(($0 * Double(count - 1) + 1e-9).rounded(.down)) }
    }

    func isMarker(_ index: Int) -> Bool { markerIndices.contains(index) }

    /// Сколько делений горит при прогрессе 0…1: все, до которых дошёл прогресс.
    /// Ноль — ни одного; любое положительное значение зажигает хотя бы первое.
    func litCount(for progress: Double) -> Int {
        guard progress.isFinite, progress > 0 else { return 0 }
        let p = min(progress, 1)
        return min(Int((p * Double(count - 1) + 1e-9).rounded(.down)) + 1, count)
    }

    /// Текущее деление — последнее горящее (голова). `nil`, если не горит ни одно.
    func currentIndex(litCount: Int) -> Int? {
        litCount > 0 ? min(litCount, count) - 1 : nil
    }
}

/// «Зажигание» делений по одному (§10.1-3): при росте следующее деление загорается через `step`
/// после предыдущего, каждое плавно за `fade`. При уменьшении — гаснут по одному в обратном порядке.
/// Время — секунды от `Date.timeIntervalSinceReferenceDate`.
struct GaugeTickIgnition: Equatable, Sendable {
    /// Задержка между делениями по ТЗ — 15 мс.
    static let standardStep: TimeInterval = 0.015

    var from: Int
    var to: Int
    var startedAt: TimeInterval
    var step: TimeInterval = standardStep
    /// Сколько загорается (гаснет) одно деление.
    var fade: TimeInterval = 0

    /// Без анимации: горит ровно `count`.
    static func idle(_ count: Int) -> GaugeTickIgnition {
        GaugeTickIgnition(from: count, to: count, startedAt: 0)
    }

    /// Сколько делений меняет состояние.
    var changedCount: Int { abs(to - from) }

    /// Когда закончится последнее деление (от `startedAt`).
    var duration: TimeInterval {
        guard changedCount > 0 else { return 0 }
        return Double(changedCount - 1) * step + fade
    }

    func isFinished(at time: TimeInterval) -> Bool {
        time - startedAt >= duration
    }

    /// Сколько делений уже горит (первое меняется сразу, дальше — через каждые `step`).
    func litCount(at time: TimeInterval) -> Int {
        guard changedCount > 0 else { return to }
        let elapsed = time - startedAt
        guard elapsed >= 0 else { return from }
        let steps = min(Int((elapsed / step + 1e-9).rounded(.down)) + 1, changedCount)
        return to > from ? from + steps : from - steps
    }

    /// Яркость деления 0…1 в момент `time` (с плавным загоранием / угасанием за `fade`).
    func brightness(of index: Int, at time: TimeInterval) -> Double {
        let low = min(from, to)
        let high = max(from, to)
        if index < low { return 1 }
        if index >= high { return 0 }
        let elapsed = time - startedAt
        if to > from {
            let ignitesAt = Double(index - from) * step
            return ramp(elapsed - ignitesAt)
        } else {
            let goesOutAt = Double(from - 1 - index) * step
            return 1 - ramp(elapsed - goesOutAt)
        }
    }

    /// Новая цель с того, что горит сейчас (без скачка назад).
    func retargeted(to newTarget: Int, at time: TimeInterval) -> GaugeTickIgnition {
        var next = self
        next.from = litCount(at: time)
        next.to = newTarget
        next.startedAt = time
        return next
    }

    private func ramp(_ t: TimeInterval) -> Double {
        guard t >= 0 else { return 0 }
        guard fade > 0 else { return 1 }
        return min(t / fade, 1)
    }
}
