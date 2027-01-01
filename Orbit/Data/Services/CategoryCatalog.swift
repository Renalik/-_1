import Foundation

/// Иконки и цвета для новой категории (§5.3): ~120 SF Symbols в 12 группах и палитра из 24 цветов.
enum CategoryCatalog {
    struct IconGroup: Hashable, Sendable, Identifiable {
        /// Ключ строки названия группы: `category.iconGroup.<id>`.
        var id: String
        /// Слова для поиска (ru + en), кроме самих имён символов.
        var keywords: [String]
        var symbols: [String]
    }

    static let iconGroups: [IconGroup] = [
        IconGroup(id: "sport", keywords: ["спорт", "тренировка", "зал", "sport", "workout", "gym"], symbols: [
            "figure.run", "figure.walk", "dumbbell.fill", "figure.strengthtraining.traditional", "bicycle",
            "figure.pool.swim", "figure.yoga", "soccerball", "basketball.fill", "tennis.racket",
        ]),
        IconGroup(id: "study", keywords: ["учёба", "учеба", "школа", "университет", "study", "school"], symbols: [
            "book.fill", "books.vertical.fill", "graduationcap.fill", "pencil", "highlighter",
            "text.book.closed.fill", "backpack.fill", "brain.head.profile", "function", "character.book.closed.fill",
        ]),
        IconGroup(id: "work", keywords: ["работа", "офис", "work", "office", "job"], symbols: [
            "briefcase.fill", "laptopcomputer", "desktopcomputer", "chart.bar.fill", "doc.text.fill",
            "folder.fill", "envelope.fill", "calendar", "person.2.fill", "building.2.fill",
        ]),
        IconGroup(id: "games", keywords: ["игры", "гейминг", "games", "gaming", "play"], symbols: [
            "gamecontroller.fill", "dice.fill", "puzzlepiece.fill", "trophy.fill", "flag.checkered",
            "arcade.stick", "suit.spade.fill", "crown.fill", "target", "checkerboard.rectangle",
        ]),
        IconGroup(id: "home", keywords: ["дом", "уборка", "быт", "home", "house", "chores"], symbols: [
            "house.fill", "bed.double.fill", "sofa.fill", "washer.fill", "frying.pan.fill",
            "lightbulb.fill", "key.fill", "hammer.fill", "leaf.fill", "trash.fill",
        ]),
        IconGroup(id: "health", keywords: ["здоровье", "врач", "сон", "health", "doctor", "sleep"], symbols: [
            "heart.fill", "cross.case.fill", "pills.fill", "bed.double.circle.fill", "drop.fill",
            "lungs.fill", "stethoscope", "moon.zzz.fill", "figure.mind.and.body", "waveform.path.ecg",
        ]),
        IconGroup(id: "creative", keywords: ["творчество", "музыка", "рисование", "creative", "music", "art"], symbols: [
            "paintbrush.fill", "paintpalette.fill", "music.note", "guitars.fill", "pianokeys",
            "camera.fill", "pencil.and.scribble", "theatermasks.fill", "scissors", "mic.fill",
        ]),
        IconGroup(id: "rest", keywords: ["отдых", "хобби", "кино", "rest", "relax", "movie"], symbols: [
            "sun.max.fill", "beach.umbrella.fill", "tv.fill", "film.fill", "headphones",
            "popcorn.fill", "tent.fill", "mountain.2.fill", "cup.and.saucer.fill", "sparkles",
        ]),
        IconGroup(id: "food", keywords: ["еда", "готовка", "кухня", "food", "cooking", "meal"], symbols: [
            "fork.knife", "carrot.fill", "takeoutbag.and.cup.and.straw.fill", "birthday.cake.fill", "wineglass.fill",
            "mug.fill", "fish.fill", "basket.fill", "cart.fill", "refrigerator.fill",
        ]),
        IconGroup(id: "transport", keywords: ["транспорт", "дорога", "поездка", "transport", "travel", "car"], symbols: [
            "car.fill", "bus.fill", "tram.fill", "airplane", "scooter",
            "ferry.fill", "fuelpump.fill", "map.fill", "location.fill", "suitcase.fill",
        ]),
        IconGroup(id: "social", keywords: ["общение", "друзья", "семья", "social", "friends", "family"], symbols: [
            "person.3.fill", "bubble.left.and.bubble.right.fill", "phone.fill", "video.fill", "gift.fill",
            "heart.circle.fill", "hand.wave.fill", "figure.2.and.child.holdinghands", "party.popper.fill", "message.fill",
        ]),
        IconGroup(id: "other", keywords: ["прочее", "разное", "другое", "other", "misc"], symbols: [
            "star.fill", "bolt.fill", "flame.fill", "bell.fill", "bookmark.fill",
            "tag.fill", "checkmark.seal.fill", "globe", "creditcard.fill", "circle.grid.2x2.fill",
        ]),
    ]

    static var allSymbols: [String] { iconGroups.flatMap(\.symbols) }

    /// Иконка по умолчанию для новой категории.
    static let defaultSymbol = "star.fill"

    /// Палитра из 24 цветов: 12 оттенков круга в двух яркостях.
    static let palette: [HexColor] = [
        "#FF3B30", "#FF9500", "#FFCC00", "#34C759", "#00C7BE", "#30B0C7",
        "#32ADE6", "#007AFF", "#5856D6", "#AF52DE", "#FF2D55", "#A2845E",
        "#FF6961", "#FFB340", "#FFD426", "#63DA82", "#4FD8D2", "#5FC6D9",
        "#64C8F0", "#4DA2FF", "#8583F0", "#C786EA", "#FF6B8A", "#C2A17E",
    ]

    /// Группы с символами, подходящими под запрос: по имени группы, словам группы или имени символа.
    /// `groupTitles` — показанные названия групп (на языке интерфейса), тоже участвуют в поиске.
    static func search(_ query: String, groupTitles: [String: String] = [:]) -> [IconGroup] {
        let q = normalize(query)
        guard !q.isEmpty else { return iconGroups }
        return iconGroups.compactMap { group in
            let groupHit = group.keywords.contains { normalize($0).contains(q) }
                || normalize(groupTitles[group.id] ?? "").contains(q)
            if groupHit { return group }
            let symbols = group.symbols.filter { normalize($0.replacingOccurrences(of: ".", with: " ")).contains(q) }
            guard !symbols.isEmpty else { return nil }
            return IconGroup(id: group.id, keywords: group.keywords, symbols: symbols)
        }
    }

    static func normalize(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .replacingOccurrences(of: "ё", with: "е")
    }
}

/// Черновик новой категории: название, иконка, цвет (§5.3).
struct NewCategoryDraft: Hashable, Sendable {
    var name: String = ""
    var iconName: String = CategoryCatalog.defaultSymbol
    var color: HexColor

    static let nameLimit = 30

    var trimmedName: String {
        String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.nameLimit))
    }

    /// Можно сохранить: есть название и такой категории ещё нет (без учёта регистра).
    func canSave(existingNames: [String]) -> Bool {
        let name = CategoryCatalog.normalize(trimmedName)
        guard !name.isEmpty else { return false }
        return !existingNames.contains { CategoryCatalog.normalize($0) == name }
    }

    /// Правка что-то меняет: пробелы по краям и регистр hex не считаются изменением.
    func differs(from original: NewCategoryDraft) -> Bool {
        trimmedName != original.trimmedName
            || iconName != original.iconName
            || color.hexString.uppercased() != original.color.hexString.uppercased()
    }

    /// Цвет по умолчанию — первый из палитры, которого ещё нет у категорий.
    static func makeDefault(usedColors: [HexColor]) -> NewCategoryDraft {
        let used = Set(usedColors.map { $0.hexString.uppercased() })
        let color = CategoryCatalog.palette.first { !used.contains($0.hexString.uppercased()) } ?? CategoryCatalog.palette[0]
        return NewCategoryDraft(color: color)
    }
}

// MARK: - Список категорий (3.5)

extension NewCategoryDraft {
    /// Черновик для правки существующей категории (3.5). Непонятный hex заменяется первым цветом палитры.
    init(name: String, iconName: String, colorHex: String) {
        self.name = name
        self.iconName = iconName
        self.color = HexColor(hex: colorHex) ?? CategoryCatalog.palette[0]
    }
}

/// Что станет с задачами удаляемой категории (§5.3). Сами задачи никогда не удаляются.
enum CategoryDeletionFate: Hashable, Sendable {
    /// Задачи и задачи недели остаются без категории; в статистике они попадут в «Без категории».
    case uncategorize
    /// Задачи и задачи недели переходят в другую категорию вместе со своей историей.
    case moveTo(UUID)
}

/// Сколько записей держит категория: от этого зависит текст подтверждения удаления.
struct CategoryUsage: Hashable, Sendable {
    /// Все задачи дня с этой категорией, включая прошлые и отменённые.
    var tasks: Int = 0
    /// Задачи «Моей недели» (шаблоны), включая выключенные.
    var templates: Int = 0

    var isEmpty: Bool { tasks == 0 && templates == 0 }
}

/// Куда можно перенести задачи при удалении: все категории, кроме удаляемой, в порядке списка.
struct CategoryMoveTarget: Hashable, Sendable, Identifiable {
    let id: UUID
    let name: String
}

/// Запрос на удаление: всё, что нужно диалогу подтверждения.
struct CategoryDeletionRequest: Hashable, Sendable, Identifiable {
    let id: UUID
    let name: String
    let usage: CategoryUsage
    let targets: [CategoryMoveTarget]

    /// Варианты диалога: без задач только «Удалить», иначе перенос в каждую категорию и «Без категории».
    var fates: [CategoryDeletionFate] {
        guard !usage.isEmpty else { return [.uncategorize] }
        return targets.map { .moveTo($0.id) } + [.uncategorize]
    }
}

enum CategoryOrdering {
    /// Порядок после перетаскивания, как `move(fromOffsets:toOffset:)` у списка SwiftUI:
    /// `destination` считается в индексах исходного массива.
    static func moved<T>(_ items: [T], from source: IndexSet, to destination: Int) -> [T] {
        let valid = source.filteredIndexSet { $0 >= 0 && $0 < items.count }
        guard !valid.isEmpty else { return items }
        let moving = valid.map { items[$0] }
        var rest = items.enumerated().filter { !valid.contains($0.offset) }.map(\.element)
        let shift = valid.filter { $0 < destination }.count
        let index = min(max(destination - shift, 0), rest.count)
        rest.insert(contentsOf: moving, at: index)
        return rest
    }

    /// Новые значения `order` подряд с нуля: только для тех id, у которых порядок действительно поменялся.
    static func reindexed(_ ids: [UUID], current: [UUID: Int]) -> [UUID: Int] {
        var changes: [UUID: Int] = [:]
        for (index, id) in ids.enumerated() where current[id] != index {
            changes[id] = index
        }
        return changes
    }
}
