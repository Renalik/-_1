import Foundation

// Чистая логика шаблона недели (§5.1, §5.2): черновик шаблона, пересборка будущих экземпляров
// при правке шаблона, переопределения одного дня. Без SwiftData, поэтому покрыто тестами.

/// Черновик шаблона для листа «Шаблон».
struct TemplateDraft: Equatable, Sendable {
    var title = ""
    var categoryID: UUID?
    /// 1 = Пн … 7 = Вс.
    var weekdays: Set<Int> = []
    var isAllDay = false
    /// Минуты от полуночи.
    var startMinute = NewTaskTokens.futureDayStartMinute
    /// Минуты от полуночи, 1440 = 24:00.
    var endMinute = NewTaskTokens.futureDayStartMinute + NewTaskTokens.defaultDuration
    var focusLinked = false
    var remindersOn = true
    var isActive = true

    enum Problem: Equatable, Sendable {
        case emptyTitle
        case noWeekdays
        case endBeforeStart
    }

    var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Первая причина, по которой сохранить нельзя. `nil` — можно.
    var problem: Problem? {
        if trimmedTitle.isEmpty { return .emptyTitle }
        if weekdays.isEmpty { return .noWeekdays }
        if !isAllDay && endMinute - startMinute < NewTaskTokens.minDuration { return .endBeforeStart }
        return nil
    }

    var canSave: Bool { problem == nil }

    /// 24:00 в минутах.
    static let dayEnd = 24 * 60

    var span: MinuteSpan? { isAllDay ? nil : MinuteSpan(start: startMinute, end: endMinute) }

    /// Новый шаблон из «Моей недели»: день недели и, если тянули по шкале, окно.
    static func make(weekday: Int, span: MinuteSpan? = nil) -> TemplateDraft {
        var draft = TemplateDraft()
        draft.weekdays = [min(max(weekday, 1), 7)]
        if let span {
            draft.startMinute = min(max(span.start, 0), TemplateDraft.dayEnd - NewTaskTokens.minDuration)
            draft.endMinute = min(max(span.end, draft.startMinute + NewTaskTokens.minDuration),
                                  TemplateDraft.dayEnd)
        }
        return draft
    }

    /// Черновик для правки существующего шаблона.
    static func make(from spec: TemplateSpec) -> TemplateDraft {
        var draft = TemplateDraft()
        draft.title = spec.title
        draft.categoryID = spec.categoryID
        draft.weekdays = spec.weekdays
        draft.isAllDay = spec.isAllDay
        if let start = spec.startMinute, let end = spec.endMinute {
            draft.startMinute = start
            draft.endMinute = end
        }
        draft.focusLinked = spec.focusLinked
        draft.remindersOn = spec.remindersOn
        draft.isActive = spec.isActive
        return draft
    }

    func spec(id: UUID, createdAt: Date) -> TemplateSpec {
        TemplateSpec(id: id, title: trimmedTitle, categoryID: categoryID, weekdays: weekdays,
                     startMinute: isAllDay ? nil : startMinute, endMinute: isAllDay ? nil : endMinute,
                     focusLinked: focusLinked, remindersOn: remindersOn, isActive: isActive,
                     createdAt: createdAt)
    }
}

// MARK: - Пересборка экземпляров

/// Уже созданный экземпляр шаблона — ровно то, что нужно для решения.
struct TemplateInstanceSnapshot: Hashable, Sendable {
    var id: UUID
    var day: Date
    var start: Date
    var status: TaskStatus
}

/// Что сделать с существующими экземплярами после правки шаблона.
struct TemplateSyncPlan: Equatable, Sendable {
    /// Экземпляры, которые нужно привести к новому виду шаблона.
    var updates: [UUID: GeneratedTask] = [:]
    /// Экземпляры, которых больше не должно быть (день убран, шаблон выключен или удалён).
    var deletions: Set<UUID> = []

    var isEmpty: Bool { updates.isEmpty && deletions.isEmpty }
}

enum TemplateSync {
    /// Правка шаблона меняет только будущие экземпляры, которые ещё не начаты и не закрыты
    /// (`TemplateTaskGenerator.isMutableOnTemplateChange`). Прошлое и закрытое не трогаем.
    /// - Parameters:
    ///   - template: новый вид шаблона; `nil` — шаблон удалён.
    ///   - instances: экземпляры этого шаблона.
    ///   - overrides: переопределения этого шаблона (переживают правку шаблона).
    static func plan(template: TemplateSpec?, instances: [TemplateInstanceSnapshot],
                     overrides: [OverrideSpec], now: Date,
                     calendar: OrbitCalendar = .current) -> TemplateSyncPlan {
        let generator = TemplateTaskGenerator(calendar: calendar)
        var plan = TemplateSyncPlan()
        for instance in instances
        where TemplateTaskGenerator.isMutableOnTemplateChange(status: instance.status, start: instance.start, now: now) {
            guard let template, template.isActive else {
                plan.deletions.insert(instance.id)
                continue
            }
            let generated = generator.instances(for: instance.day, templates: [template], overrides: overrides)
            if let task = generated.first {
                plan.updates[instance.id] = task
            } else {
                plan.deletions.insert(instance.id)
            }
        }
        return plan
    }
}

// MARK: - Один день экземпляра

/// Что можно сделать с экземпляром шаблона в календаре (§5.1).
enum TemplateInstanceAction: Hashable, Sendable, CaseIterable {
    /// Изменить только этот день (название и время).
    case editDay
    /// Пропустить: задачи в этот день не будет.
    case skip
    /// Отменить: задача остаётся, но отменена (не считается в процент дня).
    case cancel
    /// Вернуть отменённую в работу.
    case restore

    /// Доступные действия. Прошлые дни не трогаем; выполненные и частичные не меняем.
    static func available(status: TaskStatus, day: Date, now: Date,
                          calendar: OrbitCalendar = .current) -> [TemplateInstanceAction] {
        guard calendar.startOfDay(day) >= calendar.startOfDay(now) else { return [] }
        switch status {
        case .pending: return [.editDay, .skip, .cancel]
        case .cancelled: return [.restore]
        default: return []
        }
    }
}

/// Поля переопределения одного дня: хранится только то, что отличается от шаблона,
/// чтобы остальное продолжало следовать за шаблоном.
struct TemplateOverrideFields: Equatable, Sendable {
    var title: String?
    var startMinute: Int?
    var endMinute: Int?

    var isEmpty: Bool { title == nil && startMinute == nil && endMinute == nil }

    /// Разница между желаемым видом дня и шаблоном. `span == nil` — время не меняем.
    static func difference(template: TemplateSpec, title: String, span: MinuteSpan?) -> TemplateOverrideFields {
        var fields = TemplateOverrideFields()
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty && trimmed != template.title { fields.title = trimmed }
        if let span, !template.isAllDay {
            if span.start != template.startMinute { fields.startMinute = span.start }
            if span.end != template.endMinute { fields.endMinute = span.end }
        }
        return fields
    }
}

/// Итог для записи в `TemplateOverride`.
enum TemplateOverrideChange: Equatable, Sendable {
    /// Записать (или заменить) переопределение.
    case upsert(TemplateOverrideAction, TemplateOverrideFields)
    /// Убрать переопределение: день снова как в шаблоне.
    case remove
}

enum TemplateOverrideRule {
    /// Новый вид дня после правки названия или времени (в том числе переноса на шкале).
    /// Отменённый день остаётся отменённым.
    static func afterEdit(current: TemplateOverrideAction?, fields: TemplateOverrideFields) -> TemplateOverrideChange {
        if current == .cancel { return .upsert(.cancel, fields) }
        return fields.isEmpty ? .remove : .upsert(.modify, fields)
    }

    /// Отмена дня: правка названия и времени сохраняется.
    static func afterCancel(fields: TemplateOverrideFields) -> TemplateOverrideChange {
        .upsert(.cancel, fields)
    }

    /// Вернуть отменённый день: правка названия и времени сохраняется.
    static func afterRestore(fields: TemplateOverrideFields) -> TemplateOverrideChange {
        fields.isEmpty ? .remove : .upsert(.modify, fields)
    }
}

// MARK: - «Моя неделя»

enum WeekTemplateLayout {
    /// Шаблоны, которые работают в этот день недели. Выключенные тоже показываем (приглушёнными),
    /// иначе их не найти, чтобы включить обратно.
    static func templates(_ templates: [TemplateSpec], weekday: Int) -> [TemplateSpec] {
        templates
            .filter { $0.weekdays.contains(weekday) }
            .sorted { ($0.startMinute ?? -1, $0.title) < ($1.startMinute ?? -1, $1.title) }
    }

    /// Точки категорий над днём недели: до `limit` разных цветов по порядку времени, только активные.
    static func dotCategories(_ templates: [TemplateSpec], weekday: Int, limit: Int = 3) -> [UUID?] {
        var seen: [UUID?] = []
        for template in self.templates(templates, weekday: weekday) where template.isActive {
            if !seen.contains(template.categoryID) { seen.append(template.categoryID) }
            if seen.count == limit { break }
        }
        return seen
    }

    /// День недели для «Моей недели» при открытии: сегодняшний.
    static func initialWeekday(now: Date, calendar: OrbitCalendar = .current) -> Int {
        calendar.weekday(now)
    }

    /// Опорная дата дня недели (дата текущей недели): шкале нужен день, хотя шаблону дата не важна.
    static func referenceDay(weekday: Int, now: Date, calendar: OrbitCalendar = .current) -> Date {
        calendar.addingDays(weekday - 1, to: calendar.startOfWeek(now))
    }
}

// MARK: - Пересечения в «Моей неделе» (3.4)

/// Пересечения задачи шаблона с другими задачами шаблона. Дат нет: две задачи пересекаются,
/// если у них есть общий день недели и окна накладываются. Выключенные и «весь день» не мешают.
enum TemplateConflictFinder {
    struct Result: Hashable, Sendable {
        var new: BusyTask
        var conflicts: [BusyTask]
        var options: ConflictOptions
        /// Запрос для «Спросить ИИ»: окно должно быть свободно во все выбранные дни.
        var request: FreeSlotRequest
    }

    /// Другие включённые задачи шаблона со временем, у которых есть общий день с `weekdays`.
    static func busy(weekdays: Set<Int>, templates: [TemplateSpec], excluding id: UUID?) -> [BusyTask] {
        templates
            .filter { $0.id != id && $0.isActive && !$0.isAllDay && !$0.weekdays.isDisjoint(with: weekdays) }
            .compactMap { template in
                guard let start = template.startMinute, let end = template.endMinute else { return nil }
                return BusyTask(id: template.id, title: template.title, span: MinuteSpan(start: start, end: end))
            }
    }

    /// Проверка черновика перед сохранением; `nil` — пересечений нет.
    static func check(_ draft: TemplateDraft, id: UUID, templates: [TemplateSpec]) -> Result? {
        guard draft.isActive, !draft.isAllDay, !draft.weekdays.isEmpty, draft.problem == nil else { return nil }
        let new = BusyTask(id: id, title: draft.title.trimmingCharacters(in: .whitespacesAndNewlines),
                           span: MinuteSpan(start: draft.startMinute, end: draft.endMinute))
        let others = busy(weekdays: draft.weekdays, templates: templates, excluding: id)
        let conflicts = TaskConflictDetector.conflicts(for: new.span, in: others)
        guard let first = conflicts.first else { return nil }
        let window = MinuteSpan(start: 0, end: TemplateDraft.dayEnd)

        // Для существующей: её дни, без неё самой, плюс новое окно черновика (если дни общие).
        let existingWeekdays = templates.first { $0.id == first.id }?.weekdays ?? draft.weekdays
        var busyForExisting = busy(weekdays: existingWeekdays,
                                   templates: templates.filter { $0.id != id }, excluding: first.id).map(\.span)
        if !existingWeekdays.isDisjoint(with: draft.weekdays) { busyForExisting.append(new.span) }
        let existingSlot = FreeSlotFinder.nearest(for: FreeSlotRequest(
            duration: first.span.duration, preferredStart: first.span.start, busy: busyForExisting, window: window))

        let request = FreeSlotRequest(duration: new.span.duration, preferredStart: new.span.start,
                                      busy: others.map(\.span), window: window,
                                      limit: TaskConflictTokens.advisorMaxSlots)
        let options = ConflictOptions(conflict: first, newSlot: FreeSlotFinder.nearest(for: request),
                                      existingSlot: existingSlot)
        return Result(new: new, conflicts: conflicts, options: options, request: request)
    }
}
