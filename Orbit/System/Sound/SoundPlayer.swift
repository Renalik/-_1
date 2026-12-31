import SwiftUI
import os

/// Короткие звуки приложения (§11 «Звуки»): файлы `.caf` ≤ 1 с в `Resources/Sounds/`.
enum AppSound: String, CaseIterable, Sendable {
    case check
    case partial
    /// 100 % дня (§4.2).
    case complete
    case streakUp = "streak_up"
    case levelUp = "levelup"
    case focusStart = "focus_start"
    case focusStop = "focus_stop"
    case notify

    /// Имя файла без расширения в `Resources/Sounds/`.
    var fileName: String { rawValue }
}

/// Проигрывание звуков. Вью знают только этот протокол (`@Environment(\.soundPlayer)`).
/// Сейчас — заглушка `SilentSoundPlayer`; настоящий менеджер (`AVAudioPlayer`, категория `.ambient`,
/// фолбэк на системные звуки, громкость и тумблер из настроек) — подэтап 6.6:
/// меняется только реализация и место создания в `OrbitApp`.
@MainActor
protocol SoundPlaying: AnyObject, Sendable {
    func play(_ sound: AppSound)
}

/// Заглушка: ничего не играет, только пишет в лог и запоминает последний звук (превью, тесты).
@MainActor
final class SilentSoundPlayer: SoundPlaying {
    private(set) var played: [AppSound] = []
    private let logger = Logger(subsystem: "orbit", category: "sound")

    init() {}

    func play(_ sound: AppSound) {
        played.append(sound)
        logger.debug("sound stub: \(sound.rawValue, privacy: .public)")
    }
}

extension EnvironmentValues {
    /// Звуки. Задаётся в `OrbitApp`; без него (превью) звуков нет.
    @Entry var soundPlayer: (any SoundPlaying)? = nil
}
