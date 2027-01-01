import SwiftUI
import SwiftData

/// Вкладка «Расписание» (§5): сверху стеклянный сегмент на всю ширину «Календарь | Моя неделя».
/// «Календарь» (§5.1) — полоса недели, месяц, шкала дня; «Моя неделя» (§5.2) — этап 3.3.
struct ScheduleView: View {
    @Environment(\.appClock) private var clock

    var body: some View {
        NavigationStack {
            // Раз в минуту: красная линия «сейчас» и подсветка сегодняшнего дня.
            TimelineView(.everyMinute) { context in
                ScheduleContent(now: clock.now(context.date))
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

/// Режим вкладки: календарь разовых задач или постоянный шаблон недели.
enum ScheduleMode: String, CaseIterable, Hashable, Sendable {
    case calendar
    case myWeek

    var titleKey: String { "schedule.mode.\(rawValue)" }
}

/// Состояние вкладки, которое переживает переключение сегмента:
/// выбранный день, листание недель и масштаб шкалы.
struct ScheduleContent: View {
    let now: Date
    let calendar: OrbitCalendar

    @State private var mode: ScheduleMode = .calendar
    @State private var selected: Date
    /// Точка отсчёта недель фиксируется при открытии, чтобы смена дня в полночь не сдвигала страницы.
    @State private var paging: WeekPaging
    @State private var hourHeight: CGFloat = ScheduleTokens.hourHeight

    init(now: Date, calendar: OrbitCalendar = .current) {
        self.now = now
        self.calendar = calendar
        _selected = State(initialValue: calendar.startOfDay(now))
        _paging = State(initialValue: WeekPaging(today: now, calendar: calendar))
    }

    var body: some View {
        VStack(spacing: Spacing.m) {
            GlassSegmentedControl(selection: $mode, options: ScheduleMode.allCases, block: .scheduleSegment) { mode in
                Text(loc: mode.titleKey)
            }
            .padding(.horizontal, Spacing.screenEdge)

            switch mode {
            case .calendar:
                ScheduleCalendarView(now: now, paging: paging, calendar: calendar,
                                     selected: $selected, hourHeight: $hourHeight)
            case .myWeek:
                WeekTemplateView(now: now, hourHeight: $hourHeight, calendar: calendar)
            }
        }
        .padding(.top, Spacing.s)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background { ThemedBackground() }
    }
}

#if DEBUG
#Preview("Расписание — светлая") {
    ScheduleView()
        .modelContainer(HomePreviewData.container())
        .environment(\.theme, BuiltInThemes.claudeLight)
        .preferredColorScheme(.light)
}

#Preview("Расписание — тёмная") {
    ScheduleView()
        .modelContainer(HomePreviewData.container())
        .environment(\.theme, BuiltInThemes.midnight)
        .preferredColorScheme(.dark)
}

#Preview("Расписание — пусто, тёмная") {
    ScheduleView()
        .modelContainer(HomePreviewData.container(withData: false, userName: ""))
        .environment(\.theme, BuiltInThemes.claudeDark)
        .preferredColorScheme(.dark)
}
#endif
