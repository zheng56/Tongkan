import SwiftUI

struct ModelPicker: View {
    @ObservedObject var library: ModelLibrary
    var openAPI: () -> Void = {}
    @State private var open = false

    var body: some View {
        VStack(alignment:.leading,spacing:5) {
            HStack {
                Text("学习模型").font(.headline)
                Button { if library.active.builtIn { open = true } else { openAPI() } } label: {
                    HStack {
                        Text(library.selected?.label ?? "重新选择模型").lineLimit(1).truncationMode(.middle)
                        Spacer()
                        Image(systemName:"chevron.up.chevron.down").font(.caption)
                    }.contentShape(Rectangle())
                }.popover(isPresented:$open,arrowEdge:.bottom) {
                    ModelList(library:library) { open = false }
                }
            }
            if let model = library.selected {
                Text([model.vision, model.status, model.price].joined(separator:"  ·  "))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
