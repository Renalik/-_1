import Foundation
import Testing
@testable import Orbit

@Suite("Прогресс-бар: стили «Деления» и «Стекло»")
struct GaugeStylesTests {

    // MARK: «Деления» — раскладка (§10.1-3)

    @Test("54 деления: первое в начале дуги (135°), последнее в конце (405°), шаг равный")
    func tickPositions() {
        let layout = GaugeTickLayout.standard
        #expect(layout.count == 54)
        #expect(layout.position(of: 0) == 0)
        #expect(layout.position(of: 53) == 1)
        #expect(abs(layout.degrees(of: 0) - 135) < 1e-9)
        #expect(abs(layout.degrees(of: 53) - 405) < 1e-9)
        let step = layout.degrees(of: 1) - layout.degrees(of: 0)
        #expect(abs(step - 270.0 / 53) < 1e-9)
        #expect(abs((layout.degrees(of: 30) - layout.degrees(of: 29)) - step) < 1e-9)
    }

    @Test("Маркеры каждые 25 %: 0, 13, 26, 39, 53 — не дальше четверти")
    func tickMarkers() {
        let layout = GaugeTickLayout.standard
        #expect(layout.markerIndices == [0, 13, 26, 39, 53])
        for (marker, quarter) in zip(layout.markerIndices, [0.0, 0.25, 0.5, 0.75, 1]) {
            #expect(layout.position(of: marker) <= quarter + 1e-9)
        }
        #expect(layout.isMarker(26))
        #expect(!layout.isMarker(27))
    }

    @Test("Маркер загорается ровно на своей четверти")
    func markerLitAtQuarter() {
        let layout = GaugeTickLayout.standard
        for (marker, quarter) in zip(layout.markerIndices.dropFirst(), [0.25, 0.5, 0.75, 1]) {
            #expect(layout.litCount(for: quarter) > marker)
        }
    }

    @Test("Горящие деления: 0 — ни одного, чуть больше нуля — первое, 100 % — все, за пределами — зажимается")
    func litCount() {
        let layout = GaugeTickLayout.standard
        #expect(layout.litCount(for: 0) == 0)
        #expect(layout.litCount(for: -0.3) == 0)
        #expect(layout.litCount(for: .nan) == 0)
        #expect(layout.litCount(for: 0.001) == 1)
        #expect(layout.litCount(for: 0.5) == 27)
        #expect(layout.litCount(for: 0.72) == 39)
        #expect(layout.litCount(for: 1) == 54)
        #expect(layout.litCount(for: 1.4) == 54)
    }

    @Test("Текущее деление — последнее горящее")
    func currentTick() {
        let layout = GaugeTickLayout.standard
        #expect(layout.currentIndex(litCount: 0) == nil)
        #expect(layout.currentIndex(litCount: 1) == 0)
        #expect(layout.currentIndex(litCount: 39) == 38)
        #expect(layout.currentIndex(litCount: 80) == 53)
    }

    // MARK: «Деления» — зажигание по одному через 15 мс

    @Test("Рост: первое сразу, дальше по одному через 15 мс, потом стоит")
    func ignitionGrowth() {
        let ignition = GaugeTickIgnition(from: 10, to: 14, startedAt: 100)
        #expect(ignition.step == 0.015)
        #expect(ignition.litCount(at: 99) == 10)
        #expect(ignition.litCount(at: 100) == 11)
        #expect(ignition.litCount(at: 100.014) == 11)
        #expect(ignition.litCount(at: 100.015) == 12)
        #expect(ignition.litCount(at: 100.045) == 14)
        #expect(ignition.litCount(at: 105) == 14)
        #expect(abs(ignition.duration - 0.045) < 1e-9)
        #expect(!ignition.isFinished(at: 100.02))
        #expect(ignition.isFinished(at: 100.05))
    }

    @Test("Уменьшение: гаснут по одному с конца")
    func ignitionShrink() {
        let ignition = GaugeTickIgnition(from: 20, to: 17, startedAt: 0)
        #expect(ignition.litCount(at: 0) == 19)
        #expect(ignition.litCount(at: 0.015) == 18)
        #expect(ignition.litCount(at: 0.03) == 17)
        #expect(ignition.litCount(at: 1) == 17)
        #expect(ignition.brightness(of: 19, at: 0.001) == 0)
        #expect(ignition.brightness(of: 17, at: 0.001) == 1)
        #expect(ignition.brightness(of: 17, at: 0.031) == 0)
    }

    @Test("Яркость: горевшие — 1, будущие — плавно за fade, негорящие — 0")
    func ignitionBrightness() {
        let ignition = GaugeTickIgnition(from: 2, to: 5, startedAt: 0, fade: 0.1)
        #expect(ignition.brightness(of: 0, at: 0) == 1)
        #expect(abs(ignition.brightness(of: 2, at: 0.05) - 0.5) < 1e-9)
        #expect(ignition.brightness(of: 3, at: 0.015) == 0)
        #expect(abs(ignition.brightness(of: 3, at: 0.065) - 0.5) < 1e-9)
        #expect(ignition.brightness(of: 4, at: 1) == 1)
        #expect(ignition.brightness(of: 5, at: 1) == 0)
        #expect(abs(ignition.duration - (0.03 + 0.1)) < 1e-9)
    }

    @Test("Новая цель посреди зажигания — от того, что горит сейчас, без скачка")
    func ignitionRetarget() {
        let first = GaugeTickIgnition(from: 0, to: 40, startedAt: 0)
        let second = first.retargeted(to: 5, at: 0.1)
        #expect(second.from == 7)
        #expect(second.to == 5)
        #expect(second.startedAt == 0.1)
        #expect(second.litCount(at: 0.1) == 6)
        #expect(second.litCount(at: 0.2) == 5)
    }

    @Test("Без изменений — ничего не анимируется")
    func ignitionIdle() {
        let idle = GaugeTickIgnition.idle(12)
        #expect(idle.changedCount == 0)
        #expect(idle.duration == 0)
        #expect(idle.litCount(at: 5) == 12)
        #expect(idle.brightness(of: 11, at: 0) == 1)
        #expect(idle.brightness(of: 12, at: 0) == 0)
    }

    // MARK: «Стекло» — волна и пузырёк (§10.1-2)

    @Test("Волна: амплитуда 2 pt, одна волна на ширину трубки")
    func liquidWave() {
        let samples = (0...200).map { GaugeLiquidWave.offset(across: Double($0) / 200, phase: 0.7, amplitude: 2) }
        #expect(samples.allSatisfy { abs($0) <= 2 + 1e-9 })
        #expect((samples.max() ?? 0) > 1.99)
        #expect((samples.min() ?? 0) < -1.99)
        #expect(abs(GaugeLiquidWave.offset(across: 0, phase: 0.7, amplitude: 2)
                    - GaugeLiquidWave.offset(across: 1, phase: 0.7, amplitude: 2)) < 1e-9)
        #expect(GaugeLiquidWave.offset(across: 0.25, phase: 0, amplitude: 2) == 2)
    }

    @Test("Фаза волны: полный пробег за период, время до эпохи — тоже 0…2π")
    func wavePhase() {
        #expect(GaugeLiquidWave.phase(at: 0, period: 1.4) == 0)
        #expect(abs(GaugeLiquidWave.phase(at: 0.7, period: 1.4) - .pi) < 1e-9)
        #expect(abs(GaugeLiquidWave.phase(at: 2.1, period: 1.4) - .pi) < 1e-9)
        let negative = GaugeLiquidWave.phase(at: -0.35, period: 1.4)
        #expect(abs(negative - 1.5 * .pi) < 1e-9)
        #expect(GaugeLiquidWave.phase(at: 5, period: 0) == 0)
    }

    @Test("Пузырёк: только при росте и не чаще интервала")
    func bubblePolicy() {
        #expect(GaugeBubblePolicy.shouldSpawn(previous: 0.4, current: 0.5, lastSpawn: nil, now: 10, minInterval: 1.2))
        #expect(!GaugeBubblePolicy.shouldSpawn(previous: 0.5, current: 0.4, lastSpawn: nil, now: 10, minInterval: 1.2))
        #expect(!GaugeBubblePolicy.shouldSpawn(previous: 0.5, current: 0.5001, lastSpawn: nil, now: 10, minInterval: 1.2))
        #expect(!GaugeBubblePolicy.shouldSpawn(previous: 0.4, current: 0.5, lastSpawn: 9.5, now: 10, minInterval: 1.2))
        #expect(GaugeBubblePolicy.shouldSpawn(previous: 0.4, current: 0.5, lastSpawn: 8.8, now: 10, minInterval: 1.2))
        #expect(!GaugeBubblePolicy.shouldSpawn(previous: .nan, current: 0.5, lastSpawn: nil, now: 10, minInterval: 1.2))
    }

    @Test("Полёт пузырька: появляется, всплывает к внешнему краю, лопается")
    func bubbleMotion() {
        let start = GaugeBubbleMotion.at(0)
        #expect(start.rise == 0)
        #expect(start.opacity == 0)
        #expect(start.scale == 0.5)
        let middle = GaugeBubbleMotion.at(0.5)
        #expect(middle.opacity == 1)
        #expect(middle.scale == 1)
        #expect(middle.rise > 0.5)
        let end = GaugeBubbleMotion.at(1)
        #expect(end.rise == 1)
        #expect(end.opacity == 0)
        #expect(end.scale > 1)
        #expect(GaugeBubbleMotion.at(3) == end)
        // Всплывает монотонно.
        let rises = stride(from: 0.0, through: 1, by: 0.05).map { GaugeBubbleMotion.at($0).rise }
        #expect(zip(rises, rises.dropFirst()).allSatisfy { $0 <= $1 })
    }
}
