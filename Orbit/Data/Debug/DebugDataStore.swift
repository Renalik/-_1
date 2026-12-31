#if DEBUG
import Foundation
import SwiftData

/// Запись и очистка отладочных данных в SwiftData (отладочный экран, только DEBUG).
/// Данные строит чистый `DebugDataGenerator`, здесь — только чтение/запись.
@MainActor
enum DebugDataStore {

    struct Summary: Equatable, Sendable {
        var days: Int
        var tasks: Int
        var emptyDays: Int
        var screenTimeDays: Int
        var focusSessions: Int
        var streak: Int
    }

    /// Заменить данные отладочным набором за `days` дней (по сегодня включительно).
    @discardableResult
    static func generate(in context: ModelContext, now: Date = .now, calendar: OrbitCalendar = .current,
                         days: Int = DebugDataGenerator.defaultDays, seed: UInt64 = 2026) -> Summary {
        clear(in: context)

        let categories = ensureCategories(in: context)
        let settings = DataBootstrap.settings(in: context)
        let dataset = DebugDataGenerator(calendar: calendar, seed: seed)
            .make(now: now, days: days, categoryIDs: categories.map(\.id), threshold: settings.streakThreshold)

        for spec in dataset.templates {
            context.insert(TaskTemplate(id: spec.id, title: L10n.string(spec.title), categoryID: spec.categoryID,
                                        weekdays: spec.weekdays, startMinute: spec.startMinute,
                                        endMinute: spec.endMinute, focusLinked: spec.focusLinked,
                                        remindersOn: spec.remindersOn, isActive: spec.isActive,
                                        createdAt: spec.createdAt))
        }
        for spec in dataset.overrides {
            context.insert(TemplateOverride(templateID: spec.templateID, date: spec.date, action: spec.action,
                                            title: spec.title, startMinute: spec.startMinute,
                                            endMinute: spec.endMinute))
        }
        for spec in dataset.tasks {
            let item = TaskItem(id: spec.id, title: L10n.string(spec.titleKey), categoryID: spec.categoryID,
                                date: spec.day, start: spec.start, end: spec.end, isAllDay: spec.isAllDay,
                                source: spec.source, templateID: spec.templateID, status: spec.status,
                                focusLinked: spec.focusLinked)
            item.partialPercent = spec.partialPercent
            item.completedAt = spec.completedAt
            context.insert(item)
        }
        for spec in dataset.screenTime {
            let record = ScreenTimeDay(date: spec.day)
            record.buckets = spec.buckets
            record.apply(spec.reading)
            context.insert(record)
        }
        for spec in dataset.focusSessions {
            let session = FocusSession(id: spec.id, start: spec.start, end: spec.end, taskID: spec.taskID)
            session.pausedIntervals = spec.pausedIntervals
            context.insert(session)
        }
        DataBootstrap.streak(in: context).snapshot = dataset.streak

        try? context.save()
        // Будущие дни по шаблону — тем же механизмом, что и в приложении.
        DayMaintenance.run(in: context, now: now, calendar: calendar)

        return Summary(days: days, tasks: dataset.tasks.count, emptyDays: dataset.emptyDays.count,
                       screenTimeDays: dataset.screenTime.count, focusSessions: dataset.focusSessions.count,
                       streak: dataset.streak.current)
    }

    /// Удалить задачи, шаблон, переопределения, экранное время, фокус-сессии и обнулить стрик.
    /// Категории и настройки остаются.
    static func clear(in context: ModelContext) {
        deleteAll(TaskItem.self, in: context)
        deleteAll(TaskTemplate.self, in: context)
        deleteAll(TemplateOverride.self, in: context)
        deleteAll(ScreenTimeDay.self, in: context)
        deleteAll(FocusSession.self, in: context)
        DataBootstrap.streak(in: context).snapshot = StreakSnapshot()
        try? context.save()
    }

    /// Интервалы сегодняшних задач со временем (для сдвига «сейчас»).
    static func todaySpans(in context: ModelContext, now: Date,
                           calendar: OrbitCalendar = .current) -> [DebugNowShift.Span] {
        let day = calendar.startOfDay(now)
        let next = calendar.addingDays(1, to: day)
        let cancelled = TaskStatus.cancelled.rawValue
        let descriptor = FetchDescriptor<TaskItem>(predicate: #Predicate {
            $0.date >= day && $0.date < next && $0.isAllDay == false && $0.statusRaw != cancelled
        })
        let tasks = (try? context.fetch(descriptor)) ?? []
        return tasks.map { DebugNowShift.Span(start: $0.start, end: $0.end) }
    }

    /// Категории для набора: существующие по порядку, а если их нет — стартовые.
    private static func ensureCategories(in context: ModelContext) -> [TaskCategory] {
        let existing = (try? context.fetch(FetchDescriptor<TaskCategory>(sortBy: [SortDescriptor(\.order)]))) ?? []
        guard existing.isEmpty else { return existing }
        let created = DataBootstrap.defaultCategories.enumerated().map { index, item in
            TaskCategory(name: L10n.string(item.key), iconName: item.icon, colorHex: item.color, order: index)
        }
        for category in created { context.insert(category) }
        return created
    }

    private static func deleteAll<T: PersistentModel>(_ type: T.Type, in context: ModelContext) {
        let items = (try? context.fetch(FetchDescriptor<T>())) ?? []
        for item in items { context.delete(item) }
    }
}
#endif
