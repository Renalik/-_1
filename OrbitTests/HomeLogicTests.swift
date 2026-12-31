import Foundation
import Testing
@testable import Orbit

@Suite("Главная: шапка, блоки, экранное время, фокус")
struct HomeLogicTests {

    // MARK: Приветствие (§4.1)

    @Test("Части суток: 05–12 утро, 12–17 день, 17–23 вечер, 23–05 ночь")
    func dayPeriods() {
        #expect(DayPeriod.at(minuteOfDay: 4 * 60 + 59) == .night)
        #expect(DayPeriod.at(minuteOfDay: 5 * 60) == .morning)
        #expect(DayPeriod.at(minuteOfDay: 11 * 60 + 59) == .morning)
        #expect(DayPeriod.at(minuteOfDay: 12 * 60) == .afternoon)
        #expect(DayPeriod.at(minuteOfDay: 16 * 60 + 59) == .afternoon)
        #expect(DayPeriod.at(minuteOfDay: 17 * 60) == .evening)
        #expect(DayPeriod.at(minuteOfDay: 22 * 60 + 59) == .evening)
        #expect(DayPeriod.at(minuteOfDay: 23 * 60) == .night)
        #expect(DayPeriod.at(minuteOfDay: 0) == .night)
        #expect(DayPeriod.at(day(2026, 12, 29, 9, 30), calendar: testCalendar) == .morning)
    }

    @Test("Приветствие: имя обрезается, без имени — отдельный ключ")
    func greeting() {
        let named = DayGreeting(period: .evening, rawName: "  Дима \n")
        #expect(named.name == "Дима")
        #expect(named.key == "home.greeting.evening")
        let anonymous = DayGreeting(period: .night, rawName: "   ")
        #expect(anonymous.name == nil)
        #expect(anonymous.key == "home.greeting.night.noName")
    }

    @Test("Дата в шапке: «Вт, 29 декабря» / «Tue, December 29»")
    func headerDate() {
        let date = day(2026, 12, 29, 10)
        let ru = HomeDateText.string(date, locale: Locale(identifier: "ru_RU"), calendar: testCalendar)
        #expect(ru.hasPrefix("Вт"))
        #expect(ru.contains("29 декабря"))
        let en = HomeDateText.string(date, locale: Locale(identifier: "en_US"), calendar: testCalendar)
        #expect(en.hasPrefix("Tue"))
        #expect(en.contains("December 29"))
    }

    // MARK: Блок «Статистика» (§4.3)

    @Test("Итог дня: выполнено N из M, процент по правилам §3, отменённые не считаются")
    func daySummary() {
        let tasks: [TaskScoreInput] = [
            .init(status: .done), .init(status: .done), .init(status: .partial, partialPercent: 50),
            .init(status: .missed), .init(status: .cancelled),
        ]
        let summary = DaySummary(tasks: tasks)
        #expect(summary.done == 2)
        #expect(summary.total == 4)
        #expect(summary.percent == 63) // (100 + 100 + 50 + 0) / 4 = 62.5 → 63
        #expect(abs(summary.fraction - 0.63) < 0.0001)
        #expect(summary.hasTasks)

        let empty = DaySummary(tasks: [.init(status: .cancelled)])
        #expect(!empty.hasTasks)
        #expect(empty.percent == nil)
        #expect(empty.fraction == 0)
    }

    // MARK: Экранное время (§4.4)

    @Test("Ручное важнее авто, источник и сброс на авто")
    func screenTimePriority() {
        var reading = ScreenTimeReading(autoMinutes: 130)
        #expect(reading.effectiveMinutes == 130)
        #expect(reading.displaySource == .auto)
        #expect(reading.storedSource == .auto)

        reading.setManual(192)
        #expect(reading.effectiveMinutes == 192)
        #expect(reading.displaySource == .manual)
        #expect(reading.storedSource == .mixed)

        reading.resetToAuto()
        #expect(reading.effectiveMinutes == 130)
        #expect(reading.displaySource == .auto)
        #expect(!reading.hasManual)

        var manualOnly = ScreenTimeReading()
        #expect(manualOnly.effectiveMinutes == nil)
        #expect(manualOnly.displaySource == nil)
        manualOnly.setManual(45)
        #expect(manualOnly.storedSource == .manual)
    }

    @Test("Ручной ввод ограничен барабаном 0–23:59")
    func screenTimeClamp() {
        var reading = ScreenTimeReading()
        reading.setManual(30 * 60)
        #expect(reading.manualMinutes == 23 * 60 + 59)
        reading.setManual(-5)
        #expect(reading.manualMinutes == 0)
    }

    @Test("Доля лимита и превышение")
    func screenTimeLimit() {
        let reading = ScreenTimeReading(autoMinutes: 120)
        #expect(reading.limitFraction(limitMinutes: 240) == 0.5)
        #expect(!reading.isOverLimit(limitMinutes: 240))
        let over = ScreenTimeReading(autoMinutes: 120, manualMinutes: 300)
        #expect(over.limitFraction(limitMinutes: 240) == 1)
        #expect(over.isOverLimit(limitMinutes: 240))
        #expect(ScreenTimeReading().limitFraction(limitMinutes: 240) == 0)
        #expect(reading.limitFraction(limitMinutes: 0) == 0)
    }

    @Test("Барабан экранного времени: последний час с минутами, у целей — без")
    func durationLastHour() {
        let screen = DurationParts(totalMinutes: 23 * 60 + 59, minuteStep: 1, maxHours: 23, minutesInLastHour: true)
        #expect(screen.hours == 23 && screen.minutes == 59)
        let overflow = DurationParts(totalMinutes: 26 * 60, minuteStep: 1, maxHours: 23, minutesInLastHour: true)
        #expect(overflow.totalMinutes == 23 * 60 + 59)
        let goal = DurationParts(totalMinutes: 16 * 60 + 30, minuteStep: 5, maxHours: 16)
        #expect(goal.hours == 16 && goal.minutes == 0)
    }

    // MARK: Фокус (§4.1, §8)

    @Test("Секундомер фокуса: без пауз, с закрытой и открытой паузой")
    func focusElapsed() {
        let start = day(2026, 12, 29, 10)
        let now = start.addingTimeInterval(42 * 60 + 13)
        #expect(FocusClock.elapsed(start: start, pausedIntervals: [], now: now) == 42 * 60 + 13)

        let closed = PausedInterval(start: start.addingTimeInterval(600), end: start.addingTimeInterval(900))
        #expect(FocusClock.elapsed(start: start, pausedIntervals: [closed], now: now) == 42 * 60 + 13 - 300)

        let open = PausedInterval(start: now.addingTimeInterval(-60), end: nil)
        let snapshot = FocusSessionSnapshot(start: start, pausedIntervals: [open])
        #expect(snapshot.isPaused)
        #expect(snapshot.elapsed(at: now) == 41 * 60 + 13)

        #expect(FocusClock.elapsed(start: start, pausedIntervals: [], now: start.addingTimeInterval(-5)) == 0)
    }

    @Test("Формат времени фокуса H:MM:SS")
    func focusFormat() {
        #expect(FocusClock.format(0) == "0:00:00")
        #expect(FocusClock.format(7.9) == "0:00:07")
        #expect(FocusClock.format(42 * 60 + 13) == "0:42:13")
        #expect(FocusClock.format(12 * 3600 + 180) == "12:03:00")
        #expect(FocusClock.format(-3) == "0:00:00")
        #expect(FocusClock.wholeMinutes(42 * 60 + 13) == 42)
    }
}
