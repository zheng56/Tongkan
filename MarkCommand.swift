import Foundation

struct MarkCommand: Equatable {
    let kind: Study.Mark
    let delay: Int

    static func decode(_ words: String) -> MarkCommand? {
        let cleaned = words.replacingOccurrences(of:"秒钟前",with:"秒前").replacingOccurrences(of:"刚才那个",with:"").lowercased().components(separatedBy:.punctuationCharacters.union(.whitespacesAndNewlines)).joined()
        let commands: [(Study.Mark,[String])] = [
            (.capture,["截图","截个图","截一张图","截张图","保存这张图","这张图保存下来","截屏"]),
            (.key,["重点","记重点","标记重点","这里记一下","这个记一下","记一下","记下来","标记一下","标记这里","记为重点","记个重点"]),
            (.skill,["记为skill","记为技能","标记为skill","记一个skill","记成skill","记录技能"])
        ]
        var text = cleaned
        for lead in ["请","帮我","把","刚才"] where text.hasPrefix(lead) { text.removeFirst(lead.count) }
        var delay = 0
        if let separator = text.range(of:"秒前") {
            let number = String(text[..<separator.lowerBound])
            let named = ["五":5,"十":10,"十五":15,"二十":20,"三十":30]
            guard let seconds = Int(number) ?? named[number], (1...Study.rewindSeconds).contains(seconds) else { return nil }
            delay = seconds
            text = String(text[separator.upperBound...])
            for suffix in ["的画面","的","画面","帮我"] where text.hasPrefix(suffix) { text.removeFirst(suffix.count) }
            if text == "保存下来" || text.isEmpty { text = "截图" }
        }
        for (kind,phrases) in commands where phrases.contains(text) {
            return MarkCommand(kind:kind,delay:delay)
        }
        return nil
    }
}
