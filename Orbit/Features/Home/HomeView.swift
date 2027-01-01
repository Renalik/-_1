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
    /// Стрик перед последней отметкой — чтобы заметить новый уровень (§3, §4.5).
    @State private var lastStreak: StreakPreview?
    @State private var streakTick = 0

    @Environment(\.modelContext) private var modelContext
    @Environment(\.soundPlayer) private var soundPlayer
    @Environment(\.theme) private var theme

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
        let byID = categoriesByID
        return tasks.map { $0.gaugeInput(category: $0.categoryID.flatMap { byID[$0] }) }
    }

    private var categoriesByID: [UUID: TaskCategory] {
        Dictionary(categories.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// Строки блока «Задачи дня» (§4.5): время 12/24 ч по настройке, без времени — `nil`.
    private var taskRows: [TaskRowModel] {
        let byID = categoriesByID
        let use24Hour = settings?.use24HourTime ?? false
        return tasks.map { task in
            let category = task.categoryID.flatMap { byID[$0] }
            return TaskRowModel(id: task.id, title: task.title,
                                timeText: task.isAllDay ? nil
                                    : TaskTimeText.range(start: task.start, end: task.end, use24Hour: use24Hour),
                                status: task.status, partialPercent: task.partialPercent,
                                color: category.flatMap { HexColor(hex: $0.colorHex) } ?? theme.accent,
                                iconName: category?.iconName, categoryName: category?.name,
                                focusLinked: task.focusLinked)
        }
    }

    private var taskEntries: [TaskListEntry] {
        tasks.map { TaskListEntry(id: $0.id, start: $0.start, end: $0.end, isAllDay: $0.isAllDay,
                                  status: $0.status, title: $0.title) }
    }

    /// Стрик с учётом сегодняшних отметок — пересчитывается сразу (§4.5-6), в базу не пишется:
    /// засчитывание дня — дело полуночного пересчёта.
    private var streakPreview: StreakPreview {
        guard let streak else { return StreakPreview(count: 0, countsToday: false, isBroken: false) }
        let engine = StreakEngine(rules: StreakRules(threshold: settings?.streakThreshold ?? 70))
        return StreakPreview.make(state: streak.snapshot,
                                  todayOutcome: DayProgressCalculator.outcome(for: tasks.map(\.scoreInput)),
                                  now: now, engine: engine)
    }

    /// Отметка задачи из списка: статус, процент и время выполнения пишутся в базу,
    /// `@Query` сразу пересчитывает прогресс-бар, «Статистику» и стрик.
    private func apply(_ id: UUID, _ action: TaskStatusAction) {
        guard let task = tasks.first(where: { $0.id == id }) else { return }
        let change = TaskStatusChange.applying(action, at: now)
        task.status = change.status
        task.partialPercent = change.partialPercent
        task.completedAt = change.completedAt
        try? modelContext.save()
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
                           streakCount: streakPreview.count,
                           streakBroken: streakPreview.isBroken,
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

                HomeTaskList(rows: taskRows, entries: taskEntries, onAction: apply)

                HomeHeatmap(today: now, shape: settings?.heatmapCellShape ?? .roundedSquare) {
                    tapCount += 1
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
        .sensoryFeedback(.success, trigger: streakTick)
        .onAppear { lastStreak = streakPreview }
        .onChange(of: streakPreview) { old, new in
            if StreakPreview.didLevelUp(from: lastStreak ?? old, to: new) {
                streakTick += 1
                soundPlayer?.play(.streakUp)
            }
            lastStreak = new
        }
        .sheet(isPresented: $showsNewTask) {
            NewTaskSheet(now: now)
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
