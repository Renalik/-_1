import SwiftData
import SwiftUI

/// Подтверждение удаления категории (§5.3, 3.5). Задачи не удаляются никогда:
/// без задач — просто «Удалить», иначе «Перенести в «X»» для каждой другой категории
/// или «Оставить без категории». Сколько задач затронет удаление, видно в тексте диалога.
private struct CategoryDeletionDialog: ViewModifier {
    @Binding var request: CategoryDeletionRequest?
    var onDeleted: () -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var deletedTick = 0

    private var isPresented: Binding<Bool> {
        Binding(get: { request != nil }, set: { if !$0 { request = nil } })
    }

    func body(content: Content) -> some View {
        content
            .confirmationDialog(
                Text(verbatim: L10n.format("category.delete.title", request?.name ?? "")),
                isPresented: isPresented,
                titleVisibility: .visible,
                presenting: request
            ) { request in
                ForEach(request.fates, id: \.self) { fate in
                    Button(role: .destructive) { delete(request, fate: fate) } label: {
                        Text(verbatim: title(for: fate, in: request))
                    }
                }
                Button(role: .cancel) {} label: { Text(loc: "common.cancel") }
            } message: { request in
                Text(verbatim: message(for: request))
            }
            .sensoryFeedback(.warning, trigger: deletedTick)
    }

    private func title(for fate: CategoryDeletionFate, in request: CategoryDeletionRequest) -> String {
        switch fate {
        case .uncategorize:
            return L10n.string(request.usage.isEmpty ? "category.delete.confirm" : "category.delete.uncategorize")
        case .moveTo(let id):
            let name = request.targets.first { $0.id == id }?.name ?? ""
            return L10n.format("category.delete.moveTo", name)
        }
    }

    private func message(for request: CategoryDeletionRequest) -> String {
        guard !request.usage.isEmpty else { return L10n.string("category.delete.empty") }
        return L10n.format("category.delete.usage", request.usage.tasks, request.usage.templates)
    }

    private func delete(_ request: CategoryDeletionRequest, fate: CategoryDeletionFate) {
        CategoryStore.delete(request.id, fate: fate, in: modelContext)
        deletedTick += 1
        self.request = nil
        onDeleted()
    }
}

extension View {
    /// Диалог удаления категории; `onDeleted` вызывается после удаления.
    func categoryDeletionDialog(_ request: Binding<CategoryDeletionRequest?>,
                                onDeleted: @escaping () -> Void = {}) -> some View {
        modifier(CategoryDeletionDialog(request: request, onDeleted: onDeleted))
    }
}
