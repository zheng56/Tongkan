import Combine
import AppKit
import SwiftUI
import Carbon.HIToolbox

@main
@MainActor
final class Tongkan: NSObject, NSApplicationDelegate {
    private let speech = Speech()
    private lazy var room = Room(speech:speech)
    private let jobs = Jobs()
    private let live = LiveCompanion()
    private let window = NSPanel(contentRect:NSRect(x:0,y:0,width:466,height:390),
        styleMask:[.titled,.closable,.fullSizeContentView],backing:.buffered,defer:false)
    private var watchIndicator: AnyCancellable?
    private var shortcut: EventHotKeyRef?
    private let item = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)

    static func main() {
        let app = NSApplication.shared
        let delegate = Tongkan()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = makeMenu()
        let keys = bindShortcut() ? "⌃⌥空格" : "菜单栏波形图标"
        let view = Panel(room:room,speech:speech,jobs:jobs,live:live,shortcut:keys,collapse:{ [weak self] in self?.collapse() })
        let host = NSHostingView(rootView:view)
        host.sizingOptions = [.minSize,.intrinsicContentSize,.maxSize]
        window.title = "同看"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.standardWindowButton(.closeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.contentView = host
        window.setContentSize(host.fittingSize)
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.animationBehavior = .none
        window.level = .floating
        window.hidesOnDeactivate = false
        window.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary]
        window.center()
        item.button?.image = NSImage(systemSymbolName:"waveform.circle",accessibilityDescription:"同看")
        item.button?.target = self
        item.button?.action = #selector(toggleWindow)
        item.button?.toolTip = "同看 · " + keys
        watchIndicator = room.$capture.combineLatest(live.$phase).sink { [weak self] state,phase in
            self?.indicate(state,phase)
        }
        present()
    }

    private func indicate(_ study: Room.Capture, _ live: LiveCompanion.Phase) {
        let label: String
        switch live {
        case .off: label = study == .watching ? "同看中" : (study == .paused ? "已暂停" : "")
        case .selecting: label = "选窗口"
        case .listening: label = "正在听"
        case .waiting: label = "思考中"
        case .speaking: label = "朗读中"
        case .paused: label = "已暂停"
        }
        item.button?.title = label
        item.button?.contentTintColor = label.isEmpty ? nil : (label == "已暂停" ? .systemOrange : .systemRed)
        item.length = label.isEmpty ? NSStatusItem.squareLength : NSStatusItem.variableLength
    }

    func bindShortcut() -> Bool {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),eventKind: UInt32(kEventHotKeyPressed))
        let handler: EventHandlerUPP = { _,_,_ in
            DispatchQueue.main.async { (NSApp.delegate as? Tongkan)?.toggleWindow() }
            return noErr
        }
        guard InstallEventHandler(GetApplicationEventTarget(), handler,1,&spec,nil,nil) == noErr else { return false }
        let key = EventHotKeyID(signature:0x544F4E47,id:1)
        return RegisterEventHotKey(UInt32(kVK_Space),UInt32(controlKey|optionKey),key,
                                   GetApplicationEventTarget(),0,&shortcut) == noErr
    }

    @objc func toggleWindow() {
        if window.isVisible && !NSApp.isHidden { collapse() }
        else { present() }
    }

    @objc func collapse() {
        window.orderOut(nil)
        speech.stopDictation()
    }

    func present() {
        NSApp.activate(ignoringOtherApps:true)
        window.makeKeyAndOrderFront(nil)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        present()
        return true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if live.engaged || jobs.active || room.watching || room.thinking || !room.writeFailure.isEmpty {
            let alert = NSAlert()
            alert.messageText = jobs.active ? "任务可能继续运行" : "退出同看？"
            alert.informativeText = jobs.active ? "如要结束任务，请返回窗口点「停止任务」。" : (room.writeFailure.isEmpty ? "将停止采集，保留本机已保存的学习笔记。" : "自动保存失败。请返回并导出笔记。")
            if live.engaged { alert.informativeText = "将结束实时陪伴，清除临时画面和对话。" }
            alert.addButton(withTitle:"返回")
            alert.addButton(withTitle:"退出")
            if alert.runModal() == .alertFirstButtonReturn { return .terminateCancel }
        }
        if live.engaged { live.stop() }
        if room.watching { room.stop() }
        return .terminateNow
    }

    func makeMenu() -> NSMenu {
        let root = NSMenu()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle:"收起同看", action:#selector(collapse),keyEquivalent:"w").target = self
        appMenu.addItem(withTitle:"最小化同看",action:#selector(collapse),keyEquivalent:"m").target = self
        appMenu.addItem(withTitle:"退出同看",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        root.addItem(withTitle:"同看",action:nil,keyEquivalent:"").submenu = appMenu
        let edit = NSMenu(title:"编辑")
        edit.addItem(withTitle:"剪切",action:#selector(NSText.cut(_:)),keyEquivalent:"x")
        edit.addItem(withTitle:"复制",action:#selector(NSText.copy(_:)),keyEquivalent:"c")
        edit.addItem(withTitle:"粘贴",action:#selector(NSText.paste(_:)),keyEquivalent:"v")
        edit.addItem(withTitle:"全选",action:#selector(NSText.selectAll(_:)),keyEquivalent:"a")
        root.addItem(withTitle:"编辑",action:nil,keyEquivalent:"").submenu = edit
        return root
    }
}
