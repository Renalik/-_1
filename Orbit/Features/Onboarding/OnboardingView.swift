import SwiftUI
import SwiftData
import UIKit

/// Онбординг при первом запуске (§13): 5 экранов на анимированном mesh-градиенте,
/// стеклянные карточки, точки-индикатор, «Пропустить» везде, кроме экрана имени.
///
/// «Пропустить» завершает онбординг сразу: введённое имя и всё выбранное к этому моменту
/// сохраняется, остальное — по умолчанию. «Начать» на последнем экране — конфетти и главная.
struct OnboardingView: View {
    /// Тема, которой онбординг перекрашен прямо сейчас (выбор на экране 2). Держит `RootView`.
    @Binding var previewThemeID: String?
    /// Запуск конфетти поверх всего (рисует `RootView`, чтобы оно продолжалось на главной).
    var onCelebrate: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var model: OnboardingModel

    /// Пауза между стартом конфетти и переходом на главную.
    private static let celebrationLead: Duration = .milliseconds(900)

    init(model: OnboardingModel? = nil,
         previewThemeID: Binding<String?>,
         onCelebrate: @escaping () -> Void = {}) {
        _model = State(initialValue: model ?? OnboardingModel())
        _previewThemeID = previewThemeID
        self.onCelebrate = onCelebrate
    }

    var body: some View {
        ZStack {
            AnimatedMeshBackground()

            page
                .id(model.page)
                .transition(pageTransition)
        }
        .safeAreaInset(edge: .top, spacing: 0) { topBar }
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
        .foregroundStyle(theme.textPrimary.color)
        .allowsHitTesting(!model.isFinishing)
        .sensoryFeedback(.impact(weight: .light), trigger: model.page)
        .sensoryFeedback(.success, trigger: model.isFinishing) { _, finishing in finishing }
    }

    // MARK: Экраны

    @ViewBuilder
    private var page: some View {
        switch model.page {
        case .name:
            OnboardingNamePage(model: model, onSubmit: goNext)
        case .theme:
            OnboardingThemePage(model: model, previewThemeID: $previewThemeID)
        case .ai:
            OnboardingAIPage(model: model, onLater: goNext)
        case .streak:
            OnboardingStreakPage(model: model)
        case .goals:
            OnboardingGoalsPage(model: model)
        }
    }

    private var pageTransition: AnyTransition {
        reduceMotion ? .opacity : .push(from: model.movingForward ? .trailing : .leading)
    }

    // MARK: Верх: «Назад» и «Пропустить»

    private var topBar: some View {
        HStack {
            if !model.page.isFirst {
                GlassIconButton(systemImage: "chevron.backward", accessibilityKey: "onboarding.back", action: goBack)
                    .transition(.opacity)
            }
            Spacer()
            if model.page.canSkip {
                GlassButton(loc: "onboarding.skip", size: .regular) { finish(celebrate: false) }
                    .transition(.opacity)
            }
        }
        .frame(minHeight: Sizes.iconButton)
        .padding(.horizontal, Spacing.screenEdge)
        .padding(.top, Spacing.s)
    }

    // MARK: Низ: точки и главная кнопка

    private var bottomBar: some View {
        VStack(spacing: Spacing.l) {
            OnboardingPageDots(current: model.page)
            GlassButton(loc: model.page.isLast ? "onboarding.start" : "onboarding.next",
                        systemImage: model.page.isLast ? "sparkles" : nil,
                        kind: .prominent,
                        fillsWidth: true) {
                if model.page.isLast { finish(celebrate: true) } else { goNext() }
            }
            .disabled(!model.canProceed)
        }
        .padding(.horizontal, Spacing.screenEdge)
        .padding(.top, Spacing.m)
        .padding(.bottom, Spacing.s)
    }

    // MARK: Действия

    private func goNext() {
        hideKeyboard()
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) { model.goNext() }
    }

    private func goBack() {
        hideKeyboard()
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) { model.goBack() }
    }

    private func finish(celebrate: Bool) {
        guard !model.isFinishing else { return }
        hideKeyboard()
        model.beginFinishing()
        if celebrate { onCelebrate() }
        Task { @MainActor in
            if celebrate { try? await Task.sleep(for: Self.celebrationLead) }
            withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
                model.complete(in: modelContext)
            }
        }
    }

    private func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

// MARK: - Превью

/// Хост для превью экранов онбординга в заданной теме.
struct OnboardingPreviewHost: View {
    let page: OnboardingPage
    let theme: Theme
    var name = "Alex"

    @State private var previewThemeID: String?
    @State private var container = OrbitModelContainer.memory()

    var body: some View {
        OnboardingView(model: .preview(page: page, name: page == .name ? "" : name),
                       previewThemeID: $previewThemeID)
            .environment(ThemeManager())
            .environment(\.theme, theme)
            .preferredColorScheme(theme.colorScheme)
            .modelContainer(container)
    }
}

#Preview("Онбординг — светлая") {
    OnboardingPreviewHost(page: .name, theme: BuiltInThemes.claudeLight)
}

#Preview("Онбординг — тёмная") {
    OnboardingPreviewHost(page: .name, theme: BuiltInThemes.claudeDark)
}
