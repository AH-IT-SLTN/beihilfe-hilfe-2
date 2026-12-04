import Foundation
import Security

/// eBeihilfe login data. The PIN is optional because not every account has one.
struct EBeihilfeCredentials: Equatable, Sendable {
    var personalNumber: String
    var password: String
    var pin: String

    var isComplete: Bool {
        Self.isValidPersonalNumber(personalNumber) && !password.isEmpty && (pin.isEmpty || Self.isValidPIN(pin))
    }

    /// eBeihilfe personal numbers are exactly 8 digits.
    static func isValidPersonalNumber(_ value: String) -> Bool {
        value.count == 8 && value.allSatisfy(\.isASCIIDigit)
    }

    /// PINs are exactly 6 digits.
    static func isValidPIN(_ value: String) -> Bool {
        value.count == 6 && value.allSatisfy(\.isASCIIDigit)
    }
}

private extension Character {
    var isASCIIDigit: Bool { ("0"..."9").contains(self) }
}

/// Stores the eBeihilfe credentials in the keychain, readable only on this device while unlocked.
enum CredentialStore {
    private static let service = "de.beihilfehilfe2.ebeihilfe"
    private static let account = "credentials"

    static func load() -> EBeihilfeCredentials? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let stored = try? JSONDecoder().decode(StoredCredentials.self, from: data) else {
            return nil
        }
        return EBeihilfeCredentials(personalNumber: stored.personalNumber, password: stored.password, pin: stored.pin)
    }

    static func save(_ credentials: EBeihilfeCredentials) throws {
        let data = try JSONEncoder().encode(StoredCredentials(
            personalNumber: credentials.personalNumber,
            password: credentials.password,
            pin: credentials.pin
        ))

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]

        var status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(query.merging(attributes) { $1 } as CFDictionary, nil)
        }
        guard status == errSecSuccess else {
            throw CredentialStoreError.keychain(status)
        }
    }

    static func delete() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }

    private struct StoredCredentials: Codable {
        let personalNumber: String
        let password: String
        let pin: String
    }
}

enum CredentialStoreError: LocalizedError {
    case keychain(OSStatus)

    var errorDescription: String? {
        switch self {
        case .keychain(let status):
            "Zugangsdaten konnten nicht im Schlüsselbund gespeichert werden (Fehler \(status))."
        }
    }
}
