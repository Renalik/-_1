import SwiftData
import SwiftUI
import UIKit

/// Лист категории (§5.3): название, иконка из сетки с поиском, цвет из палитры или свой.
/// Создаёт новую категорию или правит существующую (3.5); в режиме правки можно удалить категорию
/// с понятной судьбой её задач. Отдаёт id сохранённой категории.
struct CategoryEditorSheet: View {
    /// Категория для листа: id, название и цвет. Без моделей SwiftData, чтобы лист жил и в превью.
    struct Entry: Hashable {
        let id: UUID
        let name: String
        let iconName: String
        let colorHex: String
    }

    /// Все существующие категории (цвета — чтобы предложить свободный, названия — против дублей).
    var existing: [Entry]
    /// Правка этой категории; `nil` — создание новой.
    var editing: Entry?
    var onSave: (UUID) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.theme) private var theme

    @State private var draft: NewCategoryDraft
    @State private var query = ""
    @State private var customColor: Color
    @State private var deletion: CategoryDeletionRequest?
    @FocusState private var nameFocused: Bool

    private let original: NewCategoryDraft?

    init(existing: [Entry], editing: Entry? = nil, onSave: @escaping (UUID) -> Void = { _ in }) {
        self.existing = existing
        self.editing = editing
        self.onSave = onSave
        let initial: NewCategoryDraft
        if let editing {
            initial = NewCategoryDraft(name: editing.name, iconName: editing.iconName, colorHex: editing.colorHex)
            original = initial
        } else {
            initial = NewCategoryDraft.makeDefault(usedColors: existing.compactMap { HexColor(hex: $0.colorHex) })
            original = nil
        }
        _draft = State(initialValue: initial)
        _customColor = State(initialValue: initial.color.color)
    }

    /// Удобный вход из экранов с `@Query` категорий.
    init(categories: [TaskCategory], editing: TaskCategory? = nil, onSave: @escaping (UUID) -> Void = { _ in }) {
        self.init(existing: categories.map { Entry($0) }, editing: editing.map { Entry($0) }, onSave: onSave)
    }

    /// Названия других категорий: своё имя при правке дублем не считается.
    private var existingNames: [String] {
        existing.filter { $0.id != editing?.id }.map(\.name)
    }
    private var isValidName: Bool { draft.canSave(existingNames: existingNames) }
    private var canSave: Bool {
        guard isValidName else { return false }
        guard let original else { return true }
        return draft.differs(from: original)
    }
    private var isDuplicate: Bool {
        !draft.trimmedName.isEmpty && !isValidName
    }

    private var groupTitles: [String: String] {
        Dictionary(uniqueKeysWithValues: CategoryCatalog.iconGroups.map {
            ($0.id, L10n.string("category.iconGroup.\($0.id)"))
        })
    }

    private var groups: [CategoryCatalog.IconGroup] {
        CategoryCatalog.search(query, groupTitles: groupTitles)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.blockGap) {
                    preview
                    nameField
                    colorSection
                    iconSection
                    if editing != nil { deleteButton }
                }
                .padding(.horizontal, Spacing.screenEdge)
                .padding(.bottom, Spacing.l)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(Text(loc: editing == nil ? "home.newCategory.title" : "category.edit.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(Text(loc: "common.close"))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) { Text(loc: "common.save").fontWeight(.semibold) }
                        .disabled(!canSave)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(original.map { draft.differs(from: $0) } ?? false)
        .categoryDeletionDialog($deletion) { dismiss() }
        .onAppear { if editing == nil { nameFocused = true } }
    }

    // MARK: Части

    private var preview: some View {
        VStack(spacing: Spacing.s) {
            ZStack {
                Circle()
                    .fill(draft.color.color.opacity(CategoryPickerTokens.iconSelectedOpacity))
                Image(systemName: draft.iconName)
                    .font(.system(size: CategoryPickerTokens.preview * 0.42, weight: .semibold))
                    .foregroundStyle(draft.color.color)
            }
            .frame(width: CategoryPickerTokens.preview, height: CategoryPickerTokens.preview)
            .animation(Motion.spring, value: draft.iconName)
            .animation(Motion.spring, value: draft.color)
            Text(draft.trimmedName.isEmpty ? L10n.string("home.newCategory.namePlaceholder") : draft.trimmedName)
                .font(.headline)
                .foregroundStyle(draft.trimmedName.isEmpty ? theme.textSecondary.color : theme.textPrimary.color)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, Spacing.s)
        .accessibilityElement(children: .combine)
    }

    private var nameField: some View {
        GlassCard(interactive: false) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                TextField(L10n.string("home.newCategory.namePlaceholder"), text: $draft.name)
                    .focused($nameFocused)
                    .submitLabel(.done)
                    .onChange(of: draft.name) { _, value in
                        if value.count > NewCategoryDraft.nameLimit {
                            draft.name = String(value.prefix(NewCategoryDraft.nameLimit))
                        }
                    }
                if isDuplicate {
                    Text(loc: "home.newCategory.duplicate")
                        .font(.footnote)
                        .foregroundStyle(Color.red)
                        .transition(.opacity)
                }
            }
        }
        .animation(Motion.spring, value: isDuplicate)
    }

    private var colorSection: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text(loc: "home.newCategory.color").font(.subheadline.weight(.semibold))
            GlassCard(interactive: false) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.s), count: 6),
                          spacing: Spacing.s) {
                    ForEach(CategoryCatalog.palette, id: \.self) { color in
                        swatch(color)
                    }
                }
                ColorPicker(selection: $customColor, supportsOpacity: false) {
                    Text(loc: "home.newCategory.customColor").font(.subheadline)
                }
                .padding(.top, Spacing.s)
                .onChange(of: customColor) { _, value in
                    if let hex = HexColor(swiftUIColor: value) { draft.color = hex }
                }
            }
        }
    }

    private func swatch(_ color: HexColor) -> some View {
        let selected = draft.color.hexString.uppercased() == color.hexString.uppercased()
        return Button {
            draft.color = color
            customColor = color.color
        } label: {
            Circle()
                .fill(color.color)
                .frame(width: CategoryPickerTokens.swatch, height: CategoryPickerTokens.swatch)
                .padding(CategoryPickerTokens.selectionRing * 1.5)
                .overlay {
                    Circle()
                        .strokeBorder(selected ? theme.textPrimary.color : .clear,
                                      lineWidth: CategoryPickerTokens.selectionRing)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(color.hexString))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var iconSection: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text(loc: "home.newCategory.icon").font(.subheadline.weight(.semibold))
            GlassCard(interactive: false) {
                VStack(alignment: .leading, spacing: Spacing.m) {
                    HStack(spacing: Spacing.s) {
                        Image(systemName: "magnifyingglass").foregroundStyle(theme.textSecondary.color)
                        TextField(L10n.string("home.newCategory.iconSearch"), text: $query)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                    if groups.isEmpty {
                        Text(loc: "home.newCategory.iconNotFound")
                            .font(.footnote)
                            .foregroundStyle(theme.textSecondary.color)
                    }
                    ForEach(groups) { group in
                        VStack(alignment: .leading, spacing: Spacing.s) {
                            Text(groupTitles[group.id] ?? group.id)
                                .font(.footnote)
                                .foregroundStyle(theme.textSecondary.color)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: CategoryPickerTokens.iconCell),
                                                         spacing: Spacing.s)], spacing: Spacing.s) {
                                ForEach(group.symbols, id: \.self) { symbol in
                                    iconCell(symbol)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func iconCell(_ symbol: String) -> some View {
        let selected = draft.iconName == symbol
        return Button {
            draft.iconName = symbol
        } label: {
            Image(systemName: symbol)
                .font(.system(size: CategoryPickerTokens.iconGlyph))
                .foregroundStyle(selected ? draft.color.color : theme.textPrimary.color)
                .frame(width: CategoryPickerTokens.iconCell, height: CategoryPickerTokens.iconCell)
                .background {
                    RoundedRectangle(cornerRadius: Spacing.s, style: .continuous)
                        .fill(selected
                              ? draft.color.color.opacity(CategoryPickerTokens.iconSelectedOpacity)
                              : theme.textPrimary.color.opacity(CategoryPickerTokens.iconFillOpacity))
                }
                .overlay {
                    RoundedRectangle(cornerRadius: Spacing.s, style: .continuous)
                        .strokeBorder(selected ? draft.color.color : .clear,
                                      lineWidth: CategoryPickerTokens.selectionRing)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(symbol))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var deleteButton: some View {
        Button(role: .destructive) {
            guard let editing else { return }
            deletion = CategoryStore.deletionRequest(for: editing.id, in: modelContext)
        } label: {
            Label { Text(loc: "category.delete") } icon: { Image(systemName: "trash") }
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.s)
        }
        .buttonStyle(.bordered)
        .tint(.red)
        .padding(.top, Spacing.s)
    }

    // MARK: Сохранение

    private func save() {
        guard canSave else { return }
        if let editing {
            guard CategoryStore.update(editing.id, with: draft, in: modelContext) else { return }
            onSave(editing.id)
        } else {
            onSave(CategoryStore.insert(draft, in: modelContext))
        }
        dismiss()
    }
}

extension CategoryEditorSheet.Entry {
    init(_ category: TaskCategory) {
        self.init(id: category.id, name: category.name, iconName: category.iconName, colorHex: category.colorHex)
    }
}

extension HexColor {
    /// Цвет из системного `ColorPicker` (sRGB, без прозрачности).
    init?(swiftUIColor: Color) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard UIColor(swiftUIColor).getRed(&r, green: &g, blue: &b, alpha: &a) else { return nil }
        self.init(red: Double(min(max(r, 0), 1)), green: Double(min(max(g, 0), 1)),
                  blue: Double(min(max(b, 0), 1)))
    }
}

#if DEBUG
private let previewCategories: [CategoryEditorSheet.Entry] = [
    .init(id: UUID(), name: "Спорт", iconName: "figure.run", colorHex: "#34C759"),
    .init(id: UUID(), name: "Учёба", iconName: "book.fill", colorHex: "#007AFF"),
]

#Preview("Новая категория, светлая") {
    CategoryEditorSheet(existing: previewCategories)
        .environment(\.theme, BuiltInThemes.claudeLight)
}

#Preview("Правка категории, тёмная") {
    CategoryEditorSheet(existing: previewCategories, editing: previewCategories[0])
        .environment(\.theme, BuiltInThemes.midnight)
        .preferredColorScheme(.dark)
}
#endif
