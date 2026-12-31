import SwiftUI

/// Экран 3: провайдер ИИ с поиском, API-ключ, «Проверить», «Можно настроить позже» (§13, §7.2).
/// Выбор сохраняется при завершении онбординга (`AIProviderConfig` + ключ в Keychain).
struct OnboardingAIPage: View {
    @Bindable var model: OnboardingModel
    let onLater: () -> Void

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focusedField: Field?

    private enum Field: Hashable { case search, key, baseURL }
    private static let keyCardID = "onboarding.ai.keyCard"

    var body: some View {
        ScrollViewReader { proxy in
            OnboardingPageLayout {
                OnboardingHeader(titleKey: "onboarding.ai.title", subtitleKey: "onboarding.ai.subtitle")
                    .id(Self.keyCardID)

                if let preset = model.selectedPreset {
                    keyCard(for: preset)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                searchField
                providerList

                VStack(alignment: .leading, spacing: Spacing.s) {
                    GlassButton(loc: "onboarding.ai.later", systemImage: "clock", fillsWidth: true, action: onLater)
                    Text(loc: "onboarding.ai.laterHint")
                        .font(.footnote)
                        .foregroundStyle(theme.textSecondary.color)
                        .padding(.horizontal, Spacing.xs)
                }
                .padding(.top, Spacing.s)
            }
            .onChange(of: model.selectedProviderID) { _, newID in
                guard newID != nil else { return }
                withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
                    proxy.scrollTo(Self.keyCardID, anchor: .top)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: model.selectedProviderID)
        .sensoryFeedback(trigger: model.keyCheck) { _, new in
            switch new {
            case .finished(.valid): .success
            case .finished: .error
            default: nil
            }
        }
    }

    // MARK: Поиск

    private var searchField: some View {
        HStack(spacing: Spacing.s) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(theme.textSecondary.color)
            TextField(text: $model.providerQuery, prompt: Text(loc: "onboarding.ai.search")) {
                Text(loc: "onboarding.ai.search")
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.search)
            .focused($focusedField, equals: .search)
            if !model.providerQuery.isEmpty {
                Button {
                    model.providerQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(theme.textSecondary.color)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(loc: "onboarding.ai.clearSearch"))
            }
        }
        .foregroundStyle(theme.textPrimary.color)
        .padding(.horizontal, Spacing.l)
        .frame(minHeight: Sizes.iconButton)
        .themedSurface(Capsule(), interactive: false)
    }

    // MARK: Список

    private var providerList: some View {
        let providers = model.filteredProviders(customTitle: customTitle)
        return GlassCard(interactive: false, padding: Spacing.s) {
            if providers.isEmpty {
                Text(loc: "onboarding.ai.empty")
                    .font(.subheadline)
                    .foregroundStyle(theme.textSecondary.color)
                    .frame(maxWidth: .infinity)
                    .padding(Spacing.l)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(Array(providers.enumerated()), id: \.element.id) { index, preset in
                        providerRow(preset)
                        if index < providers.count - 1 {
                            Rectangle()
                                .fill(theme.textPrimary.color.opacity(Opacity.hairline))
                                .frame(height: 1)
                                .padding(.leading, Sizes.providerBadge + Spacing.m + Spacing.s)
                        }
                    }
                }
            }
        }
    }

    private func providerRow(_ preset: AIProviderPreset) -> some View {
        let isSelected = model.selectedProviderID == preset.id
        return Button {
            withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
                model.selectProvider(preset)
            }
        } label: {
            HStack(spacing: Spacing.m) {
                Text(verbatim: String(title(for: preset).prefix(1)))
                    .font(.headline)
                    .foregroundStyle(theme.accent.color)
                    .frame(width: Sizes.providerBadge, height: Sizes.providerBadge)
                    .background(theme.accent.color.opacity(Opacity.selectionFill), in: Circle())
                VStack(alignment: .leading, spacing: Spacing.xs / 2) {
                    Text(verbatim: title(for: preset))
                        .font(.body.weight(.semibold))
                        .foregroundStyle(theme.textPrimary.color)
                    Text(loc: preset.kind.titleKey)
                        .font(.caption)
                        .foregroundStyle(theme.textSecondary.color)
                }
                Spacer(minLength: Spacing.s)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? theme.accent.color : theme.textSecondary.color)
            }
            .padding(.horizontal, Spacing.s)
            .padding(.vertical, Spacing.s)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: Ключ

    private func keyCard(for preset: AIProviderPreset) -> some View {
        GlassCard(interactive: false) {
            VStack(alignment: .leading, spacing: Spacing.m) {
                Text(verbatim: L10n.format("onboarding.ai.keyTitle", title(for: preset)))
                    .font(.headline)

                if preset.isCustom {
                    TextField(text: $model.customBaseURL, prompt: Text(loc: "onboarding.ai.baseURLPlaceholder")) {
                        Text(loc: "onboarding.ai.baseURLPlaceholder")
                    }
                    .keyboardType(.URL)
                    .textContentType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .baseURL)
                    .onboardingField()
                }

                SecureField(text: $model.apiKey,
                            prompt: Text(loc: preset.isCustom ? "onboarding.ai.keyOptionalPlaceholder"
                                                              : "onboarding.ai.keyPlaceholder")) {
                    Text(loc: "onboarding.ai.keyPlaceholder")
                }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focusedField, equals: .key)
                .submitLabel(.done)
                .onSubmit { model.checkKey() }
                .onboardingField()

                HStack(spacing: Spacing.m) {
                    GlassButton(loc: "onboarding.ai.check", systemImage: "checkmark.shield", size: .regular) {
                        focusedField = nil
                        model.checkKey()
                    }
                    .disabled(!model.canCheckKey)

                    keyStatus
                    Spacer(minLength: 0)
                }

                Text(loc: "onboarding.ai.keychainNote")
                    .font(.caption)
                    .foregroundStyle(theme.textSecondary.color)
            }
        }
    }

    @ViewBuilder
    private var keyStatus: some View {
        switch model.keyCheck {
        case .idle:
            EmptyView()
        case .checking:
            HStack(spacing: Spacing.s) {
                ProgressView()
                Text(loc: "onboarding.ai.checking")
            }
            .font(.subheadline)
            .foregroundStyle(theme.textSecondary.color)
        case .finished(let result):
            Label {
                Text(loc: Self.statusKey(result))
            } icon: {
                Image(systemName: Self.statusIcon(result))
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(statusColor(result))
            .transition(.opacity)
        }
    }

    private static func statusKey(_ result: AIKeyCheckResult) -> String {
        switch result {
        case .valid: "onboarding.ai.valid"
        case .invalid: "onboarding.ai.invalid"
        case .unreachable: "onboarding.ai.unreachable"
        }
    }

    private static func statusIcon(_ result: AIKeyCheckResult) -> String {
        switch result {
        case .valid: "checkmark.circle.fill"
        case .invalid: "xmark.octagon.fill"
        case .unreachable: "wifi.exclamationmark"
        }
    }

    private func statusColor(_ result: AIKeyCheckResult) -> Color {
        switch result {
        case .valid: theme.checkbox.done.color
        case .invalid: theme.checkbox.missed.color
        case .unreachable: theme.checkbox.partial.color
        }
    }

    // MARK: Названия

    private var customTitle: String { L10n.string("ai.provider.custom") }

    private func title(for preset: AIProviderPreset) -> String {
        preset.isCustom ? customTitle : preset.displayName
    }
}

#Preview("ИИ — светлая") {
    OnboardingPreviewHost(page: .ai, theme: BuiltInThemes.sky)
}

#Preview("ИИ — тёмная") {
    OnboardingPreviewHost(page: .ai, theme: BuiltInThemes.midnight)
}
