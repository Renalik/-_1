import SwiftUI

/// Экран 2: «Светлые | Тёмные», сетка превью; тап сразу перекрашивает онбординг (§13).
/// Выбирается одна светлая и одна тёмная тема — `ThemeManager.activate`.
struct OnboardingThemePage: View {
    @Bindable var model: OnboardingModel
    @Binding var previewThemeID: String?

    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let columns = [GridItem(.adaptive(minimum: Sizes.themePreview.width), spacing: Spacing.m, alignment: .top)]

    var body: some View {
        OnboardingPageLayout {
            OnboardingHeader(titleKey: "onboarding.theme.title", subtitleKey: "onboarding.theme.subtitle")

            GlassSegmentedControl(selection: $model.themeSegment,
                                  options: OnboardingModel.ThemeSegment.allCases) { segment in
                Text(loc: segment.titleKey)
            }

            selectionSummary

            LazyVGrid(columns: columns, alignment: .leading, spacing: Spacing.l) {
                ForEach(themes) { item in
                    ThemePreviewCard(theme: item, isSelected: themeManager.isActive(item)) {
                        select(item)
                    }
                }
            }
            .padding(.top, Spacing.xs)
        }
        .onAppear {
            // Сегмент — под текущий вид онбординга (если тему ещё не трогали — под схему системы).
            let shownDark = previewThemeID.flatMap(themeManager.theme(id:))?.isDark ?? (colorScheme == .dark)
            model.themeSegment = shownDark ? .dark : .light
        }
        .onChange(of: model.themeSegment) { _, segment in
            withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
                previewThemeID = (segment == .dark ? themeManager.activeDark : themeManager.activeLight).id
            }
        }
        .sensoryFeedback(.selection, trigger: themeManager.activeLightID + themeManager.activeDarkID)
    }

    private var themes: [Theme] {
        model.themeSegment == .dark ? themeManager.darkThemes : themeManager.lightThemes
    }

    private var selectionSummary: some View {
        HStack(spacing: Spacing.m) {
            Label {
                Text(verbatim: themeManager.activeLight.name)
            } icon: {
                Image(systemName: "sun.max.fill")
            }
            Label {
                Text(verbatim: themeManager.activeDark.name)
            } icon: {
                Image(systemName: "moon.fill")
            }
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(theme.textSecondary.color)
        .padding(.horizontal, Spacing.xs)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: L10n.format("onboarding.theme.selection",
                                                       themeManager.activeLight.name,
                                                       themeManager.activeDark.name)))
    }

    private func select(_ item: Theme) {
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
            themeManager.activate(item)
            previewThemeID = item.id
        }
    }
}

#Preview("Тема — светлая") {
    OnboardingPreviewHost(page: .theme, theme: BuiltInThemes.claudeLight)
}

#Preview("Тема — тёмная") {
    OnboardingPreviewHost(page: .theme, theme: BuiltInThemes.claudeDark)
}
