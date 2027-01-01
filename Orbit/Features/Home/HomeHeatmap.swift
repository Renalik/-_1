import SwiftData
import SwiftUI

/// Тепловая карта на главной (§4.6): последние 60 дней, недели — столбцы, понедельник сверху.
/// Цвет клетки — уровень дня 0–5 из цветов темы, без чисел; сегодня обведено. Тап по клетке — дата,
/// «Вся история» — полная карта (пока заглушка, экран статистики — этап 4).
struct HomeHeatmap: View {
    let today: Date
    var shape: HeatmapCellShape
    var onOpen: () -> Void

    @Query private var tasks: [TaskItem]
    @Environment(\.theme) private var theme
    @State private var selected: HeatmapCell?
    @State private var width: CGFloat = 0
    @State private var showsHistory = false

    private let calendar: OrbitCalendar

    init(today: Date, shape: HeatmapCellShape, calendar: OrbitCalendar = .current, onOpen: @escaping () -> Void) {
        self.today = today
        self.shape = shape
        self.calendar = calendar
        self.onOpen = onOpen
        let last = calendar.startOfDay(today)
        let first = calendar.addingDays(-(HeatmapTokens.days - 1), to: last)
        let next = calendar.addingDays(1, to: last)
        _tasks = Query(filter: #Predicate<TaskItem> { $0.date >= first && $0.date < next })
    }

    private var grid: HeatmapGrid {
        let levels = HeatmapGrid.levels(for: tasks.map { (day: $0.date, score: $0.scoreInput) }, calendar: calendar)
        return HeatmapGrid.make(today: today, levels: levels, calendar: calendar)
    }

    var body: some View {
        let grid = grid
        GlassCard(block: .homeHeatmap) {
            VStack(alignment: .leading, spacing: Spacing.s) {
                header
                cells(grid, width: width)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                legend
            }
        }
        .accessibilityElement(children: .contain)
        .sheet(isPresented: $showsHistory) {
            PlaceholderScreen(titleKey: "home.heatmap.allHistory", systemImage: "square.grid.3x3.fill",
                              stageKey: "placeholder.stage4")
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    // MARK: Части

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(loc: "home.heatmap.title")
                .font(.headline)
                .foregroundStyle(theme.textPrimary.color)
            Spacer()
            if let selectedText {
                Text(selectedText)
                    .font(.footnote)
                    .foregroundStyle(theme.textSecondary.color)
                    .transition(.opacity)
            }
            Button {
                showsHistory = true
                onOpen()
            } label: {
                HStack(spacing: 2) {
                    Text(loc: "home.heatmap.allHistory")
                    Image(systemName: "chevron.right").imageScale(.small)
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(theme.accent.color)
            }
            .buttonStyle(.plain)
        }
        .animation(Motion.spring, value: selected)
    }

    private var selectedText: String? {
        guard let selected else { return nil }
        return selected.day.formatted(.dateTime.day().month(.abbreviated).weekday(.abbreviated))
    }

    /// Ширина клетки подбирается под карточку, но не больше `maxCell`.
    private func cellSize(_ grid: HeatmapGrid, width: CGFloat) -> CGFloat {
        let count = CGFloat(max(grid.columns.count, 1))
        guard width > 0 else { return HeatmapTokens.maxCell / 2 }
        let fit = (width - HeatmapTokens.cellGap * (count - 1)) / count
        return max(min(fit, HeatmapTokens.maxCell), 4)
    }

    private func cells(_ grid: HeatmapGrid, width: CGFloat) -> some View {
        let size = cellSize(grid, width: width)
        return HStack(alignment: .top, spacing: HeatmapTokens.cellGap) {
            ForEach(grid.columns.indices, id: \.self) { week in
                VStack(spacing: HeatmapTokens.cellGap) {
                    ForEach(0..<7, id: \.self) { weekday in
                        if let cell = grid.columns[week][weekday] {
                            cellView(cell, size: size)
                        } else {
                            Color.clear.frame(width: size, height: size)
                        }
                    }
                }
            }
        }
    }

    private func cellView(_ cell: HeatmapCell, size: CGFloat) -> some View {
        HeatmapCellShapeView(shape: shape, size: size)
            .fill(theme.heatmapColor(level: cell.level).color)
            .overlay {
                if cell.isToday || cell == selected {
                    HeatmapCellShapeView(shape: shape, size: size)
                        .stroke(theme.textPrimary.color, lineWidth: HeatmapTokens.todayStroke)
                }
            }
            .frame(width: size, height: size)
            .onTapGesture {
                selected = selected == cell ? nil : cell
            }
            .accessibilityElement()
            .accessibilityLabel(Text(cell.day.formatted(date: .long, time: .omitted)))
            .accessibilityValue(Text(L10n.format("home.heatmap.levelValue", cell.level)))
    }

    private var legend: some View {
        HStack(spacing: Spacing.xs) {
            Spacer()
            Text(loc: "home.heatmap.less")
            ForEach(0...5, id: \.self) { level in
                HeatmapCellShapeView(shape: shape, size: HeatmapTokens.legendCell)
                    .fill(theme.heatmapColor(level: level).color)
                    .frame(width: HeatmapTokens.legendCell, height: HeatmapTokens.legendCell)
            }
            Text(loc: "home.heatmap.more")
        }
        .font(.caption2)
        .foregroundStyle(theme.textSecondary.color)
        .accessibilityHidden(true)
    }
}

/// Форма клетки из настроек: скруглённый квадрат, квадрат или круг.
struct HeatmapCellShapeView: Shape {
    var shape: HeatmapCellShape
    var size: CGFloat

    func path(in rect: CGRect) -> Path {
        switch shape {
        case .roundedSquare:
            Path(roundedRect: rect, cornerRadius: size * HeatmapTokens.roundedRatio, style: .continuous)
        case .square:
            Path(rect)
        case .circle:
            Path(ellipseIn: rect)
        }
    }
}

#if DEBUG
#Preview("Тепловая карта — светлая") {
    ScrollView {
        HomeHeatmap(today: .now, shape: .roundedSquare) {}
            .padding()
    }
    .background { ThemedBackground() }
    .environment(\.theme, BuiltInThemes.claudeLight)
    .modelContainer(HomePreviewData.container())
}

#Preview("Тепловая карта — тёмная, круги") {
    ScrollView {
        HomeHeatmap(today: .now, shape: .circle) {}
            .padding()
    }
    .background { ThemedBackground() }
    .environment(\.theme, BuiltInThemes.midnight)
    .preferredColorScheme(.dark)
    .modelContainer(HomePreviewData.container())
}

#Preview("Тепловая карта — пусто") {
    HomeHeatmap(today: .now, shape: .square) {}
        .padding()
        .environment(\.theme, BuiltInThemes.sky)
        .modelContainer(HomePreviewData.container(withData: false))
}
#endif
