import AppKit
import SwiftUI
import UniformTypeIdentifiers

final class Draft:ObservableObject {
    @Published var settings:Options
    @Published var salary:String
    @Published var divisor:String
    @Published var page:Int=0
    @Published var showSalary=false
    @Published var event:Cue = .hey
    @Published var note:String=""
    @Published var voiceCount:Int=0
    @Published var selectedVoiceCount:Int=0
    @Published var bundledSpeech=false
    @Published var portrait:NSImage?
    @Published var error:String?
    var pendingURL:URL?
    var close:()->Void = {}
    var commit:(Options)->Void = {_ in}
    var preview:(Options)->Void = {_ in}
    var chooseLook:()->Void = {}
    var setVoice:(Cue)->Void = {_ in}
    var refreshVoice:()->Void = {}
    var folder:()->Void = {}
    var hear:(Cue)->Void = {_ in}
    var sample:(Pose)->Void = {_ in}
    @Published var allScreens:[(UInt32,String)]=[]
    init(_ s:Options) {
        settings=s;salary=s.salaryCents.map(Formats.input) ?? ""
        divisor=Formats.input(s.days100)
    }
    var result:Options {
        var x=settings
        x.salaryCents=salary.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty ? nil : (Formats.parse(salary) ?? 0)
        x.days100=Formats.parse(divisor) ?? 0
        return x
    }
    var validation:String? {result.error}
    var currentInfo:String {
        if let validation {return validation}
        let t=result
        if let v=t.minute,let h=t.hourly,showSalary && !t.mask {
            return "每分钟 \(Formats.rate(v))  ·  每小时 \(Formats.money(h))"
        }
        return "每日计薪 "+Formats.duration(t.minutes,long:true)+(t.hasBreak ? "   ·   已扣休息时间":"")+(t.end<t.start ? "   ·   跨日班次":"")
    }
}
struct PetPortrait:View {
    var size:CGFloat
    var image:NSImage?
    var body:some View {
        Group {
            if let image {Image(nsImage:image).resizable().scaledToFit()}
            else {
                Image(nsImage:defaultPetImage).resizable().scaledToFit()
            }
        }.frame(width:size,height:size)
    }
}
private let defaultPetImage:NSImage={
    let im=NSImage(size:NSSize(width:192,height:192),flipped:true){box in
        guard let c=NSGraphicsContext.current?.cgContext else{return false}
        Mascot(g:Canvas(ctx:c)).draw(in:box,pose:.puzzled,progress:0.21)
        return true
    }
    return im
}()

struct PreferenceView:View {
    static let panelSize=NSSize(width:486,height:606)
    @ObservedObject var data:Draft
    @Environment(\.colorScheme) var scheme
    var hint:Color {scheme == .dark ? Color.lake:Color(red:0.025,green:0.43,blue:0.36)}
    var stripe:Color {Color.primary.opacity(scheme == .dark ? 0.05:0.033)}
    var subtitle:String {
        switch data.page {
        case 1:return "直接拖动，贴边藏身，向内拖出。按住 ⌥ 可微调。"
        case 2:return "点一下听原声，看它怎么叫、怎么笑、怎么哭。"
        case 3:return "提醒从桌宠旁边弹出，不会抢走输入焦点。"
        default:return "你上班，我数钱。月薪只保存在本机。"
        }
    }
    var body:some View{
        VStack(alignment:.leading,spacing:0) {
            HStack(spacing:9) {
                PetPortrait(size:62,image:data.settings.customLook ? data.portrait:nil)
                VStack(alignment:.leading,spacing:5) {
                    Text("问薪无愧").font(.system(size:22,weight:.bold))
                    Text(subtitle).font(.system(size:12)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.86)
                }
                Spacer()
            }.frame(height:70).padding(.top,7).padding(.horizontal,21)
            HStack(spacing:2) {
                ForEach(0..<4,id:\.self){ i in
                    let selected=data.page==i
                    Button {data.page=i} label:{
                        Text(["计薪与班次","桌宠","声音","提醒"][i])
                            .font(.system(size:12.6,weight:selected ? .semibold:.medium))
                            .foregroundStyle(selected ? hint:Color.primary.opacity(0.78))
                            .frame(maxWidth:.infinity,minHeight:25)
                            .background(RoundedRectangle(cornerRadius:7,style:.continuous)
                                .fill(selected ? (scheme == .dark ? Color.white.opacity(0.14):Color.white):.clear)
                                .shadow(color:Color.black.opacity(selected ? 0.1:0),radius:1,y:1))
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected:[])
                }
            }.padding(3)
                .background(RoundedRectangle(cornerRadius:9,style:.continuous).fill(Color.primary.opacity(0.065)))
                .padding(.horizontal,24).padding(.vertical,7)
            ScrollView(.vertical) {
                VStack(alignment:.leading,spacing:14) {
                    switch data.page {
                    case 1:petPage
                    case 2:soundPage
                    case 3:reminderPage
                    default:payPage
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,24).padding(.top,4).padding(.bottom,12)
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
            Divider()
            HStack(spacing:10) {
                if let error=data.error ?? data.validation {
                    Text(error).font(.system(size:11.5,weight:.medium)).foregroundStyle(.red).fixedSize(horizontal:false,vertical:true)
                } else {
                    Label("仅本机",systemImage:"lock.shield.fill").font(.system(size:11.5)).foregroundStyle(.secondary)
                }
                Spacer()
                Button("取消"){data.close()}.keyboardShortcut(.cancelAction)
                Button("保存"){
                    if data.validation==nil {data.commit(data.result)}
                }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction).disabled(data.validation != nil)
            }.padding(.horizontal,24).frame(height:60)
        }
        .frame(width:Self.panelSize.width,height:Self.panelSize.height)
        .background(Color(nsColor:.windowBackgroundColor))
        .tint(.jade)
        .onChange(of:data.settings,initial:true){_,next in data.preview(next)}
        .onChange(of:data.page){_,tab in
            if tab != 0 {data.showSalary=false}
            if tab==2 {data.refreshVoice()}
        }
        .environment(\.locale,Locale(identifier:"zh_CN"))
    }
    func group<Content:View>(_ title:String,@ViewBuilder _ contents:()->Content)->some View {
        VStack(alignment:.leading,spacing:6) {
            if !title.isEmpty {Text(title).font(.system(size:11.8,weight:.semibold)).foregroundStyle(.secondary).padding(.leading,3)}
            VStack(alignment:.leading,spacing:0){contents()}
                .padding(.horizontal,13).padding(.vertical,3)
                .background(RoundedRectangle(cornerRadius:13,style:.continuous).fill(scheme == .dark ? Color.white.opacity(0.055):Color.white.opacity(0.88)))
                .overlay(RoundedRectangle(cornerRadius:13,style:.continuous).stroke(Color.primary.opacity(0.09),lineWidth:0.75))
        }
    }
    func row<C:View>(_ label:String,_ symbol:String="",_ height:CGFloat=40,@ViewBuilder _ control:()->C)->some View {
        HStack(spacing:8){
            if !symbol.isEmpty {Image(systemName:symbol).font(.system(size:13,weight:.medium)).foregroundStyle(hint).frame(width:18)}
            Text(label).font(.system(size:13,weight:.medium))
            Spacer(minLength:4)
            control()
        }.frame(minHeight:height)
    }
    func description(_ text:String)->some View {
        Text(text).font(.system(size:11.7)).foregroundStyle(.secondary).lineSpacing(3).fixedSize(horizontal:false,vertical:true)
            .frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,2)
    }
    @ViewBuilder func toggle(_ title:String,_ icon:String,_ value:Binding<Bool>) -> some View {
        row(title,icon,36) {Toggle(title,isOn:value).toggleStyle(.switch).controlSize(.small).labelsHidden()}
    }
    func wall(_ label:String,_ value:Binding<Int>)->some View {
        let binding=Binding<Date>(get:{
            let base=Calendar.current.date(from:DateComponents(year:2025,month:1,day:21))!
            return Calendar.current.date(byAdding:.minute,value:value.wrappedValue,to:base)!
        },set:{v in value.wrappedValue=PayClock(timeZone:.current).minute(v)})
        return DatePicker(label,selection:binding,displayedComponents:[.hourAndMinute])
            .labelsHidden().datePickerStyle(.field).fixedSize().help(label)
    }
    var payPage: some View{
        VStack(alignment:.leading,spacing:13){
            group("工资"){
                row("固定月薪","yensign.circle") {
                    Text("¥").font(.system(size:14,weight:.medium)).foregroundStyle(.secondary)
                    Group{
                        if data.showSalary {
                            TextField("可留空",text:$data.salary)
                        } else {
                            SecureField("可留空",text:$data.salary)
                        }
                    }.textFieldStyle(.roundedBorder).multilineTextAlignment(.trailing).frame(width:130)
                        .accessibilityLabel("固定月薪，单位元")
                    Button{data.showSalary.toggle()}label:{Image(systemName:data.showSalary ? "eye.slash":"eye").frame(width:19,height:23)}
                        .buttonStyle(.plain).foregroundStyle(.secondary).help(data.showSalary ? "隐藏月薪":"查看月薪")
                }
                Divider()
                row("月计薪天数","calendar") {
                    TextField("21.75",text:$data.divisor).textFieldStyle(.roundedBorder).multilineTextAlignment(.trailing)
                        .frame(width:74).accessibilityLabel("月计薪天数")
                    Text("天").foregroundStyle(.secondary)
                }
                Divider()
                row("发薪日","calendar.badge.clock"){
                    Picker("发薪日",selection:$data.settings.payday){ForEach(1...31,id:\.self){d in Text("每月 \(d) 日").tag(d)}}
                        .labelsHidden().frame(width:114)
                }
            }
            group("工作时间"){
                row("上班 → 下班","clock") {
                    wall("上班时间",$data.settings.start)
                    Image(systemName:"arrow.right").foregroundStyle(.tertiary)
                    wall("下班时间",$data.settings.end)
                }
                Divider()
                HStack(spacing:7) {
                    Toggle("扣除休息时间",isOn:$data.settings.hasBreak).toggleStyle(.checkbox).font(.system(size:13,weight:.medium))
                    Spacer()
                    Group {
                        wall("休息开始",$data.settings.lunchStart)
                        Image(systemName:"arrow.right").foregroundStyle(.tertiary)
                        wall("休息结束",$data.settings.lunchEnd)
                    }.disabled(!data.settings.hasBreak)
                }.frame(height:40)
                Divider()
                HStack(spacing:6){
                    Text("工作日").font(.system(size:13,weight:.medium))
                    Spacer()
                    ForEach(1...7,id:\.self){i in
                        let selected=data.settings.weekdays.contains(i)
                        let day=["一","二","三","四","五","六","日"][i-1]
                        Button{
                            if selected {data.settings.weekdays.remove(i)}else{data.settings.weekdays.insert(i)}
                        } label:{
                            Text(day).font(.system(size:12,weight:.semibold))
                                .foregroundStyle(selected ? hint:Color.secondary)
                                .frame(width:34,height:27)
                                .background(RoundedRectangle(cornerRadius:8).fill(selected ? Color.jade.opacity(0.15):stripe))
                                .overlay(RoundedRectangle(cornerRadius:8).stroke(selected ? Color.jade.opacity(0.46):Color.primary.opacity(0.08),lineWidth:0.8))
                        }.buttonStyle(.plain).accessibilityLabel("星期"+day+(selected ? "，已选中":"，未选中"))
                    }
                }.frame(height:44)
            }
            HStack(spacing:7){
                Image(systemName:"clock.badge.checkmark")
                Text(data.currentInfo).lineLimit(1).minimumScaleFactor(0.80)
            }.font(.system(size:12,weight:.semibold)).foregroundStyle(hint)
                .frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,12).frame(height:35)
                .background(RoundedRectangle(cornerRadius:10).fill(Color.jade.opacity(0.09)))
            description("月薪 ÷ 月计薪天数 ÷ 每日计薪分钟。工作日决定哪天计薪。短月按当月最后一天提醒。下班早于上班时按跨日班次计算。")
        }
    }
    func positionButton(_ index:Int)->some View {
        let corner=Corner(rawValue:index)
        let side:Side=index==4 ? .left:.right
        let selected=corner.map{data.settings.place==nil && data.settings.corner==$0} ?? (data.settings.place?.side==side)
        let title=corner?.label ?? side.title
        let left=corner?.left ?? (side == .left)
        let alignment:Alignment=corner.map{$0.left ? ($0.top ? .topLeading:.bottomLeading) : ($0.top ? .topTrailing:.bottomTrailing)} ?? (left ? .leading:.trailing)
        return Button {
            if let corner {data.settings.pin(corner)}
            else {data.settings.peek(side)}
        } label:{
            VStack(spacing:5) {
                ZStack(alignment:alignment) {
                    RoundedRectangle(cornerRadius:4).stroke(selected ? hint:Color.primary.opacity(0.35),lineWidth:1.15)
                        .frame(width:35,height:23)
                    if corner != nil {
                        Circle().fill(selected ? hint:Color.secondary).frame(width:5.5,height:5.5).padding(3)
                    } else {
                        Image(systemName:left ? "chevron.right":"chevron.left")
                            .font(.system(size:10,weight:.bold)).foregroundStyle(selected ? hint:Color.secondary)
                            .padding(.horizontal,2)
                    }
                }
                Text(title).font(.system(size:11,weight:.medium)).foregroundStyle(selected ? hint:.secondary)
            }.frame(maxWidth:.infinity).padding(.vertical,6)
                .background(RoundedRectangle(cornerRadius:9).fill(selected ? Color.jade.opacity(0.12):stripe))
                .overlay(RoundedRectangle(cornerRadius:9).stroke(selected ? Color.jade.opacity(0.65):.clear,lineWidth:1))
        }.buttonStyle(.plain).accessibilityLabel(title+(selected ? "，当前位置":""))
    }
    var pillOptions:some View {
        group("") {
            row("悬浮金额","yensign.circle",35) {
                Picker("悬浮金额",selection:Binding(get:{data.settings.minuteDisplay == true},
                                                   set:{data.settings.minuteDisplay=$0})){
                    Text("每小时").tag(false)
                    Text("每分钟").tag(true)
                }.labelsHidden().pickerStyle(.segmented).frame(width:172)
            }
            Divider()
            row("倒计时","timer",35) {
                Picker("倒计时",selection:Binding(get:{data.settings.countdown},
                                               set:{data.settings.countdownStyle=$0})){
                    ForEach(CountdownStyle.allCases,id:\.self){ style in
                        Text(style.label).tag(style)
                    }
                }.labelsHidden().pickerStyle(.segmented).frame(width:288)
            }
        }
    }
    var petPage:some View {
        VStack(alignment:.leading,spacing:8){
            group("") {
                HStack(spacing:5) {ForEach(0..<6,id:\.self){i in positionButton(i)}}.padding(.vertical,6)
                Divider()
                if let place=data.settings.place {
                    row(place.name,"move.3d",33){
                        if place.side != nil {
                            Button("从侧边出来"){data.settings.stepOut()}.controlSize(.small)
                        } else {Text("按住 ⌥ 拖动可微调").font(.system(size:11.5)).foregroundStyle(.secondary)}
                        Button("回到角落"){data.settings.pin(data.settings.corner)}.controlSize(.small)
                    }
                } else {
                    row("角落边距","arrow.down.right.and.arrow.up.left",33) {
                        Slider(value:Binding(get:{data.settings.cornerGap},set:{data.settings.cornerGap=$0.rounded()}),in:0...44)
                            .frame(width:200).accessibilityLabel("角落边距")
                        Text("\(Int(data.settings.cornerGap)) pt").font(.system(size:11.5,design:.rounded)).foregroundStyle(.secondary).monospacedDigit().frame(width:49,alignment:.trailing)
                    }
                }
                Divider()
                row("拖到左右边缘时半藏","rectangle.lefthalf.inset.filled",33){
                    Toggle("贴边半藏",isOn:Binding(get:{data.settings.autoEdge},set:{v in
                        data.settings.autoEdge=v
                        if !v {data.settings.stepOut()}
                    })).toggleStyle(.switch).controlSize(.small).labelsHidden()
                }
                if data.allScreens.count>1 {
                    Divider()
                    row("显示器","display",36){
                        Picker("显示器",selection:$data.settings.screen){
                            Text("主显示器").tag(UInt32?.none)
                            ForEach(data.allScreens.indices,id:\.self){i in
                                Text(data.allScreens[i].1).tag(Optional(data.allScreens[i].0))
                            }
                        }.labelsHidden().frame(width:174)
                    }
                }
                Divider()
                row("企鹅大小","arrow.up.left.and.arrow.down.right",36) {
                    Slider(value:Binding(get:{data.settings.size},set:{data.settings.size=($0/2).rounded()*2}),in:80...220).frame(width:200).accessibilityLabel("企鹅大小")
                    Text("\(Int(data.settings.size)) pt").font(.system(size:11.5,design:.rounded)).foregroundStyle(.secondary).monospacedDigit().frame(width:49,alignment:.trailing)
                }
            }
            pillOptions
            group(""){
                toggle("隐藏全部金额","eye.slash",$data.settings.privacy)
                Divider()
                toggle("在菜单栏显示倒计时","menubar.rectangle",$data.settings.menuCountdown)
                Divider()
                toggle("在全屏应用中显示","rectangle.expand.vertical",$data.settings.showInFullScreen)
                Divider()
                row("桌宠形象","person.crop.circle",36) {
                    if data.settings.customLook {
                        Button("恢复凑企鹅"){data.settings.customLook=false}.controlSize(.small)
                    } else if data.portrait != nil {
                        Button("用自选图片"){data.settings.customLook=true}.controlSize(.small)
                    }
                    Button("选择图片…"){data.chooseLook()}.controlSize(.small)
                }
            }
            HStack(spacing:8) {
                Text("试一试").font(.system(size:12,weight:.semibold)).foregroundStyle(.secondary)
                ForEach([Pose.howl,.smack,.laugh,.cry,.kick],id:\.rawValue){pose in
                    Button([Pose.howl:"长啸",.smack:"挨揍",.laugh:"唐笑",.cry:"唐哭",.kick:"飞踢"][pose] ?? "表演") {
                        data.sample(pose)
                    }.controlSize(.small)
                }
            }
        }
    }

    var voiceSamples:some View {
        HStack(spacing:7){
            ForEach([Cue.hey,.howl,.hit,.laugh,.cry],id:\.self) {cue in
                Button {
                    data.event=cue;data.hear(cue)
                } label:{
                    HStack(spacing:3) {
                        Image(systemName:"play.fill").font(.system(size:9))
                        Text([Cue.howl:"咕咕嘎嘎",.hit:"额啊",.laugh:"唐笑",.cry:"唐哭"][cue] ?? cue.name)
                            .font(.system(size:12.4,weight:.semibold)).lineLimit(1)
                    }.foregroundStyle(hint)
                        .frame(maxWidth:.infinity,minHeight:35)
                        .background(RoundedRectangle(cornerRadius:10,style:.continuous).fill(Color.jade.opacity(0.10)))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).disabled(data.settings.volume==0).accessibilityLabel("试听"+cue.name)
            }
        }
    }
    var soundPage:some View {
        VStack(alignment:.leading,spacing:10) {
            voiceSamples
            group("") {
                toggle("互动音效与提醒声音","speaker.wave.2",$data.settings.sound)
                Divider()
                row("音量","speaker") {
                    Slider(value:Binding(get:{data.settings.volume},set:{data.settings.volume=($0*100).rounded()/100}),in:0...1).frame(width:204).accessibilityLabel("音量")
                    Text("\(Int((100*data.settings.volume).rounded()))%").font(.system(size:12,design:.rounded)).monospacedDigit().frame(width:40,alignment:.trailing)
                }
                Divider()
                toggle("优先播放我的录音","waveform",$data.settings.speech)
            }
            group("按场景替换") {
                row("场景","theatermasks") {
                    Picker("场景",selection:$data.event) {
                        ForEach(Cue.allCases,id:\.self){event in Text(event.name).tag(event)}
                    }.labelsHidden().frame(width:108)
                    Button("试听"){data.hear(data.event)}.disabled(data.settings.volume==0)
                }
                Divider()
                row("已导入 \(data.selectedVoiceCount) 段 · 共 \(data.voiceCount) 段","music.note.list") {
                    Button("打开文件夹"){data.folder()}
                    Button("导入…"){data.setVoice(data.event)}
                }
            }
            VStack(alignment:.leading,spacing:7) {
                let status = data.settings.speech && data.selectedVoiceCount>0 ? "优先播放你导入的录音" : (data.bundledSpeech ? "当前使用凑企鹅原声":"当前场景缺少录音")
                HStack(spacing:7){
                    Image(systemName:"waveform.circle.fill")
                    Text(data.note.isEmpty ? status:data.note)
                        .lineLimit(2).minimumScaleFactor(0.82).frame(maxWidth:.infinity,alignment:.leading)
                    Button("刷新"){data.refreshVoice()}.controlSize(.small)
                }.font(.system(size:12,weight:.semibold)).foregroundStyle(hint)
                    .padding(.horizontal,12).frame(height:39)
                    .background(RoundedRectangle(cornerRadius:10).fill(Color.jade.opacity(0.09)))
                description("单击听「Hey?」，双击挨揍，三击会哭。指针停在身上 3 秒会长啸。左右摸头会笑，连摸两次触发唐笑。")
                description("静音时也可试听。导入即复制到本机，支持 WAV、MP3、M4A、CAF 和 AIFF，每段限 20 秒、12 MB。")
            }
        }
        .onChange(of:data.event){_,_ in data.refreshVoice()}
    }
    var reminderPage:some View {
        VStack(alignment:.leading,spacing:12) {
            group("上班提醒") {
                toggle("每个整点报今日收入","clock",$data.settings.hourReminder)
                Divider()
                toggle("下班时提醒收工","figure.walk",$data.settings.homeReminder)
                Divider()
                toggle("发薪日打气","calendar.badge.checkmark",$data.settings.paydayReminder)
                Divider()
                toggle("每加班一小时报时薪降幅","hourglass",$data.settings.overtimeReminder)
            }
            group("习惯") {
                toggle("每隔 15–20 分钟随机搞怪","sparkles",$data.settings.jokes)
                Divider()
                toggle("工作日下班后自动计加班","moon.stars",$data.settings.overtimeDefault)
                Divider()
                toggle("安静模式","moon.fill",$data.settings.quiet)
            }
            description("默认在详情里手动计加班，起点为排定的下班时间。开启自动计时后，请在收工时点「结束加班」。按固定日薪估算，额外工时会摊低时薪。")
            description("安静模式隐藏金额、静音并暂停自动提醒和搞怪。手动点按和摸头仍有回应。")
        }
    }
}
