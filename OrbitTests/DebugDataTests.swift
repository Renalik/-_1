#if DEBUG
import Foundation
import SwiftData
import Testing
@testable import Orbit

@Suite("Отладочные данные и сдвиг «сейчас»")
struct DebugDataTests {

    private let now = day(2026, 12, 29, 13, 10) // вторник
    private let categories = (0..<5).map { _ in UUID() }

    private func dataset(seed: UInt64 = 7) -> DebugDataset {
        DebugDataGenerator(calendar: testCalendar, seed: seed).make(now: now, categoryIDs: categories, threshold: 70)
    }

    @Test("90 дней по сегодня включительно, детерминированно по seed")
    func spanAndDeterminism() {
        let a = dataset(), b = dataset(), c = dataset(seed: 8)
        #expect(a.today == testCalendar.startOfDay(now))
        #expect(testCalendar.daysBetween(a.firstDay, a.today) == 89)
        #expect(a.tasks == b.tasks)
        #expect(a.screenTime == b.screenTime)
        #expect(a.tasks != c.tasks)
        #expect(a.tasks.allSatisfy { $0.day >= a.firstDay && $0.day <= a.today })
    }

    @Test("Все статусы: done/partial/missed/cancelled в прошлом, pending сегодня; missed только в прошлом")
    func statuses() {
        let d = dataset()
        let past = d.tasks.filter { $0.day < d.today }
        for status in [TaskStatus.done, .partial, .missed, .cancelled] {
            #expect(past.contains { $0.status == status }, "нет статуса \(status)")
        }
        #expect(!past.contains { $0.status == .pending })
        let today = d.tasks.filter { $0.day == d.today }
        #expect(today.contains { $0.status == .pending })
        #expect(!today.contains { $0.status == .missed })
        #expect(d.tasks.filter { $0.status == .partial }.allSatisfy { PartialPercent.range.contains($0.partialPercent ?? 0) })
        #expect(d.tasks.filter { $0.status != .partial }.allSatisfy { $0.partialPercent == nil })
    }

    @Test("Дни без задач есть, в них нет задач, а шаблон пропущен")
    func emptyDays() {
        let d = dataset()
        #expect(!d.emptyDays.isEmpty)
        for empty in d.emptyDays {
            #expect(!d.tasks.contains { $0.day == empty })
            #expect(d.overrides.contains { $0.date == empty && $0.action == .skip }
                    || !d.templates.contains { $0.weekdays.contains(testCalendar.weekday(empty)) })
        }
    }

    @Test("Сегодня есть и текущая, и следующая задача, и задача без времени не мешает")
    func todayModes() {
        let d = dataset()
        let timed = d.tasks.filter { $0.day == d.today && !$0.isAllDay && $0.status != .cancelled }
        #expect(timed.contains { $0.start > now })
        #expect(timed.contains { $0.end <= now })
        #expect(d.tasks.filter { $0.day == d.today }.contains { $0.status == .cancelled })
    }

    @Test("Экранное время: бакеты дают сумму авто, есть ручные и только ручные дни")
    func screenTime() {
        let d = dataset()
        #expect(d.screenTime.count > 60)
        for record in d.screenTime {
            #expect(record.buckets.count == 8)
            #expect(record.buckets.reduce(0, +) == (record.autoMinutes ?? 0))
        }
        #expect(d.screenTime.contains { $0.manualMinutes != nil && $0.autoMinutes != nil })
        #expect(d.screenTime.contains { $0.manualMinutes != nil && $0.autoMinutes == nil })
        let today = d.screenTime.first { $0.day == d.today }
        #expect(today?.manualMinutes == nil)
        // Сегодня бакеты после текущего 3-часового окна пустые.
        #expect(today.map { Array($0.buckets[5...]).allSatisfy { $0 == 0 } } ?? false)
    }

    @Test("Фокус-сессии привязаны к задачам с фокусом и закончились до «сейчас»")
    func focusSessions() {
        let d = dataset()
        #expect(!d.focusSessions.isEmpty)
        let byID = Dictionary(uniqueKeysWithValues: d.tasks.map { ($0.id, $0) })
        for session in d.focusSessions {
            #expect(session.end > session.start)
            #expect(session.end <= now)
            #expect(byID[session.taskID!]?.focusLinked == true)
            for pause in session.pausedIntervals {
                #expect(pause.start >= session.start && (pause.end ?? now) <= session.end)
            }
        }
        #expect(d.focusSessions.contains { !$0.pausedIntervals.isEmpty })
    }

    @Test("Стрик совпадает с расчётом StreakEngine по завершённым дням")
    func streak() {
        let d = dataset()
        let engine = StreakEngine(rules: StreakRules(threshold: 70), calendar: testCalendar)
        let byDay = Dictionary(grouping: d.tasks.filter { $0.day < d.today }, by: \.day)
        let days = (0..<89).map { offset -> (day: Date, outcome: DayOutcome) in
            let date = testCalendar.addingDays(offset, to: d.firstDay)
            return (date, DayProgressCalculator.outcome(for: (byDay[date] ?? []).map(\.scoreInput)))
        }
        let expected = engine.refresh(engine.evaluate(StreakSnapshot(), days: days), now: now)
        #expect(d.streak == expected)
        #expect(d.streak.history.contains { $0.kind == .counted })
    }

    @Test("Распределение по весам сохраняет сумму")
    func distribute() {
        #expect(DebugDataGenerator.distribute(100, weights: [1, 1, 1]).reduce(0, +) == 100)
        #expect(DebugDataGenerator.distribute(7, weights: [0, 1, 0, 2]) .reduce(0, +) == 7)
        #expect(DebugDataGenerator.distribute(7, weights: [0, 1, 0, 2])[0] == 0)
        #expect(DebugDataGenerator.distribute(0, weights: [1, 2]) == [0, 0])
    }

    // MARK: Сдвиг «сейчас»

    private func span(_ h1: Int, _ m1: Int, _ h2: Int, _ m2: Int) -> DebugNowShift.Span {
        .init(start: day(2026, 12, 29, h1, m1), end: day(2026, 12, 29, h2, m2))
    }

    @Test("На текущую задачу: внутри — 0, иначе середина ближайшей")
    func shiftToCurrent() {
        let spans = [span(9, 0, 10, 0), span(14, 0, 15, 0)]
        #expect(DebugNowShift.offsetToCurrentTask(spans, now: day(2026, 12, 29, 9, 30)) == 0)
        let offset = DebugNowShift.offsetToCurrentTask(spans, now: day(2026, 12, 29, 12, 30))
        #expect(offset == day(2026, 12, 29, 14, 30).timeIntervalSince(day(2026, 12, 29, 12, 30)))
        #expect(DebugNowShift.offsetToCurrentTask([], now: now) == nil)
    }

    @Test("Перед следующей: не внутри задачи и впереди есть задача")
    func shiftToGap() {
        let dayStart = day(2026, 12, 29)
        let spans = [span(9, 0, 10, 0), span(10, 10, 11, 0), span(14, 0, 15, 0)]
        let realNow = day(2026, 12, 29, 13, 0)
        let offset = DebugNowShift.offsetToGapBeforeNext(spans, now: realNow, dayStart: dayStart)!
        let target = realNow.addingTimeInterval(offset)
        #expect(target == day(2026, 12, 29, 13, 35))
        #expect(!spans.contains { $0.start <= target && target < $0.end })
        #expect(spans.contains { $0.start > target })

        // Окно короче 25 минут — сразу после конца предыдущей.
        let tight = DebugNowShift.offsetToGapBeforeNext(spans, now: day(2026, 12, 29, 10, 0), dayStart: dayStart)!
        #expect(day(2026, 12, 29, 10, 0).addingTimeInterval(tight) == day(2026, 12, 29, 10, 0))

        // Задачи вплотную с начала дня — окна нет.
        let packed = [DebugNowShift.Span(start: dayStart, end: day(2026, 12, 29, 12)), span(12, 0, 23, 0)]
        #expect(DebugNowShift.offsetToGapBeforeNext(packed, now: realNow, dayStart: dayStart) == nil)
    }
}

/// Запись отладочного набора в SwiftData (контейнер в памяти).
@MainActor
@Suite("Отладочные данные в SwiftData")
struct DebugDataStoreTests {

    @Test("Генерация пишет набор, повтор не дублирует, очистка удаляет и обнуляет стрик")
    func generateAndClear() throws {
        let container = OrbitModelContainer.memory()
        let context = container.mainContext
        DataBootstrap.run(in: context)
        let now = day(2026, 12, 29, 13, 10)

        let summary = DebugDataStore.generate(in: context, now: now, calendar: testCalendar)
        let tasksAfterFirst = try context.fetchCount(FetchDescriptor<TaskItem>())
        #expect(tasksAfterFirst >= summary.tasks) // + будущие дни по шаблону (DayMaintenance)
        #expect(try context.fetchCount(FetchDescriptor<ScreenTimeDay>()) == summary.screenTimeDays)
        #expect(try context.fetchCount(FetchDescriptor<FocusSession>()) == summary.focusSessions)
        #expect(try context.fetchCount(FetchDescriptor<TaskCategory>()) >= 5)

        DebugDataStore.generate(in: context, now: now, calendar: testCalendar)
        #expect(try context.fetchCount(FetchDescriptor<TaskItem>()) == tasksAfterFirst)

        let spans = DebugDataStore.todaySpans(in: context, now: now, calendar: testCalendar)
        #expect(!spans.isEmpty)

        DebugDataStore.clear(in: context)
        #expect(try context.fetchCount(FetchDescriptor<TaskItem>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<TaskTemplate>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<ScreenTimeDay>()) == 0)
        #expect(DataBootstrap.streak(in: context).current == 0)
        #expect(try context.fetchCount(FetchDescriptor<TaskCategory>()) >= 5)
    }

    @Test("Экранное время: ручное значение пишется с источником, сброс возвращает авто")
    func screenTimeRecord() throws {
        let container = OrbitModelContainer.memory()
        let context = container.mainContext
        let record = ScreenTimeDay(date: day(2026, 12, 29))
        record.autoMinutes = 100
        context.insert(record)

        var reading = record.reading
        reading.setManual(150)
        record.apply(reading)
        #expect(record.effectiveMinutes == 150)
        #expect(record.source == .mixed)

        reading.resetToAuto()
        record.apply(reading)
        #expect(record.effectiveMinutes == 100)
        #expect(record.source == .auto)
    }
}
#endif
