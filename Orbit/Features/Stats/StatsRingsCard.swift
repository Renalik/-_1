import SwiftUI

/// Блок колец §6.2: кольца, легенда (цвет, название, значение) и переключатель метрики.
/// Выбранная метрика дальше управляет графиком (§6.3, этап 4.3).
struct StatsRingsCard: View {
    let rings: StatsRings
    @Binding var metric: StatsMetric

    @Environment(\.theme) private var theme

    var body: some View {
        GlassCard(block: .statsRings, interactive: false) {
            VStack(spacing: Spacing.l) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Spacing.xl) {
                        StatsActivityRings(rings: rings, selected: metric)
                        legend
                            .frame(minWidth: StatsRingTokens.legendMinWidth, alignment: .leading)
                    }
                    VStack(spacing: Spacing.l) {
                        StatsActivityRings(rings: rings, selected: metric)
                        legend
                    }
                }
                .frame(maxWidth: .infinity)

                GlassSegmentedControl(selection: $metric, options: StatsMetric.allCases,
                                      block: .statsRings) { Text(StatsValueText.name($0)) }
            }
        }
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            ForEach(StatsRingLayout.order, id: \.self) { item in
                legendRow(item)
            }
        }
        // Те же сведения VoiceOver читает с самих колец и с переключателя.
        .accessibilityHidden(true)
    }

    private func legendRow(_ item: StatsMetric) -> some View {
        let ring = rings.ring(for: item)
        let colors = StatsRingPalette.colors(item, theme: theme)
        let isOver = item == .phone && ring.isOverGoal
        return Button {
            metric = item
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
                Circle()
                    .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: StatsRingTokens.legendDot, height: StatsRingTokens.legendDot)
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    Text(StatsValueText.name(item))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(theme.textSecondary.color)
                    Text(StatsValueText.legend(item, ring: ring))
                        .font(.title3.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(isOver ? theme.checkbox.missed.color : theme.textPrimary.color)
                        .contentTransition(.numericText())
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .opacity(item == metric ? 1 : StatsRingTokens.legendDimmedOpacity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
