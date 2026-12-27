import SwiftUI

@MainActor
final class Jobs: ObservableObject {
    @Published var target = Operator.Target.ubuntu
    @Published var question = ""
    @Published var answer = ""
    @Published var status = "发送前请核对目标和指令"
    @Published var approval: Operator.Approval?
    @Published var reply = ""
    @Published var job: Operator.Job?
    @Published var changing = false
    @Published var stalled = false
    private var stopMacAfterTask = false
    private var watcher: Task<Void,Never>?
    var active: Bool { job != nil || changing }

    func submit() {
        let text = question.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !text.isEmpty, !active else { return }
        let run = Operator.Job(target:target,id:"voice-" + UUID().uuidString.prefix(12).lowercased())
        status = "正在检查 \(target.rawValue)…"
        answer = ""
        changing = true
        Task {
            defer { changing = false }
            do {
                if run.target == .mac {
                    stopMacAfterTask = try await Operator.macIsStopped()
                }
                try await Operator.verify(run.target)
                _ = try await Operator.invoke(["task","start"] + run.parameters + ["--query", text])
                job = run
                watch()
            } catch {
                status = error.localizedDescription
                await releaseDesktop()
            }
        }
    }

    private func releaseDesktop() async {
        guard stopMacAfterTask else { return }
        do {
            _ = try await Operator.invoke(["vm","services","stop","local-mac"])
            stopMacAfterTask = false
        } catch { status = "Mac 控制服务未确认关闭。请运行 noca vm services stop local-mac。" }
    }

    func watch() {
        guard let run = job else { return }
        watcher?.cancel()
        stalled = false
        status = "正在获取任务进度…"
        watcher = Task {
            do {
                while !Task.isCancelled {
                    let current = try await Operator.progress(run)
                    if Task.isCancelled { return }
                    if !update(current) {
                        if job == nil {
                            changing = true
                            await releaseDesktop()
                            changing = false
                        }
                        return
                    }
                    try await Task.sleep(for:.seconds(3))
                }
            } catch {
                if !Task.isCancelled { status = error.localizedDescription; stalled = true }
            }
        }
    }

    private func update(_ current: Operator.Progress) -> Bool {
        switch current.status {
        case "succeeded","failed","stopped":
            status = ["succeeded":"任务已完成","failed":"任务失败，请在控制台查看详情","stopped":"已停止执行"][current.status]!
            answer = current.answer ?? ""
            job = nil
            approval = nil
            return false
        case "awaiting_input","paused","interrupted":
            approval = current.approval
            status = approval == nil ? "已暂停，请在控制台查看任务" : "请核对下方操作"
            stalled = approval == nil
            return false
        default:
            status = current.status == "planning" ? "正在规划…" : "任务执行中…"
            return true
        }
    }

    func decide(_ allow: Bool) {
        guard let run = job, let item = approval, !changing else { return }
        let response = item.needsText ? ["--message",reply] : ["--decision",allow ? "approve" : "deny"]
        changing = true
        Task {
            defer { changing = false }
            do {
                _ = try await Operator.invoke(["task","respond"] + run.parameters + ["--request-id",item.id] + response)
                approval = nil
                reply = ""
                _ = try await Operator.invoke(["task","start"] + run.parameters)
                watch()
            } catch { status = error.localizedDescription; stalled = true }
        }
    }

    func stop() {
        guard let run = job, !changing else { return }
        changing = true
        watcher?.cancel()
        Task {
            defer { changing = false }
            do {
                _ = try await Operator.invoke(["task","stop"] + run.parameters)
                approval = nil
                watch()
            } catch { status = "未确认停止，请在控制台检查 \(run.id)"; stalled = true }
        }
    }
}
