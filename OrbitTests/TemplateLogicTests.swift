import Foundation
import SwiftData
import Testing
@testable import Orbit

private func spec(_ title: String = "Зал", weekdays: Set<Int> = [1, 3, 5], start: Int? = 18 * 60,
                  end: Int? = 19 * 60, category: UUID? = nil, active: Bool = true,
                  id: UUID = UUID()) -> TemplateSpec {
    TemplateSpec(id: id, title: title, categoryID: category, weekdays: weekdays, startMinute: start,
                 endMinute: end, focusLinked: false, remindersOn: true, isActive: active,
                 createdAt: day(2026, 12, 1))
}

/// Чистая логика шаблона недели (§5.1, §5.2).
@Suite("Шаблон недели: черновик, пересборка, переопределения")
struct TemplateLogicTests {

    // MARK: Черновик

    @Test("Черновик из протяжки: день недели и окно; без протяжки 09:00–10:00")
    func draftFromWeekday() {
        let plain = TemplateDraft.make(weekday: 3)
        #expect(plain.weekdays == [3])
        #expect(plain.startMinute == 540)
        #expect(plain.endMinute == 600)
        let drawn = TemplateDraft.make(weekday: 9, span: MinuteSpan(start: 1430, end: 1440))
        #expect(drawn.weekdays == [7])
        #expect(drawn.startMinute == min(1430, 1440 - NewTaskTokens.minDuration))
        #expect(drawn.endMinute == 1440)
    }

    @Test("Проблемы черновика: пустое название, нет дней, конец раньше начала")
    func draftProblems() {
        var draft = TemplateDraft.make(weekday: 1)
        #expect(draft.problem == .emptyTitle)
        draft.title = "  Зал "
        #expect(draft.canSave)
        draft.weekdays = []
        #expect(draft.problem == .noWeekdays)
        draft.weekdays = [2]
        draft.endMinute = draft.startMinute
        #expect(draft.problem == .endBeforeStart)
        draft.isAllDay = true
        #expect(draft.canSave)
        let made = draft.spec(id: UUID(), createdAt: day(2027, 1, 1))
        #expect(made.title == "Зал")
        #expect(made.isAllDay)
        #expect(made.startMinute == nil)
    }

    @Test("Черновик из шаблона и обратно сохраняет поля")
    func draftRoundTrip() {
        let original = spec(category: UUID())
        let back = TemplateDraft.make(from: original).spec(id: original.id, createdAt: original.createdAt)
        #expect(back == original)
    }

    // MARK: Пересборка

    @Test("Правка шаблона меняет только будущие незавершённые экземпляры")
    func syncOnlyFuturePending() {
        var template = spec(weekdays: [1, 2, 3, 4, 5, 6, 7])
        let now = day(2027, 1, 4, 12, 0)
        let past = TemplateInstanceSnapshot(id: UUID(), day: day(2027, 1, 4), start: day(2027, 1, 4, 9, 0), status: .pending)
        let done = TemplateInstanceSnapshot(id: UUID(), day: day(2027, 1, 5), start: day(2027, 1, 5, 18, 0), status: .done)
        let future = TemplateInstanceSnapshot(id: UUID(), day: day(2027, 1, 6), start: day(2027, 1, 6, 18, 0), status: .pending)
        template.startMinute = 7 * 60
        template.endMinute = 8 * 60
        let plan = TemplateSync.plan(template: template, instances: [past, done, future], overrides: [],
                                     now: now, calendar: testCalendar)
        #expect(plan.deletions.isEmpty)
        #expect(plan.updates.keys.sorted { $0.uuidString < $1.uuidString } == [future.id])
        #expect(plan.updates[future.id]?.start == day(2027, 1, 6, 7, 0))
    }

    @Test("Убранный день недели, выключение и удаление шаблона убирают будущие экземпляры")
    func syncDeletions() {
        let now = day(2027, 1, 4, 8, 0)
        let wednesday = TemplateInstanceSnapshot(id: UUID(), day: day(2027, 1, 6), start: day(2027, 1, 6, 18, 0), status: .pending)
        let friday = TemplateInstanceSnapshot(id: UUID(), day: day(2027, 1, 8), start: day(2027, 1, 8, 18, 0), status: .pending)
        let noWednesday = TemplateSync.plan(template: spec(weekdays: [1, 5]), instances: [wednesday, friday],
                                            overrides: [], now: now, calendar: testCalendar)
        #expect(noWednesday.deletions == [wednesday.id])
        #expect(noWednesday.updates[friday.id] != nil)
        let off = TemplateSync.plan(template: spec(active: false), instances: [wednesday, friday],
                                    overrides: [], now: now, calendar: testCalendar)
        #expect(off.deletions == [wednesday.id, friday.id])
        let removed = TemplateSync.plan(template: nil, instances: [wednesday], overrides: [], now: now,
                                        calendar: testCalendar)
        #expect(removed.deletions == [wednesday.id])
    }

    @Test("Правка дня переживает правку шаблона")
    func syncKeepsOverride() {
        let template = spec(weekdays: [3])
        let wednesday = TemplateInstanceSnapshot(id: UUID(), day: day(2027, 1, 6), start: day(2027, 1, 6, 20, 0), status: .pending)
        let override = OverrideSpec(templateID: template.id, date: day(2027, 1, 6), action: .modify,
                                    title: nil, startMinute: 20 * 60, endMinute: 21 * 60)
        let plan = TemplateSync.plan(template: template, instances: [wednesday], overrides: [override],
                                     now: day(2027, 1, 4), calendar: testCalendar)
        #expect(plan.updates[wednesday.id]?.start == day(2027, 1, 6, 20, 0))
        #expect(plan.updates[wednesday.id]?.end == day(2027, 1, 6, 21, 0))
    }

    // MARK: Один день

    @Test("Действия экземпляра: будущий, отменённый, прошлый, выполненный")
    func instanceActions() {
        let now = day(2027, 1, 4, 12, 0)
        #expect(TemplateInstanceAction.available(status: .pending, day: day(2027, 1, 4), now: now,
                                                 calendar: testCalendar) == [.editDay, .skip, .cancel])
        #expect(TemplateInstanceAction.available(status: .cancelled, day: day(2027, 1, 5), now: now,
                                                 calendar: testCalendar) == [.restore])
        #expect(TemplateInstanceAction.available(status: .pending, day: day(2027, 1, 3), now: now,
                                                 calendar: testCalendar).isEmpty)
        #expect(TemplateInstanceAction.available(status: .done, day: day(2027, 1, 5), now: now,
                                                 calendar: testCalendar).isEmpty)
    }

    @Test("Отличия от шаблона: только изменённые поля")
    func overrideDifference() {
        let template = spec()
        let same = TemplateOverrideFields.difference(template: template, title: " Зал ",
                                                     span: MinuteSpan(start: 18 * 60, end: 19 * 60))
        #expect(same.isEmpty)
        let moved = TemplateOverrideFields.difference(template: template, title: "Бассейн",
                                                      span: MinuteSpan(start: 18 * 60, end: 20 * 60))
        #expect(moved.title == "Бассейн")
        #expect(moved.startMinute == nil)
        #expect(moved.endMinute == 20 * 60)
    }

    @Test("Правила переопределения: правка, отмена, возврат")
    func overrideRules() {
        let fields = TemplateOverrideFields(title: "Бассейн", startMinute: nil, endMinute: nil)
        #expect(TemplateOverrideRule.afterEdit(current: nil, fields: fields) == .upsert(.modify, fields))
        #expect(TemplateOverrideRule.afterEdit(current: .modify, fields: TemplateOverrideFields()) == .remove)
        #expect(TemplateOverrideRule.afterEdit(current: .cancel, fields: fields) == .upsert(.cancel, fields))
        #expect(TemplateOverrideRule.afterCancel(fields: TemplateOverrideFields()) == .upsert(.cancel, TemplateOverrideFields()))
        #expect(TemplateOverrideRule.afterRestore(fields: TemplateOverrideFields()) == .remove)
    }

    // MARK: «Моя неделя»

    @Test("«Моя неделя»: задачи дня по времени, точки категорий без повторов, опорный день")
    func weekLayout() {
        let sport = UUID()
        let study = UUID()
        let all = [spec("Зал", weekdays: [1], start: 18 * 60, category: sport),
                   spec("Английский", weekdays: [1], start: 8 * 60, end: 9 * 60, category: study),
                   spec("Бег", weekdays: [1], start: 7 * 60, end: 8 * 60, category: sport),
                   spec("Вода", weekdays: [1], start: nil, end: nil),
                   spec("Выкл", weekdays: [1], start: 6 * 60, end: 7 * 60, category: UUID(), active: false),
                   spec("Вторник", weekdays: [2])]
        #expect(WeekTemplateLayout.templates(all, weekday: 1).map(\.title) == ["Вода", "Выкл", "Бег", "Английский", "Зал"])
        #expect(WeekTemplateLayout.dotCategories(all, weekday: 1) == [nil, sport, study])
        #expect(WeekTemplateLayout.referenceDay(weekday: 3, now: day(2027, 1, 1, 21, 0), calendar: testCalendar)
                == day(2026, 12, 30))
        #expect(WeekTemplateLayout.initialWeekday(now: day(2027, 1, 1), calendar: testCalendar) == 5)
    }
}

/// Шаблон в SwiftData: генерация, правка, пропуск и отмена дня (§3, §5.1).
@Suite("Шаблон недели: хранилище")
@MainActor
struct TemplateStoreTests {

    private func instances(_ context: ModelContext) throws -> [TaskItem] {
        try context.fetch(FetchDescriptor<TaskItem>()).filter { $0.source == .template }
            .sorted { $0.start < $1.start }
    }

    @Test("Новый шаблон создаёт задачи на 14 дней вперёд, правка переносит будущие")
    func saveAndEdit() throws {
        let context = OrbitModelContainer.memory().mainContext
        let now = day(2027, 1, 4, 12, 0) // понедельник
        var draft = TemplateDraft.make(weekday: 1, span: MinuteSpan(start: 9 * 60, end: 10 * 60))
        draft.title = "Планёрка"
        draft.weekdays = [1, 3]
        let id = TemplateStore.save(draft, now: now, in: context, calendar: testCalendar)
        let created = try instances(context)
        #expect(created.count == 4) // 4, 6, 11, 13 января
        #expect(created.first?.start == day(2027, 1, 4, 9, 0))

        draft.startMinute = 11 * 60
        draft.endMinute = 12 * 60
        TemplateStore.save(draft, id: id, now: now, in: context, calendar: testCalendar)
        let edited = try instances(context)
        #expect(edited.count == 4)
        #expect(edited.first?.start == day(2027, 1, 4, 9, 0)) // сегодня уже прошло: не трогаем
        #expect(edited.dropFirst().allSatisfy { testCalendar.minuteOfDay($0.start) == 11 * 60 })
    }

    @Test("Пропуск дня не создаётся снова; правка дня и отмена пишутся в переопределение")
    func skipEditCancel() throws {
        let context = OrbitModelContainer.memory().mainContext
        let now = day(2027, 1, 4, 8, 0)
        var draft = TemplateDraft.make(weekday: 1, span: MinuteSpan(start: 9 * 60, end: 10 * 60))
        draft.title = "Зал"
        draft.weekdays = [1, 2, 3, 4, 5, 6, 7]
        let id = TemplateStore.save(draft, now: now, in: context, calendar: testCalendar)
        let tasks = try instances(context)
        #expect(tasks.count == 14)

        TemplateStore.skip(tasks[0].id, in: context, calendar: testCalendar)
        TemplateStore.ensureInstances(from: day(2027, 1, 4), to: day(2027, 1, 5), now: now, in: context,
                                      calendar: testCalendar)
        #expect(try instances(context).count == 13)

        let tuesday = tasks[1]
        TemplateStore.editDay(tuesday.id, title: "Бассейн", span: MinuteSpan(start: 20 * 60, end: 21 * 60),
                              in: context, calendar: testCalendar)
        TemplateStore.cancel(tasks[2].id, in: context, calendar: testCalendar)
        let overrides = try context.fetch(FetchDescriptor<TemplateOverride>()).sorted { $0.date < $1.date }
        #expect(overrides.map(\.action) == [.skip, .modify, .cancel])
        #expect(overrides[1].modifiedTitle == "Бассейн")
        #expect(overrides[1].modifiedStartMinute == 20 * 60)

        draft.title = "Тренировка"
        TemplateStore.save(draft, id: id, now: now, in: context, calendar: testCalendar)
        #expect(tuesday.title == "Бассейн")
        #expect(tuesday.start == day(2027, 1, 5, 20, 0))
        #expect(tasks[2].status == .cancelled)
        #expect(tasks[3].title == "Тренировка")

        TemplateStore.restore(tasks[2].id, in: context, calendar: testCalendar)
        #expect(try context.fetch(FetchDescriptor<TemplateOverride>()).count == 2)
        #expect(tasks[2].status == .pending)
        #expect(tasks[2].title == "Тренировка") // шаблон изменился, пока день был отменён
    }

    @Test("Удаление шаблона убирает будущие задачи и переопределения, выполненные остаются")
    func deleteTemplate() throws {
        let context = OrbitModelContainer.memory().mainContext
        let now = day(2027, 1, 4, 8, 0)
        var draft = TemplateDraft.make(weekday: 1)
        draft.title = "Чтение"
        draft.weekdays = [1, 2]
        let id = TemplateStore.save(draft, now: now, in: context, calendar: testCalendar)
        let tasks = try instances(context)
        tasks[0].status = .done
        TemplateStore.skip(tasks[1].id, in: context, calendar: testCalendar)
        TemplateStore.delete(id, now: now, in: context, calendar: testCalendar)
        #expect(try instances(context).map(\.id) == [tasks[0].id])
        #expect(try context.fetch(FetchDescriptor<TemplateOverride>()).isEmpty)
        #expect(try context.fetch(FetchDescriptor<TaskTemplate>()).isEmpty)
    }
}
