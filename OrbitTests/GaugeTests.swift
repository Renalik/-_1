import Foundation
import Testing
@testable import Orbit

@Suite("Прогресс-бар 270°: режимы, геометрия, палитра")
struct GaugeTests {

    // 29 декабря 2026: зарядка (готово), работа (готово), созвон (частично 60), дизайн 14–15, английский 16–16:45, прогулка 19–20.
    private let ids = (0..<6).map { _ in UUID() }

    private func sampleTasks() -> [GaugeTaskInput] {
        [
            GaugeTaskInput(id: ids[0], title: "Зарядка", categoryIcon: "figure.run", categoryColor: "#34C759",
                           start: day(2026, 12, 29, 7), end: day(2026, 12, 29, 7, 30), status: .done),
            GaugeTaskInput(id: ids[1], title: "Работа", categoryIcon: "briefcase.fill",
                           start: day(2026, 12, 29, 9), end: day(2026, 12, 29, 11), status: .done),
            GaugeTaskInput(id: ids[2], title: "Созвон", start: day(2026, 12, 29, 12), end: day(2026, 12, 29, 12, 30),
                           status: .partial, partialPercent: 60),
            GaugeTaskInput(id: ids[3], title: "Дизайн", categoryIcon: "paintbrush.fill",
                           start: day(2026, 12, 29, 14), end: day(2026, 12, 29, 15)),
            GaugeTaskInput(id: ids[4], title: "Английский", start: day(2026, 12, 29, 16), end: day(2026, 12, 29, 16, 45)),
            GaugeTaskInput(id: ids[5], title: "Прогулка", start: day(2026, 12, 29, 19), end: day(2026, 12, 29, 20)),
        ]
    }

    // MARK: Режимы (§4.2)

    @Test("Текущая задача: прогресс по времени, прошло 0:42 / осталось 0:18, иконка категории")
    func currentTaskMode() throws {
        let state = GaugeState.make(tasks: sampleTasks(), now: day(2026, 12, 29, 14, 42), calendar: testCalendar)
        guard case .currentTask(let task) = state.mode else { Issue.record("ожидался режим текущей задачи"); return }
        #expect(task.id == ids[3])
        #expect(task.title == "Дизайн")
        #expect(task.categoryIcon == "paintbrush.fill")
        #expect(abs(state.progress - 0.7) < 1e-9)
        #expect(state.displayPercent == 70)
        #expect(GaugeClockText.hoursMinutes(task.elapsed) == "0:42")
        #expect(GaugeClockText.hoursMinutes(task.remaining, roundingUp: true) == "0:18")
        #expect(state.identity == "task-\(ids[3].uuidString)")
        #expect(state.segments.first { $0.isCurrent }?.id == ids[3])
    }

    @Test("Нет текущей, есть следующая: % дня, «через 25 мин», выполнено / осталось")
    func upcomingMode() {
        let state = GaugeState.make(tasks: sampleTasks(), now: day(2026, 12, 29, 15, 35), calendar: testCalendar)
        guard case .upcoming(let next, let counts) = state.mode else { Issue.record("ожидался режим следующей"); return }
        #expect(next.id == ids[4])
        #expect(next.minutesUntil == 25)
        // (100 + 100 + 60 + 0 + 0 + 0) / 6 = 43.3 → 43
        #expect(state.dayPercent == 43)
        #expect(state.displayPercent == 43)
        #expect(abs(state.progress - 0.43) < 1e-9)
        #expect(counts == GaugeDayCounts(done: 2, left: 3))
        #expect(state.identity == "day")
        #expect(state.segments.allSatisfy { !$0.isCurrent })
    }

    @Test("Задачи прошли: итог дня без «следующей»")
    func overviewMode() {
        let state = GaugeState.make(tasks: sampleTasks(), now: day(2026, 12, 29, 22), calendar: testCalendar)
        #expect(state.mode == .dayOverview(counts: GaugeDayCounts(done: 2, left: 3)))
        #expect(state.displayPercent == 43)
    }

    @Test("Задач нет (или только отменённые) — свободный день, пустая дуга")
    func freeDay() {
        let empty = GaugeState.make(tasks: [], now: day(2026, 12, 29, 10), calendar: testCalendar)
        #expect(empty.mode == .freeDay)
        #expect(empty.progress == 0)
        #expect(empty.dayPercent == nil)
        #expect(empty.displayPercent == 0)

        let cancelled = GaugeTaskInput(title: "Отменена", start: day(2026, 12, 29, 9), end: day(2026, 12, 29, 10),
                                       status: .cancelled)
        let onlyCancelled = GaugeState.make(tasks: [cancelled], now: day(2026, 12, 29, 9, 30), calendar: testCalendar)
        #expect(onlyCancelled.mode == .freeDay)
        #expect(onlyCancelled.segments.isEmpty)
    }

    @Test("Текущей считается только неотмеченная задача со временем")
    func currentTaskRules() {
        let start = day(2026, 12, 29, 10), end = day(2026, 12, 29, 11)
        let now = day(2026, 12, 29, 10, 30)
        for status in [TaskStatus.done, .partial, .missed, .cancelled] {
            let task = GaugeTaskInput(title: "x", start: start, end: end, status: status, partialPercent: 50)
            #expect(GaugeState.currentTask(in: [task], now: now) == nil)
        }
        let allDay = GaugeTaskInput(title: "Весь день", start: day(2026, 12, 29), end: day(2026, 12, 30), isAllDay: true)
        #expect(GaugeState.currentTask(in: [allDay], now: now) == nil)
        // Задача без времени не делает день свободным.
        let state = GaugeState.make(tasks: [allDay], now: now, calendar: testCalendar)
        #expect(state.mode == .dayOverview(counts: GaugeDayCounts(done: 0, left: 1)))
    }

    @Test("Границы: начало входит, конец — уже нет")
    func boundaries() {
        let tasks = sampleTasks()
        let atStart = GaugeState.make(tasks: tasks, now: day(2026, 12, 29, 14), calendar: testCalendar)
        guard case .currentTask = atStart.mode else { Issue.record("в момент начала задача уже текущая"); return }
        #expect(atStart.progress == 0)
        #expect(atStart.displayPercent == 0)

        let atEnd = GaugeState.make(tasks: tasks, now: day(2026, 12, 29, 15), calendar: testCalendar)
        guard case .upcoming(let next, _) = atEnd.mode else { Issue.record("в момент конца — уже следующая"); return }
        #expect(next.minutesUntil == 60)
    }

    @Test("Пересечение: текущая — начавшаяся позже, при равном начале — раньше заканчивающаяся")
    func overlapping() {
        let a = GaugeTaskInput(title: "A", start: day(2026, 12, 29, 10), end: day(2026, 12, 29, 12))
        let b = GaugeTaskInput(title: "B", start: day(2026, 12, 29, 11), end: day(2026, 12, 29, 13))
        let c = GaugeTaskInput(title: "C", start: day(2026, 12, 29, 11), end: day(2026, 12, 29, 11, 30))
        #expect(GaugeState.currentTask(in: [a, b], now: day(2026, 12, 29, 11, 15))?.title == "B")
        #expect(GaugeState.currentTask(in: [a, b, c], now: day(2026, 12, 29, 11, 15))?.title == "C")
        #expect(GaugeState.currentTask(in: [a, b, c], now: day(2026, 12, 29, 10, 15))?.title == "A")
    }

    @Test("Проценты текущей задачи округляются вниз: 100 % только в самом конце")
    func percentRoundsDown() {
        let task = GaugeTaskInput(title: "T", start: day(2026, 12, 29, 10), end: day(2026, 12, 29, 11, 40))
        // 99.5 % задачи
        let now = day(2026, 12, 29, 10).addingTimeInterval(100 * 60 * 0.995)
        let state = GaugeState.make(tasks: [task], now: now, calendar: testCalendar)
        #expect(state.displayPercent == 99)
    }

    @Test("Минуты до следующей — вверх, не меньше 1")
    func minutesUntil() {
        let start = day(2026, 12, 29, 16)
        #expect(GaugeState.minutesUntil(start, from: start.addingTimeInterval(-24 * 60 - 50)) == 25)
        #expect(GaugeState.minutesUntil(start, from: start.addingTimeInterval(-25 * 60)) == 25)
        #expect(GaugeState.minutesUntil(start, from: start.addingTimeInterval(-10)) == 1)
    }

    @Test("Прогресс суток по времени (для «Неона»)")
    func dayTimeProgress() {
        #expect(GaugeState.dayTimeProgress(now: day(2026, 12, 29), calendar: testCalendar) == 0)
        #expect(abs(GaugeState.dayTimeProgress(now: day(2026, 12, 29, 12), calendar: testCalendar) - 0.5) < 1e-9)
        #expect(abs(GaugeState.dayTimeProgress(now: day(2026, 12, 29, 18), calendar: testCalendar) - 0.75) < 1e-9)
    }

    @Test("Сегменты: по времени, без отменённых, с цветом категории и заполнением")
    func segments() {
        var tasks = sampleTasks()
        tasks.append(GaugeTaskInput(title: "Отменена", start: day(2026, 12, 29, 8), end: day(2026, 12, 29, 9),
                                    status: .cancelled))
        let state = GaugeState.make(tasks: tasks.reversed(), now: day(2026, 12, 29, 14, 42), calendar: testCalendar)
        #expect(state.segments.map(\.id) == ids)
        #expect(state.segments[0].color == HexColor(hex: "#34C759"))
        #expect(state.segments[0].fill == 1)
        #expect(abs(state.segments[2].fill - 0.6) < 1e-9)
        #expect(state.segments[3].fill == 0)
        #expect(state.segments[3].isCurrent)
    }

    @Test("Интервал обновления: у задачи — длительность / 200 в пределах 1…30 с, в режимах дня — 30 с")
    func refreshInterval() {
        let hour = GaugeTaskInput(title: "1 ч", start: day(2026, 12, 29, 10), end: day(2026, 12, 29, 11))
        #expect(GaugeState.make(tasks: [hour], now: day(2026, 12, 29, 10, 5), calendar: testCalendar).refreshInterval == 18)
        let short = GaugeTaskInput(title: "1 мин", start: day(2026, 12, 29, 10), end: day(2026, 12, 29, 10, 1))
        #expect(GaugeState.make(tasks: [short], now: day(2026, 12, 29, 10), calendar: testCalendar).refreshInterval == 1)
        let long = GaugeTaskInput(title: "10 ч", start: day(2026, 12, 29, 8), end: day(2026, 12, 29, 18))
        #expect(GaugeState.make(tasks: [long], now: day(2026, 12, 29, 9), calendar: testCalendar).refreshInterval == 30)
        #expect(GaugeState.make(tasks: [], now: day(2026, 12, 29, 9), calendar: testCalendar).refreshInterval == 30)
    }

    @Test("«Прошло» вниз, «осталось» вверх, формат H:MM")
    func clockText() {
        #expect(GaugeClockText.hoursMinutes(0) == "0:00")
        #expect(GaugeClockText.hoursMinutes(42 * 60 + 59) == "0:42")
        #expect(GaugeClockText.hoursMinutes(17 * 60 + 1, roundingUp: true) == "0:18")
        #expect(GaugeClockText.hoursMinutes(18 * 60, roundingUp: true) == "0:18")
        #expect(GaugeClockText.hoursMinutes(65 * 60) == "1:05")
        #expect(GaugeClockText.hoursMinutes(12 * 3600) == "12:00")
        #expect(GaugeClockText.hoursMinutes(-5) == "0:00")
    }

    @Test("100 % дня празднуется только при переходе к 100")
    func celebration() {
        #expect(GaugeCelebration.shouldCelebrate(previous: 88, current: 100))
        #expect(!GaugeCelebration.shouldCelebrate(previous: 100, current: 100))
        #expect(!GaugeCelebration.shouldCelebrate(previous: nil, current: 100))
        #expect(!GaugeCelebration.shouldCelebrate(previous: 88, current: 99))
        #expect(!GaugeCelebration.shouldCelebrate(previous: 100, current: 88))
        #expect(!GaugeCelebration.shouldCelebrate(previous: 50, current: nil))
    }

    // MARK: Геометрия (§4.2)

    @Test("Дуга 135° → 405°, вырез 90° строго вниз")
    func arcAngles() {
        #expect(GaugeGeometry.startDegrees == 135)
        #expect(GaugeGeometry.endDegrees == 405)
        #expect(GaugeGeometry.arcFraction == 0.75)
        #expect(GaugeGeometry.degrees(for: 0) == 135)
        #expect(GaugeGeometry.degrees(for: 0.5) == 270)
        #expect(GaugeGeometry.degrees(for: 1) == 405)
        #expect(GaugeGeometry.degrees(for: -1) == 135)
        #expect(GaugeGeometry.degrees(for: 2) == 405)
    }

    @Test("Точки дуги: начало внизу слева, середина сверху, конец внизу справа, симметрично")
    func arcPoints() {
        let g = GaugeGeometry(side: 200, lineWidth: 22)
        #expect(g.radius == 89)
        let start = g.point(for: 0), mid = g.point(for: 0.5), end = g.point(for: 1)
        #expect(start.x < g.center.x && start.y > g.center.y)
        #expect(end.x > g.center.x && end.y > g.center.y)
        #expect(abs(start.y - end.y) < 1e-9)
        #expect(abs((start.x - g.center.x) + (end.x - g.center.x)) < 1e-9)
        #expect(abs(mid.x - 100) < 1e-9 && abs(mid.y - 11) < 1e-9)
        // 45° от вертикали: смещения по x и y равны.
        #expect(abs((g.center.x - start.x) - (start.y - g.center.y)) < 1e-9)
        // Дуга с толщиной помещается в квадрат.
        #expect(mid.y - g.lineWidth / 2 >= 0)
    }

    @Test("Подписи выреза не заходят на концы дуги и друг на друга")
    func cutoutLabels() {
        let g = GaugeGeometry(side: 283, lineWidth: 22)
        let left = g.cutoutLabelCenter(leading: true), right = g.cutoutLabelCenter(leading: false)
        let half = g.cutoutLabelWidth / 2
        #expect(left.y == g.point(for: 0).y && right.y == left.y)
        #expect(left.x + half <= g.center.x)
        #expect(right.x - half >= g.center.x)
        #expect(right.x + half <= g.point(for: 1).x - g.lineWidth / 2)
        #expect(left.x - half >= g.point(for: 0).x + g.lineWidth / 2)
        #expect(g.cutoutLabelWidth > 60)
    }

    // MARK: Палитра

    @Test("Цвет дуги: ringTasks темы или blockOverrides[.homeGauge]; трек — textPrimary 8 %")
    func palette() {
        var theme = BuiltInThemes.claudeLight
        let base = GaugePalette(theme: theme)
        #expect(base.fill == theme.ringTasks)
        #expect(abs(base.track.alpha - 0.08) < 0.005)
        #expect(base.isDark == false)

        theme.blockOverrides[.homeGauge] = "#FF0000"
        let overridden = GaugePalette(theme: theme)
        #expect(overridden.start == HexColor(hex: "#FF0000"))
        #expect(overridden.end == HexColor(hex: "#FF0000")!.lightened(0.15))
        #expect(GaugePalette(theme: BuiltInThemes.midnight).isDark)
    }
}
