import SwiftUI

/// Лист «Пересечение» (§5.5): с какой задачей пересекается своя (новая, перенесённая, задача недели)
/// и 5 вариантов: переставить свою, переставить существующую, отменить одну (с выбором какой),
/// «Спросить ИИ» (пока локальный поиск окон, источник подменяется в 5.9), оставить как есть.
/// Кнопки переноса неактивны, если свободного окна нет.
struct TaskConflictSheet: View {
    let context: ConflictContext
    let use24Hour: Bool
    let calendar: OrbitCalendar
    var advisor: any ConflictSlotAdvisor = AlgorithmicSlotAdvisor()
    let onResolve: (ConflictResolution) -> Void

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var suggestions: [FreeSlot]?
    @State private var isAsking = false
    @State private var choosesCancel = false

    private var options: ConflictOptions { context.options }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.blockGap) {
                    header
                    actions
                    if isAsking || suggestions != nil { advisorBlock.transition(.opacity) }
                    footer
                }
                .padding(.horizontal, Spacing.screenEdge)
                .padding(.bottom, Spacing.l)
                .animation(Motion.standard(reduceMotion: reduceMotion), value: suggestions)
                .animation(Motion.standard(reduceMotion: reduceMotion), value: isAsking)
            }
            .navigationTitle(Text(loc: "home.conflict.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { onResolve(.cancelNew) } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(Text(loc: context.dismissKey))
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled()
        .confirmationDialog(Text(loc: "conflict.cancelOne.title"), isPresented: $choosesCancel,
                            titleVisibility: .visible) {
            Button(role: .destructive) {
                onResolve(.cancelSubject)
            } label: { Text(verbatim: L10n.format(context.cancelSubjectKey, context.new.title)) }
            Button(role: .destructive) {
                onResolve(.cancelExisting(id: options.conflict.id))
            } label: { Text(verbatim: L10n.format(context.cancelExistingKey, options.conflict.title)) }
        }
    }

    // MARK: Шапка

    private var header: some View {
        GlassCard(interactive: false) {
            VStack(alignment: .leading, spacing: Spacing.s) {
                Label {
                    Text(L10n.format("home.conflict.message", options.conflict.title, timeText(options.conflict.span)))
                        .font(.headline)
                        .foregroundStyle(theme.textPrimary.color)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(Color.orange)
                }
                HStack(spacing: Spacing.s) {
                    timeChip(label: context.subjectKey, span: context.new.span, highlighted: true)
                    timeChip(label: "home.conflict.existing", span: options.conflict.span, highlighted: false)
                }
                if context.otherCount > 0 {
                    Text(L10n.format("home.conflict.more", context.otherCount))
                        .font(.footnote)
                        .foregroundStyle(theme.textSecondary.color)
                }
            }
        }
        .padding(.top, Spacing.s)
    }

    private func timeChip(label: String, span: MinuteSpan, highlighted: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(loc: label).font(.caption).foregroundStyle(theme.textSecondary.color)
            Text(timeText(span)).font(.subheadline.monospacedDigit().weight(.semibold))
                .foregroundStyle(highlighted ? theme.accent.color : theme.textPrimary.color)
        }
        .padding(.horizontal, Spacing.m)
        .padding(.vertical, Spacing.s)
        .background(theme.textPrimary.color.opacity(0.06), in: .rect(cornerRadius: Spacing.m, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    // MARK: Действия

    private var actions: some View {
        VStack(spacing: Spacing.s) {
            actionRow(icon: "arrow.right.circle", title: context.moveSubjectKey, slot: options.newSlot) { slot in
                onResolve(.moveNew(slot))
            }
            actionRow(icon: "arrow.uturn.right.circle", title: "home.conflict.moveExisting",
                      slot: options.existingSlot) { slot in
                onResolve(.moveExisting(id: options.conflict.id, to: slot))
            }
            GlassButton(loc: "conflict.cancelOne", systemImage: "xmark.circle", fillsWidth: true) {
                choosesCancel = true
            }
            GlassButton(loc: "home.conflict.askAI", systemImage: "sparkles", fillsWidth: true) {
                Task { await ask() }
            }
            .disabled(isAsking)
        }
    }

    /// Кнопка переноса: с временем окна или неактивная с пояснением «нет свободного окна».
    private func actionRow(icon: String, title: String, slot: MinuteSpan?,
                           action: @escaping (MinuteSpan) -> Void) -> some View {
        GlassButton(Text(loc: title) + Text(verbatim: " · ") +
                    (slot.map { Text(timeText($0)) } ?? Text(loc: "home.conflict.noSlot")),
                    systemImage: icon, kind: slot == nil ? .regular : .prominent, fillsWidth: true) {
            if let slot { action(slot) }
        }
        .disabled(slot == nil)
    }

    // MARK: «Спросить ИИ»

    private var advisorBlock: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text(loc: "home.conflict.suggestions").font(.subheadline.weight(.semibold))
            if isAsking {
                ProgressView().frame(maxWidth: .infinity)
            } else if let suggestions, suggestions.isEmpty {
                Text(loc: "home.conflict.noSuggestions")
                    .font(.footnote)
                    .foregroundStyle(theme.textSecondary.color)
            } else if let suggestions {
                ForEach(suggestions) { slot in
                    suggestionRow(slot)
                }
            }
        }
    }

    private func suggestionRow(_ slot: FreeSlot) -> some View {
        Button {
            onResolve(.applySuggestion(slot.span))
        } label: {
            GlassCard(interactive: true) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(timeText(slot.span)).font(.headline.monospacedDigit())
                            .foregroundStyle(theme.textPrimary.color)
                        Text(verbatim: reasonText(slot.reason))
                            .font(.footnote)
                            .foregroundStyle(theme.textSecondary.color)
                    }
                    Spacer()
                    Image(systemName: "checkmark.circle").foregroundStyle(theme.accent.color)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text(loc: "conflict.suggestion.hint"))
    }

    /// Объяснение окна: почему предложено именно оно.
    private func reasonText(_ reason: SlotReason) -> String {
        switch reason {
        case .usualPercent(let percent): L10n.format("home.conflict.usualPercent", percent)
        case .nearest: L10n.string("conflict.reason.nearest")
        case .earlier(let minutes): L10n.format("conflict.reason.earlier", DurationText.short(minutes: minutes))
        case .later(let minutes): L10n.format("conflict.reason.later", DurationText.short(minutes: minutes))
        case .text(let text): text
        }
    }

    private func ask() async {
        isAsking = true
        let result = await advisor.suggestions(for: context.request, history: context.history)
        suggestions = result
        isAsking = false
    }

    // MARK: Низ

    private var footer: some View {
        HStack(spacing: Spacing.s) {
            GlassButton(loc: "home.conflict.keep", fillsWidth: true) { onResolve(.keep) }
            GlassButton(loc: context.dismissKey, fillsWidth: true) { onResolve(.cancelNew) }
        }
    }

    // MARK: Время

    private func timeText(_ span: MinuteSpan) -> String {
        let day = context.day
        return TaskTimeText.range(start: calendar.date(on: day, minute: span.start),
                                  end: calendar.date(on: day, minute: span.end),
                                  use24Hour: use24Hour, calendar: calendar)
    }
}

#if DEBUG
private enum ConflictPreviewData {
    static var context: ConflictContext {
        var draft = NewTaskDraft(day: .now, startMinute: 14 * 60, endMinute: 15 * 60)
        draft.title = "Созвон с командой"
        let new = draft.busyTask(id: UUID())
        let existing = BusyTask(id: UUID(), title: "Зал", span: MinuteSpan(start: 14 * 60 + 30, end: 16 * 60))
        let window = MinuteSpan(start: 8 * 60, end: 23 * 60)
        return ConflictContext(
            kind: .create(draft), day: Calendar.current.startOfDay(for: .now), new: new, otherCount: 1,
            options: ConflictOptions.make(new: new, conflict: existing, tasks: [existing], window: window),
            request: FreeSlotRequest(duration: 60, preferredStart: 14 * 60, busy: [existing.span], window: window,
                                     limit: TaskConflictTokens.advisorMaxSlots),
            history: [])
    }
}

#Preview("Пересечение — светлая") {
    Color.clear.sheet(isPresented: .constant(true)) {
        TaskConflictSheet(context: ConflictPreviewData.context, use24Hour: true, calendar: .current) { _ in }
            .environment(\.theme, BuiltInThemes.claudeLight)
    }
}

#Preview("Пересечение — тёмная, 12 ч") {
    Color.clear.sheet(isPresented: .constant(true)) {
        TaskConflictSheet(context: ConflictPreviewData.context, use24Hour: false, calendar: .current) { _ in }
            .environment(\.theme, BuiltInThemes.midnight)
            .preferredColorScheme(.dark)
    }
}
#endif
