import Foundation

struct Source: Codable, Equatable {
    var title = ""
    var link = ""
    var author = ""
    var duration: Int?
    var displayName: String { title.isEmpty ? "未命名视频" : title }

    static func webURL(_ input: String) -> URL? {
        guard let url = URL(string: input.trimmingCharacters(in:.whitespacesAndNewlines)),
              ["http","https"].contains(url.scheme?.lowercased()), url.host != nil,
              url.user == nil, url.password == nil else { return nil }
        return url
    }

    func jump(_ second: Int?) -> URL? {
        guard let time = second, let url = Self.webURL(link),
              var parts = URLComponents(url:url,resolvingAgainstBaseURL:false) else { return nil }
        let domain = (parts.host ?? "").lowercased()
        let youtube = ["youtu.be","youtube.com","m.youtube.com","www.youtube.com"].contains(domain)
        let bilibili = ["bilibili.com","www.bilibili.com","m.bilibili.com"].contains(domain)
        guard youtube || bilibili else { return nil }
        parts.fragment = nil
        var query = (parts.queryItems ?? []).filter { !["t","start","time_continue"].contains($0.name) }
        query.append(URLQueryItem(name:"t",value:"\(time)"))
        parts.queryItems = query
        return parts.url
    }
}

struct Playback: Codable {
    let source: Source
    let time: Double?
    let recordedAt: Double

    func position(at date: Date) -> Int? {
        guard let time, time.isFinite, time >= 0, time < 31_536_000,
              abs(date.timeIntervalSince1970 - recordedAt) < 2 else { return nil }
        return Int(time)
    }
}

extension Playback {
    static let cache = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Caches/org.noca.tongkan/playback.json")

    static func recent(now: Date = Date()) -> Playback? {
        guard let bytes = try? Data(contentsOf:cache), let sample = try? JSONDecoder().decode(Playback.self,from:bytes),
              abs(now.timeIntervalSince1970 - sample.recordedAt) < 2,
              Source.webURL(sample.source.link) != nil else { return nil }
        return sample
    }

    static func current(window: String, now: Date, previous: Source) -> Playback? {
        guard let sample = recent(now:now) else { return nil }
        if !previous.link.isEmpty { return previous.link == sample.source.link ? sample : nil }
        let title = sample.source.title.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !title.isEmpty, window.localizedCaseInsensitiveContains(title) else { return nil }
        return sample
    }
}
