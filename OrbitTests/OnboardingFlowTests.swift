import Foundation
import Testing
@testable import Orbit

@Suite("Онбординг: правила")
struct OnboardingFlowTests {

    @Test("5 экранов по порядку, «Пропустить» везде, кроме имени")
    func pages() {
        #expect(OnboardingPage.allCases == [.name, .theme, .ai, .streak, .goals])
        #expect(OnboardingPage.count == 5)
        #expect(!OnboardingPage.name.canSkip)
        #expect(OnboardingPage.allCases.dropFirst().allSatisfy(\.canSkip))
        #expect(OnboardingPage.name.isFirst && OnboardingPage.goals.isLast)
        #expect(OnboardingPage.name.previous == nil)
        #expect(OnboardingPage.goals.next == nil)
        #expect(OnboardingPage.ai.next == .streak)
        #expect(OnboardingPage.ai.previous == .theme)
        #expect(OnboardingPage.theme.number == 2)
    }

    @Test("Имя: пустое и из пробелов — нельзя дальше; обрезка по краям и по длине")
    func name() {
        #expect(!OnboardingRules.isValidName(""))
        #expect(!OnboardingRules.isValidName("   \n "))
        #expect(OnboardingRules.isValidName(" Ренал "))
        #expect(OnboardingRules.normalizedName("  Ренал  ") == "Ренал")
        let long = String(repeating: "я", count: 60)
        #expect(OnboardingRules.normalizedName(long).count == OnboardingRules.maxNameLength)
    }

    @Test("Порог стрика: по умолчанию 70, шаг 5, пределы 50…100")
    func threshold() {
        #expect(OnboardingRules.defaultThreshold == 70)
        #expect(OnboardingRules.snappedThreshold(70) == 70)
        #expect(OnboardingRules.snappedThreshold(72.4) == 70)
        #expect(OnboardingRules.snappedThreshold(72.6) == 75)
        #expect(OnboardingRules.snappedThreshold(10) == 50)
        #expect(OnboardingRules.snappedThreshold(130) == 100)
        let all = stride(from: 50.0, through: 100.0, by: 0.5).map(OnboardingRules.snappedThreshold)
        #expect(Set(all) == Set(stride(from: 50, through: 100, by: 5)))
    }

    @Test("Цели по умолчанию: телефон 4 ч, фокус 2 ч")
    func goals() {
        #expect(OnboardingRules.defaultPhoneLimitMinutes == 240)
        #expect(OnboardingRules.defaultFocusGoalMinutes == 120)
    }

    @Test("Барабан: разложение минут, шаг, предел часов")
    func durationParts() {
        #expect(DurationParts(totalMinutes: 270) == DurationParts(hours: 4, minutes: 30))
        #expect(DurationParts(totalMinutes: 272, minuteStep: 5) == DurationParts(hours: 4, minutes: 30))
        #expect(DurationParts(totalMinutes: 273, minuteStep: 5) == DurationParts(hours: 4, minutes: 35))
        #expect(DurationParts(totalMinutes: 59 + 1, minuteStep: 5).totalMinutes == 60)
        #expect(DurationParts(totalMinutes: -10).totalMinutes == 0)
        #expect(DurationParts(totalMinutes: 16 * 60 + 30, minuteStep: 5, maxHours: 16) == DurationParts(hours: 16, minutes: 0))
        #expect(DurationParts(totalMinutes: 30 * 60, minuteStep: 5, maxHours: 16).totalMinutes == 16 * 60)
        #expect(DurationParts(totalMinutes: 15 * 60 + 55, minuteStep: 5, maxHours: 16).totalMinutes == 15 * 60 + 55)
    }

    @MainActor
    @Test("Mesh-палитра: 9 цветов из темы, углы сетки неподвижны")
    func meshPalette() {
        for theme in BuiltInThemes.all {
            #expect(MeshPalette.colors(for: theme).count == 9)
        }
        let a = MeshPalette.points(time: 0)
        let b = MeshPalette.points(time: 17.3)
        #expect(a.count == 9 && b.count == 9)
        for corner in [0, 2, 6, 8] { #expect(a[corner] == b[corner]) }
        #expect(a[4] != b[4])
        #expect(MeshPalette.points(time: 5, amplitude: 0) == ThemedBackground.meshPoints)
    }
}
