import Foundation

struct CaptionFilter {
    struct Line {
        let text: String
        let bounds: CGRect
    }
    private var recurring = Set<String>()
    private static let maxCharacters = 320

    mutating func read(_ lines: [Line]) -> String {
        let keys = lines.map { $0.text.filter { $0.isLetter || $0.isNumber } }
        defer { recurring = Set(keys) }
        let ordered = lines.indices.sorted { left,right in
            let lhs = priority(lines[left].bounds,stable:recurring.contains(keys[left]))
            let rhs = priority(lines[right].bounds,stable:recurring.contains(keys[right]))
            return lhs == rhs ? left < right : lhs > rhs
        }
        let words = ordered.map { lines[$0].text }.joined(separator:" ")
        return String(words.prefix(Self.maxCharacters))
    }

    // Vision 的原点在左下，优先保留播放器中下部的新字幕，固定侧栏排在最后。
    private func priority(_ box: CGRect, stable: Bool) -> Int {
        let central = (0.13...0.78).contains(box.midX)
        let lower = (0.08...0.42).contains(box.midY)
        return (central ? 4 : 0) + (stable ? 0 : 2) + (lower ? 1 : 0)
    }
}
