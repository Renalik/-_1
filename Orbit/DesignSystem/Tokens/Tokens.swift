import SwiftUI

/// Отступы и размеры (§2.1). Во вью — только эти токены, без «магических чисел».
enum Spacing {
    /// Отступ от краёв экрана.
    static let screenEdge: CGFloat = 16
    /// Между блоками.
    static let blockGap: CGFloat = 12
    /// Внутренний отступ карточки.
    static let cardPadding: CGFloat = 16
    static let xxs: CGFloat = 2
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
    /// Неактивные кнопки (стрелка «вперёд» на текущем периоде).
    static let disabled: Double = 0.3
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

    // «Неон» (стиль 4)
    /// Внешняя дуга (процент) и внутренняя (доля суток), между ними зазор.
    static let neonLineWidth: CGFloat = 6
    static let neonInnerLineWidth: CGFloat = 2
    static let neonInnerGap: CGFloat = 6
    /// Внутренняя дуга приглушена: доля от яркости внешней.
    static let neonInnerOpacity: Double = 0.45
    /// Bloom: три размытые копии заполнения (радиус и прозрачность каждой).
    static let neonBloomRadii: [CGFloat] = [4, 10, 22]
    static let neonBloomOpacities: [Double] = [0.9, 0.6, 0.4]
    /// В режиме энергосбережения — без самого широкого слоя bloom.
    static let neonBloomLayersLowPower = 2
    /// Светящаяся «нить» по центру заполнения: толщина и подмес белого.
    static let neonCoreWidth: CGFloat = 2
    static let neonCoreWhiten: Double = 0.55
    /// На светлых темах вместо bloom — мягкая тень цвета заполнения.
    static let neonShadowRadius: CGFloat = 4
    static let neonShadowY: CGFloat = 2
    static let neonShadowOpacity: Double = 0.35
    /// Комета на голове: яркая точка и затухающий хвост.
    static let neonCometDot: CGFloat = 9
    static let neonCometGlowRadius: CGFloat = 8
    static let neonCometTailDegrees: Double = GaugeNeonLayout.tailDegrees
    /// Хвост чуть толще дуги, чтобы читался поверх bloom.
    static let neonCometTailWidth: CGFloat = 6

    // «Сегменты» (стиль 5)
    /// Толщина капсул.
    static let segmentsLineWidth: CGFloat = 18
    /// Зазор между капсулами, градусы дуги.
    static let segmentsGapDegrees: Double = GaugeSegmentLayout.gapDegrees
    /// Больше 12 задач — 12 сегментов с группами задач; у текущей задачи — 12 сегментов по времени.
    static let segmentsMaxCount = GaugeSegmentLayout.maxCount
    static let segmentsTimeCount = GaugeSegmentLayout.timeCount
    /// Штриховка пропущенного: шаг, толщина, прозрачность `textPrimary`.
    static let segmentsHatchSpacing: CGFloat = 5
    static let segmentsHatchWidth: CGFloat = 1.5
    static let segmentsHatchOpacity: Double = 0.35
    /// Shimmer на текущем: период пробега, ширина блика (доля капсулы), яркость.
    static let segmentsShimmerPeriod: Double = 1.8
    static let segmentsShimmerWidth: Double = 0.45
    static let segmentsShimmerOpacity: Double = 0.5
    /// Свечение заполненных капсул на тёмной / светлой теме.
    static let segmentsGlowBlur: CGFloat = 8
    static let segmentsGlowOpacityDark: Double = 0.5
    static let segmentsGlowOpacityLight: Double = 0.2
    /// Поле вокруг капсул под свечение.
    static let segmentsCanvasMargin: CGFloat = 20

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

/// Список задач дня на главной (§4.5).
enum TaskListTokens {
    /// Диаметр чекбокса.
    static let checkbox: CGFloat = 26
    /// Толщина обводки пустого чекбокса.
    static let checkboxStroke: CGFloat = 2
    /// Толщина галочки.
    static let checkmarkStroke: CGFloat = 2.5
    /// Галочка рисуется за это время.
    static let checkmarkDuration: Double = 0.25
    /// Сколько отмеченная строка стоит на месте, прежде чем уехать вниз.
    static let settleDelay: Double = 0.4
    /// Отступы внутри строки.
    static let rowPaddingV: CGFloat = 12
    static let rowPaddingH: CGFloat = 14
    /// Промежуток между строками.
    static let rowGap: CGFloat = 8
    /// Иконка категории и значок фокуса.
    static let icon: CGFloat = 15
    /// Приглушение выполненных / отменённых / пропущенных строк.
    static let settledOpacity: Double = 0.55
    /// Заливка «пирога» частичного выполнения.
    static let pieOpacity: Double = 0.85
    /// Штриховая обводка чекбокса «не выполнено».
    static let missedDash: [CGFloat] = [3, 3]
}

extension TaskListTokens {
    /// Свайп: с какого сдвига срабатывает действие.
    static let swipeThreshold: CGFloat = 88
    /// Свайп не начинается раньше (чтобы не мешать прокрутке и тапам).
    static let swipeMinDistance: CGFloat = 18
    /// Насколько медленнее едет карточка за порогом.
    static let swipeResistance: CGFloat = 0.3
}

/// Лист «Новая задача» (§5.4).
enum NewTaskTokens {
    /// Шаг начала по умолчанию: ближайшие 15 минут после «сейчас».
    static let startStep = 15
    /// Длительность новой задачи по умолчанию, минуты.
    static let defaultDuration = 60
    /// Короче задача быть не может, минуты.
    static let minDuration = 5
    /// Начало задачи на будущий день из календаря: 09:00.
    static let futureDayStartMinute = 9 * 60
    /// Шаг колёсика времени, минуты.
    static let pickerStep = 5
    /// Кружок цвета категории в выборе.
    static let categoryDot: CGFloat = 10
}

/// Новая категория (§5.3).
enum CategoryPickerTokens {
    /// Ячейка иконки в сетке.
    static let iconCell: CGFloat = 44
    /// Иконка внутри ячейки.
    static let iconGlyph: CGFloat = 20
    /// Кружок цвета палитры.
    static let swatch: CGFloat = 32
    /// Кольцо выбранного цвета / иконки.
    static let selectionRing: CGFloat = 2.5
    /// Подложка невыбранной иконки.
    static let iconFillOpacity: Double = 0.12
    /// Подложка выбранной иконки.
    static let iconSelectedOpacity: Double = 0.28
    /// Превью категории наверху листа.
    static let preview: CGFloat = 64
}

/// Пересечения и свободные окна (§5.5).
enum TaskConflictTokens {
    /// Сетка начала свободного окна, минуты.
    static let slotStep = 5
    /// Сколько окон алгоритм рассматривает для «Спросить ИИ».
    static let advisorCandidates = 6
    /// Сколько окон показывает «Спросить ИИ».
    static let advisorMaxSlots = 3
    /// «Хорошее» время по истории: процент выполнения от этого значения.
    static let goodHistoryPercent = 70
    /// Задачи истории в пределах ±радиуса от начала окна, минуты.
    static let historyRadius = 60
    /// Меньше задач в истории — объяснение «обычно N %» не показывается.
    static let historyMinSamples = 3
    /// Сколько дней истории берётся для «Спросить ИИ».
    static let historyDays = 28
}

/// Тепловая карта на главной (§4.6).
enum HeatmapTokens {
    /// Сколько дней показывать.
    static let days = 60
    /// Промежуток между клетками.
    static let cellGap: CGFloat = 4
    /// Клетка не больше этого размера (на широких экранах карта не растягивается).
    static let maxCell: CGFloat = 22
    /// Скругление клетки «скруглённый квадрат» — доля стороны.
    static let roundedRatio: CGFloat = 0.28
    /// Обводка клетки «сегодня».
    static let todayStroke: CGFloat = 1.5
    /// Легенда: кружок уровня.
    static let legendCell: CGFloat = 10
}

/// Календарь (§5, §5.1).
enum ScheduleTokens {
    // Шкала
    /// Высота часа по умолчанию (§5.1: 1 ч = 64 pt).
    static let hourHeight: CGFloat = 64
    /// Пределы масштаба щипком (§5.1: 40–120 pt).
    static let hourHeightRange: ClosedRange<CGFloat> = 40...120
    /// Колонка подписей часов слева.
    static let gutterWidth: CGFloat = 52
    /// Отступ шкалы сверху и снизу, чтобы подписи 00:00 и 24:00 не обрезались.
    static let timelineInset: CGFloat = 12
    /// Доля высоты окна над точкой автоскролла («сейчас» — в верхней четверти).
    static let autoscrollAnchor: CGFloat = 0.25
    /// Куда прокручивать день без задач, минута от полуночи (08:00).
    static let defaultScrollMinute = 8 * 60
    /// Линия «сейчас»: цвет (системный красный), толщина, точка на левом краю.
    static let nowLine = HexColor(red: 1, green: 0.231, blue: 0.188)
    static let nowLineWidth: CGFloat = 1.5
    static let nowDot: CGFloat = 8
    /// Разделители часов поверх `textPrimary`.
    static let hourLineOpacity: Double = 0.08

    // Блок задачи
    /// Заливка цветом категории (§5.1: 25 %).
    static let blockFillOpacity: Double = 0.25
    /// Полоса слева (§5.1: 4 pt).
    static let blockStripe: CGFloat = 4
    static let blockCornerRadius: CGFloat = 8
    /// Короче на шкале блок не рисуется — иначе не влезет строка текста.
    static let blockMinHeight: CGFloat = 22
    /// С этой высоты время переносится на вторую строку.
    static let blockTwoLineHeight: CGFloat = 40
    /// Зазор между соседними колонками и справа от шкалы.
    static let blockGap: CGFloat = 2
    /// Прозрачность отменённой задачи.
    static let cancelledOpacity: Double = 0.45
    /// Сколько задач «весь день» видно без «Ещё».
    static let allDayVisibleLimit = 3

    // Полоса недели и месяц
    /// Кружок числа дня.
    static let dayCircle: CGFloat = 34
    /// Точки-индикаторы под числом.
    static let dot: CGFloat = 5
    static let dotLimit = 3
    /// Высота полосы недели (подпись дня + кружок + точки).
    static let weekStripHeight: CGFloat = 70
    /// Сколько недель листается в каждую сторону от текущей (≈ 5 лет).
    static let weekPagingSpan = 260

    /// Плавающая кнопка «+».
    static let addButton: CGFloat = 56
    /// Запас снизу под плавающую кнопку.
    static let addButtonClearance: CGFloat = 72

    // Жесты на шкале (3.2)
    /// Привязка времени при переносе, растяжении и протяжке, минуты (§5.1).
    static let snapStep = 5
    /// Сколько держать палец, чтобы начался жест. Раньше палец уходит в прокрутку.
    static let pressDuration: TimeInterval = 0.35
    /// Насколько палец может сдвинуться, пока жест ещё не начался, pt.
    static let pressAllowableMovement: CGFloat = 10
    /// Нижняя зона блока, за которую меняется длительность, pt.
    static let resizeHandleZone: CGFloat = 14
    /// Ручка растяжения внизу блока.
    static let resizeGrip = CGSize(width: 18, height: 3)
    /// Зона у верхнего и нижнего края, где шкала едет сама, pt.
    static let edgeScrollZone: CGFloat = 56
    /// Скорость автопрокрутки у самого края, pt/с.
    static let edgeScrollMaxSpeed: CGFloat = 900
    /// Поднятый блок: масштаб, тень, прозрачность оставленного на месте.
    static let liftScale: CGFloat = 1.03
    static let liftShadowRadius: CGFloat = 10
    static let liftGhostOpacity: Double = 0.3
    /// Рамка окна новой задачи при протяжке.
    static let createStrokeDash: [CGFloat] = [5, 4]
    /// Шаг сдвига блока из VoiceOver, минуты.
    static let accessibilityShift = 15
}

/// «Моя неделя» и задачи шаблона (3.3).
enum TemplateTokens {
    /// Высота кнопки дня недели в листе шаблона и в «Моей неделе», pt.
    static let weekdayChip: CGFloat = 36
    /// Точек категорий под днём недели в «Моей неделе».
    static let weekdayDots = 3
    /// Диаметр точки категории, pt.
    static let weekdayDot: CGFloat = 5
}


// MARK: - Статистика: кольца (§6.2)

/// Тройные кольца экрана «Статистика»: размеры, зазоры, подсветка выбранной метрики.
enum StatsRingTokens {
    /// Внешний диаметр блока колец, pt.
    static let diameter: CGFloat = 196
    /// Толщина кольца в покое, pt.
    static let lineWidth: CGFloat = 22
    /// Зазор между кольцами, pt.
    static let gap: CGFloat = 4
    /// Во сколько раз толще выбранное кольцо (+30%).
    static let selectedScale: CGFloat = 1.3
    /// Непрозрачность невыбранных колец.
    static let dimmedOpacity: Double = 0.3
    /// Насколько ярче выбранное кольцо (модификатор brightness).
    static let selectedBrightness: Double = 0.06
    /// Непрозрачность дорожки под кольцом (цвет кольца, приглушённый).
    static let trackOpacity: Double = 0.18
    /// Тень на конце второго круга: радиус и доля толщины для смещения.
    static let headShadowRadius: CGFloat = 3
    static let headShadowOffset: CGFloat = 0.18
    static let headShadowOpacity: Double = 0.35
    /// Предупреждающий цвет второго круга телефона сверх лимита (красно-оранжевый).
    static let phoneOverflow: [HexColor] = ["#FF3B30", "#FF7A1A"]
    /// Кружок-маркер метрики в легенде, pt.
    static let legendDot: CGFloat = 10
    /// Непрозрачность строк легенды невыбранных метрик.
    static let legendDimmedOpacity: Double = 0.6
    /// Ширина легенды справа от колец, ниже которой легенда уходит под кольца, pt.
    static let legendMinWidth: CGFloat = 130
}
