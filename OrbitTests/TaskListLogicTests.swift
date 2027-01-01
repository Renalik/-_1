import Foundation
import Testing
@testable import Orbit

@Suite("Список задач дня: статусы, порядок, время, стрик")
struct TaskListLogicTests {

    // MARK: Статусы (§4.5)

    @Test("«Выполнено» ставит время отметки, «Не выполнено» и «Сбросить» его убирают")
    func statusChanges() {
        let now = day(2027, 1, 4, 14, 5)
        let done = TaskStatusChange.applying(.done, at: now)
        #expect(done == TaskStatusChange(status: .done, partialPercent: nil, completedAt: now))
        let missed = TaskStatusChange.applying(.missed, at: now)
        #expect(missed == TaskStatusChange(status: .missed, partialPercent: nil, completedAt: nil))
        let reset = TaskStatusChange.applying(.reset, at: now)
        #expect(reset == TaskStatusChange(status: .pending, partialPercent: nil, completedAt: nil))
    }

    @Test("«Частично» зажимает процент в 5–95 с шагом 5")
    func partialClamp() {
        let now = day(2027, 1, 4, 9)
        #expect(TaskStatusChange.applying(.partial(40), at: now).partialPercent == 40)
        #expect(TaskStatusChange.applying(.partial(42), at: now).partialPercent == 40)
        #expect(TaskStatusChange.applying(.partial(0), at: now).partialPercent == 5)
        #expect(TaskStatusChange.applying(.partial(100), at: now).partialPercent == 95)
        #expect(TaskStatusChange.applying(.partial(60), at: now).completedAt == now)
        #expect(TaskStatusChange.applying(.partial(60), at: now).status == .partial)
    }

    @Test("Чекбокс: пустой → «Выполнено», любой отмеченный → «Сбросить»")
    func checkbox() {
        #expect(TaskStatusChange.checkboxAction(for: .pending) == .done)
        for status in [TaskStatus.done, .partial, .missed, .cancelled] {
            #expect(TaskStatusChange.checkboxAction(for: status) == .reset)
        }
    }

    // MARK: Порядок (§4.5)

    @Test("«Весь день» отдельно, остальное по времени, выполненные и отменённые — вниз, пропущенные — на месте")
    func layoutOrder() {
        let a = entry(9, .done, "Зарядка"), b = entry(10, .pending, "Почта"), c = entry(11, .missed, "Созвон")
        let d = entry(8, .cancelled, "Бег"), e = entry(12, .pending, "Обед")
        let allDay = entry(0, .pending, "День рождения", allDay: true)
        let layout = TaskListLayout.make([a, b, c, d, e, allDay])
        #expect(layout.allDay == [allDay.id])
        #expect(layout.timed == [b.id, c.id, e.id, d.id, a.id])
        #expect(!layout.isEmpty)
        #expect(TaskListLayout.make([]).isEmpty)
    }

    @Test("Только что отмеченная задача 0.4 с стоит на месте")
    func layoutHolding() {
        let a = entry(9, .done, "Зарядка"), b = entry(10, .pending, "Почта")
        #expect(TaskListLayout.make([a, b]).timed == [b.id, a.id])
        #expect(TaskListLayout.make([a, b], holding: [a.id]).timed == [a.id, b.id])
    }

    @Test("При одинаковом начале — по концу, потом по названию")
    func layoutTies() {
        let long = entry(9, .pending, "Б", endHour: 11), short = entry(9, .pending, "В", endHour: 10)
        let sameA = entry(9, .pending, "А", endHour: 10)
        #expect(TaskListLayout.make([long, short, sameA]).timed == [sameA.id, short.id, long.id])
    }

    // MARK: Время (§4.5)

    @Test("24-часовой формат: 14:00–15:30, конец в полночь — 24:00")
    func time24() {
        #expect(TaskTimeText.range(start: day(2027, 1, 4, 14), end: day(2027, 1, 4, 15, 30),
                                   use24Hour: true, calendar: testCalendar) == "14:00\u{2013}15:30")
        #expect(TaskTimeText.range(start: day(2027, 1, 4, 7, 5), end: day(2027, 1, 4, 8),
                                   use24Hour: true, calendar: testCalendar) == "07:05\u{2013}08:00")
        #expect(TaskTimeText.range(start: day(2027, 1, 4, 23), end: day(2027, 1, 5),
                                   use24Hour: true, calendar: testCalendar) == "23:00\u{2013}24:00")
    }

    @Test("12-часовой формат: AM/PM один раз, если общий")
    func time12() {
        #expect(TaskTimeText.range(start: day(2027, 1, 4, 14), end: day(2027, 1, 4, 15, 30),
                                   use24Hour: false, calendar: testCalendar) == "2:00\u{2013}3:30 PM")
        #expect(TaskTimeText.range(start: day(2027, 1, 4, 11, 30), end: day(2027, 1, 4, 12, 30),
                                   use24Hour: false, calendar: testCalendar) == "11:30 AM\u{2013}12:30 PM")
        #expect(TaskTimeText.range(start: day(2027, 1, 4, 0, 15), end: day(2027, 1, 4, 1),
                                   use24Hour: false, calendar: testCalendar) == "12:15\u{2013}1:00 AM")
        #expect(TaskTimeText.hour12(0) == 12)
        #expect(TaskTimeText.hour12(12) == 12)
        #expect(TaskTimeText.meridiem(24) == "AM")
    }

    // MARK: Стрик «с учётом сегодня» (§9)

    @Test("Сегодня дотянул до порога — стрик в шапке сразу +1")
    func previewCounts() {
        let engine = StreakEngine(calendar: testCalendar)
        var state = StreakSnapshot()
        state.current = 3
        state.best = 3
        state.lastCountedDate = day(2027, 1, 3)
        let now = day(2027, 1, 4, 15)
        let below = StreakPreview.make(state: state, todayOutcome: .percent(50), now: now, engine: engine)
        #expect(below == StreakPreview(count: 3, countsToday: false, isBroken: false))
        let reached = StreakPreview.make(state: state, todayOutcome: .percent(70), now: now, engine: engine)
        #expect(reached == StreakPreview(count: 4, countsToday: true, isBroken: false))
        let empty = StreakPreview.make(state: state, todayOutcome: .noTasks, now: now, engine: engine)
        #expect(empty.count == 3)
        #expect(!empty.countsToday)
    }

    @Test("Сегодня уже обработан — показываем как есть")
    func previewAlreadyCounted() {
        let engine = StreakEngine(calendar: testCalendar)
        var state = StreakSnapshot()
        state.current = 5
        state.lastCountedDate = day(2027, 1, 4)
        let preview = StreakPreview.make(state: state, todayOutcome: .percent(100),
                                         now: day(2027, 1, 4, 20), engine: engine)
        #expect(preview.count == 5)
        #expect(preview.countsToday)
    }

    @Test("Повод для хаптики — только переход «не засчитан → засчитан»")
    func levelUp() {
        let before = StreakPreview(count: 3, countsToday: false, isBroken: false)
        let after = StreakPreview(count: 4, countsToday: true, isBroken: false)
        #expect(StreakPreview.didLevelUp(from: before, to: after))
        #expect(!StreakPreview.didLevelUp(from: nil, to: after))
        #expect(!StreakPreview.didLevelUp(from: after, to: after))
        #expect(!StreakPreview.didLevelUp(from: after, to: before))
    }

    // MARK: Догоняющий подсчёт после полуночи (§9)

    @Test("Дни к подсчёту: после последнего засчитанного по вчера")
    func catchUpDays() {
        let engine = StreakEngine(calendar: testCalendar)
        let now = day(2027, 1, 4, 0, 10)
        #expect(engine.daysToEvaluate(lastCounted: day(2027, 1, 1), firstTaskDay: nil, now: now)
                == [day(2027, 1, 2), day(2027, 1, 3)])
        #expect(engine.daysToEvaluate(lastCounted: day(2027, 1, 3), firstTaskDay: nil, now: now).isEmpty)
        #expect(engine.daysToEvaluate(lastCounted: nil, firstTaskDay: day(2027, 1, 3, 9), now: now)
                == [day(2027, 1, 3)])
        #expect(engine.daysToEvaluate(lastCounted: nil, firstTaskDay: nil, now: now).isEmpty)
        #expect(engine.daysToEvaluate(lastCounted: nil, firstTaskDay: day(2027, 1, 4, 9), now: now).isEmpty)
    }

    @Test("Долгий перерыв — только последние `limit` дней")
    func catchUpLimit() {
        let engine = StreakEngine(calendar: testCalendar)
        let days = engine.daysToEvaluate(lastCounted: day(2026, 1, 1), firstTaskDay: nil,
                                         now: day(2027, 1, 4, 8), limit: 10)
        #expect(days.count == 10)
        #expect(days.last == day(2027, 1, 3))
        #expect(days.first == day(2026, 12, 25))
    }

    // MARK: Помощники

    private func entry(_ hour: Int, _ status: TaskStatus, _ title: String,
                       endHour: Int? = nil, allDay: Bool = false) -> TaskListEntry {
        TaskListEntry(id: UUID(), start: day(2027, 1, 4, hour), end: day(2027, 1, 4, endHour ?? hour + 1),
                      isAllDay: allDay, status: status, title: title)
    }
}
