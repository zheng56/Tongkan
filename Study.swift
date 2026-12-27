import Foundation

struct Study {
    struct Moment {
        let time: Int
        let text: String
        let photo: Data?
        var position: Int?
        var segment = 0
        var label: String {
            let seconds = position ?? time
            let clock = String(format:"%02d:%02d",seconds / 60,seconds % 60)
            return (position == nil ? "学习 " : "视频 ") + clock
        }
    }
    enum Mark: String, Codable {
        case capture = "截图", key = "重点", skill = "Skill 灵感"
    }
    struct Highlight: Identifiable {
        let id = UUID()
        let frame: Moment
        let kind: Mark
        let remark: String
        var file: String { "images/\(id.uuidString).jpg" }
    }
    static let rewindSeconds = 30
    let id = UUID()
    private(set) var sources = [Source()]
    private var segment: Int { sources.count - 1 }
    var source: Source {
        get { sources[segment] }
        set { sources[segment] = newValue }
    }
    private var beforePause: Moment?
    var canCompare: Bool { beforePause != nil && latest != nil }

    mutating func resume(with window: Source) {
        beforePause = latest ?? beforePause
        rewindBuffer.removeAll()
        lastCaption = ""
        sources.append(window)
        moments.append(Moment(time:elapsed,text:"重新录制 · " + window.displayName + "（中间未采集）",
                              photo:nil,segment:segment))
    }

    mutating func finishComparison() {
        beforePause = nil
    }
    var start = Date()
    private(set) var moments: [Moment] = []
    private(set) var pictures: [Moment] = []
    private(set) var highlights: [Highlight] = []
    private(set) var lastCaption = ""
    private(set) var rewindBuffer: [Moment] = []
    var latest: Moment? { rewindBuffer.last }
    var elapsed: Int { max(0, Int(Date().timeIntervalSince(start))) }
    var hasMaterial: Bool { latest != nil || !moments.isEmpty }

    mutating func take(_ image: Data, caption: String, time: Int, position: Int? = nil) {
        let frame = Moment(time:time,text:caption,photo:image,position:position,segment:segment)
        if rewindBuffer.last?.time == time { rewindBuffer.removeLast() }
        rewindBuffer.append(frame)
        rewindBuffer.removeAll { time - $0.time > Self.rewindSeconds }
        if time - (pictures.last?.time ?? -30) >= 30 { pictures.append(frame) }
        if pictures.count > 120 { pictures.removeFirst() }
        if caption != lastCaption && !caption.isEmpty {
            moments.append(Moment(time:time,text:"画面文字 " + caption,photo:nil,position:position,segment:segment))
            lastCaption = caption
        }
    }

    mutating func hear(_ words: String, at time: Int) {
        let nearest = rewindBuffer.min { abs($0.time - time) < abs($1.time - time) }
        let position = nearest.flatMap { abs($0.time - time) <= 1 ? $0.position : nil }
        if !words.isEmpty { moments.append(Moment(time:time,text:"讲解 " + words,photo:nil,position:position,segment:segment)) }
    }

    @discardableResult
    mutating func bookmark(_ kind: Mark = .key, at time: Int? = nil, remark: String = "") -> Bool {
        guard let frame = Self.preview(at:time,from:rewindBuffer) else { return false }
        record(frame,kind:kind,remark:remark)
        return true
    }

    mutating func record(_ frame: Moment, kind: Mark, remark: String) {
        let entry = Highlight(frame:frame,kind:kind,remark:remark)
        highlights.append(entry)
        let details = [kind.rawValue,remark,frame.text].filter { !$0.isEmpty }.joined(separator:" · ")
        moments.append(Moment(time:frame.time,text:details,photo:frame.photo,position:frame.position,segment:frame.segment))
    }

    static func preview(at time: Int?, from rewindBuffer: [Moment]) -> Moment? {
        guard let time else { return rewindBuffer.last }
        guard time >= 0, let chosen = rewindBuffer.min(by:{ abs($0.time - time) < abs($1.time - time) }),
              abs(chosen.time - time) <= 1 else { return nil }
        return chosen
    }

    func context(summary: Bool) -> [Moment] {
        let ordered = moments.sorted { $0.time < $1.time }
        if !summary { return Array(ordered.suffix(32)) }
        let essentials = ordered.filter { !$0.text.hasPrefix("画面文字 ") }
        let captions = ordered.filter { $0.text.hasPrefix("画面文字") }
        return (sample(essentials, count:90) + sample(captions, count:72)).sorted { $0.time < $1.time }
    }

    func sample(_ list: [Moment], count: Int) -> [Moment] {
        guard list.count > count else { return list }
        return (0..<count).map { list[$0 * (list.count - 1) / (count - 1)] }
    }

    func frames(summary: Bool) -> [Moment] {
        guard let latest else { return [] }
        guard summary else { return [beforePause, latest].compactMap { $0 } }
        let marks = highlights.map(\.frame)
        let remaining = beforePause == nil ? 6 : 5
        let pool = sample(marks,count:3) + sample(pictures,count:remaining - min(marks.count,3))
            + [beforePause].compactMap { $0 }
        var selected = [Moment]()
        for item in pool + [latest] where !selected.contains(where: { $0.segment == item.segment && $0.time == item.time }) {
            selected.append(item)
        }
        return selected.sorted { $0.time < $1.time }
    }

    func transcript(summary: Bool) -> String {
        context(summary:summary).map { "[\($0.label)] " + $0.text.prefix($0.text.hasPrefix("讲解") ? 230 : 104) }
            .joined(separator:"\n")
    }
}
