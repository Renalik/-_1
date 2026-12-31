import Foundation
import Security

/// Хранилище API-ключей ИИ (§1 «Секреты»): ключи живут только в Keychain, по id провайдера.
protocol APIKeyStoring: Sendable {
    func key(for providerID: String) throws -> String?
    func setKey(_ key: String, for providerID: String) throws
    func removeKey(for providerID: String) throws
}

enum APIKeyStoreError: Error, Equatable {
    case keychain(OSStatus)
}

/// Keychain с общей access group (`AppGroup.keychainGroup`), чтобы ключи видели расширения.
/// Если группа не подписана (бесплатный аккаунт) — тихо работает без неё.
struct KeychainAPIKeyStore: APIKeyStoring {
    static let service = "orbit.ai.apikey"

    var accessGroup: String? = AppGroup.keychainGroup

    func key(for providerID: String) throws -> String? {
        var result: CFTypeRef?
        let status = withGroupFallback { group in
            var query = baseQuery(providerID, group: group)
            query[kSecReturnData as String] = true
            query[kSecMatchLimit as String] = kSecMatchLimitOne
            return SecItemCopyMatching(query as CFDictionary, &result)
        }
        switch status {
        case errSecSuccess:
            guard let data = result as? Data else { return nil }
            return String(data: data, encoding: .utf8)
        case errSecItemNotFound:
            return nil
        default:
            throw APIKeyStoreError.keychain(status)
        }
    }

    func setKey(_ key: String, for providerID: String) throws {
        let data = Data(key.utf8)
        let status = withGroupFallback { group in
            let query = baseQuery(providerID, group: group)
            let update: [String: Any] = [kSecValueData as String: data]
            let updated = SecItemUpdate(query as CFDictionary, update as CFDictionary)
            guard updated == errSecItemNotFound else { return updated }
            var add = query
            add[kSecValueData as String] = data
            add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            return SecItemAdd(add as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw APIKeyStoreError.keychain(status) }
    }

    func removeKey(for providerID: String) throws {
        let status = withGroupFallback { group in
            SecItemDelete(baseQuery(providerID, group: group) as CFDictionary)
        }
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw APIKeyStoreError.keychain(status)
        }
    }

    // MARK: Внутреннее

    private func baseQuery(_ providerID: String, group: String?) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: providerID,
        ]
        if let group { query[kSecAttrAccessGroup as String] = group }
        return query
    }

    /// Сначала с общей группой; если entitlement не подписан — без неё.
    private func withGroupFallback(_ body: (String?) -> OSStatus) -> OSStatus {
        guard let accessGroup else { return body(nil) }
        let status = body(accessGroup)
        return status == errSecMissingEntitlement ? body(nil) : status
    }
}

/// Хранилище в памяти — для превью и тестов.
final class InMemoryAPIKeyStore: APIKeyStoring, @unchecked Sendable {
    private var storage: [String: String] = [:]
    private let lock = NSLock()

    init(_ initial: [String: String] = [:]) { storage = initial }

    func key(for providerID: String) throws -> String? {
        lock.withLock { storage[providerID] }
    }

    func setKey(_ key: String, for providerID: String) throws {
        lock.withLock { storage[providerID] = key }
    }

    func removeKey(for providerID: String) throws {
        lock.withLock { _ = storage.removeValue(forKey: providerID) }
    }
}
