import SwiftUI

/// Стиль 3 «Деления» (спидометр, §10.1):
/// - 54 радиальных деления по дуге (длина 14 pt, толщина 3 pt, скругление);
/// - незаполненные — `textPrimary` 12 %;
/// - заполненные — градиент от начала дуги к концу + свечение;
/// - текущее деление длиннее (22 pt) и ярче;
/// - каждые 25 % — деление-маркер потолще;
/// - в центре цифры SF Mono, очень крупно;
/// - при росте деления загораются по одному с задержкой 15 мс (при уменьшении — гаснут так же, с конца).
///
/// Рисуется одним `Canvas`: 54 деления + два размытых слоя свечения — дёшево и держит 120 Гц.
/// Покадровая перерисовка идёт только пока деления загораются (и «дыхание» свободного дня).
struct TicksGaugeStyle: OrbitGaugeStyle {
    /// Толщина полосы делений = длина текущего деления: от неё радиус, голова и подписи выреза.
    var lineWidth: CGFloat { GaugeTokens.tickCurrentLength }
    var percentFontDesign: Font.Design { .monospaced }
    var percentScale: CGFloat { GaugeTokens.ticksPercentScale }

    func makeBody(configuration: OrbitGaugeConfiguration) -> some View {
        TicksGaugeBody(configuration: configuration)
    }
}

private struct TicksGaugeBody: View {
    let configuration: OrbitGaugeConfiguration

    @State private var ignition = GaugeTickIgnition.idle(0)
    @State private var igniting = false

    private let layout = GaugeTickLayout.standard

    private var geometry: GaugeGeometry { configuration.geometry }
    private var palette: GaugePalette { configuration.palette }
    private var isFreeDay: Bool { configuration.state.mode.isFreeDay }
    private var targetLit: Int { isFreeDay ? 0 : layout.litCount(for: configuration.progress) }

    var body: some View {
        let side = geometry.side
        let margin = GaugeTokens.tickCanvasMargin
        let breathing = isFreeDay && configuration.allowsAmbientMotion
        let ticksPalette = TicksPalette(layout: layout, palette: palette)
        let glowOpacity = configuration.palette.isDark ? GaugeTokens.tickGlowOpacityDark : GaugeTokens.tickGlowOpacityLight
        let snapshot = ignition
        let freeDay = isFreeDay

        // Пока деления загораются — каждый кадр; «дыхание» свободного дня — 30 раз в секунду; иначе стоит.
        TimelineView(.animation(minimumInterval: igniting ? nil : 1.0 / 30.0, paused: !(igniting || breathing))) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            let frame = TicksFrame(layout: layout, side: side, ignition: snapshot, time: time, palette: ticksPalette,
                                   glowOpacity: glowOpacity,
                                   freeGlow: freeDay ? GaugeFreeDayGlow.breathingOpacity(at: time, animated: breathing) : 0)
            Canvas { context, size in
                frame.draw(in: &context, size: size)
            }
        }
        // Поле шире квадрата, чтобы свечение у краёв не обрезалось.
        .frame(width: side + margin * 2, height: side + margin * 2)
        .frame(width: side, height: side)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { retarget(to: targetLit, fromZero: true) }
        .onChange(of: targetLit) { _, new in retarget(to: new) }
        .task(id: ignition) {
            guard igniting else { return }
            let left = ignition.duration - (Date.timeIntervalSinceReferenceDate - ignition.startedAt)
            do {
                if left > 0 { try await Task.sleep(for: .seconds(left)) }
                igniting = false
            } catch {}
        }
    }

    /// Новая цель: деления загораются (гаснут) по одному от того, что горит сейчас.
    /// При «Уменьшении движения» — сразу, без перебора.
    private func retarget(to target: Int, fromZero: Bool = false) {
        guard !configuration.reduceMotion else {
            ignition = .idle(target)
            igniting = false
            return
        }
        let now = Date.timeIntervalSinceReferenceDate
        var base = fromZero ? GaugeTickIgnition.idle(0) : ignition
        base.fade = GaugeTokens.tickIgniteFade
        let next = base.retargeted(to: target, at: now)
        ignition = next
        igniting = next.changedCount > 0
    }
}

/// Цвета делений, посчитанные один раз на тему: градиент закреплён за дугой (деление на 30 % всегда
/// одного цвета), поэтому цвета не «переезжают», пока деления загораются по одному.
private struct TicksPalette {
    var unlit: Color
    var lit: [Color]
    var current: [Color]

    init(layout: GaugeTickLayout, palette: GaugePalette) {
        unlit = palette.textPrimary.withAlpha(palette.textPrimary.alpha * GaugeTokens.tickUnlitOpacity).color
        let colors = (0..<layout.count).map { palette.fillColor(at: layout.position(of: $0)) }
        lit = colors.map(\.color)
        current = colors.map { $0.mixed(with: GaugeTokens.headColor, amount: GaugeTokens.tickCurrentBrighten).color }
    }
}

/// Один кадр делений: что горит, что текущее, свечения.
private struct TicksFrame {
    let layout: GaugeTickLayout
    let side: CGFloat
    let ignition: GaugeTickIgnition
    let time: TimeInterval
    let palette: TicksPalette
    let glowOpacity: Double
    /// Свечение свободного дня (0 — нет).
    let freeGlow: Double

    func draw(in context: inout GraphicsContext, size: CGSize) {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let lit = ignition.litCount(at: time)
        let current = layout.currentIndex(litCount: lit)
        let brightness = (0..<layout.count).map { ignition.brightness(of: $0, at: time) }
        let paths = (0..<layout.count).map { tickPath($0, isCurrent: $0 == current, center: center) }

        // Незаполненные (под всеми — горящие кладутся сверху с яркостью).
        for path in paths {
            context.fill(path, with: .color(palette.unlit))
        }

        // «Свободный день»: мягкое «дышащее» свечение всех делений.
        if freeGlow > 0 {
            context.drawLayer { layer in
                layer.addFilter(.blur(radius: GaugeTokens.tickGlowBlur * 2))
                for index in paths.indices {
                    layer.fill(paths[index], with: .color(palette.lit[index].opacity(freeGlow)))
                }
            }
        }

        guard lit > 0 || brightness.contains(where: { $0 > 0 }) else { return }

        // Свечение горящих.
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: GaugeTokens.tickGlowBlur))
            for index in paths.indices where brightness[index] > 0 {
                layer.fill(paths[index], with: .color(palette.lit[index].opacity(brightness[index] * glowOpacity)))
            }
        }

        // Горящие.
        for index in paths.indices where brightness[index] > 0 && index != current {
            context.fill(paths[index], with: .color(palette.lit[index].opacity(brightness[index])))
        }

        // Текущее: длиннее, светлее, со своим сильным свечением.
        if let current {
            let b = brightness[current]
            context.drawLayer { layer in
                layer.addFilter(.blur(radius: GaugeTokens.tickCurrentGlowBlur))
                layer.fill(paths[current], with: .color(palette.current[current].opacity(b * GaugeTokens.tickCurrentGlowOpacity)))
            }
            context.fill(paths[current], with: .color(palette.current[current].opacity(b)))
        }
    }

    /// Деление — скруглённый прямоугольник по радиусу: внешний край на краю квадрата, внутрь на длину.
    private func tickPath(_ index: Int, isCurrent: Bool, center: CGPoint) -> Path {
        let outer = side / 2
        let length = isCurrent ? GaugeTokens.tickCurrentLength : GaugeTokens.tickLength
        let width = layout.isMarker(index) ? GaugeTokens.tickMarkerWidth : GaugeTokens.tickWidth
        let rect = CGRect(x: outer - length, y: -width / 2, width: length, height: width)
        let angle = layout.degrees(of: index) * .pi / 180
        let transform = CGAffineTransform(rotationAngle: CGFloat(angle))
            .concatenating(CGAffineTransform(translationX: center.x, y: center.y))
        return Path(roundedRect: rect, cornerRadius: width / 2).applying(transform)
    }
}

// MARK: - Превью

#if DEBUG
#Preview("Деления — текущая задача — светлая") {
    GaugePreview(state: GaugePreviewData.current, styleKind: .ticks, theme: BuiltInThemes.claudeLight)
}
#Preview("Деления — текущая задача — тёмная") {
    GaugePreview(state: GaugePreviewData.current, styleKind: .ticks, theme: BuiltInThemes.midnight)
}
#Preview("Деления — следующая — светлая") {
    GaugePreview(state: GaugePreviewData.upcoming, styleKind: .ticks, theme: BuiltInThemes.sky)
}
#Preview("Деления — следующая — тёмная") {
    GaugePreview(state: GaugePreviewData.upcoming, styleKind: .ticks, theme: BuiltInThemes.claudeDark)
}
#Preview("Деления — итог дня — светлая") {
    GaugePreview(state: GaugePreviewData.overview, styleKind: .ticks, theme: BuiltInThemes.mint)
}
#Preview("Деления — итог дня — тёмная") {
    GaugePreview(state: GaugePreviewData.overview, styleKind: .ticks, theme: BuiltInThemes.neon)
}
#Preview("Деления — свободный день — светлая") {
    GaugePreview(state: GaugePreviewData.freeDay, styleKind: .ticks, theme: BuiltInThemes.claudeLight)
}
#Preview("Деления — свободный день — тёмная") {
    GaugePreview(state: GaugePreviewData.freeDay, styleKind: .ticks, theme: BuiltInThemes.midnight)
}
#Preview("Деления — 100 % — тёмная") {
    GaugePreview(state: GaugePreviewData.complete, styleKind: .ticks, theme: BuiltInThemes.aurora)
}
#Preview("Деления — живое переключение — светлая") {
    GaugePlayground(styleKind: .ticks, theme: BuiltInThemes.claudeLight)
}
#Preview("Деления — живое переключение — тёмная") {
    GaugePlayground(styleKind: .ticks, theme: BuiltInThemes.ember)
}
#endif
