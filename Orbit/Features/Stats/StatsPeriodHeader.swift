import SwiftUI

/// Верх экрана §6.1: «День | Неделя | Месяц» на всю ширину и строка `‹ период ›`.
/// Вперёд можно только до текущего периода; свайп по строке работает как стрелки.
struct StatsPeriodHeader: View {
    @Binding var period: StatsPeriod
    let today: Date

    @Environment(\.theme) private var theme
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let calendar = OrbitCalendar.current

    var body: some View {
        VStack(spacing: Spacing.m) {
            GlassSegmentedControl(selection: kindBinding, options: StatsPeriodKind.allCases) { kind in
                Text(L10n.string("stats.period.\(kind.rawValue)"))
            }

            HStack(spacing: Spacing.s) {
                arrow("chevron.left", label: "stats.period.previous", enabled: true) { shift(-1) }
                Text(StatsPeriodText.title(period, today: today, locale: locale, calendar: calendar))
                    .font(.headline)
                    .monospacedDigit()
                    .foregroundStyle(theme.textPrimary.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .contentTransition(.numericText())
                    .frame(maxWidth: .infinity)
                    .accessibilityAddTraits(.isHeader)
                arrow("chevron.right", label: "stats.period.next", enabled: canGoForward) { shift(1) }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 24)
                    .onEnded { value in
                        let dx = value.translation.width
                        guard abs(dx) > abs(value.translation.height), abs(dx) > 40 else { return }
                        shift(dx < 0 ? 1 : -1)
                    }
            )
        }
        .sensoryFeedback(.selection, trigger: period)
    }

    private var canGoForward: Bool { period.canGoForward(today: today) }

    private var kindBinding: Binding<StatsPeriodKind> {
        Binding(get: { period.kind },
                set: { period = period.switched(to: $0, today: today, calendar: calendar) })
    }

    private func shift(_ direction: Int) {
        if direction > 0, !canGoForward { return }
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
            period = direction > 0 ? period.next(calendar: calendar) : period.previous(calendar: calendar)
        }
    }

    private func arrow(_ systemImage: String, label: String, enabled: Bool,
                       action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(theme.accent.color)
                .frame(width: Sizes.iconButton, height: Sizes.iconButton)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : Opacity.disabled)
        .accessibilityLabel(L10n.string(label))
    }
}
