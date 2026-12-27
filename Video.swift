import ScreenCaptureKit
import AppKit
import Vision
import CoreImage

final class Video: NSObject, SCContentSharingPickerObserver, SCStreamDelegate, SCStreamOutput {
    private let frames = DispatchQueue(label:"study.video",qos:.userInitiated)
    private let renderer = CIContext()
    private var stream: SCStream?
    private let lecture: Bool
    private var selecting = false

    init(lecture: Bool = true) { self.lecture = lecture }
    private var lastOCR = Date.distantPast
    private var caption = ""
    private var captionFilter = CaptionFilter()
    private(set) var windowTitle = ""
    private(set) var isChrome = false
    var onAudio: ((CMSampleBuffer) -> Void)?
    var onFrame: ((Data,String,Date) -> Void)?
    var onState: ((Bool,String) -> Void)?

    func select() {
        selecting = true
        let picker = SCContentSharingPicker.shared
        var options = SCContentSharingPickerConfiguration()
        options.allowedPickerModes = [.singleWindow]
        options.allowsChangingSelectedContent = false
        options.excludedBundleIDs = [Bundle.main.bundleIdentifier ?? "org.noca.tongkan"]
        picker.defaultConfiguration = options
        picker.add(self)
        picker.isActive = true
        picker.present()
    }

    private func configuration() -> SCStreamConfiguration {
        let config = SCStreamConfiguration()
        config.width = 1280
        config.height = 720
        config.minimumFrameInterval = CMTime(seconds:0.5,preferredTimescale:600)
        config.scalesToFit = true
        config.preservesAspectRatio = true
        config.showsCursor = false
        config.capturesAudio = lecture
        config.sampleRate = 16000
        config.channelCount = 1
        config.excludesCurrentProcessAudio = true
        return config
    }

    func contentSharingPicker(_ picker: SCContentSharingPicker, didUpdateWith filter: SCContentFilter, for stream: SCStream?) {
        Task { @MainActor in
            guard selecting, filter.style == .window, self.stream == nil else { return }
            selecting = false
            let window = filter.includedWindows.first
            windowTitle = window?.title ?? ""
            isChrome = window?.owningApplication?.bundleIdentifier == "com.google.Chrome"
            frames.sync {
                self.lastOCR = .distantPast
                self.caption = ""
                self.captionFilter = CaptionFilter()
            }
            let source = SCStream(filter:filter,configuration:configuration(),delegate:self)
            self.stream = source
            do {
                try source.addStreamOutput(self,type:.screen,sampleHandlerQueue:self.frames)
                if lecture { try source.addStreamOutput(self,type:.audio,sampleHandlerQueue:.main) }
                try await source.startCapture()
                guard source === self.stream else { return }
                self.onState?(true,"正在同看")
            } catch {
                if source === self.stream { self.stop("无法读取所选窗口，请检查录屏权限或换用普通视频。") }
            }
        }
    }

    func contentSharingPicker(_ picker: SCContentSharingPicker, didCancelFor stream: SCStream?) {
        DispatchQueue.main.async { self.stop("已取消选择") }
    }

    func contentSharingPickerStartDidFailWithError(_ error: Error) {
        DispatchQueue.main.async { self.stop("无法选择视频窗口，请检查屏幕录制权限。") }
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        DispatchQueue.main.async { if self.stream === stream { self.stop("窗口共享已结束") } }
    }

    func stop(_ note: String = "同看已停止，可以整理笔记") {
        selecting = false
        if !lecture { windowTitle = "" }
        let previousStream = stream
        stream = nil
        SCContentSharingPicker.shared.remove(self)
        SCContentSharingPicker.shared.isActive = false
        previousStream?.stopCapture(completionHandler:nil)
        onState?(false,note)
    }

    func stream(_ source: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
        guard sample.isValid else { return }
        if type == .audio {
            if source === stream { onAudio?(sample) }
            return
        }
        guard type == .screen, let buffer = sample.imageBuffer else { return }
        let captured = Date()
        let input = CIImage(cvPixelBuffer:buffer)
        guard let cg = renderer.createCGImage(input,from:input.extent) else { return }
        if lecture && captured.timeIntervalSince(lastOCR) >= 1.8 {
            caption = readCaption(cg)
            lastOCR = captured
        }
        let text = caption
        guard let jpeg = NSBitmapImageRep(cgImage:cg).representation(using:.jpeg,properties:[.compressionFactor:0.8]) else { return }
        DispatchQueue.main.async {
            if source === self.stream { self.onFrame?(jpeg,text,captured) }
        }
    }

    private func readCaption(_ cg: CGImage) -> String {
        let recognize = VNRecognizeTextRequest()
        recognize.recognitionLanguages = ["zh-Hans","en-US"]
        recognize.recognitionLevel = .accurate
        do { try VNImageRequestHandler(cgImage:cg).perform([recognize]) }
        catch { NSLog("无法识别此帧文字") }
        let lines = (recognize.results ?? []).compactMap { observation -> CaptionFilter.Line? in
            guard let first = observation.topCandidates(1).first else { return nil }
            return CaptionFilter.Line(text:first.string,bounds:observation.boundingBox)
        }
        return captionFilter.read(lines)
    }
}
