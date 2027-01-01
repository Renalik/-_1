import Foundation
import Testing
@testable import Orbit

@Suite("Новая задача: черновик, пересечения, свободные окна, категория, тепловая карта")
struct NewTaskLogicTests {

    // MARK: Черновик (§5.2)

    @Test("По умолчанию: ближайшие 15 минут, час длительности, не дальше полуночи")
    func draftDefault() {
        let draft = NewTaskDraft.makeDefault(now: day(2027, 1, 4, 14, 7), calendar: testCalendar)
        #expect(draft.day == day(2027, 1, 4))
        #expect(draft.startMinute == 14 * 60 + 15)
        #expect(draft.endMinute == 15 * 60 + 15)
        let late = NewTaskDraft.makeDefault(now: day(2027, 1, 4, 23, 50), calendar: testCalendar)
        #expect(late.startMinute == 24 * 60 - 15)
        #expect(late.endMinute == 24 * 60)
    }

    @Test("Проблемы черновика: пустое название, конец раньше начала; «весь день» время не проверяет")
    func draftProblems() {
        var draft = NewTaskDraft(day: day(2027, 1, 4), startMinute: 600, endMinute: 660)
        #expect(draft.problem == .emptyTitle)
        draft.title = "   Зал  "
        #expect(draft.trimmedTitle == "Зал")
        #expect(draft.canSave)
        draft.endMinute = 600
        #expect(draft.problem == .endBeforeStart)
        draft.isAllDay = true
        #expect(draft.canSave)
        draft.title = String(repeating: "а", count: 120)
        #expect(draft.trimmedTitle.count == NewTaskDraft.titleLimit)
    }

    @Test("Сдвиг начала сохраняет длительность, конец не раньше начала + 5 мин")
    func draftEditing() {
        var draft = NewTaskDraft(day: day(2027, 1, 4), startMinute: 600, endMinute: 690)
        draft.setStart(720)
        #expect(draft.span == MinuteSpan(start: 720, end: 810))
        draft.setStart(24 * 60)
        #expect(draft.startMinute == 24 * 60 - 5)
        #expect(draft.endMinute == 24 * 60)
        draft.setStart(600)
        draft.setEnd(550)
        #expect(draft.endMinute == 605)
        draft.move(to: MinuteSpan(start: 900, end: 960))
        #expect(draft.duration == 60)
    }

    // MARK: Пересечения (§5.5)

    @Test("Пересечение — только с живыми задачами по времени, касание краями — не пересечение")
    func conflicts() {
        let a = busy("Зал", 600, 660), b = busy("Почта", 630, 700)
        let done = busy("Готово", 600, 700, status: .done)
        let allDay = busy("Весь день", 0, 1440, allDay: true)
        let touching = busy("Обед", 720, 780)
        let span = MinuteSpan(start: 650, end: 720)
        let found = TaskConflictDetector.conflicts(for: span, in: [b, touching, done, allDay, a])
        #expect(found.map(\.title) == ["Зал", "Почта"])
        #expect(TaskConflictDetector.conflicts(for: span, in: [a, b], excluding: a.id).map(\.title) == ["Почта"])
        #expect(!MinuteSpan(start: 600, end: 660).overlaps(MinuteSpan(start: 660, end: 700)))
    }

    // MARK: Свободные окна

    @Test("Промежутки между занятыми внутри окна")
    func gaps() {
        let gaps = FreeSlotFinder.gaps(busy: [MinuteSpan(start: 600, end: 660), MinuteSpan(start: 640, end: 700),
                                              MinuteSpan(start: 800, end: 900)],
                                       within: MinuteSpan(start: 540, end: 960))
        #expect(gaps == [MinuteSpan(start: 540, end: 600), MinuteSpan(start: 700, end: 800),
                         MinuteSpan(start: 900, end: 960)])
        #expect(FreeSlotFinder.gaps(busy: [], within: MinuteSpan(start: 0, end: 0)).isEmpty)
    }

    @Test("Ближайшее окно к желаемому времени, по сетке 5 минут; некуда — nil")
    func nearestSlot() {
        let request = FreeSlotRequest(duration: 60, preferredStart: 630,
                                      busy: [MinuteSpan(start: 600, end: 700)],
                                      window: MinuteSpan(start: 480, end: 1440))
        #expect(FreeSlotFinder.nearest(for: request) == MinuteSpan(start: 700, end: 760))
        let full = FreeSlotRequest(duration: 60, preferredStart: 600, busy: [MinuteSpan(start: 480, end: 1440)],
                                   window: MinuteSpan(start: 480, end: 1440))
        #expect(FreeSlotFinder.nearest(for: full) == nil)
        let odd = FreeSlotRequest(duration: 30, preferredStart: 0, busy: [MinuteSpan(start: 0, end: 603)],
                                  window: MinuteSpan(start: 0, end: 1440))
        #expect(FreeSlotFinder.nearest(for: odd)?.start == 605)
    }

    @Test("Окно поиска: сегодня — с текущего момента, другой день — весь")
    func searchWindow() {
        #expect(FreeSlotFinder.searchWindow(isToday: true, nowMinute: 14 * 60 + 2) == MinuteSpan(start: 845, end: 1440))
        #expect(FreeSlotFinder.searchWindow(isToday: false, nowMinute: 800) == MinuteSpan(start: 0, end: 1440))
        #expect(FreeSlotFinder.roundUp(61, to: 15) == 75)
        #expect(FreeSlotFinder.roundUp(60, to: 15) == 60)
    }

    @Test("Варианты переноса: новую — в окно без существующей, существующую — в окно без новой")
    func conflictOptions() {
        let existing = busy("Зал", 600, 660)
        let new = busy("Созвон", 630, 690)
        let options = ConflictOptions.make(new: new, conflict: existing, tasks: [existing],
                                           window: MinuteSpan(start: 480, end: 1440))
        #expect(options.conflict.id == existing.id)
        #expect(options.newSlot == MinuteSpan(start: 660, end: 720))
        #expect(options.existingSlot == MinuteSpan(start: 570, end: 630))
        let tight = ConflictOptions.make(new: new, conflict: existing, tasks: [existing],
                                         window: MinuteSpan(start: 600, end: 690))
        #expect(tight.newSlot == nil)
        #expect(tight.existingSlot == nil)
    }

    @Test("«Спросить ИИ» (алгоритм): не больше 3 окон, с хорошей историей — вперёд")
    func advisor() {
        let request = FreeSlotRequest(duration: 60, preferredStart: 600,
                                      busy: [MinuteSpan(start: 600, end: 700), MinuteSpan(start: 800, end: 860)],
                                      window: MinuteSpan(start: 480, end: 1440), limit: 3)
        let history = (0..<3).map { _ in HistoryTask(startMinute: 880, score: TaskScoreInput(status: .done)) }
            + (0..<3).map { _ in HistoryTask(startMinute: 540, score: TaskScoreInput(status: .missed)) }
        let slots = AlgorithmicSlotAdvisor.suggest(for: request, history: history)
        #expect(slots.count <= TaskConflictTokens.advisorMaxSlots)
        #expect(slots.first?.usualPercent == 100)
        #expect(AlgorithmicSlotAdvisor.usualPercent(at: 540, history: history) == 0)
        #expect(AlgorithmicSlotAdvisor.usualPercent(at: 300, history: history) == nil)
        #expect(AlgorithmicSlotAdvisor.usualPercent(at: 880, history: Array(history.prefix(2))) == nil)
    }

    // MARK: Новая категория (§5.3)

    @Test("Цвет по умолчанию — первый свободный из палитры; дубли названий не сохраняются")
    func newCategory() {
        let first = CategoryCatalog.palette[0], second = CategoryCatalog.palette[1]
        #expect(NewCategoryDraft.makeDefault(usedColors: []).color == first)
        #expect(NewCategoryDraft.makeDefault(usedColors: [HexColor(stringLiteral: first.hexString.lowercased())]).color == second)
        var draft = NewCategoryDraft.makeDefault(usedColors: [])
        #expect(!draft.canSave(existingNames: []))
        draft.name = "  Ёлка "
        #expect(draft.canSave(existingNames: ["Спорт"]))
        #expect(!draft.canSave(existingNames: ["елка"]))
        #expect(draft.iconName == CategoryCatalog.defaultSymbol)
    }

    @Test("Поиск иконок: по слову группы, по названию символа, пусто — все группы")
    func iconSearch() {
        #expect(CategoryCatalog.search("").count == CategoryCatalog.iconGroups.count)
        #expect(CategoryCatalog.search("ЗАЛ").first?.id == "sport")
        let byName = CategoryCatalog.search("bicycle")
        #expect(byName.flatMap(\.symbols).contains("bicycle"))
        #expect(CategoryCatalog.search("zzzqqq").isEmpty)
        #expect(CategoryCatalog.search("моё", groupTitles: ["sport": "Моё спортивное"]).first?.id == "sport")
        #expect(Set(CategoryCatalog.allSymbols).count == CategoryCatalog.allSymbols.count)
    }

    // MARK: Тепловая карта (§4.6)

    @Test("60 дней: недели — столбцы с понедельника, сегодня последний, лишние клетки пустые")
    func heatmapGrid() {
        let today = day(2027, 1, 4, 18) // понедельник
        let grid = HeatmapGrid.make(today: today, levels: [day(2027, 1, 3): 4], calendar: testCalendar)
        #expect(grid.cells.count == 60)
        #expect(grid.columns.allSatisfy { $0.count == 7 })
        #expect(grid.cells.last?.day == day(2027, 1, 4))
        #expect(grid.cells.last?.isToday == true)
        #expect(grid.cells.filter(\.isToday).count == 1)
        #expect(grid.columns.last?[0]?.day == day(2027, 1, 4))
        #expect(grid.columns.last?[1] == nil)
        #expect(grid.cells.first { $0.day == day(2027, 1, 3) }?.level == 4)
        #expect(HeatmapGrid.make(today: today, days: 0, levels: [:], calendar: testCalendar).columns.isEmpty)
    }

    @Test("Понедельник — 0, воскресенье — 6")
    func mondayIndex() {
        #expect(HeatmapGrid.mondayIndex(of: day(2027, 1, 4), calendar: testCalendar) == 0)
        #expect(HeatmapGrid.mondayIndex(of: day(2027, 1, 3), calendar: testCalendar) == 6)
        #expect(HeatmapGrid.mondayIndex(of: day(2027, 1, 1), calendar: testCalendar) == 4)
    }

    @Test("Уровень дня: без задач — 0, 0 % — 1, 100 % — 5")
    func heatmapLevels() {
        let levels = HeatmapGrid.levels(for: [
            (day: day(2027, 1, 2, 9), score: TaskScoreInput(status: .done)),
            (day: day(2027, 1, 2, 18), score: TaskScoreInput(status: .done)),
            (day: day(2027, 1, 3, 9), score: TaskScoreInput(status: .missed)),
        ], calendar: testCalendar)
        #expect(levels[day(2027, 1, 2)] == 5)
        #expect(levels[day(2027, 1, 3)] == 1)
        #expect(levels[day(2027, 1, 1)] == nil)
    }

    // MARK: Помощники

    private func busy(_ title: String, _ start: Int, _ end: Int, status: TaskStatus = .pending,
                      allDay: Bool = false) -> BusyTask {
        BusyTask(id: UUID(), title: title, span: MinuteSpan(start: start, end: end), isAllDay: allDay, status: status)
    }
}
