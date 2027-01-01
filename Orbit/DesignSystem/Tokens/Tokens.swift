import SwiftUI

/// Отступы и размеры (§2.1). Во вью — только эти токены, без «магических чисел».
enum Spacing {
    /// Отступ от краёв экрана.
    static let screenEdge: CGFloat = 16
    /// Между блоками.
    static let blockGap: CGFloat = 12
    /// Внутренний отступ карточки.
    static let cardPadding: CGFloat = 16
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}

enum Sizes {
    /// Высота парных блоков на главной (§4.3).
    static let pairedBlockHeight: CGFloat = 96
    static let iconButton: CGFloat = 44
    static let segmentHeight: CGFloat = 40
    /// Превью темы в галерее.
    static let themePreview = CGSize(width: 104, height: 140)
    /// Высота барабана (часы / минуты).
    static let wheelPickerHeight: CGFloat = 150
    /// Огонёк на экране порога стрика (онбординг).
    static let onboardingFlame = CGSize(width: 96, height: 128)
    /// Точки-индикатор страниц.
    static let pageDot: CGFloat = 8
    static let pageDotActiveWidth: CGFloat = 24
    /// Значок-монограмма провайдера в списке.
    static let providerBadge: CGFloat = 36
    /// Крупная цифра (порог стрика).
    static let heroNumber: CGFloat = 56

    // Главная (§4)
    /// Ширина прогресс-бара 270° от ширины экрана (§4.2).
    static let gaugeWidthFraction: CGFloat = 0.72
    /// Крупные проценты в центре прогресс-бара (§4.2, ~56 pt).
    static let gaugePercent: CGFloat = 56
    /// Огонёк стрика в шапке главной.
    static let headerFlame = CGSize(width: 16, height: 22)
    /// Пульсирующая точка в капсуле фокуса.
    static let focusDot: CGFloat = 8
    /// Микро-полоска прогресса в блоке «Статистика» и в карточке экранного времени.
    static let microBarHeight: CGFloat = 6
    /// Мини-полоска лимита в карточке экранного времени.
    static let limitBarWidth: CGFloat = 96
}

/// Анимации (§2.1).
enum Motion {
    /// `spring(response: 0.4, dampingFraction: 0.8)` — по умолчанию везде.
    static let spring = Animation.spring(response: 0.4, dampingFraction: 0.8)
    /// Для переключателей метрик (§6.3).
    static let metricSpring = Animation.spring(response: 0.45, dampingFraction: 0.8)

    /// Дуга прогресс-бара при смене задачи / режима (§4.2).
    static let gaugeChange = Animation.spring(response: 0.7, dampingFraction: 0.82)
    /// Дуга прогресс-бара при обновлении по времени (маленький шаг, без «пружинки»).
    static let gaugeTick = Animation.easeOut(duration: 0.6)
    /// «Стекло»: жидкость «доливается» с пружиной — лёгкий перелив и возврат (§10.1-2).
    static let gaugePour = Animation.spring(response: 0.55, dampingFraction: 0.62)

    /// Полупериод пульса точки «фокус идёт».
    static let focusPulseDuration: Double = 0.8

    /// С учётом «Уменьшения движения»: вместо пружины — короткий fade.
    static func standard(reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeInOut(duration: 0.15) : spring
    }
}

/// Непрозрачности, которые используются поверх цветов темы.
enum Opacity {
    static let selectionFill: Double = 0.12
    static let hairline: Double = 0.08
    static let pressedScale: CGFloat = 0.97
    static let blockOverrideTint: Double = 0.35
    /// Подложка полей ввода внутри карточек.
    static let fieldFill: Double = 0.06
    /// Неактивные точки индикатора страниц.
    static let inactiveDot: Double = 0.25
    /// Трек полосок и дуг поверх `textPrimary` (§10.1: трек 8 %).
    static let track: Double = 0.08
    /// Минимальная яркость пульсирующей точки фокуса.
    static let pulseDim: Double = 0.35
}

/// Прогресс-бар 270° (§10.1). Значения — из ТЗ, во вью только через эти токены.
enum GaugeTokens {
    // «Ореол» (стиль 1)
    /// Толщина дуги.
    static let haloLineWidth: CGFloat = 22
    /// Свечение под заполнением: blur и прозрачность на тёмной / светлой теме.
    static let haloGlowBlur: CGFloat = 18
    static let haloGlowOpacityDark: Double = 0.6
    static let haloGlowOpacityLight: Double = 0.35
    /// Отражение под всей дугой.
    static let haloReflectionBlur: CGFloat = 40
    static let haloReflectionOpacity: Double = 0.15
    /// Отражение — сжатая по высоте перевёрнутая копия дуги.
    static let haloReflectionScaleY: CGFloat = 0.35
    /// Голова дуги: белая точка, мягкий пульс 1 → 1.25 за 1.6 с (туда и обратно).
    static let headDot: CGFloat = 10
    static let headPulseScale: CGFloat = 1.25
    static let headPulsePeriod: Double = 1.6
    static let headGlowRadius: CGFloat = 6
    static let headGlowOpacity: Double = 0.8
    static let headColor: HexColor = .white

    // «Стекло» (стиль 2)
    /// Трубка из Liquid Glass.
    static let glassLineWidth: CGFloat = 28
    /// Зазор между стенкой трубки и «жидкостью» с каждой стороны (жидкость 28 − 2 × 4 = 20 pt).
    static let glassLiquidInset: CGFloat = 4
    /// Волна на голове жидкости: амплитуда, полный пробег, точек на синусоиде.
    static let glassWaveAmplitude: CGFloat = 2
    static let glassWavePeriod: Double = 1.4
    static let glassWaveSamples = 20
    /// Блик сверху трубки: тонкая линия у внешнего края, сверху ярче, к низу исчезает.
    static let glassHighlightWidth: CGFloat = 1.5
    static let glassHighlightInset: CGFloat = 3
    static let glassHighlightOpacity: Double = 0.6
    /// До какой доли высоты квадрата блик доходит (дальше прозрачный).
    static let glassHighlightFade: Double = 0.6
    /// Глянец на жидкости: тонкая светлая линия ближе к внешнему краю.
    static let glassSheenWidth: CGFloat = 2
    static let glassSheenOpacity: Double = 0.3
    /// Цвет блика, глянца и пузырька.
    static let glassLightColor: HexColor = .white
    /// Пузырёк при доливе.
    static let glassBubbleSize: CGFloat = 5
    static let glassBubbleLineWidth: CGFloat = 1
    static let glassBubbleFillOpacity: Double = 0.25
    static let glassBubbleStrokeOpacity: Double = 0.85
    static let glassBubbleDuration: Double = 0.9
    /// Не чаще одного пузырька за это время.
    static let glassBubbleMinInterval: Double = 1.2
    /// Насколько позади головы рождается пузырёк и на сколько сдвигается вперёд, градусы.
    static let glassBubbleTrailDegrees: Double = 7
    static let glassBubbleDriftDegrees: Double = 2

    // «Деления» (стиль 3)
    /// Обычное деление: длина × толщина, скругление.
    static let tickLength: CGFloat = 14
    static let tickWidth: CGFloat = 3
    /// Текущее деление длиннее и ярче.
    static let tickCurrentLength: CGFloat = 22
    /// Насколько текущее деление светлее (доля белого).
    static let tickCurrentBrighten: Double = 0.35
    /// Маркер каждые 25 % — толще.
    static let tickMarkerWidth: CGFloat = 5
    /// Незаполненные деления: `textPrimary` 12 %.
    static let tickUnlitOpacity: Double = 0.12
    /// Свечение горящих делений (тёмная / светлая тема) и текущего.
    static let tickGlowBlur: CGFloat = 6
    static let tickGlowOpacityDark: Double = 0.75
    static let tickGlowOpacityLight: Double = 0.4
    static let tickCurrentGlowBlur: CGFloat = 10
    static let tickCurrentGlowOpacity: Double = 0.9
    /// Загорание одного деления (задержка между делениями — `GaugeTickIgnition.standardStep`, 15 мс).
    static let tickIgniteFade: Double = 0.12
    /// Поле вокруг делений, чтобы свечение не обрезалось краем квадрата.
    static let tickCanvasMargin: CGFloat = 24
    /// Цифры в центре «очень крупно»: во столько раз больше обычных 56 pt.
    static let ticksPercentScale: CGFloat = 1.3

    // «Свободный день»: пустая дуга с мягким свечением
    static let freeGlowOpacityRange: ClosedRange<Double> = 0.14...0.3
    static let freeGlowBreathPeriod: Double = 4

    // Вспышка «100 % дня»
    static let burstParticleCount = 46
    static let burstDuration: Double = 1.4
    /// Разлёт частиц, pt.
    static let burstDistance: ClosedRange<CGFloat> = 40...130
    static let burstParticleSize: ClosedRange<CGFloat> = 3...7
    /// Белая вспышка в точке головы.
    static let burstFlashSize: CGFloat = 64
}

/// Цвета огонька стрика (§9). Уровни целиком — подэтап 4.6; пока базовый оранжевый
/// (1–9 дней): снизу светлее, сверху темнее.
enum FlameTokens {
    static let base: [HexColor] = ["#FFD60A", "#FF9F0A", "#FF6A00"]
    static let core: [HexColor] = ["#FFF6D5", "#FFD60A"]
    static let glowOpacity: Double = 0.45
}
