import CommonCrypto
import Foundation
import Security

/// End-to-end encryption and credential hashing exactly as the eBeihilfe web portal does it.
///
/// * Credential hash: PBKDF2-HMAC-SHA256, 600 000 rounds, 32 bytes. The PIN hash additionally
///   prepends the legacy PBKDF2-HMAC-SHA1 / 1 000 rounds / 16 bytes value. Both are sent as Base64.
/// * Payload encryption: random 16-byte salt and IV,
///   key = PBKDF2-HMAC-SHA256(passphrase, salt, 12 000 rounds, 128 bit), AES-128-CBC with PKCS#7,
///   output = salt || iv || ciphertext. Passphrase = user secret + PIN (empty without PIN).
/// * Text payloads (metadata, most master-data fields) are UTF-16 little endian, because the
///   portal encrypts the raw bytes of a JavaScript `Uint16Array`.
enum EBeihilfeCrypto {
    static let saltSize = 16
    static let ivSize = 16
    static let payloadKeyRounds: UInt32 = 12_000
    static let hashRounds: UInt32 = 600_000
    static let legacyHashRounds: UInt32 = 1_000

    enum CryptoError: LocalizedError {
        case keyDerivationFailed
        case cipherFailed(CCCryptorStatus)
        case payloadTooShort
        case randomFailed

        var errorDescription: String? {
            switch self {
            case .keyDerivationFailed: "Schlüsselableitung fehlgeschlagen."
            case .cipherFailed: "Ver- oder Entschlüsselung fehlgeschlagen (falsches Passwort oder falsche PIN?)."
            case .payloadTooShort: "Verschlüsselte Daten sind unvollständig."
            case .randomFailed: "Zufallszahlen konnten nicht erzeugt werden."
            }
        }
    }

    // MARK: Credential hashes

    /// `passwordHash` for creating an application: hash of the user secret with the server's password salt.
    static func passwordHash(userSecret: String, salt: Data) throws -> String {
        try pbkdf2(Data(userSecret.utf8), salt: salt, prf: kCCPRFHmacAlgSHA256, rounds: hashRounds, length: 32)
            .base64EncodedString()
    }

    /// `pinHash`: legacy SHA-1 hash followed by the current SHA-256 hash, Base64 encoded together.
    static func pinHash(pin: String, salt: Data) throws -> String {
        let legacy = try pbkdf2(Data(pin.utf8), salt: salt, prf: kCCPRFHmacAlgSHA1, rounds: legacyHashRounds, length: 16)
        let current = try pbkdf2(Data(pin.utf8), salt: salt, prf: kCCPRFHmacAlgSHA256, rounds: hashRounds, length: 32)
        return (legacy + current).base64EncodedString()
    }

    // MARK: Payload encryption

    /// Encrypts `plaintext` and returns salt || iv || ciphertext.
    static func encrypt(_ plaintext: Data, passphrase: String) throws -> Data {
        let salt = try randomBytes(saltSize)
        let iv = try randomBytes(ivSize)
        let key = try payloadKey(passphrase: passphrase, salt: salt)
        let ciphertext = try aes(CCOperation(kCCEncrypt), key: key, iv: iv, input: plaintext)
        return salt + iv + ciphertext
    }

    /// Decrypts a salt || iv || ciphertext blob.
    static func decrypt(_ payload: Data, passphrase: String) throws -> Data {
        guard payload.count > saltSize + ivSize else { throw CryptoError.payloadTooShort }
        let bytes = [UInt8](payload)
        let salt = Data(bytes[0..<saltSize])
        let iv = Data(bytes[saltSize..<(saltSize + ivSize)])
        let ciphertext = Data(bytes[(saltSize + ivSize)...])
        let key = try payloadKey(passphrase: passphrase, salt: salt)
        return try aes(CCOperation(kCCDecrypt), key: key, iv: iv, input: ciphertext)
    }

    // MARK: Text encoding

    static func utf16LittleEndian(_ string: String) -> Data {
        var data = Data(capacity: string.utf16.count * 2)
        for unit in string.utf16 {
            data.append(UInt8(unit & 0xFF))
            data.append(UInt8(unit >> 8))
        }
        return data
    }

    static func string(fromUTF16LittleEndian data: Data) -> String {
        let bytes = [UInt8](data)
        var units: [UInt16] = []
        units.reserveCapacity(bytes.count / 2)
        var index = 0
        while index + 1 < bytes.count {
            units.append(UInt16(bytes[index]) | UInt16(bytes[index + 1]) << 8)
            index += 2
        }
        return String(decoding: units, as: UTF16.self)
    }

    static func data(fromHex hex: String) -> Data? {
        let characters = Array(hex.utf8)
        guard characters.count.isMultiple(of: 2) else { return nil }
        var data = Data(capacity: characters.count / 2)
        var index = 0
        while index < characters.count {
            guard let high = hexValue(characters[index]), let low = hexValue(characters[index + 1]) else { return nil }
            data.append(high << 4 | low)
            index += 2
        }
        return data
    }

    // MARK: Primitives

    private static func hexValue(_ character: UInt8) -> UInt8? {
        switch character {
        case UInt8(ascii: "0")...UInt8(ascii: "9"): character - UInt8(ascii: "0")
        case UInt8(ascii: "a")...UInt8(ascii: "f"): character - UInt8(ascii: "a") + 10
        case UInt8(ascii: "A")...UInt8(ascii: "F"): character - UInt8(ascii: "A") + 10
        default: nil
        }
    }

    private static func payloadKey(passphrase: String, salt: Data) throws -> Data {
        try pbkdf2(Data(passphrase.utf8), salt: salt, prf: kCCPRFHmacAlgSHA256, rounds: payloadKeyRounds, length: 16)
    }

    static func pbkdf2(_ password: Data, salt: Data, prf: Int, rounds: UInt32, length: Int) throws -> Data {
        var derived = [UInt8](repeating: 0, count: length)
        let passwordLength = password.count
        // CommonCrypto needs a valid pointer even for an empty password.
        let passwordBytes: [CChar] = password.isEmpty ? [0] : password.map { CChar(bitPattern: $0) }
        let saltBytes = [UInt8](salt)

        let status = passwordBytes.withUnsafeBufferPointer { passwordBuffer in
            CCKeyDerivationPBKDF(
                CCPBKDFAlgorithm(kCCPBKDF2),
                passwordBuffer.baseAddress,
                passwordLength,
                saltBytes,
                saltBytes.count,
                CCPseudoRandomAlgorithm(prf),
                rounds,
                &derived,
                length
            )
        }
        guard status == kCCSuccess else { throw CryptoError.keyDerivationFailed }
        return Data(derived)
    }

    private static func aes(_ operation: CCOperation, key: Data, iv: Data, input: Data) throws -> Data {
        let keyBytes = [UInt8](key)
        let ivBytes = [UInt8](iv)
        let inputBytes = [UInt8](input)
        var output = [UInt8](repeating: 0, count: inputBytes.count + kCCBlockSizeAES128)
        var outputLength = 0

        let status = CCCrypt(
            operation,
            CCAlgorithm(kCCAlgorithmAES),
            CCOptions(kCCOptionPKCS7Padding),
            keyBytes,
            keyBytes.count,
            ivBytes,
            inputBytes,
            inputBytes.count,
            &output,
            output.count,
            &outputLength
        )
        guard status == kCCSuccess else { throw CryptoError.cipherFailed(status) }
        return Data(output.prefix(outputLength))
    }

    private static func randomBytes(_ count: Int) throws -> Data {
        var bytes = [UInt8](repeating: 0, count: count)
        guard SecRandomCopyBytes(kSecRandomDefault, count, &bytes) == errSecSuccess else {
            throw CryptoError.randomFailed
        }
        return Data(bytes)
    }
}
