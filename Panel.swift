import SwiftUI

struct Panel: View {
    @ObservedObject var room: Room
    @ObservedObject var speech: Speech
    @ObservedObject var jobs: Jobs
    @ObservedObject var live: LiveCompanion
    private enum Mode { case study, live, control }
    @State private var mode = Mode.study
    private var controls: Bool { mode == .control }
    @State private var showAPI = false
    @State private var askMac = false
    @State private var newMovie = false
    @State private var deleteNotes = false
    @StateObject private var library = ModelLibrary()
    let shortcut: String
    let collapse: () -> Void
    private let teal = Color(red:0.02,green:0.47,blue:0.44)
    private var locked: Bool { speech.requesting || speech.listening || room.choosing || room.thinking }
    private var busy: Bool { controls ? jobs.active : room.thinking }
    private var draft: Binding<String> { controls ? $jobs.question : $room.question }
    private var answer: String { controls ? jobs.answer : room.answer }

    var body: some View {
        VStack(alignment:.leading,spacing:13) {
            header
            if mode == .live { LivePanel(live:live,library:library) }
            else { standardContent }
        }
        .padding(20).frame(width:466)
        .background(.regularMaterial).tint(teal)
        .onChange(of:library.active.id,initial:true) { previous, current in
            if previous != current || !library.active.builtIn {
                room.images = false
                live.attach = false
            }
        }
        .onChange(of:library.selected?.images,initial:true) {
            if library.selected?.images != true { room.images = false }
        }
        .sheet(isPresented:$showAPI) { APICenter(library:library) }
        .alert("允许在这台 Mac 上执行这项任务？",isPresented:$askMac) {
            Button("取消",role:.cancel) {}
            Button("发送到我的 Mac") { jobs.submit() }
        } message: { Text("可能操作真实文件、应用和终端，并将屏幕或文件内容发给 Comfly。\n\n"+jobs.question) }
        .alert("新建学习笔记？",isPresented:$newMovie) {
            Button("取消",role:.cancel) {}
            Button("继续选择") { Task { await room.choose() } }
        } message: { Text("选定窗口后会创建新笔记。要沿用本次上下文，请取消后点「重新录制」。") }
        .alert("清空本次内容？",isPresented:$deleteNotes) {
            Button("取消",role:.cancel) {}
            Button("清空",role:.destructive) { room.clear() }
        } message: { Text("只清空当前浮窗。本机笔记与截图仍保留在笔记目录。") }
    }

    @ViewBuilder private var standardContent: some View {
        if controls { device } else { video }
        if let request = jobs.approval { approval(request) }
        else {
            if !busy { composer }
            actions
            if !answer.isEmpty { output }
        }
        if !room.writeFailure.isEmpty { Text(room.writeFailure).foregroundStyle(.red).font(.caption) }
        if !speech.warning.isEmpty { Text(speech.warning).foregroundStyle(.orange).font(.caption) }
        Divider()
        footer
    }

    private var header: some View {
        HStack {
            Image(systemName:"waveform.circle.fill").font(.title).foregroundStyle(teal)
            Text("同看").font(.title2.bold())
            Spacer()
            Picker("模式",selection:$mode) {
                Text("视频学习").tag(Mode.study)
                Text("实时陪伴").tag(Mode.live)
                Text("电脑操作").tag(Mode.control)
            }.labelsHidden().pickerStyle(.segmented).controlSize(.small).frame(width:228)
                .disabled(locked || room.watching || jobs.active || live.engaged)
                .onChange(of:mode) { speech.silence() }
            Button("API") { showAPI = true }
                .help("API 数据中心 · 请先结束陪伴和正在运行的任务")
                .disabled(locked || live.engaged || jobs.active || library.loading || room.watching)
            Button(action:collapse) {
                Image(systemName:"minus").accessibilityLabel("收起").frame(width:20,height:24).contentShape(Rectangle())
            }.buttonStyle(.bordered).help("收起窗口 · " + shortcut)
        }
    }

    private var video: some View {
        VStack(alignment:.leading,spacing:10) {
            ModelPicker(library:library,openAPI:{ showAPI = true }).disabled(room.thinking)
                .disabled(!library.active.builtIn && room.watching)
            learningBar
        }
    }

    private var learningBar: some View {
        LearningBar(room:room,speech:speech,locked:locked) {
            if room.study.hasMaterial { newMovie = true }
            else { Task { await room.choose() } }
        }
    }

    private var device: some View {
        VStack(alignment:.leading,spacing:8) {
            Picker("操作目标",selection:$jobs.target) {
                ForEach(Operator.Target.allCases,id:\.self) { Text($0.rawValue).tag($0) }
            }.disabled(jobs.active || speech.listening)
            Text(jobs.target == .mac ? "将操作真实 Mac。任务可能把屏幕和文件内容交给 Comfly。" : "任务在独立的 Ubuntu 中执行。")
                .foregroundStyle(jobs.target == .mac ? Color.orange : .secondary).font(.callout)
            if let run = jobs.job { Text(run.id).font(.caption.monospaced()).textSelection(.enabled) }
        }
    }

    private var composer: some View {
        HStack(alignment:.center,spacing:10) {
            TextField(controls ? "想让电脑做什么？" : "刚才这一步为什么这么做？",text:draft,axis:.vertical)
                .lineLimit(2...4).textFieldStyle(.plain).font(.body).disabled(speech.listening)
            Button {
                if speech.listening { speech.stopSession(); return }
                if !controls { Task { await room.dictate() }; return }
                let text = draft
                let prefix = text.wrappedValue
                Task { await speech.dictate { text.wrappedValue = prefix + $0 } }
            } label: {
                Image(systemName:speech.listening ? "stop.fill" : "mic.fill")
                    .font(.title3).foregroundStyle(.white).frame(width:39,height:39)
                    .background(speech.listening ? Color.red : teal,in:Circle())
            }.buttonStyle(.plain).disabled(room.choosing || speech.requesting)
                .help(speech.listening ? "停止听写" : "说出问题，核对后再发送")
        }.padding(12).background(.background,in:RoundedRectangle(cornerRadius:13))
          .overlay(RoundedRectangle(cornerRadius:13).stroke(.quaternary))
    }

    private func sendStudy(summary: Bool) {
        guard let model = library.selected else { return }
        room.send(summary:summary,model:model)
    }

    private var actions: some View {
        VStack(alignment:.leading,spacing:9) {
            HStack {
                if busy {
                    ProgressView().controlSize(.small)
                    Spacer()
                    if controls {
                        if jobs.stalled { Button("刷新") { jobs.watch() } }
                        Button("停止任务",role:.destructive) { jobs.stop() }.disabled(jobs.changing)
                    } else { Button("取消等待") { room.cancel() } }
                } else {
                    if !controls {
                        Toggle(room.study.canCompare ? "附前后两帧" : "附关键帧",isOn:$room.images).toggleStyle(.checkbox)
                            .disabled(library.selected?.images == false)
                            .help("恢复后首次附图提问发暂停前和当前两帧，平时发最近一帧。总结最多发七帧。关闭后仍发送识别文字和讨论上下文。")
                        Spacer()
                        Button("总结与 Skill") { sendStudy(summary:true) }.disabled(!room.study.hasMaterial || library.selected == nil || locked)
                    } else { Spacer() }
                    Button(controls ? "发送任务" : "提问") {
                        if !controls { sendStudy(summary:false) }
                        else if jobs.target == .mac { askMac = true }
                        else { jobs.submit() }
                    }.buttonStyle(.borderedProminent).keyboardShortcut(.return,modifiers:.command)
                        .disabled(locked || draft.wrappedValue.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty ||
                                  (!controls && (!room.study.hasMaterial || library.selected == nil)))
                }
            }
            Text(speech.listening ? "说「截图」「记重点」或问题，点红色按钮结束。" : controls ? jobs.status : room.note)
                .foregroundStyle(.secondary).font(.callout).fixedSize(horizontal:false,vertical:true)
        }
    }

    private func approval(_ request: Operator.Approval) -> some View {
        VStack(alignment:.leading) {
            Text("请核对操作 · \(jobs.target.rawValue)").font(.headline)
            ScrollView { Text(request.details).textSelection(.enabled).font(.body.monospaced()) }.frame(height:165)
            if request.needsText { TextField("补充信息",text:$jobs.reply) }
            HStack {
                Button("停止任务",role:.destructive) { jobs.stop() }
                Spacer()
                if !request.needsText { Button("拒绝") { jobs.decide(false) } }
                Button(request.needsText ? "回复" : "允许这次操作") { jobs.decide(true) }
                    .disabled(request.needsText && jobs.reply.isEmpty)
            }.disabled(jobs.changing)
        }
    }

    private var output: some View {
        VStack(alignment:.leading,spacing:8) {
            HStack {
                Text(controls ? "执行结果" : room.discussing).font(.headline).lineLimit(1)
                Spacer()
                Button("朗读 / 停止") { speech.read(answer) }
            }
            ScrollView {
                Text(answer).frame(maxWidth:.infinity,alignment:.leading).textSelection(.enabled).lineSpacing(3)
            }.frame(height:155)
        }
    }

}

private extension Panel {
    var footer: some View {
        VStack(alignment:.leading,spacing:8) {
            if !controls {
                HStack {
                    RevisionMenu(current:room.saved,model:library.selected) { draft,direction in
                        room.revise(draft,direction:direction,model:library.selected)
                    }.disabled(locked)
                    if room.study.hasMaterial {
                        Button("看笔记") { room.openNotes() }
                        Button("导出") { room.save() }
                        Button("清空") { deleteNotes = true }.disabled(room.watching || locked)
                    }
                    Spacer()
                    Text(shortcut).foregroundStyle(.secondary)
                }
            } else { Text("收起 / 唤出  " + shortcut).foregroundStyle(.secondary) }
            Text(controls ? "Comfly 按量收费 · 收起不会停止任务" :
                 "本机转写 · 提问、总结和 AI 优化通过 \(library.active.name) 计费 · 收起不停止同看")
                .font(.caption).foregroundStyle(.secondary)
            if !controls && library.active.builtIn {
                Text("默认组参考价 · 入 / 出按百万 Token，按次另标，实际以账单为准")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
