import SwiftUI

/// Лист «Новая задача» (§4.3 → §5.4). Пока пустой: поля, проверка пересечений и лист конфликта — подэтап 2.7.
struct NewTaskSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme

    var body: some View {
        NavigationStack {
            Color.clear
                .navigationTitle(Text(loc: "home.newTask.title"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button { dismiss() } label: { Image(systemName: "xmark") }
                            .accessibilityLabel(Text(loc: "common.close"))
                    }
                }
        }
        .foregroundStyle(theme.textPrimary.color)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}

#Preview("Новая задача — светлая") {
    Color.clear
        .sheet(isPresented: .constant(true)) { NewTaskSheet() }
        .environment(\.theme, BuiltInThemes.claudeLight)
}

#Preview("Новая задача — тёмная") {
    Color.clear
        .sheet(isPresented: .constant(true)) { NewTaskSheet() }
        .environment(\.theme, BuiltInThemes.midnight)
        .preferredColorScheme(.dark)
}
