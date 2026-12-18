import Cocoa
import Carbon

func endpoint(_ log:String) -> String? {
    let regex = try! NSRegularExpression(pattern:#"Network\.GotoGameServe\(\).*?address=\s*((?:[0-9]{1,3}\.){3}[0-9]{1,3}:[0-9]+)"#)
    guard let m=regex.matches(in:log,range:NSRange(log.startIndex...,in:log)).last,
          let r=Range(m.range(at:1),in:log) else{return nil}
    let s=String(log[r])
    return s.hasSuffix(":1119") || s.hasSuffix(":3724") ? s : nil
}
func currentEndpoint(_ launch:Date?) -> String? {
    let dir=URL(fileURLWithPath:"/Applications/Hearthstone/Logs")
    guard let files=try? FileManager.default.contentsOfDirectory(at:dir,includingPropertiesForKeys:nil),
          let latest=files.filter({$0.lastPathComponent.hasPrefix("Hearthstone_")}).max(by:{$0.path<$1.path}) else{return nil}
    let file=latest.appendingPathComponent("Hearthstone.log")
    guard let date=try? file.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate,
          date >= (launch ?? .distantPast).addingTimeInterval(-2),
          let data=try? Data(contentsOf:file) else{return nil}
    return endpoint(String(decoding:data,as:UTF8.self))
}
func quote(_ s:String)->String { "'" + s.replacingOccurrences(of:"'",with:"'\\''") + "'" }
func script(_ path:String)->String {
    let cmd="/usr/bin/env -i PATH=/usr/bin:/bin:/usr/sbin:/sbin /usr/bin/perl -e " + quote(helper) + " " + String(getuid()) + " " + quote(path)
    let escaped=cmd.replacingOccurrences(of:"\\",with:"\\\\").replacingOccurrences(of:"\"",with:"\\\"").replacingOccurrences(of:"\n",with:"\\n")
    return "do shell script \""+escaped+"\" with prompt \"允許酒館快連暫時管理爐石對戰連線。結束工具即停止服務。\" with administrator privileges"
}
func readLineFD(_ fd:Int32)->String {
    var line="", c:UInt8=0
    while line.count<16 && read(fd,&c,1)==1 {
        if c==10 {return line}
        line.append(Character(UnicodeScalar(c)))
    }
    return "END"
}
func authorize()->Int32 {
    let dir="/private/tmp/td-"+UUID().uuidString, path=dir+"/link"
    guard mkdir(dir,0o700)==0 else{return -1}
    defer {unlink(path);rmdir(dir)}
    let server=socket(AF_UNIX,SOCK_STREAM,0)
    guard server>=0 else{return -1}
    defer {close(server)}
    var addr=sockaddr_un()
    addr.sun_family=sa_family_t(AF_UNIX)
    addr.sun_len=UInt8(MemoryLayout<sockaddr_un>.size)
    withUnsafeMutableBytes(of:&addr.sun_path){$0.copyBytes(from:path.utf8)}
    let len=socklen_t(addr.sun_len)
    guard withUnsafePointer(to:&addr, {$0.withMemoryRebound(to:sockaddr.self,capacity:1){bind(server,$0,len)}})==0, listen(server,1)==0 else{return -1}
    let p=Process()
    p.executableURL=URL(fileURLWithPath:"/usr/bin/osascript")
    p.arguments=["-e",script(path)]
    do {try p.run()} catch {return -1}
    var poller=pollfd(fd:server,events:Int16(POLLIN),revents:0)
    for _ in 0..<240 {
        if poll(&poller,1,500)>0 {
            let fd=accept(server,nil,nil)
            guard fd>=0 else{return -1}
            var uid:uid_t=1,gid:gid_t=1
            var timeout=timeval(tv_sec:12,tv_usec:0)
            setsockopt(fd,SOL_SOCKET,SO_RCVTIMEO,&timeout,socklen_t(MemoryLayout<timeval>.size))
            if getpeereid(fd,&uid,&gid)==0 && uid==0 && readLineFD(fd)=="READY" {return fd}
            close(fd)
            return -1
        }
        if !p.isRunning {break}
    }
    return -1
}
if CommandLine.arguments.contains("--test") {
    precondition(endpoint("Network.GotoGameServe() - address= 192.0.2.1:3724, game=1")=="192.0.2.1:3724")
    precondition(endpoint("Network.GotoGameServe() - address= 192.0.2.1:443")==nil)
    precondition(endpoint("")==nil)
    print(currentEndpoint(nil) != nil ? "log matched" : "no log")
    try! script("/private/tmp/td-"+UUID().uuidString+"/link").write(toFile:"work/test.applescript",atomically:true,encoding:.utf8)
    exit(0)
}
let gameID="unity.Blizzard Entertainment.Hearthstone"
func gameFrame(_ pid:pid_t)->CGRect? {
    guard let top=NSScreen.screens.first?.frame.maxY,
          let windows=CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],kCGNullWindowID) as? [[String:Any]] else{return nil}
    return windows.compactMap { row -> CGRect? in
        guard row[kCGWindowOwnerPID as String] as? Int32 == pid,
              row[kCGWindowLayer as String] as? Int == 0,
              let dict=row[kCGWindowBounds as String] as? NSDictionary,
              let b=CGRect(dictionaryRepresentation:dict), b.width>=320,b.height>=200 else{return nil}
        return CGRect(x:b.minX,y:top-b.maxY,width:b.width,height:b.height)
    }.max{$0.width*$0.height < $1.width*$1.height}
}
let size=CGSize(width:94,height:34)
func limits(_ rect:CGRect)->CGRect {
    CGRect(x:rect.minX+12,y:rect.minY+12,width:rect.width-size.width-24,height:rect.height-size.height-58)
}
func position(_ bounds:CGRect,_ fraction:CGPoint)->CGPoint {
    CGPoint(x:round(bounds.minX+bounds.width*fraction.x),y:round(bounds.minY+bounds.height*fraction.y))
}
func relative(_ bounds:CGRect,_ point:CGPoint)->CGPoint {
    CGPoint(x:max(0,min(1,(point.x-bounds.minX)/bounds.width)),y:max(0,min(1,(point.y-bounds.minY)/bounds.height)))
}
if CommandLine.arguments.contains("--probe") {
    for frame in [CGRect(x:-1440,y:-300,width:1440,height:900),CGRect(x:120,y:75,width:840,height:600)] {
        let b=limits(frame)
        for v in [CGPoint.zero,CGPoint(x:1,y:1),CGPoint(x:0.35,y:0.4)] {
            let p=position(b,v)
            precondition(frame.contains(CGRect(origin:p,size:size)) && position(b,relative(b,p))==p)
        }
    }
    print("Geometry OK")
    for game in NSRunningApplication.runningApplications(withBundleIdentifier:gameID) {
        print("Game frame:",gameFrame(game.processIdentifier) as Any)
    }
    exit(0)
}
final class FloatingButton:NSButton {
    override func draw(_ dirtyRect:NSRect) {
        let ink = NSColor.white.withAlphaComponent(isEnabled ? 1 : 0.78)
        let label = NSAttributedString(string:title,attributes:[.font:NSFont.boldSystemFont(ofSize:13),.foregroundColor:ink])
        let textSize = label.size()
        let iconWidth:CGFloat=11, gap:CGFloat=6
        let x = round(bounds.midX - (iconWidth + gap + textSize.width)/2)
        let y = bounds.midY - 8 + (isHighlighted ? 1 : 0)
        let bolt = NSBezierPath()
        bolt.move(to:CGPoint(x:x+7,y:y))
        for (dx,dy) in [(0,9),(4,9),(3,16),(11,6),(6,6)] {
            bolt.line(to:CGPoint(x:x+CGFloat(dx),y:y+CGFloat(dy)))
        }
        bolt.close()
        ink.setFill()
        bolt.fill()
        label.draw(at:CGPoint(x:x+iconWidth+gap,y:round(y+8-textSize.height/2)))
    }

    override func acceptsFirstMouse(for event:NSEvent?)->Bool {true}
    override func mouseDown(with event:NSEvent) {
        guard isEnabled,let win=window,let frame=controller.frame else{return}
        let start=NSEvent.mouseLocation, origin=win.frame.origin, b=limits(frame)
        var dragged=false
        highlight(true)
        defer {highlight(false)}
        while let e=win.nextEvent(matching:[.leftMouseDragged,.leftMouseUp]) {
            let now=NSEvent.mouseLocation, dx=now.x-start.x, dy=now.y-start.y
            if hypot(dx,dy)>4 {dragged=true}
            if dragged {
                controller.fraction=relative(b,CGPoint(x:origin.x+dx,y:origin.y+dy))
                win.setFrameOrigin(position(b,controller.fraction))
            }
            if e.type == .leftMouseUp {
                if dragged {UserDefaults.standard.set(NSStringFromPoint(controller.fraction),forKey:"position")}
                else if win.frame.contains(now) {controller.run()}
                break
            }
        }
    }
}
signal(SIGPIPE,SIG_IGN)
let app=NSApplication.shared
let controller=Controller()
class Controller:NSObject,NSApplicationDelegate {
    let panel=NSPanel(contentRect:CGRect(origin:.zero,size:size),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
    let status=NSMenuItem(title:"尚未啟用",action:nil,keyEquivalent:"")
    let button=FloatingButton(frame:CGRect(origin:.zero,size:size))
    let item=NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
    var frame:CGRect?
    var fraction=NSPointFromString(UserDefaults.standard.string(forKey:"position") ?? "{1, 0.82}")
    var key:EventHotKeyRef?
    var fd:Int32 = -1
    var busy=false
    var hidden=false
    func applicationDidFinishLaunching(_ n:Notification) {
        item.button?.title="⚡︎ 快連"
        let menu=NSMenu()
        menu.addItem(status)
        menu.addItem(.separator())
        for (title,action) in [("啟用快連",#selector(enable)),("隱藏懸浮按鈕",#selector(toggle(_:))),("重設按鈕位置",#selector(reset)),("結束酒館快連",#selector(quit))] {
            menu.addItem(withTitle:title,action:action,keyEquivalent:"").target=self
        }
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title:"使用有斷線及帳號處分風險",action:nil,keyEquivalent:""))
        item.menu=menu
        panel.level = .floating
        panel.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        panel.hidesOnDeactivate=false
        panel.isOpaque=false
        panel.backgroundColor = .clear
        panel.hasShadow=true
        panel.isMovable=false
        button.target=self
        button.action=#selector(run)
        button.isBordered=false
        button.wantsLayer=true
        button.layer?.cornerRadius=17
        button.layer?.borderWidth=1
        button.layer?.borderColor=NSColor.white.withAlphaComponent(0.32).cgColor
        panel.contentView?.addSubview(button)
        finish("按一下啟用，拖曳可調整位置。")
        let timer=Timer(timeInterval:0.15,repeats:true){[weak self] _ in self?.sync()}
        RunLoop.main.add(timer,forMode:.common)
        var spec=EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(),{_,_,_ in
            if controller.fd>=0 {controller.run()}
            return noErr
        },1,&spec,nil,nil)
        sync()
    }
    @objc func enable(){if fd<0 {run()}}
    @objc func toggle(_ sender:NSMenuItem){
        hidden.toggle()
        sender.title=hidden ? "顯示懸浮按鈕":"隱藏懸浮按鈕"
        sync()
    }
    @objc func reset(){
        fraction=CGPoint(x:1,y:0.82)
        UserDefaults.standard.removeObject(forKey:"position")
        sync()
    }
    func sync(){
        guard !hidden,let game=NSWorkspace.shared.frontmostApplication,game.bundleIdentifier==gameID,
              let rect=gameFrame(game.processIdentifier) else {
            if panel.isVisible {panel.orderOut(nil)}
            frame=nil
            return
        }
        frame=rect
        let p=position(limits(rect),fraction)
        if panel.frame.origin != p {panel.setFrameOrigin(p)}
        if !panel.isVisible {panel.orderFrontRegardless()}
    }
    func describe(_ text:String) {
        status.title=text
        button.toolTip=text+"  ·  拖曳可移動"+(key==nil ? "" : "  ·  ⌥D")
        item.button?.toolTip=text
    }
    @objc func quit(){app.terminate(nil)}
    func finish(_ message:String){
        busy=false
        describe(message)
        button.isEnabled=true
        if fd<0,let k=key {UnregisterEventHotKey(k); key=nil}
        button.title=fd<0 ? "啟用" : "拔線"
        button.layer?.backgroundColor=(fd<0 ? NSColor(white:0.13,alpha:0.94) : NSColor(red:0.02,green:0.38,blue:0.38,alpha:0.96)).cgColor
        item.menu?.item(withTitle:"啟用快連")?.isHidden = fd>=0
    }
    @objc func run(){
        guard !busy else{return}
        busy=true
        button.isEnabled=false
        button.title="處理中"
        if fd<0 {
            describe("等待 macOS 管理員授權…")
            DispatchQueue.global().async {
                let f=authorize()
                DispatchQueue.main.async {
                    self.fd=f
                    if f>=0 {
                        RegisterEventHotKey(UInt32(kVK_ANSI_D),UInt32(optionKey),EventHotKeyID(signature:0x5444564E,id:1),GetApplicationEventTarget(),0,&self.key)
                    }
                    self.finish(f<0 ? "未取得授權，請重試。" : "已啟用。請在爐石位於前景時操作。")
                }
            }
            return
        }
        guard let game=NSWorkspace.shared.frontmostApplication,game.bundleIdentifier=="unity.Blizzard Entertainment.Hearthstone" else {finish("請先切換到爐石視窗。");return}
        let pid=game.processIdentifier, launch=game.launchDate, f=fd
        describe("正在核對對戰連線並嘗試拔線…")
        DispatchQueue.global().async {
            guard let remote=currentEndpoint(launch) else { DispatchQueue.main.async {self.finish("找不到本次對戰的伺服器紀錄。")}; return }
            let request="\(pid) \(remote)\n"
            let result=request.withCString{write(f,$0,request.utf8.count)}==request.utf8.count ? readLineFD(f) : "END"
            DispatchQueue.main.async {
                let messages=["OK":"已解除暫時規則。請確認遊戲是否重連。","MATCH":"找不到唯一對戰連線，未拔線。","GAME":"無法確認爐石程序，未拔線。","WAIT":"操作太快，請稍候再試。","PF":"無法套用網路規則。","ANCHOR":"系統防火牆設定不相容，未拔線。","CLEAN":"規則清理失敗，請重新啟動 Mac。"]
                if result=="CLEAN" || messages[result]==nil {close(f);self.fd = -1}
                self.finish(messages[result] ?? "服務已停止或逾時，請重新啟用。")
            }
        }
    }
}
app.delegate=controller
app.run()
