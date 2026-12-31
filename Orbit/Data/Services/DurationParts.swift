import Foundation

/// Длительность, разложенная на часы и минуты для барабана.
struct DurationParts: Equatable, Sendable {
    var hours: Int
    var minutes: Int

    init(hours: Int, minutes: Int) {
        self.hours = max(hours, 0)
        self.minutes = min(max(minutes, 0), 59)
    }

    /// Разложение с привязкой минут к шагу барабана и ограничением по часам.
    /// - Parameter minutesInLastHour: `false` — последний час барабана без минут (цели: 16 ч 00 мин);
    ///   `true` — последний час с минутами (экранное время: до 23 ч 59 мин).
    init(totalMinutes: Int, minuteStep: Int = 1, maxHours: Int = .max, minutesInLastHour: Bool = false) {
        let step = max(minuteStep, 1)
        var total = max(totalMinutes, 0)
        total = Int((Double(total) / Double(step)).rounded()) * step
        var h = total / 60
        var m = total % 60
        if maxHours != .max {
            if minutesInLastHour {
                // Не выходим за maxHours:59 (с учётом шага минут).
                if h > maxHours { h = maxHours; m = (59 / step) * step }
            } else if h >= maxHours {
                // Последний час барабана — без минут (16 ч 00 мин), чтобы не выйти за предел.
                h = maxHours; m = 0
            }
        }
        self.init(hours: h, minutes: m)
    }

    var totalMinutes: Int { hours * 60 + minutes }
}
