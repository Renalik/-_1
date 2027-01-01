import CoreGraphics
import Foundation
import Testing
@testable import Orbit

/// 4.2: верх статистики, кольца и подписи (§6.1, §6.2).
@Suite("Статистика: верх и кольца")
struct StatsPresentationTests {
    private let cal = testCalendar
    private let ru = Locale(identifier: "ru_RU")
    private let en = Locale(identifier: "en_US")
    /// Среда 30 декабря 2026.
    private let today = day(2026, 12, 30, 12)

    @Test("Заголовок периода: день, неделя, неделя через месяц, месяц")
    func periodTitles() {
        let dayPeriod = StatsPeriod(.day, containing: day(2026, 12, 29), calendar: cal)
        #expect(StatsPeriodText.title(dayPeriod, today: today, locale: ru, calendar: cal) == "29 декабря")

        let week = StatsPeriod(.week, containing: day(2026, 12, 23), calendar: cal)
        #expect(StatsPeriodText.title(week, today: today, locale: ru, calendar: cal) == "21–27 дек")
        #expect(StatsPeriodText.title(week, today: today, locale: en, calendar: cal) == "Dec 21–27")

        let crossMonth = StatsPeriod(.week, containing: today, calendar: cal)
        #expect(StatsPeriodText.title(crossMonth, today: today, locale: ru, calendar: cal) == "28 дек – 3 янв")

        let month = StatsPeriod(.month, containing: today, calendar: cal)
        #expect(StatsPeriodText.title(month, today: today, locale: ru, calendar: cal) == "Декабрь 2026")
    }

    @Test("Год в заголовке появляется только у прошлых лет")
    func periodTitleYear() {
        let oldDay = StatsPeriod(.day, containing: day(2025, 12, 29), calendar: cal)
        #expect(StatsPeriodText.title(oldDay, today: today, locale: ru, calendar: cal).contains("2025"))

        let oldWeek = StatsPeriod(.week, containing: day(2025, 12, 10), calendar: cal)
        #expect(StatsPeriodText.title(oldWeek, today: today, locale: ru, calendar: cal) == "8–14 дек 2025")

        #expect(StatsPeriodText.isDayFirst(ru))
        #expect(!StatsPeriodText.isDayFirst(en))
        #expect(StatsPeriodText.monthAbbreviation(today, locale: ru, calendar: cal) == "дек")
    }

    @Test("Кольцо: до 100 % один круг, сверх — второй поверх")
    func sweep() {
        let part = StatsRingSweep(progress: 0.62)
        #expect(part.base == 0.62 && part.lap == nil && part.head == 0.62)

        let over = StatsRingSweep(progress: 1.35)
        #expect(over.base == 1)
        #expect(abs((over.lap ?? 0) - 0.35) < 1e-9)

        #expect(StatsRingSweep(progress: 2).lap == 1)
        #expect(StatsRingSweep(progress: 1).lap == nil)
        #expect(StatsRingSweep(progress: -0.5).base == 0)
        #expect(StatsRingSweep(progress: .nan).base == 0)
        #expect(StatsRingSweep(progress: .infinity).base == 0)
    }

    @Test("Выбранное кольцо на 30 % толще, остальные приглушены, внешний край на месте")
    func layout() throws {
        for selected in StatsMetric.allCases {
            let g = StatsRingLayout.geometry(diameter: 196, lineWidth: 22, gap: 4, selected: selected)
            let outer = try #require(g[.completion])
            #expect(abs(outer.radius + outer.lineWidth / 2 - 98) < 0.001)
            for metric in StatsMetric.allCases {
                let ring = try #require(g[metric])
                #expect(ring.isSelected == (metric == selected))
                #expect(ring.lineWidth == (metric == selected ? 22 * 1.3 : 22))
                #expect(ring.opacity == (metric == selected ? 1 : 0.3))
            }
            let phone = try #require(g[.phone]), focus = try #require(g[.focus])
            // Зазор 4 pt между краями соседних колец.
            #expect(abs((outer.radius - outer.lineWidth / 2) - (phone.radius + phone.lineWidth / 2) - 4) < 0.001)
            #expect(abs((phone.radius - phone.lineWidth / 2) - (focus.radius + focus.lineWidth / 2) - 4) < 0.001)
        }
        #expect(StatsRingLayout.innerHoleRadius() > 0)
    }

    @Test("Голова кольца: 0 — верх, четверть — справа, движение по часовой")
    func headPoint() {
        let center = CGPoint(x: 100, y: 100)
        let top = StatsRingLayout.point(fraction: 0, radius: 50, center: center)
        #expect(abs(top.point.x - 100) < 0.001 && abs(top.point.y - 50) < 0.001)
        #expect(abs(top.tangent.dx - 1) < 0.001)
        let right = StatsRingLayout.point(fraction: 0.25, radius: 50, center: center)
        #expect(abs(right.point.x - 150) < 0.001 && abs(right.point.y - 100) < 0.001)
        #expect(abs(right.tangent.dy - 1) < 0.001)
    }

    @Test("Легенда: нет данных, цель периода, превышение лимита")
    func legend() {
        let none = L10n.string("stats.value.none")
        let empty = StatsRing(value: 0, goal: 100, hasData: false)
        #expect(StatsValueText.legend(.completion, ring: empty) == none)
        #expect(StatsValueText.legend(.completion, ring: StatsRing(value: 61.6, goal: 100, hasData: true))
                == L10n.format("stats.value.percent", 62))

        let phone = StatsRing(value: 192, goal: 240, hasData: true)
        #expect(StatsValueText.legend(.phone, ring: phone)
                == L10n.format("stats.value.ofGoal", L10n.format("stats.duration.compact", 3, 12),
                               L10n.format("duration.hours", 4)))

        // Будущий период: цели ещё нет, значение без «/ цель».
        #expect(StatsValueText.legend(.focus, ring: StatsRing(value: 0, goal: 0, hasData: false)) == none)
        #expect(StatsValueText.compact(minutes: 45) == L10n.format("duration.minutes", 45))

        let over = StatsRing(value: 300, goal: 240, hasData: true)
        #expect(StatsValueText.accessibility(.phone, ring: over)
                .contains(L10n.format("stats.a11y.overLimit", DurationText.short(minutes: 60))))
        #expect(StatsValueText.accessibility(.focus, ring: empty) == L10n.string("stats.a11y.noData"))
    }
}
