import CoreGraphics
import Foundation
import SwiftData
import Testing
@testable import Orbit

/// 4 января 2027 — понедельник. Время в минутах от начала дня: 540 = 09:00.
@Suite("Шкала дня: привязка к сетке, перенос, длительность, создание протяжкой, автопрокрутка")
struct TimelineDragTests {

    // MARK: Привязка к сетке

    @Test("Привязка к 5 минутам: ближайшая отметка, половина шага вверх")
    func snapToFiveMinutes() {
        #expect(TimelineSnap.snap(0) == 0)
        #expect(TimelineSnap.snap(2.4) == 0)
        #expect(TimelineSnap.snap(2.5) == 5)
        #expect(TimelineSnap.snap(7.4) == 5)
        #expect(TimelineSnap.snap(7.5) == 10)
        #expect(TimelineSnap.snap(62) == 60)
        #expect(TimelineSnap.snap(1437.6) == 1440)
        #expect(ScheduleTokens.snapStep == 5)
    }

    @Test("Другой шаг сетки и нулевой шаг")
    func snapOtherSteps() {
        #expect(TimelineSnap.snap(22, step: 15) == 15)
        #expect(TimelineSnap.snap(23, step: 15) == 30)
        #expect(TimelineSnap.snap(37.4, step: 0) == 37)
    }

    // MARK: Перенос

    @Test("Перенос сохраняет длительность и встаёт на сетку; щелчок только на смене шага")
    func moveKeepsDuration() {
        let id = UUID()
        var drag = TimelineDrag.begin(.move(id: id), original: MinuteSpan(start: 540, end: 600), at: 550)
        #expect(drag.span == MinuteSpan(start: 540, end: 600))
        #expect(!drag.hasChanges)

        #expect(drag.update(to: 563))            // +13 мин → 09:13 → 09:15
        #expect(drag.span == MinuteSpan(start: 555, end: 615))
        #expect(!drag.update(to: 564))           // +14 мин → та же отметка, щелчка нет
        #expect(drag.update(to: 520))            // −30 мин
        #expect(drag.span == MinuteSpan(start: 510, end: 570))
        #expect(drag.hasChanges)
        #expect(drag.kind.taskID == id)
    }

    @Test("Перенос не выходит за пределы дня")
    func moveClampsToDay() {
        var drag = TimelineDrag.begin(.move(id: UUID()), original: MinuteSpan(start: 540, end: 600), at: 550)
        drag.update(to: 2000)
        #expect(drag.span == MinuteSpan(start: 1380, end: 1440))
        drag.update(to: -500)
        #expect(drag.span == MinuteSpan(start: 0, end: 60))
        drag.update(to: 550)
        #expect(!drag.hasChanges)
    }

    @Test("Задача не на сетке при переносе встаёт на ближайшую отметку")
    func moveSnapsOffGridStart() {
        var drag = TimelineDrag.begin(.move(id: UUID()), original: MinuteSpan(start: 543, end: 583), at: 560)
        drag.update(to: 570)                     // 09:03 + 10 мин = 09:13 → 09:15
        #expect(drag.span == MinuteSpan(start: 555, end: 595))
        #expect(drag.span.duration == 40)
    }

    // MARK: Длительность

    @Test("Нижний край меняет только конец, не короче минимума и не дальше 24:00")
    func resizeBottomEdge() {
        var drag = TimelineDrag.begin(.resize(id: UUID()), original: MinuteSpan(start: 540, end: 600), at: 600)
        drag.update(to: 622)
        #expect(drag.span == MinuteSpan(start: 540, end: 620))
        drag.update(to: 500)
        #expect(drag.span == MinuteSpan(start: 540, end: 545))
        drag.update(to: 2000)
        #expect(drag.span == MinuteSpan(start: 540, end: 1440))
    }

    @Test("Минимальная длительность больше шага сетки")
    func resizeRespectsMinDuration() {
        var drag = TimelineDrag.begin(.resize(id: UUID()), original: MinuteSpan(start: 540, end: 600), at: 600,
                                      minDuration: 15)
        drag.update(to: 530)
        #expect(drag.span == MinuteSpan(start: 540, end: 555))
    }

    // MARK: Создание протяжкой

    @Test("Долгий тап без протяжки: длительность по умолчанию от отметки касания")
    func createWithoutDrag() {
        let drag = TimelineDrag.begin(.create, at: 603)
        #expect(drag.original == MinuteSpan(start: 605, end: 605))
        #expect(drag.span == MinuteSpan(start: 605, end: 605 + NewTaskTokens.defaultDuration))
        #expect(drag.hasChanges)
        #expect(drag.kind.taskID == nil)
    }

    @Test("Протяжка вниз и вверх от касания; короткая — до минимума")
    func createByDragging() {
        var drag = TimelineDrag.begin(.create, at: 603)
        drag.update(to: 690)
        #expect(drag.span == MinuteSpan(start: 605, end: 690))
        drag.update(to: 558)
        #expect(drag.span == MinuteSpan(start: 560, end: 605))
        drag.update(to: 611)
        #expect(drag.span == MinuteSpan(start: 605, end: 610))

        var longer = TimelineDrag.begin(.create, at: 605, minDuration: 15)
        longer.update(to: 610)
        #expect(longer.span == MinuteSpan(start: 605, end: 620))
        longer.update(to: 600)
        #expect(longer.span == MinuteSpan(start: 590, end: 605))
    }

    @Test("Создание у конца дня не выходит за 24:00")
    func createNearMidnight() {
        var drag = TimelineDrag.begin(.create, at: 1430)
        #expect(drag.span == MinuteSpan(start: 1380, end: 1440))
        drag.update(to: 1500)
        #expect(drag.span == MinuteSpan(start: 1430, end: 1440))
        drag.update(to: -20)
        #expect(drag.span == MinuteSpan(start: 0, end: 1430))
    }

    // MARK: Пересчёт времени

    @Test("Минуты в даты: 24:00 — полночь следующего дня")
    func minutesToDates() {
        let dates = TimelineDrag.dates(for: MinuteSpan(start: 1380, end: 1440), on: day(2027, 1, 4),
                                       calendar: testCalendar)
        #expect(dates.start == day(2027, 1, 4, 23, 0))
        #expect(dates.end == day(2027, 1, 5))
        let morning = TimelineDrag.dates(for: MinuteSpan(start: 555, end: 615), on: day(2027, 1, 4),
                                         calendar: testCalendar)
        #expect(morning.start == day(2027, 1, 4, 9, 15))
        #expect(morning.end == day(2027, 1, 4, 10, 15))
    }

    @Test("Сдвиг для VoiceOver: целиком и внутри дня")
    func shiftedForAccessibility() {
        #expect(TimelineDrag.shifted(MinuteSpan(start: 540, end: 600), by: 15) == MinuteSpan(start: 555, end: 615))
        #expect(TimelineDrag.shifted(MinuteSpan(start: 1400, end: 1440), by: 15) == MinuteSpan(start: 1400, end: 1440))
        #expect(TimelineDrag.shifted(MinuteSpan(start: 0, end: 30), by: -15) == MinuteSpan(start: 0, end: 30))
    }

    @Test("Окно из протяжки в черновик: обрезка по дню, прошлый день — как «+»")
    func draftFromSpan() {
        let now = day(2027, 1, 4, 12, 0)
        let future = NewTaskDraft.make(day: day(2027, 1, 5), span: MinuteSpan(start: 1430, end: 1500),
                                       now: now, calendar: testCalendar)
        #expect(future.startMinute == 1430)
        #expect(future.endMinute == 1440)
        let edge = NewTaskDraft.make(day: day(2027, 1, 5), span: MinuteSpan(start: 1440, end: 1440),
                                     now: now, calendar: testCalendar)
        #expect(edge.startMinute == 1440 - NewTaskTokens.minDuration)
        #expect(edge.endMinute == 1440)

        let past = NewTaskDraft.make(day: day(2027, 1, 3), span: MinuteSpan(start: 600, end: 660),
                                     now: now, calendar: testCalendar)
        let fallback = NewTaskDraft.makeDefault(day: day(2027, 1, 3), now: now, calendar: testCalendar)
        #expect(past.day == fallback.day)
        #expect(past.startMinute == fallback.startMinute)
    }

    // MARK: Автопрокрутка и попадание

    @Test("Автопрокрутка у краёв: скорость растёт к краю, в середине стоит")
    func edgeScrollVelocity() {
        let v = { (y: CGFloat) in
            TimelineEdgeScroll.velocity(fingerY: y, visibleTop: 1000, visibleBottom: 1800, zone: 56, maxSpeed: 900)
        }
        #expect(v(1400) == 0)
        #expect(v(1000) == -900)
        #expect(v(1028) == -450)
        #expect(v(1800) == 900)
        #expect(v(1772) == 450)
        #expect(v(2000) == 900)
        #expect(v(900) == -900)
        // Низкая шкала: зона не больше трети высоты.
        #expect(TimelineEdgeScroll.velocity(fingerY: 15, visibleTop: 0, visibleBottom: 90,
                                            zone: 56, maxSpeed: 900) == -450)
        #expect(TimelineEdgeScroll.velocity(fingerY: 10, visibleTop: 0, visibleBottom: 0) == 0)
    }

    @Test("Куда попал палец: блок, нижний край, пусто, закреплённый блок")
    func hitTest() {
        let a = UUID(), b = UUID(), c = UUID()
        let blocks = [
            TimelinePlacedBlock(id: a, frame: CGRect(x: 0, y: 100, width: 200, height: 60), isMovable: true),
            TimelinePlacedBlock(id: b, frame: CGRect(x: 0, y: 300, width: 200, height: 30), isMovable: true),
            TimelinePlacedBlock(id: c, frame: CGRect(x: 0, y: 500, width: 200, height: 60), isMovable: false),
        ]
        #expect(TimelineHit.at(CGPoint(x: 50, y: 110), in: blocks, handleZone: 14) == .block(a))
        #expect(TimelineHit.at(CGPoint(x: 50, y: 145), in: blocks, handleZone: 14) == .block(a))
        #expect(TimelineHit.at(CGPoint(x: 50, y: 150), in: blocks, handleZone: 14) == .resizeHandle(a))
        #expect(TimelineHit.at(CGPoint(x: 50, y: 250), in: blocks, handleZone: 14) == .empty)
        // У низкого блока зона края — треть высоты (10 pt).
        #expect(TimelineHit.at(CGPoint(x: 50, y: 315), in: blocks, handleZone: 14) == .block(b))
        #expect(TimelineHit.at(CGPoint(x: 50, y: 322), in: blocks, handleZone: 14) == .resizeHandle(b))
        #expect(TimelineHit.at(CGPoint(x: 50, y: 520), in: blocks, handleZone: 14) == .locked(c))
        // Наложение: побеждает блок, нарисованный позже.
        let overlap = blocks + [TimelinePlacedBlock(id: c, frame: CGRect(x: 0, y: 90, width: 200, height: 40),
                                                    isMovable: true)]
        #expect(TimelineHit.at(CGPoint(x: 50, y: 110), in: overlap, handleZone: 14) == .block(c))
    }
}

/// Перенос на шкале в SwiftData и проверка пересечений (§5.5).
@Suite("Шкала дня: сохранение переноса и пересечения")
@MainActor
struct TimelineRescheduleStoreTests {

    private func makeTask(_ title: String, _ start: Int, _ end: Int, in context: ModelContext) -> TaskItem {
        let dayStart = day(2027, 1, 4)
        let task = TaskItem(title: title, categoryID: nil, date: dayStart,
                            start: testCalendar.date(on: dayStart, minute: start),
                            end: testCalendar.date(on: dayStart, minute: end))
        context.insert(task)
        return task
    }

    @Test("Перенос в занятое окно: лист пересечения без самой задачи; «Вернуть как было» возвращает")
    func rescheduleIntoConflictAndUndo() throws {
        let container = OrbitModelContainer.memory()
        let context = container.mainContext
        let a = makeTask("Чтение", 540, 600, in: context)
        let b = makeTask("Зал", 630, 690, in: context)
        try context.save()

        #expect(NewTaskStore.reschedule(a.id, to: MinuteSpan(start: 615, end: 675), in: context,
                                        calendar: testCalendar))
        #expect(a.start == day(2027, 1, 4, 10, 15))
        #expect(a.end == day(2027, 1, 4, 11, 15))

        let moved = try #require(NewTaskStore.busyTask(a.id, in: context, calendar: testCalendar))
        #expect(moved.span == MinuteSpan(start: 615, end: 675))
        let conflict = try #require(NewTaskStore.conflictContext(
            for: moved, kind: .edit(original: MinuteSpan(start: 540, end: 600)), day: day(2027, 1, 4),
            now: day(2027, 1, 3, 12, 0), in: context, calendar: testCalendar))
        #expect(conflict.newID == a.id)
        #expect(conflict.isEdit)
        #expect(conflict.draft == nil)
        #expect(conflict.otherCount == 0)
        #expect(conflict.options.conflict.id == b.id)
        #expect(conflict.dismissKey == "schedule.conflict.undo")

        NewTaskStore.resolveEdit(.cancelNew, taskID: a.id, original: MinuteSpan(start: 540, end: 600),
                                 in: context, calendar: testCalendar)
        #expect(a.start == day(2027, 1, 4, 9, 0))
        #expect(a.end == day(2027, 1, 4, 10, 0))
    }

    @Test("Перенос в свободное окно: пересечений нет; «Отменить ту» отменяет другую задачу")
    func rescheduleFreeAndCancelExisting() throws {
        let container = OrbitModelContainer.memory()
        let context = container.mainContext
        let a = makeTask("Чтение", 540, 600, in: context)
        let b = makeTask("Зал", 630, 690, in: context)
        try context.save()

        NewTaskStore.reschedule(a.id, to: MinuteSpan(start: 720, end: 780), in: context, calendar: testCalendar)
        let free = try #require(NewTaskStore.busyTask(a.id, in: context, calendar: testCalendar))
        #expect(NewTaskStore.conflictContext(for: free, kind: .edit(original: MinuteSpan(start: 540, end: 600)),
                                             day: day(2027, 1, 4), now: day(2027, 1, 3, 12, 0),
                                             in: context, calendar: testCalendar) == nil)

        NewTaskStore.resolveEdit(.cancelExisting(id: b.id), taskID: a.id, original: MinuteSpan(start: 540, end: 600),
                                 in: context, calendar: testCalendar)
        #expect(b.status == .cancelled)
        #expect(a.start == day(2027, 1, 4, 12, 0))
        #expect(!NewTaskStore.reschedule(UUID(), to: MinuteSpan(start: 0, end: 30), in: context,
                                         calendar: testCalendar))
    }
}
