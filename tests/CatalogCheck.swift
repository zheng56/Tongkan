import SwiftUI

@MainActor
enum CatalogCheck {
    static func verify(_ directory:URL) throws {
        let suite = "TongkanCatalogCheck." + UUID().uuidString
        let defaults = UserDefaults(suiteName:suite)!
        defer { defaults.removePersistentDomain(forName:suite) }
        let library = ModelLibrary(defaults:defaults,useCache:false)
        let rows = library.models
        assert(library.selected?.id == StudyModel.gptID)
        assert(rows.count > 100 && Set(rows.map(\.route)).count == rows.count)
        assert(rows.allSatisfy { $0.route.hasPrefix("noca/study-") })
        assert(!rows.contains { $0.id.hasPrefix("qwen-image") || $0.id.contains("transcribe") })
        for (key,id) in [("千问","qwen-plus"),("阿里","qwen-plus"),("QWEN","qwen-plus"),
                         ("月之暗面","kimi-k2.5"),("Kimi","kimi-k2.5"),("DeepSeek",StudyModel.deepSeekID)] {
            let found = library.results(brand:"常用",query:key)
            assert(found.contains { $0.id == id })
            print(key,found.count)
        }
        assert(library.results(brand:"全部",query:"").count == rows.count)
        assert(library.results(brand:"常用",query:"").count == ModelLibrary.common.count)
        assert(rows.first { $0.id == "deepseek-v4.1-flash" }?.images == false)
        assert(rows.first { $0.id == "kimi-k3.1-pro" }?.images == true)
        try preview(library,directory:directory)
        library.select(rows.first { $0.id == "kimi-k2.5" }!)
        assert(ModelLibrary(defaults:defaults,useCache:false).selected?.id == "kimi-k2.5")
        defaults.set("noca/study-gone",forKey:"studyModel")
        assert(ModelLibrary(defaults:defaults,useCache:false).selected == nil)
        print("Verified",rows.count,"models in",library.brands.count,"groups, filtering and selection persistence")
    }

    private static func preview(_ library:ModelLibrary,directory:URL) throws {
        let host = NSHostingView(rootView:ModelList(library:library,close:{}))
        let window = NSWindow(contentRect:NSRect(origin:.zero,size:host.fittingSize),
                              styleMask:[.borderless],backing:.buffered,defer:false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        let snapshot = host.bitmapImageRepForCachingDisplay(in:host.bounds)!
        host.cacheDisplay(in:host.bounds, to:snapshot)
        try snapshot.representation(using:.png,properties:[:])?.write(to:directory.appendingPathComponent("menu.png"))
    }
}
