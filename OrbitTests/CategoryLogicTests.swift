import Foundation
import SwiftData
import Testing
@testable import Orbit

/// 3.5: правка, порядок и удаление категорий (§5.3).
@Suite("Категории") @MainActor
struct CategoryLogicTests {
    // MARK: Чистая логика

    @Test("Правка: своё имя не дубль, пробелы и регистр hex не считаются изменением")
    func editDraft() {
        let original = NewCategoryDraft(name: "Спорт", iconName: "figure.run", colorHex: "#34c759")
        var draft = original
        draft.name = "  Спорт "
        #expect(!draft.differs(from: original))
        #expect(draft.canSave(existingNames: ["Учёба"]))
        #expect(!draft.canSave(existingNames: ["спорт", "Учёба"]))
        draft.iconName = "dumbbell.fill"
        #expect(draft.differs(from: original))
    }

    @Test("Непонятный hex при правке заменяется первым цветом палитры")
    func badHexFallsBack() {
        let draft = NewCategoryDraft(name: "X", iconName: "star.fill", colorHex: "not-a-color")
        #expect(draft.color == CategoryCatalog.palette[0])
    }

    @Test("Перетаскивание вниз и вверх как у списка SwiftUI")
    func moveOrder() {
        let items = ["a", "b", "c", "d"]
        #expect(CategoryOrdering.moved(items, from: [0], to: 3) == ["b", "c", "a", "d"])
        #expect(CategoryOrdering.moved(items, from: [0], to: 4) == ["b", "c", "d", "a"])
        #expect(CategoryOrdering.moved(items, from: [3], to: 0) == ["d", "a", "b", "c"])
        #expect(CategoryOrdering.moved(items, from: [1, 2], to: 4) == ["a", "d", "b", "c"])
        #expect(CategoryOrdering.moved(items, from: [1], to: 1) == items)
        #expect(CategoryOrdering.moved(items, from: [9], to: 0) == items)
    }

    @Test("Новый порядок трогает только сдвинутые категории")
    func reindexOnlyChanged() {
        let a = UUID(), b = UUID(), c = UUID()
        let changes = CategoryOrdering.reindexed([b, a, c], current: [a: 0, b: 1, c: 2])
        #expect(changes == [b: 0, a: 1])
    }

    @Test("Варианты удаления: пустая категория только удаляется, с задачами — перенос или без категории")
    func deletionFates() {
        let target = CategoryMoveTarget(id: UUID(), name: "Учёба")
        let empty = CategoryDeletionRequest(id: UUID(), name: "Спорт", usage: CategoryUsage(), targets: [target])
        #expect(empty.fates == [.uncategorize])
        let used = CategoryDeletionRequest(id: UUID(), name: "Спорт", usage: CategoryUsage(tasks: 3, templates: 1),
                                           targets: [target])
        #expect(used.fates == [.moveTo(target.id), .uncategorize])
        let last = CategoryDeletionRequest(id: UUID(), name: "Спорт", usage: CategoryUsage(tasks: 1), targets: [])
        #expect(last.fates == [.uncategorize])
    }

    // MARK: Запись

    private func makeContext() -> (ModelContext, TaskCategory, TaskCategory, TaskCategory) {
        let context = OrbitModelContainer.memory().mainContext
        let sport = TaskCategory(name: "Спорт", iconName: "figure.run", colorHex: "#34C759", order: 0)
        let study = TaskCategory(name: "Учёба", iconName: "book.fill", colorHex: "#007AFF", order: 1)
        let rest = TaskCategory(name: "Отдых", iconName: "leaf.fill", colorHex: "#FF9500", order: 2)
        for category in [sport, study, rest] { context.insert(category) }
        try? context.save()
        return (context, sport, study, rest)
    }

    private func addWork(to categoryID: UUID, in context: ModelContext) {
        let now = Date()
        context.insert(TaskItem(title: "Бег", categoryID: categoryID, date: now, start: now,
                                end: now.addingTimeInterval(1800)))
        context.insert(TaskItem(title: "Зал", categoryID: categoryID, date: now, start: now,
                                end: now.addingTimeInterval(3600)))
        context.insert(TaskTemplate(title: "Утренний бег", categoryID: categoryID, weekdays: [2, 4],
                                    startMinute: 420, endMinute: 450))
        try? context.save()
    }

    @Test("Правка меняет вид, но не id и не порядок")
    func updateKeepsIdentity() {
        let (context, sport, _, _) = makeContext()
        let draft = NewCategoryDraft(name: " Бег ", iconName: "figure.run.circle", colorHex: "#FF2D55")
        #expect(CategoryStore.update(sport.id, with: draft, in: context))
        let saved = CategoryStore.category(sport.id, in: context)
        #expect(saved?.name == "Бег")
        #expect(saved?.iconName == "figure.run.circle")
        #expect(saved?.order == 0)
        #expect(!CategoryStore.update(UUID(), with: draft, in: context))
    }

    @Test("Порядок сохраняется подряд с нуля, новая категория идёт в конец")
    func reorderAndInsert() {
        let (context, sport, study, rest) = makeContext()
        CategoryStore.reorder([rest.id, sport.id, study.id], in: context)
        #expect(CategoryStore.all(in: context).map(\.name) == ["Отдых", "Спорт", "Учёба"])
        let id = CategoryStore.insert(NewCategoryDraft(name: "Дом", iconName: "house.fill", colorHex: "#AF52DE"),
                                      in: context)
        #expect(CategoryStore.all(in: context).last?.id == id)
        #expect(CategoryStore.all(in: context).map(\.order) == [0, 1, 2, 3])
    }

    @Test("Удаление с переносом: задачи и задачи недели переходят, ничего не удаляется")
    func deleteMovesTasks() {
        let (context, sport, study, _) = makeContext()
        addWork(to: sport.id, in: context)
        let request = CategoryStore.deletionRequest(for: sport.id, in: context)
        #expect(request?.usage == CategoryUsage(tasks: 2, templates: 1))
        #expect(request?.targets.map(\.name) == ["Учёба", "Отдых"])

        CategoryStore.delete(sport.id, fate: .moveTo(study.id), in: context)
        let tasks = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
        let templates = (try? context.fetch(FetchDescriptor<TaskTemplate>())) ?? []
        #expect(tasks.count == 2)
        #expect(tasks.allSatisfy { $0.categoryID == study.id })
        #expect(templates.first?.categoryID == study.id)
        #expect(CategoryStore.category(sport.id, in: context) == nil)
        #expect(CategoryStore.all(in: context).map(\.order) == [0, 1])
    }

    @Test("Удаление без категории и перенос в несуществующую оставляют задачи без категории")
    func deleteUncategorizes() {
        let (context, sport, study, _) = makeContext()
        addWork(to: sport.id, in: context)
        addWork(to: study.id, in: context)
        CategoryStore.delete(sport.id, fate: .uncategorize, in: context)
        CategoryStore.delete(study.id, fate: .moveTo(UUID()), in: context)
        let tasks = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
        #expect(tasks.count == 4)
        #expect(tasks.allSatisfy { $0.categoryID == nil })
        #expect(CategoryStore.all(in: context).map(\.name) == ["Отдых"])
    }
}
