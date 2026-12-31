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
- `Components/PlaceholderScreen.swift` — `PlaceholderScreen`: временный экран вкладки (удалить, когда вкладки наполнятся).

### Экраны (`Orbit/Features/`)
- `Home/HomePlaceholderView.swift` — временная витрина дизайн-системы вместо главной.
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
- `Orbit/Resources/Localizable.xcstrings` — String Catalog ru + en, семантические ключи (140 ключей).

### Данные: прочее
- `Orbit/Data/Services/DurationParts.swift` — `DurationParts`: минуты ↔ часы/минуты с шагом и пределом (барабаны).

### Расширения
- `OrbitWidgets/OrbitWidgetsBundle.swift` — `OrbitWidgetsBundle` с одним виджетом-заглушкой; общий код подключён через `project.yml`.
- `OrbitScreenTimeReport/OrbitScreenTimeReport.swift` — минимальный `DeviceActivityReportExtension` («всего за период»).
- `OrbitScreenTimeMonitor/OrbitDeviceActivityMonitor.swift` — пустой `DeviceActivityMonitor`.

### Тесты (`OrbitTests/`)
- `TestSupport.swift` — `testCalendar` (Europe/Moscow) и `day(y,m,d,h,min)`.
- `DayProgressCalculatorTests`, `TemplateTaskGeneratorTests`, `MissedTaskMarkerTests`, `StreakEngineTests`, `ThemeTests`, `DataLayerTests` (SwiftData в памяти).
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
- **(2.1) Разрешения-заглушки** («Экранное время», «Быстрые команды») ставят флаг в App Group (`SharedDefaultsKey.screenTimeRequested` / `focusShortcutsRequested`) и показывают «Включим позже»; настоящие реализации должны прочитать флаг и спросить сами. В App Group зеркалируются также `phoneLimitMinutes` и `focusGoalMinutes`.

---

## Заглушки и долги

| Что | Где сейчас | Заменить в |
|---|---|---|
| **Сборка под iOS ни разу не запускалась** (этапы 1 и 2.1 делались без Xcode). `DataLayerTests`, `OnboardingModelTests` и все вью не компилировались под iOS. Чистые типы 2.1 проверены swiftc 6.1 на Linux | весь проект | **перед 2.2**: `xcodegen generate` → `⌘B` → `⌘U`, починить ошибки |
| Рискованные места 2.1: `UNUserNotificationCenter.notificationSettings()` под Swift 6 (Sendable), `sensoryFeedback(trigger:)` с замыканием, `.push(from:)`-переход, `MeshGradient(smoothsColors:)` | `PermissionServices`, `OnboardingAIPage`, `OnboardingView`, `AnimatedMeshBackground` | при первой сборке |
| Проверка API-ключа — заглушка без сети (`StubAIKeyValidator`: только форма ключа / адреса) | `AIKeyValidator.swift`, `OnboardingModel` | 5.2 (настоящая проверка через адаптер; заменить в `OnboardingModel.init` и в Настройках → ИИ) |
| «Экранное время» в онбординге — `DeferredPermissionService` (флаг `screenTimeRequested`) | `PermissionServices.live()` | 7.6: `AuthorizationCenter.requestAuthorization(for: .individual)`; при флаге спросить сразу |
| «Быстрые команды фокуса» — инструкция + `DeferredPermissionService` (флаг `focusShortcutsRequested`), имена команд в тексте фиксированы | `PermissionServices.live()`, `FocusShortcutsGuideSheet` | 7.1 (имена из `AppSettings.focusShortcutOn/OffName`, запуск команд) |
| Огонёк простой (один оранжевый уровень, без трещины и уровней §9) | `StreakFlameView`, `FlameTokens` | 4.6 (меняется только реализация вью) |
| «Повторить онбординг» в настройках нет (сбросить `onboardingCompleted`) | `SettingsView` | 6.1 («О приложении») |
| Рискованные места новых API: `Glass` / `.glassEffect`, `.buttonStyle(.glass)`, `Tab(value:)`, `symbolVariants`, шаблон ScreenTimeReport под Swift 6, `#Predicate` в `DayMaintenance` | `ThemedSurface`, `GlassButton`, `TabIcon`, `OrbitScreenTimeReport`, `DayMaintenance` | при первой сборке (перед 2.2), позже 8.4 |
| Главная — витрина дизайн-системы | `HomePlaceholderView` | 2.2–2.7 |
| `StreakEngine` не подключён к жизни приложения: никто не вызывает `evaluate`/`refresh` и не пишет в `StreakStateRecord` | `DayMaintenance`, `StreakStateRecord` | 2.6 (пересчёт при отметке задач), полночь — в `DayMaintenance`; UI восстановителя — 4.7 |
| Вкладка «Расписание» — заглушка | `ScheduleView` | 3.1–3.5 |
| Вкладка «Статистика» — заглушка | `StatsView` | 4.2–4.7 |
| Вкладка «ИИ» — заглушка; папка `AI/` пустая; хранилища ключей в Keychain нет (есть только `AppGroup.keychainGroup`) | `ChatView`, `Orbit/AI/` | 5.1 (Keychain, провайдеры), 5.4 (интерфейс) |
| Формат `attachmentsJSON` / `toolCallsJSON` / `actionCardsJSON` в `ChatMessage` не определён | `Models.swift` | 5.4–5.8 |
| Настройки — только язык, режим и темы | `SettingsView` | 6.1 (структура), 6.2 (темы и редактор) |
| `AppSettings` зеркалируется в App Group только частично (режим, темы, язык) | `RootView.syncSettings`, `SharedDefaultsKey` | 6.1 |
| `GaugeStyleKind` / `ChartStyleKind` / `SeasonalEffectKind` — только перечисления | `SettingsEnums.swift` | 2.3–2.5 / 4.3 / 6.4–6.5 |
| Звуков нет, папка `Resources/Sounds/` пустая | — | заглушка менеджера в 2.3, настоящий в 6.6 |
| Режим фокуса не сделан | `Features/Focus/` | заглушка сервиса в 2.2, настоящий в 7.1 |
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
