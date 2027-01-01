import SwiftUI

/// Раскрытый месяц (§5.1): листание стрелками и свайпом, тап по дню выбирает его и сворачивает сетку.
struct ScheduleMonthGrid: View {
    let month: Date
    let selected: Date
    let today: Date
    let dots: [Date: [Color]]
    let calendar: OrbitCalendar
    let onShiftMonth: (Int) -> Void
    let onPick: (Date) -> Void

    @Environment(\.theme) private var theme
    @Environment(\.locale) private var locale

    private var grid: MonthGrid { MonthGrid.make(containing: month, calendar: calendar) }

    var body: some View {
        let grid = grid
        VStack(spacing: Spacing.s) {
            HStack {
                arrow("chevron.left", key: "schedule.month.previous") { onShiftMonth(-1) }
                Spacer()
                Text(verbatim: CalendarText.monthTitle(grid.month, locale: locale, calendar: calendar))
                    .font(.headline)
                    .foregroundStyle(theme.textPrimary.color)
                    .contentTransition(.numericText())
                Spacer()
                arrow("chevron.right", key: "schedule.month.next") { onShiftMonth(1) }
            }

            HStack(spacing: 0) {
                ForEach(1...7, id: \.self) { weekday in
                    Text(verbatim: CalendarText.shortWeekday(weekday, locale: locale, calendar: calendar))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(theme.textSecondary.color)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)

            VStack(spacing: Spacing.xs) {
                ForEach(grid.weeks, id: \.self) { week in
                    HStack(spacing: 0) {
                        ForEach(week, id: \.self) { day in
                            ScheduleDayCell(
                                day: day,
                                isSelected: calendar.isSameDay(day, selected),
                                isToday: calendar.isSameDay(day, today),
                                isInMonth: grid.contains(day, calendar: calendar),
                                dots: dots[day] ?? [],
                                calendar: calendar,
                                onTap: { onPick(day) })
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
        }
        .padding(Spacing.cardPadding)
        .themedCardSurface(block: .scheduleWeekStrip)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    let dx = value.translation.width
                    guard abs(dx) > abs(value.translation.height), abs(dx) > 40 else { return }
                    onShiftMonth(dx < 0 ? 1 : -1)
                }
        )
    }

    private func arrow(_ systemImage: String, key: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(theme.accent.color)
                .frame(width: Sizes.iconButton, height: Sizes.iconButton)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(loc: key))
    }
}

#if DEBUG
#Preview("Месяц — светлая") {
    ScheduleMonthGrid(month: .now, selected: .now, today: .now, dots: [:], calendar: .current,
                      onShiftMonth: { _ in }, onPick: { _ in })
        .padding()
        .background { ThemedBackground() }
        .environment(\.theme, BuiltInThemes.claudeLight)
}

#Preview("Месяц — тёмная") {
    ScheduleMonthGrid(month: .now, selected: .now, today: .now, dots: [:], calendar: .current,
                      onShiftMonth: { _ in }, onPick: { _ in })
        .padding()
        .background { ThemedBackground() }
        .environment(\.theme, BuiltInThemes.midnight)
        .preferredColorScheme(.dark)
}
#endif
