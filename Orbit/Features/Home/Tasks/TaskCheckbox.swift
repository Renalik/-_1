import SwiftUI

/// Чекбокс задачи в цвете категории (§4.5): пустой круг, галочка (рисуется), «пирог» частичного,
/// штриховой круг с крестиком — не выполнено, перечёркнутый — отменено.
struct TaskCheckbox: View {
    let status: TaskStatus
    let partialPercent: Int?
    let color: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 0…1 — насколько нарисована галочка.
    @State private var checkTrim: CGFloat

    init(status: TaskStatus, partialPercent: Int?, color: Color) {
        self.status = status
        self.partialPercent = partialPercent
        self.color = color
        _checkTrim = State(initialValue: status == .done ? 1 : 0)
    }

    var body: some View {
        ZStack {
            switch status {
            case .pending:
                Circle().strokeBorder(color, lineWidth: TaskListTokens.checkboxStroke)
            case .done:
                Circle().fill(color)
            case .partial:
                Circle().strokeBorder(color, lineWidth: TaskListTokens.checkboxStroke)
                PieSlice(fraction: Double(partialPercent ?? 0) / 100)
                    .fill(color.opacity(TaskListTokens.pieOpacity))
                    .padding(TaskListTokens.checkboxStroke * 2)
            case .missed:
                Circle().strokeBorder(color.opacity(TaskListTokens.settledOpacity),
                                      style: StrokeStyle(lineWidth: TaskListTokens.checkboxStroke,
                                                         dash: TaskListTokens.missedDash))
                Image(systemName: "xmark")
                    .font(.system(size: TaskListTokens.checkbox * 0.38, weight: .bold))
                    .foregroundStyle(color.opacity(TaskListTokens.settledOpacity))
            case .cancelled:
                Circle().strokeBorder(color.opacity(TaskListTokens.settledOpacity),
                                      lineWidth: TaskListTokens.checkboxStroke)
                Rectangle()
                    .fill(color.opacity(TaskListTokens.settledOpacity))
                    .frame(width: TaskListTokens.checkbox * 0.6, height: TaskListTokens.checkboxStroke)
                    .rotationEffect(.degrees(-45))
            }
            if status == .done {
                CheckmarkShape()
                    .trim(from: 0, to: checkTrim)
                    .stroke(.white, style: StrokeStyle(lineWidth: TaskListTokens.checkmarkStroke,
                                                       lineCap: .round, lineJoin: .round))
                    .padding(TaskListTokens.checkbox * 0.27)
            }
        }
        .frame(width: TaskListTokens.checkbox, height: TaskListTokens.checkbox)
        .contentShape(Circle())
        .onChange(of: status) { _, new in
            guard new == .done else { checkTrim = 0; return }
            if reduceMotion {
                checkTrim = 1
            } else {
                checkTrim = 0
                withAnimation(.easeOut(duration: TaskListTokens.checkmarkDuration)) { checkTrim = 1 }
            }
        }
        .animation(Motion.standard(reduceMotion: reduceMotion), value: status)
        .animation(Motion.standard(reduceMotion: reduceMotion), value: partialPercent)
    }
}

/// Галочка в квадрате 1×1.
struct CheckmarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.55))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.38, y: rect.maxY - rect.height * 0.08))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.1))
        return path
    }
}

/// Сектор круга от 12 часов по часовой стрелке; анимируется по доле.
struct PieSlice: Shape {
    var fraction: Double

    var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let f = fraction.isFinite ? min(max(fraction, 0), 1) : 0
        guard f > 0 else { return Path() }
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        var path = Path()
        path.move(to: center)
        path.addArc(center: center, radius: radius, startAngle: .degrees(-90),
                    endAngle: .degrees(-90 + 360 * f), clockwise: false)
        path.closeSubpath()
        return path
    }
}

#if DEBUG
#Preview("Чекбокс — все состояния") {
    HStack(spacing: 16) {
        TaskCheckbox(status: .pending, partialPercent: nil, color: .green)
        TaskCheckbox(status: .done, partialPercent: nil, color: .blue)
        TaskCheckbox(status: .partial, partialPercent: 40, color: .purple)
        TaskCheckbox(status: .missed, partialPercent: nil, color: .orange)
        TaskCheckbox(status: .cancelled, partialPercent: nil, color: .gray)
    }
    .padding()
}
#endif
