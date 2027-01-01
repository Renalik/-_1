import Foundation
import SwiftData

/// Запись категорий (§5.3, 3.5): создание, правка, порядок и удаление с понятной судьбой задач.
///
/// Задачи и шаблоны держат только `categoryID`, без связи SwiftData, поэтому удаление
/// категории само ничего не трогает: судьбу задач решает `CategoryDeletionFate`.
@MainActor
enum CategoryStore {
    static func all(in context: ModelContext) -> [TaskCategory] {
        let descriptor = FetchDescriptor<TaskCategory>(sortBy: [SortDescriptor(\.order), SortDescriptor(\.createdAt)])
        return (try? context.fetch(descriptor)) ?? []
    }

    static func category(_ id: UUID, in context: ModelContext) -> TaskCategory? {
        var descriptor = FetchDescriptor<TaskCategory>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    /// Новая категория в конец списка. Возвращает её id.
    @discardableResult
    static func insert(_ draft: NewCategoryDraft, in context: ModelContext) -> UUID {
        let order = (all(in: context).map(\.order).max() ?? -1) + 1
        let category = TaskCategory(name: draft.trimmedName, iconName: draft.iconName,
                                    colorHex: draft.color.hexString, order: order)
        context.insert(category)
        try? context.save()
        return category.id
    }

    /// Правка названия, иконки и цвета. Порядок и id не меняются, поэтому задачи и статистика
    /// сразу показываются с новым видом.
    @discardableResult
    static func update(_ id: UUID, with draft: NewCategoryDraft, in context: ModelContext) -> Bool {
        guard let category = Self.category(id, in: context), !draft.trimmedName.isEmpty else { return false }
        category.name = draft.trimmedName
        category.iconName = draft.iconName
        category.colorHex = draft.color.hexString
        try? context.save()
        return true
    }

    /// Новый порядок по списку id. Неизвестные id пропускаются, категории не из списка уходят в конец.
    static func reorder(_ ids: [UUID], in context: ModelContext) {
        let categories = all(in: context)
        let known = Set(categories.map(\.id))
        var ordered = ids.filter { known.contains($0) }
        ordered += categories.map(\.id).filter { !ordered.contains($0) }
        let current = Dictionary(categories.map { ($0.id, $0.order) }, uniquingKeysWith: { first, _ in first })
        let changes = CategoryOrdering.reindexed(ordered, current: current)
        guard !changes.isEmpty else { return }
        for category in categories {
            if let order = changes[category.id] { category.order = order }
        }
        try? context.save()
    }

    /// Сколько задач и задач недели держит категория.
    /// Фильтр в памяти: удаление редкое, а `#Predicate` по необязательному UUID ведёт себя по-разному на разных iOS.
    static func usage(of id: UUID, in context: ModelContext) -> CategoryUsage {
        CategoryUsage(tasks: tasks(of: id, in: context).count, templates: templates(of: id, in: context).count)
    }

    /// Всё для диалога удаления; `nil`, если категории уже нет.
    static func deletionRequest(for id: UUID, in context: ModelContext) -> CategoryDeletionRequest? {
        let categories = all(in: context)
        guard let category = categories.first(where: { $0.id == id }) else { return nil }
        let targets = categories.filter { $0.id != id }.map { CategoryMoveTarget(id: $0.id, name: $0.name) }
        return CategoryDeletionRequest(id: id, name: category.name, usage: usage(of: id, in: context),
                                       targets: targets)
    }

    /// Удаляет категорию. Задачи не удаляются никогда: они переходят в другую категорию
    /// или остаются без категории. Перенос в несуществующую или ту же категорию = «без категории».
    static func delete(_ id: UUID, fate: CategoryDeletionFate, in context: ModelContext) {
        guard let category = Self.category(id, in: context) else { return }
        var target: UUID?
        if case .moveTo(let other) = fate, other != id, Self.category(other, in: context) != nil {
            target = other
        }
        for task in tasks(of: id, in: context) { task.categoryID = target }
        for template in templates(of: id, in: context) { template.categoryID = target }
        context.delete(category)
        try? context.save()
        reorder(all(in: context).map(\.id), in: context)
    }

    // MARK: - Чтение

    private static func tasks(of id: UUID, in context: ModelContext) -> [TaskItem] {
        ((try? context.fetch(FetchDescriptor<TaskItem>())) ?? []).filter { $0.categoryID == id }
    }

    private static func templates(of id: UUID, in context: ModelContext) -> [TaskTemplate] {
        ((try? context.fetch(FetchDescriptor<TaskTemplate>())) ?? []).filter { $0.categoryID == id }
    }
}
