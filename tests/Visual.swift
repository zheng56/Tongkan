import AppKit
@main
struct Visual {
    static func main() async {
        do {
            try await testImage()
        } catch {
            FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
            exit(EXIT_FAILURE)
        }
    }

    private static func testImage() async throws {
        let models = try ComflyCatalog.parse(Data(contentsOf:URL(fileURLWithPath:"comfly_pricing.json")))
        guard CommandLine.arguments.count == 3, let model = models.first(where:{ $0.route == CommandLine.arguments[2] }) else {
            throw AssistantError("请在测试图片路径后指定学习模型的 NOCA 别名。")
        }
        let url = URL(fileURLWithPath:CommandLine.arguments[1])
        guard let pixels = NSBitmapImageRep(data:try Data(contentsOf:url)),
              let jpeg = pixels.representation(using:.jpeg,properties:[.compressionFactor:0.72]) else {
            throw AssistantError("无法读取测试图。")
        }
        var study = Study()
        study.take(jpeg,caption:"",time:3)
        let answer = try await Tutor.answer(.init(study:study,question:"读图回答，左半边和右半边分别是什么颜色？只回答两个颜色词。",previous:"",summary:false,sendImages:true,model:model))
        print(answer.prefix(55))
    }
}
