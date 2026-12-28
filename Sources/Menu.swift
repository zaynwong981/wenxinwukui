import AppKit

extension PenguinApp {
    func installMenu() {
        let item=NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        status=item
        if let button=item.button {
            let icon=NSImage(systemSymbolName:"yensign.circle",accessibilityDescription:"问薪无愧")
            icon?.isTemplate=true;button.image=icon;button.imagePosition = .imageLeading
            button.setAccessibilityLabel("问薪无愧")
        }
        let menu=NSMenu(title:"问薪无愧")
        menu.delegate=self
        item.menu=menu
        // Standard editing shortcuts for secure and ordinary text fields in the settings window.
        let appMenu=NSMenu(),main=NSMenu(title:"问薪无愧"),edit=NSMenu(title:"编辑")
        appMenu.addItem(withTitle:"",action:nil,keyEquivalent:"").submenu=main
        appMenu.addItem(withTitle:"",action:nil,keyEquivalent:"").submenu=edit
        let pref=main.addItem(withTitle:"设置…",action:#selector(fromMenu(_:)),keyEquivalent:",")
        pref.target=self;pref.representedObject=Command.chooseSettings
        main.addItem(withTitle:"退出问薪无愧",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        for (name,sel,key) in [("撤销","undo:","z"),("重做","redo:","Z"),("剪切","cut:","x"),("拷贝","copy:","c"),("粘贴","paste:","v"),("全选","selectAll:","a")] {
            edit.addItem(withTitle:name,action:NSSelectorFromString(sel),keyEquivalent:key)
        }
        NSApp.mainMenu=appMenu
        updateStatus()
    }
    func updateStatus(){
        guard let b=status?.button else{return}
        let text=settings.menuCountdown ? " "+model.report.compact:""
        if b.title != text {b.title=text}
        b.toolTip="问薪无愧 · "+model.report.compact+(settings.quiet ? " · 安静中":"")
    }
    func context(_ event:NSEvent) {
        let menu=NSMenu(title:"问薪无愧")
        menu.delegate=self
        menuNeedsUpdate(menu)
        NSMenu.popUpContextMenu(menu,with:event,for:pet)
    }
    func menuNeedsUpdate(_ menu:NSMenu) {
        pet.cancelPending()
        menu.removeAllItems()
        let r=model.report
        func item(_ title:String,_ cmd:Command,_ icon:String="",_ key:String="",_ check:Bool=false) {
            let i=menu.addItem(withTitle:title,action:#selector(fromMenu(_:)),keyEquivalent:key)
            i.target=self;i.representedObject=cmd
            if !icon.isEmpty {i.image=NSImage(systemSymbolName:icon,accessibilityDescription:nil)}
            if check {i.state = .on}
        }
        let label=menu.addItem(withTitle:"问薪无愧  ·  "+r.compact,action:nil,keyEquivalent:"")
        label.isEnabled=false
        item(model.expanded && !hidden ? "收起详情":"展开详情",.showDetail,"rectangle.expand.vertical")
        item("设置…",.chooseSettings,"gearshape",",")
        menu.addItem(.separator())
        let cornerMenu=NSMenu(title:"屏幕位置")
        for corner in Corner.allCases {
            let entry=cornerMenu.addItem(withTitle:corner.label,action:#selector(setCorner(_:)),keyEquivalent:"")
            entry.tag=corner.rawValue;entry.target=self
            entry.state = model.settings.place==nil && model.settings.corner==corner ? .on:.off
        }
        cornerMenu.addItem(.separator())
        for side in Side.allCases {
            let entry=cornerMenu.addItem(withTitle:side.title,action:#selector(setCorner(_:)),keyEquivalent:"")
            entry.tag=side == .left ? 4:5;entry.target=self
            entry.state=model.settings.place?.side==side ? .on:.off
        }
        if model.settings.place?.side != nil {
            let reset=cornerMenu.addItem(withTitle:"从侧边出来",action:#selector(setCorner(_:)),keyEquivalent:"")
            reset.tag=6;reset.target=self
        }
        let position=menu.addItem(withTitle:"屏幕位置",action:nil,keyEquivalent:"")
        position.submenu=cornerMenu;position.image=NSImage(systemSymbolName:"rectangle.dashed",accessibilityDescription:nil)
        let tricks=NSMenu(title:"来个绝活")
        let choose=menu.addItem(withTitle:"来个绝活",action:nil,keyEquivalent:"")
        choose.submenu=tricks;choose.image=NSImage(systemSymbolName:"sparkles",accessibilityDescription:nil)
        let random=tricks.addItem(withTitle:"随机来一个",action:#selector(fromMenu(_:)),keyEquivalent:"")
        random.target=self;random.representedObject=Command.play
        tricks.addItem(.separator())
        let events:[(Pose,String)]=[(.puzzled,"Hey? · 愣住了"),(.howl,"咕咕嘎嘎 · 仰天长啸"),(.smack,"额啊 · 挨揍"),(.laugh,"嘻嘻 · 唐笑"),(.cry,"呜哇 · 唐哭"),(.snuggle,"摸头"),(.kick,"飞踢")]
        for (pose,label) in events {
            let button=tricks.addItem(withTitle:label,action:#selector(performTrick(_:)),keyEquivalent:"")
            button.target=self;button.representedObject=pose
        }
        item(hidden ? "重新显示桌宠":"暂时隐藏桌宠",.reveal,"macwindow")
        menu.addItem(.separator())
        if r.work {
            let title:String
            if r.dayClosed {title=r.armed ? "结束加班":(r.finished ? "继续加班":"从下班起计加班")}
            else {title=r.armed ? "取消今天的加班":"今天要加班"}
            item(title,.overtime,"hourglass")
        }
        let toggleDay = r.key==r.dateKey ? (r.work ? "今天调休":"今天上班"):(r.work ? "本班调休":"本班上班")
        item(toggleDay,.special,"calendar")
        menu.addItem(.separator())
        item("隐藏金额",.hideMoney,"eye.slash","",settings.privacy)
        item("静音",.toggleMute,"speaker.slash","",!settings.sound)
        item("安静模式",.toggleQuiet,"moon","",settings.quiet)
        menu.addItem(.separator())
        let quit=menu.addItem(withTitle:"退出问薪无愧",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        quit.target=NSApp
    }
    @objc func fromMenu(_ sender:NSMenuItem) {
        guard let cmd=sender.representedObject as? Command else{return}
        perform(cmd)
    }
    @objc func performTrick(_ sender:NSMenuItem) {
        guard let pose=sender.representedObject as? Pose else{return}
        if hidden {perform(.reveal)}
        interact(pose)
    }
    @objc func setCorner(_ sender:NSMenuItem) {
        var s=draft?.settings ?? settings
        if let corner=Corner(rawValue:sender.tag) {s.pin(corner)}
        else if sender.tag==4 || sender.tag==5 {s.peek(sender.tag==4 ? .left:.right)}
        else if sender.tag==6 {s.stepOut()}
        else {return}
        if let draft {draft.settings=s}
        else {file.settings=s;persist()}
        if hidden {perform(.reveal)}
        applyStyle()
    }
    func perform(_ cmd:Command) {
        let r=clock.read(at:now,settings,file.log)
        switch cmd {
        case .showDetail:
            if hidden {perform(.reveal);model.expanded=true} else {model.expanded.toggle()}
            layout();return
        case .closeDetail:model.expanded=false;layout();return
        case .chooseSettings:openPreferences();return
        case .hideMoney:
            file.settings.privacy.toggle()
            draft?.settings.privacy=settings.privacy
        case .toggleMute:
            file.settings.sound.toggle()
            draft?.settings.sound=settings.sound
            if !settings.sound {audio.stop()}
            persist();applyStyle();return
        case .toggleQuiet:
            file.settings.quiet.toggle()
            draft?.settings.quiet=settings.quiet
            scheduleSurprise()
        case .overtime:
            guard r.work else{return}
            let preset=settings
            clock.changeOvertime(r,preset,&file.log)
        case .special:
            let normal=settings.weekdays.contains(clock.weekday(r.startDate))
            if !r.work==normal {file.log.specialDays.removeValue(forKey:r.key)}
            else {file.log.specialDays[r.key] = !r.work}
        case .play:
            if hidden {perform(.reveal)}
            interact(bag.take());return
        case .reveal:
            hidden.toggle()
            if hidden {moving=false;model.expanded=false;model.hovering=false;clearMessages();pet.rest()}
            else {pet.scheduleBlink();refresh()}
            layout();scheduleSurprise();return
        }
        clearMessages()
        persist();applyStyle();refresh()
    }
}
