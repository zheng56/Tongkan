import Foundation

struct LiveMeter {
    struct Usage: Decodable {
        let prompt_tokens: Int
        let completion_tokens: Int
    }
    struct Rate {
        let input: Double
        let output: Double
        func estimate(_ usage: Usage) -> Double {
            let perMillion = 1_000_000.0
            return (Double(usage.prompt_tokens) * input + Double(usage.completion_tokens) * output) / perMillion
        }
    }
    private(set) var requests = 0
    private(set) var priced = 0
    private(set) var amount = 0.0
    private(set) var last = ""

    mutating func begin() {
        requests += 1
        last = "等待模型返回用量"
    }
    mutating func finish(_ usage: Usage?, rate: Rate?) {
        guard let usage else { last = "本次用量未知"; return }
        last = "上次输入 \(usage.prompt_tokens) · 输出 \(usage.completion_tokens) Token"
        guard let rate else { return }
        priced += 1
        amount += rate.estimate(usage)
    }
    var total: String {
        let sum = String(format:"%.5f",amount)
        let missing = requests - priced
        let price = priced == 0 ? "" : " · 估算 " + sum
        return "本轮 \(requests) 次提问" + price + (missing > 0 ? " · \(missing) 次待核费" : "")
    }
}
