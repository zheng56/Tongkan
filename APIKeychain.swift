import Foundation
import Security

enum APIKeychain {
    private static func item(_ site: APISite) -> [String:Any] {
        let service = site.builtIn ? "org.comfly.ai.noca_trial" : "org.noca.tongkan.site." + site.id
        let account = site.builtIn ? "COMFLY_API_KEY" : site.base
        return [kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:service,
                kSecAttrAccount as String:account]
    }

    static func exists(_ site: APISite) -> Bool {
        var query = item(site)
        query[kSecReturnAttributes as String] = true
        var attributes: CFTypeRef?
        return SecItemCopyMatching(query as CFDictionary,&attributes) == errSecSuccess
    }

    static func read(_ site: APISite) throws -> String {
        guard let key = try previous(site) else { throw AssistantError("请先粘贴本站密钥。") }
        return key
    }

    static func previous(_ site: APISite) throws -> String? {
        var query = item(site)
        query[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary,&result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let bytes = result as? Data,
              let key = String(data:bytes,encoding:.utf8), !key.isEmpty else {
            throw AssistantError("未获准读取钥匙串，请检查 Mac 授权。")
        }
        return key
    }

    static func save(_ key: String, for site: APISite) throws {
        var query = item(site)
        let changes = [kSecValueData as String:Data(key.utf8)]
        var status = SecItemUpdate(query as CFDictionary,changes as CFDictionary)
        if status == errSecItemNotFound {
            query[kSecAttrLabel as String] = site.builtIn ? "NOCA 试用 · Comfly API" : "同看 · " + site.name
            query[kSecValueData as String] = Data(key.utf8)
            status = SecItemAdd(query as CFDictionary,nil)
        }
        guard status == errSecSuccess else { throw AssistantError("钥匙串未允许保存，请检查授权后再试。") }
    }
}
