import SwiftUI
import SwiftData
import UIKit

/// Корень: выбирает тему под схему окна, навязывает схему/шрифт/язык и держит таббар.
/// При первом запуске (`AppSettings.onboardingCompleted == false`) показывает онбординг (§13).
struct RootView: View {
    @Environment(ThemeManager.self) private var themeManager
    @Environment(LanguageManager.self) private var languageManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \CustomThemeRecord.createdAt) private var customThemeRecords: [CustomThemeRecord]
    @Query private var settingsRecords: [AppSettings]

    @State private var selectedTab: AppTab = .home
    /// Тема, выбранная на экране 2 онбординга: перекрашивает его сразу, даже если не совпадает со схемой системы.
    @State private var onboardingPreviewThemeID: String?
    @State private var showsConfetti = false

    #if DEBUG
    /// Сдвиг «сейчас» с отладочного экрана (§4.2: увидеть все режимы главной).
    @AppStorage(DebugDefaultsKey.nowOffset) private var debugNowOffset: Double = 0
    #endif

    /// Часы приложения: в релизе всегда реальное время.
    private var appClock: AppClock {
        #if DEBUG
        return AppClock(offset: debugNowOffset)
        #else
        return .live
        #endif
    }

    /// Сколько держать конфетти на экране.
    private static let confettiDuration: Duration = .seconds(3.5)

    private var needsOnboarding: Bool {
        !(settingsRecords.first?.onboardingCompleted ?? false)
    }

    private var onboardingPreviewTheme: Theme? {
        guard needsOnboarding else { return nil }
        return onboardingPreviewThemeID.flatMap(themeManager.theme(id:))
    }

    var body: some View {
        let theme = onboardingPreviewTheme ?? themeManager.theme(for: colorScheme)

        Group {
            if needsOnboarding {
                OnboardingView(previewThemeID: $onboardingPreviewThemeID) {
                    showsConfetti = true
                }
                .transition(.opacity)
            } else {
                MainTabView(selection: $selectedTab)
                    .transition(.opacity)
            }
        }
        .animation(Motion.standard(reduceMotion: reduceMotion), value: needsOnboarding)
        // При смене языка пересобираем дерево, чтобы все тексты перечитались из нужного .lproj.
        .id(languageManager.language)
        .overlay {
            if showsConfetti {
                ConfettiView()
            }
        }
        .environment(\.theme, theme)
        .environment(\.appClock, appClock)
        .environment(\.locale, languageManager.locale)
        .fontDesign(theme.fontDesign)
        .tint(theme.accent.color)
        .preferredColorScheme(onboardingPreviewTheme?.colorScheme ?? themeManager.preferredColorScheme)
        .task(id: customThemeRecords.map(\.updatedAt)) {
            themeManager.setCustomThemes(customThemeRecords.compactMap(\.theme))
        }
        .task(id: showsConfetti) {
            guard showsConfetti else { return }
            try? await Task.sleep(for: Self.confettiDuration)
            showsConfetti = false
        }
        .onChange(of: needsOnboarding) { _, needs in
            if !needs { onboardingPreviewThemeID = nil }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { DayMaintenance.run(in: modelContext) }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            // Полночь / смена пояса: пометить пропуски и догенерировать дни.
            DayMaintenance.run(in: modelContext)
        }
        .onChange(of: themeManager.mode) { syncSettings() }
        .onChange(of: themeManager.activeLightID) { syncSettings() }
        .onChange(of: themeManager.activeDarkID) { syncSettings() }
        .onChange(of: languageManager.language) { syncSettings() }
    }

    /// Зеркалирование в синглтон `AppSettings` (источник для бэкапа, §12.5).
    private func syncSettings() {
        let settings = DataBootstrap.settings(in: modelContext)
        settings.appearanceMode = themeManager.mode
        settings.activeLightThemeID = themeManager.activeLightID
        settings.activeDarkThemeID = themeManager.activeDarkID
        settings.language = languageManager.language
        try? modelContext.save()
    }
}
