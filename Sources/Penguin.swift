import AppKit

extension Mascot {
    // 挂着工牌的凤头企鹅。头、眼睛和喙随动作变化，无需外部贴图。
    func head(_ r:Rig) {
        let plumage=Stroke(-43,7).c(-44,-26,-23,-38,0,-38)
            .c(25,-38,45,-22,43,8).c(42,32,24,41,0,41)
            .c(-26,41,-42,30,-43,7).z()
        g.blend(plumage,crow,pigment(0x101826),ink,2)
        g.paint(Stroke(-11,-33).q(-16,-38,-21,-41).q(-9,-43,0,-37)
            .q(8,-45,17,-41).l(9,-34).z(),crow)
        let mask=Stroke(0,-6).c(-10,-26,-33,-21,-35,5)
            .c(-38,29,-18,35,0,35).c(19,35,38,26,35,5)
            .c(33,-21,11,-26,0,-6).z()
        g.blend(mask,milk,pigment(0xffeac7))
        for sign in [-1.0,1.0] {
            g.at(16*sign,4,0,sign,1) {
                g.dot(8,10,6,3.5,pigment(0xff826c,0.47+0.45*r.blush))
                if r.blink>0.4 {
                    g.line(-6,0,5,0,ink,3.5)
                } else {
                    switch r.eye {
                    case .shut:g.edge(Stroke(5,-6).l(-5,0).l(5,4).p,ink,3.7)
                    case .happy:g.edge(Stroke(-6,1).q(0,-9,6,1).p,ink,3.6)
                    case .money:g.star(0,0,8,gold,ink)
                    case .dizzy:g.line(-4,-5,4,4,ink,3);g.line(-4,4,4,-5,ink,3)
                    case .sly:
                        g.dot(sign*r.gaze*3,0,4.6,5,ink)
                        g.line(-7,-4,6,r.restFace==1 ? -7:-4,ink,3.6)
                        g.dot(1+sign*r.gaze*3,-1,1.25,1.25,white)
                    default:
                        g.dot(0,-1,6.6,8,ink)
                        g.dot(1,-4,2.4,2.4,white)
                    }
                }
            }
        }
        let open=clip(r.mouth)
        g.blend(Stroke(-10,12).q(0,4,10,12).q(0,25+open*17,-10,12).z(),gold,orange,pigment(0x9b5021),1.5)
        if open>0.28 {g.dot(0,14+open*3,6,open*6,pigment(0x7f3127))}
        else {g.line(-7,13,7,13,pigment(0x9b5021),1.5)}
    }

    // A faceted standing penguin. The flippers rotate at the shoulders,
    // the chest is the visible half of several rings, the feet alternate contact.
    func character(_ r:Rig) {
        let yaw=r.yaw
        let shift=sin(yaw)*10
        for side in [-1.0,1.0] {
            let swing=r.step*side
            let k=side<0 ? r.kick : 0
            if k>0.02 {continue}
            foot(120+side*19+shift*0.55+swing*5,213-11*max(0,swing),side,0.16*swing,1+0.12*swing)
        }
        if yaw>0.22 {flipper(1,r)}
        if yaw < -0.22 {flipper(-1,r)}
        torso(r)
        if yaw<=0.22 {flipper(1,r)}
        if yaw >= -0.22 {flipper(-1,r)}
        if r.kick>0.02 {
            let k=r.kick
            let x=103-62*k,y=204-47*k
            let leg=Stroke(112,207).q(x+15,y+20,x,y+5).l(x+10,y-11).q(98,161,104,163).l(117,181).z()
            g.blend(leg,pigment(0xffebc4),pigment(0x8d8372))
            foot(x,y,-1,0.8*k,1+1.34*k)
        }
        let cx=120+sin(yaw)*12+r.gaze*2
        let cy=57+r.chin+r.hat*0.58
        g.at(cx,cy+33,-0.2*yaw) {
            g.edge(Stroke(-18,-1).l(0,26).l(18,-1).p,pine,3)
            g.box(-11,21,22,16,3,white,ink,1.4)
            g.box(-10,22,20,5,1,teal)
            g.line(-6,32,1,32,pine,2)
        }
        g.pivot(cx,cy+34,r.lean) { g.at(cx,cy) { head(r) } }
    }

    func foot(_ x:Double,_ y:Double,_ side:Double,_ angle:Double,_ scale:Double){
        g.at(x,y,angle,side*scale,scale) {
            let toes=Stroke(-9,-7).l(5,-8).l(13,-1).l(20,8).l(12,7)
                .l(11,11).l(2,8).l(-9,10).l(-12,5).z()
            g.blend(toes,pigment(0xffae52),pigment(0xb84a22),pigment(0x632c22,0.81),1.24)
            g.paint(Stroke(-7,-6).l(3,-6).l(11,6).l(-1,3).z(),pigment(0xf88c35))
            g.paint(Stroke(-7,-5).l(-1,3).l(-10,6).z(),pigment(0xcb541a))
            g.paint(Stroke(4,-5).l(11,0).l(18,7).l(12,5).z(),pigment(0xf4a249))
        }
    }
    func torso(_ r:Rig) {
        struct Ring {
            let y:Double, radius:Double, center:Double
            let high:(Double,Double,Double)
            init(_ y:Double,_ radius:Double,_ center:Double,_ a:Double,_ b:Double,_ c:Double) {
                self.y=y;self.radius=radius;self.center=center;self.high=(a,b,c)
            }
        }
        let twist=r.yaw
        let levels=[
            Ring(64,20,120+twist*12,0.58,0.44,0.31),
            Ring(96,24,120+twist*10,0.97,0.87,0.73),
            Ring(114,30,120+twist*8,1.0,0.93,0.80),
            Ring(147,41,120+twist*5,1.01,0.965,0.86),
            Ring(175,44,120+twist*2,1.02,0.98,0.886),
            Ring(201,37,120,0.934,0.89,0.80),
            Ring(214,29,120,0.72,0.66,0.58)]
        // Orthographic projection of a rotating low-poly torso. Use the front angles to clip the silhouette.
        let n=12
        func vertex(_ row:Int,_ idx:Int)->CGPoint {
            let ring=levels[row],t=Double(idx)/Double(n)*Double.pi-Double.pi/2
            let depth=cos(t),x=ring.center + ring.radius*sin(t)
            let y=ring.y + 3.6*depth + (idx%2==0 || row==0 || row==6 ? 0 : ((row%2==0) ? -2.4 : 2.1))
            return CGPoint(x:x,y:y)
        }
        func color(_ row:Int,_ idx:Int,_ alt:Bool)->NSColor {
            let ux=(Double(idx)+0.5)/Double(n)*Double.pi-Double.pi/2
            let u=levels[row].high,v=levels[row+1].high
            let blend=alt ? 0.68 : 0.32
            let tone=(u.0+(v.0-u.0)*blend,u.1+(v.1-u.1)*blend,u.2+(v.2-u.2)*blend)
            let theta=abs(ux-twist*0.87)
            let sides=[0.88,0.94,1.00,1.17,1.29,1.34]
            if theta>sides[row] {
                let v=0.042+0.032*max(0,cos(ux))+0.058*max(0,-sin(ux))-0.006*Double(row)
                return NSColor(srgbRed:v,green:v+0.012,blue:v+0.032,alpha:1)
            }
            let normal=cos(ux-0.12*twist)
            let diff=Double((idx*13+row*5)%7-3)*0.006+(alt ? 0.006 : -0.006)
            let bright=(0.69+0.32*normal-0.046*sin(ux)+diff)
            return NSColor(srgbRed:clip(tone.0*bright),green:clip(tone.1*bright),blue:clip(tone.2*bright),alpha:1)
        }
        let shell=CGMutablePath()
        shell.move(to:vertex(0,0))
        for i in levels.indices {shell.addLine(to:vertex(i,0))}
        for j in 1...n {shell.addLine(to:vertex(6,j))}
        for i in levels.indices.reversed(){shell.addLine(to:vertex(i,n))}
        shell.closeSubpath()
        g.blend(shell,pigment(0xf7e8bb),pigment(0xb0a691),pigment(0x262638,0.74),1.6)
        g.layer {
            g.ctx.addPath(shell);g.ctx.clip()
            func tri(_ a:CGPoint,_ b:CGPoint,_ c:CGPoint,_ tone:Pigment) {
                let p=Stroke(a.x,a.y).l(b.x,b.y).l(c.x,c.y).z()
                g.paint(p,tone,tone,0.7)
            }
            for i in 0..<(levels.count-1) {
                for j in 0..<n {
                    let a=vertex(i,j),b=vertex(i,j+1),c=vertex(i+1,j),d=vertex(i+1,j+1)
                    tri(a,b,c,color(i,j,false));tri(b,d,c,color(i,j,true))
                }
            }
        }
        g.edge(shell,pigment(0x201e22,0.34),1.3)
    }
    func flipper(_ side:Double,_ r:Rig) {
        let angle=side>0 ? r.right:r.left
        let depth=max(0.60,1-side*r.yaw*0.29)
        let lift=0.04+angle*0.90
        let elbow=6.2*sin(angle*1.3)
        g.at(120+side*25*depth+r.yaw*8,107-side*r.yaw*6,-lift*side,side*depth*0.79,0.97) {
            let arm=Stroke(-3,-5).l(7,-5).l(17,8).l(25+elbow,37).l(31,74)
                .l(25,71).l(10,50).l(-3,20).z()
            g.blend(arm,pigment(0x272731),pigment(0x080b11),pigment(0x131620),1.3)
            g.paint(Stroke(-3,-5).l(7,-5).l(5,14).l(10,49).l(-3,20).z(),pigment(0x10141d))
            g.paint(Stroke(6,-3).l(17,9).l(25+elbow,37).l(12,24).z(),pigment(0x373946))
            g.paint(Stroke(10,49).l(25+elbow,37).l(31,73).z(),pigment(0x0c0e15))
            g.edge(Stroke(9,-3).l(18,10).l(25+elbow,37).p,pigment(0x777d85,0.62),1.3)
        }
    }
}
