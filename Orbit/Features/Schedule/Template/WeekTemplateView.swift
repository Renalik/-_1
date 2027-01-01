import SwiftData
import SwiftUI

/// «Моя неделя» (§5.2): шаблон повторяющихся задач по дням недели. Та же шкала, что в календаре,
/// но без дат и линии «сейчас». Долгое нажатие по пустому месту создаёт задачу шаблона,
/// перенос блока меняет время шаблона для всех его дней (с проверкой пересечений, 3.4), тап открывает правку.
struct WeekTemplateView: View {
    let now: Date
    @Binding var hourHeight: CGFloat
    var calendar: OrbitCalendar = .current

    @Query(sort: \TaskTemplate.createdAt) private var templates: [TaskTemplate]
    @Query(sort: \TaskCategory.order) private var categories: [TaskCategory]
    @Query private var settingsRecords: [AppSettings]

    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.locale) private var locale

    @State private var weekday: Int
    @State private var route: TemplateRoute?
    @State private var scrollTrigger = 0
    @State private var tapCount = 0
    /// Пересечение после переноса блока (3.4): шаблон ещё не сохранён.
    @State private var moveConflict: ConflictContext?

    init(now: Date, hourHeight: Binding<CGFloat>, calendar: OrbitCalendar = .current) {
        self.now = now
        _hourHeight = hourHeight
        self.calendar = calendar
        _weekday = State(initialValue: WeekTemplateLayout.initialWeekday(now: now, calendar: calendar))
    }

    private var use24Hour: Bool { settingsRecords.first?.use24HourTime ?? false }
    private var hapticsOn: Bool { settingsRecords.first?.hapticsOn ?? true }
    private var referenceDay: Date { WeekTemplateLayout.referenceDay(weekday: weekday, now: now, calendar: calendar) }

    var body: some View {
        let specs = templates.map(\.spec)
        let byID = Dictionary(categories.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let dayTemplates = WeekTemplateLayout.templates(specs, weekday: weekday)
        let day = ScheduleDay.make(templates: dayTemplates, day: referenceDay, categories: byID,
                                   fallback: theme.accent, use24Hour: use24Hour, calendar: calendar)

        VStack(spacing: Spacing.s) {
            weekdayStrip(specs, categories: byID)
                .padding(.horizontal, Spacing.screenEdge)

            if dayTemplates.isEmpty {
                Text(loc: "template.week.empty")
                    .font(.footnote)
                    .foregroundStyle(theme.textSecondary.color)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, Spacing.screenEdge)
            }

            if !day.allDay.isEmpty {
                ScheduleAllDayList(items: day.allDay) { id in edit(id) }
                    .padding(.horizontal, Spacing.screenEdge)
            }

            ScheduleTimeline(
                day: referenceDay, now: now, blocks: day.timed, firstStartMinute: day.firstStartMinute,
                use24Hour: use24Hour, hourHeight: $hourHeight, scrollTrigger: scrollTrigger,
                calendar: calendar, canCreate: true, hapticsOn: hapticsOn,
                onCreate: { span in route = .new(weekday: weekday, span: span) },
                onReschedule: move,
                onTap: { id in edit(id) },
                showsNow: false)
        }
        .overlay(alignment: .bottomTrailing) { addButton }
        .sheet(item: $route) { route in
            switch route {
            case .new(let weekday, let span):
                TemplateSheet(weekday: weekday, span: span, now: now, calendar: calendar)
            case .edit(let spec):
                TemplateSheet(template: spec, now: now, calendar: calendar)
            }
        }
        .sheet(item: $moveConflict) { context in
            TaskConflictSheet(context: context, use24Hour: use24Hour, calendar: calendar) { resolution in
                moveConflict = nil
                if case .template(let draft, let id, _) = context.kind {
                    TemplateStore.resolve(resolution, draft: draft, id: id, now: now, in: modelContext, calendar: calendar)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: tapCount)
    }

    // MARK: Дни недели

    private func weekdayStrip(_ specs: [TemplateSpec], categories: [UUID: TaskCategory]) -> some View {
        HStack(spacing: Spacing.xs) {
            ForEach(1...7, id: \.self) { index in
                let isSelected = index == weekday
                let dots = WeekTemplateLayout.dotCategories(specs, weekday: index, limit: TemplateTokens.weekdayDots)
                let count = WeekTemplateLayout.templates(specs, weekday: index).count
                Button {
                    tapCount += 1
                    withAnimation(Motion.spring) { weekday = index }
                } label: {
                    VStack(spacing: Spacing.xs) {
                        Text(verbatim: CalendarText.shortWeekday(index, locale: locale, calendar: calendar))
                            .font(.callout.weight(isSelected ? .bold : .regular))
                            .foregroundStyle(isSelected ? (theme.accent.isLight ? Color.black : Color.white)
                                                        : theme.textPrimary.color)
                            .frame(maxWidth: .infinity, minHeight: TemplateTokens.weekdayChip)
                            .background(Capsule().fill(isSelected ? theme.accent.color : .clear))
                        HStack(spacing: 2) {
                            ForEach(Array(dots.enumerated()), id: \.offset) { _, id in
                                Circle()
                                    .fill(dotColor(id, categories: categories))
                                    .frame(width: TemplateTokens.weekdayDot, height: TemplateTokens.weekdayDot)
                            }
                        }
                        .frame(height: TemplateTokens.weekdayDot)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: CalendarText.longWeekday(index, locale: locale, calendar: calendar)))
                .accessibilityValue(Text(verbatim: L10n.format("template.week.count", count)))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    private var addButton: some View {
        Button {
            tapCount += 1
            route = .new(weekday: weekday, span: nil)
        } label: {
            Image(systemName: "plus")
                .font(.title2.weight(.semibold))
                .foregroundStyle(theme.accent.color)
                .frame(width: ScheduleTokens.addButton - Spacing.l, height: ScheduleTokens.addButton - Spacing.l)
                .contentShape(Circle())
        }
        .modifier(IconButtonStyleModifier(surface: theme.surfaceStyle))
        .buttonBorderShape(.circle)
        .controlSize(.large)
        .accessibilityLabel(Text(loc: "template.week.add"))
        .padding(.trailing, Spacing.screenEdge)
        .padding(.bottom, Spacing.m)
    }

    // MARK: Действия

    private func edit(_ id: UUID) {
        guard let template = templates.first(where: { $0.id == id }) else { return }
        route = .edit(template.spec)
    }

    /// Перенос или растяжение блока: новое время шаблона, будущие экземпляры пересобираются.
    private func move(_ id: UUID, from original: MinuteSpan, to span: MinuteSpan) {
        guard span != original, let template = templates.first(where: { $0.id == id }) else { return }
        var draft = TemplateDraft.make(from: template.spec)
        draft.startMinute = span.start
        draft.endMinute = span.end
        guard draft.canSave else { return }
        if let context = TemplateStore.conflictContext(for: draft, id: id, fromTimeline: true, now: now,
                                                       in: modelContext, calendar: calendar) {
            moveConflict = context  // до выбора шаблон не меняется: «Вернуть как было» ничего не делает
            return
        }
        TemplateStore.save(draft, id: id, now: now, in: modelContext, calendar: calendar)
    }

    private func dotColor(_ id: UUID?, categories: [UUID: TaskCategory]) -> Color {
        guard let id, let category = categories[id], let hex = HexColor(hex: category.colorHex) else {
            return theme.accent.color
        }
        return hex.color
    }
}

/// Что открыть листом в «Моей неделе».
private enum TemplateRoute: Identifiable {
    case new(weekday: Int, span: MinuteSpan?)
    case edit(TemplateSpec)

    var id: String {
        switch self {
        case .new(let weekday, let span): "new-\(weekday)-\(span?.start ?? -1)-\(span?.end ?? -1)"
        case .edit(let spec): "edit-\(spec.id.uuidString)"
        }
    }
}
