import SwiftUI

/// Экран 1: «Привет! Я Orbit. Как тебя зовут?» + поле имени (§13).
struct OnboardingNamePage: View {
    @Bindable var model: OnboardingModel
    let onSubmit: () -> Void

    @Environment(\.theme) private var theme
    @FocusState private var isFocused: Bool

    var body: some View {
        OnboardingPageLayout(centered: true) {
            Image(systemName: "circle.circle")
                .font(.system(size: Sizes.heroNumber, weight: .light))
                .foregroundStyle(theme.accent.color)
                .symbolEffect(.breathe)
                .accessibilityHidden(true)

            OnboardingHeader(titleKey: "onboarding.name.title",
                             subtitleKey: "onboarding.name.question",
                             subtitleIsQuestion: true)

            GlassCard(interactive: false) {
                TextField(text: $model.name, prompt: Text(loc: "onboarding.name.placeholder")) {
                    Text(loc: "onboarding.name.placeholder")
                }
                .font(.title3.weight(.semibold))
                .textContentType(.givenName)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.next)
                .focused($isFocused)
                .onSubmit {
                    if model.canProceedFromName { onSubmit() }
                }
                .onChange(of: model.name) { _, newValue in
                    if newValue.count > OnboardingRules.maxNameLength {
                        model.name = String(newValue.prefix(OnboardingRules.maxNameLength))
                    }
                }
            }

            Text(loc: "onboarding.name.hint")
                .font(.footnote)
                .foregroundStyle(theme.textSecondary.color)
                .padding(.horizontal, Spacing.xs)
        }
        .task {
            // Клавиатура сразу, но после анимации появления экрана.
            try? await Task.sleep(for: .milliseconds(450))
            isFocused = true
        }
    }
}

#Preview("Имя — светлая") {
    OnboardingPreviewHost(page: .name, theme: BuiltInThemes.claudeLight)
}

#Preview("Имя — тёмная") {
    OnboardingPreviewHost(page: .name, theme: BuiltInThemes.claudeDark)
}
