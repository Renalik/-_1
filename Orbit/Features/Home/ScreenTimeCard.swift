import SwiftUI
import SwiftData

/// Карточка «Экранное время сегодня» (§4.4): крупно значение, справа мини-полоска «из лимита 4 ч»,
/// мелко источник («≈ авто» / «вручную»). Тап — лист с барабаном.
struct ScreenTimeCard: View {
    let reading: ScreenTimeReading
    let limitMinutes: Int
    var action: () -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: action) {
            GlassCard(block: .homeScreenTime) {
                HStack(alignment: .center, spacing: Spacing.m) {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(loc: "home.screenTime.title")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(theme.textSecondary.color)
                        Text(verbatim: valueText)
                            .font(.title.weight(.bold))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .contentTransition(.numericText())
                        Text(verbatim: sourceText)
                            .font(.caption)
                            .foregroundStyle(theme.textSecondary.color)
                    }

                    Spacer(minLength: Spacing.s)

                    VStack(alignment: .trailing, spacing: Spacing.xs) {
                        MicroProgressBar(fraction: reading.limitFraction(limitMinutes: limitMinutes),
                                         colors: barColors)
                            .frame(width: Sizes.limitBarWidth)
                        Text(verbatim: L10n.format("home.screenTime.ofLimit", DurationText.short(minutes: limitMinutes)))
                            .font(.caption)
                            .foregroundStyle(isOver ? theme.checkbox.missed.color : theme.textSecondary.color)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                }
            }
        }
        .buttonStyle(CardPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [L10n.string("home.screenTime.title"), valueText, sourceText,
                                            L10n.format("home.screenTime.ofLimit", DurationText.short(minutes: limitMinutes))]
            .joined(separator: ", ")))
        .accessibilityHint(Text(loc: "home.screenTime.hint"))
        .accessibilityAddTraits(.isButton)
    }

    private var isOver: Bool { reading.isOverLimit(limitMinutes: limitMinutes) }

    /// Цвет «Телефон» темы; сверх лимита — цвет «не выполнено».
    private var barColors: [HexColor] {
        isOver ? [theme.checkbox.missed, theme.checkbox.missed] : theme.ringPhone
    }

    private var valueText: String {
        reading.effectiveMinutes.map { DurationText.short(minutes: $0) } ?? L10n.string("home.screenTime.empty")
    }

    private var sourceText: String {
        switch reading.displaySource {
        case .auto: L10n.string("home.screenTime.source.auto")
        case .manual: L10n.string("home.screenTime.source.manual")
        case nil: L10n.string("home.screenTime.source.none")
        }
    }
}

/// Лист ручного ввода экранного времени (§4.4): барабан «как в будильнике» — часы 0–23, минуты 0–59
/// (`Picker(.wheel)` в две колонки), «Сохранить» и «Сбросить на авто». Ручное важнее авто.
struct ScreenTimeSheet: View {
    let day: Date

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme

    @State private var minutes: Int
    private let reading: ScreenTimeReading

    init(day: Date, reading: ScreenTimeReading) {
        self.day = day
        self.reading = reading
        _minutes = State(initialValue: reading.effectiveMinutes ?? 0)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: Spacing.l) {
                Text(verbatim: autoHint)
                    .font(.subheadline)
                    .foregroundStyle(theme.textSecondary.color)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)

                DurationWheelPicker(totalMinutes: $minutes,
                                    maxHours: ScreenTimeReading.maxManualMinutes / 60,
                                    minuteStep: 1,
                                    minutesInLastHour: true)

                VStack(spacing: Spacing.m) {
                    GlassButton(loc: "common.save", kind: .prominent, fillsWidth: true, action: save)
                    GlassButton(loc: "home.screenTime.resetToAuto", systemImage: "arrow.counterclockwise",
                                fillsWidth: true, action: resetToAuto)
                        .disabled(!reading.hasManual)
                }
            }
            .padding(Spacing.screenEdge)
            .foregroundStyle(theme.textPrimary.color)
            .navigationTitle(Text(loc: "home.screenTime.sheetTitle"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(Text(loc: "common.close"))
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var autoHint: String {
        if let auto = reading.autoMinutes {
            return L10n.format("home.screenTime.sheet.auto", DurationText.short(minutes: auto))
        }
        return L10n.string("home.screenTime.sheet.noAuto")
    }

    private func dayRecord() -> ScreenTimeDay {
        let start = day
        let next = OrbitCalendar.current.addingDays(1, to: day)
        let descriptor = FetchDescriptor<ScreenTimeDay>(predicate: #Predicate { $0.date >= start && $0.date < next })
        if let existing = try? modelContext.fetch(descriptor).first { return existing }
        let created = ScreenTimeDay(date: day)
        modelContext.insert(created)
        return created
    }

    private func save() {
        let record = dayRecord()
        var value = record.reading
        value.setManual(minutes)
        record.apply(value)
        try? modelContext.save()
        dismiss()
    }

    private func resetToAuto() {
        let record = dayRecord()
        var value = record.reading
        value.resetToAuto()
        record.apply(value)
        try? modelContext.save()
        dismiss()
    }
}

#Preview("Экранное время — светлая") {
    VStack(spacing: Spacing.blockGap) {
        ScreenTimeCard(reading: ScreenTimeReading(autoMinutes: 192), limitMinutes: 240) {}
        ScreenTimeCard(reading: ScreenTimeReading(autoMinutes: 200, manualMinutes: 275), limitMinutes: 240) {}
        ScreenTimeCard(reading: ScreenTimeReading(), limitMinutes: 240) {}
    }
    .padding(Spacing.screenEdge)
    .background { ThemedBackground() }
    .environment(\.theme, BuiltInThemes.claudeLight)
}

#Preview("Экранное время — тёмная") {
    ScreenTimeCard(reading: ScreenTimeReading(autoMinutes: 192), limitMinutes: 240) {}
        .padding(Spacing.screenEdge)
        .background { ThemedBackground() }
        .environment(\.theme, BuiltInThemes.midnight)
        .preferredColorScheme(.dark)
}

#Preview("Лист барабана — светлая") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            ScreenTimeSheet(day: OrbitCalendar.current.startOfDay(.now),
                            reading: ScreenTimeReading(autoMinutes: 130, manualMinutes: 192))
        }
        .modelContainer(OrbitModelContainer.memory())
        .environment(\.theme, BuiltInThemes.claudeLight)
}

#Preview("Лист барабана — тёмная") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            ScreenTimeSheet(day: OrbitCalendar.current.startOfDay(.now), reading: ScreenTimeReading())
        }
        .modelContainer(OrbitModelContainer.memory())
        .environment(\.theme, BuiltInThemes.midnight)
        .preferredColorScheme(.dark)
}
