import Foundation
import AppKit
import AVFoundation
import ImageIO

final class LocalStore {
    let root:URL
    let dataURL:URL
    let inbox:URL
    let portrait:URL
    private let fm=FileManager.default
    var errorText:String?
    var recovered=false
    init(root:URL?=nil) {
        self.root=root ?? FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("问薪无愧",isDirectory:true)
        self.dataURL=self.root.appendingPathComponent("偏好设置.json")
        self.inbox=self.root.appendingPathComponent("语音包",isDirectory:true)
        self.portrait=self.root.appendingPathComponent("自选形象.png")
        do {
            for dir in [self.root,inbox] {
                try fm.createDirectory(at:dir,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
                try fm.setAttributes([.posixPermissions:0o700],ofItemAtPath:dir.path)
            }
        } catch {
            errorText="本机设置目录不可写，退出前请检查目录权限。"
        }
    }
    func load()->StateFile {
        guard fm.fileExists(atPath:dataURL.path) else {return StateFile()}
        do {
            let file=try JSONDecoder().decode(StateFile.self,from:Data(contentsOf:dataURL))
            guard file.settings.error==nil else{throw CocoaError(.fileReadCorruptFile)}
            return file
        } catch {
            let copied=root.appendingPathComponent("偏好设置-待检查-"+UUID().uuidString.prefix(8)+".json")
            do {
                try fm.copyItem(at:dataURL,to:copied)
                recovered=true
            } catch {
                errorText="配置读取失败，已保护原文件。请检查本机设置目录。"
            }
            return StateFile()
        }
    }
    private func write(_ data:Data,_ target:URL)throws {
        try data.write(to:target,options:.atomic)
        try fm.setAttributes([.posixPermissions:0o600],ofItemAtPath:target.path)
    }
    @discardableResult func save(_ file:StateFile) ->Bool {
        guard errorText==nil, file.settings.error==nil else{return false}
        do {
            let enc=JSONEncoder();enc.outputFormatting=[.sortedKeys,.prettyPrinted]
            try write(enc.encode(file),dataURL)
            return true
        } catch {return false}
    }
    func chooseImage(_ url:URL,save:Bool=true) throws -> NSImage {
        guard let src=CGImageSourceCreateWithURL(url as CFURL,nil),
              let im=CGImageSourceCreateThumbnailAtIndex(src,0,[kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceCreateThumbnailWithTransform:true,kCGImageSourceThumbnailMaxPixelSize:720] as CFDictionary) else {throw CocoaError(.fileReadCorruptFile)}
        let bitmap=NSBitmapImageRep(cgImage:im)
        guard let bytes=bitmap.representation(using:.png,properties:[:]) else{throw CocoaError(.fileWriteUnknown)}
        if save {try write(bytes,portrait)}
        return NSImage(cgImage:im,size:NSSize(width:im.width,height:im.height))
    }
    func getImage()->NSImage? {NSImage(contentsOf:portrait)}
}

final class LocalAudio {
    let store:LocalStore
    let voiceDir:URL
    private let fm=FileManager.default
    private var player:AVAudioPlayer?
    private var lastPlayed:TimeInterval = -.infinity
    private var lastCue:Cue?
    private let allowed=["wav","mp3","m4a","caf","aiff","aif"]
    private(set) var clips:[Cue:[URL]] = [:]
    private var last:[Cue:URL]=[:]
    var count:Int {clips.values.reduce(0){$0+$1.count}}
    init(_ store:LocalStore, resources:URL?=nil) {
        self.store=store
        let base=resources ?? Bundle.main.resourceURL ?? URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
        self.voiceDir=base.appendingPathComponent("Voice")
        scan()
    }
    static func category(for file:URL)->Cue? {
        let raw=file.deletingPathExtension().lastPathComponent.lowercased()
        let prefix=raw.components(separatedBy:CharacterSet(charactersIn:"-_. 0123456789")).first ?? ""
        return Cue.allCases.first{$0.rawValue==prefix || $0.name.lowercased()==prefix}
    }
    func usable(_ url:URL)->Bool {
        guard allowed.contains(url.pathExtension.lowercased()),url.isFileURL,
            let r=try? url.resourceValues(forKeys:[.fileSizeKey,.isRegularFileKey,.isSymbolicLinkKey]),
            r.isRegularFile==true, r.isSymbolicLink != true,(r.fileSize ?? Int.max)<=12*1024*1024,
            let clip=try? AVAudioPlayer(contentsOf:url),clip.duration>0.05,clip.duration<=20 else{return false}
        return true
    }
    private func list(_ dir:URL) ->[Cue:[URL]] {
        let files=(try? fm.contentsOfDirectory(at:dir,includingPropertiesForKeys:nil,options:[.skipsHiddenFiles])) ?? []
        var found=[Cue:[URL]]()
        for file in files.sorted(by:{$0.lastPathComponent<$1.lastPathComponent}).prefix(120) {
            if let event=Self.category(for:file), usable(file) {found[event,default:[]].append(file)}
        }
        return found
    }
    func scan(){
        clips=list(store.inbox)
    }
    // Only copy the user's selected, decodable clips. Avoid silent replacement.
    func add(_ url:URL, for cue:Cue) throws {
        guard usable(url) else{throw CocoaError(.fileReadCorruptFile)}
        let ext=url.pathExtension.lowercased()
        if let all=clips[cue],all.count>=15 {throw CocoaError(.fileWriteOutOfSpace)}
        let target=store.inbox.appendingPathComponent(cue.rawValue+"-"+String(UUID().uuidString.prefix(8))+"."+ext)
        try fm.copyItem(at:url,to:target)
        try fm.setAttributes([.posixPermissions:0o600],ofItemAtPath:target.path)
        scan()
    }
    func bundled(_ message:Message)->URL {
        voiceDir.appendingPathComponent(message.soundKey+".wav")
    }
    func hasSpeech(for cue:Cue)->Bool {fm.fileExists(atPath:bundled(Persona.sample(cue)).path)}
    func stop(){player?.stop();player=nil}
    @discardableResult func play(_ msg:Message,options s:Options,preview:Bool=false,silentTest:Bool=false)->Bool {
        if !preview && (!s.sound || s.quiet || s.volume==0){return false}
        let time=ProcessInfo.processInfo.systemUptime
        if !preview && lastCue==msg.cue && time-lastPlayed<0.23 && !msg.important{return false}
        let files=s.speech ? clips[msg.cue] ?? [] : []
        let candidates=files.count>1 ? files.filter{$0 != last[msg.cue]} : files
        var choices=[URL]()
        if let v=candidates.randomElement(){choices.append(v)}
        choices.append(bundled(msg))
        for file in choices {
            guard let a=try? AVAudioPlayer(contentsOf:file), a.duration>0, a.duration<=20 else{continue}
            if silentTest {return true}
            a.volume=Float(s.volume)
            guard a.prepareToPlay() else {continue}
            stop();player=a
            if a.play(){lastPlayed=time;lastCue=msg.cue;last[msg.cue]=file;return true}
        }
        return false
    }
}
