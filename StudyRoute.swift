import Foundation

enum StudyRoute {
    private struct Registry: Decodable {
        struct Entry: Decodable {
            let alias: String
            let provider: String
            let model: String
            let capability: String
        }
        let routes: [Entry]
    }

    private struct Health: Decodable {
        let routes: Int
        let status: String
        let credential_reload_pending: Bool
    }

    static func prepare(_ model: StudyModel) async throws {
        let bytes = try await Operator.invoke(["router","route","list","-o","json"])
        let entries = try JSONDecoder().decode(Registry.self,from:bytes).routes
        try Task.checkCancellation()
        if let entry = entries.first(where: { $0.alias == model.route }) {
            guard entry.provider == "comfly", entry.model == model.id, entry.capability == "chat" else {
                throw AssistantError("学习模型配置有冲突。未发送，请检查同看路由。")
            }
            return
        }
        _ = try await Operator.invoke(["router","route","add","--alias",model.route,
                                      "--provider","comfly","--model",model.id,"--timeout","90"])
        try await waitForReload(expected:entries.count + 1)
    }

    private static func waitForReload(expected: Int) async throws {
        let healthURL = URL(string:"http://127.0.0.1:8090/health")!
        let deadline = ContinuousClock.now + .seconds(4)
        let interval = Duration.milliseconds(150)
        repeat {
            try await Task.sleep(for:interval)
            let (bytes,_) = try await URLSession.shared.data(for:URLRequest(
                url:healthURL,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:2))
            let health = try JSONDecoder().decode(Health.self,from:bytes)
            if health.status == "ok", !health.credential_reload_pending, health.routes == expected { return }
        } while ContinuousClock.now < deadline
        throw AssistantError("本机模型服务还未载入该模型。未发送，请稍后再试。")
    }
}
