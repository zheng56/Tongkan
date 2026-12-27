import SwiftUI

@MainActor
final class Room: ObservableObject {
    @Published var study = Study()
    @Published var question = ""
    @Published var answer = ""
    @Published var note = "选中视频窗口后，点 Chrome 的「同看」扩展"
    enum Capture { case stopped, watching, paused }
    enum Selection { case newStudy, resume }
    @Published private(set) var capture = Capture.stopped
    @Published private(set) var selection: Selection?
    var watching: Bool { capture == .watching }
    var paused: Bool { capture == .paused }
    var choosing: Bool { selection != nil }
    @Published var thinking = false
    @Published var images = true
    @Published var discussing = ""
    @Published var history = ""
    @Published var saved: URL?
    @Published var writeFailure = ""
    private let video = Video()
    let speech: Speech
    private var pending: Task<Void,Never>?
    private var videoSpeech = false
    private var automaticLink = true
    private var lastWrite = Date.distantPast
    private let storage: URL

    init(speech: Speech, storage: URL = StudyArchive.library) {
        self.speech = speech
        self.storage = storage
        speech.onLecture = { [weak self] words,start in
            guard let self else { return }
            self.study.hear(words,at:max(0,Int(start.timeIntervalSince(self.study.start))))
            self.persist()
        }
        video.onState = { [weak self] active,note in
            guard let self else { return }
            if active { self.beginCapture(self.video.windowTitle,mode:self.selection ?? .newStudy) }
            else { self.endCapture(note) }
            self.selection = nil
        }
        video.onAudio = { [weak self] sample in
            if self?.watching == true { speech.accept(sample) }
        }
        video.onFrame = { [weak self] jpeg,words,time in self?.take(jpeg,words:words,at:time) }
    }

    private func take(_ jpeg: Data, words: String, at time: Date) {
        guard watching else { return }
        let sample = (video.isChrome || !automaticLink) ? Playback.current(window:video.windowTitle,now:time,previous:study.source) : nil
        let linked = automaticLink && sample != nil && study.source.link.isEmpty
        if let source = sample?.source, automaticLink, source != study.source { study.source = source }
        let elapsed = max(0,Int(time.timeIntervalSince(study.start)))
        study.take(jpeg,caption:words,time:elapsed,position:sample?.position(at:time))
        if linked || time.timeIntervalSince(lastWrite) >= 12 { persist() }
    }

    func choose(_ mode: Selection = .newStudy) async {
        guard !choosing, !watching else { return }
        selection = mode
        videoSpeech = await speech.authorize()
        video.select()
    }

    func beginCapture(_ title: String, mode: Selection) {
        if mode == .resume {
            study.resume(with:Source(title:title))
            automaticLink = true
            note = "已接着记录，暂停期间没有采集"
        } else {
            clear()
            study.source.title = title
            note = "正在同看，随时可以截图或记重点"
        }
        capture = .watching
        speech.videoAudio(videoSpeech)
    }

    private func endCapture(_ message: String) {
        if !paused { capture = .stopped }
        note = message
        speech.stopDictation()
        speech.videoAudio(false)
        persist()
    }

    func pause() {
        guard watching else { return }
        capture = .paused
        video.stop("已暂停画面和声音。重新录制时可换窗口，笔记接着记。")
    }

    func stop() {
        capture = .stopped
        video.stop()
    }

    func update(_ source: Source) {
        automaticLink = false
        study.source = source
        persist()
    }

    func mark(_ kind: Study.Mark, delay: Int = 0, remark: String = "") {
        let at = delay > 0 ? study.elapsed - delay : nil
        guard study.bookmark(kind,at:at,remark:remark), let last = study.highlights.last else {
            note = "没有这个时刻的画面，试试更近的时间。"
            return
        }
        persist()
        note = "\(last.frame.label) · 已记录\(kind.rawValue)，共 \(study.highlights.count) 张"
    }

    func dictate() async {
        let prefix = question
        let spokenAt = study.elapsed
        let buffer = study.rewindBuffer
        speech.onFinished = { [weak self] words in
            guard let self, self.watching, let intent = MarkCommand.decode(words) else { return }
            self.question = prefix
            let target = intent.delay > 0 ? spokenAt - intent.delay : nil
            guard let frame = Study.preview(at:target,from:buffer) else {
                self.note = "没有这个时刻的画面，试试更近的时间。"
                return
            }
            self.study.record(frame,kind:intent.kind,remark:"")
            self.persist()
            self.note = frame.label + " · 已记录" + intent.kind.rawValue
        }
        await speech.dictate { [weak self] words in self?.question = prefix + words }
    }

    func clear() {
        capture = .stopped
        study = Study()
        question = ""
        history = ""
        answer = ""
        discussing = ""
        saved = nil
        lastWrite = .distantPast
        automaticLink = true
        writeFailure = ""
        note = "浮窗已清空，已保存的笔记仍在本机"
    }

    func send(summary: Bool, model: StudyModel) {
        let text = question.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !thinking, summary || !text.isEmpty else { return }
        var snapshot = study
        if !speech.current.isEmpty && !speech.listening {
            snapshot.hear(speech.current,at:study.elapsed)
        }
        guard !snapshot.moments.isEmpty || (images && snapshot.latest != nil) else {
            note = "还没有学习材料，请先播放片段或开启附图。"
            return
        }
        let input = Tutor.Request(study:snapshot,question:text,previous:history,summary:summary,sendImages:images,model:model)
        thinking = true
        note = summary ? "正在整理学习笔记和 Skill 候选…" : "正在分析刚才的内容…"
        pending = Task {
            defer { thinking = false }
            do {
                let result = try await Tutor.answer(input)
                try Task.checkCancellation()
                discussing = summary ? "学习笔记与 Skill 候选" : text
                if !summary && input.sendImages && input.study.canCompare {
                    study.finishComparison()
                }
                answer = result
                history += "\n## " + discussing + "\n\n" + model.label + "\n\n" + result + "\n"
                if !summary { question = "" }
                persist()
                note = "\(model.label) 已回答，笔记中可查看模型名称"
            } catch {
                note = Task.isCancelled ? "已取消等待" : error.localizedDescription
            }
        }
    }
    func cancel() { pending?.cancel() }

    func revise(_ draft: NoteRevision, direction: String?, model: StudyModel?) {
        guard !thinking else { return }
        thinking = true
        note = direction == nil ? "正在本机排版…" : "正在优化笔记，原稿会保留…"
        pending = Task {
            defer { thinking = false }
            do {
                let page: URL
                if let direction {
                    guard let model else { throw AssistantError("请选择学习模型。") }
                    let text = try await Tutor.revise(draft.prompt(direction),model:model)
                    try Task.checkCancellation()
                    page = try draft.save(rewrite:text,model:model)
                } else {
                    try Task.checkCancellation()
                    page = try draft.save()
                }
                note = "副本已存入原笔记目录 · " + page.lastPathComponent
                NSWorkspace.shared.open(page)
            } catch {
                note = Task.isCancelled ? "已取消等待" : error.localizedDescription
            }
        }
    }
}

extension Room {
    func persist() {
        guard study.hasMaterial else { return }
        let archive = StudyArchive(study,discussion:history)
        let directory = saved ?? storage.appendingPathComponent(archive.folder,isDirectory:true)
        do {
            try archive.write(to:directory)
            saved = directory
            lastWrite = Date()
            writeFailure = ""
        } catch {
            writeFailure = "本地保存失败，退出前请导出副本。\(error.localizedDescription)"
            lastWrite = Date()
        }
    }

    func openNotes() {
        persist()
        if let saved { NSWorkspace.shared.open(saved.appendingPathComponent("笔记.html")) }
    }

    func library() {
        do {
            try FileManager.default.createDirectory(at:storage,withIntermediateDirectories:true)
            NSWorkspace.shared.open(storage)
        } catch { writeFailure = error.localizedDescription }
    }

    func save() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "导出图文笔记"
        guard panel.runModal() == .OK, let parent = panel.url else { return }
        let archive = StudyArchive(study,discussion:history)
        let folder = parent.appendingPathComponent(archive.folder + "_" + UUID().uuidString.prefix(4))
        do {
            try archive.write(to:folder)
            note = "已导出含截图、笔记和索引的文件夹"
            NSWorkspace.shared.activateFileViewerSelecting([folder])
        } catch { note = error.localizedDescription }
    }
}
