import AppKit
import Foundation

/// A short offline proof reel from the same rig, expressions, timings and recordings as the app.
@main enum Preview {
    static let fps=30
    struct Part {
        let pose:Pose
        let title:String
        let detail:String
        let frames:Int
        let accent:Int
        init(_ pose:Pose,_ title:String,_ detail:String,_ accent:Int) {
            self.pose=pose;self.title=title;self.detail=detail;self.accent=accent
            frames=Int(((pose == .still ? 2.65:pose.seconds)+0.39)*Double(fps))
        }
    }
    static let parts=[
        Part(.still,"问薪无愧","拖到侧边躲起来，往回拖就出来",0x006c60),
        Part(.puzzled,"Hey?","单击，它愣了一下",0x046d61),
        Part(.smack,"额啊！","双击，它说这算工伤",0x994728),
        Part(.howl,"咕咕嘎嘎！","鼠标在身上停稳 3 秒",0x046d61),
        Part(.laugh,"嘻嘻嘻。","连续摸头两次",0x93466a),
        Part(.cry,"呜哇啊啊！","快速连点三下",0x225a9c)
    ]
    static func text(_ s:String,_ x:Double,_ y:Double,_ size:Double,_ color:Int,_ weight:NSFont.Weight = .semibold,_ centered:Bool=false) {
        let a=NSAttributedString(string:s,attributes:[.font:NSFont.systemFont(ofSize:size,weight:weight),.foregroundColor:pigment(color)])
        a.draw(at:NSPoint(x:x-(centered ? a.size().width*0.5:0),y:y))
    }
    static func render(_ i:Int,_ f:Int,_ levels:[UInt8])->CGImage {
        let part=parts[i],t=Double(f)/Double(fps),end=Double(part.frames)/Double(fps)
        let bg=[0xe0f6ee,0xe0f6ee,0xffebdb,0xe0f6ee,0xfbe6ef,0xe3edff][i]
        let accents=part.accent,ink=0x172536
        return Render.image(960,540) {g in
            g.blend(g.rect(0,0,960,540,0),pigment(0xfafbfa),pigment(bg),nil,0,true)
            let mascot=Mascot(g:g)
            if i==0 {
                let entry=ease(t,0.08,0.66)
                for j in 0...1 {
                    let sign=j==0 ? 1.0 : -1.0
                    let x=(j==0 ? 0.0:960.0)+sign*(2+103*(1-entry))
                    let phase=clip((t-1.23-0.38*Double(j))/0.29)
                    let pose:Pose=phase>0 && phase<1 ? .blink:.still
                    mascot.draw(in:NSRect(x:x-210,y:53,width:420,height:420),pose:pose,progress:phase,peek:entry*sign)
                }
                text("桌面凑企鹅",480,164,22,accents,.semibold,true)
                text(part.title,480,207,65,ink,.bold,true)
                text(part.detail,480,314,23,0x536275,.medium,true)
            } else {
                let elapsed=t-0.12
                let p=clip(elapsed/part.pose.seconds)
                let paint=elapsed>=0 && elapsed<part.pose.seconds ? part.pose:Pose.still
                mascot.draw(in:NSRect(x:493,y:52,width:432,height:432),pose:paint,progress:p)
                let tag=["","发愣","挨揍","仰天长啸","唐笑","唐哭"][i]
                text("问薪无愧",62,48,22,ink,.bold)
                text("0\(i)  /  05",185,50,19,accents,.medium)
                g.box(63,157,tag.count>2 ? 124:82,38,19,pigment(accents,0.105))
                text(tag,tag.count>2 ? 125:104,163,19,accents,.semibold,true)
                text(part.title,58,212,58,ink,.bold)
                text(part.detail,63,302,22,0x425366,.medium)
                let cursor=max(0,f-4)
                for k in 0..<47 {
                    let idx=cursor+k-10
                    let value=levels.indices.contains(idx) ? Double(levels[idx])/255:0
                    let h=4+38*value
                    g.box(64+7*Double(k),381-h/2,3.6,h,1.8,pigment(accents,k<=10 ? 0.86:0.29))
                }
            }
            for k in 0..<parts.count {
                let x=56.0+142.0*Double(k)
                g.box(x,497,134,4,2,pigment(0x132c3b,0.09))
                let progress=i>k ? 1.0:(i==k ? (t/end):0)
                if progress>0.026 {g.box(x,497,progress*134,4,2,pigment(accents,0.8))}
            }
        }
    }
    static func main() throws {
        if CommandLine.arguments.contains("--parts") {
            for p in parts {print(p.pose == .still ? "none":p.pose.effect,p.frames)}
            return
        }
        for (index,p) in parts.enumerated() {
            let u=URL(fileURLWithPath:".build/demo/\(index).bin")
            let samples=[UInt8](try Data(contentsOf:u))
            for f in 0..<p.frames {
                autoreleasepool{
                    let frame=render(index,f,samples)
                    if f==(p.pose == .puzzled ? 13 : p.frames/2) {Render.save(frame,".work/qa/edge/demo-\(index).png")}
                    let data=frame.dataProvider!.data!
                    precondition(CFDataGetLength(data)==960*540*4)
                    FileHandle.standardOutput.write(data as Data)
                }
            }
        }
    }
}
