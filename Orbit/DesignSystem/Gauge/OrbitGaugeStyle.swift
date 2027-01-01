import SwiftUI

/// Всё, что нужно стилю, чтобы нарисовать дугу (§10.1). Одна конфигурация на все пять стилей:
/// «Ореол» и «Стекло» берут `progress`, «Неон» — ещё `state.dayTimeProgress`,
/// «Сегменты» — `state.segments` и цвета категорий, все — палитру и тему.
struct OrbitGaugeConfiguration {
    /// Режим, сегменты, процент дня, прогресс дня по времени.
    var state: GaugeState
    /// Значение дуги 0…1 (то же, что `state.progress`; анимирует контейнер).
    var progress: Double { state.progress }
    var palette: GaugePalette
    /// Тема целиком — для эффектов, которым мало палитры (тонировка стекла, цвета диаграмм).
    var theme: Theme
    /// Квадрат и толщина дуги этого стиля.
    var geometry: GaugeGeometry
    /// «Уменьшение движения»: без пульса, волн, мерцаний и частиц.
    var reduceMotion: Bool
    /// Режим энергосбережения: тяжёлые эффекты выключить (§14).
    var lowPower: Bool

    /// Можно ли крутить постоянные анимации (пульс, волна, переливы).
    var allowsAmbientMotion: Bool { !reduceMotion && !lowPower }
}

/// Стиль прогресс-бара 270° (§10.1). Стиль рисует только дугу и её эффекты; подписи,
/// анимация значения, вспышка «100 %» и доступность — общие, в `GaugeView`.
/// Новый стиль = тип с этим протоколом + строка в `GaugeStyleKind.style`. Главная не меняется.
///
/// Название не `GaugeStyle`, чтобы не путаться с `SwiftUI.GaugeStyle`.
@MainActor
protocol OrbitGaugeStyle {
    associatedtype Body: View
    /// Толщина дуги (от неё — радиус и место под подписи выреза).
    var lineWidth: CGFloat { get }
    /// Шрифт крупных процентов в центре: по умолчанию SF Rounded («Деления» — моно).
    var percentFontDesign: Font.Design { get }
    /// Множитель размера крупных процентов (1 — обычные ~56 pt; «Деления» — «очень крупно»).
    var percentScale: CGFloat { get }
    /// Дуга в квадрате `configuration.geometry.side`. Значение `progress` анимирует контейнер,
    /// поэтому всё, что от него зависит, должно быть `Animatable` (иначе прыгнет без анимации).
    @ViewBuilder func makeBody(configuration: OrbitGaugeConfiguration) -> Body
}

extension OrbitGaugeStyle {
    var percentFontDesign: Font.Design { .rounded }
    var percentScale: CGFloat { 1 }
}

/// Стиль со стёртым типом — чтобы выбирать его по настройке.
struct AnyOrbitGaugeStyle {
    let lineWidth: CGFloat
    let percentFontDesign: Font.Design
    let percentScale: CGFloat
    private let make: @MainActor (OrbitGaugeConfiguration) -> AnyView

    @MainActor
    init<S: OrbitGaugeStyle>(_ style: S) {
        lineWidth = style.lineWidth
        percentFontDesign = style.percentFontDesign
        percentScale = style.percentScale
        make = { AnyView(style.makeBody(configuration: $0)) }
    }

    @MainActor
    func makeBody(configuration: OrbitGaugeConfiguration) -> AnyView {
        make(configuration)
    }
}

extension GaugeStyleKind {
    /// Реестр стилей. «Неон» и «Сегменты» — 2.5; до тех пор они показываются «Ореолом»
    /// (заглушка в «Заглушках и долгах»).
    @MainActor
    var style: AnyOrbitGaugeStyle {
        switch self {
        case .halo: AnyOrbitGaugeStyle(HaloGaugeStyle())
        case .glass: AnyOrbitGaugeStyle(GlassGaugeStyle())
        case .ticks: AnyOrbitGaugeStyle(TicksGaugeStyle())
        case .neon, .segments: AnyOrbitGaugeStyle(HaloGaugeStyle())
        }
    }

    /// Ключ названия стиля в String Catalog (DEBUG-переключатель; настройки — 6.3).
    var titleKey: String { "gaugeStyle.\(rawValue)" }
}
