import SwiftUI

/// Блок «Задачи на сегодня» на главной (§4.3): сначала задачи «весь день», потом по времени.
/// Отмеченная задача задерживается на месте на `TaskListTokens.settleDelay`, затем плавно уходит вниз своей группы.
struct HomeTaskList: View {
    let rows: [TaskRowModel]
    let entries: [TaskListEntry]
    var onAction: (UUID, TaskStatusAction) -> Void

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.soundPlayer) private var soundPlayer

    @State private var holding: Set<UUID> = []
    @State private var detailID: UUID?
    @State private var partialID: UUID?
    /// Счётчики для хаптики (§2.1): отметка «готово» — success, остальные статусы — лёгкий удар.
    @State private var doneTick = 0
    @State private var markTick = 0

    private var byID: [UUID: TaskRowModel] {
        Dictionary(rows.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private var layout: TaskListLayout { TaskListLayout.make(entries, holding: holding) }

    private var doneCount: Int { rows.filter { $0.status == .done }.count }

    var body: some View {
        GlassCard(block: .homeTasks) {
            VStack(alignment: .leading, spacing: TaskListTokens.rowGap) {
                header
                if rows.isEmpty {
                    Text(loc: "home.tasks.empty")
                        .font(.subheadline)
                        .foregroundStyle(theme.textSecondary.color)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, Spacing.s)
                } else {
                    let current = layout
                    if !current.allDay.isEmpty {
                        sectionLabel("home.tasks.allDay")
                        rowsView(current.allDay)
                    }
                    rowsView(current.timed)
                }
            }
        }
        .sensoryFeedback(.success, trigger: doneTick)
        .sensoryFeedback(.impact(weight: .light), trigger: markTick)
        .sheet(item: detailBinding) { item in
            TaskDetailSheet(model: item.model,
                            onAction: { action in perform(action, on: item.id) },
                            onPartial: { detailID = nil; partialID = item.id })
                .presentationDetents([.medium])
        }
        .sheet(item: partialBinding) { item in
            TaskPartialSheet(title: item.model.title, color: item.model.color,
                             initialPercent: item.model.partialPercent) { percent in
                perform(.partial(percent), on: item.id)
            }
            .presentationDetents([.height(320)])
        }
    }

    // MARK: Части

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(loc: "home.tasks.title")
                .font(.headline)
                .foregroundStyle(theme.textPrimary.color)
            Spacer(minLength: Spacing.s)
            if !rows.isEmpty {
                Text(verbatim: L10n.format("home.tasks.doneCount", doneCount, rows.count))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(theme.textSecondary.color)
                    .contentTransition(.numericText())
            }
        }
        .padding(.bottom, Spacing.xs)
    }

    private func sectionLabel(_ key: String) -> some View {
        Text(loc: key)
            .font(.caption.weight(.semibold))
            .textCase(.uppercase)
            .foregroundStyle(theme.textSecondary.color)
    }

    private func rowsView(_ ids: [UUID]) -> some View {
        ForEach(ids, id: \.self) { id in
            if let model = byID[id] {
                TaskRow(model: model,
                        onAction: { action in perform(action, on: id) },
                        onPartial: { partialID = id },
                        onOpen: { detailID = id })
                    .transition(.opacity)
            }
        }
    }

    // MARK: Действия

    private func perform(_ action: TaskStatusAction, on id: UUID) {
        let wasSettled = byID[id].map { TaskListLayout.isSettled($0.status) } ?? false
        let willSettle = TaskListLayout.isSettled(TaskStatusChange.applying(action, at: .now).status)
        if willSettle && !wasSettled {
            holding.insert(id)
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(TaskListTokens.settleDelay))
                withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
                    _ = holding.remove(id)
                }
            }
        } else {
            holding.remove(id)
        }
        feedback(for: action)
        withAnimation(Motion.standard(reduceMotion: reduceMotion)) {
            onAction(id, action)
        }
    }

    /// Хаптика и звук отметки (§4.5): «готово» — звук «check», «частично» — «partial».
    private func feedback(for action: TaskStatusAction) {
        switch action {
        case .done:
            doneTick += 1
            soundPlayer?.play(.check)
        case .partial:
            markTick += 1
            soundPlayer?.play(.partial)
        case .missed, .reset:
            markTick += 1
        }
    }

    private struct Selected: Identifiable {
        let id: UUID
        let model: TaskRowModel
    }

    private var detailBinding: Binding<Selected?> {
        Binding(get: { detailID.flatMap { id in byID[id].map { Selected(id: id, model: $0) } } },
                set: { detailID = $0?.id })
    }

    private var partialBinding: Binding<Selected?> {
        Binding(get: { partialID.flatMap { id in byID[id].map { Selected(id: id, model: $0) } } },
                set: { partialID = $0?.id })
    }
}

// MARK: - Превью

#if DEBUG
/// Строки для превью блока задач и его листов.
enum TaskRowPreviewData {
    static let rows: [TaskRowModel] = [
        TaskRowModel(id: UUID(), title: "Витамины", timeText: nil, status: .done, partialPercent: nil,
                     color: "#34C759", iconName: "pills.fill", categoryName: "Здоровье", focusLinked: false),
        TaskRowModel(id: UUID(), title: "Пробежка", timeText: "07:00 – 07:45", status: .partial, partialPercent: 60,
                     color: "#FF9F0A", iconName: "figure.run", categoryName: "Спорт", focusLinked: false),
        TaskRowModel(id: UUID(), title: "Отчёт по проекту", timeText: "10:00 – 12:00", status: .pending,
                     partialPercent: nil, color: "#0A84FF", iconName: "briefcase.fill", categoryName: "Работа",
                     focusLinked: true),
        TaskRowModel(id: UUID(), title: "Звонок маме", timeText: "18:30 – 19:00", status: .missed,
                     partialPercent: nil, color: "#BF5AF2", iconName: nil, categoryName: nil, focusLinked: false),
    ]

    static var entries: [TaskListEntry] {
        let base = Calendar.current.startOfDay(for: .now)
        let times: [(Int, Int, Bool)] = [(0, 24 * 60, true), (7 * 60, 7 * 60 + 45, false),
                                         (10 * 60, 12 * 60, false), (18 * 60 + 30, 19 * 60, false)]
        return zip(rows, times).map { row, time in
            TaskListEntry(id: row.id, start: base.addingTimeInterval(Double(time.0) * 60),
                          end: base.addingTimeInterval(Double(time.1) * 60), isAllDay: time.2,
                          status: row.status, title: row.title)
        }
    }
}

/// Живой список для превью: отметки меняют строки на месте.
private struct HomeTaskListPlayground: View {
    @State private var rows = TaskRowPreviewData.rows
    @State private var entries = TaskRowPreviewData.entries

    var body: some View {
        ScrollView {
            HomeTaskList(rows: rows, entries: entries) { id, action in
                let change = TaskStatusChange.applying(action, at: .now)
                if let i = rows.firstIndex(where: { $0.id == id }) {
                    let r = rows[i]
                    rows[i] = TaskRowModel(id: r.id, title: r.title, timeText: r.timeText, status: change.status,
                                           partialPercent: change.partialPercent, color: r.color,
                                           iconName: r.iconName, categoryName: r.categoryName,
                                           focusLinked: r.focusLinked)
                }
                if let i = entries.firstIndex(where: { $0.id == id }) { entries[i].status = change.status }
            }
            .padding(Spacing.screenEdge)
        }
    }
}

#Preview("Задачи — светлая") {
    HomeTaskListPlayground().environment(\.theme, BuiltInThemes.claudeLight)
}
#Preview("Задачи — тёмная") {
    HomeTaskListPlayground().environment(\.theme, BuiltInThemes.midnight)
}
#Preview("Задачи — пусто") {
    HomeTaskList(rows: [], entries: [], onAction: { _, _ in })
        .padding(Spacing.screenEdge)
        .environment(\.theme, BuiltInThemes.sky)
}
#endif
