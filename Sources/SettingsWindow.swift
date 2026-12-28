import AppKit
import SwiftUI
import UniformTypeIdentifiers

extension PenguinApp {
    func openPreferences(){
        pet.cancelPending()
        if let window=preferences {
            if !isTest {NSApp.activate()}
            window.makeKeyAndOrderFront(nil);return
        }
        let form=Draft(settings)
        draft=form
        form.portrait=savedPortrait
        form.allScreens=screens()
        if let screen=settings.screen,!form.allScreens.contains(where:{$0.0==screen}) {
            form.allScreens.append((screen,"上次的显示器（未接入）"))
        }
        form.close={ [weak self] in self?.preferences?.close() }
        form.preview={ [weak self,weak form] _ in
            guard let self,let form,form===self.draft else{return}
            form.error=nil
            self.applyStyle()
        }
        form.commit={ [weak self] s in self?.commit(s) }
        form.chooseLook={ [weak self] in self?.choosePicture() }
        form.setVoice={ [weak self] cue in self?.importVoice(cue) }
        form.refreshVoice={ [weak self] in self?.refreshVoice() }
        form.folder={ [weak self] in
            guard let self else{return}
            NSWorkspace.shared.open(self.store.inbox)
        }
        form.hear={ [weak self,weak form] cue in
            guard let self,let form else{return}
            let msg=Persona.sample(cue)
            if self.active {self.pet.play(msg.pose)}
            let ok=self.audio.play(msg,options:form.settings,preview:true,silentTest:self.isTest)
            form.note=ok ? "正在试听 · "+cue.name:"播放失败，请检查声音输出或录音文件。"
        }
        form.sample={ [weak self,weak form] pose in
            guard let self,let form else{return}
            if self.hidden {self.perform(.reveal)}
            if !form.settings.sound || form.settings.quiet || !self.settings.sound {
                self.pet.play(pose)
            } else {self.interact(pose)}
        }
        let w=NSWindow(contentRect:NSRect(origin:.zero,size:PreferenceView.panelSize),styleMask:[.titled,.closable],backing:.buffered,defer:false)
        w.isReleasedWhenClosed=false;w.title="问薪无愧 · 设置";w.delegate=self
        w.collectionBehavior=[.moveToActiveSpace]
        w.contentView=host(PreferenceView(data:form),size:PreferenceView.panelSize)
        w.center()
        preferences=w
        if !isTest {NSApp.activate()}
        if isTest {w.alphaValue=0;w.orderFrontRegardless()}
        else {w.makeKeyAndOrderFront(nil)}
    }
    func commit(_ s:Options) {
        guard let form=draft,s.error==nil else{return}
        var proposed=file
        if s.workChanged(from:settings) {
            let keys=[model.report.key,model.report.dateKey]
            for key in keys {proposed.log.overtime.removeValue(forKey:key)}
        }
        if s.customLook,let url=form.pendingURL {
            do {savedPortrait=try store.chooseImage(url)}
            catch {form.error="图片保存失败，请重新选择。";return}
        }
        proposed.settings=s
        guard store.save(proposed) else {form.error="设置未保存。请检查设置目录权限。";return}
        clearMessages()
        file=proposed
        lastTime=nil
        preferences?.close()
        applyStyle();refresh();scheduleSurprise()
        if active && !settings.quiet && model.message==nil {
            pet.play(.wave)
        }
    }
    func windowWillClose(_ notification:Notification) {
        guard let w=notification.object as? NSWindow,w===preferences else{return}
        w.delegate=nil;audio.stop()
        draft=nil;preferences=nil
        applyStyle()
    }
    func windowDidResignKey(_ notification:Notification) {
        if let w=notification.object as? NSWindow,w===preferences {draft?.showSalary=false}
    }
    func windowDidBecomeKey(_ notification:Notification) {
        if let w=notification.object as? NSWindow,w===preferences,draft?.page==2 {refreshVoice()}
    }
    func choosePicture() {
        guard let window=preferences,let form=draft else{return}
        let picker=NSOpenPanel()
        picker.title="选择桌宠图片";picker.prompt="预览"
        picker.allowedContentTypes=[.png,.jpeg,.heic,.tiff]
        picker.canChooseDirectories=false;picker.allowsMultipleSelection=false
        picker.beginSheetModal(for:window){[weak self,weak form] response in
            guard let self, let form, form===self.draft,response == .OK,let url=picker.url else{return}
            do {
                form.portrait=try self.store.chooseImage(url,save:false)
                form.pendingURL=url;form.settings.customLook=true;form.error=nil
                self.applyStyle()
            } catch {form.error="打不开这张图片，请换一张。"}
        }
    }
    func refreshVoice(){
        guard let form=draft else{return}
        audio.scan()
        form.voiceCount=audio.count
        form.selectedVoiceCount=audio.clips[form.event]?.count ?? 0
        form.bundledSpeech=audio.hasSpeech(for:form.event)
        form.note=""
    }
    func importVoice(_ cue:Cue) {
        guard let window=preferences,let form=draft else{return}
        let picker=NSOpenPanel()
        picker.title="导入「"+cue.name+"」语音"
        picker.message="每段不超过 20 秒、12 MB，每个场景最多 15 段。文件会立即复制到本机语音包。"
        picker.prompt="导入"
        picker.allowedContentTypes=["wav","m4a","mp3","aif","aiff","caf"].compactMap{UTType(filenameExtension:$0)}
        picker.canChooseDirectories=false;picker.allowsMultipleSelection=true
        picker.beginSheetModal(for:window){ [weak self,weak form] response in
            guard let self,let form,form===self.draft,response == .OK else{return}
            var ok=0
            for url in picker.urls {
                do {try self.audio.add(url,for:cue);ok+=1} catch {continue}
            }
            self.refreshVoice()
            if ok>0 {form.settings.speech=true}
            form.note=ok==picker.urls.count ? "已导入 \(ok) 段「\(cue.name)」语音":"已导入 \(ok) 段，其余请核对时长、格式或数量。"
        }
    }
}
