import AppKit
import SwiftUI

// Use the property wrapper, also on CLT releases without the SDK's optional State macro.
typealias ViewValue<T> = SwiftUI.State<T>

enum Command {
    case showDetail, chooseSettings, hideMoney, toggleMute, toggleQuiet, overtime, special, closeDetail, play, reveal
}
final class WidgetState:ObservableObject {
    @Published var settings:Options
    @Published var report:Reading
    @Published var second=0
    @Published var hovering=false
    @Published var expanded=false
    @Published var message:Message?=nil
    var perform: (Command) -> Void = {_ in}
    var pillHover:(Bool)->Void={_ in}
    init(_ s:Options, _ r:Reading){settings=s;report=r}
}
extension Color {
    static let lunar = Color(red:0.095,green:0.125,blue:0.18)
    static let lake = Color(red:0.27,green:0.84,blue:0.72)
    static let amberCoin = Color(red:1,green:0.78,blue:0.35)
    static let jade = Color(red:0.025,green:0.53,blue:0.43)
    static let frost = Color(red:0.95,green:0.966,blue:0.98)
}
private struct MiniButtonStyle:ButtonStyle {
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.65:1)
            .scaleEffect(configuration.isPressed ? 0.965:1)
            .contentShape(Rectangle())
    }
}
private struct DotButton:View {
    let icon:String, help:String
    var active=false
    let onTap:()->Void
    @ViewValue var over=false
    var body: some View {
        Button(action:onTap) {
            Image(systemName:icon)
                .font(.system(size:12.5,weight:.semibold))
                .foregroundStyle(active ? Color.lake : Color.white.opacity(over ? 1:0.86))
                .frame(width:26,height:26)
                .background(Circle().fill(Color.white.opacity(over ? 0.18:0.075)))
        }.buttonStyle(MiniButtonStyle()).onHover{over=$0}.help(help).accessibilityLabel(help)
    }
}

/// Only one small control is visible next to the pet. The resting countdown,
/// hover summary and transient notices share the same position and click action.
struct CompactNotice {
    let first:String
    let second:String
    let size:NSSize
    static let maximum=NSSize(width:172,height:46)
    static func width(_ text:String,caption:Bool=false)->CGFloat {
        let font=NSFont.systemFont(ofSize:caption ? 11:12,weight:caption ? .medium:.semibold)
        return ceil((text as NSString).size(withAttributes:[.font:font]).width)
    }
    init(_ msg:Message) {
        var a=msg.line,b=msg.caption
        let limit=Self.maximum.width-24
        // Prefer a break at the pause between two phrases. Never strand the
        // last character of an interaction on a line of its own.
        if b.isEmpty && Self.width(a)>limit && a.count>1 {
            let chars=Array(a)
            let stops="，。！？、…"
            let i=(1..<chars.count).map { n -> (Int,CGFloat) in
                let first=Self.width(String(chars.prefix(n)))
                let second=Self.width(String(chars.dropFirst(n)))
                let excess=max(0,max(first,second)-limit)
                let pause:CGFloat=stops.contains(chars[n-1]) ? 0:64
                let punctuation:CGFloat=stops.contains(chars[n]) ? 160:0
                return (n,excess*1000+abs(first-second)+pause+punctuation)
            }.min { $0.1 < $1.1 }!.0
            a=String(chars.prefix(i));b=String(chars.dropFirst(i))
        }
        first=a;second=b
        let w=max(Self.width(a),Self.width(b,caption:!msg.caption.isEmpty))
        size=NSSize(width:min(Self.maximum.width,max(86,w+24)),height:b.isEmpty ? 28:46)
    }
}
struct MiniReading {
    let title:String
    let time:String
    let rate:String?
    init(_ r:Reading,_ s:Options,hover:Bool,second:Int=0) {
        let style=s.countdown
        switch r.phase {
        case .working,.lunch:
            let left=style.text(r.remaining,second:second)
            title="距下班 "+left
            time="剩"+left
        case .before:
            let left=style.text(-r.elapsed,second:second)
            title="距上班 "+left;time="上班"+left
        case .extra:
            let extra=style.text(r.extra,second:second,elapsed:true)
            title="加班 "+extra;time="加班"+extra
        default:title=r.compact;time=r.compact
        }
        rate=hover && !s.mask ? s.pillRate:nil
    }
    var spoken:String {rate.map{"\($0)，\(title)"} ?? title}
}
struct CountdownPill:View {
    @ObservedObject var model:WidgetState
    @ViewValue private var over=false
    var body:some View {
        let s=model.settings,r=model.report
        let summary=MiniReading(r,s,hover:model.hovering || over,second:model.second)
        let symbol=s.quiet ? "moon.fill" : (r.phase == .extra ? "flame.fill" : (r.phase == .lunch ? "cup.and.saucer.fill":(r.dayClosed || !r.work ? "checkmark":"clock.fill")))
        let notice=model.message.map(CompactNotice.init)
        let bounds=notice?.size ?? DockLayout.pillSize
        let radius:CGFloat=bounds.height>30 ? 12:14
        let line=notice.map{[$0.first,$0.second].filter{!$0.isEmpty}.joined(separator:" ")} ?? summary.spoken
        Button {model.perform(.showDetail)} label:{
            Group {
                if let notice {
                    VStack(spacing:1) {
                        Text(notice.first).font(.system(size:12,weight:.semibold))
                        if !notice.second.isEmpty {
                            let caption=model.message?.caption.isEmpty == false
                            Text(notice.second).font(.system(size:caption ? 11:12,weight:caption ? .medium:.semibold))
                                .foregroundStyle(Color.lunar.opacity(caption ? 0.79:1))
                        }
                    }.foregroundStyle(Color.lunar)
                        .lineLimit(1).monospacedDigit().minimumScaleFactor(0.72)
                } else if let rate=summary.rate {
                    let time=Text(summary.time).foregroundStyle(r.phase == .extra ? Color.amberCoin:Color.lake)
                    Text("💰 \(rate) · \(time)")
                        .foregroundStyle(.white)
                        .font(.system(size:11.5,weight:.semibold,design:.rounded))
                        .lineLimit(1).monospacedDigit().allowsTightening(true).minimumScaleFactor(0.7)
                } else {
                    HStack(spacing:5) {
                        Image(systemName:symbol).font(.system(size:10,weight:.semibold)).foregroundStyle(r.phase == .extra ? Color.amberCoin:Color.lake)
                        Text(summary.title).font(.system(size:11.8,weight:.semibold,design:.rounded))
                            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.76).foregroundStyle(.white)
                        Image(systemName:model.expanded ? (s.alignsLeft ? "chevron.left":"chevron.right") : (s.alignsLeft ? "chevron.right":"chevron.left"))
                            .font(.system(size:8.5,weight:.bold)).foregroundStyle(.white.opacity(0.68))
                    }
                }
            }
            .padding(.horizontal,7)
            .frame(width:bounds.width-4,height:bounds.height-4)
            .background(RoundedRectangle(cornerRadius:radius,style:.continuous)
                .fill(notice == nil ? (over ? Color(red:0.15,green:0.21,blue:0.27):Color.lunar.opacity(0.97)):Color(red:1,green:0.993,blue:0.97))
                .shadow(color:.black.opacity(0.17),radius:1.25,y:0.65))
            .overlay(RoundedRectangle(cornerRadius:radius,style:.continuous).stroke(notice == nil ? Color.white.opacity(0.25):Color.lunar.opacity(0.16),lineWidth:0.7))
        }
        .buttonStyle(MiniButtonStyle()).onHover{over=$0;model.pillHover($0)}
        .accessibilityLabel(line+(model.expanded ? "，收起详情":"，展开详情"))
        .frame(width:bounds.width,height:bounds.height)
    }
}
struct SalaryCard:View {
    @ObservedObject var model:WidgetState
    var s:Options {model.settings}
    var r:Reading {model.report}
    var maxed:Bool {r.extra>0}
    var otLabel:String {
        if !r.work {return "今天上班"}
        if r.phase == .extra {return "结束加班"}
        if r.phase == .done {return r.finished ? "继续加班":"从下班起计加班"}
        return r.armed ? "取消加班":"今天要加班"
    }
    var comparison:String {
        if !r.work {return "休息日 · 调休可改为上班"}
        if maxed && !s.mask, let drop=r.drop {return "时薪下降 \(Formats.money(drop))"}
        switch r.phase{
        case .lunch:return "休息还剩 \(Formats.duration(r.breakLeft))"
        case .extra:return r.extra==0 ? "加班刚开始":"已加班 \(Formats.duration(r.extra))"
        case .working:return "距下班 \(Formats.duration(r.remaining))"
        case .done:return "到点啦，收工！"
        case .before:return "\(Formats.time(s.start)) 开始计薪"
        case .dayOff:return "好好休息"
        }
    }
    func column(_ title:String,_ value:String,highlight:Bool=false)->some View {
        VStack(alignment:.leading,spacing:4){
            Text(title).font(.system(size:10.8,weight:.medium)).foregroundStyle(.white.opacity(0.69))
            Text(value).lineLimit(1).minimumScaleFactor(0.63)
                .font(.system(size:13.4,weight:.semibold,design:.rounded)).monospacedDigit()
                .foregroundStyle(highlight ? Color.amberCoin:.white)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    var body:some View {
        VStack(alignment:.leading,spacing:9) {
            HStack(spacing:6){
                Circle().fill(r.phase == .extra ? Color.amberCoin:Color.lake).frame(width:7,height:7)
                Text("问薪无愧").font(.system(size:13,weight:.semibold))
                Text(s.quiet ? "安静中":r.badge).font(.system(size:11,weight:.medium)).foregroundStyle(.white.opacity(0.64))
                Spacer()
                DotButton(icon:s.mask ? "eye.slash":"eye",help:s.quiet ? "退出安静模式":(s.privacy ? "显示金额":"隐藏金额"),active:s.mask) {model.perform(s.quiet ? .toggleQuiet:.hideMoney)}
                DotButton(icon:"gearshape",help:"设置"){model.perform(.chooseSettings)}
                DotButton(icon:"xmark",help:"收起详情"){model.perform(.closeDetail)}
            }
            VStack(alignment:.leading,spacing:3){
                HStack{
                    Text(r.key==r.dateKey ? "今日已赚":"本班已赚").foregroundStyle(.white.opacity(0.68))
                    Spacer()
                    Text(comparison).foregroundStyle(maxed ? Color.amberCoin:Color.lake).lineLimit(1).minimumScaleFactor(0.72)
                }.font(.system(size:11.5,weight:.medium)).monospacedDigit()
                if s.salaryCents==nil && !s.mask {
                    Button {model.perform(.chooseSettings)} label:{
                        HStack(spacing:6){
                            Text("设置月薪").font(.system(size:21,weight:.bold))
                            Image(systemName:"arrow.up.right").font(.system(size:15,weight:.bold))
                        }.foregroundStyle(Color.lake).frame(height:34)
                    }.buttonStyle(MiniButtonStyle())
                } else {
                    Text(r.salary(s)).font(.system(size:29,weight:.bold,design:.rounded)).monospacedDigit().lineLimit(1)
                        .minimumScaleFactor(0.6).frame(height:34)
                }
            }
            VStack(spacing:5){
                GeometryReader{geo in
                    let t=Double(r.paid)/Double(max(1,s.minutes))
                    Capsule().fill(.white.opacity(0.14)).overlay(alignment:.leading){
                        Capsule().fill(LinearGradient(colors:[Color.jade,Color.lake],startPoint:.leading,endPoint:.trailing))
                            .frame(width:geo.size.width*min(t,1))
                    }
                }.frame(height:5).accessibilityLabel("计薪进度")
                HStack{
                    Text(Formats.time(s.start));Spacer()
                    Text(maxed ? "加班 \(Formats.duration(r.extra))" : "已计薪 \(r.paid) / \(s.minutes) 分钟")
                        .lineLimit(1).minimumScaleFactor(0.75)
                    Spacer();Text((s.start>s.end ? "次日 " : "")+Formats.time(s.end))
                }.font(.system(size:10.5,weight:.medium,design:.rounded)).monospacedDigit().foregroundStyle(.white.opacity(0.72))
            }
            HStack(spacing:8){
                column("每分钟",r.perMinute(s))
                column(maxed ? "实际时薪":"正常时薪",s.mask ? "¥ ••••" : (r.actual.map{Formats.money($0)} ?? "待设置"),highlight:maxed)
                column("发薪日",r.payLabel,highlight:r.atPayday)
            }
            HStack(spacing:7){
                Button{model.perform(r.work ? .overtime:.special)}label:{
                    Text(otLabel).font(.system(size:11.5,weight:.semibold)).foregroundStyle(Color.lunar)
                        .padding(.horizontal,12).frame(height:26)
                        .background(Capsule().fill(r.armed ? Color.amberCoin:Color.lake))
                }.buttonStyle(MiniButtonStyle())
                Spacer()
                DotButton(icon:"sparkles",help:"来点活儿"){model.perform(.play)}
                DotButton(icon:s.sound && !s.quiet ? "speaker.wave.2":"speaker.slash",help:"切换声音",active:!s.sound || s.quiet){model.perform(.toggleMute)}
                DotButton(icon:s.quiet ? "moon.fill":"moon",help:"安静模式 · 隐藏金额、静音并暂停提醒",active:s.quiet){model.perform(.toggleQuiet)}
            }
        }.foregroundStyle(.white)
        .padding(.horizontal,16).frame(width:280,height:216)
        .background(RoundedRectangle(cornerRadius:21,style:.continuous).fill(LinearGradient(colors:[Color(red:0.122,green:0.172,blue:0.211),Color.lunar],startPoint:.topLeading,endPoint:.bottomTrailing)))
        .overlay(RoundedRectangle(cornerRadius:21,style:.continuous).stroke(.white.opacity(0.24),lineWidth:0.8))
        .shadow(color:Color.black.opacity(0.23),radius:6,y:2)
        .frame(width:294,height:232)
    }
}
