#if DESK_TEST
import AppKit
import SwiftUI
import AVFoundation

@MainActor final class DesktopChecks:PenguinApp {
    var passed=0
    let root=URL(fileURLWithPath:FileManager.default.currentDirectoryPath,isDirectory:true)
    var instant=Date(timeIntervalSince1970:0)
    override var now:Date {instant}
    override var isTest:Bool {true}
    init() {
        let directory=root.appendingPathComponent(".work/qa/run-"+UUID().uuidString)
        super.init(root:directory,resources:root.appendingPathComponent("Resources"),zone:TimeZone(identifier:"Asia/Shanghai")!)
        setTime(15,23)
    }
    func setTime(_ h:Int,_ m:Int,day:Int=25) {
        instant=clock.calendar.date(from:DateComponents(year:2026,month:12,day:day,hour:h,minute:m))!
    }
    override func applicationDidFinishLaunching(_ notification:Notification) {
        Task { @MainActor in
            do {
                try await checkUI()
                print("PASS · \(passed) desktop assertions · AppKit, screens, interactions, storage, audio and reminders")
                fflush(stdout);NSApp.terminate(nil)
            } catch {
                print("FAILED: \(error)");exit(1)
            }
        }
    }
    func check(_ ok:@autoclosure ()->Bool,_ note:String="",line:Int = #line){
        if !ok(){print("FAIL line \(line) \(note)");exit(1)}
        passed+=1
    }
    func renderView(_ view:NSView)->NSBitmapImageRep {
        view.layoutSubtreeIfNeeded()
        view.displayIfNeeded()
        let bitmap=view.bitmapImageRepForCachingDisplay(in:view.bounds)!
        view.cacheDisplay(in:view.bounds,to:bitmap)
        return bitmap
    }
    func save(_ image:NSBitmapImageRep,_ name:String) throws {
        let png=image.representation(using:.png,properties:[:])!
        try png.write(to:root.appendingPathComponent(name+".png"))
        print(name,image.pixelsWide,image.pixelsHigh,png.count)
    }
    func shot(_ window:NSWindow,_ name:String) throws {
        guard let v=window.contentView else{throw CocoaError(.fileReadUnknown)}
        try save(renderView(v),name)
    }
    func settle(_ ms:UInt64=130) async {
        try? await Task.sleep(nanoseconds:ms*1_000_000)
    }
    func scene(_ name:String,detail:Bool,pose:Pose = .still,progress:Double=0) async throws {
        model.expanded=detail
        layout()
        pet.freeze(pose,progress)
        await settle()
        let peeking=model.settings.place?.side == .right && !detail
        let rect=NSRect(x:0,y:0,width:peeking ? 226:520,height:peeking ? 170:365)
        let visible=windows.filter{$0.isVisible}
        let union=visible.reduce(NSRect.null){$0.union($1.frame)}
        let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:Int(rect.width)*2,pixelsHigh:Int(rect.height)*2,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        bitmap.size=rect.size
        let layers=visible.map{($0.frame,renderView($0.contentView!))}
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:bitmap)!
        let bg=NSGradient(starting:NSColor(srgbRed:0.72,green:0.84,blue:0.91,alpha:1),ending:NSColor(srgbRed:0.91,green:0.96,blue:0.94,alpha:1))!
        bg.draw(in:rect,angle:60)
        for (frame,pic) in layers {
            let bounds=frame.offsetBy(dx:round(peeking ? rect.maxX-union.maxX:rect.midX-union.midX),dy:round(peeking ? rect.minY-union.minY:rect.midY-union.midY))
            _=pic.draw(in:bounds,from:.zero,operation:.sourceOver,fraction:1,respectFlipped:false,hints:nil)
        }
        NSGraphicsContext.restoreGraphicsState()
        try save(bitmap,name)
    }
    func singleTestGesture() async {
        func mouse(_ kind:NSEvent.EventType,_ x:Double,_ ts:Double,_ count:Int=1)->NSEvent {
            let p=NSPoint(x:x*pet.bounds.width,y:pet.bounds.height*0.68)
            return NSEvent.mouseEvent(with:kind,location:p,modifierFlags:[],timestamp:ts,windowNumber:petWindow.windowNumber,context:nil,eventNumber:1,clickCount:count,pressure:0.75)!
        }
        func tap(_ n:Int){
            pet.mouseDown(with:mouse(.leftMouseDown,0.45,10+Double(n)*0.15,n))
            pet.mouseUp(with:mouse(.leftMouseUp,0.45,10.07+Double(n)*0.15,n))
        }
        let original=pet.onTouch
        let start=ProcessInfo.processInfo.systemUptime
        var previous=start,latencies=[Double]()
        pet.onTouch={ pose in
            latencies.append((ProcessInfo.processInfo.systemUptime-previous)*1000)
            original(pose)
        }
        tap(1)
        check(model.message==nil,"wait for double click")
        await settle(300)
        check(model.message?.cue == .hey && model.message?.soundKey=="hey" && model.message?.pose == .puzzled,"single click")
        check(latencies.count==1 && latencies[0]<290)
        clearMessages()
        tap(2)
        pet.clickTimer?.fire()
        check(model.message?.pose == .puzzled,"delivered tap starts a new sequence")
        clearMessages()
        tap(1)
        let single=pet.clickTimer
        previous=ProcessInfo.processInfo.systemUptime
        tap(2)
        check(single?.isValid==false && model.message==nil,"double click cancels Hey")
        await settle(250)
        pet.onTouch=original
        check(latencies.count==3 && latencies[2]<240)
        print("Click to action, ms",Int(latencies[0]),Int(latencies[2]),"system interval",Int(NSEvent.doubleClickInterval*1000))
        check(model.message?.cue == .hit && model.message?.pose == .smack,"double click")
        clearMessages()
        pet.rest()
        let center=pet.displayCanvas(progress:0).midX/pet.bounds.width
        let moved=mouse(.mouseMoved,center,11)
        pet.mousePosition={ [weak self] in self?.petWindow.convertPoint(toScreen:moved.locationInWindow) ?? .zero }
        pet.mouseEntered(with:mouse(.mouseMoved,center-0.05,10.9))
        let first=pet.dwellTimer
        pet.mouseMoved(with:moved)
        check(first?.isValid==false && pet.dwellTimer?.isValid==true,"move resets dwell")
        check(pet.onBody(pet.convert(moved.locationInWindow,from:nil)),"pointer on body")
        check(!pet.onBody(NSPoint(x:1,y:1)),"transparent corner")
        await settle(2750)
        check(model.message==nil,"no early howl")
        await settle(450)
        check(model.message?.cue == .howl && pet.dwellTimer==nil,"3 second dwell")
        clearMessages()
        pet.mouseMoved(with:moved)
        check(pet.dwellTimer==nil,"stationary pointer cannot rearm")
        pet.mouseMoved(with:mouse(.mouseMoved,center+0.04,11.1))
        let waiting=pet.dwellTimer
        pet.mouseExited(with:moved)
        check(waiting?.isValid==false && pet.dwellTimer==nil,"exit cancels dwell")
        pet.mousePosition={NSEvent.mouseLocation}
        pet.rest()
        let seq=[0.28,0.35,0.61,0.72,0.53,0.32,0.34,0.49,0.61]
        for (i,x) in seq.enumerated(){pet.mouseMoved(with:mouse(.mouseMoved,x,12+Double(i)*0.044))}
        check(model.message?.cue == .pet && model.message?.pose == .snuggle,"hover rub")
        clearMessages()
        pet.mouseDown(with:mouse(.leftMouseDown,0.28,16))
        for (i,x) in seq.enumerated(){pet.mouseDragged(with:mouse(.leftMouseDragged,x,16.05+Double(i)*0.04))}
        pet.mouseUp(with:mouse(.leftMouseUp,0.61,16.5))
        check(model.message?.cue == .laugh && model.message?.pose == .laugh,"two rubs, no extra click")
        clearMessages()
        tap(1);tap(2)
        let double=pet.clickTimer
        tap(3)
        check(double?.isValid==false && pet.clickTimer==nil && pet.dwellTimer==nil)
        check(model.message?.cue == .cry && model.message?.pose == .cry,"triple tap")
        clearMessages()
        pet.rest()
    }
    func checkGeometry() {
        for screen in [NSRect(x:0,y:0,width:1280,height:720),NSRect(x:-1366,y:25,width:1366,height:690),NSRect(x:1280,y:-920,width:1920,height:1056),NSRect(x:-30,y:-100,width:640,height:420)] {
            for c in Corner.allCases {
                for size in stride(from:80.0,through:220,by:2) {
                    for barSize in [DockLayout.pillSize,CompactNotice.maximum,NSSize(width:86,height:28)] {
                        let layout=DockLayout(screen:screen,corner:c,size:size,barSize:barSize)
                        for r in [layout.pet,layout.pill,layout.card] {check(screen.contains(r),"offscreen")}
                        check(layout.pill.size==barSize && layout.pet.intersection(layout.pill).height<=2)
                        check(!layout.pet.intersects(layout.card) && !layout.pill.intersects(layout.card))
                        check(layout.pill.height<=46 && layout.pill.width<=172)
                        check(DockLayout.nearest(NSPoint(x:layout.pet.midX,y:layout.pet.midY),in:screen)==c)
                    }
                }
            }
        }
    }
    func checkFreePositions(){
        for screen in [NSRect(x:0,y:32,width:1280,height:690),NSRect(x:-1920,y:-140,width:1920,height:1040),NSRect(x:1600,y:356,width:1024,height:620),NSRect(x:0,y:26,width:896,height:490)] {
            for d:Double in [80,102,132,174,220] {
                for x in [0,0.01,0.10,0.20,0.29,0.39,0.49,0.5,0.53,0.67,0.8,0.94,0.99,1.0] {
                    for y in [0,0.05,0.12,0.26,0.37,0.5,0.57,0.7,0.9,0.96,1.0] {
                        let p=NSPoint(x:screen.minX+x*screen.width,y:screen.minY+y*screen.height)
                        for snap in [true,false] {
                            let pos=DockLayout.drop(at:p,pointer:p,in:screen,size:d,autoEdge:snap)
                            if !snap {check(pos.side==nil)}
                            if snap && x==0 {check(pos.side == .left)}
                            if snap && x==1 {check(pos.side == .right)}
                            let view=DockLayout(screen:screen,corner:DockLayout.nearest(p,in:screen),size:d,barSize:CompactNotice.maximum,place:pos)
                            check([view.pet,view.pill,view.card].allSatisfy{screen.contains($0)})
                            check(!view.card.intersects(view.pet) && !view.card.intersects(view.pill),"detail collides \(screen) \(pos) \(d)")
                            check(view.pill.intersection(view.pet).height<=2,"overlap at \(screen) \(pos) \(d)")
                            if let side=pos.side {
                                check(side == .left ? view.pet.minX==screen.minX : view.pet.maxX==screen.maxX)
                                check((0.49...0.52).contains(view.pet.width/d))
                            } else {
                                check(view.pet.width==d)
                            }
                        }
                    }
                }
                for corner in Corner.allCases {
                    let near=DockLayout(screen:screen,corner:corner,size:d)
                    let far=DockLayout(screen:screen,corner:corner,size:d,cornerGap:44)
                    check(abs((near.pet.minX+near.drawingRect.midX)-(far.pet.minX+far.drawingRect.midX))==44)
                    check(abs(near.pet.minY-far.pet.minY)==44)
                }
            }
        }
    }
    func checkEdges() async throws {
        guard let screen=targetScreen(settings) else{throw CocoaError(.fileReadUnknown)}
        let area=screen.deskArea
        let center=CGPoint(x:area.midX-110,y:area.midY+42)
        move(to:center,finished:true)
        check(abs(petWindow.frame.midX-center.x)<1 && abs(petWindow.frame.midY-center.y)<1)
        check(settings.place != nil && settings.place?.side==nil && store.load().settings.place==settings.place)
        let original=petWindow.frame
        // Real AppKit input handlers, sending events only to this test instance.
        func event(_ type:NSEvent.EventType,_ point:NSPoint,_ t:Double,option:Bool=false)->NSEvent{
            NSEvent.mouseEvent(with:type,location:petWindow.convertPoint(fromScreen:point),modifierFlags:option ? [.option]:[],
                timestamp:t,windowNumber:petWindow.windowNumber,context:nil,eventNumber:1,clickCount:1,pressure:0.65)!
        }
        let from=CGPoint(x:original.midX+9,y:original.midY+17)
        let to=CGPoint(x:from.x+120,y:from.y-77)
        pet.mouseDown(with:event(.leftMouseDown,from,35))
        pet.mouseDragged(with:event(.leftMouseDragged,to,35.1))
        check(moving && !pill.isVisible)
        pet.mouseUp(with:event(.leftMouseUp,to,35.3))
        check(!moving && model.message==nil && abs(petWindow.frame.midX-original.midX-120)<1 && abs(petWindow.frame.midY-original.midY+77)<1)
        let tiny=CGPoint(x:to.x+2,y:to.y+3)
        pet.mouseDown(with:event(.leftMouseDown,to,38,option:true))
        pet.mouseDragged(with:event(.leftMouseDragged,tiny,38.1,option:true))
        pet.mouseUp(with:event(.leftMouseUp,tiny,38.2,option:true))
        check(abs(petWindow.frame.midX-original.midX-122)<1 && abs(petWindow.frame.midY-original.midY+74)<1)
        pet.rest();clearMessages()
        for side in Side.allCases {
            let at=CGPoint(x:side == .left ? area.minX+2:area.maxX-2,y:area.midY+42)
            move(to:at,finished:false);move(to:at,finished:true)
            check(settings.place?.side==side && store.load().settings.place==settings.place)
            check(petWindow.frame.width<settings.size*0.53 && petWindow.frame.width>=settings.size*0.49)
            check(area.contains(petWindow.frame) && !pill.isVisible && model.message==nil)
            pet.freeze(.still,0);await settle()
            try shot(petWindow,side == .left ? ".work/qa/edge/left":".work/qa/edge/right")
            pet.onHover(true)
            check(pill.isVisible && pill.frame.size == DockLayout.pillSize && area.contains(pill.frame))
            perform(.showDetail);check(area.contains(card.frame) && !pill.frame.intersects(card.frame))
            perform(.closeDetail);pet.onHover(false)
            check(pill.isVisible && model.message==nil)
            model.pillHover(true);check(pill.isVisible)
            model.pillHover(false);barDelay?.fire()
            check(!pill.isVisible)
            var mid=at;mid.y+=110
            move(to:mid,finished:true)
            check(settings.place?.side==side && abs(petWindow.frame.midY-mid.y)<1)
            move(to:center,finished:true)
            check(settings.place?.side==nil && pill.isVisible)
        }
        let corner=NSMenuItem()
        corner.tag=Corner.topLeft.rawValue;setCorner(corner)
        check(settings.place==nil && petWindow.frame.minX==area.minX && petWindow.frame.maxY==area.maxY)
        pet.freeze(.still,0)
        let resting=pet.displayCanvas(progress:0)
        for pose in Pose.allCases where pose != .blink && pose != .still {
            if pose == .puzzled {
                for t in [0.0,0.1,0.4,0.7,1.0] {
                    pet.freeze(pose,t)
                    check(pet.displayCanvas(progress:t)==resting,"Hey stays put at the edge")
                }
                continue
            }
            pet.freeze(pose,0.4)
            check(pet.displayCanvas(progress:0.4).minX==0,"room for wide actions in a corner")
            check(pet.displayCanvas(progress:1).minX<0,"restore anchor")
        }
        pet.rest()
        corner.tag=5;setCorner(corner)
        check(model.settings.place?.side == .right)
        corner.tag=6;setCorner(corner)
        check(model.settings.place?.side==nil && pill.isVisible)
        let saved=settings
        openPreferences()
        if let form=draft {
            form.page=1;form.settings.peek(.left)
            await settle()
            check(model.settings.place?.side == .left && settings==saved,"first preview \(String(describing:model.settings.place?.side)), prior \(settings==saved)")
            form.close();check(settings==saved && model.settings==saved && store.load().settings==saved)
        } else {check(false)}
    }
    func checkCompact() async throws {
        let original=file, instantBefore=instant
        defer {file=original;instant=instantBefore;persist();clearMessages();applyStyle();refresh()}
        file.settings.size=102
        file.settings.peek(.right)
        file.settings.place = .peek(.right,y:0)
        setTime(13,8)
        model.expanded=false
        clearMessages();applyStyle();refresh();pet.onHover(true)
        let normalFrame=petWindow.frame
        check(model.report.remaining==292)
        check(pill.isVisible && !card.isVisible && windows.count==3)
        check(pill.frame.size==NSSize(width:138,height:28))
        try await scene("Preview/紧凑悬浮",detail:false)
        try shot(pill,".work/qa/compact/hover")
        let summary=MiniReading(model.report,settings,hover:true)
        check(summary.rate=="¥120.00/时" && summary.time=="剩292分")
        let stored=file
        openPreferences()
        guard let form=draft else{throw CocoaError(.fileReadUnknown)}
        form.page=1;form.settings.minuteDisplay=true;form.settings.countdownStyle = .seconds
        await settle()
        check(model.settings.pillRate=="¥2.00/分" && model.settings.countdown == .seconds)
        form.close();await settle()
        check(settings==stored.settings && model.settings.countdown == .minutes)
        file.settings.countdownStyle = .clock
        applyStyle();refresh();pet.onHover(true)
        check(secondTick?.isValid==true)
        let log=file.log
        instant=instant.addingTimeInterval(17);syncSeconds()
        check(model.second==17 && file.log==log)
        check(MiniReading(model.report,settings,hover:true,second:model.second).time=="剩04:51:43")
        try await scene("Preview/时分秒",detail:false)
        for style in CountdownStyle.allCases {
            file.settings.countdownStyle=style
            applyStyle();await settle()
            try shot(pill,".work/qa/compact/"+style.rawValue)
        }
        instant=instant.addingTimeInterval(43);refresh()
        check(MiniReading(model.report,settings,hover:true,second:model.second).time=="剩04:51:00")
        file=stored;setTime(13,8);applyStyle();refresh()
        check(secondTick==nil)
        check(MiniReading(model.report,settings,hover:false).rate==nil)
        var privateSettings=settings;privateSettings.privacy=true
        check(MiniReading(model.report,privateSettings,hover:true).rate==nil)
        privateSettings.privacy=false;privateSettings.quiet=true
        check(MiniReading(model.report,privateSettings,hover:true).rate==nil)
        for p in Persona.lines.keys {
            for i in Persona.lines[p]!.indices {
                let msg=Persona.interactive(p,variant:i)
                let n=CompactNotice(msg)
                check(n.first+n.second==msg.line)
                check(n.size.width<=172 && n.size.height<=46)
                check(max(CompactNotice.width(n.first),CompactNotice.width(n.second))<=n.size.width-18,"interaction too wide \(msg.line)")
            }
        }
        let messages=[Persona.interactive(.smack,variant:1),Persona.interactive(.laugh,variant:1),
                      Persona.reminder(.hour,model.report,settings,variant:2),Persona.greeting()]
        for (i,msg) in messages.enumerated() {
            present(msg)
            try await scene(".work/qa/compact/notice-\(i)",detail:false,pose:msg.pose,progress:0.32)
            check(pill.isVisible && petWindow.frame==normalFrame && !card.isVisible)
            check(pill.frame.size==CompactNotice(msg).size)
            try shot(pill,".work/qa/compact/pill-\(i)")
            expireMessage()
            check(pill.isVisible && pill.frame.size==DockLayout.pillSize)
        }
        pet.onHover(false);barDelay?.fire()
        check(!pill.isVisible)
        present(messages[2])
        check(pill.isVisible && !model.hovering && !card.isVisible)
        expireMessage()
        check(!pill.isVisible && petWindow.frame==normalFrame)
    }
    func checkAudio() throws {
        check(FaceSheet.shared.frames.count==6,"六种表情")
        let renderer=Mascot(g:Canvas(ctx:CGContext(data:nil,width:8,height:8,bitsPerComponent:8,bytesPerRow:32,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!))
        for i in 0...60 {
            let r=renderer.rig(.puzzled,Double(i)/60,0.9,0,0)
            check(r.eye == .puzzled && r.left==0 && r.right==0 && r.gaze==0 && r.turn==0,"no wave or smile")
        }
        check(renderer.rig(.puzzled,0.2,0,0,0).mouth>0.9)
        check(renderer.rig(.wave,0.4,0,0,0).right>1)
        check(Set(Pose.allCases.map(\.effect)).count==8,"内置音效数量")
        for pose in Pose.allCases {
            let url=audio.voiceDir.appendingPathComponent(pose.effect+".wav")
            check(audio.usable(url),"audio \(pose)")
        }
        for cue in Cue.allCases {
            let sample=Persona.sample(cue)
            check(audio.play(sample,options:settings,silentTest:true))
            let u=audio.bundled(sample)
            check(audio.hasSpeech(for:cue))
            try audio.add(u,for:cue)
            check(audio.clips[cue]?.count==1)
            check(audio.play(sample,options:settings,silentTest:true))
            check(LocalAudio.category(for:URL(fileURLWithPath:cue.name+"-1.wav"))==cue)
            let clip=audio.clips[cue]!.first!
            check(clip.lastPathComponent.hasPrefix(cue.rawValue+"-"))
            check(permissions(clip)==0o600)
        }
        check(audio.count==13)
        check(!audio.usable(store.dataURL))
        var muted=settings;muted.sound=false
        check(!audio.play(Persona.greeting(),options:muted,silentTest:true))
        muted.sound=true;muted.quiet=true
        check(!audio.play(Persona.greeting(),options:muted,silentTest:true))
        check(audio.play(Persona.greeting(),options:muted,preview:true,silentTest:true))
        check(!LocalAudio(store,resources:store.root).play(Persona.sample(.hour),options:Options(speech:false),silentTest:true))
    }
    func permissions(_ url:URL)->Int {
        let attr=try? FileManager.default.attributesOfItem(atPath:url.path)
        return (attr?[.posixPermissions] as? NSNumber)?.intValue ?? -1
    }
    func checkUI() async throws {
        windows.forEach{$0.alphaValue=0}
        setupDesktop()
        await settle(250)
        checkGeometry();checkFreePositions()
        check(model.message?.cue == .welcome && model.expanded && settings.salaryCents==nil)
        check(store.load().log.welcomed)
        check(permissions(store.root)==0o700 && permissions(store.dataURL)==0o600,"file modes")
        check(permissions(store.inbox)==0o700)
        check(model.report.phase == .working && model.report.paid==323 && model.report.remaining==157)
        check(petWindow.isVisible && card.isVisible && pill.isVisible && windows.count==3)
        check(windows.allSatisfy{!$0.canBecomeKey && !$0.isOpaque})
        check(!pill.ignoresMouseEvents && pill.frame.size==CompactNotice(Persona.greeting()).size)
        try await scene(".work/qa/first",detail:true,pose:.wave,progress:0.32)
        expireMessage()
        perform(.closeDetail);check(!card.isVisible && model.message==nil)
        perform(.showDetail);check(card.isVisible)
        perform(.chooseSettings)
        await settle(350)
        guard let form=draft,let prefs=preferences else {throw CocoaError(.fileReadUnknown)}
        check(form.salary.isEmpty && form.validation==nil)
        prefs.appearance=NSAppearance(named:.aqua)
        await settle()
        try shot(prefs,"Preview/计薪设置")
        form.salary="20,880.00";form.divisor="0"
        check(form.validation != nil)
        form.divisor="21.75";check(form.result.minute==2 && form.result.hourly==120)
        form.showSalary=true
        await settle()
        try shot(prefs,".work/qa/entered")
        for (index,name) in [(1,"桌宠设置"),(2,"声音设置"),(3,"提醒设置")] {
            form.page=index;await settle(260);try shot(prefs,"Preview/"+name)
            check(!form.showSalary)
        }
        prefs.appearance=NSAppearance(named:.darkAqua)
        form.page=0;await settle(260);try shot(prefs,".work/qa/dark")
        form.settings.size=190;form.settings.corner = .topLeft
        await settle()
        check(petWindow.frame.height==190 && model.settings.corner == .topLeft)
        form.close();await settle()
        check(preferences==nil && draft==nil && petWindow.frame.height==132 && settings.salaryCents==nil,"cancel")
        openPreferences()
        guard let payForm=draft else{throw CocoaError(.fileReadUnknown)}
        payForm.salary="20880"
        payForm.commit(payForm.result)
        check(settings.salaryCents==2088000 && model.report.earned==646 && preferences==nil && store.load()==file,"save")
        clearMessages()
        try await scene(".work/qa/compact",detail:false)
        pet.onHover(true)
        check(model.hovering && pill.isVisible && windows.filter{$0.isVisible}.count==2)
        try await scene("Preview/悬浮与计薪",detail:true)
        try shot(pill,".work/qa/pill")
        check(pill.frame.size==DockLayout.pillSize)
        try shot(card,".work/qa/card")
        try shot(petWindow,".work/qa/pet")
        pet.onHover(false)
        check(model.message==nil)
        await singleTestGesture()
        check(!model.hovering)
        perform(.hideMoney)
        check(settings.privacy && model.settings.mask)
        pet.onHover(true)
        try await scene(".work/qa/masked",detail:true)
        pet.onHover(false);perform(.hideMoney)
        perform(.toggleQuiet)
        check(model.settings.quiet && nextJoke==nil && model.message==nil)
        perform(.toggleQuiet)
        check(!model.settings.quiet && nextJoke?.isValid==true)
        let interval=nextJoke!.fireDate.timeIntervalSinceNow
        check((899...1201).contains(interval))
        nextJoke?.fire()
        check(Pose.antics.contains(model.message?.pose ?? .still) && nextJoke?.isValid==true)
        clearMessages()
        perform(.special)
        check(!model.report.work && model.report.paid==0)
        perform(.special)
        check(model.report.work && file.log.specialDays.isEmpty)
        perform(.overtime)
        check(model.report.armed && model.report.phase == .working)
        setTime(16,0);refresh()
        check(model.message?.cue == .hour && model.message?.line.contains("720.00")==true,"hourly")
        expireMessage();refresh();check(model.message==nil)
        setTime(18,0);refresh()
        check(model.message?.cue == .home && model.report.earned==960)
        try await scene(".work/qa/home",detail:true,pose:.waddle,progress:0.45)
        expireMessage()
        setTime(19,0);refresh()
        check(model.message?.cue == .overtime && model.message?.line.contains("13.33")==true)
        check(Formats.money(model.report.actual!)=="¥106.67")
        try await scene("Preview/加班提醒",detail:true,pose:.alarm,progress:0.32)
        perform(.hideMoney)
        check(model.message==nil && queue.isEmpty)
        perform(.hideMoney)
        perform(.overtime)
        check(model.report.finished && model.report.extra==60)
        setTime(19,20);refresh();check(model.report.extra==60 && model.message==nil)
        perform(.overtime);setTime(19,33);refresh();check(model.report.extra==73)
        perform(.overtime);perform(.reveal)
        check(windows.allSatisfy{!$0.isVisible} && nextJoke==nil)
        perform(.reveal)
        check(!hidden && petWindow.isVisible && !model.expanded && nextJoke?.isValid==true)
        power(Notification(name:NSWorkspace.willSleepNotification))
        check(windows.allSatisfy{!$0.isVisible} && nextTick?.isValid != true)
        power(Notification(name:NSWorkspace.didWakeNotification))
        check(petWindow.isVisible && nextTick?.isValid==true)
        if let screen=targetScreen(settings) {
            let f=screen.visibleFrame
            for corner in Corner.allCases {
                let p=NSPoint(x:corner.left ? f.minX+90:f.maxX-90,y:corner.top ? f.maxY-80:f.minY+80)
                move(to:p,finished:false);check(moving && !pill.isVisible)
                move(to:p,finished:true);check(file.settings.corner==corner && pill.isVisible && !moving)
                check(store.load().settings.corner==corner)
            }
        } else {check(false,"screen unavailable")}
        let c=NSMenu();menuNeedsUpdate(c)
        check(c.items.contains(where:{$0.title=="设置…"}) && c.items.contains(where:{$0.title=="退出问薪无愧"}))
        check(c.items.first(where:{$0.title=="屏幕位置"})?.submenu?.items.filter{!$0.isSeparatorItem}.count==6)
        check(c.items.first(where:{$0.title=="来个绝活"})?.submenu?.items.filter{!$0.isSeparatorItem}.count==8)
        try await checkEdges()
        try await checkCompact()
        let source=root.appendingPathComponent("Preview/凑凑.png")
        _=try store.chooseImage(source,save:false)
        check(store.getImage()==nil)
        _=try store.chooseImage(source);check(store.getImage() != nil && permissions(store.portrait)==0o600)
        try checkAudio()
        check(store.load()==file)
        let before=store.load().log
        var replay=store.load()
        check(Reminders.collect(at:now,previous:nil,clock:clock,file:&replay).isEmpty && replay.log==before)
    }
}
#endif
