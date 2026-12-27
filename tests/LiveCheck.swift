import SwiftUI

@MainActor
final class LiveCheck: LiveInput, VoiceChannel {
    var onFrame: ((Data,String,Date) -> Void)?
    var onState: ((Bool,String) -> Void)?
    var preview: ((String) -> Void)?
    var heard: ((String,Date) -> Void)?
    var failed: ((String) -> Void)?
    var finishedReading: (() -> Void)?
    var prompts = [LiveMemory.Question]()
    var reads = [String]()
    var cycles = 0
    var interrupt = false
    func listen() { cycles += 1 }
    func stop() {}
    func speak(_ text: String) { reads.append(text) }
    func select() { onState?(true,"") }
    func stop(_ note: String) { onState?(false,note) }

    func respond(_ question: LiveMemory.Question, _ model: StudyModel) async throws -> Tutor.Reply {
        prompts.append(question)
        if interrupt { try await Task.sleep(for:.seconds(10)) }
        return Tutor.Reply(text:"先看左上角",usage:.init(prompt_tokens:3000,completion_tokens:300))
    }

    static func verify(_ scratch: URL) async throws {
        let library = ModelLibrary(useCache:false)
        let mini = library.models.first { $0.id == StudyModel.gptID }!
        let astra = library.models.first { $0.id == "gpt-6.3-astra" }!
        let usage = LiveMeter.Usage(prompt_tokens:3000,completion_tokens:300)
        assert(abs(mini.rate!.estimate(usage) - 0.00144) < 1e-9)
        assert(abs(astra.rate!.estimate(usage) - 0.036) < 1e-9)
        assert(LiveIntent.parse("你好，同看，右边怎么设置？",wakeRequired:true) == .ask("右边怎么设置"))
        assert(LiveIntent.parse("旁边在说话",wakeRequired:true) == .ignore)
        assert(LiveIntent.parse("同看！",wakeRequired:true) == .ignore)
        assert(LiveIntent.parse("停止陪伴",wakeRequired:false) == .stop)
        let mock = LiveCheck()
        let live = LiveCompanion(video:mock,voice:mock,respond:mock.respond)
        live.start(mini)
        let now = Date()
        mock.heard?("同看，画面讲了什么", now)
        mock.heard?("这是视频声音", now)
        assert(live.meter.requests == 0 && mock.cycles == 3)
        for age in (0...80).reversed() {
            mock.onFrame?(Data([UInt8(age)]),"",now.addingTimeInterval(-Double(age)))
        }
        mock.heard?("同看，10秒前的怎么做",now)
        mock.heard?("同看，不要重复",now)
        try await waitFor(.speaking,in:live)
        assert(mock.prompts.count == 1 && mock.reads.count == 1)
        assert(mock.prompts[0].frames.map(\.jpeg) == [Data([10]),Data([0])])
        assert(live.meter.total.contains("0.00144"))
        try preview(live,library:library,scratch:scratch)
        try await mock.testSwitch(live,model:mini)
        try mock.testRequests(mini)
        print("Passed live speech, wake control, 2-frame recall, interruption, privacy and billing")
    }

    func testSwitch(_ live: LiveCompanion, model: StudyModel) async throws {
        finishedReading?()
        assert(live.phase == .listening)
        heard?("同看暂停",Date())
        onFrame?(Data([88]),"",Date())
        preview?("过期内容")
        heard?("同看再问一次",Date())
        assert(live.words.isEmpty && live.phase == .paused && live.meter.requests == 1)
        live.start(model)
        onFrame?(Data([42]),"",Date())
        heard?("同看，哪里不同",Date())
        try await Self.waitFor(.speaking,in:live)
        assert(prompts.last!.history.contains("左上角"))
        assert(prompts.last!.switched && prompts.last!.frames.map(\.jpeg) == [Data([0]),Data([42])])
        live.skipReading()
        heard?("同看，结束陪伴",Date())
        assert(live.phase == .off && live.answer.isEmpty && live.words.isEmpty)
        live.attach = false
        live.wakeRequired = false
        live.start(model)
        heard?("请解释",Date())
        try await Self.waitFor(.speaking,in:live)
        assert(prompts.last!.history.isEmpty && prompts.last!.frames.isEmpty && live.meter.requests == 1)
        finishedReading?()
        interrupt = true
        heard?("请再解释",Date())
        assert(live.phase == .waiting)
        live.pause()
        live.stop()
        try await Task.sleep(for:.milliseconds(40))
        assert(live.phase == .off && live.answer.isEmpty && reads.count == 3)
    }

    func testRequests(_ model: StudyModel) throws {
        for q in prompts {
            let bytes = try Tutor.liveRequest(q,model:model).httpBody!
            let json = String(decoding:bytes,as:UTF8.self)
            assert(json.components(separatedBy:"base64,").count == q.frames.count+1)
            assert(json.contains("中文语音助手") && !json.contains("tool_calls"))
        }
        var memory = LiveMemory()
        let now = Date()
        for i in 0...120 { memory.observe(Data([1]),at:now.addingTimeInterval(Double(i)-120)) }
        assert(memory.question("十秒前",at:now,includeImages:true).frames.first?.at == now.addingTimeInterval(-10))
        assert(memory.question("80秒前",at:now,includeImages:true).frames.count == 1)
        assert(memory.question("刚才",at:now,includeImages:true).frames.count == 2)
        assert(memory.question("现在",at:now,includeImages:true).frames.count == 1)
        let response = Data(#"{"choices":[{"message":{"content":"可以"}}],"usage":{"prompt_tokens":80,"completion_tokens":20}}"#.utf8)
        let reply = try Tutor.decodeReply(response)
        assert(reply.text == "可以" && reply.usage?.prompt_tokens == 80)
    }

    static func waitFor(_ phase: LiveCompanion.Phase, in live: LiveCompanion) async throws {
        for _ in 0..<50 where phase != live.phase { try await Task.sleep(for:.milliseconds(10)) }
        assert(live.phase == phase)
    }

    static func preview(_ live:LiveCompanion, library:ModelLibrary, scratch:URL) throws {
        let view = LivePanel(live:live,library:library).padding(20).frame(width:466).background(Color(nsColor:.windowBackgroundColor))
        let host = NSHostingView(rootView:view)
        let window = NSWindow(contentRect:NSRect(origin:.zero,size:host.fittingSize),
                              styleMask:.borderless,backing:.buffered,defer:false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let shot = host.bitmapImageRepForCachingDisplay(in:host.bounds)!
        host.cacheDisplay(in:host.bounds,to:shot)
        try shot.representation(using:.png,properties:[:])!.write(to:scratch.appendingPathComponent("live.png"))
    }
}
