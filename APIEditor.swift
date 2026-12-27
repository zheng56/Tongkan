import SwiftUI

@MainActor
final class APIEditor: ObservableObject {
    @Published var site: APISite { didSet { invalidate(previous:oldValue) } }
    @Published var key = "" { didSet { invalidate(previous:nil) } }
    @Published private(set) var running = false
    @Published private(set) var verified = false
    @Published private(set) var warning = false
    @Published private(set) var message = ""
    @Published private(set) var available: [String] = []
    @Published private(set) var stored = false
    let library: ModelLibrary
    var adding: Bool { !library.allSites.contains { $0.id == site.id } }
    var needsTest: Bool {
        let changed = !site.builtIn && library.sites.first(where:{ $0.id == site.id })?.model != site.model
        return (!key.isEmpty || changed) && !verified
    }
    var ready: Bool { !running && (!key.isEmpty || stored) && !site.model.isEmpty }
    var modelIDs: [String] { site.builtIn ? library.models.map(\.id) : available }

    init(_ library: ModelLibrary) {
        self.library = library
        site = library.active.builtIn ? library.builtInSite : library.active
        stored = APIKeychain.exists(site)
    }

    func edit(_ value: APISite) {
        key = ""
        site = value
        available = []
        stored = !adding && APIKeychain.exists(value)
    }

    private func invalidate(previous: APISite?) {
        message = ""
        verified = false
        warning = false
        if previous?.base != site.base {
            available = []
            if let previous, previous.id == site.id, !key.isEmpty { key = "" }
        }
        if let previous, previous.model != site.model, previous.id == site.id, site.vision { site.vision = false }
    }

    private func validatedSite(requireModel: Bool) throws -> APISite {
        let target = try site.normalized()
        if let saved = library.allSites.first(where:{ $0.id == target.id }), saved.base != target.base {
            throw AssistantError("更换站点地址请新增中转站。")
        }
        if library.allSites.contains(where:{ $0.id != target.id && $0.name.caseInsensitiveCompare(target.name) == .orderedSame }) {
            throw AssistantError("这个名字已经用过了，请换个名字。")
        }
        if requireModel && (target.model.isEmpty || (target.builtIn && !modelIDs.contains(target.model))) {
            throw AssistantError("请填写模型 ID，Comfly 请从列表选择。")
        }
        return target
    }

    enum Action { case list, test, apply }
    func run(_ action: Action) async {
        guard !running else { return }
        running = true
        warning = false
        defer { running = false }
        do {
            let target = try validatedSite(requireModel:action != .list)
            let token = key.trimmingCharacters(in:.whitespacesAndNewlines)
            guard key.isEmpty || !token.isEmpty else { throw AssistantError("新密钥不能为空格。") }
            if action == .list {
                message = "正在读取模型列表…"
                available = try await APITransport.models(target,key:token.isEmpty ? APIKeychain.read(target) : token)
                message = "已读取 \(available.count) 个模型，请选支持聊天的型号。"
                return
            }
            if action == .test || needsTest {
                message = "正在验证聊天接口…"
                verified = false
                try await APITransport.verify(target,key:token.isEmpty ? APIKeychain.read(target) : token)
                verified = true
                message = "聊天接口测试通过，尚未保存。"
            }
            if action == .apply { try await apply(target,token:token) }
        } catch {
            warning = true
            message = (error as? AssistantError)?.message ?? "连接失败，请检查网络、站点地址和协议。"
            if action == .list { message += " 也可手填模型 ID。" }
        }
    }

    private func apply(_ target: APISite, token: String) async throws {
        if !token.isEmpty {
            message = target.builtIn ? "正在更新 Comfly 并重启模型服务…" : "正在写入本机钥匙串…"
            try await APIActivation().apply(token,to:target)
        }
        try library.activate(target)
        key = ""
        site = target
        stored = true
        message = "已启用 \(target.name) · \(target.model)"
    }
}
