import Foundation

final class APITransport: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }

    static func send(_ request: URLRequest, local: Bool = false) async throws -> Data {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        if local { config.connectionProxyDictionary = [:] }
        let session = URLSession(configuration:config,delegate:APITransport(),delegateQueue:nil)
        defer { session.finishTasksAndInvalidate() }
        let (bytes,response) = try await session.data(for:request)
        try validate((response as? HTTPURLResponse)?.statusCode ?? 0)
        return bytes
    }

    static func validate(_ status: Int) throws {
        switch status {
        case 200: return
        case 300..<400: throw AssistantError("站点要求跳转，已停止。请填写最终的 HTTPS 接口地址。")
        case 401,403: throw AssistantError("未通过验证（\(status)），请核对密钥和模型权限。")
        case 404: throw AssistantError("找不到接口或模型（404），请核对地址和模型 ID。")
        case 429: throw AssistantError("请求受限（429），请检查额度或稍后再试。")
        default: throw AssistantError("服务请求失败（\(status)），请检查站点、模型及余额。")
        }
    }

    static func authorize(_ request: URLRequest, key: String) throws -> URLRequest {
        let token = key.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !token.isEmpty, token.utf8.allSatisfy({ $0 > 32 && $0 < 127 }) else {
            throw AssistantError("请粘贴完整的 API Key，不要包含空格或 Bearer 前缀。")
        }
        var signed = request
        signed.setValue("Bearer " + token,forHTTPHeaderField:"Authorization")
        return signed
    }

    static func models(_ site: APISite, key: String) async throws -> [String] {
        let request = URLRequest(url:try site.endpoint("models"),timeoutInterval:15)
        let bytes = try await send(authorize(request,key:key))
        return try parseModels(bytes)
    }

    static func parseModels(_ bytes: Data) throws -> [String] {
        struct Index: Decodable {
            struct Entry: Decodable { let id: String }
            let data: [Entry]
        }
        let ids = try JSONDecoder().decode(Index.self,from:bytes).data.map(\.id).filter { !$0.isEmpty }
        guard !ids.isEmpty else { throw AssistantError("站点没有返回模型，请手填模型 ID。") }
        return Set(ids).sorted()
    }

    static func testRequest(_ site: APISite) throws -> URLRequest {
        var request = URLRequest(url:try site.endpoint("chat/completions"),timeoutInterval:35)
        request.httpMethod = "POST"
        request.setValue("application/json",forHTTPHeaderField:"Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject:[
            "model":site.model, "messages":[["role":"user","content":"Reply only OK"]],"max_tokens":16])
        return request
    }

    static func verify(_ site: APISite, key: String) async throws {
        let bytes = try await send(authorize(testRequest(site),key:key))
        struct Response: Decodable {
            struct Choice: Decodable { let message: Message }
            struct Message: Decodable { let role: String }
            let choices: [Choice]
        }
        guard let reply = try? JSONDecoder().decode(Response.self,from:bytes),
              reply.choices.first?.message.role == "assistant" else {
            throw AssistantError("未收到兼容的聊天回复，原设置已保留。")
        }
    }
}
