import SwiftUI

/// Шкала дня 00:00–24:00 (§5.1): часы слева, блоки задач, красная линия «сейчас».
/// Щипок меняет высоту часа в пределах `ScheduleTokens.hourHeightRange`, минута под пальцами остаётся на месте.
/// Автоскролл — при появлении, при смене дня и по `scrollTrigger` (кнопка «Сегодня»).
///
/// Жесты (3.2), одно долгое нажатие на всю шкалу, что делать — решает место касания:
/// - пустое место → протяжка рисует окно новой задачи, на отпускании `onCreate`;
/// - блок → перенос целиком; нижний край блока → длительность; на отпускании `onReschedule`.
/// Время привязывается к 5 минутам, на каждом шаге — щелчок; у краёв шкала едет сама.
struct ScheduleTimeline: View {
    let day: Date
    let now: Date
    let blocks: [ScheduleBlockModel]
    let firstStartMinute: Int?
    let use24Hour: Bool
    @Binding var hourHeight: CGFloat
    let scrollTrigger: Int
    var calendar: OrbitCalendar = .current
    /// Протяжка по пустому месту создаёт задачу; в прошлых днях — нет (§5.2).
    var canCreate = true
    var hapticsOn = true
    /// Окно новой задачи после протяжки.
    var onCreate: (MinuteSpan) -> Void = { _ in }
    /// Задача `id` перенесена или растянута: было → стало.
    var onReschedule: (_ id: UUID, _ from: MinuteSpan, _ to: MinuteSpan) -> Void = { _, _, _ in }
    /// Короткий тап по блоку (3.3): экземпляр шаблона в календаре, задача шаблона в «Моей неделе».
    var onTap: ((UUID) -> Void)? = nil
    /// Линия «сейчас» и автоскролл к текущему времени. В «Моей неделе» (дни без дат) выключено.
    var showsNow = true

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var position = ScrollPosition(edge: .top)
    @State private var metrics = ScrollMetrics()
    @State private var viewport: CGFloat = 0
    @State private var contentWidth: CGFloat = 0
    /// Высота часа и минута под пальцами в начале щипка.
    @State private var pinch: (height: CGFloat, minute: Double, anchorY: CGFloat)?
    @State private var didAutoscroll = false

    // Жест 3.2
    @State private var drag: TimelineDrag?
    /// Рамка блока до жеста: по ней рисуем поднятый блок той же ширины.
    @State private var dragFrame: CGRect?
    /// Палец в координатах содержимого; при автопрокрутке сдвигается вместе со шкалой.
    @State private var fingerY: CGFloat = 0
    @State private var edgeScroll: Task<Void, Never>?
    @State private var stepTick = 0
    @State private var liftTick = 0

    private var scale: TimelineScale { TimelineScale(hourHeight: hourHeight) }
    private var isToday: Bool { showsNow && calendar.isSameDay(day, now) }
    private var nowMinute: Double {
        Double(calendar.minuteOfDay(now)) + Double(calendar.calendar.component(.second, from: now)) / 60
    }

    var body: some View {
        ScrollView(.vertical) {
            ZStack(alignment: .topLeading) {
                hourGrid
                blocksLayer
                dragLayer
                if isToday { nowLine }
            }
            .frame(height: scale.contentHeight)
            .contentShape(Rectangle())
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { contentWidth = $0 }
            // Жесты на содержимом, а не на ScrollView: тогда точки приходят в координатах шкалы.
            .gesture(TimelinePressGesture(onEvent: handlePress))
            .simultaneousGesture(magnify)
            .padding(.horizontal, Spacing.screenEdge)
            .padding(.bottom, ScheduleTokens.addButtonClearance)
        }
        .scrollPosition($position)
        .onScrollGeometryChange(for: ScrollMetrics.self, of: { ScrollMetrics($0) }) { _, value in
            metrics = value
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { value in
            viewport = value
            if !didAutoscroll, value > 0 { autoscroll(animated: false) }
        }
        .onChange(of: day) { _, _ in
            finishDrag(commit: false)
            autoscroll(animated: true)
        }
        .onChange(of: scrollTrigger) { _, _ in autoscroll(animated: true) }
        .onDisappear { finishDrag(commit: false) }
        .sensoryFeedback(trigger: stepTick) { _, _ in hapticsOn ? .selection : nil }
        .sensoryFeedback(trigger: liftTick) { _, _ in hapticsOn ? .impact(weight: .medium) : nil }
    }

    // MARK: Часы

    private var hourGrid: some View {
        VStack(spacing: 0) {
            ForEach(0...24, id: \.self) { hour in
                HStack(alignment: .center, spacing: Spacing.s) {
                    Text(TimelineScale.hourLabel(hour, use24Hour: use24Hour))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(theme.textSecondary.color)
                        .frame(width: ScheduleTokens.gutterWidth - Spacing.s, alignment: .trailing)
                    Rectangle()
                        .fill(theme.textPrimary.color.opacity(ScheduleTokens.hourLineOpacity))
                        .frame(height: 1)
                }
                .frame(height: 0)
                .offset(y: scale.y(forMinute: Double(hour * 60)))
                .frame(maxHeight: 0, alignment: .top)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityHidden(true)
    }

    // MARK: Блоки

    /// Блок и его рамка в координатах шкалы. Одна раскладка и для рисования, и для попадания пальцем.
    private struct Placement {
        let block: ScheduleBlockModel
        let frame: CGRect
    }

    private func placements(width totalWidth: CGFloat) -> [Placement] {
        let items = blocks.compactMap { block in block.span.map { TimelineLayout.Item(id: block.id, span: $0) } }
        let minimum = scale.minutes(forHeight: ScheduleTokens.blockMinHeight)
        let slots = TimelineLayout.slots(for: items, minimumMinutes: minimum)
        let width = max(totalWidth - ScheduleTokens.gutterWidth, 0)
        return blocks.compactMap { block in
            guard let span = block.span, let slot = slots[block.id] else { return nil }
            let top = scale.y(forMinute: Double(span.startMinute))
            let height = max(scale.y(forMinute: Double(span.endMinute)) - top, ScheduleTokens.blockMinHeight)
            let fraction = slot.fraction
            let frame = CGRect(x: ScheduleTokens.gutterWidth + width * fraction.x, y: top,
                               width: max(width * fraction.width - ScheduleTokens.blockGap, 0),
                               height: max(height - ScheduleTokens.blockGap, 0))
            return Placement(block: block, frame: frame)
        }
    }

    private var blocksLayer: some View {
        GeometryReader { proxy in
            ForEach(placements(width: proxy.size.width), id: \.block.id) { placement in
                let block = placement.block
                let isLifted = drag?.kind.taskID == block.id
                ScheduleTaskBlock(block: block, height: placement.frame.height)
                    .overlay(alignment: .bottom) {
                        if block.isMovable, placement.frame.height >= ScheduleTokens.blockTwoLineHeight {
                            resizeGrip(color: block.color)
                        }
                    }
                    .frame(width: placement.frame.width, height: placement.frame.height)
                    .opacity(isLifted ? ScheduleTokens.liftGhostOpacity : 1)
                    .offset(x: placement.frame.minX, y: placement.frame.minY)
                    .contentShape(Rectangle())
                    .onTapGesture { onTap?(block.id) }
                    .accessibilityAddTraits(onTap == nil ? [] : .isButton)
                    .accessibilityAction { onTap?(block.id) }
                    .accessibilityActions { if block.isMovable { accessibilityShifts(for: block) } }
            }
        }
    }

    private func resizeGrip(color: HexColor) -> some View {
        Capsule()
            .fill(color.color.opacity(0.7))
            .frame(width: ScheduleTokens.resizeGrip.width, height: ScheduleTokens.resizeGrip.height)
            .padding(.bottom, Spacing.xs)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// VoiceOver не умеет тащить: те же переносы — действиями по 15 минут.
    @ViewBuilder
    private func accessibilityShifts(for block: ScheduleBlockModel) -> some View {
        if let span = block.span?.minuteSpan {
            let step = ScheduleTokens.accessibilityShift
            Button(L10n.string("schedule.a11y.later")) {
                reschedule(block.id, from: span, to: TimelineDrag.shifted(span, by: step))
            }
            Button(L10n.string("schedule.a11y.earlier")) {
                reschedule(block.id, from: span, to: TimelineDrag.shifted(span, by: -step))
            }
            Button(L10n.string("schedule.a11y.longer")) {
                reschedule(block.id, from: span,
                           to: MinuteSpan(start: span.start, end: min(span.end + step, TimelineDrag.dayMinutes)))
            }
            Button(L10n.string("schedule.a11y.shorter")) {
                let end = max(span.end - step, span.start + NewTaskTokens.minDuration)
                reschedule(block.id, from: span, to: MinuteSpan(start: span.start, end: end))
            }
        }
    }

    // MARK: Поднятый блок и окно новой задачи

    @ViewBuilder
    private var dragLayer: some View {
        if let drag {
            let top = scale.y(forMinute: Double(drag.span.start))
            let height = max(scale.y(forMinute: Double(drag.span.end)) - top, ScheduleTokens.blockMinHeight)
                - ScheduleTokens.blockGap
            let timeText = rangeText(drag.span)
            switch drag.kind {
            case .create:
                let width = max(contentWidth - ScheduleTokens.gutterWidth - ScheduleTokens.blockGap, 0)
                createGhost(timeText: timeText, height: height)
                    .frame(width: width, height: max(height, 0))
                    .offset(x: ScheduleTokens.gutterWidth, y: top)
            case .move(let id), .resize(let id):
                if let block = blocks.first(where: { $0.id == id }), let frame = dragFrame {
                    ScheduleTaskBlock(block: block.withSpan(drag.span, timeText: timeText), height: height)
                        .frame(width: frame.width, height: max(height, 0))
                        .scaleEffect(reduceMotion ? 1 : ScheduleTokens.liftScale)
                        .shadow(color: .black.opacity(0.25), radius: ScheduleTokens.liftShadowRadius, y: 4)
                        .offset(x: frame.minX, y: top)
                }
            }
        }
    }

    private func createGhost(timeText: String, height: CGFloat) -> some View {
        let accent = theme.accent.color
        let shape = RoundedRectangle(cornerRadius: ScheduleTokens.blockCornerRadius, style: .continuous)
        return shape
            .fill(accent.opacity(ScheduleTokens.blockFillOpacity))
            .overlay {
                shape.strokeBorder(accent, style: StrokeStyle(lineWidth: 1.5, dash: ScheduleTokens.createStrokeDash))
            }
            .overlay(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(loc: "schedule.newTask")
                        .font(.caption.weight(.semibold))
                    if height >= ScheduleTokens.blockTwoLineHeight {
                        Text(timeText).font(.caption2.monospacedDigit())
                    }
                }
                .foregroundStyle(theme.textPrimary.color)
                .lineLimit(1)
                .padding(.horizontal, Spacing.s)
                .padding(.vertical, Spacing.xs)
            }
            .allowsHitTesting(false)
    }

    private func rangeText(_ span: MinuteSpan) -> String {
        let dates = TimelineDrag.dates(for: span, on: day, calendar: calendar)
        return TaskTimeText.range(start: dates.start, end: dates.end, use24Hour: use24Hour, calendar: calendar)
    }

    // MARK: Долгое нажатие

    private func handlePress(_ phase: TimelinePressGesture.Phase, _ point: CGPoint) -> Bool {
        switch phase {
        case .began:
            guard pinch == nil, drag == nil else { return false }
            let placed = placements(width: contentWidth)
            let minute = scale.minute(forY: point.y)
            let hits = placed.map { TimelinePlacedBlock(id: $0.block.id, frame: $0.frame, isMovable: $0.block.isMovable) }
            switch TimelineHit.at(point, in: hits) {
            case .locked:
                return false
            case .empty:
                guard canCreate else { return false }
                drag = .begin(.create, at: minute)
                dragFrame = nil
            case .block(let id), .resizeHandle(let id):
                guard let placement = placed.first(where: { $0.block.id == id }),
                      let span = placement.block.span?.minuteSpan else { return false }
                let isResize = TimelineHit.at(point, in: hits) == .resizeHandle(id)
                drag = .begin(isResize ? .resize(id: id) : .move(id: id), original: span, at: minute)
                dragFrame = placement.frame
            }
            fingerY = point.y
            liftTick += 1
            startEdgeScroll()
        case .changed:
            guard drag != nil else { return true }
            fingerY = point.y
            followFinger()
        case .ended:
            finishDrag(commit: true)
        case .cancelled:
            finishDrag(commit: false)
        }
        return true
    }

    private func followFinger() {
        guard var current = drag else { return }
        if current.update(to: scale.minute(forY: fingerY)) {
            drag = current
            stepTick += 1
        }
    }

    private func finishDrag(commit: Bool) {
        edgeScroll?.cancel()
        edgeScroll = nil
        guard let finished = drag else { return }
        drag = nil
        dragFrame = nil
        guard commit, finished.hasChanges else { return }
        switch finished.kind {
        case .create:
            onCreate(finished.span)
        case .move(let id), .resize(let id):
            reschedule(id, from: finished.original, to: finished.span)
        }
    }

    private func reschedule(_ id: UUID, from: MinuteSpan, to: MinuteSpan) {
        guard from != to else { return }
        withAnimation(reduceMotion ? nil : Motion.spring) { onReschedule(id, from, to) }
    }

    /// Пока палец держит блок у края, шкала едет сама, а блок едет вместе с пальцем.
    private func startEdgeScroll() {
        edgeScroll?.cancel()
        edgeScroll = Task { @MainActor in
            let clock = ContinuousClock()
            var previous = clock.now
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
                guard !Task.isCancelled, drag != nil else { return }
                let current = clock.now
                let elapsed = min((current - previous) / .seconds(1), 0.05)
                previous = current
                let speed = TimelineEdgeScroll.velocity(fingerY: fingerY, visibleTop: metrics.visibleTop,
                                                        visibleBottom: metrics.visibleBottom)
                guard speed != 0 else { continue }
                let target = min(max(metrics.offset + speed * CGFloat(elapsed), metrics.minOffset), metrics.maxOffset)
                let applied = target - metrics.offset
                guard abs(applied) > 0.01 else { continue }
                position.scrollTo(y: target)
                // Геометрия обновится асинхронно — сдвигаем сами, чтобы следующий шаг считался от нового места.
                metrics.shift(by: applied)
                fingerY += applied
                followFinger()
            }
        }
    }

    // MARK: «Сейчас»

    private var nowLine: some View {
        let y = scale.y(forMinute: nowMinute)
        let color = ScheduleTokens.nowLine.color
        return HStack(spacing: 0) {
            Circle()
                .fill(color)
                .frame(width: ScheduleTokens.nowDot, height: ScheduleTokens.nowDot)
            Rectangle()
                .fill(color)
                .frame(height: ScheduleTokens.nowLineWidth)
        }
        .padding(.leading, ScheduleTokens.gutterWidth - ScheduleTokens.nowDot / 2)
        .frame(height: ScheduleTokens.nowDot)
        .offset(y: y - ScheduleTokens.nowDot / 2)
        .allowsHitTesting(false)
        .accessibilityElement()
        .accessibilityLabel(Text(loc: "schedule.now"))
        .accessibilityValue(Text(now.formatted(date: .omitted, time: .shortened)))
    }

    // MARK: Щипок

    /// Жест висит на содержимом, поэтому `startLocation` — в координатах шкалы.
    private var magnify: some Gesture {
        MagnifyGesture(minimumScaleDelta: 0.02)
            .onChanged { value in
                guard drag == nil else { return }
                if pinch == nil {
                    let anchorY = value.startLocation.y - metrics.offset
                    pinch = (hourHeight, scale.minute(forY: value.startLocation.y), anchorY)
                }
                guard let pinch else { return }
                let height = TimelineScale.clamped(pinch.height * value.magnification)
                guard height != hourHeight else { return }
                hourHeight = height
                let newOffset = TimelineScale(hourHeight: height)
                    .scrollOffset(keeping: pinch.minute, atViewportY: pinch.anchorY, viewportHeight: viewport)
                position.scrollTo(y: newOffset)
            }
            .onEnded { _ in pinch = nil }
    }

    // MARK: Автоскролл

    private func autoscroll(animated: Bool) {
        guard viewport > 0 else { return }
        didAutoscroll = true
        let minute = TimelineAutoscroll.minute(day: day, now: showsNow ? now : .distantPast, firstStartMinute: firstStartMinute,
                                               calendar: calendar)
        let target = scale.scrollOffset(toShow: Double(minute), viewportHeight: viewport)
        if animated, !reduceMotion {
            withAnimation(Motion.spring) { position.scrollTo(y: target) }
        } else {
            position.scrollTo(y: target)
        }
    }
}

/// Что шкале нужно знать о прокрутке: смещение, пределы и видимая часть в координатах содержимого.
private struct ScrollMetrics: Equatable {
    var offset: CGFloat = 0
    var minOffset: CGFloat = 0
    var maxOffset: CGFloat = 0
    var visibleTop: CGFloat = 0
    var visibleBottom: CGFloat = 0

    init() {}

    init(_ geometry: ScrollGeometry) {
        offset = geometry.contentOffset.y
        minOffset = -geometry.contentInsets.top
        maxOffset = max(geometry.contentSize.height - geometry.containerSize.height + geometry.contentInsets.bottom,
                        minOffset)
        visibleTop = geometry.visibleRect.minY + geometry.contentInsets.top
        visibleBottom = geometry.visibleRect.maxY - geometry.contentInsets.bottom
    }

    mutating func shift(by delta: CGFloat) {
        offset += delta
        visibleTop += delta
        visibleBottom += delta
    }
}

private extension ScheduleBlockModel {
    /// Копия для поднятого блока: новое окно и подпись времени.
    func withSpan(_ span: MinuteSpan, timeText: String) -> ScheduleBlockModel {
        ScheduleBlockModel(id: id, title: title, timeText: timeText,
                           span: TimelineSpan(startMinute: span.start, endMinute: span.end),
                           color: color, iconName: iconName, isRepeating: isRepeating, status: status,
                           partialPercent: partialPercent, isMovable: isMovable)
    }
}
