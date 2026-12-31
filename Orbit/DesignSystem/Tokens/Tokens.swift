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
    /// Толщина дуги-заглушки до подэтапа 2.3 (совпадает со стилем «Ореол»).
    static let gaugePlaceholderLineWidth: CGFloat = 22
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

/// Цвета огонька стрика (§9). Уровни целиком — подэтап 4.6; пока базовый оранжевый
/// (1–9 дней): снизу светлее, сверху темнее.
enum FlameTokens {
    static let base: [HexColor] = ["#FFD60A", "#FF9F0A", "#FF6A00"]
    static let core: [HexColor] = ["#FFF6D5", "#FFD60A"]
    static let glowOpacity: Double = 0.45
}
