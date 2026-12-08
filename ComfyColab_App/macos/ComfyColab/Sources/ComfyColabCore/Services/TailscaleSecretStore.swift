import Foundation
import Security

/// Typed errors thrown when saving or removing Tailscale credentials in macOS Keychain.
public enum TailscaleSecretStoreError: Error, LocalizedError, Equatable, Sendable {
    case keychainFailure(status: Int32)

    public var errorDescription: String? {
        switch self {
        case .keychainFailure(let status):
            if let message = SecCopyErrorMessageString(status, nil) as String? {
                return "Keychain error (\(status)): \(message)"
            }
            return "Keychain error (\(status))"
        }
    }
}

/// Abstracts secure storage for the optional Tailscale Auth Key used by Tailscale Hybrid mode.
public protocol TailscaleAuthKeyStoring: Sendable {
    func loadAuthKey() -> String?
    func saveAuthKey(_ key: String) throws
    func deleteAuthKey() throws
    func hasAuthKey() -> Bool
}

/// Stores the optional Tailscale Auth Key (`tskey-...`) strictly inside macOS Keychain.
public struct KeychainTailscaleAuthKeyStore: TailscaleAuthKeyStoring, Sendable {
    private let service: String
    private let account: String

    public init(
        service: String = "com.comfycolab.tailscale",
        account: String = "authkey"
    ) {
        self.service = service
        self.account = account
    }

    public func loadAuthKey() -> String? {
        var query = baseQuery()
        query[kSecReturnData as String] = kCFBooleanTrue
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess,
              let data = item as? Data,
              let decoded = String(data: data, encoding: .utf8) else {
            return nil
        }
        let trimmed = decoded.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    public func hasAuthKey() -> Bool {
        var query = baseQuery()
        query[kSecReturnAttributes as String] = kCFBooleanTrue
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        return status == errSecSuccess
    }

    public func saveAuthKey(_ key: String) throws {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            try deleteAuthKey()
            return
        }
        let encoded = Data(trimmed.utf8)

        let query = baseQuery()
        let updateAttributes: [String: Any] = [
            kSecValueData as String: encoded
        ]
        let updateStatus = SecItemUpdate(query as CFDictionary, updateAttributes as CFDictionary)
        if updateStatus == errSecSuccess {
            return
        }
        if updateStatus != errSecItemNotFound {
            throw TailscaleSecretStoreError.keychainFailure(status: updateStatus)
        }

        var addQuery = query
        addQuery[kSecValueData as String] = encoded
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw TailscaleSecretStoreError.keychainFailure(status: addStatus)
        }
    }

    public func deleteAuthKey() throws {
        let status = SecItemDelete(baseQuery() as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw TailscaleSecretStoreError.keychainFailure(status: status)
        }
    }

    private func baseQuery() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }
}

/// Thread-safe in-memory store for Swift unit tests and Xcode previews.
public final class InMemoryTailscaleAuthKeyStore: TailscaleAuthKeyStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var storedKey: String?

    public init(initialKey: String? = nil) {
        let trimmed = initialKey?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.storedKey = (trimmed?.isEmpty == false) ? trimmed : nil
    }

    public func loadAuthKey() -> String? {
        lock.lock()
        defer { lock.unlock() }
        return storedKey
    }

    public func hasAuthKey() -> Bool {
        loadAuthKey() != nil
    }

    public func saveAuthKey(_ key: String) throws {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        lock.lock()
        storedKey = trimmed.isEmpty ? nil : trimmed
        lock.unlock()
    }

    public func deleteAuthKey() throws {
        lock.lock()
        storedKey = nil
        lock.unlock()
    }
}
