import Foundation

/// Результат проверки API-ключа.
enum AIKeyCheckResult: Equatable, Sendable {
    case valid
    case invalid
    case unreachable
}

/// Проверка ключа провайдера («Проверить» в онбординге и в Настройках → ИИ).
/// Настоящая реализация (запрос к API через адаптер) — подэтап 5.2.
protocol AIKeyValidating: Sendable {
    func validate(key: String, preset: AIProviderPreset, baseURL: String) async -> AIKeyCheckResult
}

/// Простые проверки формы без сети.
enum AIKeyFormat {
    /// Ключ без пробелов внутри, не короче 8 символов.
    static func looksPlausible(_ key: String) -> Bool {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.count >= 8 && !trimmed.contains(where: \.isWhitespace)
    }

    /// Адрес «Своего» провайдера: http(s) и хост.
    static func isValidBaseURL(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https", let host = url.host(), !host.isEmpty else { return false }
        return true
    }
}

/// Заглушка до 5.2: без сети, только форма ключа (и адреса для «Своего») с короткой задержкой.
struct StubAIKeyValidator: AIKeyValidating {
    var delay: Duration = .milliseconds(700)

    func validate(key: String, preset: AIProviderPreset, baseURL: String) async -> AIKeyCheckResult {
        try? await Task.sleep(for: delay)
        if preset.isCustom, !AIKeyFormat.isValidBaseURL(baseURL) { return .unreachable }
        return AIKeyFormat.looksPlausible(key) ? .valid : .invalid
    }
}
