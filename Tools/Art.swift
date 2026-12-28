import AppKit
import ImageIO
import UniformTypeIdentifiers
import Foundation
enum Render {
    static func image(_ w:Int,_ h:Int,scale:Double=1,_ draw:(Canvas)->Void) -> CGImage {
        let width=Int(Double(w)*scale),height=Int(Double(h)*scale)
        let space=CGColorSpace(name:CGColorSpace.sRGB)!
        let ctx=CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:0,space:space,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.translateBy(x:0,y:Double(height));ctx.scaleBy(x:scale,y:-scale)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current=NSGraphicsContext(cgContext:ctx,flipped:true)
        draw(Canvas(ctx:ctx))
        NSGraphicsContext.restoreGraphicsState()
        return ctx.makeImage()!
    }
    static func save(_ im:CGImage,_ path:String) {
        let url=URL(fileURLWithPath:path)
        let dest=CGImageDestinationCreateWithURL(url as CFURL,UTType.png.identifier as CFString,1,nil)!
        CGImageDestinationAddImage(dest,im,nil)
        precondition(CGImageDestinationFinalize(dest))
    }
    static func icon(_ size:Int)->CGImage {
        image(512,512,scale:Double(size)/512){ g in
            let plate=g.rect(40,40,432,432,105)
            g.layer {
                g.ctx.setShadow(offset:CGSize(width:0,height:-9),blur:15,color:pigment(0x142438,0.23).cgColor)
                g.paint(plate,pigment(0x06846e))
            }
            g.blend(plate,pigment(0xb0f8dc),pigment(0x2bc2a3),pigment(0x1c937f,0.24),3.8)
            g.layer {
                g.ctx.addPath(plate);g.ctx.clip()
                g.dot(188,20,384,295,pigment(0xf9ffec,0.20))
                g.dot(296,502,350,124,pigment(0x0c7667,0.16))
                g.star(99,127,16,.white)
                g.star(404,112,12,.white)
                Mascot(g:g).draw(in:CGRect(x:35,y:31,width:442,height:442))
            }
            g.edge(g.rect(44,44,424,424,102),pigment(0xffffff,0.36),2.6)
        }
    }
    static let poses:[(Pose,Double)]=[(.puzzled,0.22),(.smack,0.28),(.snuggle,0.63),(.cheer,0.47),(.kick,0.39),(.lift,0.49),(.espresso,0.29),(.jackpot,0.47),(.invert,0.42),(.hide,0.55),(.waddle,0.4),(.howl,0.57),(.laugh,0.43),(.cry,0.58),(.catchFish,0.37),(.alarm,0.49)]
    static func make(){
        let fm=FileManager.default
        let dir=".build/App.iconset"
        try! fm.createDirectory(atPath:dir,withIntermediateDirectories:true)
        for n in [16,32,128,256,512] {
            for scale in [1,2] {
                save(icon(n*scale),dir+"/icon_\(n)x\(n)"+(scale==2 ? "@2x" : "")+".png")
            }
        }
        save(image(1040,1040) { g in
            g.box(0,0,1040,1040,0,pigment(0xecf2f5))
            for (i,action) in poses.enumerated() {
                let x=Double(i%4)*260,y=Double(i/4)*260
                g.box(x+8,y+8,244,244,16,pigment(i%2==0 ? 0xfffdf6:0x627189))
                Mascot(g:g).draw(in:CGRect(x:x+10,y:y+10,width:240,height:240),pose:action.0,progress:action.1)
            }
        },"Preview/表情与动作.png")
        save(image(512,512){g in
            Mascot(g:g).draw(in:CGRect(x:0,y:0,width:512,height:512))
        },"Preview/凑凑.png")
        save(image(940,330){g in
            g.box(0,0,940,330,0,pigment(0x202a37))
            for j in 0..<2 {
                let left=j==0,sign=left ? 1.0 : -1.0
                let x=14.0+464*Double(j)
                let frame=g.rect(x,14,448,302,17)
                g.layer{
                    g.ctx.addPath(frame);g.ctx.clip()
                    g.blend(frame,pigment(0xcce1ea),pigment(0xe8f7ee))
                    let side=left ? x+1:x+448-1
                    Mascot(g:g).draw(in:CGRect(x:side-130,y:36,width:260,height:260),peek:sign)
                }
            }
        },"Preview/左右探头.png")
        // Detect clipped moving limbs using the alpha channel outside the intended square.
        var bad=0
        for pose in Pose.allCases {
            var samples=0, worst=0, peak=0.0, x1=60, y1=60, x2=300, y2=300
            for i in 0...60 {
                let p=Double(i)/60
                let im=image(360,360){g in
                    Mascot(g:g).draw(in:CGRect(x:60,y:60,width:240,height:240),pose:pose,progress:p)
                }
                let data=im.dataProvider!.data!, bytes=CFDataGetBytePtr(data)!
                var overflow=0
                for y in 20..<340 {
                    for x in 20..<340 where x<60 || y<60 || x>=300 || y>=300 {
                        if bytes[y*im.bytesPerRow+4*x+3]>12{overflow+=1;x1=min(x1,x);y1=min(y1,y);x2=max(x2,x);y2=max(y2,y)}
                    }
                }
                if overflow>0 {samples+=1;if overflow>worst{worst=overflow;peak=p}}
            }
            bad+=samples
            print("edges",pose.rawValue,samples,worst,String(format:"%.2f",peak),[60-x1,60-y1,x2-300,y2-300])
        }
        print("Clipped frames:",bad)
    }
    static func sample(){
        let actions:[Pose]=[.still,.puzzled,.cheer,.smack,.snuggle,.laugh,.cry,.howl,.kick,.catchFish,.lift,.espresso,.jackpot,.hide,.invert,.waddle]
        let url=URL(fileURLWithPath:"Preview/桌宠动作.gif")
        let items=actions.map{($0,Int(min(max(1.0,$0.seconds*0.83),2.65)*20))}
        let total=items.reduce(0){$0+$1.1}
        let dst=CGImageDestinationCreateWithURL(url as CFURL,UTType.gif.identifier as CFString,total,nil)!
        CGImageDestinationSetProperties(dst,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
        for (pose,count) in items{
            for i in 0..<count{
                let im=image(320,320){g in
                    g.box(0,0,320,320,0,pigment(0xecf8f1))
                    Mascot(g:g).draw(in:CGRect(x:16,y:16,width:288,height:288),pose:pose,progress:Double(i)/Double(max(1,count-1)))
                }
                CGImageDestinationAddImage(dst,im,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:0.05]] as CFDictionary)
            }
        }
        precondition(CGImageDestinationFinalize(dst))
        print("GIF",total)
    }
}
#if !MOTION_PROOF
@main struct Art {
    static func main(){
        precondition(FaceSheet.shared.frames.count==6, "缺少六格角色图集")
        if CommandLine.arguments.contains("--demo") {Render.sample()}
        else if CommandLine.arguments.contains("--windows") {Render.windows()}
        else {Render.make()}
    }
}

#endif
