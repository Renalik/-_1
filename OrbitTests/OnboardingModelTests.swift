import Foundation
import SwiftData
import Testing
@testable import Orbit

/// Черновик онбординга и запись результата в SwiftData (контейнер в памяти).
@MainActor
@Suite("Онбординг: модель")
struct OnboardingModelTests {

    private func makeModel(store: InMemoryAPIKeyStore = InMemoryAPIKeyStore()) -> (OnboardingModel, UserDefaults) {
        let suite = "orbit.tests.onboarding.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let model = OnboardingModel(keyStore: store,
                                    keyValidator: StubAIKeyValidator(delay: .zero),
                                    permissionServices: PermissionServices.preview(defaults: defaults),
                                    defaults: defaults)
        return (model, defaults)
    }

    @Test("Без имени дальше не пройти; с именем — вперёд и назад")
    func navigation() {
        let (model, _) = makeModel()
        #expect(model.page == .name)
        #expect(!model.canProceed)
        model.goNext()
        #expect(model.page == .name)

        model.name = "  "
        model.goNext()
        #expect(model.page == .name)

        model.name = "Ренал"
        model.goNext()
        #expect(model.page == .theme)
        #expect(model.movingForward)
        model.goBack()
        #expect(model.page == .name)
        #expect(!model.movingForward)

        for _ in 0..<10 { model.goNext() }
        #expect(model.page == .goals)
    }

    @Test("Значения по умолчанию")
    func defaults() {
        let (model, _) = makeModel()
        #expect(model.threshold == 70)
        #expect(model.phoneLimitMinutes == 240)
        #expect(model.focusGoalMinutes == 120)
        #expect(model.selectedProviderID == nil)
    }

    @Test("Проверка ключа: состояние сбрасывается при смене ключа")
    func keyCheck() async {
        let (model, _) = makeModel()
        #expect(!model.canCheckKey)
        model.selectProvider(AIProviderCatalog.preset(id: "openai")!)
        #expect(!model.canCheckKey)
        model.apiKey = "sk-1234567890"
        #expect(model.canCheckKey)
        await model.checkKey()?.value
        #expect(model.keyCheck == .finished(.valid))
        model.apiKey = "bad"
        #expect(model.keyCheck == .idle)
        await model.checkKey()?.value
        #expect(model.keyCheck == .finished(.invalid))

        // Повторный тап по выбранному — снять выбор.
        model.selectProvider(AIProviderCatalog.preset(id: "openai")!)
        #expect(model.selectedProviderID == nil)
        #expect(model.keyCheck == .idle)
    }

    @Test("«Свой» провайдер проверяется по адресу, ключ не обязателен")
    func customProvider() {
        let (model, _) = makeModel()
        model.selectProvider(AIProviderCatalog.preset(id: AIProviderPreset.customID)!)
        #expect(!model.canCheckKey)
        model.customBaseURL = "http://localhost:11434/v1"
        #expect(model.canCheckKey)
    }

    @Test("Завершение: настройки, провайдер, ключ в хранилище, зеркало в App Group")
    func complete() throws {
        let container = OrbitModelContainer.memory()
        let context = container.mainContext
        DataBootstrap.run(in: context)
        let store = InMemoryAPIKeyStore()
        let (model, defaults) = makeModel(store: store)

        model.name = "  Ренал "
        model.threshold = 85
        model.phoneLimitMinutes = 180
        model.focusGoalMinutes = 150
        model.selectProvider(AIProviderCatalog.preset(id: "deepseek")!)
        model.apiKey = " sk-deepseek-123 "
        model.complete(in: context)

        let settings = DataBootstrap.settings(in: context)
        #expect(settings.onboardingCompleted)
        #expect(settings.userName == "Ренал")
        #expect(settings.streakThreshold == 85)
        #expect(settings.phoneLimitMinutes == 180)
        #expect(settings.focusGoalMinutes == 150)
        #expect(settings.defaultProviderID == "deepseek")

        let configs = try context.fetch(FetchDescriptor<AIProviderConfig>())
        #expect(configs.count == 1)
        #expect(configs.first?.id == "deepseek")
        #expect(configs.first?.enabled == true)
        #expect(configs.first?.kind == AIProviderKind.openAICompatible.rawValue)
        #expect(configs.first?.baseURL == "https://api.deepseek.com/v1")

        #expect(try store.key(for: "deepseek") == "sk-deepseek-123")
        #expect(defaults.string(forKey: SharedDefaultsKey.userName) == "Ренал")
        #expect(defaults.integer(forKey: SharedDefaultsKey.streakThreshold) == 85)
    }

    @Test("Завершение без провайдера и повторное — без дублей")
    func completeWithoutProvider() throws {
        let container = OrbitModelContainer.memory()
        let context = container.mainContext
        DataBootstrap.run(in: context)
        let (model, _) = makeModel()
        model.name = "Ренал"
        model.complete(in: context)
        model.complete(in: context)
        #expect(try context.fetchCount(FetchDescriptor<AIProviderConfig>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<AppSettings>()) == 1)
        #expect(DataBootstrap.settings(in: context).defaultProviderID == nil)
        #expect(DataBootstrap.settings(in: context).onboardingCompleted)
    }

    @Test("Разрешения-заглушки запоминают выбор")
    func deferredPermissions() async {
        let (model, defaults) = makeModel()
        await model.refreshPermissions()
        #expect(model.state(of: .screenTime) == .notDetermined)
        await model.request(.screenTime)
        #expect(model.state(of: .screenTime) == .deferred)
        #expect(defaults.bool(forKey: SharedDefaultsKey.screenTimeRequested))
        await model.refreshPermissions()
        #expect(model.state(of: .screenTime) == .deferred)
        #expect(model.state(of: .focusShortcuts) == .notDetermined)
    }
}
