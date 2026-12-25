import AppKit
import ImageIO

/// Each facial state is a different hand-directed cel from the reference sheet.
/// Render the immutable cels at a common center and chin height.
final class FaceSheet {
    static let shared=FaceSheet()
    private(set) var frames=[CGImage]()
    init() {
        let location:URL
        if let folder=Bundle.main.resourceURL,Bundle.main.bundleURL.pathExtension=="app" {
            location=folder.appendingPathComponent("Artwork/Faces.png")
        } else {location=URL(fileURLWithPath:"Resources/Artwork/Faces.png")}
        guard let src=CGImageSourceCreateWithURL(location as CFURL,nil),
              let atlas=CGImageSourceCreateImageAtIndex(src,0,nil),atlas.width==1536,atlas.height==1024 else{return}
        let centers=[269,256,242,270,256,244]
        for i in 0...5 {
            let box=CGRect(x:i%3*512+centers[i]-224,y:i/3*512+(i<3 ? 35 : 33),width:448,height:448)
            if let frame=atlas.cropping(to:box) {frames.append(frame)}
        }
    }
    func face(_ i:Int,_ rect:CGRect,_ g:Canvas) {
        guard i<frames.count else{return}
        g.layer{
            g.ctx.interpolationQuality = .high
            g.ctx.translateBy(x:rect.minX,y:rect.maxY)
            g.ctx.scaleBy(x:1,y:-1)
            g.ctx.draw(frames[i],in:CGRect(origin:.zero,size:rect.size))
        }
    }
}

extension Mascot {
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
        var index=0
        if r.blink>0.40 {index=5}
        else {
            switch r.eye {
            case .shut:index=3
            case .money:index=2
            case .dizzy,.shocked,.wide:index=4
            case .happy:index = r.mouth>0.55 ? 2 : 5
            case .sly:index = (abs(r.gaze)>0.03 || r.restFace==1) ? 1 : 0
            }
        }
        g.pivot(cx,cy+34,r.lean) {
            g.layer {
                g.ctx.setShadow(offset:CGSize(width:0,height:-1.3),blur:2.6,color:pigment(0x351f13,0.23).cgColor)
                FaceSheet.shared.face(index,CGRect(x:cx-44,y:cy-44,width:88,height:88),g)
            }
        }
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
