import SwiftUI

struct ModelList: View {
    @ObservedObject var library: ModelLibrary
    let close: () -> Void
    @State private var query = ""
    @State private var brand = "常用"
    @State private var visionOnly = false
    private let accent = Color(red:0.02,green:0.45,blue:0.42)

    var body: some View {
        let results = library.results(brand:brand,query:query).filter { !visionOnly || $0.images == true }
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Text("选择学习模型").font(.headline)
                Text("\(results.count) 款").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Text(library.notice).font(.caption).foregroundStyle(.secondary)
                Button(library.loading ? "更新中…" : "刷新目录") {
                    Task { await library.refresh() }
                }.disabled(library.loading)
            }
            HStack {
                TextField("搜索全部品牌或型号，例如 千问、Kimi",text:$query)
                    .textFieldStyle(.roundedBorder)
                Toggle("仅标明可附图",isOn:$visionOnly).toggleStyle(.checkbox)
            }
            HStack(spacing:10) {
                categories
                Divider()
                ScrollView {
                    LazyVStack(spacing:4) {
                        if results.isEmpty { Text("无匹配，试试清空搜索或取消筛选").foregroundStyle(.secondary) }
                        ForEach(results) { model in row(model) }
                    }
                }.id([brand,query,String(visionOnly)])
            }
            Divider()
            Text("Comfly 默认组参考价 · 输入 / 输出按百万 Token，按次另标。")
            Text("公开目录不保证账号可用。选择不扣费，提问或总结时按实际用量计费。")
        }.font(.callout).padding(16).frame(width:510,height:435).background(Color(nsColor:.windowBackgroundColor)).tint(accent)
    }

    private var categories: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:3) {
                ForEach(["常用","全部"] + library.brands,id:\.self) { name in
                    let active = name == brand && query.isEmpty
                    Button {
                        query = ""
                        brand = name
                    } label: {
                        Text(name).fontWeight(active ? .semibold : .regular)
                            .frame(maxWidth:.infinity,alignment:.leading).padding(7)
                            .background(active ? accent.opacity(0.14) : .clear,in:RoundedRectangle(cornerRadius:7))
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
        }.frame(width:103)
    }

    private func row(_ model: StudyModel) -> some View {
        let selected = library.selected?.id == model.id
        return Button {
            library.select(model)
            close()
        } label: {
            VStack(alignment:.leading,spacing:4) {
                HStack {
                    Text(model.id).font(.body.weight(.medium)).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    if selected { Image(systemName:"checkmark.circle.fill").foregroundStyle(accent) }
                    Text(model.status).font(.caption)
                        .foregroundStyle(model.status == "曾失败" ? Color.orange : .secondary)
                }
                HStack {
                    Text(model.brand + " · " + model.vision)
                    Spacer()
                    Text(model.price).monospacedDigit()
                }.foregroundStyle(.secondary).font(.caption)
            }.padding(8).background(selected ? accent.opacity(0.11) : Color.secondary.opacity(0.065),
                                      in:RoundedRectangle(cornerRadius:8)).contentShape(Rectangle())
        }.buttonStyle(.plain).help(model.label + " · " + model.vision + " · " + model.price)
    }
}
