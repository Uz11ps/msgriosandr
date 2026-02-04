import Foundation
import CryptoKit

class EncryptionService {
    // ВНИМАНИЕ: В реальном приложении ключ должен быть уникальным для каждого чата.
    // Сейчас мы используем фиксированный ключ для тестирования.
    private static let keyString = "my_32_char_very_secret_key_12345"
    private static let ivString = "fixed_16_char_iv"
    
    private static var key: SymmetricKey {
        let keyData = keyString.data(using: .utf8)!
        return SymmetricKey(data: keyData.prefix(32))
    }
    
    private static var iv: Data {
        return ivString.data(using: .utf8)!.prefix(16)
    }
    
    static func encrypt(_ text: String) -> String {
        guard let data = text.data(using: .utf8) else {
            return text
        }
        
        do {
            let sealedBox = try AES.GCM.seal(data, using: key, nonce: try AES.GCM.Nonce(data: iv))
            if let encrypted = sealedBox.combined {
                return encrypted.base64EncodedString()
            }
        } catch {
            print("Encryption error: \(error)")
        }
        
        return text
    }
    
    static func decrypt(_ encryptedBase64: String) -> String {
        guard !encryptedBase64.isEmpty,
              let encryptedData = Data(base64Encoded: encryptedBase64) else {
            return encryptedBase64
        }
        
        do {
            let sealedBox = try AES.GCM.SealedBox(combined: encryptedData)
            let decrypted = try AES.GCM.open(sealedBox, using: key)
            return String(data: decrypted, encoding: .utf8) ?? encryptedBase64
        } catch {
            // Если это не зашифрованная строка или ошибка ключа, возвращаем как есть
            return encryptedBase64
        }
    }
}
