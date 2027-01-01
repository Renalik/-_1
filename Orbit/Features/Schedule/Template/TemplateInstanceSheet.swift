import SwiftData
import SwiftUI

/// Лист экземпляра шаблона в календаре (§5.1): «изменить только этот день», «пропустить», «отменить»,
/// «вернуть». Всё пишется в `TemplateOverride`, сам шаблон не меняется.
struct TemplateInstanceSheet: View {
    let taskID: UUID
    let now: Date
    let use24Hour: Bool
    var calendar: OrbitCalendar = .current
    /// Вызывается после сохранения правки дня: календарь проверяет пересечения (режим правки).
    var onEdited: (_ id: UUID, _ from: MinuteSpan, _ to: MinuteSpan) -> Void = { _, _, _ in }

    @Query private var tasks: [TaskItem]
    @Query private var templates: [TaskTemplate]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    @State private var title = ""
    @State private var startMinute = 0
    @State private var endMinute = 0
    @State private var loaded = false
    @State private var editsTemplate = false
    @State private var actionTick = 0

    init(taskID: UUID, now: Date, use24Hour: Bool, calendar: OrbitCalendar = .current,
         onEdited: @escaping (_ id: UUID, _ from: MinuteSpan, _ to: MinuteSpan) -> Void = { _, _, _ in }) {
        self.taskID = taskID
        self.now = now
        self.use24Hour = use24Hour
        self.calendar = calendar
        self.onEdited = onEdited
        _tasks = Query(filter: #Predicate<TaskItem> { $0.id == taskID })
    }

    private var task: TaskItem? { tasks.first }
    private var template: TaskTemplate? { templates.first { $0.id == task?.templateID } }
    private var dayStart: Date { calendar.startOfDay(task?.date ?? now) }

    private var actions: [TemplateInstanceAction] {
        guard let task else { return [] }
        return TemplateInstanceAction.available(status: task.status, day: task.date, now: now, calendar: calendar)
    }

    private var span: MinuteSpan { MinuteSpan(start: startMinute, end: endMinute) }
    private var originalSpan: MinuteSpan? {
        guard let task, !task.isAllDay else { return nil }
        return MinuteSpan(start: calendar.minuteOfDay(task.start),
                          end: NewTaskStore.endMinute(of: task, dayStart: dayStart, calendar: calendar))
    }
    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var hasChanges: Bool {
        guard let task else { return false }
        return trimmedTitle != task.title || (originalSpan.map { $0 != span } ?? false)
    }
    private var canSaveDay: Bool { !trimmedTitle.isEmpty && endMinute > startMinute && hasChanges }

    var body: some View {
        NavigationStack {
            Form {
                if let task {
                    Section {
                        VStack(alignment: .leading, spacing: Spacing.xs) {
                            Text(verbatim: task.title).font(.headline)
                            Text(verbatim: timeText(task)).font(.subheadline.monospacedDigit())
                                .foregroundStyle(theme.textSecondary.color)
                        }
                        Label { Text(loc: "template.instance.fromWeek") } icon: { Image(systemName: "repeat") }
                            .font(.footnote)
                            .foregroundStyle(theme.textSecondary.color)
                    }

                    if actions.contains(.editDay) {
                        editDaySection(task)
                    }

                    if !actions.isEmpty {
                        Section {
                            if actions.contains(.skip) {
                                Button { perform(.skip) } label: {
                                    Label { Text(loc: "template.instance.skip") } icon: { Image(systemName: "forward") }
                                }
                            }
                            if actions.contains(.cancel) {
                                Button(role: .destructive) { perform(.cancel) } label: {
                                    Label { Text(loc: "template.instance.cancel") } icon: { Image(systemName: "xmark.circle") }
                                }
                            }
                            if actions.contains(.restore) {
                                Button { perform(.restore) } label: {
                                    Label { Text(loc: "template.instance.restore") } icon: { Image(systemName: "arrow.uturn.backward") }
                                }
                            }
                        } footer: {
                            Text(loc: "template.instance.footer")
                        }
                    } else {
                        Section {
                            Text(loc: "template.instance.locked").font(.footnote)
                                .foregroundStyle(theme.textSecondary.color)
                        }
                    }

                    if template != nil {
                        Section {
                            Button { editsTemplate = true } label: {
                                Label { Text(loc: "template.instance.editAll") } icon: { Image(systemName: "calendar.badge.clock") }
                            }
                        }
                    }
                } else {
                    Section { Text(loc: "template.instance.gone").foregroundStyle(theme.textSecondary.color) }
                }
            }
            .scrollContentBackground(.hidden)
            .background { ThemedBackground() }
            .tint(theme.accent.color)
            .navigationTitle(Text(loc: "template.instance.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(Text(loc: "common.close"))
                }
            }
            .onAppear(perform: load)
        }
        .sheet(isPresented: $editsTemplate) {
            if let template { TemplateSheet(template: template.spec, now: now, calendar: calendar) }
        }
        .sensoryFeedback(.success, trigger: actionTick)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    // MARK: Только этот день

    private func editDaySection(_ task: TaskItem) -> some View {
        Section {
            TextField(text: $title, axis: .vertical) { Text(loc: "newTask.titlePlaceholder") }
                .lineLimit(1...3)
                .onChange(of: title) { _, new in
                    if new.count > NewTaskDraft.titleLimit { title = String(new.prefix(NewTaskDraft.titleLimit)) }
                }
            if !task.isAllDay {
                DatePicker(selection: startBinding, displayedComponents: .hourAndMinute) {
                    Label { Text(loc: "newTask.start") } icon: { Image(systemName: "clock") }
                }
                DatePicker(selection: endBinding, displayedComponents: .hourAndMinute) {
                    Label { Text(loc: "newTask.end") } icon: { Image(systemName: "clock.badge.checkmark") }
                }
            }
            Button { saveDay() } label: {
                Text(loc: "template.instance.saveDay").fontWeight(.semibold)
            }
            .disabled(!canSaveDay)
        } header: {
            Text(loc: "template.instance.editDay")
        } footer: {
            if endMinute <= startMinute, !task.isAllDay {
                Text(loc: "newTask.problem.endBeforeStart").foregroundStyle(Color.red)
            }
        }
    }

    private var startBinding: Binding<Date> {
        Binding(get: { calendar.date(on: dayStart, minute: startMinute) },
                set: {
                    let duration = max(endMinute - startMinute, NewTaskTokens.minDuration)
                    let start = min(calendar.minuteOfDay($0), TemplateDraft.dayEnd - NewTaskTokens.minDuration)
                    startMinute = start
                    endMinute = min(start + duration, TemplateDraft.dayEnd)
                })
    }

    private var endBinding: Binding<Date> {
        Binding(get: { calendar.date(on: dayStart, minute: endMinute) },
                set: {
                    let minute = calendar.minuteOfDay($0)
                    endMinute = minute == 0 && startMinute > 0 ? TemplateDraft.dayEnd : minute
                })
    }

    // MARK: Действия

    private func load() {
        guard !loaded, let task else { return }
        loaded = true
        title = task.title
        if let original = originalSpan {
            startMinute = original.start
            endMinute = original.end
        }
    }

    private func saveDay() {
        guard canSaveDay, let task else { return }
        let from = originalSpan
        let id = task.id
        TemplateStore.editDay(id, title: trimmedTitle, span: task.isAllDay ? nil : span,
                              in: modelContext, calendar: calendar)
        actionTick += 1
        dismiss()
        if let from, from != span { onEdited(id, from, span) }
    }

    private func perform(_ action: TemplateInstanceAction) {
        switch action {
        case .skip: TemplateStore.skip(taskID, in: modelContext, calendar: calendar)
        case .cancel: TemplateStore.cancel(taskID, in: modelContext, calendar: calendar)
        case .restore: TemplateStore.restore(taskID, in: modelContext, calendar: calendar)
        case .editDay: return
        }
        actionTick += 1
        dismiss()
    }

    private func timeText(_ task: TaskItem) -> String {
        let day = CalendarText.fullDay(task.date, locale: locale, calendar: calendar)
        guard !task.isAllDay else { return "\(day) · \(L10n.string("newTask.allDay"))" }
        return "\(day) · \(TaskTimeText.range(start: task.start, end: task.end, use24Hour: use24Hour, calendar: calendar))"
    }
}
