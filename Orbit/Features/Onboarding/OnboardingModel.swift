import Foundation
import SwiftData
import Observation

/// Черновик онбординга и переходы между экранами (§13).
/// Всё записывается в базу одним шагом в `complete(in:)` — по «Начать» или «Пропустить».
@MainActor
@Observable
final class OnboardingModel {

    enum KeyCheckState: Equatable {
        case idle
        case checking
        case finished(AIKeyCheckResult)
    }

    enum ThemeSegment: Hashable, CaseIterable {
        case light, dark
        var titleKey: String { self == .light ? "onboarding.theme.segment.light" : "onboarding.theme.segment.dark" }
    }

    // MARK: Навигация

    private(set) var page: OnboardingPage = .name
    /// Направление последнего перехода — для анимации.
    private(set) var movingForward = true

    // MARK: Экран 1

    var name = ""
    var canProceedFromName: Bool { OnboardingRules.isValidName(name) }

    /// «Далее» на текущем экране.
    var canProceed: Bool { page == .name ? canProceedFromName : true }

    // MARK: Экран 2

    var themeSegment: ThemeSegment = .light

    // MARK: Экран 3

    var providerQuery = ""
    var selectedProviderID: String? {
        didSet { if oldValue != selectedProviderID { keyCheck = .idle } }
    }
    var apiKey = "" {
        didSet { if oldValue != apiKey { keyCheck = .idle } }
    }
    var customBaseURL = "" {
        didSet { if oldValue != customBaseURL { keyCheck = .idle } }
    }
    private(set) var keyCheck: KeyCheckState = .idle

    var selectedPreset: AIProviderPreset? { selectedProviderID.flatMap(AIProviderCatalog.preset(id:)) }

    func filteredProviders(customTitle: String) -> [AIProviderPreset] {
        AIProviderCatalog.search(providerQuery, customTitle: customTitle)
    }

    var canCheckKey: Bool {
        guard let preset = selectedPreset, keyCheck != .checking else { return false }
        let hasKey = !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasURL = !customBaseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        // У «Своего» (Ollama, LM Studio) ключ бывает не нужен — достаточно адреса.
        return preset.isCustom ? hasURL : hasKey
    }

    // MARK: Экран 4

    var threshold: Int = OnboardingRules.defaultThreshold

    // MARK: Экран 5

    var phoneLimitMinutes: Int = OnboardingRules.defaultPhoneLimitMinutes
    var focusGoalMinutes: Int = OnboardingRules.defaultFocusGoalMinutes
    private(set) var permissions: [PermissionKind: PermissionState] = [:]
    private(set) var requestingPermission: PermissionKind?

    func state(of kind: PermissionKind) -> PermissionState { permissions[kind] ?? .notDetermined }

    // MARK: Завершение

    private(set) var isFinishing = false

    // MARK: Зависимости

    @ObservationIgnored private let keyStore: any APIKeyStoring
    @ObservationIgnored private let keyValidator: any AIKeyValidating
    @ObservationIgnored private let permissionServices: [PermissionKind: any PermissionService]
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var keyCheckTask: Task<Void, Never>?

    init(keyStore: any APIKeyStoring = KeychainAPIKeyStore(),
         keyValidator: any AIKeyValidating = StubAIKeyValidator(),
         permissionServices: [PermissionKind: any PermissionService]? = nil,
         defaults: UserDefaults = AppGroup.defaults,
         startPage: OnboardingPage = .name) {
        self.keyStore = keyStore
        self.keyValidator = keyValidator
        self.permissionServices = permissionServices ?? PermissionServices.live()
        self.defaults = defaults
        self.page = startPage
    }

    // MARK: Переходы

    func goNext() {
        guard canProceed, let next = page.next else { return }
        movingForward = true
        page = next
    }

    func goBack() {
        guard let previous = page.previous else { return }
        movingForward = false
        page = previous
    }

    // MARK: ИИ

    func selectProvider(_ preset: AIProviderPreset) {
        selectedProviderID = selectedProviderID == preset.id ? nil : preset.id
    }

    /// Запускает проверку ключа. Возвращает задачу, чтобы тесты могли её дождаться.
    @discardableResult
    func checkKey() -> Task<Void, Never>? {
        guard canCheckKey, let preset = selectedPreset else { return nil }
        keyCheckTask?.cancel()
        keyCheck = .checking
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let baseURL = preset.isCustom ? customBaseURL.trimmingCharacters(in: .whitespacesAndNewlines) : preset.baseURL
        let validator = keyValidator
        keyCheckTask = Task { [weak self] in
            let result = await validator.validate(key: key, preset: preset, baseURL: baseURL)
            guard !Task.isCancelled else { return }
            self?.keyCheck = .finished(result)
        }
        return keyCheckTask
    }

    // MARK: Разрешения

    func refreshPermissions() async {
        for kind in PermissionKind.allCases {
            if let service = permissionServices[kind] {
                permissions[kind] = await service.currentState()
            }
        }
    }

    func request(_ kind: PermissionKind) async {
        guard let service = permissionServices[kind], requestingPermission == nil else { return }
        requestingPermission = kind
        permissions[kind] = await service.request()
        requestingPermission = nil
    }

    // MARK: Запись

    func beginFinishing() { isFinishing = true }

    /// Записать выбор в `AppSettings`, провайдера — в `AIProviderConfig`, ключ — в Keychain,
    /// зеркало для виджетов — в App Group. Ставит `onboardingCompleted = true`.
    func complete(in context: ModelContext) {
        let settings = DataBootstrap.settings(in: context)
        let cleanName = OnboardingRules.normalizedName(name)
        let cleanThreshold = OnboardingRules.snappedThreshold(Double(threshold))

        settings.userName = cleanName
        settings.streakThreshold = cleanThreshold
        settings.phoneLimitMinutes = max(phoneLimitMinutes, 0)
        settings.focusGoalMinutes = max(focusGoalMinutes, 0)
        if let preset = selectedPreset {
            saveProvider(preset, settings: settings, in: context)
        }
        settings.onboardingCompleted = true
        try? context.save()

        defaults.set(cleanName, forKey: SharedDefaultsKey.userName)
        defaults.set(cleanThreshold, forKey: SharedDefaultsKey.streakThreshold)
        defaults.set(settings.phoneLimitMinutes, forKey: SharedDefaultsKey.phoneLimitMinutes)
        defaults.set(settings.focusGoalMinutes, forKey: SharedDefaultsKey.focusGoalMinutes)
    }

    private func saveProvider(_ preset: AIProviderPreset, settings: AppSettings, in context: ModelContext) {
        let providerID = preset.id
        let baseURL = preset.isCustom ? customBaseURL.trimmingCharacters(in: .whitespacesAndNewlines) : preset.baseURL
        let descriptor = FetchDescriptor<AIProviderConfig>(predicate: #Predicate { $0.id == providerID })
        let config: AIProviderConfig
        if let existing = try? context.fetch(descriptor).first {
            config = existing
            config.baseURL = baseURL
        } else {
            config = AIProviderConfig(id: providerID, kind: preset.kind.rawValue,
                                      displayName: preset.displayName, baseURL: baseURL,
                                      defaultModel: preset.defaultModel)
            context.insert(config)
        }
        config.enabled = true
        settings.defaultProviderID = providerID

        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !key.isEmpty {
            try? keyStore.setKey(key, for: providerID)
        }
    }
}

extension OnboardingModel {
    /// Модель для превью и тестов: Keychain в памяти, разрешения без системных диалогов.
    static func preview(page: OnboardingPage = .name, name: String = "") -> OnboardingModel {
        let defaults = UserDefaults(suiteName: "orbit.preview.onboarding") ?? .standard
        let model = OnboardingModel(keyStore: InMemoryAPIKeyStore(),
                                    permissionServices: PermissionServices.preview(defaults: defaults),
                                    defaults: defaults,
                                    startPage: page)
        model.name = name
        return model
    }
}
