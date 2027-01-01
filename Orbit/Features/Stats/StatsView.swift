import SwiftData
import SwiftUI

/// Вкладка «Статистика» (§6). Этап 4.2: верх с периодом, тройные кольца и переключатель метрики.
/// График, категории и остальные блоки добавляются на этапах 4.3–4.6.
struct StatsView: View {
    @Environment(\.appClock) private var clock

    /// Период и метрика живут здесь, чтобы не сбрасываться при ежеминутном обновлении.
    @State private var period: StatsPeriod?
    @State private var metric: StatsMetric = .completion

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { context in
                let now = clock.now(context.date)
                let current = period ?? StatsPeriod(.day, containing: now)
                StatsScreen(now: now, period: Binding(get: { current }, set: { period = $0 }), metric: $metric)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

/// Экран статистики без запросов: верх и блок колец.
private struct StatsScreen: View {
    let now: Date
    @Binding var period: StatsPeriod
    @Binding var metric: StatsMetric

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.blockGap) {
                StatsPeriodHeader(period: $period, today: now)
                StatsPeriodContent(period: period, now: now, metric: $metric)
                    // Новый период — новые запросы SwiftData.
                    .id(period)
            }
            .padding(.horizontal, Spacing.screenEdge)
            .padding(.vertical, Spacing.l)
        }
        .scrollIndicators(.hidden)
        .background { ThemedBackground() }
    }
}

/// Данные одного периода: запросы задач, экранного времени и сессий фокуса, затем кольца.
private struct StatsPeriodContent: View {
    let period: StatsPeriod
    let now: Date
    @Binding var metric: StatsMetric

    @Query private var tasks: [TaskItem]
    @Query private var screenDays: [ScreenTimeDay]
    @Query private var sessions: [FocusSession]
    @Query private var settingsRecords: [AppSettings]

    private let calendar: OrbitCalendar

    init(period: StatsPeriod, now: Date, metric: Binding<StatsMetric>, calendar: OrbitCalendar = .current) {
        self.period = period
        self.now = now
        self._metric = metric
        self.calendar = calendar
        let from = period.start, to = period.end
        // Сессия, начатая вечером накануне, может заходить в период: берём день с запасом,
        // а расчёт сам обрезает минуты по границам периода.
        let sessionsFrom = calendar.calendar.date(byAdding: .day, value: -1, to: from) ?? from
        _tasks = Query(filter: #Predicate<TaskItem> { $0.date >= from && $0.date < to })
        _screenDays = Query(filter: #Predicate<ScreenTimeDay> { $0.date >= from && $0.date < to })
        _sessions = Query(filter: #Predicate<FocusSession> { $0.start >= sessionsFrom && $0.start < to })
    }

    private var data: StatsData {
        StatsData(tasks: tasks.map(\.statsInput),
                  screenDays: screenDays.map(\.statsInput),
                  focusSessions: sessions.map(\.statsInput),
                  goals: settingsRecords.first?.statsGoals ?? StatsGoals())
    }

    var body: some View {
        StatsRingsCard(rings: StatsCalculator.rings(for: period, data: data, now: now, calendar: calendar),
                       metric: $metric)
    }
}

#if DEBUG
#Preview("Статистика — светлая") {
    StatsView()
        .modelContainer(HomePreviewData.container())
        .environment(\.theme, BuiltInThemes.claudeLight)
}

#Preview("Статистика — тёмная") {
    StatsView()
        .modelContainer(HomePreviewData.container())
        .environment(\.theme, BuiltInThemes.claudeDark)
        .preferredColorScheme(.dark)
}

#Preview("Статистика — пусто") {
    StatsView()
        .modelContainer(HomePreviewData.container(withData: false, userName: ""))
        .environment(\.theme, BuiltInThemes.midnight)
        .preferredColorScheme(.dark)
}
#endif
