import AppKit

/// Articulated desktop character. All joints share a flipped 240-point coordinate system.
struct Mascot {
    let g: Canvas
    let ink=pigment(0x142439), crow=pigment(0x24374e), sky=pigment(0x405572)
    let milk=pigment(0xfffdf6), ice=pigment(0xd7e7ec)
    let mint=pigment(0x72ecc8), teal=pigment(0x12b59a), pine=pigment(0x097c79)
    let peach=pigment(0xff9985), orange=pigment(0xf9952c), gold=pigment(0xffce4d), lemon=pigment(0xffef90)
    let white=pigment(0xffffff), shadow=pigment(0x1b2535,0.15)
    let tau=Double.pi*2

    struct Rig {
        var x=0.0, y=0.0, turn=0.0, sx=1.0, sy=1.0
        var lean=0.0, chin=0.0, left=0.0, right=0.0, step=0.0
        var eye=Eyes.sly, blush=0.0, mouth=0.0, hat=0.0, gaze=0.0, blink=0.0
        var yaw=0.0, kick=0.0, tilt=0.0, cheer=0.0, restFace=0
    }
    enum Eyes {case sly, puzzled, wide, dizzy, happy, shut, money, shocked}

    func rig(_ pose:Pose,_ p:Double,_ look:Double,_ press:Double,_ rub:Double)->Rig {
        var r=Rig()
        let mid=sin(.pi*p), amount=pulse(p,0,0.14,0.72,1), room=pulse(p,0,0.085,0.86,1)
        r.gaze=look;r.yaw=look*0.15
        r.sy -= press*0.095; r.sx += press*0.075; r.chin=press*6
        r.lean=look*0.035+rub*0.125
        switch pose {
        case .still:break
        case .blink: r.blink=sin(p*Double.pi)
        case .puzzled:
            // Hold eye contact, head slightly off axis. Keep both wings at rest.
            let listen=pulse(p,0,0.12,0.81,1)
            r.eye = .puzzled
            r.gaze=0;r.yaw=0
            r.lean=0.058*pulse(p,0.045,0.25,0.77,1)
            r.chin-=1.7*listen
            r.mouth=0.45*listen+0.55*pulse(p,0.01,0.085,0.26,0.43)
        case .wave:
            let wobble=sin(tau*p*4)
            r.right=(1.89+wobble*0.43)*amount
            r.left=0.47*mid;r.chin = -3*mid;r.turn = -0.09*mid
            r.eye = amount>0.3 ? .happy : .sly
            r.mouth=0.85*amount;r.blush=amount
            r.y = -6*abs(wobble)*mid;r.sx-=0.055*room;r.sy-=0.02*room
        case .smack:
            let impact=pulse(p,0,0.055,0.1,0.31)
            let rebound=sin(tau*4.5*p)*exp(-4*p)
            r.sy += -0.215*impact + 0.075*rebound
            r.sx += 0.075*impact-0.15*room;r.sy-=0.115*room
            r.x=sin(tau*7*p)*exp(-4*p)*6
            r.y = -13*sin(.pi*clip((p-0.12)/0.36))
            r.hat = -7*sin(.pi*clip((p-0.08)/0.42))
            r.turn=0.18*rebound+0.085*amount;r.lean -= 0.19*amount
            r.left=0.8*amount;r.right=0.53*amount
            r.eye = p<0.37 ? .shut : (p<0.82 ? .dizzy : .sly)
            r.mouth=amount;r.blush=amount
        case .snuggle:
            let sway=sin(tau*2.3*p)*amount
            r.yaw+=0.34*sway;r.turn += 0.095*sway;r.lean+=sway*0.11
            r.chin += 5*amount;r.sx-=0.060*amount;r.sy-=0.055*amount
            r.blush=amount;r.eye = amount>0.15 ? .happy : .sly;r.mouth=0.28*amount
            r.left = (0.52+0.24*sway)*amount;r.right=(0.52-0.24*sway)*amount
        case .invert:
            r.turn = .pi*(ease(p,0.065,0.25)+ease(p,0.68,0.89))+0.08*sin(tau*4*p)*amount
            r.y = -22*amount + 7*pulse(p,0.23,0.34,0.6,0.7)
            r.sx-=0.22*amount;r.sy-=0.22*amount
            r.left=0.85*amount;r.right=0.85*amount
            r.eye = amount>0.5 ? .wide : .sly;r.mouth=0.4*amount;r.step=sin(tau*7*p)*amount
        case .catchFish:
            let jump=sin(.pi*clip((p-0.2)/0.36))
            r.yaw=0.38*amount;r.turn = -0.13*amount+0.18*jump
            r.sx-=0.075*room;r.sy-=0.096*room;r.y = -21*jump;r.lean-=0.09*amount;r.gaze=0.78*amount
            r.right=(1.05+0.24*sin(tau*4*p))*amount;r.left=0.6*jump
            r.eye=(0.2...0.69).contains(p) ? .wide : .sly
            r.mouth=0.9*jump
        case .lift:
            let lift=pulse(p,0.17,0.42,0.65,0.86)
            r.sx -= 0.46*lift;r.sy -= 0.46*lift;r.y = -67*lift+3*lift*sin(tau*5*p)
            r.turn=0.14*lift*sin(tau*5*p)
            r.eye=lift>0.1 ? .shocked : .sly
            r.left=(0.75+0.45*sin(tau*12*p))*lift;r.right=1.25*lift-r.left*0.45
            r.step=sin(tau*11*p)*lift;r.mouth=0.93*lift
        case .jackpot:
            let bounce=abs(sin(3 * .pi*p))*amount
            r.y = -19*bounce;r.sx -= (0.055+0.045*bounce)*amount
            r.sy -= 0.068*amount
            r.left=(1.64+bounce*0.67)*amount;r.right=r.left
            r.eye=amount>0.28 ? .money : .sly
            r.mouth=amount;r.blush=amount
        case .espresso:
            let sip=pulse(p,0.18,0.33,0.41,0.53),buzz=pulse(p,0.52,0.57,0.81,0.91)
            r.eye = sip>0.3 ? .happy : (buzz>0.06 ? .shocked : .sly)
            r.lean += 0.18*sip;r.x=3.6*sin(tau*23*p)*buzz
            r.sy-=0.072*room;r.y = -8*buzz;r.hat = -8*buzz*abs(sin(tau*11*p))
            r.right=0.28*sip;r.mouth=buzz*0.4;r.blush=sip
        case .waddle:
            r.yaw=0.55*cos(tau*1.5*p)*amount;r.step=sin(tau*8*p)*amount
            r.x=24*sin(tau*1.5*p)*amount;r.y = -9*abs(r.step)
            r.sx-=0.244*amount;r.sy-=0.196*amount
            r.lean=0.065*r.step;r.turn=0.18*cos(tau*1.5*p)*amount
            r.left=0.65*amount+r.step*0.42;r.right=0.65*amount-r.step*0.42
            r.eye=amount>0.15 ? .wide : .sly;r.mouth=amount*0.83
        case .hide:
            let hiding=pulse(p,0.12,0.3,0.6,0.83)
            r.sy-=0.66*hiding;r.sx-=0.39*hiding;r.y=14*hiding;r.eye = .sly
        case .cheer:
            r.cheer=amount;r.eye=amount>0.2 ? .happy : .sly
            let beat=cos(tau*4*p)
            r.turn=0.105*sin(tau*4*p)*amount
            r.y = -8*abs(beat)*amount;r.yaw=0.34*sin(tau*4*p)*amount
            r.left=amount*(2.18+0.33*beat);r.right=amount*(2.18-0.33*beat)
            r.step=beat*amount;r.mouth=amount
            r.sx-=0.09*room;r.sy-=0.09*room
        case .kick:
            let blast=pulse(p,0.18,0.32,0.45,0.65)
            let jump=sin(.pi*clip((p-0.12)/0.6))
            r.kick=blast;r.yaw = -0.46*blast
            r.turn=0.38*blast;r.x = -9*jump
            r.y = -37*jump
            r.sx-=0.28*amount;r.sy-=0.28*amount
            r.eye=blast>0.55 ? .shut : .sly
            r.left=0.85*amount;r.right=1.47*amount
        case .laugh:
            let beat=abs(sin(tau*4.3*p))*amount
            r.yaw=sin(tau*p*2.3)*0.22*amount
            r.sy-=0.072*beat+0.045*room;r.sx+=0.044*beat
            r.turn=0.108*sin(tau*2*p)*amount
            r.lean=0.13*amount;r.chin=5*beat
            r.left=amount*(0.75+0.31*beat);r.right=amount*(0.65+0.32*beat)
            r.y = -5*beat;r.mouth=amount;r.eye=amount>0.15 ? .happy:.sly
        case .cry:
            let sob=abs(sin(tau*6.2*p))*amount
            r.chin=6*sob+1.6*amount
            r.sy-=0.055*sob+0.04*room;r.sx+=0.015*sob
            r.lean=0.06*amount*sin(3*tau*p)
            r.left=amount*(1.25+0.30*sob);r.right=r.left
            r.x=sin(15*tau*p)*1.8*amount
            r.eye=amount>0.14 ? .shut:.sly;r.mouth=amount
        case .howl:
            let cry=pulse(p,0.06,0.25,0.71,0.93)
            r.turn=0.32*cry;r.tilt=cry;r.x=4*cry
            r.lean=0.33*cry;r.sy-=0.055*cry
            r.yaw=0.76*cry;r.right=0.44*cry;r.left=0.77*cry
            r.eye=cry>0.25 ? .shut : .sly;r.mouth=cry
            r.chin = -8*cry + sin(tau*8*p)*cry
        case .alarm:
            r.chin=6*amount;r.sy-=0.12*amount;r.left = -0.16*amount
            r.right = -0.09*amount;r.lean=0.16*amount;r.eye = amount>0.15 ? .dizzy : .sly
            r.mouth=amount*0.75
        }
        return r
    }

    func draw(in rect:CGRect,pose:Pose = .still,progress:Double=0,look:Double=0,press:Double=0,rub:Double=0,reduce:Bool=false,custom:NSImage?=nil,peek:Double=0) {
        let p=clip(progress),d=min(rect.width,rect.height)/240
        var r=rig(pose,p,look,press,rub)
        if reduce {r.turn=0;r.x=0;r.y=0;r.sx=1;r.sy=1;r.lean=0;r.hat=0;r.step=0}
        g.at(rect.midX-120*d,rect.midY-120*d,0,d,d) {
            // A single projection, clipped in the current panel. Pivot at the waist, so
            // the face and one flipper peek out while the feet stay behind the bezel.
            if abs(peek)>0.001 {
                let t=min(1,abs(peek))
                let head=sin(.pi*p)
                let angle=0.575*peek
                r.turn*=1-0.69*t;r.x*=1-0.72*t
                r.lean-=peek*0.105
                r.yaw+=peek*0.13
                if pose == .still || pose == .blink {r.restFace=1}
                if peek>0 {r.right+=0.43*t} else {r.left+=0.43*t}
                g.ctx.translateBy(x:120+peek*(1.5+head*5),y:145)
                g.ctx.rotate(by:angle)
                g.ctx.translateBy(x:-120,y:-145)
            }
            let rad=max(20,56+r.y*0.52)
            if abs(peek)<0.01 {
                g.dot(120,220,rad,8,pigment(0x0b192a,0.12))
                g.dot(120,219,rad*0.76,5,pigment(0x0b192a,0.16))
            }
            if !reduce { propsBehind(pose,p) }
            g.layer {
                g.ctx.translateBy(x:120+r.x,y:217+r.y)
                g.ctx.scaleBy(x:r.sx,y:r.sy)
                g.ctx.translateBy(x:0,y:-95)
                g.ctx.rotate(by:r.turn)
                g.ctx.translateBy(x:-120,y:-122)
                if let custom {
                    let scale=min(214/max(1,custom.size.width),210/max(1,custom.size.height))
                    let w=scale*custom.size.width,h=scale*custom.size.height
                    custom.draw(in:NSRect(x:120-w/2,y:220-h,width:w,height:h),from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:[.interpolation:NSImageInterpolation.high])
                } else { character(r) }
            }
            if !reduce {propsFront(pose,p)}
        }
    }

    func coin(_ x:Double,_ y:Double,_ r:Double,_ angle:Double) {
        g.at(x,y,angle,r/16,r/16) {
            g.dot(0,0,16,16,orange,ink,3.4)
            g.dot(0,-1.7,13.6,12.6,gold)
            g.edge(Stroke(-11,-6).q(-6,-14,5,-12).p,lemon,2.1)
            g.edge(Stroke(-5,-6).l(0,0).l(5,-6).p,ink,2.7)
            g.line(0,0,0,8,ink,2.7);g.line(-4.5,1,4.5,1,ink,2.3);g.line(-4.5,4.5,4.5,4.5,ink,2.3)
        }
    }
    func fish(_ x:Double,_ y:Double,_ angle:Double,_ size:Double) {
        g.at(x,y,angle,size,size) {
            g.paint(Stroke(-16,0).l(-32,-11).q(-28,1,-32,12).z(),mint,ink,3)
            g.blend(g.oval(3,0,23,14),teal,mint,ink,3.2)
            g.edge(Stroke(8,-12).q(1,-1,9,12).p,pine,2.4)
            g.dot(15,-3,3,3,ink)
            g.line(-9,-4,-12,0,white,2.4);g.line(-3,1,-6,5,white,2.4)
        }
    }
    func propsBehind(_ pose:Pose,_ p:Double) {
        if pose == .lift {
            let a=pulse(p,0,0.15,0.77,1)
            let x=120+6*sin(p*4*tau),y=36+3*(1-a)
            g.alpha(a){
                let beam=Stroke(x-29,y).l(x-70,215).q(x,232,x+70,215).l(x+29,y).z()
                g.blend(beam,pigment(0x8effce,0.92),pigment(0xd7ffe9,0.28))
                g.at(x,y,0.045*sin(p*5*tau)){
                    g.dot(0,3,55,13,pine,ink,4)
                    g.dot(0,-6,26,19,pigment(0x8eefff),ink,4)
                    g.dot(-8,-10,8,4,pigment(0xc8fffa))
                    g.box(-53,-7,106,16,8,mint,ink,4)
                    for i in -2...2{g.dot(Double(i)*20,0,3.2,3.2,gold,ink,1.8)}
                }
                for i in 0...3{
                    let y=195-135*((p*2+Double(i)/4).truncatingRemainder(dividingBy:1))
                    g.star(x+Double(i%2==0 ? 57 : -57),y,6,lemon,ink)
                }
            }
        } else if pose == .waddle {
            g.alpha(pulse(p,0,0.2,0.8,1)) {
                for i in 0..<4 {
                    let u=(p*4+Double(i)*0.25).truncatingRemainder(dividingBy:1)
                    let x=69-48*u
                    g.dot(x,211-13*u,9*u,8*u,milk,pigment(0x36516c,0.6),2)
                    g.line(24+17*u,154+Double(i)*11,55+18*u,154+Double(i)*11,milk,3)
                }
            }
        }
    }
    func propsFront(_ pose:Pose,_ p:Double) {
        let a=pulse(p,0.025,0.19,0.78,0.97)
        g.alpha(a){
            switch pose {
            case .smack:
                let u=clip(p/0.38)
                g.at(73-20*u,57-14*u,-0.3,0.75+0.2*u,0.75+0.2*u) {
                    let pow=Stroke(0,-28).l(7,-10).l(25,-22).l(15,-2).l(29,5).l(11,9)
                        .l(15,26).l(0,13).l(-16,24).l(-12,6).l(-28,5).l(-12,-7).l(-19,-22).l(-3,-12).z()
                    g.paint(pow,gold,ink,3.8)
                    g.line(0,-11,0,2,ink,4.6);g.dot(0,9,2.5,2.5,ink)
                }
                for i in 0...2 {
                    let q=tau*(p*1.2+Double(i)/3)
                    g.star(121+82*cos(q),54+19*sin(q),10,lemon,ink,q*0.35)
                }
            case .snuggle:
                for i in 0...4 {
                    let t=(p*1.5+Double(i)*0.2).truncatingRemainder(dividingBy:1)
                    let side=i%2==0 ? -1.0 : 1.0
                    let x=120+side*(82+10*sin(Double(i)+t*tau))
                    g.heart(x,119-90*t,5+11*sin(.pi*t),side*0.23)
                }
            case .jackpot:
                for i in 0...4{
                    let t=(p*1.35+Double(i)*0.198).truncatingRemainder(dividingBy:1)
                    let x=Double(i)*48+25
                    g.at(x,18+193*t,0.24*sin(t*8),0.5+0.5*abs(cos(11*t)),1) {coin(0,0,i%2==0 ? 14 : 10,t*3)}
                }
            case .catchFish:
                let u=clip((p-0.12)/0.52)
                let x=44+143*u
                let y=174-130*sin(.pi*u)+5*sin(24*p)
                fish(x,y,-0.85*cos(.pi*u)+0.17*sin(tau*10*p),1.24)
                for i in 0...2 {let d=Double(i)*9;g.dot(41+d,184-d-18*abs(sin(10*p)),3.6,5,pigment(0x79d5fc),ink,1.5)}
            case .invert:
                let t=sin(tau*3*p)
                g.star(36,141+t*12,10,lemon,ink);g.star(198,111-t*10,11,lemon,ink)
            case .espresso:
                let sip=pulse(p,0.08,0.29,0.4,0.65)
                g.at(180-46*sip,163-62*sip,0.31*sip-0.14,0.77,0.77){
                    g.dot(16,0,12,11,milk,ink,3.8)
                    g.dot(16,0,6,6,crow)
                    g.paint(Stroke(-20,-15).l(17,-15).l(14,9).q(13,16,4,16).l(-8,16).q(-17,16,-18,8).z(),milk,ink,4)
                    g.dot(-1,-15,18,4,pigment(0x825332),ink,3)
                    g.heart(-2,1,7,0)
                    if sip<0.2 {
                        for i in -1...1{
                            let x=Double(i)*10
                            g.edge(Stroke(x,-25).q(x+sin(p*21)*8,-35,x,-43).p,milk,3)
                        }
                    }
                }
            case .waddle:
                g.at(174,168+6*sin(tau*8*p),0.19*sin(tau*8*p)){
                    g.box(-11,-21,22,12,5,orange,ink,3)
                    g.box(-24,-15,48,34,5,orange,ink,3.6)
                    g.box(-24,-14,48,17,4,gold,ink,3)
                    g.box(-5,-2,10,8,2,lemon,ink,2.6)
                }
            case .hide:
                let rise=pulse(p,0.06,0.28,0.64,0.87)
                g.at(120,212-54*rise,0,0.92,0.38+0.6*rise) {
                    g.box(-88,-46,176,100,5,pigment(0xd7975d),ink,4.5)
                    g.box(-92,-50,184,25,4,pigment(0xf5bf79),ink,4.5)
                    g.box(-17,-48,32,43,1,pigment(0xffdc92))
                    g.box(-74,-9,54,40,4,milk,ink,3)
                    fish(-46,11,-0.18,0.66)
                    for x in 0..<3 {g.line(48+Double(x)*8,27,48+Double(x)*8,37,ink,3)}
                    if rise>0.88 {
                        let peek=sin(p*17)>0 ? 1.0 : -1.0
                        for x in [30.0,60] {g.dot(x,-30,11,11,milk,ink,3);g.dot(x+3*peek,-29,5,6,ink)}
                    }
                }
            case .alarm:
                g.at(191,66,-0.25) {
                    g.dot(0,0,29,29,peach,ink,4)
                    g.dot(0,0,22,22,milk,ink,3)
                    g.line(0,0,15*sin(tau*4*p),-15*cos(tau*4*p),ink,3.8)
                    g.line(0,0,12,2,orange,4.1)
                }
            case .laugh:
                for d in [-1.0,1.0] {
                    let pulse=sin(6*tau*p)*3
                    for i in 0..<3{
                        let dy=Double(i)*12
                        g.line(120+d*(50+dy*0.15),56+dy,120+d*(62+pulse+dy*0.30),49+dy*1.43,ink,5)
                        g.line(120+d*(50+dy*0.15),56+dy,120+d*(62+pulse+dy*0.30),49+dy*1.43,lemon,2.6)
                    }
                }
            case .cry:
                for d in [-1.0,1.0] {
                    for i in 0..<3 {
                        let t=(p*6.9+Double(i)/3).truncatingRemainder(dividingBy:1)
                        let x=120+d*(19+67*t), y=84+101*t*t-13*sin(3.14*t)
                        let scale=0.62+0.51*sin(Double.pi*t)
                        g.alpha(1-ease(t,0.8,1)){
                            g.at(x,y,d*(0.38*t-1.0),scale,scale) {
                                let tear=Stroke(0,-9).q(12,4,0,7).q(-12,4,0,-9).z()
                                g.paint(tear,pigment(0x62caff),ink,1.75)
                                g.dot(-1.6,1.7,1.6,2.1,.white)
                            }
                        }
                    }
                }
            case .howl:
                for i in 0..<3 {
                    let v=Double(i)
                    g.line(181+v*7,48+v*8,195+v*9,36+v*9,ink,5)
                    g.line(181+v*7,48+v*8,195+v*9,36+v*9,lemon,2.5)
                }
            case .cheer:
                g.star(36,90+12*sin(24*p),9,lemon,ink);g.star(205,114-17*sin(24*p),11,mint,ink)
            case .kick:
                let b=pulse(p,0.24,0.32,0.45,0.56)
                if b>0.01 {g.star(43,121,17*b,gold,ink);g.star(67,105,8*b,lemon,ink)}
            case .wave:g.star(44,52+9*sin(tau*2*p),11,lemon,ink);g.star(28,78,6,mint,ink)
            default:break
            }
        }
    }
}
