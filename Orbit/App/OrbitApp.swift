import SwiftUI
import SwiftData

@main
struct OrbitApp: App {
    @State private var themeManager = ThemeManager()
    @State private var languageManager = LanguageManager()
    /// Режим фокуса: заглушка до 7.1 (там меняется только реализация).
    @State private var focusService = InMemoryFocusService()
    /// Звуки: заглушка до 6.6 (там меняется только реализация).
    @State private var soundPlayer = SilentSoundPlayer()

    private let container: ModelContainer

    init() {
        let container = OrbitModelContainer.make()
        self.container = container
        DataBootstrap.run(in: container.mainContext)
        DayMaintenance.run(in: container.mainContext)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(themeManager)
                .environment(languageManager)
                .environment(\.focusService, focusService)
                .environment(\.soundPlayer, soundPlayer)
        }
        .modelContainer(container)
    }
}
