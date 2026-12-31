import SwiftUI
import UIKit

/// Экран 5: лимит телефона (барабан, 4 ч), цель фокуса (2 ч), разрешения (§13).
/// Уведомления — настоящий запрос; «Экранное время» и «Быстрые команды» — заглушки за протоколом.
struct OnboardingGoalsPage: View {
    @Bindable var model: OnboardingModel

    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var showsShortcutsGuide = false

    var body: some View {
        OnboardingPageLayout {
            OnboardingHeader(titleKey: "onboarding.goals.title", subtitleKey: "onboarding.goals.subtitle")

            goalCard(titleKey: "onboarding.goals.phoneLimit", systemImage: "iphone",
                     minutes: $model.phoneLimitMinutes)
            goalCard(titleKey: "onboarding.goals.focusGoal", systemImage: "scope",
                     minutes: $model.focusGoalMinutes)

            GlassCard(interactive: false) {
                VStack(alignment: .leading, spacing: Spacing.m) {
                    Text(loc: "onboarding.permissions.title")
                        .font(.headline)
                    ForEach(PermissionKind.allCases) { kind in
                        permissionRow(kind)
                    }
                }
            }

            Text(loc: "onboarding.goals.hint")
                .font(.footnote)
                .foregroundStyle(theme.textSecondary.color)
                .padding(.horizontal, Spacing.xs)
        }
        .task { await model.refreshPermissions() }
        .onChange(of: scenePhase) { _, phase in
            // Вернулись из системных Настроек — перечитать статус уведомлений.
            if phase == .active { Task { await model.refreshPermissions() } }
        }
        .sheet(isPresented: $showsShortcutsGuide) {
            FocusShortcutsGuideSheet()
                .task { await model.request(.focusShortcuts) }
        }
    }

    // MARK: Цели

    private func goalCard(titleKey: String, systemImage: String, minutes: Binding<Int>) -> some View {
        GlassCard(interactive: false) {
            VStack(spacing: Spacing.s) {
                HStack {
                    Label {
                        Text(loc: titleKey)
                    } icon: {
                        Image(systemName: systemImage).foregroundStyle(theme.accent.color)
                    }
                    .font(.headline)
                    Spacer()
                    Text(verbatim: DurationText.short(minutes: minutes.wrappedValue))
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(theme.textSecondary.color)
                        .contentTransition(.numericText())
                }
                DurationWheelPicker(totalMinutes: minutes,
                                    maxHours: OnboardingRules.goalMaxHours,
                                    minuteStep: OnboardingRules.goalMinuteStep)
            }
        }
    }

    // MARK: Разрешения

    private func permissionRow(_ kind: PermissionKind) -> some View {
        HStack(alignment: .center, spacing: Spacing.m) {
            Image(systemName: kind.systemImage)
                .font(.title3)
                .foregroundStyle(theme.accent.color)
                .frame(width: Sizes.providerBadge)
            VStack(alignment: .leading, spacing: Spacing.xs / 2) {
                Text(loc: kind.titleKey)
                    .font(.subheadline.weight(.semibold))
                Text(loc: kind.detailKey)
                    .font(.caption)
                    .foregroundStyle(theme.textSecondary.color)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Spacing.s)
            permissionControl(kind)
        }
    }

    @ViewBuilder
    private func permissionControl(_ kind: PermissionKind) -> some View {
        let state = model.state(of: kind)
        if model.requestingPermission == kind {
            ProgressView()
        } else {
            switch state {
            case .notDetermined:
                GlassButton(loc: kind == .focusShortcuts ? "permission.action.open" : "permission.action.allow",
                            kind: .prominent, size: .small) {
                    act(on: kind)
                }
            case .granted:
                statusLabel("permission.state.granted", systemImage: "checkmark.circle.fill",
                            color: theme.checkbox.done.color)
            case .denied:
                Button {
                    openSystemSettings()
                } label: {
                    statusLabel("permission.state.denied", systemImage: "gearshape",
                                color: theme.checkbox.missed.color)
                }
                .buttonStyle(.plain)
            case .deferred:
                Button {
                    if kind == .focusShortcuts { showsShortcutsGuide = true }
                } label: {
                    statusLabel("permission.state.deferred", systemImage: "clock.badge.checkmark",
                                color: theme.checkbox.partial.color)
                }
                .buttonStyle(.plain)
                .disabled(kind != .focusShortcuts)
            case .unavailable:
                statusLabel("permission.state.unavailable", systemImage: "nosign",
                            color: theme.textSecondary.color)
            }
        }
    }

    private func statusLabel(_ key: String, systemImage: String, color: Color) -> some View {
        Label {
            Text(loc: key)
        } icon: {
            Image(systemName: systemImage)
        }
        .labelStyle(.titleAndIcon)
        .font(.caption.weight(.semibold))
        .foregroundStyle(color)
        .multilineTextAlignment(.trailing)
    }

    private func act(on kind: PermissionKind) {
        switch kind {
        case .focusShortcuts:
            showsShortcutsGuide = true
        case .notifications, .screenTime:
            Task { await model.request(kind) }
        }
    }

    private func openSystemSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }
}

/// Инструкция «Добавить Быстрые команды фокуса». Имена команд и запуск — подэтап 7.1.
struct FocusShortcutsGuideSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.theme) private var theme

    private let steps = [
        "shortcuts.guide.step1",
        "shortcuts.guide.step2",
        "shortcuts.guide.step3",
        "shortcuts.guide.step4",
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.blockGap) {
                    Text(loc: "shortcuts.guide.intro")
                        .font(.body)
                        .foregroundStyle(theme.textSecondary.color)
                    ForEach(Array(steps.enumerated()), id: \.offset) { index, key in
                        HStack(alignment: .firstTextBaseline, spacing: Spacing.m) {
                            Text(verbatim: "\(index + 1)")
                                .font(.headline.monospacedDigit())
                                .foregroundStyle(theme.accent.color)
                            Text(loc: key)
                                .font(.body)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    GlassButton(loc: "shortcuts.guide.openShortcuts", systemImage: "square.2.layers.3d",
                                kind: .prominent, fillsWidth: true) {
                        if let url = URL(string: "shortcuts://") { openURL(url) }
                    }
                    .padding(.top, Spacing.s)
                }
                .foregroundStyle(theme.textPrimary.color)
                .padding(Spacing.screenEdge)
            }
            .navigationTitle(Text(loc: "shortcuts.guide.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Text(loc: "shortcuts.guide.done")
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

#Preview("Цели — светлая") {
    OnboardingPreviewHost(page: .goals, theme: BuiltInThemes.mint)
}

#Preview("Цели — тёмная") {
    OnboardingPreviewHost(page: .goals, theme: BuiltInThemes.ocean)
}

#Preview("Инструкция Быстрых команд") {
    FocusShortcutsGuideSheet()
        .environment(\.theme, BuiltInThemes.claudeLight)
}
