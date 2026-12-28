import AppKit
import SwiftUI

extension NSScreen {
    var screenNumber:UInt32? {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }
}

@main enum WenXinWuKui {
    @MainActor static func main() {
        let app=NSApplication.shared
        app.setActivationPolicy(.accessory)
        #if DESK_TEST
        let delegate=DesktopChecks()
        #else
        let delegate=PenguinApp()
        #endif
        app.delegate=delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor class PenguinApp:NSObject,NSApplicationDelegate,NSWindowDelegate,NSMenuDelegate {
    let store:LocalStore
    let audio:LocalAudio
    var file:StateFile
    let clock:PayClock
    let model:WidgetState
    let pet=PetView(frame:NSRect(x:0,y:0,width:132,height:132))
    lazy var petWindow=FeatherPanel(content:pet,name:"凑凑")
    lazy var pill=FeatherPanel(content:host(CountdownPill(model:model),size:DockLayout.pillSize),name:"问薪无愧 · 倒计时")
    lazy var card=FeatherPanel(content:host(SalaryCard(model:model),size:DockLayout.cardSize),name:"问薪无愧 · 详情")
    var windows:[FeatherPanel]{[petWindow,pill,card]}
    var settings:Options {file.settings}
    var status:NSStatusItem?
    var preferences:NSWindow?
    var draft:Draft?
    var savedPortrait:NSImage?
    var nextTick:Timer?,nextJoke:Timer?,dismiss:Timer?
    var barDelay:Timer?, secondTick:Timer?
    var overBar=false
    var reaction=Reactions()
    var bag=SurpriseBag()
    var lines:[Pose:Int]=[:]
    var queue=[Message]()
    var lastTime:Date?
    var moving=false,hidden=false,setup=false
    var suspended=Set<String>()
    var active:Bool { !hidden && suspended.isEmpty }
    var failureHandled=false
    var isTest:Bool { false }
    var now:Date { Date() }
    var showOptions:Options {
        var s=settings
        if let draft {
            s.size=draft.settings.size;s.corner=draft.settings.corner;s.screen=draft.settings.screen
            s.place=draft.settings.place;s.spacing=draft.settings.spacing;s.edgeEnabled=draft.settings.edgeEnabled
            s.customLook=draft.settings.customLook
            s.minuteDisplay=draft.settings.minuteDisplay;s.countdownStyle=draft.settings.countdownStyle
            s.showInFullScreen=draft.settings.showInFullScreen
            // A new mask takes effect while previewing. Removing it requires Save.
            s.privacy = s.privacy || draft.settings.privacy
            s.quiet = s.quiet || draft.settings.quiet
        }
        return s
    }
    init(root:URL?=nil,resources:URL?=nil,zone:TimeZone = .autoupdatingCurrent) {
        let local=LocalStore(root:root),loaded=local.load(),cal=PayClock(timeZone:zone)
        store=local;file=loaded;clock=cal
        audio=LocalAudio(local,resources:resources)
        model=WidgetState(loaded.settings,cal.read(at:Date(),loaded.settings,loaded.log))
        super.init()
    }
    func applicationDidFinishLaunching(_ notification:Notification) {
        setupDesktop()
    }
    func setupDesktop() {
        let first = !file.log.welcomed
        savedPortrait=store.getImage()
        if settings.customLook && savedPortrait==nil { file.settings.customLook=false }
        model.perform={ [weak self] cmd in self?.perform(cmd) }
        model.expanded=first
        pet.onHover={ [weak self] inside in
            guard let self, self.active && !self.moving else{return}
            self.model.hovering=inside
            self.showBar(linger:!inside)
        }
        model.pillHover={ [weak self] inside in
            guard let self else{return}
            self.overBar=inside;self.showBar(linger:!inside)
        }
        pet.onTouch={ [weak self] pose in
            guard let self else{return}
            let reply=self.reaction.receive(pose,at:ProcessInfo.processInfo.systemUptime)
            self.interact(reply)
        }
        pet.onDwell={ [weak self] in
            guard let self,self.active,!self.moving,self.preferences==nil,!self.model.settings.quiet,
                  self.model.message?.important != true else{return}
            self.interact(.howl)
        }
        pet.onContext={ [weak self] e in self?.context(e) }
        pet.onDetails={ [weak self] in self?.perform(.showDetail) }
        pet.onMove={ [weak self] p,pointer,done in self?.move(to:p,pointer:pointer,finished:done) }
        if !isTest {
            installMenu()
            observeEvents()
        }
        setup=true
        applyStyle()
        refresh()
        pet.scheduleBlink()
        scheduleSurprise()
        if store.recovered || store.errorText != nil {
            let warning=store.errorText ?? "原设置暂时读不出来，已留一份副本。"
            present(Message(cue:.welcome,pose:.alarm,line:warning,caption:"请在设置里核对计薪信息。",length:14,important:true))
        }
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows:Bool)->Bool {
        guard setup else{return false}
        if hidden {perform(.reveal)}
        if let preferences {NSApp.activate();preferences.makeKeyAndOrderFront(nil)}
        else if settings.salaryCents==nil {openPreferences()}
        else {model.expanded=true;layout()}
        return false
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool {false}
    func applicationWillTerminate(_ notification:Notification) {
        setup=false
        nextTick?.invalidate();nextJoke?.invalidate();dismiss?.invalidate();barDelay?.invalidate();secondTick?.invalidate()
        pet.rest();audio.stop()
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        if let status {NSStatusBar.system.removeStatusItem(status)}
    }
    func observeEvents(){
        let nc=NotificationCenter.default
        nc.addObserver(self,selector:#selector(displayChanged),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        for n:NSNotification.Name in [.NSSystemTimeZoneDidChange,.NSSystemClockDidChange] {
            nc.addObserver(self,selector:#selector(clockChanged),name:n,object:nil)
        }
        let wc=NSWorkspace.shared.notificationCenter
        for n in [NSWorkspace.willSleepNotification,NSWorkspace.screensDidSleepNotification,NSWorkspace.sessionDidResignActiveNotification,
                  NSWorkspace.didWakeNotification,NSWorkspace.screensDidWakeNotification,NSWorkspace.sessionDidBecomeActiveNotification] {
            wc.addObserver(self,selector:#selector(power(_:)),name:n,object:nil)
        }
        wc.addObserver(self,selector:#selector(displayChanged),name:NSWorkspace.activeSpaceDidChangeNotification,object:nil)
    }
    @objc func power(_ notice:Notification) {
        let wasSuspended = !suspended.isEmpty
        switch notice.name {
        case NSWorkspace.willSleepNotification:suspended.insert("mac")
        case NSWorkspace.screensDidSleepNotification:suspended.insert("screen")
        case NSWorkspace.sessionDidResignActiveNotification:suspended.insert("session")
        case NSWorkspace.didWakeNotification:suspended.remove("mac")
        case NSWorkspace.screensDidWakeNotification:suspended.remove("screen")
        case NSWorkspace.sessionDidBecomeActiveNotification:suspended.remove("session")
        default:break
        }
        guard wasSuspended != !suspended.isEmpty else{return}
        if !suspended.isEmpty {
            nextTick?.invalidate();nextJoke?.invalidate()
            moving=false;model.expanded=false;model.hovering=false
            clearMessages();pet.rest();layout()
        } else {
            refresh();layout()
            if active {pet.scheduleBlink()}
            scheduleSurprise()
        }
    }
    @objc func displayChanged(){
        draft?.allScreens=screens()
        layout()
    }
    @objc func clockChanged(){lastTime=nil;refresh()}
    func screens()->[(UInt32,String)] {
        NSScreen.screens.compactMap{screen in screen.screenNumber.map{($0,screen.localizedName)}}
    }
    func targetScreen(_ s:Options) -> NSScreen? {
        if let n=s.screen,let screen=NSScreen.screens.first(where:{$0.screenNumber==n}) {return screen}
        return NSScreen.screens.first ?? NSScreen.main
    }
    func layout(){
        guard setup else{return}
        guard active else {secondTick?.invalidate();windows.forEach{$0.hide()};return}
        guard !moving,let display=targetScreen(model.settings) else{return}
        let s=model.settings
        let frames=DockLayout(screen:display.deskArea,corner:s.corner,size:s.size,barSize:model.message.map{CompactNotice($0).size} ?? DockLayout.pillSize,
                              place:s.place,cornerGap:s.cornerGap,custom:s.customLook)
        pet.configure(frames,animate:petWindow.isVisible)
        petWindow.place(frames.pet);pill.place(frames.pill);card.place(frames.card)
        petWindow.show();showBar()
        if model.expanded {card.show()} else {card.hide()}
    }
    // 秒表只刷新可见的小黑条。计薪、提醒和保存仍由整分钟定时器处理。
    func syncSeconds() {
        secondTick?.invalidate();secondTick=nil
        guard active && !moving && pill.isVisible && model.message==nil && model.settings.countdown.ticks else{return}
        let date=now
        let value=clock.calendar.component(.second,from:date)
        // 跨分钟时由 refresh 一起更新剩余分钟和秒数。
        if let last=lastTime,clock.calendar.isDate(last,equalTo:date,toGranularity:.minute),model.second != value {
            model.second=value
        }
        let phase=date.timeIntervalSince1970.truncatingRemainder(dividingBy:1)
        secondTick=after(1.03-phase){[weak self] in self?.syncSeconds()}
    }
    func showBar(linger:Bool=false) {
        defer {syncSeconds()}
        barDelay?.invalidate();barDelay=nil
        guard active && !moving else {pill.hide();return}
        if model.settings.place?.side == nil || model.message != nil || model.expanded || model.hovering || overBar {
            pill.show()
        } else if linger && pill.isVisible {
            // Allow the pointer to cross the gap between a peeking pet and its countdown.
            barDelay=after(1.15){[weak self] in self?.showBar()}
        } else {pill.hide()}
    }
    func applyStyle(){
        let s=showOptions
        if s.mask && !model.settings.mask || (s.quiet && !model.settings.quiet) {
            clearMessages()
        }
        if s != model.settings {model.settings=s}
        pet.custom=s.customLook ? (draft?.portrait ?? savedPortrait):nil
        for window in windows {window.enableFullscreen(s.showInFullScreen)}
        layout()
    }
    func move(to p:NSPoint,pointer:NSPoint?=nil,finished:Bool) {
        let finger=pointer ?? p
        guard let screen=NSScreen.screens.first(where:{$0.frame.contains(finger)}) ?? targetScreen(model.settings) else{return}
        let area=screen.deskArea,s=model.settings
        let position=DockLayout.drop(at:p,pointer:finger,in:area,size:s.size,autoEdge:s.autoEdge)
        if !finished {
            if !moving {
                moving=true;model.hovering=false;overBar=false
                barDelay?.invalidate()
                [pill,card].forEach{$0.hide()}
            }
            let preview=DockLayout(screen:area,corner:s.corner,size:s.size,place:position,custom:s.customLook)
            pet.configure(preview,animate:true)
            petWindow.place(preview.pet)
        } else {
            moving=false;overBar=false
            let corner=DockLayout.nearest(p,in:area)
            let id=(screen==NSScreen.screens.first) ? nil : screen.screenNumber
            if let draft {
                draft.settings.corner=corner;draft.settings.screen=id;draft.settings.place=position
            } else {
                file.settings.corner=corner;file.settings.screen=id;file.settings.place=position
                persist()
            }
            applyStyle()
        }
    }
    @discardableResult func persist()->Bool {
        if store.save(file) {failureHandled=false;return true}
        if !failureHandled {
            failureHandled=true
            present(Message(cue:.welcome,pose:.alarm,line:"本次修改没能保存",caption:"请检查本机设置目录的写入权限。",length:12,important:true))
        }
        return false
    }

    // Recompute from the wall clock. A sleeping Mac never accumulates a timer backlog.
    func refresh(){
        guard setup else{return}
        let date=now
        let old=file.log
        let messages=Reminders.collect(at:date,previous:lastTime,clock:clock,file:&file)
        lastTime=date
        model.report=clock.read(at:date,settings,file.log)
        model.second=clock.calendar.component(.second,from:date)
        if old != file.log {persist()}
        updateStatus()
        if active && !model.settings.quiet {
            for msg in messages {
                if model.settings.mask && !settings.mask && msg.cue != .welcome {
                    present(Persona.reminder(msg.cue,model.report,model.settings,variant:0))
                } else {present(msg)}
            }
        }
        scheduleMinute()
    }
    func scheduleMinute(){
        nextTick?.invalidate()
        guard suspended.isEmpty else{return}
        let delay=60-now.timeIntervalSince1970.truncatingRemainder(dividingBy:60)+0.12
        nextTick=after(delay) { [weak self] in self?.refresh() }
    }
    func after(_ interval:TimeInterval, _ body:@escaping ()->Void)->Timer {
        let timer=Timer(timeInterval:interval,repeats:false){_ in body()}
        RunLoop.main.add(timer,forMode:.common)
        return timer
    }
    func scheduleSurprise(){
        nextJoke?.invalidate();nextJoke=nil
        guard active && settings.jokes && !settings.quiet else{return}
        let t=ProcessInfo.processInfo.systemUptime
        bag.plan(after:t)
        nextJoke=after(bag.next-t) { [weak self] in self?.surpriseDue() }
    }
    func surpriseDue(){
        if active && !moving && !model.settings.quiet && !model.hovering && model.message==nil && settings.jokes && (isTest || petWindow.occlusionState.contains(.visible)) {
            interact(bag.take())
        }
        scheduleSurprise()
    }
    func interact(_ pose:Pose){
        guard active && !moving else{return}
        let count=Persona.lines[pose]?.count ?? 1
        var i=Int.random(in:0..<count)
        if i==lines[pose] && count>1 {i=(i+1)%count}
        lines[pose]=i
        present(Persona.interactive(pose,variant:i))
    }
    func present(_ msg:Message) {
        guard active else{return}
        if msg.important && model.message?.important==true {
            queue.append(msg);return
        }
        let accept=msg.important || model.message?.important != true || model.message?.cue == .welcome
        pet.play(msg.pose)
        if !model.settings.quiet && !isTest {
            audio.play(msg,options:model.settings)
        }
        guard accept else{return}
        dismiss?.invalidate()
        model.message=msg;layout()
        dismiss=after(msg.length){[weak self] in self?.expireMessage()}
    }
    func expireMessage(){
        dismiss?.invalidate();dismiss=nil
        model.message=nil
        if !queue.isEmpty {present(queue.removeFirst())}
        else {layout()}
    }
    func clearMessages(){
        dismiss?.invalidate();dismiss=nil
        queue.removeAll();model.message=nil;audio.stop();layout()
    }
}
