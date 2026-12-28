import AppKit
import SwiftUI

final class FeatherPanel:NSPanel {
    override var canBecomeKey:Bool {false}
    override var canBecomeMain:Bool {false}
    init(content:NSView,name:String,ignore:Bool=false) {
        super.init(contentRect:content.frame,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        isOpaque=false;hasShadow=false;isReleasedWhenClosed=false;hidesOnDeactivate=false
        backgroundColor = .clear;level = .floating;isFloatingPanel=true
        isMovableByWindowBackground=false;isMovable=false
        collectionBehavior=[.canJoinAllSpaces,.stationary,.ignoresCycle]
        acceptsMouseMovedEvents=true;ignoresMouseEvents=ignore
        animationBehavior = .none;title=name;contentView=content
    }
    func place(_ frame:NSRect) {
        if self.frame != frame {setFrame(frame,display:true)}
    }
    func show(){if !isVisible {orderFrontRegardless()}}
    func hide(){if isVisible {orderOut(nil)}}
    func enableFullscreen(_ enabled:Bool) {
        var behavior:NSWindow.CollectionBehavior=[.canJoinAllSpaces,.stationary,.ignoresCycle]
        if enabled {behavior.insert(.fullScreenAuxiliary)}
        if behavior != collectionBehavior {collectionBehavior=behavior}
    }
}
final class ActiveHostingView<V:View>: NSHostingView<V> {
    override func acceptsFirstMouse(for event:NSEvent?)->Bool {true}
}
func host<V:View>(_ v:V, size:NSSize) -> ActiveHostingView<V> {
    let view=ActiveHostingView(rootView:v)
    view.sizingOptions=[]
    view.frame=NSRect(origin:.zero,size:size)
    return view
}

final class PetView: NSView {
    override var isFlipped:Bool {true}
    override var isOpaque:Bool {false}
    override func acceptsFirstMouse(for event:NSEvent?)->Bool{true}
    var onHover: (Bool)->Void = {_ in}
    var onDwell: ()->Void = {}
    var onTouch: (Pose)->Void = {_ in}
    var onContext: (NSEvent)->Void = {_ in}
    var onMove: (NSPoint,NSPoint,Bool)->Void = {_,_,_ in}
    var onDetails: ()->Void = {}
    var custom:NSImage? {didSet {needsDisplay=true}}
    private var tracking:NSTrackingArea?
    private var gesture=Rub()
    private var pressed=false, dragged=false, petting=false, arranging=false, over=false
    private var cursor=0.0, sway=0.0
    private var action:Pose = .still
    private var downPoint=NSPoint.zero, grab=NSPoint.zero
    private var downTime=0.0
    private var canvas=NSRect.zero
    private var side:Side?
    private var lean=0.0
    private var edgeTimer:Timer?
    private(set) var clickTimer:Timer?, dwellTimer:Timer?
    private var clickCount=0
    private var lastHover:NSPoint?
    var mousePosition:()->NSPoint = {NSEvent.mouseLocation}
    private func stopDwell(){
        dwellTimer?.invalidate();dwellTimer=nil;lastHover=nil
    }
    func cancelPending(){
        clickTimer?.invalidate();clickTimer=nil;stopDwell()
    }
    private func finishTap(){
        let taps=clickCount
        if taps==3 {onTouch(.cry);return}
        let delay=min(NSEvent.doubleClickInterval,taps==1 ? 0.220 : 0.165)
        let timer=Timer(timeInterval:delay,repeats:false){[weak self] _ in
            self?.clickTimer=nil
            self?.onTouch(taps==1 ? .puzzled:.smack)
        }
        clickTimer=timer;RunLoop.main.add(timer,forMode:.common)
    }
    // Check the pet's own rendered alpha once at expiry, including partial edge poses.
    func onBody(_ p:NSPoint)->Bool {
        guard bounds.contains(p) else{return false}
        let rect=NSRect(x:floor(p.x),y:floor(p.y),width:1,height:1)
        guard let bitmap=bitmapImageRepForCachingDisplay(in:rect) else{return false}
        cacheDisplay(in:rect,to:bitmap)
        return (bitmap.colorAt(x:0,y:0)?.alphaComponent ?? 0)>0.12
    }
    private func waitForDwell(_ event:NSEvent){
        guard over && !pressed && !arranging && NSEvent.pressedMouseButtons==0 else{return}
        let at=global(event)
        guard at != lastHover else{return}
        stopDwell();lastHover=at
        let timer=Timer(timeInterval:3,repeats:false){[weak self] _ in
            guard let self else{return}
            self.dwellTimer=nil
            guard self.over,!self.pressed,!self.arranging,let window=self.window,
                  window.isVisible,NSEvent.pressedMouseButtons==0,
                  hypot(self.mousePosition().x-at.x,self.mousePosition().y-at.y)<1,
                  self.onBody(self.convert(window.convertPoint(fromScreen:at),from:nil)) else{return}
            self.onDwell()
        }
        dwellTimer=timer;RunLoop.main.add(timer,forMode:.common)
    }
    private var canvasRect:NSRect {canvas.isEmpty ? bounds:canvas}
    func configure(_ layout:DockLayout,animate:Bool=false) {
        canvas=layout.drawingRect
        let target=layout.side?.sign ?? 0
        if side != layout.side {
            edgeTimer?.invalidate()
            side=layout.side
            if animate && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                let from=lean,started=clock
                let timer=Timer(timeInterval:1/55,repeats:true){[weak self] t in
                    guard let self else{t.invalidate();return}
                    let p=clip((self.clock-started)/0.29)
                    let e=1-pow(1-p,3)*cos(p*5.8)
                    self.lean=from+(target-from)*e
                    if p>=1 {self.lean=target;t.invalidate();self.edgeTimer=nil}
                    self.needsDisplay=true
                }
                edgeTimer=timer;RunLoop.main.add(timer,forMode:.common)
            } else {lean=target}
        }
        needsDisplay=true
    }
    private var began:Double=0
    private var frameTimer:Timer?,blinkTimer:Timer?
    private var motionReduced=false
    private var frozenProgress:Double?
    private var clock:Double {ProcessInfo.processInfo.systemUptime}
    override init(frame:NSRect) {
        super.init(frame:frame)
        setAccessibilityRole(.button);setAccessibilityLabel("凑凑，问薪无愧桌宠")
        setAccessibilityHelp("单击听「Hey?」，双击挨揍，停稳三秒长啸，左右滑动摸头，拖动自由摆放，贴近两侧探头，右键打开菜单。")
        setAccessibilityElement(true)
    }
    required init?(coder:NSCoder){fatalError("init(coder:)")}
    override func accessibilityPerformPress()->Bool {cancelPending();onTouch(.puzzled);return true}
    override func accessibilityPerformShowMenu()->Bool {onDetails();return true}
    override func updateTrackingAreas() {
        if let tracking {removeTrackingArea(tracking)}
        super.updateTrackingAreas()
        let ar=NSTrackingArea(rect:.zero,options:[.mouseEnteredAndExited,.mouseMoved,.activeAlways,.inVisibleRect,.enabledDuringMouseDrag],owner:self,userInfo:nil)
        tracking=ar;addTrackingArea(ar)
    }
    private func point(_ ev:NSEvent)->NSPoint {
        let p=convert(ev.locationInWindow,from:nil)
        return NSPoint(x:p.x/max(1,bounds.width),y:p.y/max(1,bounds.height))
    }
    private func hovering(_ yes:Bool) {
        if over != yes {over=yes;if yes {cursor=0.06;needsDisplay=true};onHover(yes)}
        if !yes {stopDwell();cursor=0;sway=0;gesture.clear();needsDisplay=true}
    }
    override func mouseEntered(with e:NSEvent){hovering(true);waitForDwell(e)}
    override func mouseExited(with e:NSEvent){if !arranging{hovering(false)}}
    override func mouseMoved(with e:NSEvent){if !pressed && !arranging {follow(e);waitForDwell(e)}}
    private func follow(_ e:NSEvent) {
        let p=point(e)
        if (0...1).contains(p.x) && (0...1).contains(p.y){hovering(true)}
        let offset=(p.x-0.5)*2
        cursor=abs(offset)<0.04 ? 0.04 : min(1,max(-1,offset))
        sway=pressed ? cursor:0
        if gesture.sample(x:p.x,y:p.y,time:e.timestamp) {
            petting=true;pressed=false;sway=0;onTouch(.snuggle)
        }
        needsDisplay=true
    }
    private func global(_ e:NSEvent)->NSPoint {
        window?.convertPoint(toScreen:e.locationInWindow) ?? NSEvent.mouseLocation
    }
    private func updateMove(_ e:NSEvent,finished:Bool) {
        let pointer=global(e)
        let center=NSPoint(x:pointer.x-grab.x,y:pointer.y-grab.y)
        onMove(center,pointer,finished)
    }
    override func mouseDown(with e:NSEvent) {
        // A late OS double-click must not turn an already delivered Hey into a hit.
        clickCount=e.clickCount>1 && clickTimer?.isValid==true ? clickCount+1 : 1
        cancelPending()
        if e.modifierFlags.contains(.control) {onContext(e);return}
        downPoint=global(e);downTime=e.timestamp
        if let w=window {
            grab=NSPoint(x:downPoint.x-w.frame.minX-canvasRect.midX,y:downPoint.y-w.frame.midY)
        }
        dragged=false;petting=false;gesture.clear()
        arranging=e.modifierFlags.contains(.option)
        if arranging {pressed=false;hovering(false);return}
        pressed=true;follow(e)
        needsDisplay=true
    }
    override func mouseDragged(with e:NSEvent) {
        guard arranging || pressed || petting else{return}
        if arranging {updateMove(e,finished:false);return}
        let p=global(e),dx=abs(p.x-downPoint.x),dy=abs(p.y-downPoint.y)
        let distance=hypot(dx,dy)
        if distance>4 {dragged=true}
        // Let short horizontal strokes register as petting. A long drag or a vertical
        // pull moves the pet, and Option starts precision dragging immediately.
        if !petting && gesture.turns==0 && (dy>8 || dx>max(24,bounds.width*0.52) ||
            (distance>7 && e.timestamp-downTime>0.34 && dx<bounds.width*0.26)) {
            pressed=false;arranging=true;hovering(false)
            updateMove(e,finished:false);return
        }
        follow(e)
    }
    override func mouseUp(with e:NSEvent){
        if arranging {
            arranging=false;pressed=false;petting=false;dragged=false
            updateMove(e,finished:true);hovering(false);return
        }
        let p=point(e)
        let inside=(0...1).contains(p.x) && (0...1).contains(p.y)
        if pressed && !petting {
            if dragged && gesture.turns==0 {updateMove(e,finished:true);hovering(false)}
            else if !dragged && inside {finishTap()}
        }
        pressed=false;petting=false;dragged=false;sway=0;needsDisplay=true
        if !inside {hovering(false)}
    }
    override func rightMouseDown(with e:NSEvent){cancelPending();onContext(e)}
    override func otherMouseDown(with e:NSEvent){cancelPending();onDetails()}
    func scheduleBlink(){
        blinkTimer?.invalidate()
        motionReduced=NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        guard !motionReduced else{return}
        let t=Timer(timeInterval:Double.random(in:3.8...8.5),repeats:false){[weak self] _ in
            guard let self else{return}
            if self.action == .still && !self.pressed && self.window?.occlusionState.contains(.visible)==true {
                self.play(.blink)
            } else {self.scheduleBlink()}
        }
        t.tolerance=0.45;blinkTimer=t;RunLoop.main.add(t,forMode:.common)
    }
    func play(_ pose:Pose){
        frameTimer?.invalidate();blinkTimer?.invalidate()
        action=pose;began=clock;frozenProgress=nil;motionReduced=NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        needsDisplay=true
        let t=Timer(timeInterval:motionReduced ? 0.18:1/40,repeats:true){[weak self] timer in
            guard let self else{timer.invalidate();return}
            if self.clock-self.began>=self.action.seconds {
                self.action = .still;timer.invalidate();self.frameTimer=nil;self.scheduleBlink()
            }
            self.needsDisplay=true
        }
        frameTimer=t;RunLoop.main.add(t,forMode:.common)
    }
    #if DEBUG
    func freeze(_ pose:Pose,_ t:Double) {
        frameTimer?.invalidate();blinkTimer?.invalidate()
        edgeTimer?.invalidate();lean=side?.sign ?? 0
        action=pose;frozenProgress=t;motionReduced=false;needsDisplay=true
    }
    #endif
    func rest(){
        cancelPending()
        blinkTimer?.invalidate();frameTimer?.invalidate();edgeTimer?.invalidate();lean=side?.sign ?? 0;gesture.clear()
        action = .still;frozenProgress=nil;pressed=false;dragged=false;petting=false;arranging=false
        hovering(false);needsDisplay=true
    }
    func displayCanvas(progress p:Double)->NSRect {
        var rect=canvasRect
        if side==nil && action != .still && action != .blink && action != .puzzled && rect.origin.x != 0 {
            // During wide gestures step inward briefly, then return to the same location.
            let rise=min(0.115,0.16/action.seconds)
            let settle=min(0.18,0.27/action.seconds)
            let weight=motionReduced ? 1.0 : pulse(p,0,rise,1-settle,1)
            rect.origin.x *= 1-weight
        }
        return rect
    }
    override func draw(_ dirtyRect:NSRect) {
        guard let c=NSGraphicsContext.current?.cgContext else{return}
        c.clear(bounds)
        let p=frozenProgress ?? (action.seconds>0 ? clip((clock-began)/action.seconds) : 0)
        let box=displayCanvas(progress:p),margin=box.width*0.014
        c.clip(to:bounds)
        Mascot(g:Canvas(ctx:c)).draw(in:box.insetBy(dx:margin,dy:margin),pose:action,progress:p,look:cursor,
            press:pressed ? 1 : 0,rub:sway,reduce:motionReduced,custom:custom,peek:lean)
    }
}
