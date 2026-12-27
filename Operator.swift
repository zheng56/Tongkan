import Foundation

struct Operator {
    enum Target: String, CaseIterable {
        case ubuntu = "Ubuntu 虚拟电脑"
        case mac = "我的 Mac"
        var sandbox: String { self == .ubuntu ? "noca-comfly" : "noca-mac" }
        var kind: String { self == .ubuntu ? "multipass" : "local" }
    }
    struct Approval {
        let id: String
        let details: String
        let needsText: Bool
    }
    struct Job {
        let target: Target
        let id: String
        var parameters: [String] { [target.sandbox,"--task-id",id] }
    }
    struct Progress {
        let status: String
        let answer: String?
        let approval: Approval?
    }
    private struct Fleet: Decodable {
        struct VM: Decodable {
            let id: String
            let kind: String
            let linked_sandbox: String?
        }
        let vms: [VM]
    }
    static func invoke(_ arguments: [String], comflyKey: String? = nil) async throws -> Data {
        try await Task.detached {
            let command = Process()
            let home = FileManager.default.homeDirectoryForCurrentUser
            command.executableURL = home.appendingPathComponent(".local/bin/noca")
            command.currentDirectoryURL = home
            command.arguments = arguments
            command.environment = ["HOME":home.path,"USER":NSUserName(),"LANG":"en_US.UTF-8",
                "PATH":home.path + "/.local/bin:/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin",
                "DOCKER_HOST":"unix://" + home.path + "/.colima/noca/docker.sock"]
            if let comflyKey { command.environment?["COMFLY_API_KEY"] = comflyKey }
            let pipe = Pipe()
            command.standardOutput = pipe
            command.standardError = FileHandle.nullDevice
            command.standardInput = FileHandle.nullDevice
            try command.run()
            let output = pipe.fileHandleForReading.readDataToEndOfFile()
            command.waitUntilExit()
            guard command.terminationStatus == 0 else {
                throw AssistantError("NOCA 未完成「\(arguments.prefix(3).joined(separator:" "))」。请检查控制台中的服务和任务状态。")
            }
            return output
        }.value
    }

    static func macIsStopped() async throws -> Bool {
        struct ServiceState: Decodable { let state: String }
        let bytes = try await invoke(["vm","services","status","local-mac","-o","json"])
        return try JSONDecoder().decode(ServiceState.self,from:bytes).state == "stopped"
    }

    static func verify(_ target: Target) async throws {
        let registry = try await invoke(["vm","list","-o","json"])
        let machines = try JSONDecoder().decode(Fleet.self,from:registry)
        guard let vm = machines.vms.first(where:{ $0.linked_sandbox == target.sandbox && $0.kind == target.kind }) else {
            throw AssistantError("目标尚未连接。请检查 NOCA 里的 \(target.sandbox) 和设备权限。")
        }
        if target == .ubuntu {
            _ = try await invoke(["vm","test",vm.id])
            return
        }
        do {
            _ = try await invoke(["vm","services","start",vm.id])
            _ = try await invoke(["vm","test",vm.id])
        } catch {
            throw AssistantError("Mac 控制尚未就绪。请检查 computer_controller 的设备控制和数据访问、屏幕录制权限。")
        }
    }

    static func progress(_ job: Job) async throws -> Progress {
        try parse(await invoke(["task","status"] + job.parameters))
    }

    static func parse(_ bytes: Data) throws -> Progress {
        typealias Fields = [String:Any]
        guard let body = try JSONSerialization.jsonObject(with:bytes) as? Fields, let status = body["status"] as? String else {
            throw AssistantError("没有读到任务进度。")
        }
        let final = body["final"] as? Fields
        let requests = body["requests"] as? [Fields] ?? []
        var approval: Approval?
        if let row = requests.first(where:{ $0["status"] as? String == "pending" }),
           let id = row["id"] as? String, let payload = row["payload"] as? Fields {
            let calls = payload["approvals"] as? [Fields] ?? []
            let text = try calls.map { call -> String in
                let encoded = try JSONSerialization.data(withJSONObject:call["args"] ?? [:],options:[.prettyPrinted,.withoutEscapingSlashes])
                return (call["tool"] as? String ?? "操作") + "\n" + String(decoding:encoded,as:UTF8.self)
            }.joined(separator:"\n")
            let question = payload["question"] as? String ?? "请补充任务信息"
            approval = Approval(id:id,details:calls.isEmpty ? question : text,needsText:calls.isEmpty)
        }
        return Progress(status:status,answer:final?["conclusion"] as? String,approval:approval)
    }
}
