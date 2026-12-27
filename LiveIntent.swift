import Foundation

enum LiveIntent: Equatable {
    case ignore, pause, stop, ask(String)
    private static let separators = CharacterSet.punctuationCharacters.union(.whitespacesAndNewlines)

    static func parse(_ transcript: String, wakeRequired: Bool) -> Self {
        var phrase = transcript.trimmingCharacters(in:separators)
        if let prefix = phrase.range(of:#"^(?:你好[，, ]*)?同\s*看"#,options:.regularExpression) {
            phrase = String(phrase[prefix.upperBound...]).trimmingCharacters(in:separators)
        } else if wakeRequired { return .ignore }
        switch phrase {
        case "暂停","暂停陪伴","先暂停","暂停一下": return .pause
        case "停止","结束陪伴","停止陪伴","关闭陪伴": return .stop
        case "","嗯","哦","好","好的","谢谢","啊","算了","取消": return .ignore
        default: return phrase.count < 2 ? .ignore : .ask(phrase)
        }
    }
}
