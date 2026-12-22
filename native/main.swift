import Cocoa
import Carbon


func emit(_ ok: Bool, _ message: String) {
    let data = try! JSONSerialization.data(withJSONObject: ["ok":ok,"message":message])
    FileHandle.standardOutput.write(data + Data([10]))
}
struct Shortcut: Hashable { let key: UInt32; let modifiers: UInt32 }
let keys: [String:UInt32] = ["a":0,"s":1,"d":2,"f":3,"h":4,"g":5,"z":6,"x":7,"c":8,"v":9,"b":11,"q":12,"w":13,"e":14,"r":15,"y":16,"t":17,"1":18,"2":19,"3":20,"4":21,"6":22,"5":23,"9":25,"7":26,"8":28,"0":29,"o":31,"u":32,"i":34,"p":35,"l":37,"j":38,"k":40,"n":45,"m":46,"space":49,"return":36,"tab":48,"escape":53,"left":123,"right":124,"down":125,"up":126,"f1":122,"f2":120,"f3":99,"f4":118,"f5":96,"f6":97,"f7":98,"f8":100,"f9":101,"f10":109,"f11":103,"f12":111]
func parse(_ input: String) throws -> Shortcut? {
    let text = input.trimmingCharacters(in:.whitespacesAndNewlines).lowercased()
    if text == "off" { return nil }
    let parts = text.split(separator:"+", omittingEmptySubsequences:false).map { $0.trimmingCharacters(in:.whitespaces) }
    guard let last = parts.last, let key = keys[last] else { throw NSError(domain:"无效按键：\(input)",code:1) }
    var modifiers: UInt32 = 0
    for part in parts.dropLast() {
        let flag: UInt32
        switch part {
        case "cmd","command","⌘": flag = UInt32(cmdKey)
        case "ctrl","control","⌃": flag = UInt32(controlKey)
        case "alt","option","opt","⌥": flag = UInt32(optionKey)
        case "shift","⇧": flag = UInt32(shiftKey)
        default: throw NSError(domain:"无效修饰键：\(part)",code:1)
        }
        guard modifiers & flag == 0 else { throw NSError(domain:"修饰键重复：\(input)",code:1) }
        modifiers |= flag
    }
    guard modifiers & UInt32(cmdKey | controlKey | optionKey) != 0 else { throw NSError(domain:"组合键须包含 Cmd、Ctrl 或 Alt：\(input)",code:1) }
    return Shortcut(key:key,modifiers:modifiers)
}
func perform(_ id:UInt32) {
    guard (1...3).contains(id) else {return}
    let action = ["toggle","previous","next"][Int(id)-1]
    queue.async {
        do {
            try sendAction(action)
            DispatchQueue.main.async { statusItem?.button?.toolTip = "MyGo 全局快捷键 · " + action }
        } catch {
            DispatchQueue.main.async {
                statusItem?.button?.toolTip = "播放控制失败，请检查 MyGo 的编程助手设置和播放队列"
                NSSound.beep()
            }
        }
    }
}
if CommandLine.arguments.contains("--self-test") {
    do {
        let standard = try parse("Ctrl+Alt+Cmd+Space")
        assert(standard == Shortcut(key:49,modifiers:UInt32(controlKey | optionKey | cmdKey)))
        let symbols = try parse("⌘+⇧+Left"), words = try parse("Shift+Command+Left")
        assert(symbols == words)
        let disabled = try parse("off")
        assert(disabled == nil)
        for bad in ["Space","Shift+A","Cmd+","Cmd+Cmd+A","Cmd+Unknown","Bogus+A"] {
            do { _ = try parse(bad); fatalError("accepted invalid shortcut: \(bad)") } catch {}
        }
        emit(true,"Shortcut parser tests passed")
        exit(0)
    } catch { emit(false,String(describing:error)); exit(1) }
}
let application = NSApplication.shared
application.setActivationPolicy(.accessory)
var refs: [EventHotKeyRef] = []
var activeConfig: [String:String] = [:]
func registerConfig(_ config: [String:String]) throws {
    refs.forEach { UnregisterEventHotKey($0) }; refs.removeAll()
    var unique = Set<Shortcut>()
    do {
        for (index,name) in ["toggle","previous","next"].enumerated() {
            guard let shortcut = try parse(config[name] ?? "off") else { continue }
            guard unique.insert(shortcut).inserted else { throw NSError(domain:"这个组合键已用于另一个动作",code:1) }
            var ref: EventHotKeyRef?
            let result = RegisterEventHotKey(shortcut.key,shortcut.modifiers,EventHotKeyID(signature:0x4D59474F,id:UInt32(index+1)),GetApplicationEventTarget(),OptionBits(kEventHotKeyExclusive),&ref)
            guard result == noErr, let ref else { throw NSError(domain:"这个组合键已被占用，请换一个",code:Int(result)) }
            refs.append(ref)
        }
    } catch {
        refs.forEach { UnregisterEventHotKey($0) }; refs.removeAll()
        throw error
    }
}
final class Recorder: NSObject, NSWindowDelegate {
    var window: NSWindow!
    var buttons: [NSButton] = []
    var recording: Int?
    var monitor: Any?
    let names = ["toggle","previous","next"]
    let hint = NSTextField(labelWithString:"点击组合键，然后直接按键录入")
    @objc func openSettings(_ sender: Any?) { show() }
    func show() {
        if window == nil {
            window = NSWindow(contentRect:NSRect(x:0,y:0,width:460,height:252),styleMask:[.titled,.closable],backing:.buffered,defer:false)
            window.title = "全局快捷键"
            window.isReleasedWhenClosed = false
            window.delegate = self
            let view = window.contentView!
            for (i,title) in ["播放／暂停","上一首","下一首"].enumerated() {
                let label = NSTextField(labelWithString:title)
                label.frame = NSRect(x:28,y:190-i*52,width:130,height:24)
                label.font = .systemFont(ofSize:14)
                view.addSubview(label)
                let button = NSButton(title:"",target:self,action:#selector(record(_:)))
                button.tag = i
                button.frame = NSRect(x:172,y:184-i*52,width:260,height:36)
                button.bezelStyle = .rounded
                view.addSubview(button); buttons.append(button)
            }
            hint.frame = NSRect(x:28,y:22,width:408,height:42)
            hint.font = .systemFont(ofSize:12)
            hint.textColor = .secondaryLabelColor
            hint.maximumNumberOfLines = 2
            view.addSubview(hint)
            monitor = NSEvent.addLocalMonitorForEvents(matching:.keyDown) { [weak self] event in
                guard let self, self.recording != nil, event.window === self.window else { return event }
                self.capture(event); return nil
            }
            window.center()
        }
        refresh()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps:true)
    }
    func refresh() {
        for (i,button) in buttons.enumerated() {
            let text = activeConfig[names[i]] ?? "off"
            button.title = recording == i ? "请按下组合键…" : text == "off" ? "未设置" : text.replacingOccurrences(of:"Ctrl+",with:"⌃ ").replacingOccurrences(of:"Alt+",with:"⌥ ").replacingOccurrences(of:"Cmd+",with:"⌘ ").replacingOccurrences(of:"Shift+",with:"⇧ ")
        }
    }
    @objc func record(_ sender: NSButton) {
        refs.forEach { UnregisterEventHotKey($0) }; refs.removeAll()
        recording = sender.tag
        hint.stringValue = "按组合键保存 · Esc 取消 · Delete 清除"
        refresh()
    }
    func capture(_ event: NSEvent) {
        guard let index = recording else { return }
        if event.keyCode == 53 { cancel(); return }
        var text = "off"
        if event.keyCode != 51 && event.keyCode != 117 {
            guard let key = keys.first(where: { $0.value == UInt32(event.keyCode) })?.key else {
                hint.stringValue = "暂不支持这个按键，请换一个"; return
            }
            var parts: [String] = []
            let flags = event.modifierFlags
            if flags.contains(.control) { parts.append("Ctrl") }
            if flags.contains(.option) { parts.append("Alt") }
            if flags.contains(.command) { parts.append("Cmd") }
            if flags.contains(.shift) { parts.append("Shift") }
            parts.append(key.count == 1 ? key.uppercased() : key.capitalized)
            text = parts.joined(separator:"+")
        }
        var candidate = activeConfig; candidate[names[index]] = text
        do {
            try registerConfig(candidate)
            if !CommandLine.arguments.contains("--recorder-test") {
                try JSONEncoder().encode(candidate).write(to:configURL,options:.atomic)
            }
            activeConfig = candidate
            recording = nil
            hint.stringValue = "已保存"

        } catch {
            refs.forEach { UnregisterEventHotKey($0) }; refs.removeAll()
            hint.stringValue = (error as NSError).domain
            // Keep recording with our bindings released; closing restores the old ones.
        }
        refresh()
    }
    func cancel() {
        recording = nil
        do { try registerConfig(activeConfig); hint.stringValue = "点击组合键，然后直接按键录入" }
        catch { hint.stringValue = (error as NSError).domain; NSSound.beep() }
        refresh()
    }
    func windowWillClose(_ notification: Notification) { cancel() }
    func windowDidResignKey(_ notification: Notification) { if recording != nil { cancel() } }
}
let recorder = Recorder()
var statusItem: NSStatusItem?
if CommandLine.arguments.contains("--recorder-test") {
    activeConfig = ["toggle":"Ctrl+Alt+Cmd+Space","previous":"Ctrl+Alt+Cmd+Left","next":"Ctrl+Alt+Cmd+Right"]
    recorder.show()
    recorder.record(recorder.buttons[0])
    let event = NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:[.control,.option,.command,.shift],timestamp:0,windowNumber:recorder.window.windowNumber,context:nil,characters:"k",charactersIgnoringModifiers:"k",isARepeat:false,keyCode:40)!
    recorder.capture(event)
    assert(activeConfig["toggle"] == "Ctrl+Alt+Cmd+Shift+K")
    assert(recorder.recording == nil)
    recorder.record(recorder.buttons[1])
    recorder.capture(event)
    assert(recorder.recording == 1) // Duplicate is rejected, original preserved.
    assert(activeConfig["previous"] == "Ctrl+Alt+Cmd+Left")
    recorder.cancel()
    assert(refs.count == 3)
    recorder.record(recorder.buttons[2])
    let delete = NSEvent.keyEvent(with:.keyDown,location:.zero,modifierFlags:[],timestamp:0,windowNumber:recorder.window.windowNumber,context:nil,characters:"",charactersIgnoringModifiers:"",isARepeat:false,keyCode:51)!
    recorder.capture(delete)
    assert(activeConfig["next"] == "off")
    assert(refs.count == 2)
    refs.forEach { UnregisterEventHotKey($0) }
    emit(true,"Recorder capture, duplicate rejection, cancel restoration and clearing passed")
    exit(0)
}

let channel = Notification.Name("dev.mygo.global-hotkeys.record")
let mode = CommandLine.arguments.dropFirst().first ?? "--agent"
func reply(_ ok: Bool, _ text: String) {
    if mode != "--agent" { emit(ok,text) }
}
func ready() {
    reply(true,FileManager.default.fileExists(atPath:agentFile.path) ? "auto" : "manual")
}
func enabled() -> Bool {
    guard let grant = try? Data(contentsOf:dataDir.appendingPathComponent("granted.json")),
          (try? JSONDecoder().decode(Bool.self,from:grant)) == true else {return false}
    return FileManager.default.fileExists(atPath:base.appendingPathComponent("plugins/global-hotkeys/plugin.json").path)
}
guard enabled(), FileManager.default.fileExists(atPath:socketURL.path),
      let player = NSRunningApplication.runningApplications(withBundleIdentifier:"dev.egoist.music").first else { exit(0) }
if mode == "--enable" || mode == "--disable" {
    do {
        try setStartup(mode == "--enable")
        ready()
    } catch { reply(false,"无法更改启动项，请检查系统登录项设置。") }
    exit(0)
}
// The launch agent and a manually opened plugin page may race at startup.
let lockFD = open(dataDir.appendingPathComponent("helper.lock").path,O_CREAT|O_RDWR|O_NOFOLLOW,0o600)
guard lockFD >= 0 else {reply(false,"无法创建快捷键锁文件");exit(1)}
if flock(lockFD,LOCK_EX|LOCK_NB) != 0 {
    guard errno == EWOULDBLOCK else {reply(false,"无法检查快捷键进程");exit(1)}
    if mode == "--record" {
        DistributedNotificationCenter.default().postNotificationName(channel,object:nil,userInfo:nil,deliverImmediately:true)
    }
    ready()
    exit(0)
}
let watcher = DispatchSource.makeProcessSource(identifier:player.processIdentifier,eventMask:.exit,queue:.main)
watcher.setEventHandler { exit(0) }
watcher.resume()
let observer = DistributedNotificationCenter.default().addObserver(forName:channel,object:nil,queue:.main){_ in recorder.show()}
Timer.scheduledTimer(withTimeInterval:3,repeats:true){_ in
    if player.isTerminated || !enabled() {exit(0)}
}
let config = (try? JSONDecoder().decode([String:String].self,from:Data(contentsOf:configURL))) ?? defaults
activeConfig = config
    var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
    let installed = InstallEventHandler(GetApplicationEventTarget(), { _,event,_ in
        var id = EventHotKeyID()
        let result = GetEventParameter(event,EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),nil,MemoryLayout<EventHotKeyID>.size,nil,&id)
        if result == noErr { perform(id.id) }
        return noErr
    },1,&type,nil,nil)

guard installed == noErr else {exit(1)}
    statusItem = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
    statusItem?.button?.image = NSImage(systemSymbolName:"keyboard",accessibilityDescription:"MyGo 全局快捷键")
    statusItem?.button?.toolTip = "MyGo 全局快捷键"
    statusItem?.button?.target = recorder
    statusItem?.button?.action = #selector(Recorder.openSettings(_:))

do { try registerConfig(config) } catch {
    recorder.show()
    recorder.hint.stringValue = (error as NSError).domain
}
if mode == "--record" { recorder.show() }
if refs.isEmpty && config.values.contains(where: {$0 != "off"}) {
    reply(false,"组合键冲突，请从菜单栏键盘图标重新设置。")
} else { ready() }
application.run()
