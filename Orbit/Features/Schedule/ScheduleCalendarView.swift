import SwiftUI
import SwiftData

/// Режим «Календарь» (§5.1): заголовок месяца, полоса недели или сетка месяца,
/// задачи «весь день», шкала дня и плавающая «+».
struct ScheduleCalendarView: View {
    let now: Date
    let paging: WeekPaging
    let calendar: OrbitCalendar
    @Binding var selected: Date
    @Binding var hourHeight: CGFloat

    @Query(sort: \TaskCategory.order) private var categories: [TaskCategory]
    @Query private var settingsRecords: [AppSettings]

    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Страница полосы недели (смещение от недели «сегодня»); `nil` до первой раскладки.
    @State private var visibleWeek: Int?
    @State private var showsMonth = false
    /// Первое число месяца в раскрытой сетке.
    @State private var month: Date?
    @State private var showsNewTask = false
    /// Окно из протяжки по шкале; `nil` — лист открыт «+».
    @State private var newTaskSpan: MinuteSpan?
    /// Пересечение после переноса на шкале (3.2).
    @State private var moveConflict: ConflictContext?
    /// Тап по экземпляру шаблона (3.3).
    @State private var instance: InstanceRef?
    /// Правка «только этот день» ждёт закрытия листа экземпляра, потом проверка пересечений.
    @State private var pendingEdit: (id: UUID, from: MinuteSpan)?
    /// Повторный автоскролл к «сейчас» по кнопке «Сегодня».
    @State private var scrollTrigger = 0
    @State private var tapCount = 0

    private var today: Date { calendar.startOfDay(now) }
    private var use24Hour: Bool { settingsRecords.first?.use24HourTime ?? false }
    private var hapticsOn: Bool { settingsRecords.first?.hapticsOn ?? true }
    private var weekOffset: Int { visibleWeek ?? paging.offset(of: selected) }
    private var shownMonth: Date { month ?? MonthGrid.firstOfMonth(selected, calendar: calendar) }

    /// Диапазон выборки: видимая неделя с соседними (для листания) и сетка месяца, если раскрыта.
    private var range: (from: Date, to: Date) {
        var from = paging.monday(at: weekOffset - 1)
        var to = paging.monday(at: weekOffset + 2)
        if showsMonth {
            let grid = MonthGrid.make(containing: shownMonth, calendar: calendar)
            if let first = grid.weeks.first?.first { from = min(from, first) }
            if let last = grid.weeks.last?.last { to = max(to, calendar.addingDays(1, to: last)) }
        }
        return (from, to)
    }

    var body: some View {
        let range = range
        ScheduleTasksQuery(from: range.from, to: range.to) { tasks in
            content(tasks)
        }
        .overlay(alignment: .bottomTrailing) { addButton }
        .sheet(isPresented: $showsNewTask) {
            if let span = newTaskSpan {
                NewTaskSheet(day: selected, span: span, now: now, calendar: calendar)
            } else {
                NewTaskSheet(day: selected, now: now, calendar: calendar)
            }
        }
        .sheet(item: $instance, onDismiss: checkPendingEdit) { ref in
            TemplateInstanceSheet(taskID: ref.id, now: now, use24Hour: use24Hour, calendar: calendar) { id, from, _ in
                pendingEdit = (id, from)
            }
        }
        .task(id: RangeKey(from: range.from, to: range.to)) {
            // Ленивая генерация экземпляров шаблона для показанных дней (§3).
            TemplateStore.ensureInstances(from: range.from, to: range.to, now: now, in: modelContext, calendar: calendar)
        }
        .sheet(item: $moveConflict) { context in
            TaskConflictSheet(context: context, use24Hour: use24Hour, calendar: calendar) { resolution in
                finishMove(resolution, context: context)
            }
        }
        .sensoryFeedback(.selection, trigger: tapCount)
        .onChange(of: visibleWeek) { _, new in
            // Свайп полосы: тот же день недели на новой неделе.
            guard let new, new != paging.offset(of: selected) else { return }
            selected = paging.day(selected, movedTo: new)
        }
        .onChange(of: selected) { _, new in
            let offset = paging.offset(of: new)
            if visibleWeek != offset { visibleWeek = offset }
        }
    }

    // MARK: - Содержимое

    private func content(_ tasks: [TaskItem]) -> some View {
        let byID = Dictionary(categories.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let indicators = DayIndicators.make(
            tasks.map {
                DayIndicatorInput(day: $0.date, start: $0.start, isAllDay: $0.isAllDay,
                                  categoryID: $0.categoryID, isCancelled: $0.status == .cancelled)
            },
            limit: ScheduleTokens.dotLimit, calendar: calendar)
        let dots = indicators.mapValues { ids in ids.map { dotColor(for: $0, in: byID) } }
        let day = ScheduleDay.make(
            tasks: tasks.filter { calendar.isSameDay($0.date, selected) },
            day: selected, categories: byID, fallback: theme.accent,
            use24Hour: use24Hour, calendar: calendar)

        return VStack(spacing: Spacing.s) {
            header
                .padding(.horizontal, Spacing.screenEdge)

            if showsMonth {
                ScheduleMonthGrid(
                    month: shownMonth, selected: selected, today: today, dots: dots, calendar: calendar,
                    onShiftMonth: shiftMonth, onPick: pick)
                    .padding(.horizontal, Spacing.screenEdge)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            } else {
                ScheduleWeekStrip(
                    paging: paging, visibleWeek: $visibleWeek, selected: selected, today: today,
                    dots: dots, calendar: calendar, onPick: pick)
                    .transition(.opacity)
            }

            if !day.allDay.isEmpty {
                ScheduleAllDayList(items: day.allDay) { id in
                    if day.allDay.contains(where: { $0.id == id && $0.isRepeating }) { instance = InstanceRef(id: id) }
                }
                    .padding(.horizontal, Spacing.screenEdge)
            }

            ScheduleTimeline(
                day: selected, now: now, blocks: day.timed, firstStartMinute: day.firstStartMinute,
                use24Hour: use24Hour, hourHeight: $hourHeight, scrollTrigger: scrollTrigger,
                calendar: calendar, canCreate: selected >= today, hapticsOn: hapticsOn,
                onCreate: startNewTask, onReschedule: reschedule,
                onTap: { id in
                    if day.timed.contains(where: { $0.id == id && $0.isRepeating }) { instance = InstanceRef(id: id) }
                })
        }
    }

    private var header: some View {
        HStack(spacing: Spacing.s) {
            Button(action: toggleMonth) {
                HStack(spacing: Spacing.xs) {
                    Text(verbatim: CalendarText.monthTitle(showsMonth ? shownMonth : selected,
                                                           locale: locale, calendar: calendar))
                        .font(.title2.weight(.bold))
                        .foregroundStyle(theme.textPrimary.color)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(theme.textSecondary.color)
                        .rotationEffect(.degrees(showsMonth ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: CalendarText.fullDay(selected, locale: locale, calendar: calendar)))
            .accessibilityHint(Text(loc: showsMonth ? "schedule.month.hide" : "schedule.month.show"))

            Spacer(minLength: Spacing.s)

            GlassButton(loc: "schedule.today", size: .small, action: goToToday)

            GlassIconButton(systemImage: showsMonth ? "calendar.badge.minus" : "calendar",
                            accessibilityKey: showsMonth ? "schedule.month.hide" : "schedule.month.show",
                            action: toggleMonth)
        }
    }

    private var addButton: some View {
        Button {
            tapCount += 1
            newTaskSpan = nil
            showsNewTask = true
        } label: {
            Image(systemName: "plus")
                .font(.title2.weight(.semibold))
                .foregroundStyle(theme.accent.color)
                .frame(width: ScheduleTokens.addButton - Spacing.l,
                       height: ScheduleTokens.addButton - Spacing.l)
                .contentShape(Circle())
        }
        .modifier(IconButtonStyleModifier(surface: theme.surfaceStyle))
        .buttonBorderShape(.circle)
        .controlSize(.large)
        .accessibilityLabel(Text(loc: "schedule.add"))
        .padding(.trailing, Spacing.screenEdge)
        .padding(.bottom, Spacing.m)
    }

    // MARK: - Действия

    private func pick(_ day: Date) {
        tapCount += 1
        selected = paging.clamped(calendar.startOfDay(day))
        if showsMonth {
            withAnimation(Motion.standard(reduceMotion: reduceMotion)) { showsMonth = false }
        }
    }

    private func toggleMonth() {
        tapCount += 1
        if !showsMonth { month = MonthGrid.firstOfMonth(selected, calendar: calendar) }
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) { showsMonth.toggle() }
    }

    private func shiftMonth(_ delta: Int) {
        tapCount += 1
        month = MonthGrid.shiftMonth(shownMonth, by: delta, calendar: calendar)
    }

    private func goToToday() {
        tapCount += 1
        selected = today
        month = MonthGrid.firstOfMonth(today, calendar: calendar)
        scrollTrigger += 1
    }

    /// Протяжка по пустому месту: лист новой задачи с выбранным временем.
    private func startNewTask(_ span: MinuteSpan) {
        newTaskSpan = span
        showsNewTask = true
    }

    /// Отпустили перенесённый или растянутый блок: сохранить и проверить пересечения (§5.5).
    private func reschedule(_ id: UUID, from original: MinuteSpan, to span: MinuteSpan) {
        guard span != original,
              NewTaskStore.reschedule(id, to: span, in: modelContext, calendar: calendar),
              let moved = NewTaskStore.busyTask(id, in: modelContext, calendar: calendar) else { return }
        moveConflict = NewTaskStore.conflictContext(for: moved, kind: .edit(original: original), day: selected,
                                                    now: now, in: modelContext, calendar: calendar)
    }

    /// После «изменить только этот день» с новым временем: проверка пересечений как после переноса.
    private func checkPendingEdit() {
        guard let edit = pendingEdit else { return }
        pendingEdit = nil
        guard let moved = NewTaskStore.busyTask(edit.id, in: modelContext, calendar: calendar) else { return }
        moveConflict = NewTaskStore.conflictContext(for: moved, kind: .edit(original: edit.from), day: selected,
                                                    now: now, in: modelContext, calendar: calendar)
    }

    private func finishMove(_ resolution: ConflictResolution, context: ConflictContext) {
        if case .edit(let original) = context.kind {
            NewTaskStore.resolveEdit(resolution, taskID: context.newID, original: original,
                                     in: modelContext, calendar: calendar)
        }
        moveConflict = nil
    }

    private func dotColor(for id: UUID?, in categories: [UUID: TaskCategory]) -> Color {
        guard let id, let category = categories[id], let hex = HexColor(hex: category.colorHex) else {
            return theme.textSecondary.color
        }
        return hex.color
    }
}

/// Выборка задач по диапазону дат. Фильтр задаётся в `init`, поэтому при смене недели
/// SwiftData перечитывает только нужные дни, а состояние шкалы выше по дереву не сбрасывается.
private struct ScheduleTasksQuery<Content: View>: View {
    @Query private var tasks: [TaskItem]
    private let content: ([TaskItem]) -> Content

    init(from: Date, to: Date, @ViewBuilder content: @escaping ([TaskItem]) -> Content) {
        _tasks = Query(filter: #Predicate<TaskItem> { $0.date >= from && $0.date < to },
                       sort: \TaskItem.start)
        self.content = content
    }

    var body: some View { content(tasks) }
}

/// Идентификатор задачи для `.sheet(item:)`.
private struct InstanceRef: Identifiable {
    let id: UUID
}

/// Ключ перезапуска ленивой генерации: диапазон показанных дней.
private struct RangeKey: Equatable {
    let from: Date
    let to: Date
}

