import Foundation

@main
enum Bridge {
    private static let maxBytes = 16384
    private static let origin = "chrome-extension://dgdllhecbfaohhficbkmpehnfjlmkjcp/"

    static func main() throws {
        guard CommandLine.arguments.dropFirst().first == origin else { return }
        umask(0o077)
        let destination = Playback.cache
        try FileManager.default.createDirectory(at:destination.deletingLastPathComponent(),withIntermediateDirectories:true)
        var last = Data()
        while let packet = try receive() {
            let sample = try JSONDecoder().decode(Playback.self,from:packet)
            guard Source.webURL(sample.source.link) != nil, abs(Date().timeIntervalSince1970 - sample.recordedAt) < 5 else { break }
            try packet.write(to:destination,options:.atomic)
            last = packet
            var reply = Data()
            let content = try JSONSerialization.data(withJSONObject:["hasTime":sample.time != nil])
            var count = UInt32(content.count).littleEndian
            withUnsafeBytes(of:&count) { reply.append(contentsOf:$0) }
            reply.append(content)
            try FileHandle.standardOutput.write(contentsOf:reply)
        }
        if !last.isEmpty, (try? Data(contentsOf:destination)) == last { try FileManager.default.removeItem(at:destination) }
    }

    static func receive() throws -> Data? {
        guard let header = try readExactly(4) else { return nil }
        let size = header.withUnsafeBytes { Int(UInt32(littleEndian:$0.loadUnaligned(as:UInt32.self))) }
        guard (1...maxBytes).contains(size) else { return nil }
        return try readExactly(size)
    }

    static func readExactly(_ count: Int) throws -> Data? {
        var bytes = Data()
        while bytes.count < count {
            guard let chunk = try FileHandle.standardInput.read(upToCount:count - bytes.count), !chunk.isEmpty else { return nil }
            bytes.append(chunk)
        }
        return bytes
    }
}
