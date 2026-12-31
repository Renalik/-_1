import SwiftUI

/// Прокручиваемая страница онбординга: отступы по §2.1, при `centered` — контент по центру высоты.
struct OnboardingPageLayout<Content: View>: View {
    var centered = false
    @ViewBuilder var content: Content

    init(centered: Bool = false, @ViewBuilder content: () -> Content) {
        self.centered = centered
        self.content = content()
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.blockGap) {
                    content
                }
                .padding(.horizontal, Spacing.screenEdge)
                .padding(.vertical, Spacing.l)
                .frame(maxWidth: .infinity, minHeight: centered ? proxy.size.height : nil,
                       alignment: centered ? .center : .top)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
    }
}

/// Заголовок экрана онбординга.
struct OnboardingHeader: View {
    let titleKey: String
    var subtitleKey: String?
    var subtitleIsQuestion = false

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text(loc: titleKey)
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(theme.textPrimary.color)
            if let subtitleKey {
                Text(loc: subtitleKey)
                    .font(subtitleIsQuestion ? .title2.weight(.semibold) : .body)
                    .foregroundStyle(subtitleIsQuestion ? theme.textPrimary.color : theme.textSecondary.color)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, Spacing.s)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Точки-индикатор страниц: текущая — вытянутая капсула акцента.
struct OnboardingPageDots: View {
    let current: OnboardingPage

    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: Spacing.s) {
            ForEach(OnboardingPage.allCases) { page in
                let isCurrent = page == current
                Capsule()
                    .fill(isCurrent ? theme.accent.color : theme.textPrimary.color.opacity(Opacity.inactiveDot))
                    .frame(width: isCurrent ? Sizes.pageDotActiveWidth : Sizes.pageDot, height: Sizes.pageDot)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: L10n.format("onboarding.pageIndicator", current.number, OnboardingPage.count)))
    }
}

/// Подложка поля ввода внутри стеклянной карточки.
struct OnboardingFieldBackground: ViewModifier {
    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, Spacing.m)
            .padding(.vertical, Spacing.m)
            .background(theme.textPrimary.color.opacity(Opacity.fieldFill),
                        in: RoundedRectangle(cornerRadius: Spacing.m, style: .continuous))
    }
}

extension View {
    func onboardingField() -> some View { modifier(OnboardingFieldBackground()) }
}

/// Строка-пояснение с иконкой (восстановители, разрешения).
struct OnboardingInfoRow: View {
    let systemImage: String
    let text: String

    @Environment(\.theme) private var theme

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.m) {
            Image(systemName: systemImage)
                .foregroundStyle(theme.accent.color)
                .frame(width: Spacing.xl)
            Text(verbatim: text)
                .font(.subheadline)
                .foregroundStyle(theme.textPrimary.color)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
