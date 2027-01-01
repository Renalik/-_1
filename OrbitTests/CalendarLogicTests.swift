import Foundation
import Testing
@testable import Orbit

/// 4 января 2027 — понедельник; январь 2027 начинается в пятницу, февраль в понедельник, август в воскресенье.
@Suite("Календарь: листание недель, сетка месяца, точки, шкала дня, автоскролл")
struct CalendarLogicTests {

    // MARK: Листание недель

    @Test("Неделя с понедельника; смещение недели для любого дня, включая воскресенье")
    func weekPagingOffsets() {
        let paging = WeekPaging(today: day(2027, 1, 6, 15, 0), span: 2, calendar: testCalendar)
        #expect(paging.monday(at: 0) == day(2027, 1, 4))
        #expect(paging.monday(at: 1) == day(2027, 1, 11))
        #expect(paging.monday(at: -1) == day(2026, 12, 28))
        #expect(paging.days(at: 0) == (4...10).map { day(2027, 1, $0) })
        #expect(paging.offset(of: day(2027, 1, 10, 23, 59)) == 0)
        #expect(paging.offset(of: day(2027, 1, 11)) == 1)
        #expect(paging.offset(of: day(2027, 1, 3, 12, 0)) == -1)
        #expect(paging.offsets == -2...2)
    }

    @Test("Листание не уходит за пределы окна и сохраняет день недели")
    func weekPagingClamp() {
        let paging = WeekPaging(today: day(2027, 1, 6), span: 2, calendar: testCalendar)
        #expect(paging.contains(day(2027, 1, 18)))
        #expect(!paging.contains(day(2027, 1, 25)))
        #expect(paging.clamped(day(2027, 2, 1)) == day(2027, 1, 24))
        #expect(paging.clamped(day(2026, 12, 1)) == day(2026, 12, 21))
        #expect(paging.clamped(day(2027, 1, 7, 15, 0)) == day(2027, 1, 7))
        #expect(paging.day(day(2027, 1, 6), movedTo: 1) == day(2027, 1, 13))
        #expect(paging.day(day(2027, 1, 6), movedTo: -1) == day(2026, 12, 30))
        #expect(paging.day(day(2027, 1, 6), movedTo: 5) == day(2027, 1, 20))
    }

    // MARK: Сетка месяца

    @Test("Сетка месяца: полные недели с понедельника, 4–6 строк")
    func monthGridShape() {
        let january = MonthGrid.make(containing: day(2027, 1, 20), calendar: testCalendar)
        #expect(january.month == day(2027, 1, 1))
        #expect(january.weeks.count == 5)
        #expect(january.weeks.allSatisfy { $0.count == 7 })
        #expect(january.weeks.first?.first == day(2026, 12, 28))
        #expect(january.weeks.last?.last == day(2027, 1, 31))

        let february = MonthGrid.make(containing: day(2027, 2, 10), calendar: testCalendar)
        #expect(february.weeks.count == 4)
        #expect(february.weeks.first?.first == day(2027, 2, 1))

        let august = MonthGrid.make(containing: day(2027, 8, 15), calendar: testCalendar)
        #expect(august.weeks.count == 6)
        #expect(august.weeks.first?.first == day(2027, 7, 26))
    }

    @Test("Сдвиг месяца с 31-го числа и принадлежность дня месяцу")
    func monthGridShift() {
        #expect(MonthGrid.shiftMonth(day(2027, 1, 31), by: 1, calendar: testCalendar) == day(2027, 2, 1))
        #expect(MonthGrid.shiftMonth(day(2027, 1, 15), by: -1, calendar: testCalendar) == day(2026, 12, 1))
        let january = MonthGrid.make(containing: day(2027, 1, 1), calendar: testCalendar)
        #expect(!january.contains(day(2026, 12, 28), calendar: testCalendar))
        #expect(january.contains(day(2027, 1, 31, 23, 0), calendar: testCalendar))
    }

    // MARK: Точки-индикаторы

    @Test("Точки: весь день первым, потом по началу; без повторов, отменённые не считаются, не больше трёх")
    func dayIndicators() {
        let a = UUID(), b = UUID(), c = UUID(), d = UUID(), e = UUID()
        func input(_ dayNumber: Int, _ hour: Int, _ category: UUID?, allDay: Bool = false,
                   cancelled: Bool = false) -> DayIndicatorInput {
            DayIndicatorInput(day: day(2027, 1, dayNumber), start: day(2027, 1, dayNumber, hour, 0),
                              isAllDay: allDay, categoryID: category, isCancelled: cancelled)
        }
        let dots = DayIndicators.make([
            input(4, 9, b), input(4, 8, a), input(4, 12, a), input(4, 7, d, cancelled: true),
            input(4, 0, c, allDay: true), input(4, 13, nil), input(4, 14, e),
            input(5, 11, a), input(5, 10, nil),
        ], calendar: testCalendar)
        #expect(dots[day(2027, 1, 4)] == [c, a, b])
        #expect(dots[day(2027, 1, 5)] == [nil, a])
        #expect(dots[day(2027, 1, 6)] == nil)
    }

    @Test("Только отменённые задачи — точек нет")
    func dayIndicatorsCancelledOnly() {
        let dots = DayIndicators.make([
            DayIndicatorInput(day: day(2027, 1, 4), start: day(2027, 1, 4, 9, 0), isAllDay: false,
                              categoryID: UUID(), isCancelled: true),
        ], calendar: testCalendar)
        #expect(dots.isEmpty)
    }

    // MARK: Подписи

    @Test("Подписи на языке приложения: день недели и месяц с заглавной")
    func calendarText() {
        let ru = Locale(identifier: "ru_RU"), en = Locale(identifier: "en_US")
        #expect(CalendarText.shortWeekday(1, locale: ru, calendar: testCalendar) == "Пн")
        #expect(CalendarText.shortWeekday(7, locale: en, calendar: testCalendar) == "Sun")
        #expect(CalendarText.monthTitle(day(2027, 1, 4), locale: ru, calendar: testCalendar) == "Январь 2027")
        #expect(CalendarText.monthTitle(day(2027, 1, 4), locale: en, calendar: testCalendar) == "January 2027")
    }

    // MARK: Шкала дня

    @Test("Высота часа щипком ограничена 40…120")
    func timelineClamp() {
        #expect(TimelineScale.clamped(10) == 40)
        #expect(TimelineScale.clamped(200) == 120)
        #expect(TimelineScale.clamped(64) == 64)
    }

    @Test("Минуты ↔ точки шкалы, высота содержимого, минимальная высота в минутах")
    func timelineGeometry() {
        let scale = TimelineScale(hourHeight: 60, inset: 10)
        #expect(scale.contentHeight == 1460)
        #expect(scale.y(forMinute: 90) == 100)
        #expect(scale.minute(forY: 100) == 90)
        #expect(scale.minute(forY: -50) == 0)
        #expect(scale.minute(forY: 5000) == 1440)
        #expect(scale.minutes(forHeight: 22.5) == 23)
    }

    @Test("Смещение прокрутки: минута на четверти окна, в пределах содержимого; щипок держит точку")
    func timelineScroll() {
        let scale = TimelineScale(hourHeight: 60, inset: 10)
        #expect(scale.scrollOffset(toShow: 600, viewportHeight: 400) == 510)
        #expect(scale.scrollOffset(toShow: 0, viewportHeight: 400) == 0)
        #expect(scale.scrollOffset(toShow: 1440, viewportHeight: 400) == 1060)
        #expect(scale.scrollOffset(keeping: 600, atViewportY: 200, viewportHeight: 400) == 410)
        #expect(scale.clampedOffset(100, viewportHeight: 2000) == 0)
    }

    @Test("Подписи часов в 24- и 12-часовом формате")
    func hourLabels() {
        #expect(TimelineScale.hourLabel(7, use24Hour: true) == "07:00")
        #expect(TimelineScale.hourLabel(24, use24Hour: true) == "24:00")
        #expect(TimelineScale.hourLabel(0, use24Hour: false) == "12 AM")
        #expect(TimelineScale.hourLabel(13, use24Hour: false) == "1 PM")
        #expect(TimelineScale.hourLabel(24, use24Hour: false) == "12 AM")
    }

    @Test("Отрезок задачи в дне: через полночь режется, конец в 24:00 — до конца дня")
    func timelineSpan() {
        let jan4 = day(2027, 1, 4)
        let plain = TimelineSpan.make(start: day(2027, 1, 4, 9, 0), end: day(2027, 1, 4, 10, 30),
                                      day: jan4, calendar: testCalendar)
        #expect(plain == TimelineSpan(startMinute: 540, endMinute: 630))
        #expect(plain?.duration == 90)

        let overnightStart = day(2027, 1, 3, 23, 0), overnightEnd = day(2027, 1, 4, 1, 0)
        #expect(TimelineSpan.make(start: overnightStart, end: overnightEnd, day: jan4, calendar: testCalendar)
                == TimelineSpan(startMinute: 0, endMinute: 60))
        #expect(TimelineSpan.make(start: overnightStart, end: overnightEnd, day: day(2027, 1, 3), calendar: testCalendar)
                == TimelineSpan(startMinute: 1380, endMinute: 1440))

        let lateStart = day(2027, 1, 4, 22, 0), midnight = day(2027, 1, 5)
        #expect(TimelineSpan.make(start: lateStart, end: midnight, day: jan4, calendar: testCalendar)
                == TimelineSpan(startMinute: 1320, endMinute: 1440))
        #expect(TimelineSpan.make(start: lateStart, end: midnight, day: midnight, calendar: testCalendar) == nil)
        #expect(TimelineSpan.make(start: day(2027, 1, 6, 9, 0), end: day(2027, 1, 6, 10, 0),
                                  day: jan4, calendar: testCalendar) == nil)
    }

    // MARK: Пересечения

    private func item(_ start: Int, _ end: Int) -> TimelineLayout.Item {
        TimelineLayout.Item(id: UUID(), span: TimelineSpan(startMinute: start, endMinute: end))
    }

    @Test("Задачи встык — одна колонка, пересекающиеся — рядом")
    func layoutBasics() {
        let a = item(540, 600), b = item(600, 660)
        let apart = TimelineLayout.slots(for: [a, b])
        #expect(apart[a.id] == TimelineSlot(column: 0, span: 1, columnCount: 1))
        #expect(apart[b.id] == TimelineSlot(column: 0, span: 1, columnCount: 1))

        let c = item(540, 600), d = item(570, 630)
        let side = TimelineLayout.slots(for: [d, c])
        #expect(side[c.id] == TimelineSlot(column: 0, span: 1, columnCount: 2))
        #expect(side[d.id] == TimelineSlot(column: 1, span: 1, columnCount: 2))
        #expect(TimelineLayout.slots(for: []).isEmpty)
    }

    @Test("Блок растягивается вправо, если соседняя колонка свободна на его время")
    func layoutExpansion() {
        let a = item(540, 660), b = item(560, 600), c = item(580, 620), d = item(620, 660)
        let slots = TimelineLayout.slots(for: [a, b, c, d])
        #expect(slots[a.id] == TimelineSlot(column: 0, span: 1, columnCount: 3))
        #expect(slots[b.id] == TimelineSlot(column: 1, span: 1, columnCount: 3))
        #expect(slots[c.id] == TimelineSlot(column: 2, span: 1, columnCount: 3))
        #expect(slots[d.id] == TimelineSlot(column: 1, span: 2, columnCount: 3))
        let fraction = TimelineSlot(column: 1, span: 2, columnCount: 4).fraction
        #expect(fraction.x == 0.25)
        #expect(fraction.width == 0.5)
    }

    @Test("Короткая задача пересекается по видимой высоте блока")
    func layoutMinimumHeight() {
        let a = item(540, 545), b = item(550, 600)
        #expect(TimelineLayout.slots(for: [a, b])[b.id]?.columnCount == 1)
        let tall = TimelineLayout.slots(for: [a, b], minimumMinutes: 20)
        #expect(tall[a.id] == TimelineSlot(column: 0, span: 1, columnCount: 2))
        #expect(tall[b.id] == TimelineSlot(column: 1, span: 1, columnCount: 2))
    }

    // MARK: Автоскролл

    @Test("Автоскролл: сегодня к «сейчас», другой день к первой задаче, пустой к 08:00")
    func autoscroll() {
        let now = day(2027, 1, 4, 14, 30)
        #expect(TimelineAutoscroll.minute(day: day(2027, 1, 4), now: now, firstStartMinute: 600,
                                          calendar: testCalendar) == 870)
        #expect(TimelineAutoscroll.minute(day: day(2027, 1, 5), now: now, firstStartMinute: 600,
                                          calendar: testCalendar) == 600)
        #expect(TimelineAutoscroll.minute(day: day(2027, 1, 3), now: now, firstStartMinute: nil,
                                          calendar: testCalendar) == 480)
    }

    // MARK: «+» на выбранном дне

    @Test("«+»: сегодня — ближайшие 15 минут, будущий день — с 09:00, прошедший — на сегодня")
    func draftForSelectedDay() {
        let now = day(2027, 1, 4, 14, 7)
        let today = NewTaskDraft.makeDefault(day: day(2027, 1, 4), now: now, calendar: testCalendar)
        #expect(today.day == day(2027, 1, 4))
        #expect(today.startMinute == 855)
        #expect(today.endMinute == 915)

        let future = NewTaskDraft.makeDefault(day: day(2027, 1, 6, 18, 0), now: now, calendar: testCalendar)
        #expect(future.day == day(2027, 1, 6))
        #expect(future.startMinute == 540)
        #expect(future.endMinute == 600)

        let past = NewTaskDraft.makeDefault(day: day(2027, 1, 2), now: now, calendar: testCalendar)
        #expect(past == today)
    }
}
