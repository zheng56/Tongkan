import Foundation

struct StudyModel: Identifiable {
    let id: String
    let brand: String
    let images: Bool?
    let price: String
    let standardGroup: Bool
    let rate: LiveMeter.Rate?

    var site: APISite? = nil
    var provider: String { site?.name ?? "Comfly" }

    static let gptID = "gpt-4.1-mini"
    static let deepSeekID = "deepseek-v4.1-flash-1214"

    var route: String {
        if let site { return "direct." + site.id + "." + id }
        switch id {
        case Self.gptID: return "noca/study-gpt"
        case Self.deepSeekID: return "noca/study-deepseek"
        default: return "noca/study-model-" + id
        }
    }

    var label: String { brand + " · " + id }
    var vision: String {
        switch images {
        case true: return "可附图"
        case false: return "仅文字"
        default: return "识图待确认"
        }
    }

    var status: String {
        if let previous = UserDefaults.standard.string(forKey:"result." + route) { return previous }
        if site != nil { return "未测试" }
        switch id {
        case Self.gptID, Self.deepSeekID: return "曾接通"
        case "qwen3-vl-flash", "qwen3-vl-flash-2026-01-22", "qwen2.5-vl-3b-instruct",
             "doubao-seed-2-0-mini-260215": return "曾失败"
        default: return "未测试"
        }
    }

    func matches(_ query: String) -> Bool {
        let aliases = brand.contains("Kimi") ? " 月之暗面 Moonshot" : (brand.contains("千问") ? " 通义千问 Qwen 阿里云" : "")
        let text = (label + aliases).lowercased()
        return query.lowercased().split(whereSeparator: \.isWhitespace).allSatisfy { text.contains($0) }
    }
}
