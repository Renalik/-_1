import Foundation
import SwiftData

/// Запись шаблона «Моей недели» и переопределений одного дня (§3, §5.1, §5.2).
/// Решения принимает чистая логика (`TemplateSync`, `TemplateOverrideRule`, `TemplateTaskGenerator`),
/// здесь только чтение и запись SwiftData.
@MainActor
enum TemplateStore {

    // MARK: - Шаблоны

    static func template(_ id: UUID, in context: ModelContext) -> TaskTemplate? {
        var descriptor = FetchDescriptor<TaskTemplate>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    /// Создать (`id == nil`) или изменить шаблон, затем пересобрать будущие экземпляры.
    /// Возвращает id шаблона.
    @discardableResult
    static func save(_ draft: TemplateDraft, id: UUID? = nil, now: Date = .now, in context: ModelContext,
                     calendar: OrbitCalendar = .current) -> UUID {
        let spec: TemplateSpec
        if let id, let existing = template(id, in: context) {
            spec = draft.spec(id: id, createdAt: existing.createdAt)
            apply(spec, to: existing)
        } else {
            let newID = id ?? UUID()
            spec = draft.spec(id: newID, createdAt: now)
            context.insert(TaskTemplate(id: newID, title: spec.title, categoryID: spec.categoryID,
                                        weekdays: spec.weekdays, startMinute: spec.startMinute,
                                        endMinute: spec.endMinute, focusLinked: spec.focusLinked,
                                        remindersOn: spec.remindersOn, isActive: spec.isActive,
                                        createdAt: spec.createdAt))
        }
        sync(spec.id, template: spec, now: now, in: context, calendar: calendar)
        try? context.save()
        return spec.id
    }

    /// Удалить шаблон: будущие незавершённые экземпляры уходят, прошлое и закрытое остаётся.
    static func delete(_ id: UUID, now: Date = .now, in context: ModelContext, calendar: OrbitCalendar = .current) {
        sync(id, template: nil, now: now, in: context, calendar: calendar)
        if let template = template(id, in: context) { context.delete(template) }
        for override in overrides(of: id, from: nil, in: context) { context.delete(override) }
        try? context.save()
    }

    /// Включить / выключить шаблон (выключенный не создаёт задач, будущие незавершённые убираются).
    static func setActive(_ id: UUID, _ isActive: Bool, now: Date = .now, in context: ModelContext,
                          calendar: OrbitCalendar = .current) {
        guard let template = template(id, in: context) else { return }
        template.isActive = isActive
        sync(id, template: template.spec, now: now, in: context, calendar: calendar)
        try? context.save()
    }

    /// Пересборка экземпляров после правки шаблона + догенерация на 14 дней вперёд.
    private static func sync(_ id: UUID, template: TemplateSpec?, now: Date, in context: ModelContext,
                             calendar: OrbitCalendar) {
        let today = calendar.startOfDay(now)
        let items = instances(of: id, from: today, in: context)
        let snapshots = items.map {
            TemplateInstanceSnapshot(id: $0.id, day: $0.date, start: $0.start, status: $0.status)
        }
        let plan = TemplateSync.plan(template: template, instances: snapshots,
                                     overrides: overrides(of: id, from: today, in: context).map(\.spec),
                                     now: now, calendar: calendar)
        for item in items {
            if plan.deletions.contains(item.id) {
                context.delete(item)
            } else if let generated = plan.updates[item.id] {
                apply(generated, to: item)
            }
        }
        if template?.isActive == true {
            DayMaintenance.generateTemplateInstances(in: context, from: now,
                                                     days: DayMaintenance.lookaheadDays, calendar: calendar)
        }
    }

    // MARK: - Пересечения (3.4)

    /// Лист «Пересечение» для черновика шаблона или `nil`, если пересечений нет (тогда можно сразу `save`).
    /// `id == nil` — новая задача шаблона: для проверки ей выдаётся временный id, он же уйдёт в `save`.
    static func conflictContext(for draft: TemplateDraft, id: UUID?, fromTimeline: Bool, now: Date = .now,
                                in context: ModelContext, calendar: OrbitCalendar = .current) -> ConflictContext? {
        let specs = ((try? context.fetch(FetchDescriptor<TaskTemplate>())) ?? []).map(\.spec)
        let checkID = id ?? UUID()
        guard let result = TemplateConflictFinder.check(draft, id: checkID, templates: specs) else { return nil }
        // Опорный день — первый общий день недели с первой пересекающейся задачей.
        let shared = specs.first { $0.id == result.options.conflict.id }?.weekdays ?? []
        let weekday = draft.weekdays.sorted().first { shared.contains($0) } ?? draft.weekdays.sorted().first ?? 1
        return ConflictContext(
            kind: .template(draft, id: checkID, fromTimeline: fromTimeline),
            day: WeekTemplateLayout.referenceDay(weekday: weekday, now: now, calendar: calendar),
            new: result.new, otherCount: result.conflicts.count - 1, options: result.options,
            request: result.request, history: NewTaskStore.history(before: now, in: context, calendar: calendar))
    }

    /// Применить выбор листа «Пересечение» для шаблона. `id` — из `ConflictContext.Kind.template`
    /// (для новой задачи — выданный при проверке). Возвращает `true`, если черновик сохранён.
    @discardableResult
    static func resolve(_ resolution: ConflictResolution, draft: TemplateDraft, id: UUID,
                        now: Date = .now, in context: ModelContext, calendar: OrbitCalendar = .current) -> Bool {
        var draft = draft
        switch resolution {
        case .cancelNew, .cancelSubject:
            return false
        case .keep:
            break
        case .moveNew(let span), .applySuggestion(let span):
            draft.startMinute = span.start
            draft.endMinute = span.end
        case .moveExisting(let otherID, let span):
            if let other = template(otherID, in: context) {
                var moved = TemplateDraft.make(from: other.spec)
                moved.startMinute = span.start
                moved.endMinute = span.end
                save(moved, id: otherID, now: now, in: context, calendar: calendar)
            }
        case .cancelExisting(let otherID):
            setActive(otherID, false, now: now, in: context, calendar: calendar)
        }
        save(draft, id: id, now: now, in: context, calendar: calendar)
        return true
    }

    // MARK: - Ленивая генерация

    /// Недостающие экземпляры для дней [from, to). Прошлые дни не создаём: их задачи сразу были бы пропущенными.
    static func ensureInstances(from: Date, to: Date, now: Date = .now, in context: ModelContext,
                                calendar: OrbitCalendar = .current) {
        let first = max(calendar.startOfDay(from), calendar.startOfDay(now))
        let days = calendar.daysBetween(first, calendar.startOfDay(to))
        guard days > 0 else { return }
        DayMaintenance.generateTemplateInstances(in: context, from: first, days: days, calendar: calendar)
        if context.hasChanges { try? context.save() }
    }

    // MARK: - Один день экземпляра (§5.1)

    /// Пропустить день: экземпляр удаляется, переопределение `skip` не даёт создать его снова.
    static func skip(_ taskID: UUID, in context: ModelContext, calendar: OrbitCalendar = .current) {
        guard let task = instance(taskID, in: context), let templateID = task.templateID else { return }
        write(.upsert(.skip, TemplateOverrideFields()), templateID: templateID, day: task.date,
              in: context, calendar: calendar)
        context.delete(task)
        try? context.save()
    }

    /// Отменить день: задача остаётся отменённой, правка названия и времени сохраняется.
    static func cancel(_ taskID: UUID, in context: ModelContext, calendar: OrbitCalendar = .current) {
        guard let task = instance(taskID, in: context) else { return }
        task.status = .cancelled
        task.partialPercent = nil
        task.completedAt = nil
        recordChange(of: task, in: context, calendar: calendar)
        try? context.save()
    }

    /// Вернуть отменённый день в работу: отмена снимается, правки дня (если были) остаются,
    /// остальное берётся из текущего шаблона (он мог измениться, пока день был отменён).
    static func restore(_ taskID: UUID, in context: ModelContext, calendar: OrbitCalendar = .current) {
        guard let task = instance(taskID, in: context), let templateID = task.templateID else { return }
        let dayStart = calendar.startOfDay(task.date)
        var kept: [TemplateOverride] = []
        for override in overrides(of: templateID, from: dayStart, in: context)
        where calendar.isSameDay(override.date, dayStart) {
            if override.spec.title == nil && override.spec.startMinute == nil && override.spec.endMinute == nil {
                context.delete(override)
            } else {
                override.action = .modify
                kept.append(override)
            }
        }
        task.status = .pending
        if let template = template(templateID, in: context),
           let generated = TemplateTaskGenerator(calendar: calendar)
            .instances(for: dayStart, templates: [template.spec], overrides: kept.map(\.spec)).first {
            apply(generated, to: task)
        }
        try? context.save()
    }

    /// Изменить только этот день: название и (для задач со временем) окно. Шаблон не меняется.
    @discardableResult
    static func editDay(_ taskID: UUID, title: String, span: MinuteSpan?, in context: ModelContext,
                        calendar: OrbitCalendar = .current) -> Bool {
        guard let task = instance(taskID, in: context) else { return false }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { task.title = trimmed }
        if let span, !task.isAllDay {
            let dayStart = calendar.startOfDay(task.date)
            task.start = calendar.date(on: dayStart, minute: span.start)
            task.end = calendar.date(on: dayStart, minute: span.end)
        }
        recordChange(of: task, in: context, calendar: calendar)
        try? context.save()
        return true
    }

    /// Записать текущий вид экземпляра в `TemplateOverride` (после переноса, отмены, правки дня).
    /// Для разовых задач ничего не делает. Сохранение — на вызывающем.
    static func recordChange(of task: TaskItem, in context: ModelContext, calendar: OrbitCalendar = .current) {
        guard task.source == .template, let templateID = task.templateID,
              let template = template(templateID, in: context) else { return }
        let dayStart = calendar.startOfDay(task.date)
        let span: MinuteSpan? = task.isAllDay ? nil : MinuteSpan(
            start: calendar.minuteOfDay(task.start),
            end: NewTaskStore.endMinute(of: task, dayStart: dayStart, calendar: calendar))
        let fields = TemplateOverrideFields.difference(template: template.spec, title: task.title, span: span)
        let change: TemplateOverrideChange
        switch task.status {
        case .cancelled:
            change = TemplateOverrideRule.afterCancel(fields: fields)
        default:
            change = TemplateOverrideRule.afterRestore(fields: fields)
        }
        write(change, templateID: templateID, day: dayStart, in: context, calendar: calendar)
    }

    // MARK: - Чтение

    private static func instance(_ id: UUID, in context: ModelContext) -> TaskItem? {
        var descriptor = FetchDescriptor<TaskItem>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        guard let task = try? context.fetch(descriptor).first, task.source == .template else { return nil }
        return task
    }

    private static func instances(of templateID: UUID, from day: Date, in context: ModelContext) -> [TaskItem] {
        let id: UUID? = templateID
        let descriptor = FetchDescriptor<TaskItem>(predicate: #Predicate { $0.templateID == id && $0.date >= day })
        return (try? context.fetch(descriptor)) ?? []
    }

    private static func overrides(of templateID: UUID, from day: Date?, in context: ModelContext) -> [TemplateOverride] {
        let all = (try? context.fetch(FetchDescriptor<TemplateOverride>(
            predicate: #Predicate { $0.templateID == templateID }))) ?? []
        guard let day else { return all }
        return all.filter { $0.date >= day }
    }

    // MARK: - Запись

    private static func write(_ change: TemplateOverrideChange, templateID: UUID, day: Date,
                              in context: ModelContext, calendar: OrbitCalendar) {
        let dayStart = calendar.startOfDay(day)
        let existing = overrides(of: templateID, from: dayStart, in: context)
            .filter { calendar.isSameDay($0.date, dayStart) }
        switch change {
        case .remove:
            existing.forEach { context.delete($0) }
        case .upsert(let action, let fields):
            let record = existing.first ?? {
                let created = TemplateOverride(templateID: templateID, date: dayStart, action: action)
                context.insert(created)
                return created
            }()
            existing.dropFirst().forEach { context.delete($0) }
            record.action = action
            record.modifiedTitle = fields.title
            record.modifiedStartMinute = fields.startMinute
            record.modifiedEndMinute = fields.endMinute
        }
    }

    private static func apply(_ spec: TemplateSpec, to template: TaskTemplate) {
        template.title = spec.title
        template.categoryID = spec.categoryID
        template.weekdays = spec.weekdays.sorted()
        template.startMinute = spec.startMinute
        template.endMinute = spec.endMinute
        template.focusLinked = spec.focusLinked
        template.remindersOn = spec.remindersOn
        template.isActive = spec.isActive
    }

    private static func apply(_ generated: GeneratedTask, to task: TaskItem) {
        task.title = generated.title
        task.categoryID = generated.categoryID
        task.start = generated.start
        task.end = generated.end
        task.isAllDay = generated.isAllDay
        task.focusLinked = generated.focusLinked
        task.remindersOn = generated.remindersOn
        if generated.isCancelled { task.status = .cancelled }
    }
}
