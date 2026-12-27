import Foundation

@MainActor
protocol VoiceChannel: AnyObject {
    var preview: ((String) -> Void)? { get set }
    var heard: ((String,Date) -> Void)? { get set }
    var failed: ((String) -> Void)? { get set }
    var finishedReading: (() -> Void)? { get set }
    func listen()
    func speak(_ text: String)
    func stop()
}

extension LiveVoice: VoiceChannel {}
