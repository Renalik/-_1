import SwiftUI

/// Блок задачи на шкале дня (§5.1): заливка цветом категории, полоса слева, иконка, название и время.
/// Время уходит во вторую строку, только когда блок достаточно высокий (`ScheduleTokens.blockTwoLineHeight`).
/// Отменённые — приглушённые и зачёркнутые, выполненные — зачёркнутые.
struct ScheduleTaskBlock: View {
    let block: ScheduleBlockModel
    let height: CGFloat

    @Environment(\.theme) private var theme

    private var isTwoLine: Bool { height >= ScheduleTokens.blockTwoLineHeight }
    private var isStruck: Bool { block.isDone || block.isCancelled }
    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: ScheduleTokens.blockCornerRadius, style: .continuous)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Rectangle()
                .fill(block.color.color)
                .frame(width: ScheduleTokens.blockStripe)
            content
                .padding(.horizontal, Spacing.s)
                .padding(.vertical, isTwoLine ? Spacing.xs : 2)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(block.color.color.opacity(ScheduleTokens.blockFillOpacity))
        .clipShape(shape)
        .opacity(block.isCancelled ? ScheduleTokens.cancelledOpacity : 1)
        .contentShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(block.title))
        .accessibilityValue(Text(accessibilityValue))
    }

    @ViewBuilder
    private var content: some View {
        if isTwoLine {
            VStack(alignment: .leading, spacing: 2) {
                titleRow
                Text(block.timeText)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(theme.textSecondary.color)
                    .strikethrough(isStruck, color: theme.textSecondary.color)
                    .lineLimit(1)
            }
        } else {
            titleRow
        }
    }

    private var titleRow: some View {
        HStack(spacing: Spacing.xs) {
            if let iconName = block.iconName {
                Image(systemName: iconName)
                    .font(.caption2)
                    .foregroundStyle(block.color.color)
            }
            Text(block.title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(theme.textPrimary.color)
                .strikethrough(isStruck, color: theme.textSecondary.color)
                .lineLimit(isTwoLine ? 2 : 1)
            if block.isRepeating {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.caption2)
                    .foregroundStyle(theme.textSecondary.color)
            }
        }
    }

    /// «09:00–10:30, повторяется, выполнено» — то, что не видно глазами при узком блоке, тоже звучит.
    private var accessibilityValue: String {
        var parts: [String] = []
        if !block.timeText.isEmpty { parts.append(block.timeText) }
        if block.isRepeating { parts.append(L10n.string("schedule.block.repeating")) }
        if block.status != .pending {
            parts.append(TaskStatusText.text(block.status, partialPercent: block.partialPercent))
        }
        return parts.joined(separator: ", ")
    }
}

/// Образцы блоков для превью: обычный повторяющийся, короткий выполненный, отменённый.
private struct ScheduleTaskBlockSamples: View {
    var body: some View {
        let blue = HexColor(red: 0.2, green: 0.5, blue: 1)
        let green = HexColor(red: 0.2, green: 0.75, blue: 0.4)
        VStack(spacing: Spacing.s) {
            ScheduleTaskBlock(block: ScheduleBlockModel(
                id: UUID(), title: "Спортзал", timeText: "07:00–08:30",
                span: TimelineSpan(startMinute: 420, endMinute: 510), color: green,
                iconName: "figure.run", isRepeating: true, status: .pending), height: 90)
                .frame(height: 90)
            ScheduleTaskBlock(block: ScheduleBlockModel(
                id: UUID(), title: "Созвон", timeText: "10:00–10:15",
                span: TimelineSpan(startMinute: 600, endMinute: 615), color: blue,
                iconName: "phone", isRepeating: false, status: .done), height: 24)
                .frame(height: 24)
            ScheduleTaskBlock(block: ScheduleBlockModel(
                id: UUID(), title: "Отменённая встреча", timeText: "12:00–13:00",
                span: TimelineSpan(startMinute: 720, endMinute: 780), color: blue,
                iconName: nil, isRepeating: false, status: .cancelled), height: 60)
                .frame(height: 60)
        }
        .padding()
        .frame(width: 280)
        .background { ThemedBackground() }
    }
}

#Preview("Блоки — светлая") {
    ScheduleTaskBlockSamples()
        .environment(\.theme, BuiltInThemes.claudeLight)
}

#Preview("Блоки — тёмная") {
    ScheduleTaskBlockSamples()
        .environment(\.theme, BuiltInThemes.midnight)
        .preferredColorScheme(.dark)
}
