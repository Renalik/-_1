import SwiftUI
import SwiftData

/// Главная (§4). Сверху вниз: шапка, прогресс-бар 270° (`HomeGauge`), «Статистика» + «Новая задача»,
/// экранное время; задачи дня (2.6) и тепловая карта (2.7) встанут ниже.
/// Вся страница скроллится, нативный таббар плавает поверх.
struct HomeView: View {
    /// Переход на вкладку «Статистика» (блок §4.3 и огонёк стрика).
    var onOpenStats: () -> Void = {}

    @Environment(\.appClock) private var clock

    var body: some View {
        NavigationStack {
            // Раз в минуту: приветствие по времени суток, смена дня в полночь.
            TimelineView(.everyMinute) { context in
                let now = clock.now(context.date)
                HomeContent(now: now, onOpenStats: onOpenStats)
                    // Новый день — новые запросы задач и экранного времени.
                    .id(OrbitCalendar.current.startOfDay(now))
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

/// Содержимое главной для конкретного дня: запросы SwiftData и порядок блоков.
struct HomeContent: View {
    let now: Date
    var onOpenStats: () -> Void

    @Query private var tasks: [TaskItem]
    @Query private var screenTimeDays: [ScreenTimeDay]
    @Query private var settingsRecords: [AppSettings]
    @Query private var streakRecords: [StreakStateRecord]
    @Query(sort: \TaskCategory.order) private var categories: [TaskCategory]

    @State private var showsNewTask = false
    @State private var showsScreenTime = false
    @State private var tapCount = 0

    private let day: Date

    init(now: Date, calendar: OrbitCalendar = .current, onOpenStats: @escaping () -> Void) {
        self.now = now
        self.onOpenStats = onOpenStats
        let day = calendar.startOfDay(now)
        let next = calendar.addingDays(1, to: day)
        self.day = day
        _tasks = Query(filter: #Predicate<TaskItem> { $0.date >= day && $0.date < next }, sort: \TaskItem.start)
        _screenTimeDays = Query(filter: #Predicate<ScreenTimeDay> { $0.date >= day && $0.date < next })
    }

    private var settings: AppSettings? { settingsRecords.first }
    private var streak: StreakStateRecord? { streakRecords.first }
    private var summary: DaySummary { DaySummary(tasks: tasks.map(\.scoreInput)) }
    private var screenTime: ScreenTimeReading { screenTimeDays.first?.reading ?? ScreenTimeReading() }
    private var phoneLimit: Int { settings?.phoneLimitMinutes ?? OnboardingRules.defaultPhoneLimitMinutes }

    /// Задачи дня для прогресс-бара (§4.2) — с иконкой и цветом категории.
    private var gaugeTasks: [GaugeTaskInput] {
        let byID = Dictionary(categories.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return tasks.map { $0.gaugeInput(category: $0.categoryID.flatMap { byID[$0] }) }
    }

    /// Задача, идущая сейчас (для привязки фокус-сессии, §8) — та же, что в прогресс-баре.
    private var currentTaskID: UUID? {
        GaugeState.currentTask(in: gaugeTasks, now: now)?.id
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.blockGap) {
                HomeHeader(now: now,
                           userName: settings?.userName ?? "",
                           streakCount: streak?.current ?? 0,
                           streakBroken: streak?.brokenOn != nil,
                           currentTaskID: currentTaskID,
                           onOpenStreak: onOpenStats)

                HomeGauge(tasks: gaugeTasks, styleKind: settings?.gaugeStyle ?? .halo)

                HomePairedBlocks(summary: summary,
                                 onOpenStats: {
                                     tapCount += 1
                                     onOpenStats()
                                 },
                                 onNewTask: {
                                     tapCount += 1
                                     showsNewTask = true
                                 })

                ScreenTimeCard(reading: screenTime, limitMinutes: phoneLimit) {
                    tapCount += 1
                    showsScreenTime = true
                }
            }
            .padding(.horizontal, Spacing.screenEdge)
            .padding(.top, Spacing.s)
            .padding(.bottom, Spacing.xxl)
        }
        .scrollIndicators(.hidden)
        .background { ThemedBackground() }
        .sensoryFeedback(.impact(weight: .light), trigger: tapCount)
        .sensoryFeedback(.impact(weight: .light), trigger: screenTime.effectiveMinutes)
        .sheet(isPresented: $showsNewTask) {
            NewTaskSheet()
        }
        .sheet(isPresented: $showsScreenTime) {
            ScreenTimeSheet(day: day, reading: screenTime)
        }
    }
}

#if DEBUG
/// Данные для превью главной: база в памяти с отладочным набором за 90 дней.
@MainActor
enum HomePreviewData {
    static func container(withData: Bool = true, userName: String = "Alex") -> ModelContainer {
        let container = OrbitModelContainer.memory()
        let context = container.mainContext
        DataBootstrap.run(in: context)
        DataBootstrap.settings(in: context).userName = userName
        if withData { DebugDataStore.generate(in: context) }
        try? context.save()
        return container
    }
}

#Preview("Главная — светлая") {
    HomeView()
        .modelContainer(HomePreviewData.container())
        .environment(\.focusService, InMemoryFocusService())
        .environment(\.theme, BuiltInThemes.claudeLight)
        .preferredColorScheme(.light)
}

#Preview("Главная — тёмная, фокус идёт") {
    HomeView()
        .modelContainer(HomePreviewData.container())
        .environment(\.focusService, InMemoryFocusService(active: FocusSessionSnapshot(start: .now.addingTimeInterval(-2533))))
        .environment(\.theme, BuiltInThemes.midnight)
        .preferredColorScheme(.dark)
}

#Preview("Главная — пусто, тёмная") {
    HomeView()
        .modelContainer(HomePreviewData.container(withData: false, userName: ""))
        .environment(\.focusService, InMemoryFocusService())
        .environment(\.theme, BuiltInThemes.claudeDark)
        .preferredColorScheme(.dark)
}
#endif
