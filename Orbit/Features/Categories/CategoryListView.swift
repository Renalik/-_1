import SwiftData
import SwiftUI

/// Список категорий (§5.3, 3.5): порядок перетаскиванием, правка по тапу, удаление свайпом
/// с выбором судьбы задач. Порядок здесь = порядок в меню категорий листа задачи и шаблона.
/// Сейчас открывается из «Настроек»; в 6.1 займёт место в группе «Категории» (§11).
struct CategoryListView: View {
    @Query(sort: [SortDescriptor(\TaskCategory.order), SortDescriptor(\TaskCategory.createdAt)])
    private var categories: [TaskCategory]

    @Environment(\.modelContext) private var modelContext
    @Environment(\.theme) private var theme

    @State private var editor: EditorTarget?
    @State private var deletion: CategoryDeletionRequest?
    @State private var reorderTick = 0

    /// Что открыть в листе категории.
    private enum EditorTarget: Identifiable {
        case create
        case edit(CategoryEditorSheet.Entry)

        var id: String {
            switch self {
            case .create: return "create"
            case .edit(let entry): return entry.id.uuidString
            }
        }
    }

    var body: some View {
        Group {
            if categories.isEmpty {
                emptyState
            } else {
                list
            }
        }
        .background { ThemedBackground() }
        .navigationTitle(Text(loc: "category.list.title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !categories.isEmpty {
                ToolbarItem(placement: .topBarTrailing) { EditButton() }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { editor = .create } label: { Image(systemName: "plus") }
                    .accessibilityLabel(Text(loc: "category.list.add"))
            }
        }
        .sheet(item: $editor) { target in
            switch target {
            case .create:
                CategoryEditorSheet(categories: categories)
            case .edit(let entry):
                CategoryEditorSheet(existing: categories.map { CategoryEditorSheet.Entry($0) }, editing: entry)
            }
        }
        .categoryDeletionDialog($deletion)
        .sensoryFeedback(.selection, trigger: reorderTick)
    }

    // MARK: Части

    private var list: some View {
        List {
            Section {
                ForEach(categories) { category in
                    row(category)
                        .listRowBackground(theme.solidSurface.color)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            // Не .destructive: иначе строка исчезает до выбора в диалоге.
                            Button { askToDelete(category.id) } label: {
                                Label { Text(loc: "category.delete") } icon: { Image(systemName: "trash") }
                            }
                            .tint(.red)
                        }
                }
                .onMove(perform: move)
            } footer: {
                Text(loc: "category.list.footer")
                    .font(.footnote)
                    .foregroundStyle(theme.textSecondary.color)
            }
        }
        .scrollContentBackground(.hidden)
    }

    private func row(_ category: TaskCategory) -> some View {
        let color = (HexColor(hex: category.colorHex) ?? CategoryCatalog.palette[0]).color
        return Button {
            editor = .edit(CategoryEditorSheet.Entry(category))
        } label: {
            HStack(spacing: Spacing.m) {
                Image(systemName: category.iconName)
                    .font(.system(size: CategoryPickerTokens.iconGlyph, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: CategoryPickerTokens.iconCell, height: CategoryPickerTokens.iconCell)
                    .background(color.opacity(CategoryPickerTokens.iconSelectedOpacity), in: Circle())
                Text(verbatim: category.name)
                    .font(.body.weight(.medium))
                    .foregroundStyle(theme.textPrimary.color)
                    .lineLimit(1)
                Spacer(minLength: Spacing.s)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(theme.textSecondary.color)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text(loc: "category.row.hint"))
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label { Text(loc: "category.list.empty") } icon: { Image(systemName: "square.grid.2x2") }
        } description: {
            Text(loc: "category.list.emptyHint")
        } actions: {
            Button { editor = .create } label: { Text(loc: "category.list.add") }
                .buttonStyle(.borderedProminent)
                .tint(theme.accent.color)
        }
    }

    // MARK: Действия

    private func move(from source: IndexSet, to destination: Int) {
        let ids = CategoryOrdering.moved(categories.map(\.id), from: source, to: destination)
        CategoryStore.reorder(ids, in: modelContext)
        reorderTick += 1
    }

    private func askToDelete(_ id: UUID) {
        deletion = CategoryStore.deletionRequest(for: id, in: modelContext)
    }
}

#if DEBUG
#Preview("Категории") {
    NavigationStack { CategoryListView() }
        .modelContainer(HomePreviewData.container())
        .environment(\.theme, BuiltInThemes.claudeLight)
}
#endif
