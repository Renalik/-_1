import Foundation

/// Клетка тепловой карты: день и уровень 0…5 (0 — задач не было, 1…5 — 0 %, 1–25, 26–50, 51–75, 76–100).
struct HeatmapCell: Hashable, Sendable, Identifiable {
    var day: Date
    var level: Int
    var isToday: Bool

    var id: Date { day }
}

/// Сетка тепловой карты (§4.6): столбцы — недели, строки — дни недели Пн–Вс, без цифр.
/// Дни вне диапазона (до первого и после сегодня) — `nil`, клетка не рисуется.
struct HeatmapGrid: Hashable, Sendable {
    /// `columns[week][weekday]`, weekday 0 = понедельник.
    var columns: [[HeatmapCell?]]

    var cells: [HeatmapCell] { columns.flatMap { $0.compactMap { $0 } } }

    /// Последние `days` дней по сегодня включительно.
    static func make(today: Date, days: Int = HeatmapTokens.days, levels: [Date: Int],
                     calendar: OrbitCalendar = .current) -> HeatmapGrid {
        guard days > 0 else { return HeatmapGrid(columns: []) }
        let last = calendar.startOfDay(today)
        let first = calendar.addingDays(-(days - 1), to: last)
        let gridStart = calendar.addingDays(-mondayIndex(of: first, calendar: calendar), to: first)
        var columns: [[HeatmapCell?]] = []
        var day = gridStart
        while day <= last {
            var column: [HeatmapCell?] = []
            for _ in 0..<7 {
                if day >= first && day <= last {
                    column.append(HeatmapCell(day: day, level: levels[day] ?? 0, isToday: day == last))
                } else {
                    column.append(nil)
                }
                day = calendar.addingDays(1, to: day)
            }
            columns.append(column)
        }
        return HeatmapGrid(columns: columns)
    }

    /// 0 — понедельник … 6 — воскресенье, независимо от первого дня недели в регионе.
    static func mondayIndex(of day: Date, calendar: OrbitCalendar = .current) -> Int {
        let weekday = calendar.calendar.component(.weekday, from: day) // 1 = воскресенье
        return (weekday + 5) % 7
    }

    /// Уровни по дням из задач: день → уровень по итогу дня (§2.3).
    static func levels(for tasks: [(day: Date, score: TaskScoreInput)],
                       calendar: OrbitCalendar = .current) -> [Date: Int] {
        Dictionary(grouping: tasks) { calendar.startOfDay($0.day) }
            .mapValues { DayProgressCalculator.heatmapLevel(for: DayProgressCalculator.outcome(for: $0.map(\.score))) }
    }
}
