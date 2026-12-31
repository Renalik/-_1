#if DEBUG
import Foundation

/// Сдвиг «сейчас» для отладки главной (§4.2): попасть внутрь задачи
/// или в окно перед следующей задачей. Чисто: на вход интервалы задач, на выход — сдвиг.
enum DebugNowShift {

    struct Span: Hashable, Sendable {
        var start: Date
        var end: Date
    }

    /// Сколько минут до следующей задачи оставлять в режиме «перед следующей».
    static let leadBeforeNextMinutes = 25

    /// Сдвиг так, чтобы «сейчас» оказалось в середине задачи сегодня.
    /// Если `now` уже внутри задачи — 0. Иначе берётся ближайшая по времени задача.
    /// `nil` — сегодня нет задач со временем.
    static func offsetToCurrentTask(_ spans: [Span], now: Date) -> TimeInterval? {
        let valid = spans.filter { $0.end > $0.start }
        guard !valid.isEmpty else { return nil }
        if valid.contains(where: { $0.start <= now && now < $0.end }) { return 0 }
        let nearest = valid.min { distance($0, now) < distance($1, now) }!
        let middle = nearest.start.addingTimeInterval(nearest.end.timeIntervalSince(nearest.start) / 2)
        return middle.timeIntervalSince(now)
    }

    /// Сдвиг в момент, когда текущей задачи нет, но впереди есть следующая
    /// (за `leadBeforeNextMinutes` до неё или сразу после конца предыдущей, если окно короче).
    /// Выбирается момент, ближайший к `now`. `nil` — такого момента сегодня нет
    /// (задачи идут вплотную без окон или задач нет).
    static func offsetToGapBeforeNext(_ spans: [Span], now: Date, dayStart: Date) -> TimeInterval? {
        let valid = spans.filter { $0.end > $0.start }.sorted { $0.start < $1.start }
        guard !valid.isEmpty else { return nil }
        let lead = TimeInterval(leadBeforeNextMinutes * 60)

        var candidates: [Date] = []
        for span in valid {
            // Самый поздний конец задач, начавшихся раньше этой.
            let busyUntil = valid.filter { $0.start < span.start }.map(\.end).max() ?? dayStart
            let moment = max(span.start.addingTimeInterval(-lead), busyUntil, dayStart)
            guard moment < span.start else { continue }
            let insideSomething = valid.contains { $0.start <= moment && moment < $0.end }
            if !insideSomething { candidates.append(moment) }
        }
        guard let best = candidates.min(by: { abs($0.timeIntervalSince(now)) < abs($1.timeIntervalSince(now)) })
        else { return nil }
        return best.timeIntervalSince(now)
    }

    private static func distance(_ span: Span, _ now: Date) -> TimeInterval {
        if now < span.start { return span.start.timeIntervalSince(now) }
        if now >= span.end { return now.timeIntervalSince(span.end) }
        return 0
    }
}
#endif
