import Foundation

/// Какой адаптер говорит с провайдером (§7.2). Сами адаптеры — подэтапы 5.1–5.2.
enum AIProviderKind: String, Codable, CaseIterable, Sendable {
    /// `/v1/chat/completions`, SSE, tools — большинство провайдеров.
    case openAICompatible
    case anthropic
    case gemini
    case yandex
    case gigachat

    /// Ключ подписи в String Catalog.
    var titleKey: String { "ai.kind.\(rawValue)" }
}

/// Предустановка провайдера: предзаполненный `baseURL` и модель по умолчанию (§7.2).
struct AIProviderPreset: Identifiable, Hashable, Sendable {
    let id: String
    /// Название бренда (не переводится). У «Своего» — пусто, название из каталога строк.
    let displayName: String
    let kind: AIProviderKind
    let baseURL: String
    let defaultModel: String
    /// Дополнительные слова для поиска (название модели, бренд по-русски и т. п.).
    let aliases: [String]

    static let customID = "custom"

    /// «Свой» — любой OpenAI-совместимый адрес (Ollama, LM Studio и т. п.): адрес вводит пользователь.
    var isCustom: Bool { id == Self.customID }
}

/// 25 провайдеров по порядку из §7.2.
enum AIProviderCatalog {

    static let all: [AIProviderPreset] = [
        .init(id: "openai", displayName: "OpenAI", kind: .openAICompatible,
              baseURL: "https://api.openai.com/v1", defaultModel: "gpt-4o-mini", aliases: ["chatgpt", "gpt"]),
        .init(id: "anthropic", displayName: "Anthropic", kind: .anthropic,
              baseURL: "https://api.anthropic.com/v1", defaultModel: "claude-sonnet-4-5", aliases: ["claude"]),
        .init(id: "gemini", displayName: "Google Gemini", kind: .gemini,
              baseURL: "https://generativelanguage.googleapis.com/v1beta", defaultModel: "gemini-2.5-flash",
              aliases: ["google", "гугл"]),
        .init(id: "xai", displayName: "xAI (Grok)", kind: .openAICompatible,
              baseURL: "https://api.x.ai/v1", defaultModel: "grok-3-mini", aliases: ["grok", "грок"]),
        .init(id: "mistral", displayName: "Mistral", kind: .openAICompatible,
              baseURL: "https://api.mistral.ai/v1", defaultModel: "mistral-small-latest", aliases: ["le chat"]),
        .init(id: "deepseek", displayName: "DeepSeek", kind: .openAICompatible,
              baseURL: "https://api.deepseek.com/v1", defaultModel: "deepseek-chat", aliases: ["дипсик"]),
        .init(id: "openrouter", displayName: "OpenRouter", kind: .openAICompatible,
              baseURL: "https://openrouter.ai/api/v1", defaultModel: "openrouter/auto", aliases: []),
        .init(id: "groq", displayName: "Groq", kind: .openAICompatible,
              baseURL: "https://api.groq.com/openai/v1", defaultModel: "llama-3.3-70b-versatile", aliases: ["llama"]),
        .init(id: "together", displayName: "Together AI", kind: .openAICompatible,
              baseURL: "https://api.together.xyz/v1", defaultModel: "meta-llama/Llama-3.3-70B-Instruct-Turbo",
              aliases: ["llama"]),
        .init(id: "fireworks", displayName: "Fireworks AI", kind: .openAICompatible,
              baseURL: "https://api.fireworks.ai/inference/v1",
              defaultModel: "accounts/fireworks/models/llama-v3p3-70b-instruct", aliases: ["llama"]),
        .init(id: "perplexity", displayName: "Perplexity", kind: .openAICompatible,
              baseURL: "https://api.perplexity.ai", defaultModel: "sonar", aliases: ["sonar"]),
        .init(id: "cohere", displayName: "Cohere", kind: .openAICompatible,
              baseURL: "https://api.cohere.ai/compatibility/v1", defaultModel: "command-a-03-2025",
              aliases: ["command"]),
        .init(id: "cerebras", displayName: "Cerebras", kind: .openAICompatible,
              baseURL: "https://api.cerebras.ai/v1", defaultModel: "llama-3.3-70b", aliases: ["llama"]),
        .init(id: "deepinfra", displayName: "DeepInfra", kind: .openAICompatible,
              baseURL: "https://api.deepinfra.com/v1/openai", defaultModel: "meta-llama/Llama-3.3-70B-Instruct",
              aliases: ["llama"]),
        .init(id: "moonshot", displayName: "Moonshot (Kimi)", kind: .openAICompatible,
              baseURL: "https://api.moonshot.ai/v1", defaultModel: "moonshot-v1-8k", aliases: ["kimi", "кими"]),
        .init(id: "zhipu", displayName: "Zhipu (GLM)", kind: .openAICompatible,
              baseURL: "https://open.bigmodel.cn/api/paas/v4", defaultModel: "glm-4-flash", aliases: ["glm", "z.ai"]),
        .init(id: "qwen", displayName: "Alibaba Qwen (DashScope)", kind: .openAICompatible,
              baseURL: "https://dashscope-intl.aliyuncs.com/compatible-mode/v1", defaultModel: "qwen-plus",
              aliases: ["qwen", "alibaba", "dashscope", "квен"]),
        .init(id: "minimax", displayName: "MiniMax", kind: .openAICompatible,
              baseURL: "https://api.minimax.io/v1", defaultModel: "MiniMax-Text-01", aliases: []),
        .init(id: "nebius", displayName: "Nebius AI Studio", kind: .openAICompatible,
              baseURL: "https://api.studio.nebius.com/v1", defaultModel: "meta-llama/Llama-3.3-70B-Instruct",
              aliases: ["небиус"]),
        .init(id: "sambanova", displayName: "SambaNova", kind: .openAICompatible,
              baseURL: "https://api.sambanova.ai/v1", defaultModel: "Meta-Llama-3.3-70B-Instruct", aliases: []),
        .init(id: "nvidia", displayName: "NVIDIA NIM", kind: .openAICompatible,
              baseURL: "https://integrate.api.nvidia.com/v1", defaultModel: "meta/llama-3.3-70b-instruct",
              aliases: ["nim"]),
        .init(id: "huggingface", displayName: "Hugging Face Inference", kind: .openAICompatible,
              baseURL: "https://router.huggingface.co/v1", defaultModel: "meta-llama/Llama-3.3-70B-Instruct",
              aliases: ["hf"]),
        .init(id: "yandex", displayName: "YandexGPT", kind: .yandex,
              baseURL: "https://llm.api.cloud.yandex.net/foundationModels/v1", defaultModel: "yandexgpt-lite",
              aliases: ["яндекс", "yandex", "алиса"]),
        .init(id: "gigachat", displayName: "GigaChat", kind: .gigachat,
              baseURL: "https://gigachat.devices.sberbank.ru/api/v1", defaultModel: "GigaChat",
              aliases: ["сбер", "гигачат", "sber"]),
        .init(id: AIProviderPreset.customID, displayName: "", kind: .openAICompatible,
              baseURL: "", defaultModel: "", aliases: ["custom", "свой", "ollama", "lm studio", "localhost"]),
    ]

    static func preset(id: String) -> AIProviderPreset? {
        all.first { $0.id == id }
    }

    /// Поиск без учёта регистра и диакритики (ё = е) по названию, id и синонимам.
    /// `customTitle` — переведённое название «Своего», чтобы его тоже находил поиск.
    static func search(_ query: String, in presets: [AIProviderPreset] = all,
                       customTitle: String = "") -> [AIProviderPreset] {
        let needle = fold(query.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !needle.isEmpty else { return presets }
        return presets.filter { preset in
            var haystack = [preset.displayName, preset.id] + preset.aliases
            if preset.isCustom { haystack.append(customTitle) }
            return haystack.contains { fold($0).contains(needle) }
        }
    }

    private static func fold(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
    }
}
