import Foundation
import SwiftData

/// Обслуживание дней: пометка `missed` после полуночи, подсчёт стрика за прошедшие дни (§9)
/// и ленивая генерация задач из шаблона на 14 дней вперёд (§3). Логика — в чистых сервисах, здесь только чтение/запись.
@MainActor
enum DayMaintenance {

    static let lookaheadDays = 14

    static func run(in context: ModelContext, now: Date = .now, calendar: OrbitCalendar = .current) {
        markMissed(in: context, now: now, calendar: calendar)
        evaluateStreak(in: context, now: now, calendar: calendar)
        generateTemplateInstances(in: context, from: now, days: lookaheadDays, calendar: calendar)
        try? context.save()
    }

    static func markMissed(in context: ModelContext, now: Date, calendar: OrbitCalendar) {
        let today = calendar.startOfDay(now)
        let pending = TaskStatus.pending.rawValue
        let descriptor = FetchDescriptor<TaskItem>(predicate: #Predicate { $0.statusRaw == pending && $0.date < today })
        guard let tasks = try? context.fetch(descriptor), !tasks.isEmpty else { return }

        let ids = Set(MissedTaskMarker(calendar: calendar).idsToMarkMissed(tasks.map(\.missedInput), now: now))
        for task in tasks where ids.contains(task.id) {
            task.status = .missed
        }
    }

    /// Засчитать стрику все прошедшие, ещё не обработанные дни (после полуночи и при запуске).
    /// Сегодняшний день сюда не попадает: в шапке он показывается «заранее» через `StreakPreview`.
    static func evaluateStreak(in context: ModelContext, now: Date, calendar: OrbitCalendar) {
        let record = DataBootstrap.streak(in: context)
        let settings = DataBootstrap.settings(in: context)
        let engine = StreakEngine(rules: StreakRules(threshold: settings.streakThreshold), calendar: calendar)
        var state = record.snapshot

        var firstTaskDay: Date?
        if state.lastCountedDate == nil {
            var first = FetchDescriptor<TaskItem>(sortBy: [SortDescriptor(\.date)])
            first.fetchLimit = 1
            firstTaskDay = (try? context.fetch(first))?.first?.date
        }
        let days = engine.daysToEvaluate(lastCounted: state.lastCountedDate, firstTaskDay: firstTaskDay, now: now)

        if let from = days.first, let last = days.last {
            let to = calendar.addingDays(1, to: last)
            let tasks = (try? context.fetch(FetchDescriptor<TaskItem>(
                predicate: #Predicate { $0.date >= from && $0.date < to }))) ?? []
            let byDay = Dictionary(grouping: tasks) { calendar.startOfDay($0.date) }
            state = engine.evaluate(state, days: days.map { day in
                (day: day, outcome: DayProgressCalculator.outcome(for: (byDay[day] ?? []).map(\.scoreInput)))
            })
        }
        state = engine.refresh(state, now: now)
        if state != record.snapshot { record.snapshot = state }
    }

    /// Создать недостающие экземпляры шаблонов для дней [from, from + days).
    static func generateTemplateInstances(in context: ModelContext, from: Date, days: Int, calendar: OrbitCalendar) {
        let first = calendar.startOfDay(from)
        let last = calendar.addingDays(days, to: first)

        guard let templates = try? context.fetch(FetchDescriptor<TaskTemplate>(predicate: #Predicate { $0.isActive == true })),
              !templates.isEmpty else { return }

        let overrides = (try? context.fetch(FetchDescriptor<TemplateOverride>(
            predicate: #Predicate { $0.date >= first && $0.date < last }))) ?? []

        let templateSource = TaskSourceKind.template.rawValue
        let existingItems = (try? context.fetch(FetchDescriptor<TaskItem>(
            predicate: #Predicate { $0.sourceRaw == templateSource && $0.date >= first && $0.date < last }))) ?? []
        let existing = Set(existingItems.compactMap { item in
            item.templateID.map { TemplateDayKey(templateID: $0, day: item.date, calendar: calendar) }
        })

        let generated = TemplateTaskGenerator(calendar: calendar).instances(
            from: first, days: days,
            templates: templates.map(\.spec),
            overrides: overrides.map(\.spec),
            existing: existing)

        for task in generated {
            context.insert(TaskItem(generated: task))
        }
    }
}
