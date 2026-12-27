import AppKit
import SwiftUI

@main
struct Check {
    @MainActor static func main() async throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        let speech = Speech()
        let scratch = URL(fileURLWithPath:CommandLine.arguments[1]).deletingLastPathComponent()
        try checkResume(scratch)
        try await LiveCheck.verify(scratch)
        try await APICheck.run()
        try CatalogCheck.verify(scratch)
        try RevisionCheck.run(scratch.appendingPathComponent("revision"))
        let room = Room(speech:speech,storage:scratch.appendingPathComponent("notes"))
        room.beginCapture("视频测试",mode:.newStudy)
        room.study.source = Source(title:"分镜教程 · 镜头运动的三种方法",link:"https://www.bilibili.com/video/BVdemo/?p=2",author:"同看测试")
        room.study.take(Data(),caption:"测试",time:0,position:246)
        let jobs = Jobs()
        let panel = Panel(room:room,speech:speech,jobs:jobs,live:LiveCompanion(),shortcut:"⌃⌥空格",collapse:{})
        let host = NSHostingView(rootView:panel)
        let window = NSWindow(contentRect:NSRect(x:0,y:0,width:466,height:420),styleMask:[.borderless],backing:.buffered,defer:false)
        window.contentView = host
        host.setFrameSize(host.fittingSize)
        window.setContentSize(host.fittingSize)
        host.layoutSubtreeIfNeeded()
        guard let snapshot = host.bitmapImageRepForCachingDisplay(in:host.bounds) else { fatalError("window missing") }
        host.cacheDisplay(in:host.bounds, to:snapshot)
        let out = URL(fileURLWithPath:CommandLine.arguments[1])
        try snapshot.representation(using:.png,properties:[:])?.write(to:out)
        print("Panel",host.fittingSize)
        try verifyArchive(room, jpeg:snapshot.representation(using:.jpeg,properties:[:])!)
        var sample = Study()
        for sec in stride(from:0,to:4500,by:2) {
            sample.take(Data([0,1]),caption:"画面 \(sec)",time:sec)
            if sec%30==0 { sample.hear("讲解 \(sec)",at:sec) }
        }
        sample.bookmark()
        assert(sample.frames(summary:true).count <= 7 && sample.pictures.count==120)
        assert(sample.transcript(summary:true).contains("讲解 0"))
        assert(sample.transcript(summary:false).contains("4498"))
        try verifyModels(sample)
        let pending = try Operator.parse(Data(#"{"status":"awaiting_input","requests":[{"id":"1","status":"pending","payload":{"approvals":[{"tool":"terminal","args":{"shell_command":"uname -sm"}}]}}]}"#.utf8))
        assert(pending.approval?.details.contains("uname -sm")==true)
        let completed = try await Operator.progress(.init(target:.ubuntu,id:"comfly-check"))
        assert(completed.status=="succeeded" && completed.answer?.contains("Linux aarch64")==true)
        try await Operator.verify(.ubuntu)
        print("Passed timeline, privacy, action preview, Ubuntu and recorded task checks")
    }

    @MainActor static func checkResume(_ scratch: URL) throws {
        let room = Room(speech:Speech(),storage:scratch.appendingPathComponent("resumed"))
        room.beginCapture("教程",mode:.newStudy)
        let id = room.study.id
        room.history = "之前的提问"
        room.study.source.link = "https://youtu.be/demo"
        room.study.take(Data([1]),caption:"白模",time:0,position:42)
        room.study.hear("片段一",at:0)
        room.mark(.key)
        let original = room.saved
        room.pause()
        assert(room.paused && !room.watching && room.study.latest?.photo == Data([1]))
        room.beginCapture("Blender",mode:.resume)
        assert(room.watching && room.study.id == id && room.study.latest == nil)
        assert(room.history == "之前的提问" && room.study.source.link.isEmpty)
        room.study.take(Data([2]),caption:"成片",time:1)
        room.mark(.capture)
        let study = room.study
        assert(original != nil && room.saved == original && study.canCompare)
        assert(study.frames(summary:false).compactMap(\.photo) == [Data([1]),Data([2])])
        let archive = StudyArchive(study,discussion:room.history)
        assert(archive.highlights.first?.backLink == "https://youtu.be/demo?t=42")
        assert(archive.highlights.last?.backLink == nil && archive.highlights.last?.speech == "")
        assert(archive.timeline.contains("重新录制") && archive.source.title == "教程")
        try verifyComparison(study)
        room.study.finishComparison()
        assert(room.study.frames(summary:false).count == 1)
        room.stop()
        assert(!room.watching && !room.paused && room.study.id == id)
        room.beginCapture("新项目",mode:.newStudy)
        assert(room.study.id != id && room.history.isEmpty && !room.study.hasMaterial)
        print("Passed pause, cross-window resume, image opt-out and source isolation")
    }

    static func verifyComparison(_ study: Study) throws {
        let library = try ComflyCatalog.parse(Data(contentsOf:URL(fileURLWithPath:"comfly_pricing.json")))
        let model = library.first { $0.id == "gpt-4.1-mini" }!
        for include in [true,false] {
            let request = try Tutor.makeRequest(.init(study:study,question:"变了什么",previous:"",summary:false,
                                                      sendImages:include,model:model))
            let payload = String(decoding:request.httpBody!,as:UTF8.self)
            assert(payload.components(separatedBy:"base64,").count == (include ? 3 : 1))
            assert(payload.contains("第一张是上次停止采集前的画面") == include)
        }
    }

    static func verifyModels(_ sample: Study) throws {
        let models = try ComflyCatalog.parse(Data(contentsOf:URL(fileURLWithPath:"comfly_pricing.json")))
        for model in models.filter({ ["gpt-4.1-mini","deepseek-v4.1-flash-1214","kimi-k2.5","qwen-plus"].contains($0.id) }) {
            for summary in [true,false] {
                for images in [true,false] {
                    let input = Tutor.Request(study:sample,question:"提问",previous:"",summary:summary,sendImages:images,model:model)
                    let request = try Tutor.makeRequest(input)
                    let body = try JSONSerialization.jsonObject(with:request.httpBody!) as! [String:Any]
                    let text = String(decoding:request.httpBody!,as:UTF8.self)
                    assert(text.contains("image_url")==images && !text.contains("tool_calls"))
                    assert(request.url?.host == "127.0.0.1" && request.value(forHTTPHeaderField:"Authorization") == nil)
                    assert(body["model"] as? String == model.route && model.route.hasPrefix("noca/study-"))
                    assert(body["max_tokens"] as? Int == (summary ? 2400 : 900))
                    let thinking = body["thinking"] as? [String:String]
                    assert(model.id == StudyModel.deepSeekID ? thinking?["type"] == "disabled" : thinking == nil)
                }
            }
        }
        print("Passed study model routing for text, pictures, Q&A and recap")
    }

    @MainActor
    static func verifyArchive(_ room:Room, jpeg:Data) throws {
        for sec in 0...35 {
            room.study.take(jpeg,caption:"示例 <script> \(sec)",time:sec,position:sec < 20 ? sec+200 : sec-20)
        }
        room.study.hear("讲解示例",at:15)
        assert(!room.study.bookmark(.capture,at:0))
        assert(room.study.bookmark(.key,at:15,remark:"收藏"))
        assert(room.study.highlights.first?.frame.position == 215)
        room.mark(.skill)
        assert(room.saved != nil && room.writeFailure.isEmpty)
        let root = room.saved!
        let md = try String(contentsOf:root.appendingPathComponent("笔记.md"),encoding:.utf8)
        let page = try String(contentsOf:root.appendingPathComponent("笔记.html"),encoding:.utf8)
        assert(md.contains("p=2&t=215") && md.contains("p=2&t=15") && md.contains("讲解示例"))
        assert(!page.contains("<script>") && page.contains("<img"))
        assert(Source(link:"https://www.youtube.com/watch?v=demo&t=50").jump(17)?.absoluteString=="https://www.youtube.com/watch?v=demo&t=17")
        assert(Source(link:"https://example.com/v").jump(123)==nil)
        assert(Source.webURL("javascript:alert(1)")==nil)
        assert(MarkCommand.decode("刚才十秒钟前的画面保存下来。")?.delay==10)
        assert(MarkCommand.decode("这里帮我写一段总结")==nil)
        assert(MarkCommand.decode("记为 Skill")?.kind == .skill)
        room.clear()
        assert(FileManager.default.fileExists(atPath:root.appendingPathComponent("session.json").path))
        print("Passed screenshot, scrub, voice intent and local archive checks")
    }
}
