import Foundation

enum RevisionCheck {
    static func run(_ folder: URL) throws {
        let markdown = """
        ## 粗模预演

        **动作** 与 `机位`

        1. 手停住
        2. 转头

        |镜头|秒数|
        |---|---|
        |一|3|

        <script>alert(1)</script>

        [点击](javascript:alert) ![远程图片](https://example.com/test.png)
        """
        let html = NoteHTML.render(markdown)
        for tag in ["<h2>粗模预演</h2>","<strong>动作</strong>","<code>机位</code>","<li>","<table>","</table>"] {
            assert(html.contains(tag))
        }
        assert(!html.contains("<script>") && !html.contains("href=") && !html.contains("<img"))
        var study = Study()
        study.source.title = "预演 <script>"
        study.hear("镜头预演",at:56)
        let original = StudyArchive(study,discussion:markdown + String(repeating:"旧",count:1600))
        try original.write(to:folder)
        try verifyCopies(folder)
        try verifyInputs()
        print("Passed safe Markdown, copy isolation, evidence, OCR ordering and truncation checks")
    }

    static func verifyCopies(_ folder:URL) throws {
        let originals = ["session.json","笔记.md","笔记.html"].map { folder.appendingPathComponent($0) }
        let bytes = try originals.map { try Data(contentsOf:$0) }
        let note = try NoteRevision(folder:folder)
        let prompt = note.prompt("只讲机位")
        assert(prompt.contains("粗模预演") && prompt.contains("镜头预演") && prompt.contains("只讲机位"))
        assert(note.prompt("").contains("实操手册"))
        let formatted = try note.save()
        let revised = try note.save(rewrite:"## 新版本\n\n单独存放。")
        let page = try String(contentsOf:revised,encoding:.utf8)
        assert(revised != formatted && page.contains("新版本") && page.contains("对照原稿"))
        assert(!page.contains("<script>") && page.contains("&lt;script&gt;"))
        let edited = try String(contentsOf:revised.deletingPathExtension().appendingPathExtension("md"),encoding:.utf8)
        assert(edited.contains("新版本") && !edited.contains("粗模预演"))
        let after = try originals.map { try Data(contentsOf:$0) }
        assert(after == bytes)
    }

    static func verifyInputs() throws {
        var filter = CaptionFilter()
        let sidebar = CaptionFilter.Line(text:"相关推荐",bounds:CGRect(x:0.85,y:0.2,width:0.1,height:0.02))
        let caption = CaptionFilter.Line(text:"转头",bounds:CGRect(x:0.32,y:0.23,width:0.35,height:0.05))
        let first = filter.read([sidebar,caption])
        assert(first.hasPrefix("转头"))
        let changed = CaptionFilter.Line(text:"切机位",bounds:caption.bounds)
        let next = filter.read([sidebar,caption,changed])
        assert(next.hasPrefix("切机位"))
        let reply = Data(#"{"choices":[{"message":{"content":"未完成"},"finish_reason":"length"}]}"#.utf8)
        let warning = try Tutor.decodeAnswer(reply)
        assert(warning.contains("长度上限") && warning.contains("未完成"))
    }
}
