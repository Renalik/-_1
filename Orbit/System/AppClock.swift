import SwiftUI

/// Часы приложения. В релизе — реальное время; в DEBUG можно сдвинуть «сейчас»
/// с отладочного экрана, чтобы увидеть все режимы главной (§4.2).
/// Всё, что зависит от «сейчас» на главной, берёт время отсюда: `clock.now(context.date)`.
struct AppClock: Equatable, Sendable {
    /// Сдвиг относительно реального времени, секунды.
    var offset: TimeInterval = 0

    static let live = AppClock()

    func now(_ real: Date = Date()) -> Date {
        real.addingTimeInterval(offset)
    }

    var isShifted: Bool { offset != 0 }
}

extension EnvironmentValues {
    /// Часы приложения (`RootView` задаёт сдвиг только в DEBUG).
    @Entry var appClock: AppClock = .live
}

#if DEBUG
/// Ключи отладочных настроек (только в приложении, не в App Group).
enum DebugDefaultsKey {
    static let nowOffset = "orbit.debug.nowOffset"
}
#endif
