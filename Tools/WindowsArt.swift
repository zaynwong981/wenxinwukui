import AppKit
import ImageIO
import UniformTypeIdentifiers

extension Render {
    // Windows 和 Mac 共用姿态、时间曲线和表情。侧边只导出露在屏幕内的半幅。
    static func windows() {
        let base="Windows/Art/"
        try! FileManager.default.createDirectory(atPath:base,withIntermediateDirectories:true)
        let cell=224,columns=8
        var manifest=[String]()
        for pose in Pose.allCases {
            let n=max(1,Int(ceil(pose.seconds*16))+1)
            let cols=min(n,columns)
            let lines=Persona.lines[pose] ?? []
            manifest.append(([pose.rawValue,String(n),String(pose.seconds),pose.effect]+lines).joined(separator:"\t"))
            for (prefix,side) in [("",0),("L-",1),("R-",-1)] {
                autoreleasepool {
                    let w=side==0 ? cell : cell/2
                    let im=image(w*cols,cell*((n+cols-1)/cols)){g in
                        for k in 0..<n {
                            let x=k%cols*w,y=k/cols*cell
                            let box=CGRect(x:x-(side==1 ? cell/2:0),y:y,width:cell,height:cell)
                            g.layer {
                                g.ctx.clip(to:CGRect(x:x,y:y,width:w,height:cell))
                                Mascot(g:g).draw(in:box,pose:pose,progress:Double(k)/Double(max(1,n-1)),peek:Double(side))
                            }
                        }
                    }
                    save(im,base+prefix+pose.rawValue+".png")
                }
            }
        }
        try! manifest.joined(separator:"\n").write(toFile:base+"poses.tsv",atomically:true,encoding:.utf8)
        // ICO 内嵌不同尺寸的 PNG，任务栏和资源管理器共用同一图标。
        let sizes=[16,32,48,64,128,256]
        var header=Data([0,0,1,0,UInt8(sizes.count),0]),pixels=Data()
        for n in sizes {
            let data=NSMutableData()
            let output=CGImageDestinationCreateWithData(data,UTType.png.identifier as CFString,1,nil)!
            CGImageDestinationAddImage(output,icon(n),nil)
            precondition(CGImageDestinationFinalize(output))
            let size=UInt8(n%256)
            header.append(contentsOf:[size,size,0,0,1,0,32,0])
            for value in [data.length,6+16*sizes.count+pixels.count] {
                withUnsafeBytes(of:UInt32(value).littleEndian){header.append(contentsOf:$0)}
            }
            pixels.append(data as Data)
        }
        try! (header+pixels).write(to:URL(fileURLWithPath:base+"pet.ico"))
        print("已导出 \(manifest.count) 个动作，各含正面、左探头、右探头")
    }
}
