import Foundation

@main
struct Connection {
    static func main() throws {
        let root = URL(fileURLWithPath:CommandLine.arguments[1])
        let sample = try Data(contentsOf:Playback.cache)
        let current = try JSONDecoder().decode(Playback.self,from:sample)
        let clock = Date(timeIntervalSince1970:current.recordedAt)
        let previous = Source()
        assert(Playback.current(window:"另一个窗口",now:clock,previous:previous) == nil)
        assert(Playback.current(window:"视频测试",now:clock.addingTimeInterval(4),previous:previous) == nil)
        guard let data = Playback.current(window:"视频测试 - Google Chrome",now:clock,previous:previous),
              let time = data.position(at:clock) else { fatalError("未收到播放位置") }
        let image = try Data(contentsOf:root.appendingPathComponent("fixture.jpg"))
        var study = Study()
        study.source = data.source
        study.take(image,caption:"同看测试",time:2,position:time)
        assert(study.bookmark(.key))
        let archive = StudyArchive(study,discussion:"")
        let folder = root.appendingPathComponent("integration")
        try archive.write(to:folder)
        print(archive.highlights.first?.backLink ?? "")
    }
}
