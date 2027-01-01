# Orbit — прогресс по подэтапам

> Связь между сессиями. Читать в начале каждого подэтапа, обновлять в конце (см. CLAUDE.md §15).
> Пути — от корня репозитория. Подробный отчёт этапа 1: `docs/STAGE1_REPORT.md`.

---

## Готово

- **1** — каркас: project.yml (XcodeGen, 4 таргета + тесты), модели SwiftData §3, контейнер в App Group, чистые сервисы
  (процент дня, шаблон → задачи, missed, стрик), дизайн-система (Theme, 20 тем, ThemeManager, токены, компоненты),
  локализация ru + en, нативный TabView с 5 вкладками. 41 тест Swift Testing.
- **1.5** — git, `docs/PROGRESS.md`, CLAUDE.md §15 «Порядок работы по подэтапам». Код этапа 1 не менялся.
- **2.1** — онбординг §13: 5 экранов на анимированном mesh-градиенте, точки, «Назад»/«Пропустить», имя → тема (живое перекрашивание) →
  ИИ (25 провайдеров, поиск, ключ в Keychain, проверка-заглушка) → порог стрика с огоньком → цели (барабаны) и разрешения → конфетти.
  Показ только при первом запуске. Каталог провайдеров §7.2, `KeychainAPIKeyStore`, сервисы разрешений за протоколом. +19 тестов.
  **Сборка в Xcode не запускалась** (сессия без macOS): чистые типы проверены компилятором Swift 6.1 на Linux, тесты логики прошли.
- **2.2** — верх главной §4.1–4.4: шапка (дата, приветствие по времени суток, кнопка фокуса → капсула `0:42:13` с точкой, огонёк с числом),
  место под Gauge (заглушка до 2.3), «Статистика» + «Новая задача», экранное время с барабаном 0–23:59. DEBUG-экран: данные за 90 дней,
  очистка, сдвиг «сейчас». Заглушка сервиса фокуса за протоколом. +23 теста. **Сборка в Xcode снова не запускалась** (Linux, Swift 6.1: чистые типы и тесты — 51 зелёный).
- **2.3** — прогресс-бар 270° §4.2: чистое состояние (текущая / следующая / итог дня / свободный день), геометрия, протокол `OrbitGaugeStyle` + реестр,
  стиль «Ореол» по §10.1, подписи и VoiceOver, spring/numericText, вспышка «100 %» + хаптика + звук через заглушку `SoundPlaying`. +17 тестов.
  **Сборка в Xcode не запускалась** (Linux, Swift 6.1.2: чистые типы и 65 тестов логики зелёные; SwiftUI-код не компилировался).
- **2.4** — стили «Стекло» (трубка 28 pt из Liquid Glass + блик, жидкость `ringTasks` с бегущей волной 2 pt, долив пружиной с пузырьком)
  и «Деления» (54 деления на `Canvas`, маркеры 25 %, текущее 22 pt, свечение, зажигание по одному через 15 мс, SF Mono ×1.3).
  DEBUG-переключатель стиля + проверочная дуга (±10 %, «0 → 72 %»). +14 тестов.
  **Сборка в Xcode не запускалась** (Linux, Swift 6.1.2: чистые типы и 79 тестов логики зелёные; SwiftUI-код не компилировался).
- **2.5** — стили «Неон» (внешняя дуга 6 pt с bloom blur 4/10/22 и «нитью», внутренняя 2 pt — доля суток, комета с хвостом 30°,
  на светлых темах тень вместо bloom) и «Сегменты» (капсулы на `Canvas` с зазором 4°, цвет категории, частичная заливка, штриховка пропущенных,
  12 капсул по времени текущей задачи с плавной заливкой и shimmer, > 12 задач — 12 групп). Реестр без заглушек, DEBUG-переключатель на все 5 стилей. +16 тестов.
  **Сборка в Xcode не запускалась, тесты в этой сессии не запускались** (нет компилятора Swift в среде): чистые типы и тесты написаны, но не проверены компилятором.

- **2.6** — задачи дня на главной (§4.5): карточка после экранного времени, «Весь день» отдельно сверху, остальные по времени; чекбокс (тап — «Выполнено» / «Сбросить»,
  частичный — сектор на процент), свайп вправо — «Выполнено», влево — «Не выполнено», контекстное меню (Выполнено / Частично… / Не выполнено / Сбросить), лист «Частично» (слайдер 5–95 шаг 5),
  лист деталей по тапу. Отмеченная задача 0.4 с стоит на месте, потом пружиной уезжает вниз. Прогресс-бар, «Статистика» и стрик в шапке пересчитываются сразу
  (стрик «с учётом сегодня»: дотянул до порога — +1, хаптика `success` + звук `streakUp`). Полночь: `DayMaintenance` догоняет стрик за прошедшие дни и пишет `StreakStateRecord`. +13 тестов.
  **Сборка в Xcode не запускалась, тесты не запускались** (нет компилятора Swift в среде).
- **2.7** — «Новая задача» и тепловая карта (§5.2–5.5, §4.6). Лист «Новая задача»: название, категория (+ «Новая категория…»: название, цвет из палитры или свой,
  иконка из сетки с поиском), дата, начало / конец (по умолчанию ближайшие 15 минут, час), «Весь день», «Связать с фокусом», «Напоминания». При сохранении — проверка пересечений:
  лист «Пересечение» (перенести новую / существующую в ближайшее окно той же длины, отменить существующую, «Спросить ИИ» — пока алгоритм, 1–3 окна с учётом истории, оставить, не создавать).
  Тепловая карта 60 дней на главной: недели — столбцы, понедельник сверху, цвета уровней темы, без чисел, сегодня обведено, форма клетки из настроек, «Вся история» — заглушка. +14 тестов.
  **Сборка в Xcode не запускалась, тесты не запускались** (нет компилятора Swift в среде).
- **3.1** — календарь на вкладке «Расписание» (§5, §5.1): стеклянный сегмент «Календарь | Моя неделя» (вторая — заглушка до 3.3); полоса недели Пн–Вс с числами
  и до 3 точек цветов категорий, свайп листает недели (±260 недель), кнопка раскрывает сетку месяца с листанием, «Сегодня»; шкала 00:00–24:00 (64 pt в часе, pinch 40–120 pt),
  автоскролл к «сейчас» (другой день — к первой задаче или к 08:00), красная линия «сейчас»; блоки задач (заливка 25 %, полоса 4 pt, иконка, название, время, значок повтора,
  пересечения — колонками, отменённые приглушены, выполненные зачёркнуты); «весь день» — списком над шкалой (3 + «Ещё N»); плавающая стеклянная «+» → «Новая задача» на выбранный день. +17 тестов.
  **Сборка в Xcode не запускалась, тесты не запускались** (нет компилятора Swift в среде).
- **3.2** — создание и правка на шкале календаря (§5.1): долгое нажатие (0,35 с) по пустому месту и протяжка рисуют окно новой задачи,
  на отпускании — лист «Новая задача» с этим временем (без протяжки — час от точки касания; в прошлых днях не создаётся); долгое нажатие на блок — перенос
  целиком, за нижний край (14 pt) — длительность (не короче 5 минут). Привязка к 5 минутам, щелчок хаптики на каждом шаге (учитывает `AppSettings.hapticsOn`),
  поднятый блок с тенью и призраком на старом месте, подпись нового времени; у краёв шкала едет сама (зона 56 pt, до 900 pt/с). После отпускания задача
  сохраняется и проверяется на пересечения тем же листом «Пересечение» из 2.7 в режиме правки («Перенести эту», «Вернуть как было»). VoiceOver: действия
  «раньше / позже / длиннее / короче на 15 минут». Заодно исправлен якорь pinch из 3.1 (жест перенесён на содержимое шкалы). +17 тестов.
  **Сборка в Xcode не запускалась, тесты не запускались** (нет компилятора Swift в среде).
- **3.3** — шаблон недели и экземпляры (§5.1, §5.2, §3): «Моя неделя» вместо заглушки — дни Пн–Вс с точками категорий и та же шкала
  без дат и линии «сейчас»; долгое нажатие и протяжка создают задачу шаблона, перенос и растяжение блока меняют время шаблона, тап и «+» —
  лист шаблона (все поля §5.2, мультивыбор дней, «Будни» / «Каждый день», включена / выключена, удаление). Правка шаблона меняет только
  будущие незавершённые экземпляры, правки отдельных дней сохраняются. В календаре тап по экземпляру шаблона — лист «изменить только этот
  день / пропустить / отменить / вернуть» (`TemplateOverride`, новый вариант `.cancel`), перенос и отмена экземпляра тоже пишутся
  в переопределение. Ленивая генерация для показанных дней календаря и на 14 дней вперёд при сохранении шаблона. +13 тестов.
  **Сборка в Xcode не запускалась, тесты не запускались** (нет компилятора Swift в среде).
- **3.4** — лист «Пересечение» (§5.5) доведён до 5 вариантов: заголовок «Пересечение с «X» 14:00–15:00», переставить новую, переставить
  существующую, «Отменить одну» с выбором какую, «Спросить ИИ» (локально 1–3 свободных окна нужной длины с объяснением: «обычно в это
  время ты выполняешь N %», «ближайшее», «на N минут раньше / позже»; тап по окну применяет; источник за протоколом `ConflictSlotAdvisor`
  для 5.9), «Оставить как есть». Лист подключён везде, где задачи сохраняются: новая задача, перенос на шкале, правка дня экземпляра,
  лист шаблона и перенос в «Моей неделе» (шаблоны сверяются по общим дням недели). Хвост вчерашней задачи через полночь теперь
  занимает начало дня, но двигать его из листа нельзя. +11 тестов.
  **Сборка в Xcode не запускалась, тесты не запускались** (нет компилятора Swift в среде).
- **3.5** (категории, §5.3): лист категории теперь и создаёт, и правит (название, иконка, цвет), в режиме правки есть «Удалить
  категорию». Новый экран «Категории» (сейчас вход из «Настроек»): порядок перетаскиванием, правка по тапу, удаление свайпом.
  Удаление никогда не удаляет задачи: пустая категория просто удаляется, а для категории с задачами диалог показывает, сколько
  задач и задач недели она держит, и предлагает «Перенести задачи в «X»» или «Удалить, задачи без категории». Стартовые 5
  категорий удаляются как обычные. Порядок списка = порядок в меню листа задачи и шаблона. Сверка расписания с §5 по пунктам:
  расхождений не найдено (таблица в «Принятых решениях»). +9 тестов.
  **Сборка в Xcode не запускалась, тесты не запускались** (нет компилятора Swift в среде).
- **4.1** (расчёты статистики, §6, без интерфейса): периоды день / неделя Пн–Вс / месяц с навигацией назад-вперёд;
  тройные кольца (выполнение, телефон, фокус) с целями и вторым кругом при превышении; данные диаграмм по трём
  метрикам (день: 8 окон по 3 часа, неделя: 7 дней, месяц: недели с неполными «3 дн.»); экранное время по окнам
  подгоняется к ручному итогу, без почасовых данных отдаётся одна сумма; категории (часы план/факт, процент) и
  подробности (по дням, проблемные дни недели и время дня); уровни тепловой карты по трём метрикам. Всё чистые
  функции над `StatsData`, модели переводятся в неё через `statsInput`. +13 тестов.
  **Сборка в Xcode не запускалась, тесты не запускались** (нет компилятора Swift в среде).
- **4.2** (верх статистики, кольца, переключатель метрики, §6.1–6.3): сегмент «День | Неделя | Месяц» на всю ширину,
  строка `‹ 29 декабря ›` / `‹ 21–27 дек ›` / `‹ 28 дек – 3 янв ›` / `‹ Декабрь 2026 ›` со стрелками и свайпом (вперёд не дальше
  текущего периода); тройные кольца как Activity: 360°, 22 pt, зазор 4 pt, скруглённые концы, угловой градиент по ходу,
  второй круг поверх с тенью на голове, у телефона сверх лимита второй круг красно-оранжевый; легенда (цвет, название,
  `62%`, `3 ч 12 / 4 ч`, `2 ч 30 / 3 ч`), тап по строке выбирает метрику; переключатель «Выполнение | Телефон | Фокус»:
  выбранное кольцо толще на 30 % и ярче, остальные 30 % непрозрачности, spring 0.45 с; VoiceOver-подписи колец;
  превью светлое, тёмное, пустое. +6 тестов.
  **Сборка в Xcode не запускалась, тесты не запускались** (нет компилятора Swift в среде).
---

## Карта кода

### Проект и приложение
- `project.yml` — XcodeGen: таргеты Orbit / OrbitWidgets / OrbitScreenTimeReport / OrbitScreenTimeMonitor / OrbitTests; префикс `ORBIT_BUNDLE_PREFIX`, App Group и Keychain group выводятся из него.
- `Orbit/App/OrbitApp.swift` — `@main OrbitApp`: создаёт контейнер, запускает `DataBootstrap` и `DayMaintenance`, кладёт `ThemeManager` и `LanguageManager` в окружение.
- `Orbit/App/RootView.swift` — `RootView`: онбординг или таббар по `AppSettings.onboardingCompleted`, тема под схему окна (во время онбординга — выбранная на экране 2), конфетти поверх, язык (`.id(language)`), свои темы, `DayMaintenance`, зеркалирование в `AppSettings`.

### Навигация
- `Orbit/Navigation/MainTabView.swift` — `MainTabView`: нативный `TabView` iOS 26, `Tab(value:)`, хаптика выбора.
- `Orbit/Navigation/AppTab.swift` — `AppTab`: 5 вкладок по порядку, `icon`, `titleKey`.
- `Orbit/Navigation/TabIcon.swift` — `TabIcon`: пары «контур / заливка» (`.symbol` / `.asset`), единственное место замены иконок таббара.

### Данные: модели (`Orbit/Data/Models/`)
- `Models.swift` — все `@Model` §3: `TaskCategory`, `TaskTemplate`, `TemplateOverride`, `TaskItem`, `FocusSession`, `ScreenTimeDay`, `StreakStateRecord`, `CustomThemeRecord` (лимит 10), `ChatThread`, `ChatMessage`, `AIProviderConfig`, `AISuggestion`, `AppSettings` (все настройки §11).
- `DomainEnums.swift` — `TaskStatus`, `TaskSourceKind`, `TemplateOverrideAction` (3.3: + `.cancel`), `ScreenTimeSource`, `ChatRole`, `AISuggestionStatus`, `PausedInterval`, `PartialPercent`.
- `StatsAdapters.swift` (4.1): `TaskItem.statsInput`, `ScreenTimeDay.statsInput`, `FocusSession.statsInput`, `AppSettings.statsGoals`: модели → входные данные статистики.
- `SettingsEnums.swift` — `AppearanceMode`, `AppLanguage`, `GaugeStyleKind`, `ChartStyleKind`, `HeatmapCellShape`, `SeasonalEffectKind`.

### Данные: хранение (`Orbit/Data/Persistence/`)
- `OrbitModelContainer.swift` — `OrbitModelContainer.make()` / `.memory()`: схема, база в App Group, фолбэк локально / в память.
- `DataBootstrap.swift` — `DataBootstrap`: синглтоны `settings(in:)`, `streak(in:)`, 5 стартовых категорий (один раз).
- `CategoryStore.swift` (3.5): `CategoryStore` создание, правка, порядок (`reorder`), сколько задач держит категория (`usage`), запрос и само удаление с судьбой задач (`deletionRequest`, `delete(_:fate:)`). `NewTaskStore.insertCategory` теперь зовёт его.
- `DayMaintenance.swift` — `DayMaintenance.run(in:)`: пометка `missed` + генерация экземпляров шаблона на 14 дней + (2.6) `evaluateStreak`: догоняющий подсчёт стрика за прошедшие дни в `StreakStateRecord`.

### Данные: чистые сервисы (`Orbit/Data/Services/`, без SwiftData, с тестами)
- `OrbitCalendar.swift` — `OrbitCalendar`: неделя с Пн, начало дня, минуты дня, `make(y,m,d,h,min)`.
- `DayProgressCalculator.swift` — `DayProgressCalculator` + `TaskScoreInput`, `DayOutcome`: процент дня, счётчики, уровень тепловой карты.
- `TemplateLogic.swift` — (3.3) `TemplateDraft` (черновик листа шаблона, проблемы, `spec`), `TemplateSync` (план пересборки экземпляров после правки шаблона: что обновить, что удалить), `TemplateOverrideFields` / `TemplateOverrideRule` / `TemplateOverrideChange` (что записать в переопределение дня), `TemplateInstanceAction` (доступные действия экземпляра), `WeekTemplateLayout` (задачи и точки дня недели, опорный день, начальный день).
- `TemplateTaskGenerator.swift` — `TemplateTaskGenerator` + `TemplateSpec`, `OverrideSpec`, `GeneratedTask`, `TemplateDayKey`: экземпляры шаблона с overrides, без дублей.
- `MissedTaskMarker.swift` — `MissedTaskMarker` + `MissedCheckInput`: какие задачи пометить `missed`, следующий запуск.
- `TimelineDragLogic.swift` — `TimelineSnap` (привязка к 5 мин), `TimelineDragKind`, `TimelineDrag` (перенос / длительность / окно новой задачи, даты, сдвиг для VoiceOver), `TimelineEdgeScroll` (скорость автопрокрутки у краёв), `TimelinePlacedBlock`, `TimelineHit` (куда попал палец).
- `Stats/` (4.1), расчёты статистики §6 без интерфейса:
  - `StatsPeriod.swift`: `StatsPeriodKind`, `StatsPeriod` (границы, дни, `previous`/`next`, `canGoForward`, `switched(to:)`, `elapsedDayCount`, `weekSlices`), `StatsWeekSlice`.
  - `StatsInputs.swift`: `StatsTask`, `StatsScreenDay`, `StatsFocusSession` (`minutes(from:to:now:)` без пауз), `StatsGoals`, `StatsData`, `StatsMetric`.
  - `StatsCalculator.swift`: `StatsRing` (`progress`, `isOverGoal`, `overflow`), `StatsRings`, `StatsCalculator` (`dayPercents`, `completionPercent`, `phoneMinutes`, `focusMinutes`, `rings`, `window(of:)`), `StatsChartLayout`.
  - `StatsChart.swift`: `StatsBar`, `StatsChart` (`goalLine`, `noHourlyData`, `totalMinutes`), `StatsChartBuilder` (`chart`, `hourlyPhone`, `distribute`).
  - `StatsCategories.swift`: `CategoryStatsRow`, `CategoryDetail`, `CategoryDayPoint`, `StatsScoreGroup`, `CategoryStatsBuilder` (`rows`, `detail`, `problems`).
  - `StatsHeatmap.swift`: `StatsHeatmap` (`levels`, `phoneLevel`, `focusLevel`); сетку рисует готовый `HeatmapGrid`.
  - `StatsText.swift` (4.2): `StatsPeriodText` (заголовок периода, год только у прошлых лет, сокращение месяца, порядок «число/месяц» по локали), `StatsValueText` (`compact`, строка легенды, VoiceOver, название метрики).
- `StreakEngine.swift` — `StreakEngine` + `StreakSnapshot`, `StreakRules` (порог 50–100), `StreakEvent`, `StreakError`: подсчёт дня, поломка, восстановители.

### Дизайн-система (`Orbit/DesignSystem/`)
- `Theme/Theme.swift` — `Theme` (все поля §2.3, мягкое декодирование), `ThemeBackground`, `SurfaceStyle`, `ThemeFont`, `CheckboxColors`, `BlockID`.
- `Theme/BuiltInThemes.swift` — `BuiltInThemes`: 10 светлых + 10 тёмных, `defaultLightID` / `defaultDarkID`.
- `Theme/HexColor.swift` — `HexColor`: hex ↔ цвет, квантование до 8 бит, смешивание.
- `Theme/Theme+SwiftUI.swift` — `HexColor.color`, `Theme.fontDesign`, `EnvironmentValues.theme` (`@Environment(\.theme)`).
- `Tokens/Tokens.swift` — `Spacing`, `Sizes`, `Motion` (spring, reduce motion), `Opacity`, `FlameTokens` (цвета огонька), `StatsRingTokens` (4.2: диаметр, толщина, зазор, +30 %, приглушение, тень головы, красно-оранжевый второй круг телефона, легенда); `Spacing.xxs`.
- `ThemeManager.swift` — `ThemeManager` (`@Observable`): режим, активные светлая/тёмная, свои темы, `theme(for:)`, зеркало в App Group.
- `Components/ThemedSurface.swift` — модификаторы `.themedSurface(_:block:interactive:)` и `.themedCardSurface(block:)`: стекло или заливка + `BlockID`-переопределения.
- `Components/GlassCard.swift` — `GlassCard`: карточка-блок; `CardPressStyle` для заливки.
- `Components/GlassButton.swift` — `GlassButton` (regular / prominent, `loc:`, `fillsWidth`, `size`), `GlassIconButton` (круглая).
- `Components/GlassSegmentedControl.swift` — `GlassSegmentedControl`: сегмент на всю ширину со скользящей пилюлей.
- `Components/ThemedBackground.swift` — `ThemedBackground` + `.orbitScreenBackground()`: solid / gradient / mesh.
- `Components/ThemePreviewCard.swift` — `ThemePreviewCard`: карточка-превью темы для галереи.
- `Components/AnimatedMeshBackground.swift` — `AnimatedMeshBackground`: «дышащий» `MeshGradient` из цветов темы, стоп при Reduce Motion и энергосбережении.
- `Components/DurationWheelPicker.swift` — `DurationWheelPicker` (барабан «часы | минуты», шаг минут, предел часов) и `DurationText.short` («2 ч 30 мин»).
- `Components/StreakFlameView.swift` — `StreakFlameView(intensity:isExtinguished:)` + `FlameShape`: простой мерцающий огонёк (полный — 4.6).
- `Components/ConfettiView.swift` — `ConfettiView` + `ConfettiParticle`: конфетти на `Canvas` в цветах темы.
- `Theme/MeshPalette.swift` — `MeshPalette.colors(for:)` (9 цветов из темы) и `points(time:amplitude:)` (анимация точек сетки).
- `Components/MicroProgressBar.swift` — `MicroProgressBar`: тонкая полоска (трек 8 % + градиент пары цветов темы).
- `Gauge/GaugeGeometry.swift` — `GaugeGeometry`: дуга 135°→405°, радиус, точка для доли, места подписей выреза и текста в центре.
- `Gauge/GaugePalette.swift` — `GaugePalette`: заполнение `ringTasks` / `blockOverrides[.homeGauge]`, трек `textPrimary` 8 %.
- `Gauge/OrbitGaugeStyle.swift` — протокол `OrbitGaugeStyle` (`lineWidth`, `percentFontDesign`, `percentScale`, `makeBody`), `OrbitGaugeConfiguration`, `AnyOrbitGaugeStyle`, реестр `GaugeStyleKind.style`, `GaugeStyleKind.titleKey` (`gaugeStyle.*`).
- `Gauge/HaloGaugeStyle.swift` — `HaloGaugeStyle` (§10.1-1) и общие части для 2.4–2.5: `GaugeArcShape`, `GaugeFilledArc` (градиент вдоль дуги, анимируемый), `GaugeHead` (белая точка с пульсом, едет по дуге), `GaugeFreeDayGlow`.
- `Gauge/GaugeView.swift` — `GaugeView`: стиль + подписи всех режимов, анимации, VoiceOver, вспышка; `GaugePreviewData` (DEBUG) — состояния для превью.
- `Gauge/GaugeBurstView.swift` — `GaugeBurstView` + `GaugeBurstParticle`: вспышка частиц из головы дуги на `Canvas`.
- `Gauge/GlassGaugeStyle.swift` — `GlassGaugeStyle` (§10.1-2): `GaugeTubeShape` (контур трубки для `glassEffect`), `GaugeGlassLiquid` (жидкость, анимируемая), `GaugeLiquidShape` (налитая часть с волной на голове); внутри — трубка, блик, пузырёк.
- `Gauge/TicksGaugeStyle.swift` — `TicksGaugeStyle` (§10.1-3): деления одним `Canvas` (`TicksFrame`), цвета на тему (`TicksPalette`), зажигание по таймлайну.
- `Gauge/GaugeTicks.swift` — чистые `GaugeTickLayout` (54 деления, углы, маркеры 25 %, сколько горит, текущее) и `GaugeTickIgnition` (по одному через 15 мс, яркость, смена цели на ходу).
- `Gauge/GaugeLiquid.swift` — чистые `GaugeLiquidWave` (сдвиг и фаза волны), `GaugeBubblePolicy` (когда пускать пузырёк), `GaugeBubbleMotion` (полёт пузырька).
- `Gauge/NeonGaugeStyle.swift` — `NeonGaugeStyle` (§10.1-4): внешняя дуга + bloom / тень, внутренняя дуга суток, «нить», комета; `NeonArc` (дуга в локальной рамке).
- `Gauge/GaugeNeon.swift` — чистый `GaugeNeonLayout`: радиусы двух колец, хвост кометы (30°, не заходит за 0), затухание хвоста.
- `Gauge/SegmentsGaugeStyle.swift` — `SegmentsGaugeStyle` (§10.1-5): капсулы одним `Canvas`, заполнения анимируются `GaugeFillVector`, штриховка, shimmer, «дыхание» свободного дня.
- `Gauge/GaugeSegments.swift` — чистые `GaugeSegmentSlot`, `GaugeSegmentLayout` (режимы, группы > 12, 12 по времени, углы капсул, торцы, заливка, блик) и `GaugeFillVector` (`VectorArithmetic` для заполнений).
- `Components/PlaceholderScreen.swift` — `PlaceholderScreen`: временный экран вкладки (удалить, когда вкладки наполнятся).

### Экраны (`Orbit/Features/`)
- `Home/HomeView.swift` — `HomeView` (таймлайн раз в минуту, часы `AppClock`, смена дня) и `HomeContent` (запросы дня, порядок блоков §4, листы); `HomePreviewData` (DEBUG) — база для превью.
- `Home/HomeHeader.swift` — `HomeHeader` (§4.1), `FocusHeaderButton` (круг `scope` ↔ капсула с временем, тап — стоп), `PulsingDot`, `StreakBadge`.
- `Home/HomeGauge.swift` — `HomeGauge`: прогресс-бар на главной (72 % ширины), свой `TimelineView` по `refreshInterval`, стиль из `AppSettings.gaugeStyle`, «100 % дня» (вспышка, хаптика, звук); `TaskItem.gaugeInput(category:)`.
- `Home/HomePairedBlocks.swift` — «Статистика» (мини-строка + микро-полоска → вкладка) и «Новая задача» (→ лист), равной высоты.
- `Home/Tasks/HomeTaskList.swift` — `HomeTaskList` (§4.5): карточка «Задачи», раздел «Весь день», счётчик «N из M», пустое состояние, задержка 0.4 с перед уездом вниз, хаптика и звуки отметки, листы «Частично» и деталей; `TaskRowPreviewData` (DEBUG).
- `Home/Tasks/TaskRow.swift` — `TaskRowModel`, `TaskRow` (чекбокс, время, иконка и цвет категории, значок фокуса, зачёркивание, свайпы, контекстное меню, VoiceOver-действия), `TaskSwipe` (порог, резинка).
- `Home/Tasks/TaskCheckbox.swift` — `TaskCheckbox` (пусто / галочка / сектор частичного / крестик пропущенной), `CheckmarkShape`, `PieSlice`.
- `Home/Tasks/TaskPartialSheet.swift` — лист «Частично»: слайдер 5–95 шаг 5, крупный процент, «Сохранить».
- `Home/Tasks/TaskDetailSheet.swift` — лист деталей задачи: время, категория, статус, действия; `TaskStatusText`.
- `Home/ScreenTimeCard.swift` — `ScreenTimeCard` (§4.4) и `ScreenTimeSheet` (барабан 0–23 / 0–59, «Сохранить», «Сбросить на авто»).
- `Home/NewTask/NewTaskSheet.swift` — лист «Новая задача» (§5.2): поля черновика, выбор категории, проверка пересечений при сохранении; `ConflictContext`.
- `Categories/CategoryEditorSheet.swift` (3.5, бывший `Home/NewTask/NewCategorySheet.swift`): лист категории (§5.3), создание и правка (`Entry`, `editing`), название (без дублей), палитра + свой цвет, сетка иконок с поиском, кнопка «Удалить категорию» при правке; `HexColor(swiftUIColor:)`.
- `Categories/CategoryListView.swift` (3.5): экран «Категории»: порядок перетаскиванием, правка по тапу, удаление свайпом, пустое состояние. Вход сейчас из «Настроек», в 6.1 переедет в группу «Категории».
- `Categories/CategoryDeletionDialog.swift` (3.5): `.categoryDeletionDialog(_:onDeleted:)`, подтверждение удаления с выбором судьбы задач.
- `Home/NewTask/TaskConflictSheet.swift` — лист «Пересечение» (§5.5): варианты переноса, «Спросить ИИ» через `ConflictSlotAdvisor`, «Оставить» / «Не создавать».
- `Home/HomeHeatmap.swift` — `HomeHeatmap` (§4.6, свой `@Query` на 60 дней), `HeatmapCellShapeView`.
- `Focus/FocusSessionService.swift` — протокол `FocusSessionService` (`active`, `start`, `stop`), заглушка `InMemoryFocusService`, `EnvironmentValues.focusService`.
- `Debug/DebugView.swift` (DEBUG) — отладочный экран: сгенерировать / очистить данные, сдвиг «сейчас» (на текущую задачу, перед следующей, вернуть), временный переключатель стиля прогресс-бара (пишет `AppSettings.gaugeStyle`) и проверочная дуга (±10 %, «0 → 72 %», «100 %»). Вход — Настройки → «Отладка».
- `Schedule/ScheduleView.swift` — вкладка «Расписание»: `ScheduleView` (NavigationStack, часы приложения), `ScheduleMode`, `ScheduleContent` (выбранный день, листание недель, масштаб шкалы), переключение на «Моя неделя» (`WeekTemplateView`, 3.3).
- `Schedule/ScheduleCalendarView.swift` — календарь: свой `@Query` задач видимой недели / месяца, шапка (месяц, «Сегодня», раскрыть месяц), полоса недели или сетка месяца, «весь день», шкала, плавающая «+»; (3.2) лист «Новая задача» с окном из протяжки, сохранение переноса и лист «Пересечение» в режиме правки.
- `Schedule/ScheduleWeekStrip.swift` — `ScheduleWeekStrip` (страницы-недели, `scrollPosition(id:)`) и `ScheduleDayCell` (день недели, число, выбранный / сегодня, точки).
- `Schedule/ScheduleMonthGrid.swift` — сетка месяца с листанием месяцев.
- `Schedule/ScheduleTimeline.swift` — шкала 00:00–24:00: часы, линия «сейчас», блоки колонками, pinch с сохранением точки под пальцами, автоскролл; (3.2) долгое нажатие: окно новой задачи, перенос, длительность, автопрокрутка у краёв, хаптика, действия VoiceOver.
- `Schedule/Template/WeekTemplateView.swift` — (3.3) «Моя неделя»: дни Пн–Вс с точками, шкала опорного дня (`showsNow: false`), создание / перенос / правка шаблона, «+».
- `Schedule/Template/TemplateSheet.swift` — (3.3) лист задачи шаблона: создание и правка, дни недели, время или «весь день», фокус, напоминания, включена, удаление.
- `Schedule/Template/TemplateInstanceSheet.swift` — (3.3) лист экземпляра шаблона в календаре: только этот день (название, время), пропустить, отменить, вернуть, «Изменить все дни».
- `Schedule/TimelinePressGesture.swift` — UIKit `UILongPressGestureRecognizer` для SwiftUI (`UIGestureRecognizerRepresentable`): долгое нажатие с протяжкой, не ломает прокрутку.
- `Schedule/ScheduleTaskBlock.swift` — блок задачи (заливка, полоса, иконка, название, время, повтор, статус).
- `Schedule/ScheduleAllDayList.swift` — задачи «весь день» над шкалой (3 + «Ещё N»).
- `Home/NewTask/ConflictContext.swift` — `ConflictContext` (3.2): что проверяем (`kind`: новая задача или правка с исходным окном), день, варианты, подписи кнопок для каждого случая.
- `Schedule/ScheduleDayModel.swift` — `ScheduleBlockModel` (+ `isMovable`), `ScheduleDay.make` (задачи дня → блоки: цвет и иконка категории, текст времени, отрезок на шкале).
- `Stats/StatsView.swift` (4.2): вкладка «Статистика»: период и метрика в `@State`, `TimelineView` раз в минуту, `StatsPeriodContent` с запросами SwiftData за период (сессии фокуса с запасом в день) → `StatsCalculator.rings`. Дальше сюда добавятся блоки 4.3–4.6.
- `Stats/StatsPeriodHeader.swift` (4.2): сегмент вида периода и строка `‹ период ›`, стрелки, свайп, хаптика.
- `Stats/StatsRingsCard.swift` (4.2): карточка колец: кольца + легенда (`ViewThatFits`: справа или под кольцами) + переключатель метрики.
- `Stats/StatsActivityRings.swift` (4.2): `StatsActivityRings`, `StatsRingPalette` (цвета из темы), `StatsRingView` (анимируемые прогресс, радиус, толщина; второй круг, тень головы).
- `Stats/StatsRingLogic.swift` (4.2): `StatsRingSweep` (основной круг + второй), `StatsRingLayout` (радиусы и толщины при выборе, внутренняя дырка, точка и касательная головы).
- `Chat/ChatView.swift` — заглушка на `PlaceholderScreen`.
- `Settings/SettingsView.swift` — временные настройки: язык, режим, галереи светлых/тёмных тем, (3.5) вход в «Категории».
- `Onboarding/OnboardingView.swift` — `OnboardingView` (контейнер: фон, верх «Назад»/«Пропустить», низ точки + «Далее»/«Начать», переходы, завершение) и `OnboardingPreviewHost` для превью.
- `Onboarding/OnboardingModel.swift` — `OnboardingModel` (`@Observable`): черновик всех экранов, переходы, проверка ключа, разрешения, `complete(in:)` пишет `AppSettings`, `AIProviderConfig`, ключ в Keychain, зеркало App Group.
- `Onboarding/OnboardingFlow.swift` — `OnboardingPage` (порядок, `canSkip`) и `OnboardingRules` (имя, порог 50–100 шаг 5, цели по умолчанию).
- `Onboarding/OnboardingNamePage|ThemePage|AIPage|StreakPage|GoalsPage.swift` — экраны 1–5; в `GoalsPage` ещё `FocusShortcutsGuideSheet` (инструкция Быстрых команд).
- `Onboarding/OnboardingComponents.swift` — `OnboardingPageLayout`, `OnboardingHeader`, `OnboardingPageDots`, `.onboardingField()`, `OnboardingInfoRow`.
- `Focus/` — пустая папка (`.gitkeep`).

### ИИ (`Orbit/AI/`)
- `AIProviderCatalog.swift` — `AIProviderKind` (5 адаптеров), `AIProviderPreset`, `AIProviderCatalog.all` (25 провайдеров §7.2 с `baseURL` и моделью) и `search(_:customTitle:)`.
- `APIKeyStore.swift` — протокол `APIKeyStoring`, `KeychainAPIKeyStore` (общая access group с фолбэком), `InMemoryAPIKeyStore` (превью/тесты).
- `AIKeyValidator.swift` — протокол `AIKeyValidating`, `AIKeyCheckResult`, `AIKeyFormat` (форма ключа и адреса), `StubAIKeyValidator` (заглушка до 5.2).

### Система (`Orbit/System/`)
- `AppGroup.swift` — `AppGroup` (identifier, keychainGroup, containerURL, defaults) и `SharedDefaultsKey` (ключи зеркала для расширений).
- `Permissions/PermissionServices.swift` — `PermissionKind`, `PermissionState`, протокол `PermissionService`, `NotificationPermissionService` (настоящий), `DeferredPermissionService` (заглушка: запоминает флаг в App Group), `PermissionServices.live()/preview(defaults:)`.
- `Localization/L10n.swift` — `L10n.string/format/locale/bundle` и `Text(loc:)`: строки на выбранном языке.
- `Localization/LanguageManager.swift` — `LanguageManager` (`@Observable`): Системный / Русский / English, `locale`.
- `Sound/SoundPlayer.swift` — `AppSound` (8 звуков §11), протокол `SoundPlaying`, заглушка `SilentSoundPlayer`, `EnvironmentValues.soundPlayer`.
- `AppClock.swift` — `AppClock` (реальное время + отладочный сдвиг), `EnvironmentValues.appClock`, `DebugDefaultsKey.nowOffset` (DEBUG).
- `Orbit/Resources/Localizable.xcstrings` — String Catalog ru + en, семантические ключи (140 ключей).

### Данные: прочее
- `Orbit/Data/Services/DurationParts.swift` — `DurationParts`: минуты ↔ часы/минуты с шагом и пределом (барабаны); `minutesInLastHour` — для 23:59.
- `Orbit/Data/Services/DayGreeting.swift` — `DayPeriod` (05/12/17/23) и `DayGreeting` (ключ приветствия, имя без пробелов).
- `Orbit/Data/Services/CalendarLogic.swift` — `WeekPaging` (страницы-недели от понедельника, смещения, перенос дня), `MonthGrid` (недели месяца с понедельника, листание), `DayIndicators` (до 3 цветов категорий на день), `CalendarText` (дни недели, заголовок месяца, полная дата).
- `Orbit/Data/Services/TimelineLogic.swift` — `TimelineScale` (минуты ↔ pt, масштаб 40–120, прокрутка к минуте и с сохранением точки при pinch), `TimelineSpan`, `TimelineLayout` (пересечения — колонками), `TimelineAutoscroll`.
- `Orbit/Data/Services/NewTaskDraft.swift` — `NewTaskDraft` (значения по умолчанию, проверка, сдвиг начала / конца), `NewTaskProblem`, `ConflictOptions`, `ConflictResolution`.
- `Orbit/Data/Services/TaskConflictLogic.swift` — `MinuteSpan`, `BusyTask`, `TaskConflictDetector`, `FreeSlotFinder` (промежутки, ближайшее окно по сетке 5 мин, окно поиска), `ConflictSlotAdvisor` + `AlgorithmicSlotAdvisor` (история ±60 мин, ≥ 70 % — вперёд).
- `Orbit/Data/Services/CategoryCatalog.swift` — группы иконок SF Symbols с ключевыми словами, палитра, поиск; `NewCategoryDraft`. (3.5) Правка: `NewCategoryDraft(name:iconName:colorHex:)`, `differs(from:)`; удаление: `CategoryDeletionFate`, `CategoryUsage`, `CategoryMoveTarget`, `CategoryDeletionRequest.fates`; порядок: `CategoryOrdering.moved` / `reindexed`.
- `Orbit/Data/Services/HeatmapLogic.swift` — `HeatmapCell`, `HeatmapGrid` (60 дней столбцами-неделями, понедельник сверху, уровни дней).
- `Orbit/Data/Persistence/TemplateStore.swift` — (3.3) шаблон в SwiftData: создать / изменить / удалить / включить, пересборка будущих экземпляров, ленивая генерация `ensureInstances`, один день: `skip`, `cancel`, `restore`, `editDay`, `recordChange(of:)` (вызывается и из `NewTaskStore.move` / `cancel`).
- `Orbit/Data/Persistence/NewTaskStore.swift` — занятые задачи дня, история для советника, вставка задачи и категории, применение `ConflictResolution`.
- `Orbit/Data/Services/TaskListLogic.swift` — чистые `TaskStatusAction`, `TaskStatusChange` (применение действия, чекбокс), `TaskListEntry` / `TaskListLayout` (порядок списка, удержание 0.4 с), `TaskTimeText` (14:00–15:30 / 2:00–3:30 PM, 24:00), `StreakPreview` (стрик с учётом сегодня, повод для хаптики), `StreakEngine.daysToEvaluate` (догоняющие дни).
- `Orbit/Data/Services/HomeDateText.swift` — `HomeDateText.string`: «Вт, 29 декабря» / «Tue, December 29» через `Date.FormatStyle`.
- `Orbit/Data/Services/DaySummary.swift` — `DaySummary`: выполнено N из M, процент дня, доля для полоски.
- `Orbit/Data/Services/ScreenTimeReading.swift` — `ScreenTimeReading`: ручное важнее авто, источник для показа и для `ScreenTimeDay.source`, лимит; `ScreenTimeDay.reading` / `apply(_:)`.
- `Orbit/Data/Services/GaugeState.swift` — `GaugeTaskInput`, `GaugeMode` (текущая / следующая / итог дня / свободный день), `GaugeState.make` (прогресс, % дня, прогресс суток, сегменты, `identity`, `refreshInterval`), `GaugeClockText` (`0:42`), `GaugeCelebration`.
- `Orbit/Data/Services/FocusClock.swift` — `FocusSessionSnapshot` (идущая сессия) и `FocusClock` (время без пауз, формат `H:MM:SS`).

### Отладка (`Orbit/Data/Debug/`, только DEBUG)
- `DebugDataGenerator.swift` — `SeededGenerator` (SplitMix64), `DebugDataGenerator.make` → `DebugDataset`: шаблон недели, 90 дней задач со всеми статусами, дни без задач, экранное время с бакетами, фокус-сессии, стрик через `StreakEngine`.
- `DebugDataStore.swift` — `DebugDataStore.generate/clear/todaySpans`: запись набора в SwiftData (+ `DayMaintenance` на будущее), очистка.
- `DebugNowShift.swift` — `DebugNowShift`: сдвиг «сейчас» в середину задачи или в окно перед следующей.

### Расширения
- `OrbitWidgets/OrbitWidgetsBundle.swift` — `OrbitWidgetsBundle` с одним виджетом-заглушкой; общий код подключён через `project.yml`.
- `OrbitScreenTimeReport/OrbitScreenTimeReport.swift` — минимальный `DeviceActivityReportExtension` («всего за период»).
- `OrbitScreenTimeMonitor/OrbitDeviceActivityMonitor.swift` — пустой `DeviceActivityMonitor`.

### Тесты (`OrbitTests/`)
- `TestSupport.swift` — `testCalendar` (Europe/Moscow) и `day(y,m,d,h,min)`.
- `DayProgressCalculatorTests`, `TemplateTaskGeneratorTests`, `MissedTaskMarkerTests`, `StreakEngineTests`, `ThemeTests`, `DataLayerTests` (SwiftData в памяти).
- `GaugeStylesTests` (раскладка делений и маркеры, зажигание по одному, смена цели, волна, фаза, пузырёк).
- `CalendarLogicTests` (страницы недель и перенос дня, сетка месяца и листание, точки-индикаторы, масштаб шкалы и прокрутка, отрезки задач через полночь, колонки пересечений, автоскролл, черновик на выбранный день).
- `ConflictLogicTests` (края интервалов, задачи без времени / выполненные / отменённые / пропущенные, через полночь, свободные окна и пустой день, объяснения окон, «Спросить ИИ» ≤ 3 окон, шаблоны: общие дни недели и окна, подписи «Отменить одну»; хранилище: хвост вчерашней задачи не двигается, решения листа для шаблона).
- `StatsLogicTests` (4.1: периоды и навигация, наступившие дни, недели месяца; кольца выполнения, телефона, фокуса с паузами и сессией через полночь; телефон по окнам и подгонка к ручному итогу; диаграммы дня и месяца; категории план/факт и проблемные дни и время; уровни тепловой карты).
- `StatsPresentationTests` (4.2: заголовки периодов ru/en, через месяц и год, сокращение месяца; второй круг кольца и края NaN/∞; раскладка колец +30 % с зазором 4 pt; точка головы; легенда и VoiceOver, превышение лимита).
- `CategoryLogicTests` (3.5: правка без ложных изменений и дублей, плохой hex, перетаскивание как у списка, пересчёт порядка, варианты удаления; хранилище: правка не меняет id и порядок, порядок и новая в конец, удаление с переносом задач и задач недели, удаление без категории и перенос в несуществующую).
- `TemplateLogicTests` (черновик шаблона и его проблемы, пересборка: меняются только будущие незавершённые, убранный день / выключение / удаление, правка дня переживает правку шаблона, действия экземпляра, отличия от шаблона, правила переопределений, раскладка «Моей недели»; `TemplateStoreTests`: генерация на 14 дней и правка без прошлого, пропуск не создаётся снова, правка дня и отмена пишутся в переопределение, возврат берёт текущий шаблон, удаление шаблона).
- `TimelineDragTests` (привязка к 5 мин, перенос с сохранением длительности и в пределах дня, длительность и минимум, окно новой задачи с протяжкой и без, у полуночи, минуты → даты, сдвиг VoiceOver, черновик из окна, скорость автопрокрутки, попадание пальцем; `NewTaskStore`: перенос в пересечение и «вернуть», отмена существующей).
- `NewTaskLogicTests` (черновик, пересечения, промежутки и ближайшее окно, окно поиска, варианты переноса, советник, новая категория, поиск иконок, сетка тепловой карты, понедельник, уровни).
- `TaskListLogicTests` (статусы и частичный процент, чекбокс, порядок списка и удержание, время 24/12 ч, стрик с учётом сегодня, повод для хаптики, догоняющие дни и лимит).
- `GaugeNeonSegmentsTests` (хвост кометы и затухание, кольца «Неона», группы > 12, капсула группы, режимы «Сегментов», углы, торцы, заливка, shimmer, вектор заполнений, реестр).
- `GaugeTests` (режимы, границы, пересечения, округления, сегменты, интервал обновления, «100 %», геометрия, подписи выреза, палитра).
- `HomeLogicTests` (части суток, приветствие, дата, итог дня, экранное время, барабан 23:59, секундомер фокуса), `DebugDataTests` (генератор, сдвиг «сейчас», запись/очистка в SwiftData).
- `OnboardingFlowTests` (экраны, имя, порог, барабан, mesh), `AIProviderCatalogTests` (каталог, поиск, форма ключа, заглушка проверки, хранилище), `OnboardingModelTests` (переходы, проверка ключа, запись в SwiftData, разрешения).

---

## Принятые решения

- **Переименования моделей:** `Category` → `TaskCategory`, `Settings` → `AppSettings`, `StreakState` → `StreakStateRecord` (+ чистый `StreakSnapshot`): нет конфликта с `Category` из рантайма Objective-C, хранение отделено от логики.
- **Задачи без времени:** поле `TaskItem.isAllDay`; у `TaskTemplate` `startMinute/endMinute` опциональны (§5.4).
- **Перечисления в SwiftData хранятся строками** (`statusRaw`, `sourceRaw` и т. п.), наружу — типизированные свойства. Надёжнее для миграций.
- **Стрик, пока сломан:** засчитанные после поломки дни копятся в `countedSinceBreak`; при восстановлении прибавляются к стрику, при сгорании становятся новым стриком. Вторая поломка до восстановления сразу сжигает первую.
- **Восстановитель:** можно применить, пока прошло ≤ 2 календарных дня с поломки; на максимуме (3) счётчик 15 дней обнуляется без начисления.
- **`HexColor` квантуется до 8 бит**, чтобы тема совпадала сама с собой после JSON.
- **Язык на лету:** тексты через `Text(loc:)` / `L10n` из `<lang>.lproj`, корень пересобирается по `.id(language)`. Системные диалоги iOS меняют язык после перезапуска (`AppleLanguages`).
- **Источник правды для темы и языка** — `ThemeManager` / `LanguageManager` (App Group UserDefaults); `RootView` зеркалирует их в синглтон `AppSettings` (для бэкапа).
- **App Group / Keychain group** приходят в код из Info.plist (`OrbitAppGroup`, `OrbitKeychainGroup`), туда — из `ORBIT_BUNDLE_PREFIX`.
- **Фолбэки без падений:** нет App Group (бесплатный аккаунт) — база и UserDefaults локально; база не открылась — контейнер в памяти с логом.
- **Стартовые категории** создаются один раз (флаг `orbit.categoriesSeeded`); удалённые пользователем не возвращаются.
- **Генерация из шаблона** — лениво на 14 дней вперёд (`DayMaintenance.lookaheadDays`) при старте, возврате в приложение и `significantTimeChange`.
- **Иконка «Расписание»:** у `calendar` нет `.fill`-символа, заливку даёт `symbolVariant(.fill)`.
- **Чекбоксы во встроенных темах:** done = акцент, partial = янтарный, missed = красный.
- **OrbitScreenTimeReport** — таргет ExtensionKit (`extensionkit-extension`), как требует `DeviceActivityReport`.
- **(1.5) Info.plist и entitlements не коммитятся:** их генерирует XcodeGen из `project.yml`. Любые изменения plist/entitlements — только через `project.yml`.
- **(1.5) Ветка `main`**, коммиты с номером подэтапа: «Этап 1», «Подэтап 2.1: …».
- **(2.1) «Пропустить» завершает онбординг целиком** (не только текущий экран): имя уже введено, всё выбранное сохраняется, остальное — по умолчанию; без конфетти. «Можно настроить позже» на экране ИИ — переход дальше, выбранный провайдер (если есть) сохраняется.
- **(2.1) Всё пишется одним шагом** в `OnboardingModel.complete(in:)` по «Начать»/«Пропустить». Исключение — тема: `ThemeManager.activate` сразу при тапе (так онбординг перекрашивается).
- **(2.1) Перекрашивание:** выбранная на экране 2 тема держится в `RootView` (`onboardingPreviewThemeID`) и задаёт и тему, и `preferredColorScheme` до конца онбординга (даже если система в другой схеме). После завершения — снова по режиму.
- **(2.1) Экраны листаются кнопками, а не свайпом**, чтобы нельзя было уйти с экрана имени с пустым полем. Есть «Назад».
- **(2.1) Конфетти рисует `RootView`**: старт по «Начать», через 0,9 с — переход на главную, конфетти продолжает падать ещё ~2,5 с. При Reduce Motion конфетти нет, только хаптика `success`.
- **(2.1) Провайдер:** создаётся/обновляется `AIProviderConfig` (enabled, kind = `AIProviderKind.rawValue`), он же `defaultProviderID`. У «Своего» адрес вводит пользователь, ключ необязателен (Ollama). Ключ — Keychain, `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` (не уходит в бэкапы), service `orbit.ai.apikey`, account = id провайдера.
- **(2.1) Модели по умолчанию в каталоге** — разумные стартовые значения; список моделей с API подтянет 5.2.
- **(2.1) Барабаны целей:** часы 0–16, минуты шагом 5; на 16 ч минуты обнуляются.
- **(2.1) Порог стрика на экране 4:** огонёк растёт и ярче светится с порогом (`intensity` 0…1). Тексты про восстановители берут числа из `StreakRules` (15 дней, максимум 3, окно 2 дня).
- **(2.2) «Сейчас» для главной — `AppClock` из окружения.** В релизе сдвиг 0; в DEBUG `RootView` берёт сдвиг из `UserDefaults.standard` (`orbit.debug.nowOffset`), его пишет отладочный экран. Сдвиг переживает перезапуск, «Очистить данные» и «Вернуть реальное время» его сбрасывают.
- **(2.2) Главная перерисовывается раз в минуту** (`TimelineView(.everyMinute)`), день — `.id(startOfDay)`, чтобы в полночь запросы пересоздались. Секундомер фокуса тикает своим `TimelineView` раз в секунду только внутри капсулы.
- **(2.2) Фокус:** тап по круглой кнопке — старт (с привязкой к текущей задаче), тап по капсуле — стоп. Пауза и лист управления — 7.1. Сервис — `(any FocusSessionService)?` в окружении; без него (превью) кнопка неактивна.
- **(2.2) Огонёк в шапке — кнопка на вкладку «Статистика»** (блок стрика там, §6.7). Пока стрик сломан — потухший огонёк и число до поломки (`StreakStateRecord.current`); 0 — потухший.
- **(2.2) Экранное время:** крупно — значение без «≈», источник мелко: «≈ авто» / «вручную» / «нет данных — нажми, чтобы ввести» (§12.4 «≈»). Оба значения есть — `source = mixed`, только ручное — `manual`. Сверх лимита полоска и подпись — цвет `checkbox.missed` темы. Барабан стартует с текущего значения; «Сбросить на авто» активна только при ручном значении.
- **(2.2) `DurationParts(minutesInLastHour:)`** — у экранного времени последний час с минутами (до 23:59), у целей онбординга по-прежнему 16 ч 00 мин.
- **(2.2) «Статистика»:** «Выполнено N из M · P%» — частичные в «выполнено» не входят, но дают свой процент (§3); без задач — «Сегодня задач нет», пустая полоска.
- **(2.2) Отладочные данные** детерминированы (seed 2026). Генерация сначала очищает задачи, шаблон, переопределения, экранное время, фокус-сессии и стрик; категории берёт существующие (нет — создаёт стартовые). Сегодня — все разовые задачи (одна отменена), чтобы были текущая и следующая; дни без задач — `skip`-переопределения шаблона. Названия — ключи `debug.task.*`, переводятся при записи.
- **(2.2) Отладочный экран** — в Настройках → «Отладка» (только DEBUG).
- **(2.1) Разрешения-заглушки** («Экранное время», «Быстрые команды») ставят флаг в App Group (`SharedDefaultsKey.screenTimeRequested` / `focusShortcutsRequested`) и показывают «Включим позже»; настоящие реализации должны прочитать флаг и спросить сами. В App Group зеркалируются также `phoneLimitMinutes` и `focusGoalMinutes`.
- **(2.3) Протокол стиля называется `OrbitGaugeStyle`**, а не `GaugeStyle`: иначе он затеняет `SwiftUI.GaugeStyle` во всём модуле. Стиль рисует только дугу; подписи, анимация значения, вспышка «100 %» и VoiceOver — общие в `GaugeView`. Новый стиль = тип + строка в `GaugeStyleKind.style`; главная не меняется. С 2.5 заглушек нет: все пять стилей свои.
- **(2.3) Четвёртый режим «итог дня»:** задачи есть, но нет ни текущей, ни следующей (вечер или только задачи без времени) — дуга и центр как у «следующей» (% дня, «выполнено / осталось»), под процентами «Больше задач сегодня нет».
- **(2.3) Текущая задача** — только `pending` со временем, `start ≤ now < end` (отмеченную досрочно не показываем); из пересекающихся — начавшаяся позже, при равенстве — раньше заканчивающаяся. Та же задача привязывается к фокусу (`HomeContent.currentTaskID`). Следующая — ближайшая `pending` со временем после `now`.
- **(2.3) Числа:** % задачи округляется вниз (100 % только в конце), % дня — как в §3. «Прошло» — вниз по минутам, «осталось» — вверх (в сумме длительность). «Через N мин» — вверх, минимум 1, длиннее часа — «1 ч 5 мин». «Осталось» в режимах дня — число `pending`; частичные и пропущенные не входят ни в «выполнено», ни в «осталось». «Свободный день» — нет задач, кроме отменённых.
- **(2.3) Обновление по времени:** у `HomeGauge` свой `TimelineView`: у задачи раз в длительность/200 (1…30 с, чтобы процент шёл по одному), в режимах дня — раз в 30 с. Шаг по времени — `easeOut 0.6 с` (не непрерывная линейная анимация: размытые слои не перерисовываются постоянно), смена задачи/режима — пружина (`Motion.gaugeChange`). При «Уменьшении движения» шаг без анимации, смена — короткий fade, цифры — `.opacity` вместо `numericText`, нет пульса головы, «дыхания» свечения и частиц.
- **(2.3) Градиент «Ореола» растянут на заполненную часть** (в начале `ringTasks[0]`, у головы `ringTasks[1]`) — виден целиком при любом прогрессе. Дуга рисуется с плоскими концами + круглые концы отдельными кругами своего цвета и от 0° с поворотом на 135° (у `AngularGradient` нет перехода через 360° и неопределённого цвета у начала).
- **(2.3) Отражение под дугой** — перевёрнутая и сжатая по высоте (×0.35) копия заполнения, blur 40, 15 %; выходит за квадрат вниз, под блоки «Статистика» / «Новая задача».
- **(2.3) Пульс головы** — 1 → 1.25 → 1 за 1.6 с (весь цикл), косинус через `TimelineView` только у точки. «Свободный день» — пустой трек + «дышащее» свечение цвета заполнения (14–30 %, 4 с).
- **(2.3) «100 % дня» празднуется при переходе процента дня к 100** во время показа (не при каждом открытии уже закрытого дня): вспышка + `sensoryFeedback(.success)` + `AppSound.complete`. В энергосбережении постоянные анимации (пульс, свечение) стоят; вспышка короткая и остаётся.
- **(2.4) Размер процентов — от стиля:** в протоколе `percentScale` (по умолчанию 1); «Деления» — SF Mono (`.monospaced`) ×1.3 ≈ 73 pt («очень крупно»). Главная не менялась.
- **(3.4) «Отменить одну»** — подтверждение с выбором: «Отменить новую / перенесённую / эту повторяющуюся» (`ConflictResolution.cancelSubject`) или «Отменить «X»» (`.cancelExisting`). Для новой задачи «отменить новую» = не сохранять, для переноса = вернуть как было, для шаблона = не сохранять правку.
- **(3.4) Объяснение окна** (`SlotReason`): хорошая история в это время (≥ `TaskConflictTokens.goodHistoryPercent` = 70 %) важнее, потом «ближайшее» для первого окна, потом сдвиг «на N минут раньше / позже». Внешний советчик (5.9) может вернуть готовый текст (`.text`).
- **(3.4) Пересечения шаблона** (`TemplateConflictFinder`): шаблон сверяется с другими включёнными шаблонами со временем, у которых есть общие дни недели (не с разовыми задачами: шаблон повторяется бессрочно). Окна ищутся на опорном дне по всем общим дням. До выбора в листе шаблон не сохраняется; «отменить существующую» выключает другой шаблон (не удаляет), «переставить существующую» меняет его время.
- **(4.1) Процент за период** = среднее процентов дней с задачами (как у дня, §3, только на уровень выше). Дни без задач и дни после сегодня не входят: иначе будущие невыполненные задачи тянули бы процент к нулю.
- **(4.1) Цели телефона и фокуса за период** = дневная цель × наступившие дни периода (у прошлого периода все дни, у текущего по сегодня включительно, у будущего 0). Иначе в среду кольцо недели показывало бы заведомо малый процент.
- **(4.1) Диаграмма месяца** показывает суммы за неделю, а цель у каждого столбика своя (дневная × дни недели в месяце), поэтому общей пунктирной линии у телефона и фокуса в месяце нет (`goalLine == nil`), экран 4.3 рисует отметку цели на каждом столбике. У выполнения линия одна: порог стрика.
- **(4.1) Диаграмма дня**: выполнение по окну начала задачи (задачи без времени не входят), цель только у выполнения; у телефона и фокуса дневная цель к 3-часовому окну не относится. Окна после «сейчас» без значения.
- **(4.1) Телефон по окнам**: авто-бакеты пропорционально подгоняются к итогу дня (ручное важнее авто) методом наибольшего остатка, сумма окон всегда равна итогу. Бакетов нет или все нули: столбиков нет, `noHourlyData` и одна сумма за день.
- **(4.1) Категории**: процент = среднее баллов задач (как у дня); часы план = длительность задач со временем без отменённых; часы факт = план × балл. Задачи с удалённой категорией считаются «Без категории». Сортировка по часам плана, при равенстве по порядку категорий.
- **(4.1) Проблемные дни и время категории** считаются по переданной истории (экран 4.3 даст, например, 12 недель), а не только по выбранному периоду. Проблема: не меньше 2 задач и на 10 п. п. ниже среднего категории, не больше двух штук.
- **Сборка без Mac**: `.github/workflows/build-ipa.yml` (GitHub Actions, `macos-26`): xcodegen → неподписанный `Orbit.ipa` и `Orbit-no-extensions.ipa` для Sideloadly → тесты на симуляторе; ошибки компиляции и упавшие тесты в Summary запуска. Инструкция: `docs/BUILD_GITHUB.md`.
- **(4.2) Порядок колец** снаружи внутрь: выполнение, телефон, фокус (как в легенде и переключателе). При выборе толщина меняется, внешний край не двигается, внутренние кольца сдвигаются к центру; дырка в центре остаётся при любом выборе.
- **(4.2) Концы колец**: дуга с плоскими концами и отдельные круглые «шапки». Скруглённый `lineCap` на угловом градиенте даёт у начала цвет конца градиента на стыке 0°/360°.
- **(4.2) Второй круг**: показывается дробная часть сверх целых кругов (135 % → 0.35, 200 % → полный, 260 % → 0.6). Третий круг отдельно не рисуется, число в легенде показывает всё.
- **(4.2) Заголовок недели**: «21–27 дек» в одном месяце, «28 дек – 3 янв» через месяц; год дописывается, только если период не в текущем году. Месяц как в календаре: «Декабрь 2026».
- **(4.2) Легенда** скрыта от VoiceOver: то же читают кольца (название, значение «3 ч 12 мин из 4 ч, сверх лимита на 1 ч 12 мин») и переключатель. Строка легенды ещё и кнопка выбора метрики.
- **(4.2) Выбранный период** хранится в `StatsView`; пока пользователь его не трогал, это «сегодня» и он сам переходит на новый день в полночь.
- **(4.1) Тепловая карта**: телефон светлее при меньшем (≤25 % лимита → 1 … больше лимита → 5), без показаний «нет данных»; фокус темнее при большем относительно цели, «нет данных» только если в дне нет ни задач, ни фокуса; выполнение как раньше (§2.3).
- **(3.5) Судьба задач при удалении категории**: задачи не удаляются никогда. Пустая категория удаляется сразу после подтверждения. Для категории с задачами: «Перенести задачи в «X»» (все задачи дня, включая прошлые, и задачи недели переходят вместе со статистикой) или «Удалить, задачи без категории» (`categoryID = nil`, в статистике «Без категории»). Перенос в несуществующую категорию = «без категории». После удаления порядок пересчитывается подряд с нуля.
- **(3.5) Поиск задач категории в памяти**, а не `#Predicate` по необязательному `UUID`: удаление редкое, а такой предикат ведёт себя по-разному на разных iOS.
- **(3.5) Стартовые категории** удаляются и правятся как обычные; засев только один раз (`orbit.categoriesSeeded`), поэтому удалённые не возвращаются при следующем запуске.
- **(3.5) Свайп удаления без `role: .destructive`**: иначе строка исчезает до выбора в диалоге, а при отмене категория оставалась бы, но строка пропала бы до обновления.
- **(3.5) Лист категории с несохранёнными правками не закрывается свайпом** (`interactiveDismissDisabled`), только кнопкой «Закрыть». Сохранить можно, только если что-то поменялось.
- **(3.5) Сверка расписания с §5**:

| Пункт §5 | Где в коде | Итог |
|---|---|---|
| 5.1 Переключатель «Календарь / Моя неделя» | `ScheduleView` (`GlassSegmentedControl`) | есть |
| 5.1 Полоса недели с точками, свайп недель, раскрытие в месяц | `ScheduleWeekStrip` (`.paging`), `ScheduleMonthGrid`, `ScheduleCalendarView` | есть |
| 5.1 Шкала 0–24, 1 ч = 64 pt, щипок 40–120, автоскролл к «сейчас» | `ScheduleTokens.hourHeight` / `hourHeightRange` / `autoscrollAnchor`, `ScheduleTimeline` | есть |
| 5.1 Красная линия «сейчас» | `ScheduleTokens.nowLine` | есть |
| 5.1 Блок: заливка 25 %, полоса 4 pt, иконка, название, время, значок повтора | `ScheduleTokens.blockFillOpacity` / `blockStripe`, `ScheduleTaskBlock` | есть |
| 5.1 Долгий тап с протяжкой создаёт задачу, плавающая «+» | `TimelinePressGesture`, `ScheduleTimeline` | есть |
| 5.1 Перенос, растяжение за нижний край, шаг 5 мин, хаптика на шаг | `TimelineDragLogic` (`snapStep = 5`), `sensoryFeedback` в `ScheduleTimeline` | есть |
| 5.1 Экземпляр шаблона: правка дня, пропуск, отмена через переопределение | `TemplateInstanceSheet`, `TemplateStore` | есть |
| 5.2 «Моя неделя»: дни недели без дат, поля шаблона, привязка к фокусу, напоминания | `WeekTemplateView`, `TemplateSheet` | есть |
| 5.3 Категория: название, 120 иконок в 12 группах с поиском, палитра + свой цвет | `CategoryCatalog`, `CategoryEditorSheet` | есть |
| 5.3 Стартовые 5 удаляемые, правка, порядок, судьба задач при удалении | `CategoryListView`, `CategoryStore` | есть (3.5) |
| 5.4 Поля задачи, без подзадач, задачи без времени над шкалой и вне прогресс-бара | `NewTaskSheet`, `TaskListLayout.allDay`, `GaugeTaskInput.isSchedulable` | есть |
| 5.5 Лист «Пересечение»: 5 вариантов, «Спросить ИИ» | `TaskConflictSheet`, `TaskConflictLogic` | есть (3.4); настоящий ИИ в 5.9 |

Всё сверено по коду, а не на устройстве: как это выглядит и ощущается, покажет только первая сборка.
- **(3.4) Хвост вчерашней задачи через полночь** теперь попадает в занятое время дня (`BusyTask.clippedSpan`), но с `isMovable = false`: «переставить существующую» для него не предлагается.
- **(3.3) Новый вариант `TemplateOverrideAction.cancel`:** «отменить день» должно оставить задачу видимой отменённой и не дать генерации или правке шаблона её вернуть. `.skip` — день без задачи вовсе (экземпляр удаляется). У `.cancel` тоже могут быть правки названия и времени. Новый `case` в enum, поле хранится строкой — миграция не нужна.
- **(3.3) Переопределение хранит только отличия от шаблона** (`TemplateOverrideFields.difference`): если день вернули к шаблону, запись удаляется. Его пишут все изменения экземпляра: лист дня, перенос на шкале, отмена из листа «Пересечение».
- **(3.3) Пересборка после правки шаблона** (`TemplateSync`): трогаются только экземпляры `pending` с началом позже «сейчас»; выполненные, отменённые, пропущенные и сегодняшние уже начавшиеся не меняются. Убранный день недели, выключение и удаление шаблона удаляют такие будущие экземпляры.
- **(3.3) Ленивая генерация** только для дней не раньше сегодня: задачи прошлых дней сразу были бы пропущенными и портили бы статистику. Календарь вызывает `ensureInstances` для показанной недели / месяца, сохранение шаблона — на 14 дней вперёд.
- **(3.3) «Моя неделя» рисуется на опорном дне** — дне текущей недели с нужным днём недели (`WeekTemplateLayout.referenceDay`); дата нигде не показывается, линия «сейчас» и автоскролл к «сейчас» выключены (`ScheduleTimeline.showsNow`). Перенос блока меняет время шаблона сразу для всех его дней (время у шаблона одно).
- **(3.3) Пересечения у шаблона не проверяются** — это задача 3.4 («подключи лист везде, где задачи сохраняются: … шаблон»). Правка дня экземпляра со сменой времени уже проверяется листом «Пересечение» (после закрытия листа дня).
- **(3.3) «Вернуть» отменённый день** снимает отмену, сохраняет правки дня и берёт остальное из текущего шаблона (он мог измениться, пока день был отменён).
- **(3.2) Долгое нажатие — UIKit-распознаватель** (`TimelinePressGesture`, `UIGestureRecognizerRepresentable`), а не `LongPressGesture.sequenced(before: DragGesture())`: связка SwiftUI внутри `ScrollView` то глушит прокрутку, то теряет палец. До 0,35 с касание достаётся прокрутке, после — только блоку. Один жест на всю шкалу, что делать — решает место касания (`TimelineHit`): пусто → новая задача, блок → перенос, нижние 14 pt блока (не больше трети) → длительность.
- **(3.2) Двигать можно только задачи целиком внутри дня** (`isMovable`): у задач через полночь на шкале видна часть, перенос по ней сломал бы вторую половину. Задачи «весь день» на шкале не двигаются.
- **(3.2) Перенос сохраняется сразу на отпускании, потом проверка пересечений** тем же `TaskConflictSheet` (2.7) с `ConflictContext.kind = .edit(original:)`: «Перенести эту» / «Перенести существующую» / «Отменить существующую» / «Оставить как есть» / «Вернуть как было» (откат к исходному окну). Проверяются только задачи, которые занимают время (`BusyTask.blocksTime`), сама задача исключается.
- **(3.2) Привязка к 5 минутам** по минуте под пальцем относительно точки захвата (блок не «прыгает» началом к пальцу); щелчок `selection` — на каждой смене окна, `impact` — при подъёме блока; всё выключается `AppSettings.hapticsOn`.
- **(3.2) Автопрокрутка у краёв:** скорость растёт линейно от границы зоны 56 pt до края, максимум 900 pt/с; палец в координатах содержимого сдвигается вместе со шкалой, чтобы блок ехал под пальцем.
- **(3.2) Создание:** без протяжки — `NewTaskTokens.defaultDuration` (60 мин) от точки касания; с протяжкой — между касанием и пальцем в любую сторону; в прошлых днях не создаётся (§5.2). Лист открывается с `NewTaskDraft.make(day:span:now:)`.
- **(3.2) VoiceOver** не умеет тащить: у блока действия «раньше / позже / длиннее / короче на 15 минут» с той же проверкой пересечений.
- **(3.2) Исправление 3.1:** `MagnifyGesture` висел на `ScrollView`, и `startLocation` приходил в координатах экрана, а не шкалы, поэтому точка под пальцами уезжала. Теперь оба жеста — на содержимом шкалы.
- **(3.1) Недели листаются страницами** горизонтального `ScrollView` с `.paging`: ±260 недель от текущей (`WeekPaging`), id страницы — смещение. При листании выбранный день переезжает на тот же день недели новой недели. Месяц-сетка — вместо полосы, тап по дню выбирает его и сворачивает сетку.
- **(3.1) Шкала** — `ScrollView` на всю высоту суток (24 × `hourHeight` + отступы). Pinch (`MagnifyGesture`) меняет `hourHeight` в 40–120 pt и сдвигает прокрутку так, чтобы минута под пальцами осталась на месте. Автоскролл: сегодня — «сейчас» на четверти экрана сверху, другой день — к первой задаче или к 08:00; срабатывает при открытии, смене дня и по «Сегодня».
- **(3.1) Пересечения на шкале** — колонками (`TimelineLayout`): задачи, цепочкой пересекающиеся друг с другом, — одна группа, каждой — первая свободная колонка, ширина — по числу колонок группы. Короткая задача для раскладки тянется до высоты одной строки, чтобы тексты не наезжали. Задачи через полночь обрезаются по 24:00.
- **(3.1) Цвет блока** — цвет категории (нет категории — акцент темы): заливка 25 %, полоса 4 pt, текст основного цвета темы. Отменённые приглушены, выполненные зачёркнуты; экземпляры шаблона (`source == .template`) — со значком повтора. Тап по блоку — позже (3.2).
- **(3.1) «+» на выбранный день:** `NewTaskDraft.makeDefault(day:now:)` — сегодня как раньше (ближайшие 15 минут), другой день — с 09:00 (`NewTaskTokens.futureDayStartMinute`).
- **(2.7) Пересечение проверяется при «Сохранить»**, не на лету: считаются только живые задачи по времени (ожидающие и частичные; выполненные, пропущенные, отменённые и «весь день» время не занимают), касание краями — не пересечение. Если пересечений несколько, в листе — первая по времени и «И ещё N».
- **(2.7) Ближайшее окно** — той же длины, в пределах дня (сегодня — с текущего момента), начало по сетке 5 мин, ближайшее к исходному началу (при равенстве — позже). Для переноса новой занятость — все живые задачи; для переноса существующей — все, кроме неё, плюс новая. Нет окна — кнопка неактивна с подписью «нет свободного окна».
- **(2.7) «Спросить ИИ» — протокол `ConflictSlotAdvisor`**, сейчас `AlgorithmicSlotAdvisor`: до 6 кандидатов, у каждого «обычный процент» по задачам истории ±60 мин (нужно ≥ 3), окна с ≥ 70 % — вперёд, показываем 1–3. Настоящий ИИ подключится в 5.9 без изменения листа.
- **(2.7) «Отменить существующую»** — статус `cancelled` (с подтверждением), задача остаётся в истории. «Не создавать» — закрывает и пересечение, и «Новую задачу» без сохранения (вернуться к правке черновика можно будет позже, если понадобится).
- **(2.7) Тепловая карта без чисел** (§4.6): уровень дня 0–5 (нет задач / 0 % / 1–25 / 26–50 / 51–75 / 76–100) из `DayProgressCalculator.heatmapLevel`, цвета `theme.heatmap` + `heatmapEmpty`. Тап по клетке — только дата. Размер клетки подстраивается под ширину карточки (не больше `HeatmapTokens.maxCell`). «Вся история» — заглушка до экрана статистики (этап 4).
- **(2.6) Что уезжает вниз.** Только «Выполнено» и «Отменено» (§4.5). Пропущенные и частичные остаются на своём времени: они не закрыты по-хорошему и должны быть на виду. Внутри каждой части — по началу, концу, названию. Задачи «весь день» — отдельный раздел сверху, в текущую задачу прогресс-бара не попадают (§5.4).
- **(2.6) 0.4 с на месте.** Статус пишется сразу (галочка и зачёркивание видны), id кладётся в `holding`; через `TaskListTokens.settleDelay` id убирается внутри `withAnimation(Motion.standard(reduceMotion:))` — строка пружиной уезжает вниз; при «Уменьшении движения» вместо пружины короткий fade.
- **(2.6) Статусы.** «Выполнено» и «Частично» ставят `completedAt` (время отметки), «Не выполнено» и «Сбросить» его убирают; процент частичного зажимается в 5–95 шаг 5. Чекбокс: пустой → «Выполнено», любой отмеченный → «Сбросить». Пропущенными сегодняшние задачи сами не становятся до полуночи (`MissedTaskMarker` работает по прошедшим дням).
- **(2.6) Стрик в шапке «с учётом сегодня»** (`StreakPreview`): в базу засчитанный день пишется только после полуночи (`DayMaintenance.evaluateStreak`), а в шапке сразу виден +1, если сегодняшний процент ≥ порога. Отменил отметку и упал ниже порога — +1 пропадает. Хаптика `success` и звук `streakUp` — только при переходе «не засчитан → засчитан». Празднование 100 % остаётся в `HomeGauge`.
- **(2.6) Догоняющий подсчёт.** После полуночи `DayMaintenance` проходит дни после `lastCountedDate` (или с первого дня с задачами) по вчера, не больше 366, и для каждого вызывает `StreakEngine.evaluate` с итогом дня по `DayProgressCalculator`; затем `refresh` на сегодня. Результат — в `StreakStateRecord.snapshot`.
- **(2.6) Хаптика и звук отметки:** «Выполнено» — `success` + звук `check`; «Частично» — `impact(.light)` + звук `partial`; «Не выполнено» и «Сбросить» — `impact(.light)` без звука. Звуки идут через `SoundPlayer` (он уважает настройку «Звуки»); отдельного выключателя хаптики в проекте пока нет.
- **(2.5) «Неон»: два кольца.** Внешнее 6 pt — процент (дня или текущей задачи), внутреннее 2 pt — доля прошедших суток `dayTimeProgress` в том же градиенте, приглушённое; между ними зазор. Голова — комета: хвост 30° затухает квадратично к концу и в начале дуги укорачивается (не заходит за 0°). Голова, хвост и «нить» — одно анимируемое значение, идут той же пружиной, что и у остальных стилей.
- **(2.5) Bloom «Неона»** — три размытые копии заполнения (blur 4 / 10 / 22, от яркой к слабой) и светлая «нить» по центру. На светлых темах (`isDark == false`) неон не светится, поэтому вместо bloom — мягкая тень цвета заполнения. При энергосбережении остаются две ближние копии.
- **(2.5) «Сегменты»: что такое капсула.** День (следующая / итог) — по капсуле на задачу в порядке дня; больше 12 задач — 12 капсул, задачи идут подряд группами почти поровну (13 → 1 + … + 1 + 2). У группы заливка — среднее, цвет — первой задачи с заливкой, штриховка — если в группе есть пропущенная. Текущая задача — 12 капсул по её времени (как «часы задачи»), цвет — категории текущей. Свободный день — 12 пустых капсул, «дышат» через `GaugeFreeDayGlow`.
- **(2.5) Зазор 4° честный:** капсула рисуется штрихом со скруглёнными торцами по осевой дуге, укороченной на торцы (`strokeRange`), поэтому видимый зазор ровно 4°. Цвет без категории — градиент темы в этом месте дуги (закреплён за дугой, как у «Делений»).
- **(2.5) Анимация заливки «Сегментов»** — `GaugeFillVector` (`VectorArithmetic` для массива заполнений, недостающие — нули): отметили задачу — капсула заливается пружиной. У текущей задачи капсулы считаются из анимируемого `progress`, поэтому заливаются по очереди. Shimmer — блик по залитой части текущей капсулы (период и ширина — токены), кадры `TimelineView` идут только пока есть shimmer или «дыхание». При «Уменьшении движения» и энергосбережении shimmer нет.
- **(2.4) «Стекло» всегда стеклянное**, даже если блоки темы — сплошная заливка (стиль и есть стекло). Тонировка — `glassTint` темы, как у карточек. Трубка — `Color.clear` с `.glassEffect(_, in: GaugeTubeShape)`; жидкость лежит поверх стекла (ширина 20 pt, зазор 4 pt), поверх неё — свой блик у внешнего края (сверху ярче, к низу исчезает): так жидкость выглядит налитой внутрь.
- **(2.4) «Долив»:** любое изменение прогресса у «Стекла» идёт пружиной `Motion.gaugePour` (0.55 / 0.62, лёгкий перелив) — и ход времени, и смена задачи; подменяется через `.transaction(value:)` внутри стиля. Без анимации и при «Уменьшении движения» решает контейнер.
- **(2.4) Волна** — одна синусоида на ширину жидкости, сдвиг вдоль дуги ±2 pt, полный пробег за 1.4 с, кадр в кадр (`TimelineView(.animation)`). При «Уменьшении движения» и в энергосбережении застывает (форма остаётся). Дно у начала круглое (круг цвета начала, как у «Ореола»).
- **(2.4) Пузырёк** — только при росте прогресса, не чаще раза в 1.2 с (иначе у коротких задач, где процент растёт раз в секунду, будет газировка); рождается в жидкости в 7° позади головы, всплывает к внешнему краю, лопается за 0.9 с. Нет при «Уменьшении движения», энергосбережении и в свободный день.
- **(2.4) Свободный день:** у «Стекла» — «дышащее» свечение под трубкой (стекло его преломляет); у «Делений» — все деления мягко «дышат» цветом заполнения. Общая функция — `GaugeFreeDayGlow.breathingOpacity`.
- **(2.4) Градиент «Делений» закреплён за дугой** (деление на 30 % всегда одного цвета), а не растянут на заполненную часть, как у «Ореола»: иначе цвета «переезжали» бы, пока деления загораются по одному.
- **(2.4) 54 деления по всей дуге** (первое на 135°, последнее на 405°). Маркеры — ближайшие деления не дальше четверти (0, 13, 26, 39, 53), чтобы маркер загорался ровно на 25 / 50 / 75 %. Горит всё, до чего дошёл прогресс; любое значение > 0 зажигает первое; текущее — последнее горящее. Деления выровнены по внешнему краю: обычные 14 pt внутрь, текущее 22 pt.
- **(2.4) Зажигание:** при росте первое деление — сразу, дальше по одному через 15 мс, каждое разгорается за 0.12 с; при уменьшении гаснут так же, с конца (ТЗ говорит только про рост — симметрично, чтобы не было скачка). При первом показе деления зажигаются от нуля. Новая цель посреди зажигания — от того, что горит сейчас. При «Уменьшении движения» — сразу. Покадровая перерисовка только пока идёт зажигание (потом `TimelineView` на паузе).
- **(2.4) DEBUG-переключатель** пишет настоящую настройку `AppSettings.gaugeStyle` (главная меняется сразу); с 2.5 — все пять стилей; проверочный день — 10 задач, чтобы «Сегменты» показывали капсулы. Проверочная дуга — режим «итог дня» с процентом от кнопок, празднует переход к 100 %.
- **(2.3) Звуки — протокол `SoundPlaying`** в окружении (`\.soundPlayer`), `OrbitApp` создаёт `SilentSoundPlayer`. Тумблер и громкость из настроек будет учитывать настоящий менеджер (6.6).

---

## Заглушки и долги

| Что | Где сейчас | Заменить в |
|---|---|---|
| **Сборка под iOS ни разу не запускалась** (этапы 1, 2.1–2.7, 3.1–3.4 делались без Xcode). `DataLayerTests`, `OnboardingModelTests`, `DebugDataStoreTests` и все вью не компилировались под iOS. Чистые типы до 2.4 проверены Swift 6.1.2 на Linux (79 тестов логики зелёные); код и тесты 2.5 (16), 2.6 (13) 2.7 (14) 3.1 (17), 3.2 (17), 3.3 (13) 3.4 (11), 3.5 (9), 4.1 (13) и 4.2 (6) компилятором не проверялись | весь проект | **перед 4.3**: `xcodegen generate` → `⌘B` → `⌘U`, починить ошибки |
| Рискованные места 2.5: `GaugeFillVector` как `VectorArithmetic` внутри `Animatable` (`AnimatablePair` с `progress`), `Canvas` с `clipToLayer` / `drawLayer` и штриховкой, `TimelineView(.animation(paused:))` внутри анимируемого вью, несколько `.blur` поверх `Path` в «Неоне» (120 Гц?), ширина пяти вариантов в `GlassSegmentedControl` DEBUG | `NeonGaugeStyle`, `SegmentsGaugeStyle`, `DebugView` | при первой сборке; глазами: bloom на тёмной и тень на светлой, хвост кометы у начала дуги, зазоры 4°, штриховка, shimmer |
| Рискованные места 2.4: `glassEffect` на `Color.clear` в форме `GaugeTubeShape` (рисуется ли стекло без содержимого — если нет, подложить `Rectangle().fill(.clear)` / `.fill(.white.opacity(0.001))`), `.transaction(value:)` поверх двух `.animation(_:value:)` контейнера, `TimelineView` внутри `Animatable`-вью (`GaugeGlassLiquid`), `Canvas` + `drawLayer` с `addFilter(.blur)`, `.task(id:)` с `GaugeTickIgnition`, `nonisolated static` в `GaugeFreeDayGlow` | `GlassGaugeStyle`, `TicksGaugeStyle`, `HaloGaugeStyle` | при первой сборке; глазами на телефоне: преломление в трубке на светлой/тёмной теме, волна и пузырёк, зажигание делений, 120 Гц в Instruments |
| Рискованные места 2.3: `View & Animatable` (`GaugeFilledArc`, `GaugeHead`), порядок двух `.animation(_:value:)` (пружина при смене задачи важнее шага), `@MainActor`-протокол стиля и `AnyOrbitGaugeStyle`, `Canvas` с методом вью внутри (Swift 6), `contentTransition(.numericText(value:))`, `.position` в `ZStack` внутри `GeometryReader` | `Gauge/*`, `HomeGauge` | при первой сборке; глазами проверить на телефоне шов градиента у начала дуги и отражение |
| Рискованные места 2.2: `@Entry` с `(any FocusSessionService)?`, `@Observable` + `@MainActor` класс за протоколом, `TimelineView` внутри `Button`, `.containerRelativeFrame` в `ScrollView`, `#Predicate` с `isAllDay == false` в `DebugDataStore` | `FocusSessionService`, `HomeHeader`, `HomeGaugePlaceholder`, `DebugDataStore` | при первой сборке |
| Рискованные места 2.1: `UNUserNotificationCenter.notificationSettings()` под Swift 6 (Sendable), `sensoryFeedback(trigger:)` с замыканием, `.push(from:)`-переход, `MeshGradient(smoothsColors:)` | `PermissionServices`, `OnboardingAIPage`, `OnboardingView`, `AnimatedMeshBackground` | при первой сборке |
| Проверка API-ключа — заглушка без сети (`StubAIKeyValidator`: только форма ключа / адреса) | `AIKeyValidator.swift`, `OnboardingModel` | 5.2 (настоящая проверка через адаптер; заменить в `OnboardingModel.init` и в Настройках → ИИ) |
| «Экранное время» в онбординге — `DeferredPermissionService` (флаг `screenTimeRequested`) | `PermissionServices.live()` | 7.6: `AuthorizationCenter.requestAuthorization(for: .individual)`; при флаге спросить сразу |
| «Быстрые команды фокуса» — инструкция + `DeferredPermissionService` (флаг `focusShortcutsRequested`), имена команд в тексте фиксированы | `PermissionServices.live()`, `FocusShortcutsGuideSheet` | 7.1 (имена из `AppSettings.focusShortcutOn/OffName`, запуск команд) |
| Огонёк простой (один оранжевый уровень, без трещины и уровней §9) | `StreakFlameView`, `FlameTokens` | 4.6 (меняется только реализация вью) |
| «Повторить онбординг» в настройках нет (сбросить `onboardingCompleted`) | `SettingsView` | 6.1 («О приложении») |
| Рискованные места новых API: `Glass` / `.glassEffect`, `.buttonStyle(.glass)`, `Tab(value:)`, `symbolVariants`, шаблон ScreenTimeReport под Swift 6, `#Predicate` в `DayMaintenance` | `ThemedSurface`, `GlassButton`, `TabIcon`, `OrbitScreenTimeReport`, `DayMaintenance` | при первой сборке (перед 2.2), позже 8.4 |
| «Вся история» тепловой карты — заглушка | `HomeHeatmap` | этап 4 (статистика) |
| «Спросить ИИ» — алгоритм, не ИИ | `AlgorithmicSlotAdvisor` | 5.9 |
| Новая задача — только разовая; повторы, шаблоны и напоминания по-настоящему (уведомления) — позже | `NewTaskSheet`, `NewTaskStore` | этапы шаблонов и уведомлений |
| Рискованные места 2.7: `#Predicate` по датам в `HomeHeatmap`, `onGeometryChange` (iOS 18+), `ColorPicker` → `UIColor.getRed` для свойских цветов вне sRGB, лист поверх листа (категория и пересечение из «Новой задачи»), `confirmationDialog` внутри листа | `HomeHeatmap`, `CategoryEditorSheet` (бывший `NewCategorySheet`), `NewTaskSheet`, `TaskConflictSheet` | при первой сборке; руками: создать задачу с пересечением и пройти все варианты, новую категорию с дублем названия, тепловую карту на светлой и тёмной |
| Рискованные места 2.6: свайп `DragGesture` внутри `ScrollView` (конфликт с прокруткой, `simultaneousGesture`), `contextMenu` + свайп на одной строке, `sensoryFeedback` с несколькими триггерами, `Task.sleep` для удержания 0.4 с при быстрых повторных тапах, сохранение `modelContext` на каждую отметку | `TaskRow`, `HomeTaskList`, `HomeView` | при первой сборке; руками: свайпы в обе стороны, меню, лист «Частично», уезд вниз, +1 в шапке и обратно |
| Тап по задаче открывает лист деталей только для просмотра и смены статуса; редактирование задачи — позже | `TaskDetailSheet` | этап редактора задач |
| Сервис фокуса — заглушка в памяти (`InMemoryFocusService`): нет записи `FocusSession`, паузы, Live Activity, Быстрых команд; после перезапуска сессия теряется | `Features/Focus/FocusSessionService.swift`, `OrbitApp` | 7.1 (новая реализация `FocusSessionService`, интерфейс и места вызова не меняются) |
| Экранное время на главной — только ручной ввод и то, что лежит в `ScreenTimeDay` (авто пишет только DEBUG-генератор); нет проверки entitlement / скрытия авто | `ScreenTimeCard`, `ScreenTimeDay` | 7.7 (авто-подсчёт), 7.6 (разрешение) |
| Выбор стиля прогресс-бара — только временный DEBUG-переключатель (в релизе стиль не сменить) | `DebugView.gaugeSection` | 6.3 (превью 5 стилей в настройках; переключатель из DEBUG убрать) |
| `StreakEngine` не подключён к жизни приложения: никто не вызывает `evaluate`/`refresh` и не пишет в `StreakStateRecord` | `DayMaintenance`, `StreakStateRecord` | 2.6 — сделано (пересчёт в шапке + полночь в `DayMaintenance`); остаётся UI восстановителя — 4.7 |
| Тап по разовой задаче на шкале календаря ничего не открывает (только экземпляры шаблона); правка всех полей задачи — позже | `ScheduleCalendarView` | 3.5+ |
| Рискованные места 3.1: `scrollPosition(id:)` + `.paging` на 521 странице недель, `ScrollPosition` / `onScrollGeometryChange` (iOS 18) вместе с `MagnifyGesture` на шкале, `#Predicate` по диапазону дат при смене недели / месяца, `TimelineView(.everyMinute)` над всем экраном | `ScheduleWeekStrip`, `ScheduleTimeline`, `ScheduleCalendarView`, `ScheduleView` | при первой сборке; руками: свайп недель, месяц, pinch, автоскролл, линия «сейчас», пересечения колонками, «+» на другой день |
| Рискованные места 3.2: `UIGestureRecognizerRepresentable` (iOS 18) внутри `ScrollView` вместе с `MagnifyGesture` на содержимом; автопрокрутка через `ScrollPosition.scrollTo(y:)` по таймеру, пока держат блок; перенос сохраняется до листа «Пересечение» (лист не закрывается свайпом, выбор обязателен); `sensoryFeedback` с замыканием | `ScheduleTimeline`, `TimelinePressGesture`, `ScheduleCalendarView` | при первой сборке; руками: долгое нажатие не мешает скроллу и pinch, протяжка вверх и вниз, перенос к краю экрана, растяжение короткого блока, пересечение и «Вернуть как было», прошлый день, VoiceOver |
| Рискованные места 3.3: `#Predicate` с опциональным `templateID`; лист экземпляра закрывается, и только в `onDismiss` открывается «Пересечение»; `.task(id:)` с генерацией при каждой смене недели; `@Query` с фильтром по `taskID` в листе экземпляра | `TemplateStore`, `ScheduleCalendarView`, `TemplateInstanceSheet` | при первой сборке; руками: создать шаблон на Пн/Ср, изменить время — прошлое и выполненное не меняются; пропустить / отменить / вернуть день; изменить только день и потом шаблон; выключить и удалить шаблон; перенос в «Моей неделе» |
| Рискованные места 3.5: `confirmationDialog` с переменным числом кнопок через `presenting:`, `.onMove` + `EditButton` в `List` с `@Query`, `swipeActions` без `.destructive`, `interactiveDismissDisabled` в листе поверх листа | `CategoryListView`, `CategoryDeletionDialog`, `CategoryEditorSheet` | при первой сборке; руками: Настройки → «Категории и порядок»: перетащить категорию и проверить порядок в листе задачи; переименовать и сменить цвет (задачи на шкале перекрашиваются); удалить пустую; удалить с задачами через «Перенести в…» и через «без категории» |
| Диаграммы, категории, тепловая карта посчитаны, но не показаны (на экране пока только кольца) | `Data/Services/Stats` | 4.3–4.6 |
| Расчёты статистики собирают все задачи в памяти; при истории в годы может понадобиться выборка по периоду или кэш | `StatsCalculator`, `CategoryStatsBuilder` | при тормозах на экране 4.2: грузить задачи только за период (+ история 12 недель для подробностей) |
| Вход в «Категории» пока из временных «Настроек» | `SettingsView` | 6.1: группа «Категории» в настройках (§11) |
| Рискованные места 3.4: вложенный лист «Пересечение» поверх листа шаблона и `confirmationDialog` внутри листа; `ConflictContext.Kind` с `TemplateDraft` внутри (`Hashable` для `.sheet(item:)`); временный id нового шаблона до выбора в листе | `TaskConflictSheet`, `TemplateSheet`, `WeekTemplateView`, `TemplateStore` | при первой сборке; руками: новая задача поверх существующей — все 5 вариантов; «Спросить ИИ» и тап по окну; перенос на шкале в занятое время и «Отменить перенесённую»; шаблон Пн/Ср поверх другого шаблона Ср; задача через полночь вчера |
| Вкладка «Статистика»: есть верх и кольца, нет диаграммы, категорий и остальных блоков | `StatsView` | 4.3–4.7 |
| Вкладка «ИИ» — заглушка; папка `AI/` пустая; хранилища ключей в Keychain нет (есть только `AppGroup.keychainGroup`) | `ChatView`, `Orbit/AI/` | 5.1 (Keychain, провайдеры), 5.4 (интерфейс) |
| Формат `attachmentsJSON` / `toolCallsJSON` / `actionCardsJSON` в `ChatMessage` не определён | `Models.swift` | 5.4–5.8 |
| Настройки — только язык, режим и темы | `SettingsView` | 6.1 (структура), 6.2 (темы и редактор) |
| `AppSettings` зеркалируется в App Group только частично (режим, темы, язык) | `RootView.syncSettings`, `SharedDefaultsKey` | 6.1 |
| `ChartStyleKind` / `SeasonalEffectKind` — только перечисления; выбора стиля прогресс-бара в настройках нет (берётся `AppSettings.gaugeStyle`, по умолчанию «Ореол») | `SettingsEnums.swift`, `SettingsView` | 4.3 / 6.4–6.5; превью 5 стилей в настройках — 6.3 |
| Звуки — заглушка `SilentSoundPlayer` (только лог), папка `Resources/Sounds/` пустая; тумблер/громкость настроек не учитываются | `System/Sound/SoundPlayer.swift`, `OrbitApp` | 6.6 (`AVAudioPlayer`, `.ambient`, фолбэк на системные звуки) |
| Виджет-заглушка | `OrbitWidgetsBundle.swift` | 7.3–7.5 |
| ScreenTimeReport — только сумма, без темы | `OrbitScreenTimeReport.swift` | 7.6 |
| ScreenTimeMonitor пустой | `OrbitDeviceActivityMonitor.swift` | 7.7 |
| `PlaceholderScreen` и ключи `placeholder.*` в каталоге | `Components/PlaceholderScreen.swift` | удалить, когда последняя вкладка наполнится (не позже 6.1) |
| Иконки таббара — SF Symbols | `TabIcon` | по готовности своих иконок (меняется только `TabIcon`), не позже 8.1 |
| Иконка приложения пустая (AppIcon без картинок) | `Assets.xcassets/AppIcon.appiconset` | владелец положит файлы; проверить в 8.4 |
| `Config.xcconfig` (Google Client ID) не существует, в `.gitignore` уже есть | — | 6.8 |

---

## Текущий подэтап

**4.2 Верх, кольца, переключатель метрики** (§6.1–6.3): готово, ждёт сборки в Xcode.

- [x] Сегмент «День | Неделя | Месяц» на всю ширину, строка `‹ период ›`, стрелки и свайп, вперёд не дальше текущего
- [x] Тройные кольца: 360°, 22 pt, зазор 4 pt, скруглённые концы, градиент по ходу, второй круг с тенью головы
- [x] Телефон сверх лимита: второй круг красно-оранжевый, значение в легенде тем же предупреждающим цветом
- [x] Легенда: цвет, название, `62%` / `3 ч 12 / 4 ч` / `2 ч 30 / 3 ч`, «—» без данных
- [x] Переключатель метрики: +30 % толщины и ярче, остальные 0.3, spring 0.45 с (без анимации при Reduce Motion)
- [x] VoiceOver: название и значение каждого кольца, выбранное помечено
- [x] Превью: светлая, тёмная, пустая
- [x] Тесты (`StatsPresentationTests`, 6)
- [x] PROGRESS.md
- [ ] Коммит: в среде нет git, у себя: `git add -A && git commit -m "4.2: верх статистики и кольца"`

Следующий: **4.3** (диаграмма и 3 стиля, §6.4, §10.2). Перед ним обязательно сборка: `xcodegen generate`, `⌘B`, `⌘U`.
