import Speech
import AVFoundation
import Combine

@MainActor
final class Speech: ObservableObject {
    @Published var listening = false
    @Published var requesting = false
    @Published var warning = ""
    @Published var current = ""
    private let engine = AVAudioEngine()
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier:"zh-CN"))
    private let speaker = AVSpeechSynthesizer()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var start = Date()
    private var generation = UUID()
    private var onWords: ((String) -> Void)?
    var onFinished: ((String) -> Void)?
    var onLecture: ((String,Date) -> Void)?
    private var video = false

    func authorize() async -> Bool {
        let status = await withCheckedContinuation { done in
            SFSpeechRecognizer.requestAuthorization { done.resume(returning:$0) }
        }
        guard status == .authorized, recognizer?.supportsOnDeviceRecognition == true else {
            warning = "本地中文识别不可用。请检查系统设置中的语音识别权限和中文听写。仍可使用画面文字。"
            return false
        }
        warning = ""
        return true
    }

    func dictate(_ insert: @escaping (String) -> Void) async {
        guard !listening, !requesting else { return }
        requesting = true
        defer { requesting = false }
        let attempt = generation
        guard await authorize(), attempt == generation else { return }
        guard await AVCaptureDevice.requestAccess(for:.audio) else {
            warning = "请在系统设置 → 隐私与安全性 → 麦克风中允许「同看」。"
            return
        }
        guard attempt == generation else { return }
        let input = engine.inputNode
        let format = input.outputFormat(forBus:0)
        guard format.channelCount > 0, format.sampleRate > 0 else {
            warning = "没有可用的麦克风，可以直接打字。"
            return
        }
        stopSession()
        speaker.stopSpeaking(at:.immediate)
        listening = true
        onWords = insert
        let stream = begin()
        input.installTap(onBus:0,bufferSize:1024,format:format) { buffer,_ in stream.append(buffer) }
        do { try engine.start() }
        catch { stopSession(); warning = "麦克风启动失败，请检查系统音频输入。" }
    }

    func stopDictation() {
        if requesting || listening { stopSession() }
    }

    func stopSession() {
        generation = UUID()
        let finished = listening ? onFinished : nil
        let words = current
        if listening {
            engine.stop()
            engine.inputNode.removeTap(onBus:0)
            onWords = nil
            onFinished = nil
        } else if !current.isEmpty { onLecture?(current,start) }
        listening = false
        current = ""
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
        finished?(words)
    }

    func videoAudio(_ enabled: Bool) {
        if !listening { stopSession() }
        video = enabled
    }

    func accept(_ sample: CMSampleBuffer) {
        guard video, !listening else { return }
        if Date().timeIntervalSince(start) > 35 { stopSession() }
        let stream = request ?? begin()
        stream.appendAudioSampleBuffer(sample)
    }

    private func begin() -> SFSpeechAudioBufferRecognitionRequest {
        let stream = SFSpeechAudioBufferRecognitionRequest()
        stream.requiresOnDeviceRecognition = true
        stream.shouldReportPartialResults = true
        stream.addsPunctuation = true
        start = Date()
        request = stream
        let id = generation
        task = recognizer?.recognitionTask(with:stream) { [weak self] result,error in
            Task { @MainActor in
                guard let self, id == self.generation else { return }
                if let words = result?.bestTranscription.formattedString {
                    self.current = words
                    self.onWords?(words)
                }
                if let error, (error as NSError).code != 1110 {
                    self.warning = "语音识别暂时中断，请检查系统的中文听写支持。"
                    if !self.listening { self.video = false }
                }
                if result?.isFinal == true || error != nil { self.stopSession() }
            }
        }
        return stream
    }

    func silence() {
        speaker.stopSpeaking(at:.immediate)
    }

    func read(_ text: String) {
        if speaker.isSpeaking { speaker.stopSpeaking(at:.immediate); return }
        guard !listening else { return }
        let message = AVSpeechUtterance(string:text)
        message.voice = AVSpeechSynthesisVoice(language:"zh-CN")
        speaker.speak(message)
    }
}
