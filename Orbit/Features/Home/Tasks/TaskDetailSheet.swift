import SwiftUI

/// Детали задачи (тап по строке, §4.5). Пока — просмотр и отметка статуса;
/// редактирование и удаление появятся вместе с экраном «Расписание» (§5.4).
struct TaskDetailSheet: View {
    let model: TaskRowModel
    let onAction: (TaskStatusAction) -> Void
    let onPartial: () -> Void

    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.l) {
                    HStack(alignment: .top, spacing: Spacing.m) {
                        TaskCheckbox(status: model.status, partialPercent: model.partialPercent, color: model.color.color)
                            .accessibilityHidden(true)
                        Text(verbatim: model.title)
                            .font(.title3.weight(.semibold))
                            .strikethrough(model.status == .done, color: theme.textSecondary.color)
                    }

                    GlassCard(interactive: false) {
                        VStack(spacing: Spacing.m) {
                            detailRow("task.details.time", value: model.timeText ?? L10n.string("home.tasks.allDay"))
                            Divider().opacity(0.4)
                            detailRow("task.details.category", value: model.categoryName ?? L10n.string("task.details.noCategory"),
                                      icon: model.iconName, iconColor: model.color.color)
                            Divider().opacity(0.4)
                            detailRow("task.details.status", value: TaskStatusText.text(model.status, partialPercent: model.partialPercent))
                            if model.focusLinked {
                                Divider().opacity(0.4)
                                detailRow("task.focusLinked", value: nil, icon: "scope", iconColor: theme.accent.color)
                            }
                        }
                    }

                    Text(loc: "task.details.mark")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(theme.textSecondary.color)
                    VStack(spacing: Spacing.s) {
                        GlassButton(loc: "task.action.done", systemImage: "checkmark.circle", kind: .prominent, fillsWidth: true) {
                            onAction(.done); dismiss()
                        }
                        GlassButton(loc: "task.action.partial", systemImage: "circle.lefthalf.filled", fillsWidth: true) {
                            dismiss(); onPartial()
                        }
                        GlassButton(loc: "task.action.missed", systemImage: "xmark.circle", fillsWidth: true) {
                            onAction(.missed); dismiss()
                        }
                        if model.status != .pending {
                            GlassButton(loc: "task.action.reset", systemImage: "arrow.uturn.backward", fillsWidth: true) {
                                onAction(.reset); dismiss()
                            }
                        }
                    }

                    Text(loc: "task.details.editSoon")
                        .font(.footnote)
                        .foregroundStyle(theme.textSecondary.color)
                }
                .padding(Spacing.screenEdge)
            }
            .foregroundStyle(theme.textPrimary.color)
            .navigationTitle(Text(loc: "task.details.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(Text(loc: "common.close"))
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func detailRow(_ key: String, value: String?, icon: String? = nil, iconColor: Color? = nil) -> some View {
        HStack(spacing: Spacing.s) {
            if let icon {
                Image(systemName: icon)
                    .foregroundStyle(iconColor ?? theme.textSecondary.color)
                    .accessibilityHidden(true)
            }
            Text(loc: key).foregroundStyle(theme.textSecondary.color)
            Spacer(minLength: Spacing.s)
            if let value {
                Text(verbatim: value).multilineTextAlignment(.trailing)
            }
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }
}

/// Текст статуса задачи для деталей и VoiceOver.
enum TaskStatusText {
    static func text(_ status: TaskStatus, partialPercent: Int?) -> String {
        switch status {
        case .pending: L10n.string("task.status.pending")
        case .done: L10n.string("task.status.done")
        case .partial: L10n.format("task.status.partial", partialPercent ?? 0)
        case .missed: L10n.string("task.status.missed")
        case .cancelled: L10n.string("task.status.cancelled")
        }
    }
}

#if DEBUG
#Preview("Детали — светлая") {
    Color.clear.sheet(isPresented: .constant(true)) {
        TaskDetailSheet(model: TaskRowPreviewData.rows[1], onAction: { _ in }, onPartial: {})
    }
    .environment(\.theme, BuiltInThemes.claudeLight)
}

#Preview("Детали — тёмная") {
    Color.clear.sheet(isPresented: .constant(true)) {
        TaskDetailSheet(model: TaskRowPreviewData.rows[2], onAction: { _ in }, onPartial: {})
    }
    .environment(\.theme, BuiltInThemes.midnight)
    .preferredColorScheme(.dark)
}
#endif
