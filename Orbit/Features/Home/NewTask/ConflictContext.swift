import Foundation

/// Всё, что нужно листу пересечения (§5.5). Лист общий для новой задачи, переноса на шкале (3.2)
/// и задачи «Моей недели» (3.4).
struct ConflictContext: Identifiable {
    enum Kind {
        /// Новая задача ещё не создана: черновик запишем после выбора.
        case create(NewTaskDraft)
        /// Задачу уже перенесли на шкале; `original` — где она была, чтобы вернуть.
        case edit(original: MinuteSpan)
        /// Задача шаблона ещё не сохранена; `id` — её id (для новой выдан при проверке и уйдёт в сохранение).
        /// `fromTimeline` — перенос блока в «Моей неделе»: тогда «закрыть» значит «вернуть как было»,
        /// иначе — вернуться к листу шаблона.
        case template(TemplateDraft, id: UUID, fromTimeline: Bool)
    }

    let kind: Kind
    /// Начало дня, на котором всё происходит (для шаблона — опорный день, дата не показывается).
    let day: Date
    /// Новая или перенесённая задача в новом окне.
    let new: BusyTask
    /// С кем ещё пересекается, кроме первой.
    let otherCount: Int
    let options: ConflictOptions
    let request: FreeSlotRequest
    let history: [HistoryTask]

    var id: UUID { new.id }
    var newID: UUID { new.id }

    var draft: NewTaskDraft? {
        if case .create(let draft) = kind { draft } else { nil }
    }

    var isEdit: Bool {
        if case .edit = kind { true } else { false }
    }

    var isTemplate: Bool {
        if case .template = kind { true } else { false }
    }

    /// Подпись своей задачи: «Новая», «Перенесённая» или «Эта задача недели».
    var subjectKey: String {
        switch kind {
        case .create: "home.conflict.new"
        case .edit: "schedule.conflict.moved"
        case .template: "template.conflict.subject"
        }
    }

    /// «Перенести новую» или «Перенести эту».
    var moveSubjectKey: String {
        switch kind {
        case .create: "home.conflict.moveNew"
        case .edit, .template: "schedule.conflict.moveMoved"
        }
    }

    /// Кнопка закрытия: «Не создавать», «Вернуть как было» или «Вернуться к правке».
    var dismissKey: String {
        switch kind {
        case .create: "home.conflict.cancelNew"
        case .edit: "schedule.conflict.undo"
        case .template(_, _, let fromTimeline): fromTimeline ? "schedule.conflict.undo" : "template.conflict.back"
        }
    }

    /// «Отменить одну» → своя: «Не создавать «…»», «Отменить «…»», «Не сохранять «…»» (формат с названием).
    var cancelSubjectKey: String {
        switch kind {
        case .create: "conflict.cancelOne.new"
        case .edit: "conflict.cancelOne.moved"
        case .template: "conflict.cancelOne.template"
        }
    }

    /// «Отменить одну» → существующая: задачу отменяем, задачу шаблона выключаем (формат с названием).
    var cancelExistingKey: String { isTemplate ? "conflict.cancelOne.templateExisting" : "conflict.cancelOne.existing" }
}
