import SwiftUI

@MainActor
final class ModelLibrary: ObservableObject {
    @Published private(set) var models: [StudyModel] = []
    @Published private(set) var notice = ""
    @Published private(set) var loading = false
    @Published private(set) var selected: StudyModel?
    @Published private(set) var sites: [APISite] = []
    @Published private(set) var active = APISite.comfly
    private var comflyModel: StudyModel? {
        let route = defaults.string(forKey:Self.preference) ?? "noca/study-gpt"
        return models.first { $0.route == route }
    }
    var builtInSite: APISite {
        var site = APISite.comfly
        site.model = comflyModel?.id ?? ""
        return site
    }
    var allSites: [APISite] { [builtInSite] + sites }
    private let defaults: UserDefaults
    private let cache: URL?
    private static let preference = "studyModel"
    static let common = ["gpt-4.1-mini","deepseek-v4.1-flash-1214","deepseek-chat",
                         "qwen-turbo","qwen-plus","qwen3-vl-plus","kimi-k2.5","kimi-k3.1-pro",
                         "glm-4.5-flash","doubao-seed-2-0-lite-260215"]
    static let primary = ["DeepSeek","阿里 · 千问","Kimi","豆包","智谱 GLM","OpenAI"]

    init(defaults: UserDefaults = .standard, bundle: Bundle = .main, useCache: Bool = true) {
        self.defaults = defaults
        cache = useCache ? FileManager.default.urls(for:.cachesDirectory,in:.userDomainMask).first?
            .appendingPathComponent("Tongkan/comfly_pricing.json") : nil
        if let bytes = defaults.data(forKey:"apiSites") {
            if let saved = try? JSONDecoder().decode([APISite].self,from:bytes) { sites = saved }
            else { notice = "站点记录无法读取" }
        }
        let activeID = defaults.string(forKey:"activeSite") ?? APISite.comfly.id
        if let custom = sites.first(where:{ $0.id == activeID }) {
            active = custom
            selected = custom.studyModel
        }
        if let cache, FileManager.default.fileExists(atPath:cache.path) {
            do { try load(Data(contentsOf:cache)); return }
            catch { notice = "缓存无效，使用内置目录" }
        }
        let resource = bundle.url(forResource:"comfly_pricing",withExtension:"json")
            ?? URL(fileURLWithPath:"comfly_pricing.json")
        do { try load(Data(contentsOf:resource)) }
        catch { notice = "目录读取失败，请点刷新" }
    }

    var brands: [String] {
        let all = Set(models.map(\.brand))
        return Self.primary.filter(all.contains) + all.subtracting(Self.primary).sorted()
    }

    func results(brand: String, query: String) -> [StudyModel] {
        if !query.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty {
            return models.filter { $0.matches(query) }
        }
        if brand == "常用" { return Self.common.compactMap { id in models.first { $0.id == id } } }
        return brand == "全部" ? models : models.filter { $0.brand == brand }
    }

    func select(_ model: StudyModel) {
        guard active.builtIn, model.site == nil else { return }
        defaults.set(model.route,forKey:Self.preference)
        selected = model
    }

    func activate(_ site: APISite) throws {
        if site.builtIn {
            guard let choice = models.first(where:{ $0.id == site.model }) else {
                throw AssistantError("请从 Comfly 目录选择学习模型。")
            }
            active = .comfly
            select(choice)
        } else {
            var updated = sites
            if let index = updated.firstIndex(where:{ $0.id == site.id }) {
                guard updated[index].base == site.base else { throw AssistantError("更换网址请新增站点。") }
                updated[index] = site
            } else { updated.append(site) }
            defaults.set(try JSONEncoder().encode(updated),forKey:"apiSites")
            sites = updated
            active = site
            selected = site.studyModel
        }
        defaults.set(site.id,forKey:"activeSite")
    }

    private func load(_ bytes: Data) throws {
        let entries = try ComflyCatalog.parse(bytes)
        models = entries.sorted {
            if $0.standardGroup != $1.standardGroup { return $0.standardGroup }
            if $0.brand != $1.brand { return $0.brand < $1.brand }
            return $0.id.localizedStandardCompare($1.id) == .orderedDescending
        }
        if active.builtIn { selected = comflyModel }
    }

    func refresh() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        let url = URL(string:"https://ai.comfly.org/api/pricing")!
        do {
            let (bytes,response) = try await URLSession.shared.data(for:URLRequest(
                url:url,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:18))
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            try load(bytes)
            notice = "已更新"
            if let cache {
                try FileManager.default.createDirectory(at:cache.deletingLastPathComponent(),withIntermediateDirectories:true)
                try bytes.write(to:cache,options:.atomic)
            }
        } catch let error as CocoaError where error.isFileError {
            notice = "已更新，缓存写入失败"
        } catch { notice = "刷新失败，保留原目录" }
    }
}
