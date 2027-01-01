import SwiftUI

/// Полоса недели Пн–Вс (§5.1): числа с цветными точками задач, свайп листает недели.
/// Страницы ленивые (`LazyHStack`), поэтому запас в ±5 лет ничего не стоит.
struct ScheduleWeekStrip: View {
    let paging: WeekPaging
    @Binding var visibleWeek: Int?
    let selected: Date
    let today: Date
    let dots: [Date: [Color]]
    let calendar: OrbitCalendar
    let onPick: (Date) -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(paging.offsets, id: \.self) { offset in
                    week(paging.days(at: offset))
                        .padding(.horizontal, Spacing.s)
                        .containerRelativeFrame(.horizontal)
                        .id(offset)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $visibleWeek)
        .scrollIndicators(.hidden)
        .frame(height: ScheduleTokens.weekStripHeight)
        .themedCardSurface(block: .scheduleWeekStrip)
        .padding(.horizontal, Spacing.screenEdge)
        .onAppear {
            if visibleWeek == nil { visibleWeek = paging.offset(of: selected) }
        }
    }

    private func week(_ days: [Date]) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(days.enumerated()), id: \.element) { index, day in
                ScheduleDayCell(
                    day: day,
                    weekdayLabel: CalendarText.shortWeekday(index + 1, locale: locale, calendar: calendar),
                    isSelected: calendar.isSameDay(day, selected),
                    isToday: calendar.isSameDay(day, today),
                    isInMonth: true,
                    dots: dots[day] ?? [],
                    calendar: calendar,
                    onTap: { onPick(day) })
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(maxHeight: .infinity)
    }
}

/// Ячейка дня для полосы недели и сетки месяца: (день недели), число в круге, точки задач.
struct ScheduleDayCell: View {
    let day: Date
    /// «Пн» в полосе недели; в сетке месяца дни недели стоят строкой сверху.
    var weekdayLabel: String?
    let isSelected: Bool
    let isToday: Bool
    /// Дни соседних месяцев по краям сетки — приглушённые.
    let isInMonth: Bool
    let dots: [Color]
    let calendar: OrbitCalendar
    let onTap: () -> Void

    @Environment(\.theme) private var theme
    @Environment(\.locale) private var locale

    private var number: String {
        String(calendar.calendar.component(.day, from: day))
    }

    private var numberColor: Color {
        if isSelected { return theme.accent.isLight ? .black : .white }
        if isToday { return theme.accent.color }
        return isInMonth ? theme.textPrimary.color : theme.textSecondary.color.opacity(0.6)
    }

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: Spacing.xs) {
                if let weekdayLabel {
                    Text(verbatim: weekdayLabel)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(isToday ? theme.accent.color : theme.textSecondary.color)
                }
                Text(verbatim: number)
                    .font(.callout.weight(isSelected || isToday ? .bold : .regular).monospacedDigit())
                    .foregroundStyle(numberColor)
                    .frame(width: ScheduleTokens.dayCircle, height: ScheduleTokens.dayCircle)
                    .background {
                        Circle()
                            .fill(isSelected ? theme.accent.color : .clear)
                    }
                    .overlay {
                        if isToday && !isSelected {
                            Circle().strokeBorder(theme.accent.color.opacity(0.5), lineWidth: 1)
                        }
                    }
                HStack(spacing: 2) {
                    ForEach(Array(dots.enumerated()), id: \.offset) { _, color in
                        Circle()
                            .fill(color.opacity(isInMonth ? 1 : 0.5))
                            .frame(width: ScheduleTokens.dot, height: ScheduleTokens.dot)
                    }
                }
                .frame(height: ScheduleTokens.dot)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: CalendarText.fullDay(day, locale: locale, calendar: calendar)))
        .accessibilityValue(dots.isEmpty ? Text(verbatim: "") : Text(loc: "schedule.day.hasTasks"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
