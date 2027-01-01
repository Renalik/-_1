import SwiftUI
import Combine

/// Прогресс-бар 270° (§4.2): дуга выбранного стиля + общие подписи, анимации, вспышка «100 %» и VoiceOver.
///
/// Только показывает `GaugeState`; когда пересчитывать и когда праздновать — решает владелец (`HomeGauge`).
/// Квадрат вписывается в предложенный размер.
struct GaugeView: View {
    let state: GaugeState
    /// Стиль из настроек (§10.1); сам стиль берётся из реестра `GaugeStyleKind.style`.
    var styleKind: GaugeStyleKind = .halo
    /// Каждое увеличение — вспышка частиц из головы дуги.
    var celebrationTrigger: Int = 0

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    @ScaledMetric(relativeTo: .largeTitle) private var percentSize = Sizes.gaugePercent

    var body: some View {
        let style = styleKind.style
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let geometry = GaugeGeometry(side: side, lineWidth: style.lineWidth)
            let palette = GaugePalette(theme: theme)

            ZStack {
                style.makeBody(configuration: OrbitGaugeConfiguration(state: state, palette: palette, theme: theme,
                                                                      geometry: geometry, reduceMotion: reduceMotion,
                                                                      lowPower: lowPower))
                    // Смена задачи / режима — пружина; ход времени — короткий плавный шаг.
                    // Внутренний модификатор важнее: при смене задачи едет пружиной.
                    .animation(changeAnimation, value: state.identity)
                    .animation(tickAnimation, value: state.progress)

                centerContent(geometry: geometry, percentDesign: style.percentFontDesign,
                              percentScale: style.percentScale)
                cutoutLabels(geometry: geometry, palette: palette)

                GaugeBurstView(trigger: celebrationTrigger, origin: geometry.point(for: state.progress),
                               side: side, colors: palette.fill)
            }
            .frame(width: side, height: side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: accessibilityLabel))
        .accessibilityValue(Text(verbatim: accessibilityValue))
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)
            .receive(on: DispatchQueue.main)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }

    // MARK: Анимации

    private var changeAnimation: Animation {
        reduceMotion ? Motion.standard(reduceMotion: true) : Motion.gaugeChange
    }

    private var tickAnimation: Animation? {
        reduceMotion ? nil : Motion.gaugeTick
    }

    private var numericTransition: ContentTransition {
        reduceMotion ? .opacity : .numericText(value: Double(state.displayPercent))
    }

    // MARK: Центр

    @ViewBuilder
    private func centerContent(geometry: GaugeGeometry, percentDesign: Font.Design,
                               percentScale: CGFloat) -> some View {
        Group {
            if state.mode.isFreeDay {
                Text(loc: "home.gauge.freeDay")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(theme.textSecondary.color)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .transition(.opacity)
            } else {
                VStack(spacing: Spacing.xs) {
                    Text(verbatim: "\(state.displayPercent)%")
                        .font(.system(size: percentSize * percentScale, weight: .bold, design: percentDesign))
                        .monospacedDigit()
                        .foregroundStyle(theme.textPrimary.color)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .contentTransition(numericTransition)
                        .animation(changeAnimation, value: state.displayPercent)

                    subtitle
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(theme.textSecondary.color)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .contentTransition(.opacity)
                        .animation(changeAnimation, value: state.identity)
                }
                .transition(.opacity)
            }
        }
        .frame(width: geometry.innerTextWidth)
        .position(geometry.center)
        .animation(changeAnimation, value: state.mode.isFreeDay)
    }

    @ViewBuilder
    private var subtitle: some View {
        switch state.mode {
        case .currentTask(let task):
            titleWithIcon(task.title, icon: task.categoryIcon)
        case .upcoming(let next, _):
            Text(verbatim: L10n.format("home.gauge.next", next.title, DurationText.short(minutes: next.minutesUntil)))
        case .dayOverview:
            Text(loc: "home.gauge.noMoreTasks")
        case .freeDay:
            EmptyView()
        }
    }

    private func titleWithIcon(_ title: String, icon: String?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            if let icon {
                Image(systemName: icon)
                    .imageScale(.small)
            }
            Text(verbatim: title)
        }
    }

    // MARK: Вырез под дугой

    @ViewBuilder
    private func cutoutLabels(geometry: GaugeGeometry, palette: GaugePalette) -> some View {
        if let pair = cutoutPair {
            cutoutLabel(titleKey: pair.leftKey, value: pair.left)
                .frame(width: geometry.cutoutLabelWidth)
                .position(geometry.cutoutLabelCenter(leading: true))
                .transition(.opacity)
            cutoutLabel(titleKey: pair.rightKey, value: pair.right)
                .frame(width: geometry.cutoutLabelWidth)
                .position(geometry.cutoutLabelCenter(leading: false))
                .transition(.opacity)
        }
    }

    private struct CutoutPair {
        var leftKey: String
        var left: String
        var rightKey: String
        var right: String
    }

    private var cutoutPair: CutoutPair? {
        switch state.mode {
        case .currentTask(let task):
            CutoutPair(leftKey: "home.gauge.elapsed", left: GaugeClockText.hoursMinutes(task.elapsed),
                       rightKey: "home.gauge.remaining",
                       right: GaugeClockText.hoursMinutes(task.remaining, roundingUp: true))
        case .upcoming(_, let counts), .dayOverview(let counts):
            CutoutPair(leftKey: "home.gauge.done", left: "\(counts.done)",
                       rightKey: "home.gauge.left", right: "\(counts.left)")
        case .freeDay:
            nil
        }
    }

    /// Подпись мелким серым над цифрами (§4.2).
    private func cutoutLabel(titleKey: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(loc: titleKey)
                .font(.caption)
                .foregroundStyle(theme.textSecondary.color)
            Text(verbatim: value)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(theme.textPrimary.color)
                .contentTransition(reduceMotion ? .opacity : .numericText())
                .animation(changeAnimation, value: value)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    // MARK: VoiceOver

    private var accessibilityLabel: String {
        switch state.mode {
        case .currentTask(let task): L10n.format("home.gauge.a11y.task", task.title)
        case .upcoming, .dayOverview: L10n.string("home.gauge.a11y.day")
        case .freeDay: L10n.string("home.gauge.freeDay")
        }
    }

    private var accessibilityValue: String {
        switch state.mode {
        case .currentTask(let task):
            return L10n.format("home.gauge.a11y.taskValue", state.displayPercent,
                               DurationText.short(minutes: GaugeClockText.wholeMinutes(task.elapsed)),
                               DurationText.short(minutes: GaugeClockText.wholeMinutes(task.remaining, roundingUp: true)))
        case .upcoming(let next, let counts):
            let day = L10n.format("home.gauge.a11y.dayValue", state.displayPercent, counts.done, counts.left)
            let nextText = L10n.format("home.gauge.next", next.title, DurationText.short(minutes: next.minutesUntil))
            return day + ". " + nextText
        case .dayOverview(let counts):
            return L10n.format("home.gauge.a11y.dayValue", state.displayPercent, counts.done, counts.left)
        case .freeDay:
            return ""
        }
    }
}

// MARK: - Превью

#if DEBUG
/// Состояния прогресс-бара для превью: все режимы на фиксированном «сейчас».
enum GaugePreviewData {
    static let calendar = OrbitCalendar(timeZone: .current, locale: Locale(identifier: "ru_RU"))
    static let today = calendar.startOfDay(.now)

    static func at(_ hour: Int, _ minute: Int = 0) -> Date { calendar.date(on: today, minute: hour * 60 + minute) }

    static var tasks: [GaugeTaskInput] {
        [
            GaugeTaskInput(title: "Зарядка", categoryIcon: "figure.run", categoryColor: "#34C759",
                           start: at(7), end: at(7, 30), status: .done),
            GaugeTaskInput(title: "Глубокая работа", categoryIcon: "briefcase.fill", categoryColor: "#0A84FF",
                           start: at(9), end: at(11), status: .done),
            GaugeTaskInput(title: "Созвон с командой", categoryIcon: "person.2.fill", categoryColor: "#FF9F0A",
                           start: at(12), end: at(12, 30), status: .partial, partialPercent: 60),
            GaugeTaskInput(title: "Дизайн прогресс-бара", categoryIcon: "paintbrush.fill", categoryColor: "#BF5AF2",
                           start: at(14), end: at(15)),
            GaugeTaskInput(title: "Английский", categoryIcon: "book.fill", categoryColor: "#FF375F",
                           start: at(16), end: at(16, 45)),
            GaugeTaskInput(title: "Прогулка", categoryIcon: "leaf.fill", categoryColor: "#30D158",
                           start: at(19), end: at(20)),
        ]
    }

    /// 14:42 — внутри задачи «Дизайн прогресс-бара»: 70 %, прошло 0:42, осталось 0:18.
    static var current: GaugeState { GaugeState.make(tasks: tasks, now: at(14, 42), calendar: calendar) }
    /// 15:35 — следующая «Английский» через 25 мин.
    static var upcoming: GaugeState { GaugeState.make(tasks: tasks, now: at(15, 35), calendar: calendar) }
    /// 22:00 — все задачи по времени прошли.
    static var overview: GaugeState { GaugeState.make(tasks: tasks, now: at(22), calendar: calendar) }
    static var freeDay: GaugeState { GaugeState.make(tasks: [], now: at(10), calendar: calendar) }

    /// Насыщенный день: 14 задач (больше 12 — «Сегменты» группируют), есть пропущенная и без категории.
    static var busy: GaugeState {
        let statuses: [TaskStatus] = [.done, .done, .missed, .done, .partial, .done, .missed,
                                      .done, .pending, .pending, .pending, .pending, .pending, .pending]
        let colors: [HexColor?] = ["#34C759", "#0A84FF", "#FF9F0A", nil, "#BF5AF2", "#FF375F", "#64D2FF"]
        let tasks = statuses.enumerated().map { index, status in
            GaugeTaskInput(title: "Задача \(index + 1)", categoryColor: colors[index % colors.count],
                           start: at(7 + index), end: at(7 + index, 45), status: status,
                           partialPercent: status == .partial ? 40 : nil)
        }
        return GaugeState.make(tasks: tasks, now: at(15, 50), calendar: calendar)
    }

    /// Все задачи выполнены — 100 %.
    static var complete: GaugeState {
        GaugeState.make(tasks: tasks.map { var t = $0; t.status = .done; return t }, now: at(22), calendar: calendar)
    }
}

/// Превью: прогресс-бар на фоне темы, по ширине как на главной. Общее для превью всех стилей.
struct GaugePreview: View {
    let state: GaugeState
    var styleKind: GaugeStyleKind = .halo
    let theme: Theme

    var body: some View {
        ScrollView {
            GaugeView(state: state, styleKind: styleKind)
                .containerRelativeFrame(.horizontal) { width, _ in width * Sizes.gaugeWidthFraction }
                .frame(maxWidth: .infinity)
                .padding(.vertical, Spacing.xxl)
        }
        .background { ThemedBackground() }
        .environment(\.theme, theme)
        .preferredColorScheme(theme.colorScheme)
    }
}

/// Живое превью: смена режимов и вспышка «100 %».
struct GaugePlayground: View {
    var styleKind: GaugeStyleKind = .halo
    let theme: Theme
    @State private var index = 0
    @State private var celebrations = 0

    private let states: [GaugeState] = [GaugePreviewData.upcoming, GaugePreviewData.current,
                                        GaugePreviewData.overview, GaugePreviewData.freeDay, GaugePreviewData.complete]

    var body: some View {
        VStack(spacing: Spacing.xl) {
            GaugeView(state: states[index], styleKind: styleKind, celebrationTrigger: celebrations)
                .containerRelativeFrame(.horizontal) { width, _ in width * Sizes.gaugeWidthFraction }
            GlassButton(loc: "onboarding.next") {
                index = (index + 1) % states.count
                if GaugeCelebration.shouldCelebrate(previous: states[(index + states.count - 1) % states.count].dayPercent,
                                                    current: states[index].dayPercent) {
                    celebrations += 1
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { ThemedBackground() }
        .sensoryFeedback(.success, trigger: celebrations)
        .environment(\.theme, theme)
        .preferredColorScheme(theme.colorScheme)
    }
}

#Preview("Ореол — текущая задача — светлая") { GaugePreview(state: GaugePreviewData.current, theme: BuiltInThemes.claudeLight) }
#Preview("Ореол — текущая задача — тёмная") { GaugePreview(state: GaugePreviewData.current, theme: BuiltInThemes.midnight) }
#Preview("Ореол — следующая — светлая") { GaugePreview(state: GaugePreviewData.upcoming, theme: BuiltInThemes.sky) }
#Preview("Ореол — следующая — тёмная") { GaugePreview(state: GaugePreviewData.upcoming, theme: BuiltInThemes.claudeDark) }
#Preview("Ореол — итог дня — светлая") { GaugePreview(state: GaugePreviewData.overview, theme: BuiltInThemes.mint) }
#Preview("Ореол — итог дня — тёмная") { GaugePreview(state: GaugePreviewData.overview, theme: BuiltInThemes.neon) }
#Preview("Ореол — свободный день — светлая") { GaugePreview(state: GaugePreviewData.freeDay, theme: BuiltInThemes.claudeLight) }
#Preview("Ореол — свободный день — тёмная") { GaugePreview(state: GaugePreviewData.freeDay, theme: BuiltInThemes.midnight) }
#Preview("Ореол — 100 % — тёмная") { GaugePreview(state: GaugePreviewData.complete, theme: BuiltInThemes.aurora) }
#Preview("Ореол — живое переключение — светлая") { GaugePlayground(theme: BuiltInThemes.claudeLight) }
#Preview("Ореол — живое переключение — тёмная") { GaugePlayground(theme: BuiltInThemes.ember) }
#endif
