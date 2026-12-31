import SwiftUI

/// Два блока в ряд (§4.3): одинаковой ширины и высоты (~96 pt).
/// Слева «Статистика» → вкладка «Статистика», справа «Новая задача» → лист (наполнение — 2.7).
struct HomePairedBlocks: View {
    let summary: DaySummary
    var onOpenStats: () -> Void
    var onNewTask: () -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.blockGap) {
            block(.homeStats, action: onOpenStats) {
                blockIcon("chart.bar.fill")
                Spacer(minLength: Spacing.xs)
                Text(loc: "home.stats.title")
                    .font(.headline)
                    .lineLimit(1)
                Text(verbatim: statsLine)
                    .font(.caption)
                    .foregroundStyle(theme.textSecondary.color)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .contentTransition(.numericText())
                MicroProgressBar(fraction: summary.fraction, colors: theme.ringTasks)
                    .padding(.top, Spacing.xs)
            }
            .accessibilityLabel(Text(verbatim: L10n.string("home.stats.title") + ", " + statsLine))
            .accessibilityHint(Text(loc: "home.stats.hint"))

            block(.homeNewTask, action: onNewTask) {
                blockIcon("plus")
                Spacer(minLength: Spacing.xs)
                Text(loc: "home.newTask.title")
                    .font(.headline)
                    .lineLimit(1)
                Text(loc: "home.newTask.subtitle")
                    .font(.caption)
                    .foregroundStyle(theme.textSecondary.color)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
            }
            .accessibilityLabel(Text(loc: "home.newTask.title"))
            .accessibilityHint(Text(loc: "home.newTask.subtitle"))
        }
        // Оба блока — по высоте большего, но не ниже ~96 pt (Dynamic Type растит оба одинаково).
        .fixedSize(horizontal: false, vertical: true)
    }

    private var statsLine: String {
        guard summary.hasTasks, let percent = summary.percent else { return L10n.string("home.stats.noTasks") }
        return L10n.format("home.stats.summary", summary.done, summary.total, percent)
    }

    private func blockIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.headline)
            .foregroundStyle(theme.accent.color)
            .accessibilityHidden(true)
    }

    private func block<Content: View>(_ id: BlockID, action: @escaping () -> Void,
                                      @ViewBuilder content: () -> Content) -> some View {
        let inner = content()
        return Button(action: action) {
            GlassCard(block: id) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    inner
                }
                .frame(maxWidth: .infinity, minHeight: Sizes.pairedBlockHeight - 2 * Spacing.cardPadding,
                       maxHeight: .infinity, alignment: .topLeading)
            }
            .frame(maxHeight: .infinity)
        }
        .buttonStyle(CardPressStyle())
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
    }
}

#Preview("Блоки — светлая") {
    VStack(spacing: Spacing.blockGap) {
        HomePairedBlocks(summary: DaySummary(done: 5, total: 8, percent: 62), onOpenStats: {}, onNewTask: {})
        HomePairedBlocks(summary: DaySummary(done: 0, total: 0, percent: nil), onOpenStats: {}, onNewTask: {})
    }
    .padding(Spacing.screenEdge)
    .background { ThemedBackground() }
    .environment(\.theme, BuiltInThemes.claudeLight)
}

#Preview("Блоки — тёмная") {
    HomePairedBlocks(summary: DaySummary(done: 3, total: 4, percent: 81), onOpenStats: {}, onNewTask: {})
        .padding(Spacing.screenEdge)
        .background { ThemedBackground() }
        .environment(\.theme, BuiltInThemes.midnight)
        .preferredColorScheme(.dark)
}
