import Foundation

// All inputs and dates stay on the local Mac. Money and divisor are stored in hundredths.
// Times are scheduled wall-clock minutes. A cross-midnight shift belongs to the day it began.
enum Corner: Int, Codable, CaseIterable, Identifiable {
    case topLeft, topRight, bottomLeft, bottomRight
    var id: Int { rawValue }
    var left: Bool { self == .topLeft || self == .bottomLeft }
    var top: Bool { self == .topLeft || self == .topRight }
    var label: String { ["左上", "右上", "左下", "右下"][rawValue] }
}
enum Side:String, Codable, CaseIterable {
    case left, right
    var sign:Double {self == .left ? 1 : -1}
    var title:String {self == .left ? "左边探头":"右边探头"}
}

/// Center in the current screen's usable area. Free positions survive display changes.
struct PetPlace:Codable,Equatable {
    var x:Double
    var y:Double
    var side:Side?
    init(x:Double,y:Double,side:Side?=nil) {
        self.x=min(1,max(0,x));self.y=min(1,max(0,y));self.side=side
    }
    static func peek(_ side:Side,y:Double)->Self {
        Self(x:side == .left ? 0:1,y:y,side:side)
    }
    var name:String {side?.title ?? "自由位置"}
}

enum Cue: String, Codable, CaseIterable {
    case hey, howl, hit, laugh, cry, pet, kick, welcome, idle, hour, home, payday, overtime
    var name: String {
        switch self {
        case .hey: return "Hey?"
        case .howl: return "长啸"
        case .laugh: return "唐笑"
        case .cry: return "唐哭"
        case .kick: return "飞踢"
        case .welcome: return "欢迎"
        case .hit: return "挨揍"
        case .pet: return "摸头"
        case .idle: return "搞怪"
        case .hour: return "整点"
        case .home: return "下班"
        case .payday: return "发薪"
        case .overtime: return "加班"
        }
    }
}
enum CountdownStyle:String,Codable,CaseIterable {
    case minutes,hours,seconds,hourMinute,clock
    var label:String {
        switch self {
        case .minutes:return "分钟"
        case .hours:return "小时"
        case .seconds:return "秒"
        case .hourMinute:return "时分"
        case .clock:return "时分秒"
        }
    }
    var ticks:Bool {self == .hours || self == .seconds || self == .clock}
    func text(_ minutes:Int,second:Int,elapsed:Bool=false)->String {
        let total=max(0,minutes*60+(elapsed ? second : -second))
        switch self {
        case .minutes:return "\(minutes)分"
        case .hours:
            if total>0 && total<18 {return "<0.01时"}
            return String(format:"%.2f时",Double(total)/3600)
        case .seconds:return "\(total)秒"
        case .hourMinute:return "\(minutes/60)时\(minutes%60)分"
        case .clock:return String(format:"%02d:%02d:%02d",total/3600,total/60%60,total%60)
        }
    }
}

struct Options: Codable, Equatable {
    var salaryCents: Int? = nil
    var days100 = 2175
    var start = 9*60, end = 18*60
    var hasBreak = true
    var lunchStart = 12*60, lunchEnd = 13*60
    var weekdays: Set<Int> = [1,2,3,4,5]   // ISO weekday, Monday = 1
    var payday = 10
    // 只影响桌宠旁的小黑条。旧配置没有这两个键时显示时薪和剩余分钟。
    var minuteDisplay:Bool?=nil
    var countdownStyle:CountdownStyle?=nil
    var countdown:CountdownStyle {countdownStyle ?? .minutes}
    var pillRate:String? {
        if minuteDisplay==true {return minute.map{Formats.rate($0)+"/分"}}
        return hourly.map{Formats.rate($0)+"/时"}
    }
    var corner: Corner = .bottomRight
    var screen: UInt32? = nil
    // Optional stored keys preserve compatibility with preferences from the first build.
    var place:PetPlace?=nil
    var spacing:Double?=nil
    var edgeEnabled:Bool?=nil
    var cornerGap:Double {
        get {min(44,max(0,spacing ?? 0))}
        set {spacing=min(44,max(0,newValue))}
    }
    var autoEdge:Bool {
        get {edgeEnabled ?? true}
        set {edgeEnabled=newValue}
    }
    var alignsLeft:Bool {place.map{$0.x<0.5} ?? corner.left}
    mutating func pin(_ c:Corner) {corner=c;place=nil}
    mutating func peek(_ side:Side) {
        let y=place?.y ?? (corner.top ? 1:0)
        place=PetPlace.peek(side,y:y)
        corner=side == .left ? (y>=0.5 ? .topLeft:.bottomLeft):(y>=0.5 ? .topRight:.bottomRight)
    }
    mutating func stepOut() {
        if let p=place,let side=p.side {place=PetPlace(x:side == .left ? 0.085:0.915,y:p.y)}
    }
    var size: Double = 132
    var volume: Double = 0.34
    var sound = true
    var speech = true
    var quiet = false
    var privacy = false
    var jokes = true
    var overtimeDefault = false
    var hourReminder = true, homeReminder = true, paydayReminder = true, overtimeReminder = true
    var showInFullScreen = false
    var menuCountdown = false
    var customLook = false
    var stretch: Int { (end-start+1440)%1440 }
    var breakFrom: Int { (lunchStart-start+1440)%1440 }
    var breakTo: Int { (lunchEnd-start+1440)%1440 }
    var unpaid: Int { hasBreak ? breakTo-breakFrom : 0 }
    var minutes: Int { stretch-unpaid }
    var error: String? {
        if let s = salaryCents, !(1...99_999_999_999).contains(s) {return "请输入正数月薪，最多两位小数。"}
        guard (100...3100).contains(days100) else {return "月计薪天数应在 1 到 31 天之间。"}
        guard (1...31).contains(payday) else {return "发薪日应在 1 到 31 日之间。"}
        guard !weekdays.isEmpty, weekdays.allSatisfy({(1...7).contains($0)}) else {return "至少选一天作为工作日。"}
        guard [start,end,lunchStart,lunchEnd].allSatisfy({(0..<1440).contains($0)}) else {return "时间超出范围。"}
        guard stretch > 0 else {return "上班和下班时间不能相同。"}
        if hasBreak && !(breakFrom > 0 && breakFrom < breakTo && breakTo < stretch) {
            return "休息时段须在班次之内，结束要晚于开始。"
        }
        guard (80...220).contains(size), (0...1).contains(volume) else {return "大小或音量超出范围。"}
        return nil
    }
    var daily: Double? {
        guard let cents = salaryCents, days100 > 0 else {return nil}
        return Double(cents)/Double(days100)
    }
    var minute: Double? { daily.map { $0 / Double(max(1,minutes)) } }
    var hourly: Double? { minute.map { $0*60 } }
    var mask: Bool { privacy || quiet }
    func validWorkday(_ day: Int, key: String, log: Session) -> Bool {
        log.specialDays[key] ?? weekdays.contains(day)
    }
    func workChanged(from other: Options) -> Bool {
        start != other.start || end != other.end || weekdays != other.weekdays
    }
}

enum Formats {
    static func input(_ x: Int) -> String {
        let digits = String(format:"%02d",x%100)
        let left = String(x/100)
        return digits=="00" ? left : left+"."+(digits.last=="0" ? String(digits.dropLast()) : digits)
    }
    static func parse(_ raw:String) -> Int? {
        let s=raw.trimmingCharacters(in:.whitespacesAndNewlines).replacingOccurrences(of:"，",with:",")
        guard s.range(of: #"^(?:[0-9]{1,9}|[0-9]{1,3}(?:,[0-9]{3}){1,2})(?:\.[0-9]{1,2})?$"#,options:.regularExpression) != nil else {return nil}
        let a=s.replacingOccurrences(of:",",with:"").components(separatedBy:".")
        guard let l=Int(a[0]) else{return nil}
        let r = (a.count>1 ? a[1] : "")+"00"
        return l*100+(Int(r.prefix(2)) ?? 0)
    }
    static func money(_ x: Double, decimals: Int = 2) -> String {
        let nf=NumberFormatter()
        nf.locale=Locale(identifier:"zh_CN")
        nf.numberStyle = .decimal
        nf.roundingMode = .halfUp
        nf.minimumFractionDigits=decimals
        nf.maximumFractionDigits=decimals
        nf.usesGroupingSeparator=true
        return "¥"+(nf.string(from:NSNumber(value:x)) ?? String(format:"%.*f",decimals,x))
    }
    static func rate(_ x:Double) -> String {
        if x>0 && x<0.0001 {return "<¥0.0001"}
        return money(x,decimals:(x>0 && x<0.01) ? 4 : ((x>0 && x<0.1) ? 3 : 2))
    }
    static func time(_ value: Int) -> String {
        let v=(value%1440+1440)%1440
        return String(format:"%02d:%02d",v/60,v%60)
    }
    static func duration(_ value: Int, long: Bool = false) -> String {
        let v=max(0,value)
        let hours=long ? " 小时" : "时"
        let mins=long ? " 分钟" : "分"
        if v<60 {return "\(v)"+mins}
        return "\(v/60)"+hours + (v%60==0 ? "" : (long ? " " : "")+"\(v%60)"+mins)
    }
    static func ticker(_ v:Int) -> String {String(format:"%d:%02d",max(v,0)/60,max(v,0)%60)}
}

struct Session: Codable, Equatable {
    var specialDays: [String:Bool] = [:]
    var overtime: [String:Overtime] = [:]
    var fired = Set<String>()
    var welcomed=false
    mutating func record(_ key: String, before cutoff:String) {
        fired = Set(fired.filter {String($0.prefix(8))>=cutoff})
        fired.insert(key)
    }
    mutating func clean(_ cutoff:String) {
        specialDays = specialDays.filter{$0.key>=cutoff}
        overtime = overtime.filter{$0.key>=cutoff}
        fired = Set(fired.filter {String($0.prefix(8))>=cutoff})
    }
}
struct Overtime: Codable, Equatable {
    // nil includes a pre-armed shift and a shift currently in progress.
    var stoppedAt: Int? = nil
    var skip = 0
    var disabled = false
    func amount(_ potential: Int) -> Int {
        disabled ? 0 : max(0, min(potential,stoppedAt ?? potential)-skip)
    }
}
struct StateFile: Codable, Equatable {
    var settings=Options()
    var log=Session()
}
enum Phase: String, Equatable {case dayOff, before, working, lunch, done, extra}
struct Reading {
    let key:String, dateKey:String
    let work:Bool
    let phase: Phase
    let clock:Int, elapsed:Int, paid:Int, remaining:Int
    let extra: Int, extraPossible:Int, armed:Bool, finished:Bool
    let breakLeft:Int, nextPay:Int, actualPayday:Int
    let actual:Double?, earned:Double?, drop:Double?
    let startDate:Date, nextStart:Date
    var atPayday:Bool {nextPay==0}
    var active:Bool {phase == .working || phase == .extra}
    var dayClosed:Bool {phase == .done || phase == .extra}
    var compact: String {
        switch phase {
        case .dayOff:return "今日休息"
        case .before:return "上班 " + Formats.duration(-elapsed)
        case .working,.lunch:return "下班 " + Formats.duration(remaining)
        case .done:return finished && extra>0 ? "已收工" : "已下班"
        case .extra:return extra==0 ? "开始加班" : "加班 " + Formats.duration(extra)
        }
    }
    var payLabel:String {
        nextPay==0 ? "今天发薪" : "\(nextPay) 天后"
    }
    var badge: String {
        switch phase{
        case .dayOff:return "休息日"
        case .before:return "未上班"
        case .working:return "计薪中"
        case .lunch:return "休息中"
        case .done:return "已下班"
        case .extra:return "加班中"
        }
    }
    func salary(_ settings:Options) -> String {
        if settings.mask {return "¥ ••••"}
        return earned.map {Formats.money($0)} ?? "待设置"
    }
    func perMinute(_ settings:Options) -> String {
        if settings.mask{return "¥ ••••"}
        return settings.minute.map(Formats.rate) ?? "待设置"
    }
}

struct PayClock {
    var calendar: Calendar
    init(timeZone:TimeZone = .autoupdatingCurrent) {
        var cal=Calendar(identifier:.gregorian)
        cal.timeZone=timeZone
        calendar=cal
    }
    func id(_ date: Date) -> String {
        let x=calendar.dateComponents([.year,.month,.day],from:date)
        return String(format:"%04d%02d%02d",x.year!,x.month!,x.day!)
    }
    func day(_ date:Date,_ offset:Int)->Date {
        calendar.date(byAdding:.day,value:offset,to:calendar.startOfDay(for:date))!
    }
    func weekday(_ date:Date)->Int {(calendar.component(.weekday,from:date)+5)%7+1}
    func minute(_ date:Date)->Int {
        let t=calendar.dateComponents([.hour,.minute],from:date)
        return t.hour!*60+t.minute!
    }
    func payInfo(_ date:Date, _ requested:Int)->(days:Int,day:Int) {
        let now=calendar.startOfDay(for:date)
        var first=calendar.date(from:calendar.dateComponents([.year,.month],from:date))!
        for _ in 0...1 {
            let target=min(calendar.range(of:.day,in:.month,for:first)!.count,requested)
            let when=day(first,target-1)
            if when>=now {return (calendar.dateComponents([.day],from:now,to:when).day!,target)}
            first=calendar.date(byAdding:.month,value:1,to:first)!
        }
        return (0,requested)
    }
    func read(at now:Date, _ s:Options, _ log:Session) -> Reading {
        let clock=minute(now)
        let current=calendar.startOfDay(for:now)
        let yesterday=day(now,-1)
        let previous=id(yesterday)
        let previousWork=s.validWorkday(weekday(yesterday),key:previous,log:log)
        let yesterdayOver=log.overtime[previous]
        let running=yesterdayOver.map{!$0.disabled && $0.stoppedAt == nil} ?? s.overtimeDefault
        let prevDistance=clock+1440-s.start-s.stretch
        // Keep an active night shift on its start date. Daytime office sessions normally reset at midnight.
        let priorNight = previousWork && s.end<s.start && clock<s.start && (clock<=s.end || prevDistance<360 || (running && prevDistance<720))
        let priorExtra = previousWork && s.end>s.start && clock<s.start && yesterdayOver != nil && running && prevDistance<720
        let base = (priorNight || priorExtra) ? yesterday : current
        let key=id(base)
        let working=s.validWorkday(weekday(base),key:key,log:log)
        let t=clock-s.start+(base<current ? 1440 : 0)
        let p=min(s.stretch,max(0,t))
        let rest=s.hasBreak ? max(0,min(p,s.breakTo)-s.breakFrom) : 0
        let paid=working ? min(s.minutes,max(0,p-rest)) : 0
        let totalPossible=working ? max(0,t-s.stretch) : 0
        let overtime=log.overtime[key] ?? Overtime(disabled:!s.overtimeDefault)
        let armed=working && !overtime.disabled && overtime.stoppedAt==nil
        let finished=working && !overtime.disabled && overtime.stoppedAt != nil
        let extra=overtime.amount(totalPossible)
        let phase:Phase
        if !working {phase = .dayOff}
        else if t<0 {phase = .before}
        else if t>=s.stretch {phase = armed ? .extra : .done}
        else if s.hasBreak && (s.breakFrom..<s.breakTo).contains(t) {phase = .lunch}
        else {phase = .working}
        let pay=payInfo(now,s.payday)
        let income=s.daily.map{$0*Double(paid)/Double(max(s.minutes,1))}
        let real=s.daily.map{$0*60/Double(max(s.minutes+extra,1))}
        let loss=real.map{max(0,(s.hourly ?? 0)-$0)}
        var next=base
        for offset in 0...14 {
            next=day(base,offset)
            if (next>current || (next==current && clock<s.start)) && s.validWorkday(weekday(next),key:id(next),log:log){break}
        }
        let when=calendar.date(bySettingHour:s.start/60,minute:s.start%60,second:0,of:next) ?? next
        return Reading(key:key,dateKey:id(current),work:working,phase:phase,clock:clock,elapsed:t,paid:paid,
            remaining:working ? max(0,s.stretch-t) : 0,extra:extra,extraPossible:totalPossible,armed:armed,finished:finished,
            breakLeft:phase == .lunch ? s.breakTo-t : 0,nextPay:pay.days,actualPayday:pay.day,actual:real,earned:income,drop:loss,startDate:base,nextStart:when)
    }

    func changeOvertime(_ reading:Reading, _ s:Options, _ log:inout Session) {
        if reading.armed {
            if reading.dayClosed && reading.extraPossible>0 {
                var o=log.overtime[reading.key] ?? Overtime()
                o.stoppedAt=reading.extraPossible
                log.overtime[reading.key]=o
            } else {
                log.overtime[reading.key]=Overtime(disabled:true)
            }
        } else if var o=log.overtime[reading.key], let stop=o.stoppedAt, !o.disabled {
            o.skip += max(0,reading.extraPossible-stop)
            o.stoppedAt=nil
            log.overtime[reading.key]=o
        } else {
            log.overtime[reading.key]=Overtime()
        }
    }
}
