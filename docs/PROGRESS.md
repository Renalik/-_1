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
- `DomainEnums.swift` — `TaskStatus`, `TaskSourceKind`, `TemplateOverrideAction`, `ScreenTimeSource`, `ChatRole`, `AISuggestionStatus`, `PausedInterval`, `PartialPercent`.
- `SettingsEnums.swift` — `AppearanceMode`, `AppLanguage`, `GaugeStyleKind`, `ChartStyleKind`, `HeatmapCellShape`, `SeasonalEffectKind`.

### Данные: хранение (`Orbit/Data/Persistence/`)
- `OrbitModelContainer.swift` — `OrbitModelContainer.make()` / `.memory()`: схема, база в App Group, фолбэк локально / в память.
- `DataBootstrap.swift` — `DataBootstrap`: синглтоны `settings(in:)`, `streak(in:)`, 5 стартовых категорий (один раз).
- `DayMaintenance.swift` — `DayMaintenance.run(in:)`: пометка `missed` + генерация экземпляров шаблона на 14 дней.

### Данные: чистые сервисы (`Orbit/Data/Services/`, без SwiftData, с тестами)
- `OrbitCalendar.swift` — `OrbitCalendar`: неделя с Пн, начало дня, минуты дня, `make(y,m,d,h,min)`.
- `DayProgressCalculator.swift` — `DayProgressCalculator` + `TaskScoreInput`, `DayOutcome`: процент дня, счётчики, уровень тепловой карты.
- `TemplateTaskGenerator.swift` — `TemplateTaskGenerator` + `TemplateSpec`, `OverrideSpec`, `GeneratedTask`, `TemplateDayKey`: экземпляры шаблона с overrides, без дублей.
- `MissedTaskMarker.swift` — `MissedTaskMarker` + `MissedCheckInput`: какие задачи пометить `missed`, следующий запуск.
- `StreakEngine.swift` — `StreakEngine` + `StreakSnapshot`, `StreakRules` (порог 50–100), `StreakEvent`, `StreakError`: подсчёт дня, поломка, восстановители.

### Дизайн-система (`Orbit/DesignSystem/`)
- `Theme/Theme.swift` — `Theme` (все поля §2.3, мягкое декодирование), `ThemeBackground`, `SurfaceStyle`, `ThemeFont`, `CheckboxColors`, `BlockID`.
- `Theme/BuiltInThemes.swift` — `BuiltInThemes`: 10 светлых + 10 тёмных, `defaultLightID` / `defaultDarkID`.
- `Theme/HexColor.swift` — `HexColor`: hex ↔ цвет, квантование до 8 бит, смешивание.
- `Theme/Theme+SwiftUI.swift` — `HexColor.color`, `Theme.fontDesign`, `EnvironmentValues.theme` (`@Environment(\.theme)`).
- `Tokens/Tokens.swift` — `Spacing`, `Sizes`, `Motion` (spring, reduce motion), `Opacity`, `FlameTokens` (цвета огонька).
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
- `Components/PlaceholderScreen.swift` — `PlaceholderScreen`: временный экран вкладки (удалить, когда вкладки наполнятся).

### Экраны (`Orbit/Features/`)
- `Home/HomeView.swift` — `HomeView` (таймлайн раз в минуту, часы `AppClock`, смена дня) и `HomeContent` (запросы дня, порядок блоков §4, листы); `HomePreviewData` (DEBUG) — база для превью.
- `Home/HomeHeader.swift` — `HomeHeader` (§4.1), `FocusHeaderButton` (круг `scope` ↔ капсула с временем, тап — стоп), `PulsingDot`, `StreakBadge`.
- `Home/HomeGauge.swift` — `HomeGauge`: прогресс-бар на главной (72 % ширины), свой `TimelineView` по `refreshInterval`, стиль из `AppSettings.gaugeStyle`, «100 % дня» (вспышка, хаптика, звук); `TaskItem.gaugeInput(category:)`.
- `Home/HomePairedBlocks.swift` — «Статистика» (мини-строка + микро-полоска → вкладка) и «Новая задача» (→ лист), равной высоты.
- `Home/ScreenTimeCard.swift` — `ScreenTimeCard` (§4.4) и `ScreenTimeSheet` (барабан 0–23 / 0–59, «Сохранить», «Сбросить на авто»).
- `Home/NewTaskSheet.swift` — пустой лист «Новая задача» (наполнение — 2.7).
- `Focus/FocusSessionService.swift` — протокол `FocusSessionService` (`active`, `start`, `stop`), заглушка `InMemoryFocusService`, `EnvironmentValues.focusService`.
- `Debug/DebugView.swift` (DEBUG) — отладочный экран: сгенерировать / очистить данные, сдвиг «сейчас» (на текущую задачу, перед следующей, вернуть), временный переключатель стиля прогресс-бара (пишет `AppSettings.gaugeStyle`) и проверочная дуга (±10 %, «0 → 72 %», «100 %»). Вход — Настройки → «Отладка».
- `Schedule/ScheduleView.swift`, `Stats/StatsView.swift`, `Chat/ChatView.swift` — заглушки на `PlaceholderScreen`.
- `Settings/SettingsView.swift` — временные настройки: язык, режим, галереи светлых/тёмных тем.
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
- **(2.3) Протокол стиля называется `OrbitGaugeStyle`**, а не `GaugeStyle`: иначе он затеняет `SwiftUI.GaugeStyle` во всём модуле. Стиль рисует только дугу; подписи, анимация значения, вспышка «100 %» и VoiceOver — общие в `GaugeView`. Новый стиль = тип + строка в `GaugeStyleKind.style`; главная не меняется. Пока «Стекло», «Деления», «Неон», «Сегменты» показываются «Ореолом».
- **(2.3) Четвёртый режим «итог дня»:** задачи есть, но нет ни текущей, ни следующей (вечер или только задачи без времени) — дуга и центр как у «следующей» (% дня, «выполнено / осталось»), под процентами «Больше задач сегодня нет».
- **(2.3) Текущая задача** — только `pending` со временем, `start ≤ now < end` (отмеченную досрочно не показываем); из пересекающихся — начавшаяся позже, при равенстве — раньше заканчивающаяся. Та же задача привязывается к фокусу (`HomeContent.currentTaskID`). Следующая — ближайшая `pending` со временем после `now`.
- **(2.3) Числа:** % задачи округляется вниз (100 % только в конце), % дня — как в §3. «Прошло» — вниз по минутам, «осталось» — вверх (в сумме длительность). «Через N мин» — вверх, минимум 1, длиннее часа — «1 ч 5 мин». «Осталось» в режимах дня — число `pending`; частичные и пропущенные не входят ни в «выполнено», ни в «осталось». «Свободный день» — нет задач, кроме отменённых.
- **(2.3) Обновление по времени:** у `HomeGauge` свой `TimelineView`: у задачи раз в длительность/200 (1…30 с, чтобы процент шёл по одному), в режимах дня — раз в 30 с. Шаг по времени — `easeOut 0.6 с` (не непрерывная линейная анимация: размытые слои не перерисовываются постоянно), смена задачи/режима — пружина (`Motion.gaugeChange`). При «Уменьшении движения» шаг без анимации, смена — короткий fade, цифры — `.opacity` вместо `numericText`, нет пульса головы, «дыхания» свечения и частиц.
- **(2.3) Градиент «Ореола» растянут на заполненную часть** (в начале `ringTasks[0]`, у головы `ringTasks[1]`) — виден целиком при любом прогрессе. Дуга рисуется с плоскими концами + круглые концы отдельными кругами своего цвета и от 0° с поворотом на 135° (у `AngularGradient` нет перехода через 360° и неопределённого цвета у начала).
- **(2.3) Отражение под дугой** — перевёрнутая и сжатая по высоте (×0.35) копия заполнения, blur 40, 15 %; выходит за квадрат вниз, под блоки «Статистика» / «Новая задача».
- **(2.3) Пульс головы** — 1 → 1.25 → 1 за 1.6 с (весь цикл), косинус через `TimelineView` только у точки. «Свободный день» — пустой трек + «дышащее» свечение цвета заполнения (14–30 %, 4 с).
- **(2.3) «100 % дня» празднуется при переходе процента дня к 100** во время показа (не при каждом открытии уже закрытого дня): вспышка + `sensoryFeedback(.success)` + `AppSound.complete`. В энергосбережении постоянные анимации (пульс, свечение) стоят; вспышка короткая и остаётся.
- **(2.4) Размер процентов — от стиля:** в протоколе `percentScale` (по умолчанию 1); «Деления» — SF Mono (`.monospaced`) ×1.3 ≈ 73 pt («очень крупно»). Главная не менялась.
- **(2.4) «Стекло» всегда стеклянное**, даже если блоки темы — сплошная заливка (стиль и есть стекло). Тонировка — `glassTint` темы, как у карточек. Трубка — `Color.clear` с `.glassEffect(_, in: GaugeTubeShape)`; жидкость лежит поверх стекла (ширина 20 pt, зазор 4 pt), поверх неё — свой блик у внешнего края (сверху ярче, к низу исчезает): так жидкость выглядит налитой внутрь.
- **(2.4) «Долив»:** любое изменение прогресса у «Стекла» идёт пружиной `Motion.gaugePour` (0.55 / 0.62, лёгкий перелив) — и ход времени, и смена задачи; подменяется через `.transaction(value:)` внутри стиля. Без анимации и при «Уменьшении движения» решает контейнер.
- **(2.4) Волна** — одна синусоида на ширину жидкости, сдвиг вдоль дуги ±2 pt, полный пробег за 1.4 с, кадр в кадр (`TimelineView(.animation)`). При «Уменьшении движения» и в энергосбережении застывает (форма остаётся). Дно у начала круглое (круг цвета начала, как у «Ореола»).
- **(2.4) Пузырёк** — только при росте прогресса, не чаще раза в 1.2 с (иначе у коротких задач, где процент растёт раз в секунду, будет газировка); рождается в жидкости в 7° позади головы, всплывает к внешнему краю, лопается за 0.9 с. Нет при «Уменьшении движения», энергосбережении и в свободный день.
- **(2.4) Свободный день:** у «Стекла» — «дышащее» свечение под трубкой (стекло его преломляет); у «Делений» — все деления мягко «дышат» цветом заполнения. Общая функция — `GaugeFreeDayGlow.breathingOpacity`.
- **(2.4) Градиент «Делений» закреплён за дугой** (деление на 30 % всегда одного цвета), а не растянут на заполненную часть, как у «Ореола»: иначе цвета «переезжали» бы, пока деления загораются по одному.
- **(2.4) 54 деления по всей дуге** (первое на 135°, последнее на 405°). Маркеры — ближайшие деления не дальше четверти (0, 13, 26, 39, 53), чтобы маркер загорался ровно на 25 / 50 / 75 %. Горит всё, до чего дошёл прогресс; любое значение > 0 зажигает первое; текущее — последнее горящее. Деления выровнены по внешнему краю: обычные 14 pt внутрь, текущее 22 pt.
- **(2.4) Зажигание:** при росте первое деление — сразу, дальше по одному через 15 мс, каждое разгорается за 0.12 с; при уменьшении гаснут так же, с конца (ТЗ говорит только про рост — симметрично, чтобы не было скачка). При первом показе деления зажигаются от нуля. Новая цель посреди зажигания — от того, что горит сейчас. При «Уменьшении движения» — сразу. Покадровая перерисовка только пока идёт зажигание (потом `TimelineView` на паузе).
- **(2.4) DEBUG-переключатель** пишет настоящую настройку `AppSettings.gaugeStyle` (главная меняется сразу); в нём только готовые стили («Неон» и «Сегменты» добавит 2.5). Проверочная дуга — режим «итог дня» с процентом от кнопок, празднует переход к 100 %.
- **(2.3) Звуки — протокол `SoundPlaying`** в окружении (`\.soundPlayer`), `OrbitApp` создаёт `SilentSoundPlayer`. Тумблер и громкость из настроек будет учитывать настоящий менеджер (6.6).

---

## Заглушки и долги

| Что | Где сейчас | Заменить в |
|---|---|---|
| **Сборка под iOS ни разу не запускалась** (этапы 1, 2.1–2.4 делались без Xcode). `DataLayerTests`, `OnboardingModelTests`, `DebugDataStoreTests` и все вью не компилировались под iOS. Чистые типы проверены Swift 6.1.2 на Linux (79 тестов логики зелёные) | весь проект | **перед 2.5**: `xcodegen generate` → `⌘B` → `⌘U`, починить ошибки |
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
| Стили «Неон», «Сегменты» показываются «Ореолом» | `GaugeStyleKind.style` | 2.5 |
| Лист «Новая задача» пустой | `NewTaskSheet` | 2.7 |
| Задачи дня и тепловая карта на главной не сделаны | `HomeContent` (место после `ScreenTimeCard`) | 2.6 / 2.7 |
| Сервис фокуса — заглушка в памяти (`InMemoryFocusService`): нет записи `FocusSession`, паузы, Live Activity, Быстрых команд; после перезапуска сессия теряется | `Features/Focus/FocusSessionService.swift`, `OrbitApp` | 7.1 (новая реализация `FocusSessionService`, интерфейс и места вызова не меняются) |
| Экранное время на главной — только ручной ввод и то, что лежит в `ScreenTimeDay` (авто пишет только DEBUG-генератор); нет проверки entitlement / скрытия авто | `ScreenTimeCard`, `ScreenTimeDay` | 7.7 (авто-подсчёт), 7.6 (разрешение) |
| Выбор стиля прогресс-бара — только временный DEBUG-переключатель (в релизе стиль не сменить) | `DebugView.gaugeSection` | 6.3 (превью 5 стилей в настройках; переключатель из DEBUG убрать) |
| `StreakEngine` не подключён к жизни приложения: никто не вызывает `evaluate`/`refresh` и не пишет в `StreakStateRecord` | `DayMaintenance`, `StreakStateRecord` | 2.6 (пересчёт при отметке задач), полночь — в `DayMaintenance`; UI восстановителя — 4.7 |
| Вкладка «Расписание» — заглушка | `ScheduleView` | 3.1–3.5 |
| Вкладка «Статистика» — заглушка | `StatsView` | 4.2–4.7 |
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

_(пусто)_
