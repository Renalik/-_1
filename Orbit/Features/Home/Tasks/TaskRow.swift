import SwiftUI

/// Что показывает строка задачи — снимок `TaskItem` + категории, без SwiftData.
struct TaskRowModel: Identifiable, Hashable {
    let id: UUID
    let title: String
    let timeText: String?
    let status: TaskStatus
    let partialPercent: Int?
    let color: HexColor
    let iconName: String?
    let categoryName: String?
    let focusLinked: Bool

    var isSettled: Bool { status != .pending && status != .partial }
}

/// Строка списка задач дня (§4.5): чекбокс, название, время, иконка категории, значок фокуса.
/// Тап по чекбоксу — отметить / сбросить; тап по строке — детали; долгое нажатие — меню;
/// свайп вправо — «Выполнено», влево — «Не выполнено».
struct TaskRow: View {
    let model: TaskRowModel
    let onAction: (TaskStatusAction) -> Void
    let onPartial: () -> Void
    let onOpen: () -> Void

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOffset: CGFloat = 0

    var body: some View {
        ZStack {
            swipeBackground
            card
                .offset(x: dragOffset)
                .simultaneousGesture(swipe, including: .gesture)
        }
        .contextMenu { menu }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint(Text(loc: "task.row.hint"))
        .accessibilityAddTraits(model.status == .done ? [.isSelected] : [])
        .accessibilityAction { onOpen() }
        .accessibilityAction(named: Text(loc: "task.action.done")) { onAction(.done) }
        .accessibilityAction(named: Text(loc: "task.action.partial")) { onPartial() }
        .accessibilityAction(named: Text(loc: "task.action.missed")) { onAction(.missed) }
        .accessibilityAction(named: Text(loc: "task.action.reset")) { onAction(.reset) }
    }

    // MARK: Карточка

    private var card: some View {
        GlassCard(padding: 0) {
            HStack(spacing: Spacing.m) {
                Button {
                    onAction(TaskStatusChange.checkboxAction(for: model.status))
                } label: {
                    TaskCheckbox(status: model.status, partialPercent: model.partialPercent, color: model.color.color)
                        .frame(width: Sizes.iconButton, height: Sizes.iconButton)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text(loc: model.status == .pending ? "task.checkbox.hint.mark" : "task.checkbox.hint.reset"))

                Button(action: onOpen) {
                    HStack(spacing: Spacing.s) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: model.title)
                                .font(.body.weight(.medium))
                                .foregroundStyle(theme.textPrimary.color)
                                .strikethrough(model.status == .done, color: theme.textSecondary.color)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                            if let timeText = model.timeText {
                                Text(verbatim: timeText)
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(theme.textSecondary.color)
                            }
                        }
                        Spacer(minLength: Spacing.s)
                        if model.focusLinked {
                            Image(systemName: "scope")
                                .font(.system(size: TaskListTokens.icon, weight: .semibold))
                                .foregroundStyle(theme.accent.color)
                                .accessibilityLabel(Text(loc: "task.focusLinked"))
                        }
                        if let iconName = model.iconName {
                            Image(systemName: iconName)
                                .font(.system(size: TaskListTokens.icon, weight: .semibold))
                                .foregroundStyle(model.color.color)
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(.vertical, TaskListTokens.rowPaddingV)
                    .padding(.trailing, TaskListTokens.rowPaddingH)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.leading, Spacing.xs)
        }
        .opacity(model.isSettled ? TaskListTokens.settledOpacity : 1)
        .animation(Motion.standard(reduceMotion: reduceMotion), value: model.status)
    }

    // MARK: Меню

    @ViewBuilder
    private var menu: some View {
        Button { onAction(.done) } label: { Label { Text(loc: "task.action.done") } icon: { Image(systemName: "checkmark.circle") } }
        Button(action: onPartial) { Label { Text(loc: "task.action.partial") } icon: { Image(systemName: "circle.lefthalf.filled") } }
        Button { onAction(.missed) } label: { Label { Text(loc: "task.action.missed") } icon: { Image(systemName: "xmark.circle") } }
        if model.status != .pending {
            Button(role: .destructive) { onAction(.reset) } label: {
                Label { Text(loc: "task.action.reset") } icon: { Image(systemName: "arrow.uturn.backward") }
            }
        }
    }

    // MARK: Свайп

    /// Подложка под сдвинутой карточкой: зелёная «Готово» слева, приглушённая «Не выполнено» справа.
    private var swipeBackground: some View {
        let progress = min(abs(dragOffset) / TaskListTokens.swipeThreshold, 1)
        return RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous)
            .fill((dragOffset >= 0 ? theme.accent.color : theme.textSecondary.color).opacity(0.25 * progress))
            .overlay(alignment: dragOffset >= 0 ? .leading : .trailing) {
                Image(systemName: dragOffset >= 0 ? "checkmark" : "xmark")
                    .font(.body.weight(.bold))
                    .foregroundStyle(dragOffset >= 0 ? theme.accent.color : theme.textSecondary.color)
                    .scaleEffect(0.6 + 0.4 * progress)
                    .opacity(progress)
                    .padding(.horizontal, Spacing.xl)
            }
            .opacity(dragOffset == 0 ? 0 : 1)
            .accessibilityHidden(true)
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: TaskListTokens.swipeMinDistance)
            .onChanged { value in
                let dx = value.translation.width, dy = value.translation.height
                // Вертикальный жест — это прокрутка, не свайп.
                guard abs(dx) > abs(dy) * 1.5 || dragOffset != 0 else { return }
                dragOffset = TaskSwipe.rubberBand(dx)
            }
            .onEnded { value in
                let action = TaskSwipe.action(for: dragOffset == 0 ? 0 : value.translation.width)
                withAnimation(Motion.standard(reduceMotion: reduceMotion)) { dragOffset = 0 }
                if let action { onAction(action) }
            }
    }
}

/// Чистая логика свайпа: порог и «резинка».
enum TaskSwipe {
    /// Вправо дальше порога — «Выполнено», влево — «Не выполнено».
    static func action(for translation: CGFloat) -> TaskStatusAction? {
        guard translation.isFinite else { return nil }
        if translation >= TaskListTokens.swipeThreshold { return .done }
        if translation <= -TaskListTokens.swipeThreshold { return .missed }
        return nil
    }

    /// За порогом карточка едет медленнее.
    static func rubberBand(_ translation: CGFloat) -> CGFloat {
        guard translation.isFinite else { return 0 }
        let limit = TaskListTokens.swipeThreshold
        let magnitude = abs(translation)
        guard magnitude > limit else { return translation }
        let extra = (magnitude - limit) * TaskListTokens.swipeResistance
        return (limit + extra) * (translation < 0 ? -1 : 1)
    }
}
