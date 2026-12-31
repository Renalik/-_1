import SwiftUI

/// Экран 4: порог стрика 50–100 % (шаг 5, по умолчанию 70), живой огонёк, восстановители (§13, §9).
struct OnboardingStreakPage: View {
    @Bindable var model: OnboardingModel

    @Environment(\.theme) private var theme

    private let rules = StreakRules()

    var body: some View {
        OnboardingPageLayout {
            OnboardingHeader(titleKey: "onboarding.streak.title",
                             subtitleKey: "onboarding.streak.question",
                             subtitleIsQuestion: true)

            GlassCard(interactive: false) {
                VStack(spacing: Spacing.l) {
                    StreakFlameView(intensity: intensity)
                        .frame(width: Sizes.onboardingFlame.width, height: Sizes.onboardingFlame.height)
                        .animation(Motion.spring, value: model.threshold)

                    Text(verbatim: L10n.format("percent.value", model.threshold))
                        .font(.system(size: Sizes.heroNumber, weight: .bold))
                        .monospacedDigit()
                        .contentTransition(.numericText(value: Double(model.threshold)))
                        .animation(Motion.spring, value: model.threshold)
                        .accessibilityHidden(true)

                    Slider(value: thresholdBinding,
                           in: Double(OnboardingRules.thresholdRange.lowerBound)...Double(OnboardingRules.thresholdRange.upperBound),
                           step: Double(OnboardingRules.thresholdStep)) {
                        Text(loc: "onboarding.streak.sliderLabel")
                    } minimumValueLabel: {
                        Text(verbatim: L10n.format("percent.value", OnboardingRules.thresholdRange.lowerBound))
                    } maximumValueLabel: {
                        Text(verbatim: L10n.format("percent.value", OnboardingRules.thresholdRange.upperBound))
                    }
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(theme.textSecondary.color)
                    .tint(theme.accent.color)
                    .accessibilityValue(Text(verbatim: L10n.format("percent.value", model.threshold)))

                    Text(verbatim: L10n.format("onboarding.streak.rule", model.threshold))
                        .font(.footnote)
                        .foregroundStyle(theme.textSecondary.color)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
            }

            GlassCard(interactive: false) {
                VStack(alignment: .leading, spacing: Spacing.m) {
                    Label {
                        Text(loc: "onboarding.restorers.title")
                    } icon: {
                        Image(systemName: "bandage.fill")
                            .foregroundStyle(theme.accent.color)
                    }
                    .font(.headline)

                    OnboardingInfoRow(systemImage: "plus.circle.fill",
                                      text: L10n.format("onboarding.restorers.earn",
                                                        rules.restorerEvery, rules.maxRestorers))
                    OnboardingInfoRow(systemImage: "clock.arrow.circlepath",
                                      text: L10n.format("onboarding.restorers.use", rules.restoreWindowDays))
                    OnboardingInfoRow(systemImage: "flame",
                                      text: L10n.string("onboarding.restorers.burn"))
                    OnboardingInfoRow(systemImage: "calendar.badge.minus",
                                      text: L10n.string("onboarding.restorers.emptyDay"))
                }
            }
        }
        .sensoryFeedback(.selection, trigger: model.threshold)
    }

    /// 0 при 50 %, 1 при 100 %: огонёк растёт и светится ярче вместе с порогом.
    private var intensity: Double {
        let range = OnboardingRules.thresholdRange
        return Double(model.threshold - range.lowerBound) / Double(range.upperBound - range.lowerBound)
    }

    private var thresholdBinding: Binding<Double> {
        Binding(
            get: { Double(model.threshold) },
            set: { model.threshold = OnboardingRules.snappedThreshold($0) }
        )
    }
}

#Preview("Огонёк — светлая") {
    OnboardingPreviewHost(page: .streak, theme: BuiltInThemes.peach)
}

#Preview("Огонёк — тёмная") {
    OnboardingPreviewHost(page: .streak, theme: BuiltInThemes.ember)
}
