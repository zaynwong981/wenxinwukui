import AppKit

extension NSColor {
    convenience init(hex: Int, alpha:CGFloat = 1) {
        self.init(srgbRed:CGFloat(hex>>16 & 255)/255,green:CGFloat(hex>>8 & 255)/255,blue:CGFloat(hex & 255)/255,alpha:alpha)
    }
}
typealias Pigment = NSColor
func pigment(_ code:Int,_ alpha:Double=1) -> Pigment {Pigment(hex:code,alpha:alpha)}

final class Stroke {
    let p=CGMutablePath()
    init(_ x:Double,_ y:Double) {p.move(to:CGPoint(x:x,y:y))}
    @discardableResult func l(_ x:Double,_ y:Double)->Self {p.addLine(to:CGPoint(x:x,y:y));return self}
    @discardableResult func c(_ a:Double,_ b:Double,_ d:Double,_ e:Double,_ x:Double,_ y:Double)->Self {
        p.addCurve(to:CGPoint(x:x,y:y),control1:CGPoint(x:a,y:b),control2:CGPoint(x:d,y:e));return self
    }
    @discardableResult func q(_ a:Double,_ b:Double,_ x:Double,_ y:Double)->Self {
        p.addQuadCurve(to:CGPoint(x:x,y:y),control:CGPoint(x:a,y:b));return self
    }
    func z()->CGPath {p.closeSubpath();return p}
}

struct Canvas {
    let ctx:CGContext
    func layer(_ draw:() -> Void) {
        ctx.saveGState();draw();ctx.restoreGState()
    }
    func at(_ x:Double,_ y:Double,_ angle:Double=0,_ sx:Double=1,_ sy:Double=1,_ draw:() -> Void) {
        layer {
            ctx.translateBy(x:x,y:y);ctx.rotate(by:angle);ctx.scaleBy(x:sx,y:sy); draw()
        }
    }
    func pivot(_ x:Double,_ y:Double,_ angle:Double,_ sx:Double=1,_ sy:Double=1,_ draw:() -> Void) {
        at(x,y,angle,sx,sy) {ctx.translateBy(x:-x,y:-y); draw()}
    }
    func alpha(_ a:Double,_ draw:() -> Void) {
        if a<=0.001{return}
        layer {ctx.setAlpha(min(max(a,0),1));draw()}
    }
    func edge(_ p:CGPath,_ line:Pigment, _ width:Double) {
        ctx.addPath(p);ctx.setStrokeColor(line.cgColor);ctx.setLineWidth(width)
        ctx.setLineCap(.round);ctx.setLineJoin(.round);ctx.strokePath()
    }
    func paint(_ p:CGPath, _ fill:Pigment, _ line:Pigment?=nil, _ width:Double=4) {
        ctx.addPath(p);ctx.setFillColor(fill.cgColor);ctx.fillPath()
        if let line {edge(p,line,width)}
    }
    func blend(_ p:CGPath,_ a:Pigment,_ b:Pigment,_ line:Pigment?=nil,_ width:Double=4,_ horizontal:Bool=false) {
        let r=p.boundingBoxOfPath
        layer{
            ctx.addPath(p);ctx.clip()
            guard let grad=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:[a.cgColor,b.cgColor] as CFArray,locations:[0,1]) else{return}
            ctx.drawLinearGradient(grad,start:CGPoint(x:r.minX,y:r.minY),end:CGPoint(x:horizontal ? r.maxX : r.minX,y:horizontal ? r.minY : r.maxY),options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
        }
        if let line {edge(p,line,width)}
    }
    func oval(_ x:Double,_ y:Double,_ rx:Double,_ ry:Double) ->CGPath {
        CGPath(ellipseIn:CGRect(x:x-rx,y:y-ry,width:2*rx,height:2*ry),transform:nil)
    }
    func dot(_ x:Double,_ y:Double,_ rx:Double,_ ry:Double,_ fill:Pigment,_ line:Pigment?=nil,_ width:Double=4) {
        paint(oval(x,y,rx,ry),fill,line,width)
    }
    func rect(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ r:Double)->CGPath {
        CGPath(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerWidth:r,cornerHeight:r,transform:nil)
    }
    func box(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ r:Double,_ fill:Pigment,_ line:Pigment?=nil,_ width:Double=4) {
        paint(rect(x,y,w,h,r),fill,line,width)
    }
    func line(_ x:Double,_ y:Double,_ a:Double,_ b:Double,_ c:Pigment,_ width:Double=3){
        edge(Stroke(x,y).l(a,b).p,c,width)
    }
    func star(_ x:Double,_ y:Double,_ r:Double,_ color:Pigment,_ border:Pigment?=nil,_ angle:Double=0) {
        at(x,y,angle,r,r) {
            let p=Stroke(0,-1.25).q(0.09,-0.14,1,0).q(0.12,0.13,0,1.25).q(-0.11,0.15,-1,0).q(-0.09,-0.15,0,-1.25).z()
            paint(p,color,border,2.2/r)
        }
    }
    func heart(_ x:Double,_ y:Double,_ r:Double,_ angle:Double) {
        at(x,y,angle,r/10,r/10) {
            let p=Stroke(0,9).c(-20,-2,-6,-16,0,-6).c(6,-16,20,-2,0,9).z()
            paint(p,pigment(0xff6d82),.white,21/r)
            line(-6,-3,-4,-5,pigment(0xffcdd7),1.9)
        }
    }
}
func clip(_ x:Double)->Double {min(max(x,0),1)}
func smooth(_ x:Double)->Double {let t=clip(x);return t*t*(3-2*t)}
func ease(_ t:Double,_ a:Double,_ b:Double)->Double {smooth((t-a)/(b-a))}
func pulse(_ t:Double,_ a:Double,_ b:Double,_ c:Double,_ d:Double)->Double{ease(t,a,b)*(1-ease(t,c,d))}
