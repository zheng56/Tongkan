import SwiftUI

struct RevisionMenu: View {
    let current: URL?
    let model: StudyModel?
    let submit: (NoteRevision, String?) -> Void
    @State private var showing = false
    @State private var selected: NoteRevision?
    @State private var direction = ""
    @State private var warning = ""

    var body: some View {
        Button("优化笔记") {
            direction = ""
            let folder = current ?? latest()
            load(folder)
            showing = true
        }.popover(isPresented:$showing) { editor }
    }

    private var editor: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text("优化笔记").font(.headline)
                Spacer()
                Button("选择历史笔记…") { choose() }
            }
            if let note = selected {
                Text(note.title).lineLimit(2)
                HStack {
                    Text(note.folder.lastPathComponent).font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("查看所有版本") { NSWorkspace.shared.open(note.folder) }
                }
                if note.hasDraft {
                    TextField("可选，例如只讲运镜，附一份分镜表",text:$direction,axis:.vertical)
                        .lineLimit(2...4).textFieldStyle(.roundedBorder)
                    Text("本机排版只调整阅读格式。AI 优化会把标题、问答与抽样文字发给 \(model?.provider ?? "当前站点")，按所选模型计费，不附图。两种方式都另存副本。")
                        .foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                    Text(model?.label ?? "请先选择学习模型").font(.caption).foregroundStyle(.secondary)
                    HStack {
                        Button("本机排版 · 免费") { showing = false; submit(note,nil) }
                        Spacer()
                        Button("AI 优化并另存") { showing = false; submit(note,direction) }
                            .buttonStyle(.borderedProminent).disabled(model == nil)
                    }
                } else { Text("这份记录还没有问答或总结，请先总结或另选一份笔记。") }
            }
            if !warning.isEmpty { Text(warning).foregroundStyle(.secondary) }
        }.padding(18).frame(width:380)
    }

    private func latest() -> URL? {
        do {
            let entries = try FileManager.default.contentsOfDirectory(at:StudyArchive.library,
                includingPropertiesForKeys:nil,options:.skipsHiddenFiles)
            return entries.filter { FileManager.default.fileExists(atPath:$0.appendingPathComponent("session.json").path) }
                .max { $0.lastPathComponent < $1.lastPathComponent }
        } catch {
            NSLog("暂时无法读取同看历史目录")
            return nil
        }
    }

    private func choose() {
        let picker = NSOpenPanel()
        picker.directoryURL = StudyArchive.library
        picker.canChooseFiles = true
        picker.canChooseDirectories = true
        picker.prompt = "选择笔记或文件夹"
        if picker.runModal() == .OK, let url = picker.url {
            load(url.hasDirectoryPath ? url : url.deletingLastPathComponent())
        }
    }

    private func load(_ folder: URL?) {
        selected = nil
        warning = ""
        guard let folder else { warning = "尚无笔记，可选择含 session.json 的同看笔记目录。"; return }
        do { selected = try NoteRevision(folder:folder) }
        catch { warning = "无法读取同看存档，请选择含 session.json 的笔记目录。" }
    }
}
