#if DEBUG
import SwiftUI
import SwiftData

/// Отладочный экран (только DEBUG, §15): тестовые данные за 90 дней, очистка
/// и сдвиг «сейчас», чтобы увидеть все режимы главной (§4.2).
struct DebugView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.theme) private var theme
    @Environment(\.locale) private var locale

    @AppStorage(DebugDefaultsKey.nowOffset) private var nowOffset: Double = 0

    @State private var summary: DebugDataStore.Summary?
    @State private var timeMessageKey: String?
    @State private var confirmsGenerate = false
    @State private var confirmsClear = false
    @State private var tapCount = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.blockGap) {
                dataSection
                timeSection
            }
            .padding(.horizontal, Spacing.screenEdge)
            .padding(.bottom, Spacing.xxl)
        }
        .background { ThemedBackground() }
        .navigationTitle(Text(loc: "debug.title"))
        .sensoryFeedback(.impact(weight: .light), trigger: tapCount)
        .confirmationDialog(Text(loc: "debug.data.generate.confirm"), isPresented: $confirmsGenerate,
                            titleVisibility: .visible) {
            Button { generate() } label: { Text(loc: "debug.data.generate") }
        }
        .confirmationDialog(Text(loc: "debug.data.clear.confirm"), isPresented: $confirmsClear,
                            titleVisibility: .visible) {
            Button(role: .destructive) { clear() } label: { Text(loc: "debug.data.clear") }
        }
    }

    // MARK: Данные

    private var dataSection: some View {
        GlassCard(interactive: false) {
            VStack(alignment: .leading, spacing: Spacing.m) {
                Text(loc: "debug.data.title").font(.headline)
                Text(loc: "debug.data.detail")
                    .font(.footnote)
                    .foregroundStyle(theme.textSecondary.color)
                GlassButton(loc: "debug.data.generate", systemImage: "wand.and.stars", kind: .prominent,
                            fillsWidth: true) { confirmsGenerate = true }
                GlassButton(loc: "debug.data.clear", systemImage: "trash", fillsWidth: true) { confirmsClear = true }
                if let summary {
                    Text(verbatim: L10n.format("debug.data.summary", summary.tasks, summary.days, summary.emptyDays,
                                               summary.screenTimeDays, summary.focusSessions, summary.streak))
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(theme.textSecondary.color)
                }
            }
        }
    }

    private func generate() {
        summary = DebugDataStore.generate(in: modelContext)
        tapCount += 1
    }

    private func clear() {
        DebugDataStore.clear(in: modelContext)
        summary = nil
        nowOffset = 0
        tapCount += 1
    }

    // MARK: Время

    private var timeSection: some View {
        GlassCard(interactive: false) {
            VStack(alignment: .leading, spacing: Spacing.m) {
                Text(loc: "debug.time.title").font(.headline)
                TimelineView(.everyMinute) { context in
                    let shifted = AppClock(offset: nowOffset).now(context.date)
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(verbatim: L10n.format("debug.time.now",
                                                   shifted.formatted(.dateTime.weekday(.abbreviated).hour().minute()
                                                       .locale(locale))))
                        Text(verbatim: offsetText)
                            .foregroundStyle(theme.textSecondary.color)
                    }
                    .font(.footnote)
                    .monospacedDigit()
                }
                GlassButton(loc: "debug.time.toCurrent", systemImage: "play.circle", fillsWidth: true) {
                    shift { DebugNowShift.offsetToCurrentTask($0, now: $1) }
                }
                GlassButton(loc: "debug.time.toGap", systemImage: "forward.end", fillsWidth: true) {
                    shift { DebugNowShift.offsetToGapBeforeNext($0, now: $1, dayStart: OrbitCalendar.current.startOfDay($1)) }
                }
                GlassButton(loc: "debug.time.reset", systemImage: "clock.arrow.circlepath", fillsWidth: true) {
                    nowOffset = 0
                    timeMessageKey = nil
                    tapCount += 1
                }
                .disabled(nowOffset == 0)
                if let timeMessageKey {
                    Text(loc: timeMessageKey)
                        .font(.footnote)
                        .foregroundStyle(theme.checkbox.missed.color)
                }
            }
        }
    }

    private var offsetText: String {
        guard nowOffset != 0 else { return L10n.string("debug.time.real") }
        let minutes = Int((abs(nowOffset) / 60).rounded())
        return L10n.format(nowOffset > 0 ? "debug.time.offset.forward" : "debug.time.offset.back",
                           DurationText.short(minutes: minutes))
    }

    /// Сдвиг считается от реального «сейчас» по сегодняшним задачам.
    private func shift(_ compute: ([DebugNowShift.Span], Date) -> TimeInterval?) {
        let realNow = Date()
        let spans = DebugDataStore.todaySpans(in: modelContext, now: realNow)
        if let offset = compute(spans, realNow) {
            nowOffset = offset
            timeMessageKey = nil
        } else {
            timeMessageKey = spans.isEmpty ? "debug.time.noTasks" : "debug.time.noGap"
        }
        tapCount += 1
    }
}

#Preview("Отладка — светлая") {
    NavigationStack { DebugView() }
        .modelContainer(OrbitModelContainer.memory())
        .environment(\.theme, BuiltInThemes.claudeLight)
}

#Preview("Отладка — тёмная") {
    NavigationStack { DebugView() }
        .modelContainer(OrbitModelContainer.memory())
        .environment(\.theme, BuiltInThemes.midnight)
        .preferredColorScheme(.dark)
}
#endif
