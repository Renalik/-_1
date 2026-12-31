import SwiftUI

/// Шапка главной (§4.1): строка 1 — дата и справа кнопка фокуса + огонёк стрика,
/// строка 2 — приветствие по времени суток с именем.
struct HomeHeader: View {
    let now: Date
    let userName: String
    let streakCount: Int
    let streakBroken: Bool
    var currentTaskID: UUID?
    var onOpenStreak: () -> Void = {}

    @Environment(\.theme) private var theme
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(alignment: .center, spacing: Spacing.s) {
                Text(verbatim: HomeDateText.string(now, locale: locale))
                    .font(.title3.weight(.medium))
                    .foregroundStyle(theme.textSecondary.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .accessibilityAddTraits(.isHeader)

                Spacer(minLength: Spacing.s)

                FocusHeaderButton(currentTaskID: currentTaskID)
                StreakBadge(count: streakCount, isBroken: streakBroken, action: onOpenStreak)
            }

            Text(verbatim: greetingText)
                .font(.largeTitle.weight(.semibold))
                .foregroundStyle(theme.textPrimary.color)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .contentTransition(.opacity)
        }
        .padding(.top, Spacing.s)
    }

    private var greetingText: String {
        let greeting = DayGreeting(period: DayPeriod.at(now), rawName: userName)
        if let name = greeting.name {
            return L10n.format(greeting.key, name)
        }
        return L10n.string(greeting.key)
    }
}

/// Кнопка фокуса в шапке (§4.1, §8): круглая стеклянная `scope`; пока фокус идёт —
/// капсула с бегущим временем `0:42:13` и пульсирующей точкой. Тап по капсуле — стоп.
struct FocusHeaderButton: View {
    var currentTaskID: UUID?

    @Environment(\.focusService) private var service
    @Environment(\.appClock) private var clock
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if let active = service?.active {
                runningCapsule(active)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            } else {
                GlassIconButton(systemImage: "scope", accessibilityKey: "focus.start") {
                    service?.start(taskID: currentTaskID, at: clock.now())
                }
                .disabled(service == nil)
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .animation(Motion.standard(reduceMotion: reduceMotion), value: service?.active?.id)
        .sensoryFeedback(.impact(weight: .medium), trigger: service?.active?.id)
    }

    private func runningCapsule(_ active: FocusSessionSnapshot) -> some View {
        Button {
            service?.stop(at: clock.now())
        } label: {
            TimelineView(.periodic(from: active.start, by: 1)) { context in
                let elapsed = active.elapsed(at: clock.now(context.date))
                HStack(spacing: Spacing.s) {
                    PulsingDot(color: theme.ringFocus.first ?? theme.accent)
                    Text(verbatim: FocusClock.format(elapsed))
                        .font(.body.weight(.semibold))
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: false))
                        .animation(reduceMotion ? nil : Motion.spring, value: Int(elapsed))
                }
                .frame(height: Sizes.iconButton - Spacing.l)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: L10n.format("home.focus.running.a11y",
                                                               DurationText.short(minutes: FocusClock.wholeMinutes(elapsed)))))
                .accessibilityHint(Text(loc: "home.focus.stop.hint"))
            }
        }
        .modifier(IconButtonStyleModifier(surface: theme.surfaceStyle))
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .foregroundStyle(theme.textPrimary.color)
    }
}

/// Пульсирующая точка «идёт запись/фокус». При «Уменьшении движения» не пульсирует.
struct PulsingDot: View {
    var color: HexColor

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dimmed = false

    var body: some View {
        Circle()
            .fill(color.color)
            .frame(width: Sizes.focusDot, height: Sizes.focusDot)
            .opacity(dimmed ? Opacity.pulseDim : 1)
            .scaleEffect(dimmed ? 0.8 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: Motion.focusPulseDuration).repeatForever(autoreverses: true)) {
                    dimmed = true
                }
            }
            .onChange(of: reduceMotion) { _, reduce in
                if reduce { dimmed = false }
            }
            .accessibilityHidden(true)
    }
}

/// Огонёк стрика с числом (§4.1, §9). Пока стрик сломан — потухший огонёк и число до поломки.
struct StreakBadge: View {
    let count: Int
    let isBroken: Bool
    var action: () -> Void = {}

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.xs) {
                StreakFlameView(isExtinguished: count == 0 || isBroken)
                    .frame(width: Sizes.headerFlame.width, height: Sizes.headerFlame.height)
                Text(verbatim: "\(count)")
                    .font(.headline)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(Motion.standard(reduceMotion: reduceMotion), value: count)
            }
            .padding(.horizontal, Spacing.m)
            .frame(minHeight: Sizes.iconButton)
            .foregroundStyle(theme.textPrimary.color)
            .themedSurface(Capsule(), interactive: true)
        }
        .buttonStyle(CardPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: L10n.format(isBroken ? "home.streak.broken.a11y" : "home.streak.a11y", count)))
        .accessibilityAddTraits(.isButton)
    }
}

#Preview("Шапка — светлая") {
    VStack {
        HomeHeader(now: .now, userName: "Alex", streakCount: 12, streakBroken: false)
        HomeHeader(now: .now, userName: "", streakCount: 0, streakBroken: false)
    }
    .padding(Spacing.screenEdge)
    .background { ThemedBackground() }
    .environment(\.focusService, InMemoryFocusService())
    .environment(\.theme, BuiltInThemes.claudeLight)
}

#Preview("Шапка — тёмная, фокус идёт") {
    HomeHeader(now: .now, userName: "Alex", streakCount: 42, streakBroken: true)
        .padding(Spacing.screenEdge)
        .background { ThemedBackground() }
        .environment(\.focusService, InMemoryFocusService(active: FocusSessionSnapshot(start: .now.addingTimeInterval(-2533))))
        .environment(\.theme, BuiltInThemes.midnight)
        .preferredColorScheme(.dark)
}
