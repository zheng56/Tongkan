import Foundation

/// Temporary visual context is never passed to StudyArchive.
struct LiveMemory {
    struct Frame {
        let at: Date
        let jpeg: Data
    }
    struct Question {
        let text: String
        let history: String
        let frames: [Frame]
        let switched: Bool
    }

    static let seconds: TimeInterval = 60
    private static let sampleInterval: TimeInterval = 1
    private static let recallDelay: TimeInterval = 6
    private static let historyLimit = 1200
    private var recent: [Frame] = []
    private var previousWindow: Frame?
    private(set) var history = ""
    var hasFrame: Bool { !recent.isEmpty }

    mutating func observe(_ jpeg: Data, at time: Date) {
        recent.removeAll { time.timeIntervalSince($0.at) > Self.seconds }
        let frame = Frame(at:time,jpeg:jpeg)
        if let last = recent.last, floor(last.at.timeIntervalSince1970 / Self.sampleInterval)
            == floor(time.timeIntervalSince1970 / Self.sampleInterval) { recent.removeLast() }
        recent.append(frame)
    }

    mutating func pause() {
        previousWindow = recent.last ?? previousWindow
        recent.removeAll()
    }

    func question(_ text: String, at start: Date, includeImages: Bool) -> Question {
        guard includeImages, let last = recent.last else {
            return Question(text:text,history:history,frames:[],switched:false)
        }
        let past = previousWindow ?? recall(text,at:start)
        let frames = [past,last].compactMap { $0 }
        return Question(text:text,history:history,frames:frames,switched:previousWindow != nil)
    }

    private func recall(_ text: String, at start: Date) -> Frame? {
        let words = ["刚才","刚刚","之前","上一","前面","回看","刚那","刚的","秒前"]
        guard words.contains(where:text.contains) else { return nil }
        var delay = Self.recallDelay
        if let range = text.range(of:#"[0-9一二两三四五六七八九十]{1,3}(?=\s*秒前)"#,options:.regularExpression) {
            let spoken = String(text[range]).replacingOccurrences(of:"两",with:"二")
            let reader = NumberFormatter()
            reader.locale = Locale(identifier:"zh_CN")
            reader.numberStyle = .spellOut
            delay = Double(spoken) ?? reader.number(from:spoken)?.doubleValue ?? delay
        }
        let target = start.addingTimeInterval(-delay)
        guard let first = recent.first, target >= first.at.addingTimeInterval(-Self.sampleInterval) else { return nil }
        return recent.dropLast().min { abs($0.at.timeIntervalSince(target)) < abs($1.at.timeIntervalSince(target)) }
    }

    mutating func remember(_ question: Question, answer: String) {
        if question.switched { previousWindow = nil }
        history = String((history + "\n问 " + question.text + "\n答 " + answer).suffix(Self.historyLimit))
    }
}
