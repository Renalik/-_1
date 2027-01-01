import SwiftUI

/// Лист «Частично…» (§4.5): слайдер 5–95 % с шагом 5, превью чекбокса-«пирога».
struct TaskPartialSheet: View {
    let title: String
    let color: HexColor
    let onSave: (Int) -> Void

    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @State private var percent: Int

    init(title: String, color: HexColor, initialPercent: Int?, onSave: @escaping (Int) -> Void) {
        self.title = title
        self.color = color
        self.onSave = onSave
        _percent = State(initialValue: PartialPercent.clamp(initialPercent ?? 50))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: Spacing.l) {
                Text(verbatim: title)
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity)

                HStack(spacing: Spacing.m) {
                    TaskCheckbox(status: .partial, partialPercent: percent, color: color.color)
                        .scaleEffect(1.4)
                        .accessibilityHidden(true)
                    Text(verbatim: L10n.format("percent.value", percent))
                        .font(.largeTitle.weight(.semibold).monospacedDigit())
                        .contentTransition(.numericText(value: Double(percent)))
                        .animation(Motion.spring, value: percent)
                        .accessibilityHidden(true)
                }

                Slider(value: percentBinding,
                       in: Double(PartialPercent.range.lowerBound)...Double(PartialPercent.range.upperBound),
                       step: Double(PartialPercent.step)) {
                    Text(loc: "task.partial.a11y")
                } minimumValueLabel: {
                    Text(verbatim: L10n.format("percent.value", PartialPercent.range.lowerBound))
                } maximumValueLabel: {
                    Text(verbatim: L10n.format("percent.value", PartialPercent.range.upperBound))
                }
                .tint(color.color)
                .font(.caption.monospacedDigit())
                .foregroundStyle(theme.textSecondary.color)
                .accessibilityValue(Text(verbatim: L10n.format("percent.value", percent)))
                .sensoryFeedback(.selection, trigger: percent)

                GlassButton(loc: "task.partial.save", kind: .prominent, fillsWidth: true) {
                    onSave(percent)
                    dismiss()
                }
            }
            .padding(Spacing.screenEdge)
            .foregroundStyle(theme.textPrimary.color)
            .navigationTitle(Text(loc: "task.partial.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(Text(loc: "common.close"))
                }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    private var percentBinding: Binding<Double> {
        Binding(get: { Double(percent) }, set: { percent = PartialPercent.clamp(Int($0.rounded())) })
    }
}

#if DEBUG
#Preview("Частично — светлая") {
    Color.clear.sheet(isPresented: .constant(true)) {
        TaskPartialSheet(title: "Английский: 30 слов", color: HexColor(hex: "#BF5AF2") ?? BuiltInThemes.claudeLight.accent,
                         initialPercent: 40) { _ in }
    }
    .environment(\.theme, BuiltInThemes.claudeLight)
}

#Preview("Частично — тёмная") {
    Color.clear.sheet(isPresented: .constant(true)) {
        TaskPartialSheet(title: "Английский: 30 слов", color: HexColor(hex: "#34C759") ?? BuiltInThemes.midnight.accent,
                         initialPercent: nil) { _ in }
    }
    .environment(\.theme, BuiltInThemes.midnight)
    .preferredColorScheme(.dark)
}
#endif
