import Foundation

struct APISite: Codable, Equatable, Identifiable {
    let id: String
    var name: String
    var base: String
    var model: String
    var vision: Bool

    static let comfly = APISite(id:"comfly",name:"Comfly",base:"https://ai.comfly.org/v1",
                                model:StudyModel.gptID,vision:false)
    static func blank() -> Self {
        .init(id:UUID().uuidString,name:"",base:"",model:"",vision:false)
    }
    var builtIn: Bool { id == Self.comfly.id }

    func normalized() throws -> Self {
        let title = name.trimmingCharacters(in:.whitespacesAndNewlines)
        let modelID = model.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !title.isEmpty, title.count <= 40, !title.hasPrefix("sk-") else {
            throw AssistantError("请填写站点名称，最多 40 字。")
        }
        guard !modelID.hasPrefix("sk-"), modelID.count <= 200, !modelID.contains(where: \.isWhitespace) else {
            throw AssistantError("请检查模型 ID，密钥只能填在密钥栏。")
        }
        let root = try Self.normalizeURL(base)
        guard !builtIn || root == Self.comfly.base else { throw AssistantError("Comfly 地址不匹配。") }
        return .init(id:id,name:title,base:root,model:modelID,vision:vision)
    }

    static func normalizeURL(_ input: String) throws -> String {
        let value = input.trimmingCharacters(in:.whitespacesAndNewlines)
        guard var parts = URLComponents(string:value), parts.scheme?.lowercased() == "https",
              let host = parts.host, !host.isEmpty, parts.user == nil, parts.password == nil,
              parts.query == nil, parts.fragment == nil, !value.contains(where: \.isWhitespace),
              !value.contains("\\"), !parts.path.contains("sk-") else {
            throw AssistantError("请输入 HTTPS 接口地址，不要带密钥、查询参数或锚点。")
        }
        parts.scheme = "https"
        parts.host = host.lowercased()
        var path = parts.path
        while path.hasSuffix("/") { path.removeLast() }
        for tail in ["/chat/completions","/models"] where path.hasSuffix(tail) {
            path.removeLast(tail.count)
            break
        }
        parts.path = path.isEmpty ? "/v1" : path
        guard let url = parts.url else { throw AssistantError("接口地址无效。") }
        return url.absoluteString
    }

    func endpoint(_ path: String) throws -> URL {
        guard try Self.normalizeURL(base) == base, let url = URL(string:base + "/" + path) else {
            throw AssistantError("请检查站点网址。")
        }
        return url
    }

    var studyModel: StudyModel {
        StudyModel(id:model,brand:name,images:vision,price:"按站点计费",standardGroup:false,rate:nil,site:self)
    }
}
