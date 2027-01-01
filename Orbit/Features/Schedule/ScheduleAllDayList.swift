import SwiftUI

/// Задачи «весь день» над шкалой (§5.1): до `ScheduleTokens.allDayVisibleLimit` строк, остальное под «ещё N».
struct ScheduleAllDayList: View {
    let items: [ScheduleBlockModel]
    /// Тап по строке (3.3): экземпляр шаблона в календаре, задача шаблона в «Моей неделе».
    var onTap: ((UUID) -> Void)? = nil

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isExpanded = false

    private static let rowHeight: CGFloat = 26

    private var limit: Int { ScheduleTokens.allDayVisibleLimit }
    private var visible: [ScheduleBlockModel] { isExpanded ? items : Array(items.prefix(limit)) }
    private var hiddenCount: Int { max(items.count - limit, 0) }

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.s) {
            Text(loc: "schedule.allDay")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(theme.textSecondary.color)
                .frame(width: ScheduleTokens.gutterWidth - Spacing.s, alignment: .trailing)
                .padding(.top, Spacing.xs)
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: ScheduleTokens.blockGap) {
                ForEach(visible) { item in
                    ScheduleTaskBlock(block: item, height: Self.rowHeight)
                        .frame(height: Self.rowHeight)
                        .contentShape(Rectangle())
                        .onTapGesture { onTap?(item.id) }
                        .accessibilityAddTraits(onTap == nil ? [] : .isButton)
                        .accessibilityAction { onTap?(item.id) }
                }
                if hiddenCount > 0 {
                    Button(action: toggle) {
                        Text(isExpanded ? L10n.string("schedule.allDay.less")
                                        : L10n.format("schedule.allDay.more", hiddenCount))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(theme.accent.color)
                            .frame(minHeight: Self.rowHeight)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func toggle() {
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) { isExpanded.toggle() }
    }
}

/// Пять задач на весь день: три видны, две под «ещё 2».
private struct ScheduleAllDaySamples: View {
    var body: some View {
        let colors = [HexColor(red: 0.2, green: 0.5, blue: 1), HexColor(red: 0.95, green: 0.6, blue: 0.2)]
        let titles = ["День рождения Ани", "Отпуск", "Дедлайн отчёта", "Переезд", "Конференция"]
        ScheduleAllDayList(items: titles.enumerated().map { index, title in
            ScheduleBlockModel(id: UUID(), title: title, timeText: "", span: nil,
                               color: colors[index % colors.count], iconName: index == 0 ? "gift" : nil,
                               isRepeating: index == 1, status: index == 2 ? .done : .pending)
        })
        .padding()
        .frame(width: 360)
        .background { ThemedBackground() }
    }
}

#Preview("Весь день — светлая") {
    ScheduleAllDaySamples()
        .environment(\.theme, BuiltInThemes.claudeLight)
}

#Preview("Весь день — тёмная") {
    ScheduleAllDaySamples()
        .environment(\.theme, BuiltInThemes.midnight)
        .preferredColorScheme(.dark)
}
