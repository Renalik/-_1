import Foundation
import UserNotifications

/// Разрешения, которые просит онбординг (экран 5) и настройки.
enum PermissionKind: String, CaseIterable, Identifiable, Sendable {
    case notifications
    case screenTime
    case focusShortcuts

    var id: String { rawValue }

    var titleKey: String { "permission.\(rawValue)" }
    var detailKey: String { "permission.\(rawValue).detail" }

    var systemImage: String {
        switch self {
        case .notifications: "bell.badge"
        case .screenTime: "hourglass"
        case .focusShortcuts: "square.2.layers.3d"
        }
    }
}

enum PermissionState: Equatable, Sendable {
    case notDetermined
    case granted
    case denied
    /// Выбор запомнен, настоящий запрос сделает будущая реализация (заглушка).
    case deferred
    /// Недоступно на этом устройстве / без entitlement.
    case unavailable
}

/// Сервис одного разрешения. Заглушки подменяются без смены интерфейса (§15).
@MainActor
protocol PermissionService {
    func currentState() async -> PermissionState
    func request() async -> PermissionState
}

/// Уведомления — настоящий запрос `UNUserNotificationCenter` (§12.3).
@MainActor
struct NotificationPermissionService: PermissionService {
    func currentState() async -> PermissionState {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: return .granted
        case .denied: return .denied
        case .notDetermined: return .notDetermined
        @unknown default: return .notDetermined
        }
    }

    func request() async -> PermissionState {
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge])
            return granted ? .granted : .denied
        } catch {
            return .denied
        }
    }
}

/// Заглушка: запоминает, что пользователь хочет включить разрешение, в App Group UserDefaults.
/// «Экранное время» → настоящее `AuthorizationCenter` в 7.6; «Быстрые команды фокуса» → 7.1.
/// Будущая реализация читает флаг и делает настоящий запрос.
@MainActor
struct DeferredPermissionService: PermissionService {
    let kind: PermissionKind
    var defaults: UserDefaults = AppGroup.defaults

    private var key: String {
        switch kind {
        case .notifications: SharedDefaultsKey.notificationsRequested
        case .screenTime: SharedDefaultsKey.screenTimeRequested
        case .focusShortcuts: SharedDefaultsKey.focusShortcutsRequested
        }
    }

    func currentState() async -> PermissionState {
        defaults.bool(forKey: key) ? .deferred : .notDetermined
    }

    func request() async -> PermissionState {
        defaults.set(true, forKey: key)
        return .deferred
    }
}

/// Набор сервисов разрешений. Здесь же меняется заглушка на настоящую реализацию.
@MainActor
enum PermissionServices {
    static func live() -> [PermissionKind: any PermissionService] {
        [
            .notifications: NotificationPermissionService(),
            .screenTime: DeferredPermissionService(kind: .screenTime),
            .focusShortcuts: DeferredPermissionService(kind: .focusShortcuts),
        ]
    }

    /// Для превью и тестов: ничего не спрашивает у системы.
    static func preview(defaults: UserDefaults) -> [PermissionKind: any PermissionService] {
        Dictionary(uniqueKeysWithValues: PermissionKind.allCases.map {
            ($0, DeferredPermissionService(kind: $0, defaults: defaults) as any PermissionService)
        })
    }
}
