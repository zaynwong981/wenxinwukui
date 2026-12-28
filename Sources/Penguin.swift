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
    // The beak, feet, wings and breast share the same local coordinates as the head.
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
            let leg=Stroke(110,201).c(92,199,x+15,y+21,x,y+5).q(x,y-10,x+10,y-11).c(x+29,y-7,126,166,119,189).q(118,201,110,201).z()
            g.blend(leg,pigment(0xffebc4),pigment(0xe1c8a1,0.06))
            foot(x,y,-1,0.8*k,1+1.34*k)
        }
        let cx=120+sin(yaw)*12+r.gaze*2
        let cy=57+r.chin+r.hat*0.58
        var index=0
        if r.blink>0.40 {index=5}
        else {
            switch r.eye {
            case .puzzled:index=0
            case .shut:index=3
            case .money:index=2
            case .dizzy,.shocked,.wide:index=4
            case .happy:index = r.mouth>0.55 ? 2 : 5
            case .sly:index = (abs(r.gaze)>0.03 || r.restFace==1) ? 1 : 0
            }
        }
        let scale=r.eye == .puzzled ? 1.045 : 1.0
        g.pivot(cx,cy+34,r.lean,scale,scale) {
            g.layer {
                g.ctx.setShadow(offset:CGSize(width:0,height:-1.3),blur:2.6,color:pigment(0x351f13,0.23).cgColor)
                FaceSheet.shared.face(index,CGRect(x:cx-44,y:cy-44,width:88,height:88),g)
            }
            if r.eye == .puzzled && r.mouth>0.01 {
                // Match the open, shallow mouth in the reference. Keep the gaze level.
                g.at(cx+1.5,cy+30.5,0,0.55+0.45*r.mouth,0.42+0.58*r.mouth) {
                    let lip=Stroke(-4.35,-0.7).q(0,-1.2,4.35,-0.7)
                        .c(3.2,3.8,-3.2,3.8,-4.35,-0.7).z()
                    g.blend(lip,pigment(0x854e50),pigment(0xe2a29a),pigment(0x754747,0.8),0.38)
                    g.edge(Stroke(-1.8,1.65).q(0,2.2,1.8,1.65).p,pigment(0xffbaba,0.52),0.6)
                }
            }
        }
    }

    func foot(_ x:Double,_ y:Double,_ side:Double,_ angle:Double,_ scale:Double){
        g.at(x,y,angle,side*scale,scale) {
            let toes=Stroke(-10,-6).c(-1,-12,10,-7,19.5,6.2)
                .q(21,9,12,7.6).q(13.5,12.2,6.2,9.8)
                .q(2.5,8.5,-4.3,10).c(-13,12,-15,3,-10,-6).z()
            g.blend(toes,pigment(0xba5528),pigment(0xffa043),pigment(0x723623,0.87),1.1)
            g.paint(Stroke(-10,-5).q(-9,3,-4,9).q(-14,12,-10,-5).z(),pigment(0x8d381c,0.36))
            g.edge(Stroke(12,7.5).q(9,4,5,2).p,pigment(0xae481f,0.68),1.1)
            g.edge(Stroke(0,8.7).q(0,6,-2,4).p,pigment(0xae481f,0.68),0.95)
            g.edge(Stroke(8,1).q(13,3.1,15.5,5.6).p,pigment(0xffcf7d,0.75),1.4)
        }
    }

    // Sample the meridian of the body at 64 intervals. The dark outer contour and
    // the two edges of the bib are projections of the same rings at different angles.
    private static let rings:[(y:Double,radius:Double,shift:Double,bib:Double)] = (0...64).map { i in
        let t=Double(i)/64
        func cubic(_ a:Double,_ b:Double,_ c:Double,_ d:Double,_ u:Double)->Double {
            let v=1-u
            return v*v*v*a + 3*v*v*u*b + 3*v*u*u*c + u*u*u*d
        }
        let u=t<0.62 ? t/0.62 : (t-0.62)/0.38
        let radius=t<0.62 ? cubic(18,19,44,44,u) : cubic(44,44,39,0,u)
        let y=t<0.62 ? cubic(66,104,133,171,u) : cubic(171,197,217,217,u)
        return (y,radius,12*(1-smooth((y-66)/139)),0.82+0.46*smooth((y-85)/126))
    }

    func torso(_ r:Rig) {
        func contour(_ bib:Bool)->CGPath {
            let path=CGMutablePath()
            func point(_ i:Int,_ side:Double)->CGPoint {
                let ring=Self.rings[i]
                let angle=bib ? min(.pi/2,max(-.pi/2,side*ring.bib+0.78*r.yaw)) : side * .pi/2
                return CGPoint(x:120+r.yaw*ring.shift+ring.radius*sin(angle),y:ring.y)
            }
            path.move(to:point(0,-1))
            for i in 1...64 {path.addLine(to:point(i,-1))}
            for i in (0..<64).reversed(){path.addLine(to:point(i,1))}
            path.closeSubpath()
            return path
        }
        let shell=contour(false),bib=contour(true)
        g.blend(shell,pigment(0x343845),pigment(0x0c1019),pigment(0x171925,0.94),1.45,true)
        g.layer {
            g.ctx.addPath(bib);g.ctx.clip()
            // Continuous lighting avoids seams from painting adjacent triangles at small sizes.
            let palette=[0xfff9e7,0xfff3d7,0xf4e5c4,0xdac9aa,0xb5a18b]
            let colors=palette.map{pigment($0).cgColor}
            if let glow=CGGradient(colorsSpace:CGColorSpace(name:CGColorSpace.sRGB),colors:colors as CFArray,
                                   locations:[0,0.52,0.75,0.91,1]) {
                g.at(115+r.yaw*17,154,0,1,1.61) {
                    g.ctx.drawRadialGradient(glow,startCenter:.zero,startRadius:0,endCenter:.zero,endRadius:45,
                                             options:.drawsAfterEndLocation)
                }
            }
            let neck=120+r.yaw*11
            let shade=Stroke(neck-34,60).l(neck+34,60).l(neck+30,112)
                .q(neck,124,neck-30,112).z()
            g.blend(shade,pigment(0x664235,0.58),pigment(0x9e774e,0))
            g.edge(bib,pigment(0x794f35,0.16),1.6)
        }
        g.edge(shell,pigment(0x171822,0.54),1.1)
    }
    func flipper(_ side:Double,_ r:Rig) {
        let angle=side>0 ? r.right:r.left
        let depth=max(0.60,1-side*r.yaw*0.29)
        let lift=0.04+angle*0.90
        let elbow=6.2*sin(angle*1.3)
        g.at(120+side*25*depth+r.yaw*8,107-side*r.yaw*6,-lift*side,side*depth*0.79,0.97) {
            let arm=Stroke(-3,-3).c(4,-13,17,-2,24+elbow,30)
                .c(28+elbow,45,35,74,30,74)
                .c(20,71,-9,28,-3,-3).z()
            g.blend(arm,pigment(0x303441),pigment(0x0b0f17),pigment(0x141722),1.28)
            let inner=Stroke(-2.5,-2).c(-1,7,1,36,27,70).c(15,59,-7,26,-2.5,-2).z()
            g.paint(inner,pigment(0x080e18,0.34))
            let rim=Stroke(4,-5).c(13,-3,20+elbow,15,24+elbow,33)
                .q(12+elbow,3,4,-5).z()
            g.blend(rim,pigment(0x858695,0.64),pigment(0x667290,0.03))
            g.edge(Stroke(10,-1).q(20+elbow,9,25+elbow,35).p,pigment(0xc6cde4,0.27),0.9)
        }
    }
}
