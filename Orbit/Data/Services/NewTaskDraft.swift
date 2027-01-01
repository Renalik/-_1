import Foundation

/// Черновик разовой задачи из листа «Новая задача» (§5.4). Чистый тип: проверка и сборка без SwiftData.
struct NewTaskDraft: Hashable, Sendable {
    var title: String = ""
    var categoryID: UUID?
    /// День задачи (любое время внутри дня).
    var day: Date
    /// Минуты от полуночи.
    var startMinute: Int
    var endMinute: Int
    var isAllDay: Bool = false
    var focusLinked: Bool = false
    var remindersOn: Bool = true

    static let titleLimit = 80

    /// Черновик по умолчанию: сегодня, начало — ближайшие 15 минут после «сейчас», длительность — час.
    /// Если до полуночи часа не осталось — задача до 24:00; совсем поздно — весь последний час дня.
    static func makeDefault(now: Date, calendar: OrbitCalendar = .current) -> NewTaskDraft {
        let step = NewTaskTokens.startStep
        let day = calendar.startOfDay(now)
        let dayEnd = 24 * 60
        let rounded = FreeSlotFinder.roundUp(calendar.minuteOfDay(now), to: step)
        let start = min(rounded, dayEnd - step)
        let end = min(start + NewTaskTokens.defaultDuration, dayEnd)
        return NewTaskDraft(day: day, startMinute: start, endMinute: end)
    }

    /// Черновик на выбранный в календаре день (§5.1, «+»): сегодня — как `makeDefault(now:)`;
    /// будущий день — с 09:00 (`NewTaskTokens.futureDayStartMinute`); прошедший день — на сегодня
    /// (задачи в прошлое не создаются, §5.2).
    static func makeDefault(day: Date, now: Date, calendar: OrbitCalendar = .current) -> NewTaskDraft {
        let target = calendar.startOfDay(day)
        let today = calendar.startOfDay(now)
        guard target > today else { return makeDefault(now: now, calendar: calendar) }
        let start = NewTaskTokens.futureDayStartMinute
        return NewTaskDraft(day: target, startMinute: start,
                            endMinute: min(start + NewTaskTokens.defaultDuration, 24 * 60))
    }

    /// Черновик из протяжки по шкале (3.2): время уже выбрано пальцем и привязано к сетке.
    /// Окно зажимается в день и не короче `minDuration`; прошедший день — как `makeDefault(day:now:)`.
    static func make(day: Date, span: MinuteSpan, now: Date, calendar: OrbitCalendar = .current) -> NewTaskDraft {
        let target = calendar.startOfDay(day)
        guard target >= calendar.startOfDay(now) else { return makeDefault(day: day, now: now, calendar: calendar) }
        let dayEnd = 24 * 60
        let start = min(max(span.start, 0), dayEnd - NewTaskTokens.minDuration)
        let end = min(max(span.end, start + NewTaskTokens.minDuration), dayEnd)
        return NewTaskDraft(day: target, startMinute: start, endMinute: end)
    }

    var trimmedTitle: String {
        String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.titleLimit))
    }

    var span: MinuteSpan { MinuteSpan(start: startMinute, end: endMinute) }
    var duration: Int { endMinute - startMinute }

    /// Почему нельзя сохранить (первая причина) или `nil`.
    var problem: NewTaskProblem? {
        if trimmedTitle.isEmpty { return .emptyTitle }
        if !isAllDay {
            guard (0...(24 * 60)).contains(startMinute), (0...(24 * 60)).contains(endMinute) else { return .outOfDay }
            if endMinute <= startMinute { return .endBeforeStart }
        }
        return nil
    }

    var canSave: Bool { problem == nil }

    /// Сдвинуть начало с сохранением длительности (как в «Календаре»); конец не уходит за 24:00.
    mutating func setStart(_ minute: Int) {
        let length = max(duration, NewTaskTokens.minDuration)
        startMinute = min(max(0, minute), 24 * 60 - NewTaskTokens.minDuration)
        endMinute = min(startMinute + length, 24 * 60)
    }

    /// Поставить конец; если он раньше начала — считается, что задача заканчивается через `minDuration`.
    mutating func setEnd(_ minute: Int) {
        endMinute = min(max(minute, startMinute + NewTaskTokens.minDuration), 24 * 60)
    }

    /// Перенести на окно той же длительности.
    mutating func move(to span: MinuteSpan) {
        startMinute = span.start
        endMinute = span.end
    }

    /// Даты начала и конца задачи. «Весь день» — от полуночи до следующей полуночи (как у шаблонов).
    func dates(calendar: OrbitCalendar = .current) -> (day: Date, start: Date, end: Date) {
        let dayStart = calendar.startOfDay(day)
        if isAllDay { return (dayStart, dayStart, calendar.addingDays(1, to: dayStart)) }
        return (dayStart, calendar.date(on: dayStart, minute: startMinute), calendar.date(on: dayStart, minute: endMinute))
    }

    /// Как задача выглядит для проверки пересечений.
    func busyTask(id: UUID) -> BusyTask {
        BusyTask(id: id, title: trimmedTitle, span: span, isAllDay: isAllDay, status: .pending)
    }
}

enum NewTaskProblem: Hashable, Sendable {
    case emptyTitle
    case endBeforeStart
    case outOfDay
}

/// Чем закончился разговор о пересечении (§5.5).
enum ConflictResolution: Hashable, Sendable {
    /// Новую — на ближайшее свободное окно.
    case moveNew(MinuteSpan)
    /// Существующую — на ближайшее свободное окно.
    case moveExisting(id: UUID, to: MinuteSpan)
    /// Отменить существующую (новая остаётся как есть).
    case cancelExisting(id: UUID)
    /// Отменить новую — не создавать.
    case cancelNew
    /// Новую — на окно, предложенное «Спросить ИИ».
    case applySuggestion(MinuteSpan)
    /// Оставить как есть.
    case keep
    /// «Отменить одну» → свою (3.4): новую не создавать, перенесённую — отменить, шаблон — не сохранять.
    case cancelSubject
}

/// Варианты листа пересечения, посчитанные заранее: если окна нет, кнопка переноса неактивна.
struct ConflictOptions: Hashable, Sendable {
    var conflict: BusyTask
    var newSlot: MinuteSpan?
    var existingSlot: MinuteSpan?

    /// `tasks` — задачи дня без новой; `new` — новая задача; окно поиска общее.
    static func make(new: BusyTask, conflict: BusyTask, tasks: [BusyTask], window: MinuteSpan) -> ConflictOptions {
        let others = tasks.filter(\.blocksTime)
        let forNew = FreeSlotRequest(duration: new.span.duration, preferredStart: new.span.start,
                                     busy: others.map(\.span), window: window)
        let busyForExisting = others.filter { $0.id != conflict.id }.map(\.span) + [new.span]
        let forExisting = FreeSlotRequest(duration: conflict.span.duration, preferredStart: conflict.span.start,
                                          busy: busyForExisting, window: window)
        return ConflictOptions(conflict: conflict,
                               newSlot: FreeSlotFinder.nearest(for: forNew),
                               existingSlot: conflict.isMovable ? FreeSlotFinder.nearest(for: forExisting) : nil)
    }
}
