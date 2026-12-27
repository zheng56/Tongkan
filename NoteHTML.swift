import Foundation

enum NoteHTML {
    private typealias Block = PresentationIntent.IntentType

    static func escape(_ text: String) -> String {
        text.replacingOccurrences(of:"&",with:"&amp;").replacingOccurrences(of:"<",with:"&lt;")
            .replacingOccurrences(of:">",with:"&gt;").replacingOccurrences(of:"\"",with:"&quot;")
    }

    static func render(_ markdown: String) -> String {
        do {
            let parsed = try AttributedString(markdown:markdown)
            var stack = [Block]()
            var html = ""
            for run in parsed.runs {
                let blocks = Array((run.presentationIntent?.components ?? []).reversed())
                let shared = zip(stack,blocks).prefix { $0.identity == $1.identity }.count
                html += close(stack.dropFirst(shared))
                for item in blocks.dropFirst(shared) {
                    if case .table = item.kind { html += "<figure>" }
                    html += "<" + tag(item) + ">"
                }
                let raw = String(parsed[run.range].characters)
                if blocks.last.map(tag) != "hr" { html += inline(raw,style:run.inlinePresentationIntent ?? []) }
                stack = blocks
            }
            return html + close(stack[...])
        } catch {
            NSLog("同看无法解析 Markdown，改用纯文本")
            return "<pre>" + escape(markdown) + "</pre>"
        }
    }

    private static func tag(_ block: Block) -> String {
        switch block.kind {
        case .header(level:let depth): return "h" + String(max(2,min(depth,6)))
        case .paragraph: return "p"
        case .blockQuote: return "blockquote"
        case .orderedList: return "ol"
        case .unorderedList: return "ul"
        case .listItem: return "li"
        case .codeBlock: return "pre"
        case .thematicBreak: return "hr"
        case .table: return "table"
        case .tableHeaderRow, .tableRow: return "tr"
        case .tableCell: return "td"
        @unknown default: return "div"
        }
    }

    private static func close(_ blocks: ArraySlice<Block>) -> String {
        blocks.reversed().map { item in
            switch item.kind {
            case .thematicBreak: return ""
            case .table: return "</table></figure>"
            default: return "</" + tag(item) + ">"
            }
        }.joined()
    }

    private static func inline(_ raw: String, style: InlinePresentationIntent) -> String {
        if style.contains(.lineBreak) { return "<br>" }
        var value = escape(raw)
        if style.contains(.stronglyEmphasized) { value = "<strong>" + value + "</strong>" }
        if style.contains(.emphasized) { value = "<em>" + value + "</em>" }
        if style.contains(.code) { value = "<code>" + value + "</code>" }
        if style.contains(.strikethrough) { value = "<s>" + value + "</s>" }
        return value
    }

    static func page(title: String, subtitle: String, body: String) -> String {
        """
        <!doctype html><html lang="zh-CN"><head><meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1">
        <meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src 'self' file:; style-src 'unsafe-inline'">
        <title>\(escape(title)) · 同看</title><style>
        *{box-sizing:border-box}body{font:16px/1.82 -apple-system,"PingFang SC",sans-serif;margin:auto;max-width:824px;padding:44px 22px 14vh;color:#203439;background:#f3f6f5;overflow-wrap:anywhere}
        header{padding:0 6px 8px}.brand,small,summary{font-size:14px;color:#4b6569}.brand{color:#00695c;font-weight:650;letter-spacing:.12em}
        h1,h2,h3,h4{line-height:1.45;text-wrap:pretty}h1{font-size:clamp(24px,5vw,31px);letter-spacing:-.02em;margin:.45em 0}
        h2{font-size:22px;margin:1.8em 0 .55em;border-top:1px solid #dfebe7;padding-top:1.35em}h3{font-size:18px;margin:1.4em 0 .45em}
        :is(section,article)>:first-child{border:0;padding-top:0;margin-top:0}section,article,details{background:white;border:1px solid #e0eae6;padding:clamp(16px,4vw,36px);margin:16px 0;border-radius:17px}
        p{margin:.68em 0}li>p{margin:.28em 0}ol,ul{padding-left:1.6em}li::marker{color:#007567;font-weight:650}
        strong,b,a,summary{color:#006457}summary{cursor:pointer;font-weight:600}blockquote{margin:1em 0 1.45em;padding:10px 18px;background:#edf8f5;border-left:4px solid #0f8878;border-radius:0 10px 10px 0}
        blockquote p{margin:.25em 0}hr{border:0;border-top:1px solid #d8e6e0;margin:1.6em 0}hr+h2{margin-top:0;border:0;padding-top:0}img{width:100%;border-radius:10px}
        figure{margin:1em 0;overflow:auto}table{border-collapse:collapse;font-size:15px;width:100%;line-height:1.6}td{padding:10px 12px;border-bottom:1px solid #dde9e4;vertical-align:top;min-width:7em}
        tr:first-child{background:#e8f5ef;font-weight:650;color:#105c50}code,pre{font:14px/1.75 ui-monospace,monospace;background:#f0f5f4;border-radius:5px;padding:.16em .35em}
        pre,.timeline{white-space:pre-wrap}pre{padding:16px}.timeline{font-size:14px;color:#546665}
        @media print{body{padding:0;background:white}section,article{border:none;padding:0}h2,h3{break-after:avoid}tr,blockquote{break-inside:avoid}details:not([open]){display:none}}
        </style></head><body><header><div class="brand">同看　/　\(escape(subtitle))</div><h1>\(escape(title))</h1></header>
        \(body)</body></html>
        """
    }
}
