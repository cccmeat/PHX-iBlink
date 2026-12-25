import Foundation
import Security

// App-private, device-bound Keychain. Only store a single record, including throttle state.
enum Gate {
    struct Entry: Codable {
        let pin: String
        var failures = 0
        var retryAt: Int64 = 0
    }
    enum Problem: LocalizedError {
        case storage, format, mismatch, wait(Int64), exists
        var errorDescription: String? {
            switch self {
            case .storage: return "無法存取鑰匙圈，請解鎖裝置後重試。"
            case .format: return "請輸入兩次相同的 6 位數字。"
            case .mismatch: return "家長 PIN 不正確。"
            case .wait(let t): return "請等到 \(Disk.clock(t)) 再試。"
            case .exists: return "已設定 PIN，請重新開啟家長設定。"
            }
        }
    }
    private static var query: [String: Any] {
        [kSecClass as String:kSecClassGenericPassword,
         kSecAttrService as String:Bundle.main.bundleIdentifier ?? "pause",
         kSecAttrAccount as String:"guardian-v1"]
    }
    static func load() throws -> Entry? {
        var q = query
        q[kSecReturnData as String] = true
        var item: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary,&item)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let bytes = item as? Data,
              let entry = try? JSONDecoder().decode(Entry.self,from:bytes) else { throw Problem.storage }
        return entry
    }
    private static func write(_ entry: Entry, create: Bool = false) throws {
        let attributes: [String: Any] = [
            kSecAttrAccessible as String:kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecValueData as String:try JSONEncoder().encode(entry)]
        let status = create ? SecItemAdd(query.merging(attributes) { _,v in v } as CFDictionary,nil)
                            : SecItemUpdate(query as CFDictionary,attributes as CFDictionary)
        guard status == errSecSuccess else { throw Problem.storage }
    }
    static func create(_ pin: String, _ confirmation: String) throws {
        guard try load() == nil else { throw Problem.exists }
        guard pin==confirmation, pin.utf8.count==6,
              pin.utf8.allSatisfy({ (48...57).contains($0) }) else { throw Problem.format }
        try write(Entry(pin:pin),create:true)
    }
    static func verify(_ pin: String) throws {
        guard var entry = try load() else { throw Problem.storage }
        if Disk.now < entry.retryAt { throw Problem.wait(entry.retryAt) }
        if entry.pin != pin {
            entry.failures += 1
            if entry.failures >= 5 {
                entry.retryAt = Disk.now+300
                entry.failures = 0
            }
            try write(entry)
            if entry.retryAt > Disk.now { throw Problem.wait(entry.retryAt) }
            throw Problem.mismatch
        }
        try write(Entry(pin:pin))
    }
}
