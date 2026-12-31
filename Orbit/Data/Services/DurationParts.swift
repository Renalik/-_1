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
    init(totalMinutes: Int, minuteStep: Int = 1, maxHours: Int = .max) {
        let step = max(minuteStep, 1)
        var total = max(totalMinutes, 0)
        total = Int((Double(total) / Double(step)).rounded()) * step
        var h = total / 60
        var m = total % 60
        // Последний час барабана — без минут (16 ч 00 мин), чтобы не выйти за предел.
        if h >= maxHours, maxHours != .max { h = maxHours; m = 0 }
        self.init(hours: h, minutes: m)
    }

    var totalMinutes: Int { hours * 60 + minutes }
}
