import AVFoundation

@MainActor
final class LiveVoice: NSObject, AVSpeechSynthesizerDelegate {
    private static let silence = Duration.milliseconds(1450)
    private static let idleCycle = Duration.seconds(45)
    private static let restartDelay = Duration.milliseconds(350)
    private let mic = Speech()
    private let speaker = AVSpeechSynthesizer()
    private var synthMessage: AVSpeechUtterance?
    private var timer: Task<Void,Never>?
    private var generation = UUID()
    private var firstWord = Date()
    private var partial = ""
    var heard: ((String,Date) -> Void)?
    var preview: ((String) -> Void)?
    var failed: ((String) -> Void)?
    var finishedReading: (() -> Void)?

    func listen() {
        stop()
        let token = generation
        timer = Task { [weak self] in
            guard let self else { return }
            await self.mic.dictate { [weak self] words in
                self?.update(words,token:token)
            }
            guard token == self.generation else { return }
            guard self.mic.listening else {
                self.failed?(self.mic.warning.isEmpty ? "听写启动失败，请检查麦克风权限。" : self.mic.warning)
                return
            }
            self.mic.onFinished = { [weak self] words in
                guard let self, token == self.generation else { return }
                if !self.mic.warning.isEmpty { self.failed?(self.mic.warning); return }
                self.complete(words)
            }
            if self.partial.isEmpty { self.waitForEnd(Self.idleCycle) }
        }
    }

    private func update(_ words: String, token: UUID) {
        guard token == generation, !words.isEmpty, partial != words else { return }
        if partial.isEmpty { firstWord = Date() }
        partial = words
        preview?(words)
        waitForEnd(Self.silence)
    }

    private func waitForEnd(_ duration: Duration) {
        timer?.cancel()
        timer = Task { [weak self] in
            do { try await Task.sleep(for:duration) } catch { return }
            self?.mic.stopDictation()
        }
    }

    private func complete(_ words: String) {
        timer?.cancel()
        let start = firstWord
        timer = Task { [weak self] in
            do { try await Task.sleep(for:Self.restartDelay) } catch { return }
            self?.heard?(words,start)
        }
    }

    func speak(_ text: String) {
        stop()
        let line = AVSpeechUtterance(string:text)
        line.voice = AVSpeechSynthesisVoice(language:"zh-CN")
        synthMessage = line
        speaker.delegate = self
        speaker.speak(line)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in
            guard let self, self.synthMessage === utterance else { return }
            self.synthMessage = nil
            self.completeReading()
        }
    }

    private func completeReading() {
        timer = Task { [weak self] in
            do { try await Task.sleep(for:Self.restartDelay) } catch { return }
            self?.finishedReading?()
        }
    }

    func stop() {
        generation = UUID()
        timer?.cancel()
        mic.onFinished = nil
        mic.stopDictation()
        partial = ""
        synthMessage = nil
        speaker.stopSpeaking(at:.immediate)
    }
}
