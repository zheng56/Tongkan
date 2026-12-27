import SwiftUI

struct LivePanel: View {
    @ObservedObject var live: LiveCompanion
    @ObservedObject var library: ModelLibrary
    @State private var modelID = StudyModel.gptID
    private let choices = [StudyModel.gptID,"gpt-6.3-astra"]
    private var models: [StudyModel] {
        choices.compactMap { id in library.models.first { $0.id == id && $0.images == true } }
    }
    private var selected: StudyModel? {
        library.active.builtIn ? models.first { $0.id == modelID } : library.selected
    }
    private var canAttach: Bool { selected?.images == true }
    private var teal: Color { Color(red:0.02,green:0.47,blue:0.44) }

    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                if library.active.builtIn {
                    Picker("陪伴模型",selection:$modelID) {
                        ForEach(models) { model in Text(model.id).tag(model.id) }
                    }.disabled(live.active)
                } else { Text(library.active.name + " · " + library.active.model).lineLimit(1) }
                if let selected { Text(selected.price).font(.caption).foregroundStyle(.secondary) }
            }
            VStack(alignment:.leading,spacing:12) {
                buttons
                Text(live.status).font(.callout).fixedSize(horizontal:false,vertical:true)
                if !live.words.isEmpty {
                    Text(live.words).lineLimit(3).textSelection(.enabled)
                }
            }.padding(14).frame(maxWidth:.infinity,alignment:.leading)
                .background(teal.opacity(0.08),in:RoundedRectangle(cornerRadius:14))
            if !live.answer.isEmpty {
                ScrollView { Text(live.answer).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading) }
                    .frame(height:105)
            }
            HStack {
                Toggle("说「同看」再提问",isOn:$live.wakeRequired)
                Spacer()
                Toggle("附窗口画面",isOn:$live.attach).disabled(!canAttach)
            }.toggleStyle(.checkbox).disabled(live.active)
            Text("说「同看，暂停」可停下。说「同看，结束陪伴」清空本轮。")
                .font(.callout).fixedSize(horizontal:false,vertical:true)
            Text(disclosure).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            Divider()
            Text(live.meter.total).monospacedDigit().font(.headline)
            if !live.meter.last.isEmpty { Text(live.meter.last).font(.callout).monospacedDigit() }
            Text((library.active.builtIn ? "Comfly 默认组估价 · 入 / 出按百万 Token" : "自定义站点不估价") + " · 以账单为准\n收起仍继续陪伴，点「暂停」停止采集。")
                .font(.caption).foregroundStyle(.secondary)
        }
        .onChange(of:library.selected?.route,initial:true) {
            if !canAttach { live.attach = false }
        }
    }

    private var disclosure: String {
        let trigger = live.wakeRequired ? "唤醒后自动发送" : "直接说话自动发送，旁人或视频声音也可能触发扣费"
        let content = live.attach ? "问题、近期对话及最多两张窗口截图" : "问题和近期对话（不附图）"
        return trigger + "。每次将" + content + "交给 \(library.active.name) 计费。语音在本机识别，建议戴耳机。"
    }

    private var buttons: some View {
        HStack {
            if live.active {
                Label(phaseLabel,systemImage:phaseSymbol).bold().foregroundStyle(teal)
                Spacer()
                if live.phase == .speaking { Button("打断") { live.skipReading() } }
                Button("暂停",systemImage:"pause.fill") { live.pause() }
            } else {
                Button(live.engaged ? "重新录制" : "开启实时陪伴",systemImage:"waveform") {
                    if let selected { live.start(selected) }
                }.buttonStyle(.borderedProminent).controlSize(.large).disabled(selected == nil)
                Spacer()
                if !live.engaged { Text("麦克风已关").font(.caption).foregroundStyle(.secondary) }
            }
            if live.engaged {
                Button("结束",systemImage:"stop.fill") { live.stop() }.help("停止采集，清除本轮画面和对话")
            }
        }
    }

    private var phaseLabel: String {
        switch live.phase {
        case .selecting: return "选窗口"
        case .listening: return "正在听"
        case .waiting: return "思考中"
        case .speaking: return "朗读中"
        case .off, .paused: return ""
        }
    }
    private var phaseSymbol: String {
        live.phase == .listening ? "mic.fill" : "waveform"
    }
}
