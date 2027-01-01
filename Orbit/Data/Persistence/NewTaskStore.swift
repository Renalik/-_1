import Foundation
import SwiftData

/// Запись разовой задачи и развязка пересечений в базе (§5.4, §5.5). Логика — в `NewTaskDraft` / `FreeSlotFinder`.
@MainActor
enum NewTaskStore {
    /// Задачи дня глазами проверки пересечений.
    static func busyTasks(on day: Date, in context: ModelContext, calendar: OrbitCalendar = .current) -> [BusyTask] {
        let dayStart = calendar.startOfDay(day)
        let descriptor = FetchDescriptor<TaskItem>(predicate: #Predicate { $0.date == dayStart })
        let tasks = (try? context.fetch(descriptor)) ?? []
        let own = tasks.map { task in
            BusyTask(id: task.id, title: task.title,
                     span: MinuteSpan(start: calendar.minuteOfDay(task.start),
                                      end: endMinute(of: task, dayStart: dayStart, calendar: calendar)),
                     isAllDay: task.isAllDay, status: task.status)
        }
        // (3.4) Хвосты задач прошлого дня, идущих через полночь: занимают начало этого дня, но двигать их отсюда нельзя.
        let previousDay = calendar.addingDays(-1, to: dayStart)
        let spill = FetchDescriptor<TaskItem>(predicate: #Predicate {
            $0.date == previousDay && !$0.isAllDay && $0.end > dayStart
        })
        let tails = ((try? context.fetch(spill)) ?? []).compactMap { task -> BusyTask? in
            guard let span = BusyTask.clippedSpan(start: task.start, end: task.end, dayStart: dayStart,
                                                  calendar: calendar) else { return nil }
            return BusyTask(id: task.id, title: task.title, span: span, status: task.status, isMovable: false)
        }
        return own + tails
    }

    /// Конец задачи в минутах дня: полночь следующего дня — 1440, а не 0.
    static func endMinute(of task: TaskItem, dayStart: Date, calendar: OrbitCalendar) -> Int {
        task.end >= calendar.addingDays(1, to: dayStart) ? 24 * 60 : calendar.minuteOfDay(task.end)
    }

    /// История для «Спросить ИИ»: закрытые задачи за последние `days` дней до `day`.
    static func history(before day: Date, days: Int = TaskConflictTokens.historyDays, in context: ModelContext,
                        calendar: OrbitCalendar = .current) -> [HistoryTask] {
        let end = calendar.startOfDay(day)
        let start = calendar.addingDays(-days, to: end)
        let pending = TaskStatus.pending.rawValue
        let cancelled = TaskStatus.cancelled.rawValue
        let descriptor = FetchDescriptor<TaskItem>(predicate: #Predicate {
            $0.date >= start && $0.date < end && !$0.isAllDay && $0.statusRaw != pending && $0.statusRaw != cancelled
        })
        let tasks = (try? context.fetch(descriptor)) ?? []
        return tasks.map { HistoryTask(startMinute: calendar.minuteOfDay($0.start), score: $0.scoreInput) }
    }

    /// Создать задачу из черновика. Возвращает созданную задачу.
    @discardableResult
    static func insert(_ draft: NewTaskDraft, id: UUID = UUID(), in context: ModelContext,
                       calendar: OrbitCalendar = .current) -> TaskItem {
        let dates = draft.dates(calendar: calendar)
        let task = TaskItem(id: id, title: draft.trimmedTitle, categoryID: draft.categoryID, date: dates.day,
                            start: dates.start, end: dates.end, isAllDay: draft.isAllDay, source: .oneOff,
                            focusLinked: draft.focusLinked, remindersOn: draft.remindersOn)
        context.insert(task)
        try? context.save()
        return task
    }

    /// Применить выбор из листа пересечения и (кроме «Не создавать») создать новую задачу.
    /// Возвращает `true`, если новая задача создана.
    @discardableResult
    static func resolve(_ resolution: ConflictResolution, draft: NewTaskDraft, newID: UUID = UUID(),
                        in context: ModelContext, calendar: OrbitCalendar = .current) -> Bool {
        var draft = draft
        switch resolution {
        case .cancelNew, .cancelSubject:
            return false
        case .keep:
            break
        case .moveNew(let span), .applySuggestion(let span):
            draft.move(to: span)
        case .moveExisting(let id, let span):
            move(id, to: span, in: context, calendar: calendar)
        case .cancelExisting(let id):
            cancel(id, in: context)
        }
        insert(draft, id: newID, in: context, calendar: calendar)
        return true
    }

    // MARK: - Пересечения

    /// Контекст листа пересечения для задачи `new` на дне `day` или `nil`, если пересечений нет.
    /// Сама задача (при переносе) в задачи дня не попадает.
    static func conflictContext(for new: BusyTask, kind: ConflictContext.Kind, day: Date, now: Date,
                                in context: ModelContext, calendar: OrbitCalendar = .current) -> ConflictContext? {
        guard new.blocksTime else { return nil }
        let dayTasks = busyTasks(on: day, in: context, calendar: calendar).filter { $0.id != new.id }
        let conflicts = TaskConflictDetector.conflicts(for: new.span, in: dayTasks)
        guard let first = conflicts.first else { return nil }
        let window = FreeSlotFinder.searchWindow(isToday: calendar.isSameDay(day, now),
                                                 nowMinute: calendar.minuteOfDay(now))
        return ConflictContext(
            kind: kind, day: calendar.startOfDay(day), new: new, otherCount: conflicts.count - 1,
            options: ConflictOptions.make(new: new, conflict: first, tasks: dayTasks, window: window),
            request: FreeSlotRequest(duration: new.span.duration, preferredStart: new.span.start,
                                     busy: dayTasks.filter(\.blocksTime).map(\.span), window: window,
                                     limit: TaskConflictTokens.advisorMaxSlots),
            history: history(before: day, in: context, calendar: calendar))
    }

    // MARK: - Перенос на шкале (3.2)

    /// Задача глазами проверки пересечений (для переноса на шкале).
    static func busyTask(_ id: UUID, in context: ModelContext, calendar: OrbitCalendar = .current) -> BusyTask? {
        guard let task = fetch(id, in: context) else { return nil }
        let dayStart = calendar.startOfDay(task.date)
        return BusyTask(id: task.id, title: task.title,
                        span: MinuteSpan(start: calendar.minuteOfDay(task.start),
                                         end: endMinute(of: task, dayStart: dayStart, calendar: calendar)),
                        isAllDay: task.isAllDay, status: task.status)
    }

    /// Поставить задачу в окно `span` её же дня и сохранить. Возвращает `false`, если задачи нет.
    @discardableResult
    static func reschedule(_ id: UUID, to span: MinuteSpan, in context: ModelContext,
                           calendar: OrbitCalendar = .current) -> Bool {
        guard move(id, to: span, in: context, calendar: calendar) else { return false }
        try? context.save()
        return true
    }

    /// Применить выбор из листа пересечения после переноса. Задача `taskID` уже стоит в новом окне;
    /// «Вернуть как было» ставит её в `original`.
    static func resolveEdit(_ resolution: ConflictResolution, taskID: UUID, original: MinuteSpan,
                            in context: ModelContext, calendar: OrbitCalendar = .current) {
        switch resolution {
        case .cancelNew:
            move(taskID, to: original, in: context, calendar: calendar)
        case .cancelSubject:
            cancel(taskID, in: context)
        case .keep:
            break
        case .moveNew(let span), .applySuggestion(let span):
            move(taskID, to: span, in: context, calendar: calendar)
        case .moveExisting(let id, let span):
            move(id, to: span, in: context, calendar: calendar)
        case .cancelExisting(let id):
            cancel(id, in: context)
        }
        try? context.save()
    }

    /// Новая категория в конец списка. Возвращает её id. Запись живёт в `CategoryStore` (3.5).
    @discardableResult
    static func insertCategory(_ draft: NewCategoryDraft, in context: ModelContext) -> UUID {
        CategoryStore.insert(draft, in: context)
    }

    @discardableResult
    private static func move(_ id: UUID, to span: MinuteSpan, in context: ModelContext,
                             calendar: OrbitCalendar) -> Bool {
        guard let task = fetch(id, in: context) else { return false }
        let dayStart = calendar.startOfDay(task.date)
        task.start = calendar.date(on: dayStart, minute: span.start)
        task.end = calendar.date(on: dayStart, minute: span.end)
        TemplateStore.recordChange(of: task, in: context, calendar: calendar)
        return true
    }

    private static func cancel(_ id: UUID, in context: ModelContext) {
        guard let task = fetch(id, in: context) else { return }
        task.status = .cancelled
        task.partialPercent = nil
        task.completedAt = nil
        TemplateStore.recordChange(of: task, in: context)
    }

    private static func fetch(_ id: UUID, in context: ModelContext) -> TaskItem? {
        var descriptor = FetchDescriptor<TaskItem>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }
}
