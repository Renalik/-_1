import SwiftUI

/// Барабан «часы | минуты» (лимит телефона, цель фокуса, экранное время §4.4).
/// Две колонки `Picker(.wheel)`, минуты с шагом `minuteStep`, значение — в минутах.
struct DurationWheelPicker: View {
    @Binding var totalMinutes: Int
    var maxHours: Int = 23
    var minuteStep: Int = 5
    /// `true` — в последнем часе можно выбрать минуты (экранное время до 23:59), иначе он без минут.
    var minutesInLastHour: Bool = false

    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 0) {
            Picker(selection: hoursBinding) {
                ForEach(0...maxHours, id: \.self) { hour in
                    Text(verbatim: L10n.format("duration.hours", hour)).tag(hour)
                }
            } label: {
                Text(loc: "duration.hoursColumn")
            }
            .pickerStyle(.wheel)
            .frame(maxWidth: .infinity)
            .clipped()

            Picker(selection: minutesBinding) {
                ForEach(Array(stride(from: 0, to: 60, by: max(minuteStep, 1))), id: \.self) { minute in
                    Text(verbatim: L10n.format("duration.minutes", minute)).tag(minute)
                }
            } label: {
                Text(loc: "duration.minutesColumn")
            }
            .pickerStyle(.wheel)
            .frame(maxWidth: .infinity)
            .clipped()
        }
        .foregroundStyle(theme.textPrimary.color)
        .monospacedDigit()
        .frame(height: Sizes.wheelPickerHeight)
    }

    private var parts: DurationParts {
        DurationParts(totalMinutes: totalMinutes, minuteStep: minuteStep, maxHours: maxHours,
                      minutesInLastHour: minutesInLastHour)
    }

    private var hoursBinding: Binding<Int> {
        Binding(
            get: { parts.hours },
            set: { hours in
                totalMinutes = DurationParts(totalMinutes: hours * 60 + parts.minutes,
                                             minuteStep: minuteStep, maxHours: maxHours,
                                             minutesInLastHour: minutesInLastHour).totalMinutes
            }
        )
    }

    private var minutesBinding: Binding<Int> {
        Binding(
            get: { parts.minutes },
            set: { minutes in
                totalMinutes = DurationParts(totalMinutes: parts.hours * 60 + minutes,
                                             minuteStep: minuteStep, maxHours: maxHours,
                                             minutesInLastHour: minutesInLastHour).totalMinutes
            }
        )
    }
}

/// Короткая запись длительности: «4 ч», «45 мин», «2 ч 30 мин».
enum DurationText {
    static func short(minutes: Int) -> String {
        let parts = DurationParts(totalMinutes: minutes)
        switch (parts.hours, parts.minutes) {
        case (0, let m): return L10n.format("duration.minutes", m)
        case (let h, 0): return L10n.format("duration.hours", h)
        case (let h, let m): return L10n.format("duration.hoursMinutes", h, m)
        }
    }
}

#Preview("Барабан") {
    @Previewable @State var minutes = 240
    ZStack {
        ThemedBackground()
        GlassCard(interactive: false) {
            VStack {
                Text(verbatim: DurationText.short(minutes: minutes)).font(.headline)
                DurationWheelPicker(totalMinutes: $minutes, maxHours: 16)
            }
        }
        .padding(Spacing.screenEdge)
    }
    .environment(\.theme, BuiltInThemes.claudeDark)
    .preferredColorScheme(.dark)
}
