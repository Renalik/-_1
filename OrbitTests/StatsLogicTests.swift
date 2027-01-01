import Foundation
import Testing
@testable import Orbit

/// 4.1: расчёты статистики без интерфейса (§3, §6).
@Suite("Статистика: расчёты")
struct StatsLogicTests {
    private let cal = testCalendar
    /// Среда 30 декабря 2026, полдень: неделя 28 дек – 3 янв, прошли Пн, Вт, Ср.
    private let now = day(2026, 12, 30, 12, 30)

    private func task(_ d: Date, _ h: Int, minutes: Int = 60, status: TaskStatus, partial: Int? = nil,
                      category: UUID? = nil, allDay: Bool = false) -> StatsTask {
        let start = cal.date(on: d, minute: h * 60)
        return StatsTask(categoryID: category, day: cal.startOfDay(d), start: start,
                         end: start.addingTimeInterval(Double(minutes) * 60), isAllDay: allDay,
                         status: status, partialPercent: partial)
    }

    // MARK: Периоды

    @Test("Неделя Пн–Вс, календарный месяц, соседние периоды")
    func periods() {
        let week = StatsPeriod(.week, containing: now, calendar: cal)
        #expect(week.start == day(2026, 12, 28))
        #expect(week.end == day(2027, 1, 4))
        #expect(week.dayCount(calendar: cal) == 7)
        #expect(week.previous(calendar: cal).start == day(2026, 12, 21))

        let month = StatsPeriod(.month, containing: now, calendar: cal)
        #expect(month.start == day(2026, 12, 1))
        #expect(month.end == day(2027, 1, 1))
        #expect(month.dayCount(calendar: cal) == 31)
        #expect(month.next(calendar: cal).end == day(2027, 2, 1))
        #expect(StatsPeriod(.month, containing: day(2027, 1, 31), calendar: cal).next(calendar: cal).dayCount(calendar: cal) == 28)
    }

    @Test("Вперёд только до текущего периода; при смене вида остаёмся на сегодня")
    func navigation() {
        let week = StatsPeriod(.week, containing: now, calendar: cal)
        #expect(!week.canGoForward(today: now))
        #expect(week.previous(calendar: cal).canGoForward(today: now))
        #expect(week.switched(to: .day, today: now, calendar: cal).start == day(2026, 12, 30))
        #expect(week.previous(calendar: cal).switched(to: .day, today: now, calendar: cal).start == day(2026, 12, 21))
    }

    @Test("Наступившие дни: текущая неделя по сегодня, прошлая целиком, будущая ноль")
    func elapsedDays() {
        let week = StatsPeriod(.week, containing: now, calendar: cal)
        #expect(week.elapsedDayCount(today: now, calendar: cal) == 3)
        #expect(week.previous(calendar: cal).elapsedDayCount(today: now, calendar: cal) == 7)
        #expect(week.next(calendar: cal).elapsedDayCount(today: now, calendar: cal) == 0)
    }

    @Test("Недели месяца: неполные по краям с числом дней")
    func monthWeeks() {
        let slices = StatsPeriod(.month, containing: now, calendar: cal).weekSlices(calendar: cal)
        #expect(slices.map(\.dayCount) == [6, 7, 7, 7, 4])
        #expect(slices.first?.weekStart == day(2026, 11, 30))
        #expect(slices.first?.start == day(2026, 12, 1))
        #expect(slices.map(\.isPartial) == [true, false, false, false, true])
    }

    // MARK: Кольца

    @Test("Выполнение за неделю: среднее дней с задачами, без пустых и будущих дней")
    func completionRing() {
        var data = StatsData()
        data.tasks = [
            task(day(2026, 12, 28), 9, status: .done), task(day(2026, 12, 28), 11, status: .missed),
            task(day(2026, 12, 29), 9, status: .partial, partial: 40),
            task(day(2026, 12, 29), 10, status: .cancelled),
            task(day(2026, 12, 31), 9, status: .pending),
        ]
        let rings = StatsCalculator.rings(for: StatsPeriod(.week, containing: now, calendar: cal), data: data,
                                          now: now, calendar: cal)
        #expect(rings.completion.hasData)
        #expect(abs(rings.completion.value - 45) < 0.001)
        #expect(abs(rings.completion.progress - 0.45) < 0.001)
    }

    @Test("Телефон: ручное важнее авто, цель = лимит × наступившие дни; превышение — второй круг")
    func phoneRing() {
        var data = StatsData()
        data.goals.phoneLimitMinutes = 240
        data.screenDays = [
            StatsScreenDay(day: day(2026, 12, 28), autoMinutes: 200),
            StatsScreenDay(day: day(2026, 12, 29), autoMinutes: 300, manualMinutes: 250),
            StatsScreenDay(day: day(2026, 12, 20), autoMinutes: 999),
        ]
        let week = StatsPeriod(.week, containing: now, calendar: cal)
        let phone = StatsCalculator.rings(for: week, data: data, now: now, calendar: cal).phone
        #expect(phone.value == 450)
        #expect(phone.goal == 720)
        #expect(!phone.isOverGoal)

        let over = StatsRing(value: 360, goal: 240, hasData: true)
        #expect(over.isOverGoal)
        #expect(abs(over.overflow - 0.5) < 0.001)
        let empty = StatsCalculator.rings(for: week.next(calendar: cal), data: data, now: now, calendar: cal).phone
        #expect(!empty.hasData)
    }

    @Test("Фокус: паузы вычитаются, открытая сессия идёт до «сейчас», края периода режут сессию")
    func focusMinutes() {
        let paused = StatsFocusSession(start: day(2026, 12, 29, 10), end: day(2026, 12, 29, 11),
                                       pausedIntervals: [PausedInterval(start: day(2026, 12, 29, 10, 20),
                                                                        end: day(2026, 12, 29, 10, 30))])
        let open = StatsFocusSession(start: day(2026, 12, 30, 12), end: nil)
        let overnight = StatsFocusSession(start: day(2026, 12, 27, 23, 30), end: day(2026, 12, 28, 0, 20))
        var data = StatsData()
        data.focusSessions = [paused, open, overnight]
        data.goals.focusGoalMinutes = 120
        let focus = StatsCalculator.rings(for: StatsPeriod(.week, containing: now, calendar: cal), data: data,
                                          now: now, calendar: cal).focus
        #expect(abs(focus.value - 100) < 0.001) // 50 + 30 + 20 после полуночи
        #expect(focus.goal == 360)
    }

    // MARK: Диаграммы

    @Test("Телефон по окнам: авто-бакеты подгоняются к ручному итогу, без бакетов — одна сумма")
    func hourlyPhone() {
        let scaled = StatsScreenDay(day: day(2026, 12, 29), autoMinutes: 150, manualMinutes: 100,
                                    buckets: [0, 0, 0, 60, 60, 30, 0, 0])
        #expect(StatsChartBuilder.hourlyPhone(scaled) == [0, 0, 0, 40, 40, 20, 0, 0])
        #expect(StatsChartBuilder.distribute(total: 10, weights: [1, 1, 1]) == [4, 3, 3])
        #expect(StatsChartBuilder.distribute(total: 7, weights: [3, 0, 1]).reduce(0, +) == 7)

        var data = StatsData()
        data.screenDays = [StatsScreenDay(day: day(2026, 12, 29), manualMinutes: 100)]
        let chart = StatsChartBuilder.chart(.phone, period: StatsPeriod(.day, containing: day(2026, 12, 29), calendar: cal),
                                            data: data, now: now, calendar: cal)
        #expect(chart.noHourlyData)
        #expect(chart.totalMinutes == 100)
        #expect(chart.bars.allSatisfy { $0.value == nil })
        #expect(chart.hasData)
    }

    @Test("День: выполнение по окнам начала задачи, задачи без времени не входят")
    func dayCompletionChart() {
        var data = StatsData()
        let d = day(2026, 12, 29)
        data.tasks = [task(d, 9, status: .done), task(d, 10, status: .missed), task(d, 22, status: .done),
                      task(d, 0, status: .missed, allDay: true)]
        let chart = StatsChartBuilder.chart(.completion, period: StatsPeriod(.day, containing: d, calendar: cal),
                                            data: data, now: now, calendar: cal)
        #expect(chart.bars.count == 8)
        #expect(chart.bars[3].value == 50)
        #expect(chart.bars[7].value == 100)
        #expect(chart.bars[0].value == nil)
        #expect(chart.goalLine == 70)
    }

    @Test("Месяц: столбик на неделю, у неполных своя цель, общей линии нет")
    func monthFocusChart() {
        var data = StatsData()
        data.goals.focusGoalMinutes = 60
        data.focusSessions = [StatsFocusSession(start: day(2026, 12, 1, 9), end: day(2026, 12, 1, 10))]
        let chart = StatsChartBuilder.chart(.focus, period: StatsPeriod(.month, containing: now, calendar: cal),
                                            data: data, now: now, calendar: cal)
        #expect(chart.bars.map(\.dayCount) == [6, 7, 7, 7, 4])
        #expect(chart.bars[0].value == 60)
        #expect(chart.bars[0].goal == 360)
        #expect(chart.bars[4].value == 0) // неделя 28–31 уже началась
        #expect(chart.goalLine == nil)
    }

    // MARK: Категории

    @Test("Категории: часы план/факт, процент как у дня, отменённые и будущие не входят")
    func categoryRows() {
        let sport = UUID(), study = UUID(), deleted = UUID()
        let d = day(2026, 12, 29)
        let tasks = [
            task(d, 9, status: .done, category: sport), task(d, 11, status: .partial, partial: 50, category: sport),
            task(d, 13, minutes: 30, status: .missed, category: study),
            task(d, 14, status: .cancelled, category: study),
            task(d, 0, status: .done, category: nil, allDay: true),
            task(d, 15, minutes: 30, status: .done, category: deleted),
            task(day(2027, 1, 2), 9, status: .pending, category: sport),
        ]
        let rows = CategoryStatsBuilder.rows(tasks, period: StatsPeriod(.week, containing: now, calendar: cal),
                                             today: now, order: [sport: 0, study: 1], knownIDs: [sport, study],
                                             calendar: cal)
        #expect(rows.map(\.categoryID) == [sport, study, nil])
        #expect(rows[0].plannedMinutes == 120)
        #expect(rows[0].doneMinutes == 90)
        #expect(rows[0].percent == 75)
        #expect(rows[1].doneMinutes == 0)
        #expect(rows[1].taskCount == 1)
        #expect(rows[2].plannedMinutes == 30) // удалённая категория + задача без времени
        #expect(rows[2].percent == 100)
    }

    @Test("Подробности категории: проблемный день недели и время по истории")
    func categoryProblems() {
        let sport = UUID()
        var history: [StatsTask] = []
        for weekOffset in 0..<3 {
            let monday = cal.addingDays(-7 * (weekOffset + 1), to: day(2026, 12, 28))
            history.append(task(monday, 7, status: .missed, category: sport))
            history.append(task(cal.addingDays(2, to: monday), 18, status: .done, category: sport))
            history.append(task(cal.addingDays(4, to: monday), 18, status: .done, category: sport))
        }
        let week = StatsPeriod(.week, containing: now, calendar: cal)
        let detail = CategoryStatsBuilder.detail(for: sport, tasks: history, history: history, period: week,
                                                 today: now, calendar: cal)
        #expect(detail.daily.count == 7)
        #expect(detail.row.taskCount == 0)
        #expect(detail.problemWeekdays.map(\.key) == [1])
        #expect(detail.problemWindows.map(\.key) == [2]) // 06–09
        #expect(detail.weekdays.map(\.key) == [1, 3, 5])
    }

    // MARK: Тепловая карта

    @Test("Тепловая карта: телефон светлее при меньшем, фокус темнее при большем, пустые дни без данных")
    func heatmapLevels() {
        #expect(StatsHeatmap.phoneLevel(minutes: nil, limit: 240) == 0)
        #expect(StatsHeatmap.phoneLevel(minutes: 60, limit: 240) == 1)
        #expect(StatsHeatmap.phoneLevel(minutes: 120, limit: 240) == 2)
        #expect(StatsHeatmap.phoneLevel(minutes: 240, limit: 240) == 4)
        #expect(StatsHeatmap.phoneLevel(minutes: 300, limit: 240) == 5)
        #expect(StatsHeatmap.focusLevel(minutes: 0, goal: 120) == 1)
        #expect(StatsHeatmap.focusLevel(minutes: 100, goal: 120) == 5)

        var data = StatsData()
        data.tasks = [task(day(2026, 12, 28), 9, status: .done)]
        let days = [day(2026, 12, 27), day(2026, 12, 28), day(2026, 12, 31)]
        let focus = StatsHeatmap.levels(.focus, days: days, data: data, now: now, calendar: cal)
        #expect(focus[day(2026, 12, 27)] == 0)
        #expect(focus[day(2026, 12, 28)] == 1)
        #expect(focus[day(2026, 12, 31)] == 0)
        let completion = StatsHeatmap.levels(.completion, days: days, data: data, now: now, calendar: cal)
        #expect(completion[day(2026, 12, 28)] == 5)
        #expect(completion[day(2026, 12, 27)] == 0)
    }
}
