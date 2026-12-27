import Foundation

struct StudyArchive: Encodable {
    struct Item: Encodable {
        let kind: Study.Mark
        let label: String
        let elapsed: Int
        let position: Int?
        let image: String
        let backLink: String?
        let remark: String
        let caption: String
        let speech: String
        let jpeg: Data?
        enum CodingKeys: CodingKey {
            case kind, label, elapsed, position, image, backLink, remark, caption, speech
        }
    }
    static let library = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Tongkan/notes",isDirectory:true)
    let version = 1
    let id: UUID
    let started: Date
    let source: Source
    let sources: [Source]
    let highlights: [Item]
    let discussion: String
    let timeline: String

    init(_ study: Study, discussion: String) {
        id = study.id
        started = study.start
        sources = study.sources
        source = study.sources[0]
        self.discussion = discussion
        timeline = study.transcript(summary:true)
        let lectures = study.moments.filter { $0.text.hasPrefix("讲解 ") }
        highlights = study.highlights.map { mark in
            let frame = mark.frame
            let audio = lectures.last { $0.segment == frame.segment && $0.time <= frame.time && frame.time - $0.time <= 36 }
            return Item(kind:mark.kind,label:frame.label,elapsed:frame.time,position:frame.position,
                        image:mark.file,backLink:study.sources[frame.segment].jump(frame.position)?.absoluteString,
                        remark:mark.remark,caption:frame.text,speech:audio?.text ?? "",jpeg:frame.photo)
        }
    }

    var folder: String {
        let date = DateFormatter()
        date.locale = Locale(identifier:"en_US_POSIX")
        date.dateFormat = "yyyyMMdd_HHmmss"
        return date.string(from:started) + "_" + id.uuidString.prefix(8).lowercased()
    }

    func write(to directory: URL) throws {
        let files = FileManager.default
        try files.createDirectory(at:directory.appendingPathComponent("images"),withIntermediateDirectories:true,
                                  attributes:[.posixPermissions:0o700])
        for mark in highlights {
            let url = directory.appendingPathComponent(mark.image)
            if !files.fileExists(atPath:url.path), let jpeg = mark.jpeg {
                try jpeg.write(to:url,options:.atomic)
            }
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted,.sortedKeys,.withoutEscapingSlashes]
        try encoder.encode(self).write(to:directory.appendingPathComponent("session.json"),options:.atomic)
        try markdown.write(to:directory.appendingPathComponent("笔记.md"),atomically:true,encoding:.utf8)
        try html.write(to:directory.appendingPathComponent("笔记.html"),atomically:true,encoding:.utf8)
    }

    private func plain(_ text: String) -> String {
        NoteHTML.escape(text).replacingOccurrences(of:"[",with:"&#91;").replacingOccurrences(of:"]",with:"&#93;")
    }

    var markdown: String {
        var sections = ["# " + plain(source.displayName), started.formatted()]
        if let url = Source.webURL(source.link) { sections.append("[原视频](<\(url.absoluteString)>)") }
        if !source.author.isEmpty { sections.append("作者 " + plain(source.author)) }
        if !highlights.isEmpty { sections.append("## 重点与截图") }
        for mark in highlights {
            let time = mark.backLink.map { "[\(mark.label)](<\($0)>)" } ?? mark.label
            sections.append("### \(time) · \(mark.kind.rawValue)")
            if !mark.remark.isEmpty { sections.append(plain(mark.remark)) }
            sections.append("![\(mark.label)](\(mark.image))")
            if !mark.caption.isEmpty { sections.append("画面文字  " + plain(mark.caption)) }
            if !mark.speech.isEmpty { sections.append(plain(mark.speech)) }
        }
        if !discussion.isEmpty { sections.append(discussion) }
        if !timeline.isEmpty { sections += ["## 抽样时间线",plain(timeline).replacingOccurrences(of:"\n",with:"  \n")] }
        return sections.joined(separator:"\n\n")
    }

    var html: String {
        let link = Source.webURL(source.link).map { "<a href=\"\(NoteHTML.escape($0.absoluteString))\">回到原视频 ↗</a>" } ?? ""
        let cards = highlights.map { item in
            let stamp = item.backLink.map { "<a href=\"\(NoteHTML.escape($0))\">\(item.label) ↗</a>" } ?? item.label
            return """
            <article><b>\(stamp)　·　\(item.kind.rawValue)</b><h3>\(NoteHTML.escape(item.remark))</h3>
            <img loading="lazy" src="\(item.image)" alt="\(item.label)">
            <small>\(NoteHTML.escape(item.caption))</small><p>\(NoteHTML.escape(item.speech))</p></article>
            """
        }.joined()
        let discussionHTML = discussion.isEmpty ? "" : "<section>" + NoteHTML.render(discussion) + "</section>"
        let content = """
        <small>\(NoteHTML.escape(started.formatted()))　\(NoteHTML.escape(source.author))　\(link)　·　\(highlights.count) 个标记</small>
        \(discussionHTML)\(cards)
        <details><summary>查看抽样时间线</summary><p class="timeline">\(NoteHTML.escape(timeline))</p></details>
        """
        return NoteHTML.page(title:source.displayName,subtitle:"学习笔记",body:content)
    }
}
