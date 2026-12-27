import Combine
import Foundation

@MainActor
final class LiveCompanion: ObservableObject {
    enum Phase { case off, selecting, listening, waiting, speaking, paused }
    @Published private(set) var phase = Phase.off
    @Published private(set) var status = "只看你选的窗口，结束后清除临时画面和对话。"
    @Published private(set) var words = ""
    @Published private(set) var answer = ""
    @Published private(set) var meter = LiveMeter()
    @Published var wakeRequired = true
    @Published var attach = true
    typealias Respond = (LiveMemory.Question,StudyModel) async throws -> Tutor.Reply
    private let video: LiveInput
    private let voice: VoiceChannel
    private let respond: Respond
    private var memory = LiveMemory()
    private var model: StudyModel?
    private var pending: Task<Void,Never>?
    private var session = UUID()
    var active: Bool { phase != .off && phase != .paused }
    var engaged: Bool { phase != .off }

    convenience init() {
        self.init(video:Video(lecture:false),voice:LiveVoice(),respond:Tutor.liveAnswer)
    }

    init(video: LiveInput, voice: VoiceChannel, respond: @escaping Respond) {
        self.video = video
        self.voice = voice
        self.respond = respond
        video.onState = { [weak self] running,message in
            guard let self, self.active else { return }
            if running && self.phase == .selecting { self.listen() }
            if !running { self.suspend(message) }
        }
        video.onFrame = { [weak self] jpeg,_,time in
            guard let self, self.active else { return }
            self.memory.observe(jpeg,at:time)
        }
        voice.preview = { [weak self] text in
            guard self?.phase == .listening else { return }
            self?.words = text
        }
        voice.heard = { [weak self] words,start in self?.accept(words,at:start) }
        voice.failed = { [weak self] reason in self?.pause(reason) }
        voice.finishedReading = { [weak self] in self?.skipReading() }
    }

    func start(_ selected: StudyModel) {
        guard !active else { return }
        if phase == .off { meter = LiveMeter() }
        model = selected
        phase = .selecting
        status = "请在系统选择器中点要共享的窗口。"
        video.select()
    }

    private func listen() {
        guard active else { return }
        phase = .listening
        words = ""
        status = wakeRequired ? "请连着说「同看，刚才那一步怎么做？」" : "直接说话，停顿约 1.5 秒后自动发送。"
        voice.listen()
    }

    private func accept(_ transcript: String, at start: Date) {
        guard phase == .listening, let model else { return }
        switch LiveIntent.parse(transcript,wakeRequired:wakeRequired) {
        case .ignore: listen()
        case .pause: pause()
        case .stop: stop()
        case .ask(let question):
            guard !attach || memory.hasFrame else {
                listen()
                status = "还没收到窗口画面，请稍后再问。本次未发送。"
                return
            }
            send(memory.question(question,at:start,includeImages:attach),to:model)
        }
    }

    private func send(_ question: LiveMemory.Question, to model: StudyModel) {
        phase = .waiting
        words = question.text
        answer = ""
        status = "正在回答 · 附 \(question.frames.count) 张图 · 听写暂歇"
        meter.begin()
        let token = session
        pending = Task { [weak self, respond] in
            do {
                try Task.checkCancellation()
                let reply = try await respond(question,model)
                guard let self, token == self.session, !Task.isCancelled else { return }
                self.meter.finish(reply.usage,rate:model.rate)
                self.memory.remember(question,answer:reply.text)
                self.answer = reply.text
                self.phase = .speaking
                self.status = "正在朗读，结束后自动接着听。"
                self.voice.speak(reply.text)
            } catch {
                guard let self, token == self.session, !Task.isCancelled else { return }
                self.pause("已暂停，未自动重试。"+error.localizedDescription)
            }
        }
    }

    func skipReading() {
        guard phase == .speaking else { return }
        listen()
    }

    private func suspend(_ message: String) {
        let waiting = phase == .waiting
        session = UUID()
        phase = .paused
        pending?.cancel()
        pending = nil
        voice.stop()
        memory.pause()
        words = ""
        if waiting { meter.finish(nil,rate:nil) }
        status = message + (waiting ? " 已发请求可能计费。" : "")
    }

    func pause(_ reason: String = "已暂停收音和画面。重新录制时请再选窗口。") {
        guard active else { return }
        suspend(reason)
        video.stop(reason)
    }

    func stop() {
        if active { pause() }
        phase = .off
        model = nil
        memory = LiveMemory()
        answer = ""
        words = ""
        status = "已结束，临时画面和对话已清除。"
    }
}
