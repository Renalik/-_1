import SwiftData
import SwiftUI

/// Лист «Новая задача» (§5.4): разовая задача. При сохранении — проверка пересечений (§5.5).
struct NewTaskSheet: View {
    let now: Date
    var calendar: OrbitCalendar = .current

    @Query(sort: \TaskCategory.order) private var categories: [TaskCategory]
    @Query private var settingsRecords: [AppSettings]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.soundPlayer) private var soundPlayer

    @State private var draft: NewTaskDraft
    @State private var showsNewCategory = false
    @State private var conflict: ConflictContext?
    @State private var savedTick = 0
    @FocusState private var titleFocused: Bool

    init(now: Date, calendar: OrbitCalendar = .current) {
        self.now = now
        self.calendar = calendar
        _draft = State(initialValue: NewTaskDraft.makeDefault(now: now, calendar: calendar))
    }

    /// Из календаря: черновик на выбранный день (прошедший день — на сегодня).
    init(day: Date, now: Date, calendar: OrbitCalendar = .current) {
        self.now = now
        self.calendar = calendar
        _draft = State(initialValue: NewTaskDraft.makeDefault(day: day, now: now, calendar: calendar))
    }

    /// Из протяжки по шкале календаря: время уже выбрано (3.2).
    init(day: Date, span: MinuteSpan, now: Date, calendar: OrbitCalendar = .current) {
        self.now = now
        self.calendar = calendar
        _draft = State(initialValue: NewTaskDraft.make(day: day, span: span, now: now, calendar: calendar))
    }

    private var use24Hour: Bool { settingsRecords.first?.use24HourTime ?? false }
    private var selectedCategory: TaskCategory? { categories.first { $0.id == draft.categoryID } }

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
                    DatePicker(selection: dayBinding, in: calendar.startOfDay(now)..., displayedComponents: .date) {
                        Label { Text(loc: "newTask.date") } icon: { Image(systemName: "calendar") }
                    }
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
                    if !draft.isAllDay, draft.problem == nil {
                        Text(verbatim: L10n.format("newTask.duration", DurationText.short(minutes: draft.duration)))
                    }
                }

                Section {
                    Toggle(isOn: $draft.focusLinked) {
                        Label { Text(loc: "newTask.focus") } icon: { Image(systemName: "scope") }
                    }
                    Toggle(isOn: $draft.remindersOn) {
                        Label { Text(loc: "newTask.reminders") } icon: { Image(systemName: "bell") }
                    }
                } footer: {
                    Text(loc: "newTask.focus.footer")
                }

                if let problem = visibleProblem {
                    Section {
                        Label { Text(loc: problem) } icon: { Image(systemName: "exclamationmark.circle") }
                            .foregroundStyle(Color.red)
                            .font(.footnote)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background { ThemedBackground() }
            .tint(theme.accent.color)
            .navigationTitle(Text(loc: "home.newTask.title"))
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
            .onAppear { titleFocused = true }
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

    private var dayBinding: Binding<Date> {
        Binding(get: { draft.day }, set: { draft.day = calendar.startOfDay($0) })
    }

    private var startBinding: Binding<Date> {
        Binding(get: { calendar.date(on: draft.day, minute: draft.startMinute) },
                set: { draft.setStart(calendar.minuteOfDay($0)) })
    }

    /// 24:00 показывается как 00:00; выбранные 00:00 при начале позже полуночи — это конец дня.
    private var endBinding: Binding<Date> {
        Binding(get: { calendar.date(on: draft.day, minute: draft.endMinute) },
                set: {
                    let minute = calendar.minuteOfDay($0)
                    draft.setEnd(minute == 0 && draft.startMinute > 0 ? 24 * 60 : minute)
                })
    }

    /// Пустое название не ругаем — кнопка просто неактивна; ругаем только время.
    private var visibleProblem: String? {
        switch draft.problem {
        case .endBeforeStart: "newTask.problem.endBeforeStart"
        case .outOfDay: "newTask.problem.outOfDay"
        case .emptyTitle, nil: nil
        }
    }

    // MARK: Сохранение

    private func save() {
        guard draft.canSave else { return }
        let newID = UUID()
        if !draft.isAllDay,
           let context = NewTaskStore.conflictContext(for: draft.busyTask(id: newID), kind: .create(draft),
                                                      day: draft.day, now: now, in: modelContext,
                                                      calendar: calendar) {
            conflict = context
            return
        }
        NewTaskStore.insert(draft, id: newID, in: modelContext, calendar: calendar)
        didSave()
    }

    private func finish(_ resolution: ConflictResolution, context: ConflictContext) {
        let created = context.draft.map {
            NewTaskStore.resolve(resolution, draft: $0, newID: context.newID, in: modelContext, calendar: calendar)
        } ?? false
        conflict = nil
        if created { didSave() } else { dismiss() }
    }

    private func didSave() {
        savedTick += 1
        soundPlayer?.play(.check)
        dismiss()
    }
}

#if DEBUG
#Preview("Новая задача — светлая") {
    Color.clear.sheet(isPresented: .constant(true)) {
        NewTaskSheet(now: .now)
    }
    .modelContainer(HomePreviewData.container())
    .environment(\.theme, BuiltInThemes.claudeLight)
}

#Preview("Новая задача — тёмная") {
    Color.clear.sheet(isPresented: .constant(true)) {
        NewTaskSheet(now: .now)
    }
    .modelContainer(HomePreviewData.container())
    .environment(\.theme, BuiltInThemes.claudeDark)
    .preferredColorScheme(.dark)
}
#endif
