import Foundation
import Testing
@testable import Orbit

@Suite("ИИ: каталог провайдеров и ключи")
struct AIProviderCatalogTests {

    @Test("25 провайдеров по порядку из §7.2, id уникальны, «Свой» последний")
    func catalog() {
        let all = AIProviderCatalog.all
        #expect(all.count == 25)
        #expect(Set(all.map(\.id)).count == 25)
        #expect(all.first?.id == "openai")
        #expect(all.last?.isCustom == true)
        #expect(all.filter(\.isCustom).count == 1)
        // У всех, кроме «Своего», предзаполнены https-адрес и модель.
        for preset in all where !preset.isCustom {
            #expect(preset.baseURL.hasPrefix("https://"), "\(preset.id)")
            #expect(!preset.defaultModel.isEmpty, "\(preset.id)")
            #expect(!preset.displayName.isEmpty, "\(preset.id)")
        }
    }

    @Test("Адаптеры: Anthropic, Gemini, Yandex, GigaChat — свои; остальные OpenAI-совместимые")
    func kinds() {
        #expect(AIProviderCatalog.preset(id: "anthropic")?.kind == .anthropic)
        #expect(AIProviderCatalog.preset(id: "gemini")?.kind == .gemini)
        #expect(AIProviderCatalog.preset(id: "yandex")?.kind == .yandex)
        #expect(AIProviderCatalog.preset(id: "gigachat")?.kind == .gigachat)
        #expect(AIProviderCatalog.all.filter { $0.kind == .openAICompatible }.count == 21)
    }

    @Test("Поиск: регистр, синонимы, ё/е, русские названия, «Свой»")
    func search() {
        #expect(AIProviderCatalog.search("").count == 25)
        #expect(AIProviderCatalog.search("   ").count == 25)
        #expect(AIProviderCatalog.search("GROK").map(\.id) == ["xai"])
        #expect(AIProviderCatalog.search("claude").map(\.id) == ["anthropic"])
        #expect(AIProviderCatalog.search("яндекс").map(\.id) == ["yandex"])
        #expect(AIProviderCatalog.search("Сбер").map(\.id) == ["gigachat"])
        #expect(AIProviderCatalog.search("ollama").map(\.id) == [AIProviderPreset.customID])
        #expect(AIProviderCatalog.search("Свой вариант", customTitle: "Свой вариант").map(\.id) == [AIProviderPreset.customID])
        #expect(AIProviderCatalog.search("llama").contains { $0.id == "groq" })
        #expect(AIProviderCatalog.search("нет такого").isEmpty)
    }

    @Test("Форма ключа и адреса")
    func keyFormat() {
        #expect(!AIKeyFormat.looksPlausible(""))
        #expect(!AIKeyFormat.looksPlausible("short"))
        #expect(!AIKeyFormat.looksPlausible("sk-abc def123"))
        #expect(AIKeyFormat.looksPlausible("  sk-1234567890  "))
        #expect(AIKeyFormat.isValidBaseURL("http://localhost:11434/v1"))
        #expect(AIKeyFormat.isValidBaseURL("https://example.com"))
        #expect(!AIKeyFormat.isValidBaseURL("localhost:11434"))
        #expect(!AIKeyFormat.isValidBaseURL("ftp://example.com"))
        #expect(!AIKeyFormat.isValidBaseURL(""))
    }

    @Test("Заглушка проверки ключа")
    func stubValidator() async {
        let validator = StubAIKeyValidator(delay: .zero)
        let openai = AIProviderCatalog.preset(id: "openai")!
        let custom = AIProviderCatalog.preset(id: AIProviderPreset.customID)!
        #expect(await validator.validate(key: "sk-1234567890", preset: openai, baseURL: openai.baseURL) == .valid)
        #expect(await validator.validate(key: "bad", preset: openai, baseURL: openai.baseURL) == .invalid)
        #expect(await validator.validate(key: "sk-1234567890", preset: custom, baseURL: "nope") == .unreachable)
    }

    @Test("Хранилище ключей в памяти")
    func inMemoryStore() throws {
        let store = InMemoryAPIKeyStore()
        #expect(try store.key(for: "openai") == nil)
        try store.setKey("sk-1", for: "openai")
        try store.setKey("sk-2", for: "openai")
        #expect(try store.key(for: "openai") == "sk-2")
        try store.removeKey(for: "openai")
        #expect(try store.key(for: "openai") == nil)
    }
}
