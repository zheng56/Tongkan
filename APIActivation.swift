import Foundation

struct APIActivation {
    var read: (APISite) throws -> String? = APIKeychain.previous
    var save: (String, APISite) throws -> Void = APIKeychain.save
    var restart: (String) async throws -> Void = Self.restartComfly

    func apply(_ key: String, to site: APISite) async throws {
        guard site.builtIn else { return try save(key,site) }
        let old = try read(site)
        do {
            try await restart(key)
            try save(key,site)
        } catch {
            guard let old else {
                _ = try await Operator.invoke(["router","stop"])
                throw AssistantError("未能保存首个 Comfly 密钥，已停止模型服务。请检查钥匙串。")
            }
            do { try await restart(old) }
            catch { throw AssistantError("钥匙串保留了原密钥。服务未能恢复，请检查 NOCA 后重新启动模型服务。") }
            throw AssistantError("新密钥未能启用，已恢复原密钥和服务。请检查钥匙串授权。")
        }
    }

    private static func restartComfly(_ key: String) async throws {
        struct Config: Decodable {
            struct Provider: Decodable { let name, endpoint, key_label: String }
            let providers: [Provider]
        }
        let bytes = try await Operator.invoke(["router","provider","list","-o","json"])
        let providers = try JSONDecoder().decode(Config.self,from:bytes).providers
        guard providers.count == 1, let site = providers.first, site.name == "comfly",
              site.endpoint == "https://ai.comfly.org", site.key_label == "COMFLY_API_KEY" else {
            throw AssistantError("NOCA 的 Comfly 地址或密钥配置已变化，已停止切换。")
        }
        _ = try await Operator.invoke(["router","stop"])
        let result = try await Operator.invoke(["router","start"],comflyKey:key)
        guard !String(decoding:result,as:UTF8.self).contains("already running") else {
            throw AssistantError("后台服务仍在使用旧密钥。")
        }
        struct Status: Decodable { let healthy: Bool }
        let status = try await Operator.invoke(["router","status","-o","json"])
        guard try JSONDecoder().decode(Status.self,from:status).healthy else {
            throw AssistantError("后台服务尚未就绪。")
        }
    }
}
