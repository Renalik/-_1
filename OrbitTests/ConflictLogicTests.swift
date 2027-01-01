import Foundation
import SwiftData
import Testing
@testable import Orbit

private func busy(_ title: String, _ start: Int, _ end: Int, status: TaskStatus = .pending,
                  allDay: Bool = false, movable: Bool = true) -> BusyTask {
    BusyTask(id: UUID(), title: title, span: MinuteSpan(start: start, end: end), isAllDay: allDay,
             status: status, isMovable: movable)
}

private func template(_ title: String, weekdays: Set<Int>, _ start: Int?, _ end: Int?,
                      active: Bool = true) -> TemplateSpec {
    TemplateSpec(id: UUID(), title: title, categoryID: nil, weekdays: weekdays, startMinute: start,
                 endMinute: end, focusLinked: false, remindersOn: false, isActive: active,
                 createdAt: day(2026, 12, 1))
}

/// Лист «Пересечение» (§5.5, 3.4): поиск пересечений, свободные окна, объяснения, шаблон недели.
@Suite("Пересечения: края, окна, объяснения, шаблон")
struct ConflictLogicTests {

    @Test("Края: 14:00–15:00 и 15:00–16:00 не пересекаются, минута общего времени — уже пересечение")
    func edges() {
        let meeting = busy("Встреча", 14 * 60, 15 * 60)
        #expect(TaskConflictDetector.conflicts(for: MinuteSpan(start: 15 * 60, end: 16 * 60), in: [meeting]).isEmpty)
        #expect(TaskConflictDetector.conflicts(for: MinuteSpan(start: 13 * 60, end: 14 * 60), in: [meeting]).isEmpty)
        #expect(TaskConflictDetector.conflicts(for: MinuteSpan(start: 14 * 60 + 59, end: 16 * 60), in: [meeting]).count == 1)
        #expect(TaskConflictDetector.conflicts(for: MinuteSpan(start: 14 * 60 + 30, end: 14 * 60 + 30), in: [meeting]).isEmpty)
    }

    @Test("Время не занимают: весь день, выполненные, отменённые, пропущенные; частично выполненные занимают")
    func whatBlocksTime() {
        let span = MinuteSpan(start: 600, end: 660)
        let tasks = [busy("Весь день", 0, 0, allDay: true), busy("Готово", 600, 660, status: .done),
                     busy("Отменена", 600, 660, status: .cancelled), busy("Пропущена", 600, 660, status: .missed)]
        #expect(TaskConflictDetector.conflicts(for: span, in: tasks).isEmpty)
        let partial = busy("Частично", 630, 700, status: .partial)
        #expect(TaskConflictDetector.conflicts(for: span, in: tasks + [partial]).map(\.title) == ["Частично"])
    }

    @Test("Через полночь: хвост вчерашней задачи занимает начало дня, ровно до полуночи — ничего")
    func overMidnight() {
        let today = day(2027, 1, 5)
        let tail = BusyTask.clippedSpan(start: day(2027, 1, 4, 23, 0), end: day(2027, 1, 5, 1, 30),
                                        dayStart: today, calendar: testCalendar)
        #expect(tail == MinuteSpan(start: 0, end: 90))
        #expect(BusyTask.clippedSpan(start: day(2027, 1, 4, 22, 0), end: today, dayStart: today,
                                     calendar: testCalendar) == nil)
        #expect(BusyTask.clippedSpan(start: day(2027, 1, 5, 23, 0), end: day(2027, 1, 6, 2, 0), dayStart: today,
                                     calendar: testCalendar) == MinuteSpan(start: 23 * 60, end: 24 * 60))
    }

    @Test("Окна: по одному из каждого промежутка, ближайшие к задуманному; нет места — пусто")
    func slots() {
        let request = FreeSlotRequest(duration: 60, preferredStart: 10 * 60,
                                      busy: [MinuteSpan(start: 9 * 60, end: 11 * 60),
                                             MinuteSpan(start: 12 * 60, end: 18 * 60)],
                                      window: MinuteSpan(start: 8 * 60, end: 20 * 60), limit: 3)
        #expect(FreeSlotFinder.slots(for: request) == [MinuteSpan(start: 11 * 60, end: 12 * 60),
                                                      MinuteSpan(start: 8 * 60, end: 9 * 60),
                                                      MinuteSpan(start: 18 * 60, end: 19 * 60)])
        var full = request
        full.busy = [MinuteSpan(start: 8 * 60, end: 20 * 60)]
        #expect(FreeSlotFinder.slots(for: full).isEmpty)
    }

    @Test("Объяснение окна: привычное время, ближайшее, раньше, позже")
    func reasons() {
        let slot = MinuteSpan(start: 600, end: 660)
        #expect(SlotReason.make(slot: slot, preferredStart: 700, usualPercent: 85, isFirst: false) == .usualPercent(85))
        #expect(SlotReason.make(slot: slot, preferredStart: 700, usualPercent: 40, isFirst: true) == .nearest)
        #expect(SlotReason.make(slot: slot, preferredStart: 700, usualPercent: nil, isFirst: false) == .earlier(minutes: 100))
        #expect(SlotReason.make(slot: slot, preferredStart: 540, usualPercent: nil, isFirst: false) == .later(minutes: 60))
    }

    @Test("«Спросить ИИ» (алгоритм): не больше 3 окон, у каждого объяснение")
    func advisorReasons() {
        let request = FreeSlotRequest(duration: 30, preferredStart: 12 * 60,
                                      busy: [MinuteSpan(start: 11 * 60, end: 13 * 60),
                                             MinuteSpan(start: 14 * 60, end: 15 * 60),
                                             MinuteSpan(start: 16 * 60, end: 17 * 60)],
                                      window: MinuteSpan(start: 9 * 60, end: 20 * 60), limit: 5)
        let slots = AlgorithmicSlotAdvisor.suggest(for: request, history: [])
        #expect(slots.count == TaskConflictTokens.advisorMaxSlots)
        #expect(slots.first?.reason == .nearest)
        #expect(slots.dropFirst().allSatisfy { if case .nearest = $0.reason { false } else { true } })
    }

    @Test("Шаблон: пересекаются только задачи с общими днями недели; выключенные и «весь день» не мешают")
    func templateBusy() {
        let gym = template("Зал", weekdays: [1, 3], 18 * 60, 19 * 60)
        let friday = template("Пятница", weekdays: [5], 18 * 60, 19 * 60)
        let off = template("Выкл", weekdays: [1], 18 * 60, 19 * 60, active: false)
        let water = template("Вода", weekdays: [1], nil, nil)
        #expect(TemplateConflictFinder.busy(weekdays: [1], templates: [gym, friday, off, water], excluding: nil)
            .map(\.title) == ["Зал"])
        #expect(TemplateConflictFinder.busy(weekdays: [1, 3], templates: [gym], excluding: gym.id).isEmpty)
    }

    @Test("Шаблон: пересечение на общем дне, окна для своей и для существующей с учётом своей")
    func templateCheck() {
        let gym = template("Зал", weekdays: [1, 3], 18 * 60 + 30, 19 * 60 + 30)
        var draft = TemplateDraft.make(weekday: 1, span: MinuteSpan(start: 18 * 60, end: 19 * 60))
        draft.title = "Английский"
        let result = TemplateConflictFinder.check(draft, id: UUID(), templates: [gym])
        #expect(result?.options.conflict.id == gym.id)
        #expect(result?.options.newSlot == MinuteSpan(start: 17 * 60 + 30, end: 18 * 60 + 30))
        #expect(result?.options.existingSlot == MinuteSpan(start: 19 * 60, end: 20 * 60))

        draft.weekdays = [2]
        #expect(TemplateConflictFinder.check(draft, id: UUID(), templates: [gym]) == nil)
        draft.weekdays = [1]
        draft.isActive = false
        #expect(TemplateConflictFinder.check(draft, id: UUID(), templates: [gym]) == nil)
    }

    @Test("«Отменить одну»: подписи зависят от того, что проверяем")
    func cancelOneKeys() {
        let new = busy("Своя", 600, 660)
        let options = ConflictOptions(conflict: busy("Чужая", 630, 700), newSlot: nil, existingSlot: nil)
        let request = FreeSlotRequest(duration: 60, preferredStart: 600, busy: [], window: MinuteSpan(start: 0, end: 1440))
        func context(_ kind: ConflictContext.Kind) -> ConflictContext {
            ConflictContext(kind: kind, day: day(2027, 1, 4), new: new, otherCount: 0, options: options,
                            request: request, history: [])
        }
        let edit = context(.edit(original: MinuteSpan(start: 540, end: 600)))
        #expect(edit.cancelSubjectKey == "conflict.cancelOne.moved")
        #expect(edit.cancelExistingKey == "conflict.cancelOne.existing")
        let week = context(.template(TemplateDraft.make(weekday: 1), id: new.id, fromTimeline: false))
        #expect(week.cancelSubjectKey == "conflict.cancelOne.template")
        #expect(week.cancelExistingKey == "conflict.cancelOne.templateExisting")
    }
}

/// Пересечения в SwiftData: хвосты прошлого дня, шаблон недели.
@Suite("Пересечения: хранилище")
@MainActor
struct ConflictStoreTests {

    @Test("Хвост вчерашней задачи занят, но двигать его из листа нельзя")
    func previousDayTail() throws {
        let context = OrbitModelContainer.memory().mainContext
        let monday = day(2027, 1, 4)
        context.insert(TaskItem(title: "Ночная смена", categoryID: nil, date: monday,
                                start: day(2027, 1, 4, 22, 0), end: day(2027, 1, 5, 2, 0)))
        try context.save()
        let tuesday = day(2027, 1, 5)
        let tail = NewTaskStore.busyTasks(on: tuesday, in: context, calendar: testCalendar)
        #expect(tail.map(\.span) == [MinuteSpan(start: 0, end: 120)])
        #expect(tail.first?.isMovable == false)
        let new = BusyTask(id: UUID(), title: "Пробежка", span: MinuteSpan(start: 60, end: 120))
        let sheet = NewTaskStore.conflictContext(for: new, kind: .edit(original: MinuteSpan(start: 300, end: 360)),
                                                 day: tuesday, now: day(2027, 1, 1), in: context,
                                                 calendar: testCalendar)
        #expect(sheet?.options.conflict.title == "Ночная смена")
        #expect(sheet?.options.existingSlot == nil)
    }

    @Test("Шаблон: «Отменить одну» не сохраняет свою, «отменить существующую» выключает её, перенос существующей")
    func templateResolve() throws {
        let context = OrbitModelContainer.memory().mainContext
        let now = day(2027, 1, 4, 8, 0)
        var gym = TemplateDraft.make(weekday: 1, span: MinuteSpan(start: 18 * 60, end: 19 * 60))
        gym.title = "Зал"
        let gymID = TemplateStore.save(gym, now: now, in: context, calendar: testCalendar)

        var english = TemplateDraft.make(weekday: 1, span: MinuteSpan(start: 18 * 60 + 30, end: 19 * 60 + 30))
        english.title = "Английский"
        let sheet = try #require(TemplateStore.conflictContext(for: english, id: nil, fromTimeline: false, now: now,
                                                               in: context, calendar: testCalendar))
        #expect(sheet.options.conflict.id == gymID)
        #expect(testCalendar.isSameDay(sheet.day, day(2027, 1, 4)))
        guard case .template(_, let newID, _) = sheet.kind else { Issue.record("не шаблон"); return }

        #expect(TemplateStore.resolve(.cancelSubject, draft: english, id: newID, now: now, in: context,
                                      calendar: testCalendar) == false)
        #expect(try context.fetch(FetchDescriptor<TaskTemplate>()).count == 1)

        TemplateStore.resolve(.moveExisting(id: gymID, to: MinuteSpan(start: 20 * 60, end: 21 * 60)), draft: english,
                              id: newID, now: now, in: context, calendar: testCalendar)
        let templates = try context.fetch(FetchDescriptor<TaskTemplate>())
        #expect(templates.count == 2)
        #expect(templates.first { $0.id == gymID }?.startMinute == 20 * 60)
        #expect(TemplateStore.conflictContext(for: english, id: newID, fromTimeline: false, now: now, in: context,
                                              calendar: testCalendar) == nil)

        var late = TemplateDraft.make(weekday: 1, span: MinuteSpan(start: 20 * 60 + 30, end: 21 * 60))
        late.title = "Чтение"
        TemplateStore.resolve(.cancelExisting(id: gymID), draft: late, id: UUID(), now: now, in: context,
                              calendar: testCalendar)
        #expect(try context.fetch(FetchDescriptor<TaskTemplate>()).first { $0.id == gymID }?.isActive == false)
    }
}
