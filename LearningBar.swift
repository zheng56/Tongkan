import SwiftUI

struct LearningBar: View {
    @ObservedObject var room: Room
    @ObservedObject var speech: Speech
    var locked: Bool
    let selectWindow: () -> Void
    @State private var showText = false
    @State private var editing = false
    @State private var remark = ""
    @State private var draft = Source()
    @State private var chrome: Source?
    private var tint: Color { Color(red:0.02,green:0.47,blue:0.44) }

    var body: some View {
        VStack(alignment:.leading,spacing:10) {
            selector
            if room.watching || room.study.hasMaterial {
                source
                if room.watching { tools }
                timeline
            } else {
                Text("开始后自动保存图文笔记。只选视频窗口，同一应用的其他标签页也可能录入声音。")
                    .foregroundStyle(.secondary).font(.callout).fixedSize(horizontal:false,vertical:true)
            }
        }.onChange(of:room.study.id) { remark = ""; showText = false }.padding(13).background(tint.opacity(0.08),in:RoundedRectangle(cornerRadius:14))
    }

    private var selector: some View {
        HStack {
            if room.choosing {
                Text("等待选择窗口…")
            } else if room.watching {
                Circle().fill(.red).frame(width:8,height:8)
                Text("同看中").bold()
                Text(room.study.latest?.label ?? "准备中").monospacedDigit()
                Spacer()
                Button("暂停",systemImage:"pause.fill") { room.pause() }
                stopButton
            } else {
                if room.paused {
                    Label("已暂停",systemImage:"pause.circle.fill").foregroundStyle(.orange)
                    Spacer()
                }
                if room.paused || room.study.hasMaterial {
                    Button("重新录制",systemImage:"play.fill") {
                        Task { await room.choose(.resume) }
                    }.buttonStyle(.borderedProminent).disabled(locked)
                        .help("重选一个窗口，继续当前笔记和讨论")
                }
                if room.paused { stopButton }
                else {
                    Button(room.study.hasMaterial ? "新建笔记" : "选择窗口",systemImage:"macwindow",
                           action:selectWindow).disabled(locked)
                    Spacer()
                    Button("笔记目录",systemImage:"folder") { room.library() }
                }
            }
        }
    }

    private var stopButton: some View {
        Button("停止",systemImage:"stop.fill") { room.stop() }.tint(.red)
    }

    private var source: some View {
        HStack {
            VStack(alignment:.leading,spacing:2) {
                Text(room.study.source.displayName).font(.headline).lineLimit(1)
                Text(Source.webURL(room.study.source.link)?.host ?? "尚无链接，可点右边补充")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                chrome = room.watching ? Playback.recent()?.source : nil
                draft = room.study.source
                editing = true
            } label: { Label("来源",systemImage:"link") }
                .popover(isPresented:$editing) { editSource }
        }
    }

    private var editSource: some View {
        VStack(alignment:.leading,spacing:12) {
            Text("视频来源").font(.headline)
            if let chrome, chrome.link != draft.link {
                Button("从 Chrome 导入「" + String(chrome.displayName.prefix(16)) + "」") { draft = chrome }
            }
            TextField("视频标题",text:$draft.title)
            TextField("https://…",text:$draft.link)
            TextField("作者（可选）",text:$draft.author)
            Text("Chrome 扩展可以同步链接和进度。手动添加网址时不推算播放进度。")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            HStack {
                Button("取消") { editing = false }
                Spacer()
                Button("保存来源") {
                    draft.link = Source.webURL(draft.link)?.absoluteString ?? ""
                    room.update(draft)
                    editing = false
                }.buttonStyle(.borderedProminent)
                    .disabled(!draft.link.isEmpty && Source.webURL(draft.link) == nil)
            }
        }.padding(18).frame(width:340)
    }

    private var tools: some View {
        VStack(spacing:8) {
            HStack(spacing:8) {
                Button { remember(.capture) } label: { Label("截图",systemImage:"camera") }
                Menu("回溯") {
                    ForEach([5,10,15,20,30],id:\.self) { seconds in
                        Button("截取 \(seconds) 秒前") { remember(.capture,delay:seconds) }
                    }
                }.fixedSize()
                Button { remember(.key) } label: { Label("重点",systemImage:"bookmark") }
                Button { remember(.skill) } label: { Label("Skill",systemImage:"sparkles") }
                Spacer(minLength:0)
            }.disabled(room.study.latest == nil)
            TextField("备注（可选），随下一次手动标记保存",text:$remark)
        }
    }

    private func remember(_ kind: Study.Mark, delay: Int = 0) {
        let count = room.study.highlights.count
        room.mark(kind,delay:delay,remark:remark)
        if room.study.highlights.count > count { remark = "" }
    }

    private var timeline: some View {
        VStack(alignment:.leading) {
            Button { showText.toggle() } label: {
                HStack {
                    Text("\(room.study.highlights.count) 张截图 · \(room.study.moments.count) 条记录").font(.callout)
                    Spacer()
                    if room.saved != nil && room.writeFailure.isEmpty { Text("已保存").font(.caption).foregroundStyle(tint) }
                    Image(systemName:showText ? "chevron.up" : "chevron.down")
                }
            }.buttonStyle(.plain)
            if showText {
                ScrollView {
                    Text(room.study.transcript(summary:false)+"\n"+(speech.listening ? "" : speech.current))
                        .frame(maxWidth:.infinity,alignment:.leading).font(.callout).textSelection(.enabled)
                }.frame(height:66)
            }
        }
    }
}
