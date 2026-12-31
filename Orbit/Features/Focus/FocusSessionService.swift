import SwiftUI

/// Сервис режима фокуса (§8): секундомер, привязка к задаче, позже — Live Activity,
/// Быстрые команды и запись `FocusSession`. Главная знает только этот протокол.
/// Сейчас — заглушка `InMemoryFocusService`; настоящая реализация — подэтап 7.1
/// (меняется только реализация и место создания в `OrbitApp`).
@MainActor
protocol FocusSessionService: AnyObject, Observable, Sendable {
    /// Идущая сессия или `nil`.
    var active: FocusSessionSnapshot? { get }
    /// Начать фокус (привязка к текущей задаче, если есть).
    func start(taskID: UUID?, at date: Date)
    /// Остановить фокус.
    func stop(at date: Date)
}

extension FocusSessionService {
    var isRunning: Bool { active != nil }
}

/// Заглушка: держит сессию в памяти, ничего не пишет в базу и не запускает системный фокус.
@MainActor
@Observable
final class InMemoryFocusService: FocusSessionService {
    private(set) var active: FocusSessionSnapshot?

    init(active: FocusSessionSnapshot? = nil) {
        self.active = active
    }

    func start(taskID: UUID?, at date: Date) {
        guard active == nil else { return }
        active = FocusSessionSnapshot(start: date, taskID: taskID)
    }

    func stop(at date: Date) {
        active = nil
    }
}

extension EnvironmentValues {
    /// Сервис фокуса. Задаётся в `OrbitApp`; без него кнопка фокуса неактивна (превью).
    @Entry var focusService: (any FocusSessionService)? = nil
}
