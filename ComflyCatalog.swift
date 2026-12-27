import Foundation

enum ComflyCatalog {
    private struct Response: Decodable {
        let success: Bool
        let data: [Entry]
        let group_ratio: [String:Double]
    }
    private struct Entry: Decodable {
        let model_name: String
        let supported_endpoint_types: [String]?
        let categories: String?
        let input_modalities: String?
        let output_modalities: String?
        let enable_groups: [String]?
        let model_ratio: Double?
        let completion_ratio: Double?
        let model_price: Double?
        let quota_type: Int?
    }

    static func parse(_ bytes: Data) throws -> [StudyModel] {
        let catalog = try JSONDecoder().decode(Response.self,from:bytes)
        var seen = Set<String>()
        let rows = catalog.data.compactMap { entry -> StudyModel? in
            let id = entry.model_name
            guard entry.supported_endpoint_types?.contains("openai") == true,
                  entry.categories == nil || entry.categories == "text",
                  entry.output_modalities == nil || entry.output_modalities == "text",
                  id.range(of:"^[A-Za-z0-9][A-Za-z0-9_./:-]{0,120}$",options:.regularExpression) != nil,
                  let brand = brand(for:id.lowercased(),classified:entry.categories == "text"),
                  seen.insert(id).inserted else { return nil }
            let images = id == StudyModel.gptID ? true : entry.input_modalities.map { $0.split(separator:",").contains("image") }
            let rate = tokenRate(entry,group:catalog.group_ratio["default"])
            return StudyModel(id:id,brand:brand,images:images,price:price(entry,group:catalog.group_ratio["default"],tokens:rate),
                              standardGroup:entry.enable_groups?.contains("default") == true,rate:rate)
        }
        guard catalog.success, seen.contains(StudyModel.gptID), seen.contains(StudyModel.deepSeekID) else {
            throw AssistantError("目录不完整，保留原列表。")
        }
        return rows
    }

    private static func brand(for id: String, classified: Bool) -> String? {
        let excluded = ["image","banana","dalle","-tts","-asr","-audio","-realtime","embedding",
                        "rerank","-video","-livetranslate","transcribe","-mt-","-instruct-0914","gizmo","-file_upload"]
        guard !excluded.contains(where:id.contains) else { return nil }
        let brands: [(String,[String])] = [
            ("DeepSeek",["deepseek","mai-ds-"]), ("阿里 · 千问",["qwen","qvq","qwq","tongyi-"]),
            ("Kimi",["kimi","moonshot"]), ("豆包",["doubao-seed-"]), ("智谱 GLM",["glm-"]),
            ("MiniMax",["minimax-m","minimax-h3"]), ("小米 MiMo",["mimo-"]),
            ("OpenAI",["gpt-","net-gpt","chatgpt","chat-latest","o1","o3","o4","codex-mini"]),
            ("Claude",["claude-"]), ("Gemini",["gemini-"]), ("Grok",["grok-"]), ("Llama",["llama-"])
        ]
        return brands.first { $0.1.contains(where:id.hasPrefix) }?.0 ?? (classified ? "其他" : nil)
    }

    private static func tokenRate(_ entry: Entry, group: Double?) -> LiveMeter.Rate? {
        guard entry.enable_groups?.contains("default") == true, let group, entry.quota_type == 0,
              let ratio = entry.model_ratio, let output = entry.completion_ratio else { return nil }
        let pricePerRatio = 2.0
        let input = pricePerRatio * ratio * group
        return .init(input:input,output:input * output)
    }

    private static func price(_ entry: Entry, group: Double?, tokens: LiveMeter.Rate?) -> String {
        guard entry.enable_groups?.contains("default") == true, let group else { return "其他分组" }
        func amount(_ value: Double) -> String { String(format:"%.4g",value) }
        if entry.quota_type == 1, let perCall = entry.model_price { return "每次 " + amount(perCall * group) }
        guard let tokens else { return "价格待确认" }
        return "入 " + amount(tokens.input) + " / 出 " + amount(tokens.output)
    }
}
