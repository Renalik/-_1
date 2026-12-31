import Foundation

/// Снимок идущей фокус-сессии (§8) — то, что нужно шапке главной и позже Live Activity.
struct FocusSessionSnapshot: Equatable, Sendable {
    var id: UUID
    var start: Date
    var taskID: UUID?
    var pausedIntervals: [PausedInterval]

    init(id: UUID = UUID(), start: Date, taskID: UUID? = nil, pausedIntervals: [PausedInterval] = []) {
        self.id = id
        self.start = start
        self.taskID = taskID
        self.pausedIntervals = pausedIntervals
    }

    /// На паузе, если последняя пауза не закрыта.
    var isPaused: Bool { pausedIntervals.last.map { $0.end == nil } ?? false }

    func elapsed(at now: Date) -> TimeInterval {
        FocusClock.elapsed(start: start, pausedIntervals: pausedIntervals, now: now)
    }
}

/// Секундомер фокуса: прошедшее время без пауз и формат `0:42:13`.
enum FocusClock {

    /// Секунды от старта до `now` за вычетом пауз (открытая пауза длится до `now`). Не меньше нуля.
    static func elapsed(start: Date, pausedIntervals: [PausedInterval], now: Date) -> TimeInterval {
        guard now > start else { return 0 }
        let paused = pausedIntervals.reduce(0.0) { sum, interval in
            let s = max(interval.start, start)
            let e = min(interval.end ?? now, now)
            return sum + max(e.timeIntervalSince(s), 0)
        }
        return max(now.timeIntervalSince(start) - paused, 0)
    }

    /// `H:MM:SS`: 0:00:07, 0:42:13, 12:03:00. Часы не ограничены.
    static func format(_ seconds: TimeInterval) -> String {
        let total = max(Int(seconds.rounded(.down)), 0)
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        return "\(h):" + pad(m) + ":" + pad(s)
    }

    /// Целые минуты (для VoiceOver-подписи).
    static func wholeMinutes(_ seconds: TimeInterval) -> Int {
        max(Int(seconds / 60), 0)
    }

    private static func pad(_ value: Int) -> String {
        value < 10 ? "0\(value)" : "\(value)"
    }
}
