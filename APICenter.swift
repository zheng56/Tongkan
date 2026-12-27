import SwiftUI

struct APICenter: View {
    @StateObject private var editor: APIEditor
    @Environment(\.dismiss) private var dismiss
    @State private var picking = false
    @State private var query = ""
    private let teal = Color(red:0.02,green:0.45,blue:0.42)

    init(library: ModelLibrary) {
        _editor = StateObject(wrappedValue:APIEditor(library))
    }

    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            HStack {
                Image(systemName:"key.horizontal.fill").font(.title2).foregroundStyle(teal)
                Text("API 数据中心").font(.title2.bold())
                Spacer()
                Text("使用中 · " + editor.library.active.name).lineLimit(1).foregroundStyle(teal)
            }
            VStack(alignment:.leading,spacing:14) {
                selector
                endpoint
                credential
                model
            }.textFieldStyle(.roundedBorder).disabled(editor.running)
            Text(editor.site.builtIn
                 ? "更新 Comfly 密钥会重启模型服务，电脑操作也会用新密钥。BlinkDive 需单独填写。"
                 : "仅用于视频学习、笔记优化和实时陪伴。提问与所附内容将直接发给本站。电脑操作仍用 Comfly。")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            Divider()
            actions
        }.padding(21).frame(width:502).tint(teal).interactiveDismissDisabled(editor.running)
    }

    private var selector: some View {
        HStack {
            Menu {
                ForEach(editor.library.allSites) { site in
                    Button((site.id == editor.library.active.id ? "✓  " : "") + site.name) { editor.edit(site) }
                }
            } label: {
                Text(editor.adding ? "新中转站" : editor.site.name)
            }.accessibilityLabel("选择中转站")
            Button("新增站点",systemImage:"plus") { editor.edit(.blank()) }
        }
    }

    private var endpoint: some View {
        VStack(alignment:.leading,spacing:6) {
            if editor.adding {
                TextField("站点名称，例如工作室",text:$editor.site.name)
                TextField("https://example.com/v1",text:$editor.site.base)
                Text("支持 OpenAI 兼容接口，可粘贴完整的 /chat/completions 地址。").font(.caption)
            } else {
                HStack {
                    Image(systemName:"lock.fill").foregroundStyle(teal)
                    Text(editor.site.base + "/chat/completions").font(.callout.monospaced())
                        .textSelection(.enabled).lineLimit(2).truncationMode(.middle)
                }
            }
        }.foregroundStyle(.secondary)
    }

    private var credential: some View {
        VStack(alignment:.leading,spacing:6) {
            HStack {
                Text("API 密钥").font(.headline)
                Spacer()
                Text(editor.stored ? "已存于 Mac 钥匙串" : "待添加").font(.caption).foregroundStyle(.secondary)
            }
            SecureField(editor.stored ? "粘贴新密钥以更换，留空沿用原密钥" : "粘贴本站 API Key",text:$editor.key)
                .accessibilityLabel("API 密钥")
        }
    }

    private var model: some View {
        VStack(alignment:.leading,spacing:6) {
            HStack {
                Text("学习模型").font(.headline)
                Spacer()
                if !editor.site.builtIn {
                    Button("读取模型列表") { run(.list) }.disabled(editor.key.isEmpty && !editor.stored)
                }
            }
            HStack {
                if editor.site.builtIn {
                    Text(editor.site.model.isEmpty ? "请选择模型" : editor.site.model)
                        .lineLimit(1).truncationMode(.middle).textSelection(.enabled)
                    Spacer()
                } else { TextField("填写模型 ID",text:$editor.site.model) }
                Button("选择模型") { query = ""; picking = true }
                    .disabled(editor.modelIDs.isEmpty).popover(isPresented:$picking) { models }
            }
            if !editor.site.builtIn {
                Toggle("此型号支持图片，可选附图",isOn:$editor.site.vision)
            }
        }
    }

    private var models: some View {
        VStack {
            TextField("搜索品牌或模型 ID",text:$query).textFieldStyle(.roundedBorder)
            let names = editor.site.builtIn
                ? editor.library.results(brand:"全部",query:query).map(\.id)
                : editor.available.filter { query.isEmpty || $0.localizedCaseInsensitiveContains(query) }
            ScrollView {
                LazyVStack(alignment:.leading) {
                    if names.isEmpty { Text("没有匹配的模型") }
                    ForEach(names,id:\.self) { id in
                        Button {
                            editor.site.model = id
                            picking = false
                        } label: {
                            Text(id).frame(maxWidth:.infinity,alignment:.leading).padding(5).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
            }
        }.padding(12).frame(width:340,height:280)
    }

    private var actions: some View {
        VStack(alignment:.leading,spacing:9) {
            Text("测试仅发送一条简短文本，可能计费。新密钥或新站点的模型需通过测试。")
                .font(.caption).foregroundStyle(.secondary)
            if !editor.message.isEmpty {
                Text(editor.message).foregroundStyle(editor.warning ? Color.red : teal)
                    .fixedSize(horizontal:false,vertical:true)
            }
            HStack {
                Button("关闭") { dismiss() }.keyboardShortcut(.cancelAction).disabled(editor.running)
                if editor.running { ProgressView().controlSize(.small) }
                Spacer()
                Button("测试连接") { run(.test) }.disabled(!editor.ready)
                Button(editor.needsTest ? "测试并启用" : "保存并启用") { run(.apply) }
                    .buttonStyle(.borderedProminent).disabled(!editor.ready)
            }
        }
    }

    private func run(_ action: APIEditor.Action) {
        Task { await editor.run(action) }
    }
}
