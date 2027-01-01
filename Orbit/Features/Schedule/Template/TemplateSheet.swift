import SwiftData
import SwiftUI

/// Лист задачи шаблона «Моей недели» (§5.2): создание и правка. Правка применяется к будущим дням,
/// прошлое и завершённое не трогается (`TemplateSync`).
struct TemplateSheet: View {
    let now: Date
    /// `nil` — новый шаблон.
    let templateID: UUID?
    var calendar: OrbitCalendar = .current

    @Query(sort: \TaskCategory.order) private var categories: [TaskCategory]
    @Query private var settingsRecords: [AppSettings]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.theme) private var theme
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @Environment(\.soundPlayer) private var soundPlayer

    @State private var draft: TemplateDraft
    @State private var showsNewCategory = false
    @State private var confirmsDelete = false
    @State private var savedTick = 0
    /// Пересечение с другой задачей недели перед сохранением (3.4).
    @State private var conflict: ConflictContext?
    @FocusState private var titleFocused: Bool

    /// Новый шаблон на день недели; `span` — окно из протяжки по шкале.
    init(weekday: Int, span: MinuteSpan? = nil, now: Date, calendar: OrbitCalendar = .current) {
        self.now = now
        self.templateID = nil
        self.calendar = calendar
        _draft = State(initialValue: TemplateDraft.make(weekday: weekday, span: span))
    }

    /// Правка существующего шаблона.
    init(template: TemplateSpec, now: Date, calendar: OrbitCalendar = .current) {
        self.now = now
        self.templateID = template.id
        self.calendar = calendar
        _draft = State(initialValue: TemplateDraft.make(from: template))
    }

    private var use24Hour: Bool { settingsRecords.first?.use24HourTime ?? false }
    private var selectedCategory: TaskCategory? { categories.first { $0.id == draft.categoryID } }
    private var referenceDay: Date { calendar.startOfDay(now) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(text: $draft.title, axis: .vertical) { Text(loc: "newTask.titlePlaceholder") }
                        .focused($titleFocused)
                        .submitLabel(.done)
                        .lineLimit(1...3)
                        .onChange(of: draft.title) { _, new in
                            if new.count > NewTaskDraft.titleLimit { draft.title = String(new.prefix(NewTaskDraft.titleLimit)) }
                        }
                    categoryMenu
                }

                Section {
                    weekdayPicker
                } header: {
                    Text(loc: "template.weekdays")
                }

                Section {
                    Toggle(isOn: $draft.isAllDay.animation(Motion.spring)) {
                        Label { Text(loc: "newTask.allDay") } icon: { Image(systemName: "sun.max") }
                    }
                    if !draft.isAllDay {
                        DatePicker(selection: startBinding, displayedComponents: .hourAndMinute) {
                            Label { Text(loc: "newTask.start") } icon: { Image(systemName: "clock") }
                        }
                        DatePicker(selection: endBinding, displayedComponents: .hourAndMinute) {
                            Label { Text(loc: "newTask.end") } icon: { Image(systemName: "clock.badge.checkmark") }
                        }
                    }
                } footer: {
                    if !draft.isAllDay, draft.problem != .endBeforeStart {
                        Text(verbatim: L10n.format("newTask.duration",
                                                   DurationText.short(minutes: draft.endMinute - draft.startMinute)))
                    }
                }

                Section {
                    Toggle(isOn: $draft.focusLinked) {
                        Label { Text(loc: "newTask.focus") } icon: { Image(systemName: "scope") }
                    }
                    Toggle(isOn: $draft.remindersOn) {
                        Label { Text(loc: "newTask.reminders") } icon: { Image(systemName: "bell") }
                    }
                    Toggle(isOn: $draft.isActive) {
                        Label { Text(loc: "template.active") } icon: { Image(systemName: "repeat") }
                    }
                } footer: {
                    Text(loc: templateID == nil ? "template.footer.new" : "template.footer.edit")
                }

                if let problem = visibleProblem {
                    Section {
                        Label { Text(loc: problem) } icon: { Image(systemName: "exclamationmark.circle") }
                            .foregroundStyle(Color.red)
                            .font(.footnote)
                    }
                }

                if templateID != nil {
                    Section {
                        Button(role: .destructive) { confirmsDelete = true } label: {
                            Label { Text(loc: "template.delete") } icon: { Image(systemName: "trash") }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background { ThemedBackground() }
            .tint(theme.accent.color)
            .navigationTitle(Text(loc: templateID == nil ? "template.new.title" : "template.edit.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(Text(loc: "common.close"))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button { save() } label: { Text(loc: "common.save").fontWeight(.semibold) }
                        .disabled(!draft.canSave)
                }
            }
            .confirmationDialog(Text(loc: "template.delete.confirm"), isPresented: $confirmsDelete,
                                titleVisibility: .visible) {
                Button(role: .destructive) { delete() } label: { Text(loc: "template.delete") }
            } message: {
                Text(loc: "template.delete.message")
            }
            .onAppear { if templateID == nil { titleFocused = true } }
        }
        .sheet(isPresented: $showsNewCategory) {
            CategoryEditorSheet(categories: categories) { id in
                draft.categoryID = id
            }
        }
        .sheet(item: $conflict) { context in
            TaskConflictSheet(context: context, use24Hour: use24Hour, calendar: calendar) { resolution in
                finish(resolution, context: context)
            }
        }
        .sensoryFeedback(.success, trigger: savedTick)
        .presentationDragIndicator(.visible)
    }

    // MARK: Дни недели

    private var weekdayPicker: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            HStack(spacing: Spacing.xs) {
                ForEach(1...7, id: \.self) { weekday in
                    let isOn = draft.weekdays.contains(weekday)
                    Button {
                        withAnimation(Motion.spring) {
                            if isOn { draft.weekdays.remove(weekday) } else { draft.weekdays.insert(weekday) }
                        }
                    } label: {
                        Text(verbatim: CalendarText.shortWeekday(weekday, locale: locale, calendar: calendar))
                            .font(.subheadline.weight(isOn ? .semibold : .regular))
                            .frame(maxWidth: .infinity, minHeight: TemplateTokens.weekdayChip)
                            .foregroundStyle(isOn ? (theme.accent.isLight ? Color.black : Color.white) : theme.textPrimary.color)
                            .background(Capsule().fill(isOn ? theme.accent.color : theme.textSecondary.color.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: CalendarText.longWeekday(weekday, locale: locale, calendar: calendar)))
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            HStack(spacing: Spacing.m) {
                Button { withAnimation(Motion.spring) { draft.weekdays = Set(1...5) } } label: {
                    Text(loc: "template.weekdays.workdays")
                }
                Button { withAnimation(Motion.spring) { draft.weekdays = Set(1...7) } } label: {
                    Text(loc: "template.weekdays.everyDay")
                }
            }
            .font(.footnote)
            .buttonStyle(.borderless)
        }
        .padding(.vertical, Spacing.xs)
    }

    // MARK: Категория

    private var categoryMenu: some View {
        Menu {
            Picker(selection: $draft.categoryID) {
                Label { Text(loc: "task.details.noCategory") } icon: { Image(systemName: "circle.dashed") }
                    .tag(UUID?.none)
                ForEach(categories) { category in
                    Label { Text(verbatim: category.name) } icon: { Image(systemName: category.iconName) }
                        .tag(UUID?.some(category.id))
                }
            } label: { EmptyView() }
            .pickerStyle(.inline)
            Divider()
            Button { showsNewCategory = true } label: {
                Label { Text(loc: "newTask.newCategory") } icon: { Image(systemName: "plus") }
            }
        } label: {
            HStack(spacing: Spacing.s) {
                Label { Text(loc: "task.details.category") } icon: { Image(systemName: "tag") }
                    .foregroundStyle(theme.textPrimary.color)
                Spacer(minLength: Spacing.s)
                if let category = selectedCategory {
                    Circle()
                        .fill((HexColor(hex: category.colorHex) ?? theme.accent).color)
                        .frame(width: NewTaskTokens.categoryDot, height: NewTaskTokens.categoryDot)
                    Text(verbatim: category.name)
                } else {
                    Text(loc: "task.details.noCategory")
                }
                Image(systemName: "chevron.up.chevron.down").font(.footnote)
            }
            .foregroundStyle(theme.textSecondary.color)
        }
        .accessibilityLabel(Text(loc: "task.details.category"))
        .accessibilityValue(Text(verbatim: selectedCategory?.name ?? L10n.string("task.details.noCategory")))
    }

    // MARK: Время

    private var startBinding: Binding<Date> {
        Binding(get: { calendar.date(on: referenceDay, minute: draft.startMinute) },
                set: {
                    let duration = draft.endMinute - draft.startMinute
                    let start = min(calendar.minuteOfDay($0), TemplateDraft.dayEnd - NewTaskTokens.minDuration)
                    draft.startMinute = start
                    draft.endMinute = min(start + max(duration, NewTaskTokens.minDuration), TemplateDraft.dayEnd)
                })
    }

    /// 24:00 показывается как 00:00; выбранные 00:00 при начале позже полуночи — это конец дня.
    private var endBinding: Binding<Date> {
        Binding(get: { calendar.date(on: referenceDay, minute: draft.endMinute) },
                set: {
                    let minute = calendar.minuteOfDay($0)
                    draft.endMinute = minute == 0 && draft.startMinute > 0 ? TemplateDraft.dayEnd : minute
                })
    }

    private var visibleProblem: String? {
        switch draft.problem {
        case .noWeekdays: "template.problem.noWeekdays"
        case .endBeforeStart: "newTask.problem.endBeforeStart"
        case .emptyTitle, nil: nil
        }
    }

    // MARK: Сохранение

    private func save() {
        guard draft.canSave else { return }
        if let context = TemplateStore.conflictContext(for: draft, id: templateID, fromTimeline: false, now: now,
                                                       in: modelContext, calendar: calendar) {
            conflict = context
            return
        }
        TemplateStore.save(draft, id: templateID, now: now, in: modelContext, calendar: calendar)
        didSave()
    }

    /// Выбор в листе «Пересечение»: сохранить (возможно, с другим окном) или вернуться к правке.
    private func finish(_ resolution: ConflictResolution, context: ConflictContext) {
        conflict = nil
        guard case .template(let checked, let id, _) = context.kind,
              TemplateStore.resolve(resolution, draft: checked, id: id, now: now, in: modelContext,
                                    calendar: calendar) else { return }
        didSave()
    }

    private func didSave() {
        savedTick += 1
        soundPlayer?.play(.check)
        dismiss()
    }

    private func delete() {
        guard let templateID else { return }
        TemplateStore.delete(templateID, now: now, in: modelContext, calendar: calendar)
        dismiss()
    }
}
