import SwiftUI

/// Прогресс-бар 270° на главной (§4.2): ~72 % ширины экрана, по центру.
///
/// Сам пересчитывает состояние по времени (у задачи — так часто, чтобы процент менялся по одному,
/// см. `GaugeState.refreshInterval`), выбирает стиль из настроек и празднует 100 % дня:
/// вспышка частиц из головы дуги, хаптика `success`, звук `complete`.
struct HomeGauge: View {
    let tasks: [GaugeTaskInput]
    var styleKind: GaugeStyleKind = .halo

    @Environment(\.appClock) private var clock
    @Environment(\.soundPlayer) private var soundPlayer
    @State private var celebrations = 0

    var body: some View {
        let interval = GaugeState.make(tasks: tasks, now: clock.now()).refreshInterval
        TimelineView(.periodic(from: .now, by: interval)) { context in
            let state = GaugeState.make(tasks: tasks, now: clock.now(context.date))
            GaugeView(state: state, styleKind: styleKind, celebrationTrigger: celebrations)
                .onChange(of: state.dayPercent) { old, new in
                    guard GaugeCelebration.shouldCelebrate(previous: old, current: new) else { return }
                    celebrations += 1
                    soundPlayer?.play(.complete)
                }
        }
        .sensoryFeedback(.success, trigger: celebrations)
        .containerRelativeFrame(.horizontal) { width, _ in width * Sizes.gaugeWidthFraction }
        .frame(maxWidth: .infinity)
    }
}

extension TaskItem {
    /// Задача глазами прогресс-бара: категория даёт иконку и цвет (для «Сегментов»).
    func gaugeInput(category: TaskCategory?) -> GaugeTaskInput {
        GaugeTaskInput(id: id, title: title, categoryIcon: category?.iconName,
                       categoryColor: category.flatMap { HexColor(hex: $0.colorHex) },
                       start: start, end: end, isAllDay: isAllDay, status: status, partialPercent: partialPercent)
    }
}
