import Foundation

enum Pose: String, CaseIterable {
    case still, blink, wave, smack, snuggle, invert, catchFish, lift, jackpot, espresso, waddle, hide, alarm, cheer, kick, howl, laugh, cry
    static let antics:[Pose] = [.cheer,.kick,.howl,.laugh,.cry,.invert,.catchFish,.lift,.jackpot,.espresso,.waddle,.hide]
    var seconds: Double {
        switch self {
        case .still:return 0
        case .blink:return 0.32
        case .wave:return 2.0
        case .smack:return 1.35
        case .snuggle:return 2.05
        case .invert:return 3.6
        case .catchFish:return 3.7
        case .lift:return 4.1
        case .jackpot:return 3.0
        case .espresso:return 3.45
        case .waddle:return 2.8
        case .hide:return 4
        case .alarm:return 2.0
        case .cheer:return 3.1
        case .kick:return 1.9
        case .howl:return 4.1
        case .laugh:return 2.35
        case .cry:return 5.65
        }
    }
    var effect:String {
        switch self {
        case .howl:return "howl"
        case .cry:return "cry"
        case .smack:return "hit"
        case .snuggle,.espresso,.jackpot,.wave:return "giggle"
        case .laugh,.cheer:return "laugh"
        case .lift,.kick,.invert:return "yelp"
        default:return "gaga"
        }
    }
    var event:Cue {
        switch self {
        case .smack:return .hit
        case .snuggle:return .pet
        case .howl:return .howl
        case .laugh:return .laugh
        case .cry:return .cry
        case .kick:return .kick
        default:return .idle
        }
    }
}

struct Message:Equatable {
    var cue:Cue
    var pose:Pose
    var line:String
    var caption:String = ""
    var length:TimeInterval = 5
    var important:Bool = false
    var soundKey:String {cue == .overtime ? "yelp":pose.effect}
}

struct Persona {
    static let lines:[Pose:[String]] = [
        .laugh:["嘻嘻，刚才那严肃劲儿装得挺像。","憋不住了。谁挑下班前开会的？","我没笑你，真的。噗。"],
        .cry:["呜哇！我都下班了，怎么还要挨打！","你才是凑企鹅！我只是路过的！","我哭两声。你帮我看着点老板。"],
        .howl:["咕咕嘎嘎！谁把周五调成周一了！","让我嚎两嗓子，替你把班味散了。","你说什么？这个会还有下半场？"],
        .kick:["刚刚飞过去的是我，还是你的工资？","把临时需求踢到下个季度。","看脚！这脚是踢给加班的。"],
        .cheer:["咕咕嘎嘎！这分钟也算钱！","举手，今天谁要准点走？","让我伸个懒腰。你也伸一个！"],
        .smack:["你干嘛呀！我又不是那个破需求！","工伤！证鹅就是我自己。","哎哟！这下算带薪挨揍。","轻点，脑子里全是你的工资。","有这手速，怎么不去抢下班？","鼠标放下，有薪好商量。","怎么又是我？去戳那个表格！"],
        .snuggle:["哎，别停呀。再往左边一点点。","摸完这边，那边也要。","嗯……这算带薪做头疗。","停！再摸就得给你发好人卡了。","手挺暖，借我孵个周末。","舒服。这个需求我批了。"],
        .invert:["倒过来想，今天又少上一天班。","倒着上班，工资能翻倍吗？","我在给脑子腾点内存。"],
        .catchFish:["你上班还摸鱼？带我一个！","嘘，这条鱼也在领工资。","捞到了！今天的电子榨菜。"],
        .lift:["来接我的？捎上我同事！","外星人问咱们双休吗，我没敢答。","申请去火星出差。只买单程。"],
        .jackpot:["哗啦！这是你这一分钟的战利品。","别动，天花板掉工资了。","存一枚，离赎回周一又近了一步。"],
        .espresso:["我喝两口，你假装清醒。","咖啡先上岗，灵魂晚点到。","刚续的命，别全花在开会上。"],
        .waddle:["提前练习下班，别到点脚生。","我去打听一下，谁又改需求了？","腿短怎么了？我下班比谁都快。"],
        .hide:["有人找我，就说我去开会了。","纸箱里信号差，收不到新需求。","这叫工位隐身术，包教不包会。"]
    ]
    static func greeting() -> Message {
        Message(cue:.welcome,pose:.wave,line:"咕咕嘎嘎！你上班，我数钱！",caption:"戳一下，或者摸摸头。",length:9,important:true)
    }
    static func interactive(_ pose:Pose, variant:Int = 0) -> Message {
        let lines=lines[pose] ?? ["工资到账前，我先站个岗。"]
        return Message(cue:pose.event,pose:pose,
                       line:lines[variant % lines.count],length:Pose.antics.contains(pose) ? max(pose.seconds+0.2,4.3):3.4)
    }
    static func sample(_ cue:Cue) -> Message {
        let poses:[Cue:Pose]=[.howl:.howl,.laugh:.laugh,.cry:.cry,.kick:.kick,.welcome:.wave,.hit:.smack,.pet:.snuggle,.idle:.catchFish,.hour:.jackpot,.home:.waddle,.payday:.jackpot,.overtime:.alarm]
        return Message(cue:cue,pose:poses[cue] ?? .wave,line:cue.name)
    }
    static func reminder(_ cue:Cue, _ r:Reading, _ s:Options, variant:Int) -> Message {
        let amount = s.mask || s.salaryCents == nil ? nil : r.salary(s)
        let earned=r.key==r.dateKey ? "今日已赚":"本班已赚"
        func pick(_ choices:[String]) -> String {choices[variant % choices.count]}
        switch cue {
        case .hour:
            return Message(cue:cue,pose:.jackpot,
                line:amount.map{"\(earned) \($0)"} ?? "又到整点，伸个懒腰。",
                caption:pick(["钱包在努力，你眨眨眼。","给肩膀也放两分钟假吧。","嘘，这一分钟也算哦。","接杯水去，我替你盯着钱。"]),length:7,important:true)
        case .home:
            return Message(cue:cue,pose:.waddle,line:pick(["下班！腿长的先走，我垫后。","到点了。再坐就亏了！","点到了，工牌也想回家。"]),
                caption:(amount.map{"\(earned) \($0)"} ?? "今天辛苦啦") + (r.armed ? " · 正在计加班" : " · 可在详情计加班"),length:15,important:true)
        case .payday:
            return Message(cue:cue,pose:.jackpot,line:pick(["发薪日！这班总算没白上。","坚持到今天，钱包该吃顿好的了！","发薪日到！打工人，挺住了。"]),
                caption:"今天是约定发薪日，记得查收。",length:9,important:true)
        case .overtime:
            let h=max(1,r.extra/60)
            let delta = !s.mask ? r.drop.map{Formats.money($0)} : nil
            let rate = !s.mask ? r.actual.map{Formats.money($0)} : nil
            return Message(cue:cue,pose:.alarm,
                line:"加班 \(h) 小时" + (delta.map{"，时薪少了 \($0)"} ?? "了！"),
                caption:rate.map{"现在 \($0)/时，撤？"} ?? "我去按电梯，撤？",length:11,important:true)
        default:return greeting()
        }
    }
}

// Called on calendar boundaries, clock changes and resume. Persist keys, never replay a backlog.
struct Reminders {
    static func collect(at date:Date, previous:Date?, clock:PayClock, file:inout StateFile) -> [Message] {
        let s=file.settings, r=clock.read(at:date,s,file.log)
        let cutoff=clock.id(clock.day(date,-7))
        file.log.clean(cutoff)
        let variant = clock.calendar.component(.day,from:date)+(r.clock/60)
        var result=[Message]()
        func emit(_ cue:Cue, _ key:String, _ enabled:Bool=true) {
            if file.log.fired.contains(key) {return}
            file.log.record(key,before:cutoff)
            guard enabled, !s.quiet else {return}
            result.append(Persona.reminder(cue,r,s,variant:variant))
        }
        if !file.log.welcomed {
            file.log.welcomed=true
            if !s.quiet {result.append(Persona.greeting())}
        }
        if r.atPayday && (r.clock>=min(9*60,s.start) || r.active) {
            emit(.payday,r.dateKey+"-pay",s.paydayReminder)
        }
        if !r.work {return result}
        let recent=previous.map{date.timeIntervalSince($0) >= 0 && date.timeIntervalSince($0)<1200} ?? false
        let prior=previous.map{clock.read(at:$0,s,file.log)}
        let same=recent && prior?.key==r.key
        let justEnded=r.dayClosed && (r.extraPossible==0 || (same && (prior?.remaining ?? 0)>0))
        if justEnded {
            emit(.home,r.key+"-end",s.homeReminder)
        } else if r.phase == .extra && r.extra>=60 {
            let n=r.extra/60
            if r.extra%60==0 || (same && (prior?.extra ?? 0)/60<n) {
                emit(.overtime,r.key+"-extra-\(n)",s.overtimeReminder)
            }
        } else if r.elapsed>0 && r.elapsed<s.stretch && r.paid>0 {
            let hourKey=r.key+"-hour-\(r.elapsed/60)-\(r.clock/60)"
            let justBreak=s.hasBreak && r.elapsed==s.breakFrom
            let fromBreak=s.hasBreak && r.elapsed==s.breakTo
            let crossing=(r.clock%60==0 || (same && prior!.clock/60 != r.clock/60 && r.clock%60<5))
            let previousHourPaid = max(0, r.elapsed-60) - (s.hasBreak ? max(0,min(r.elapsed-60,s.breakTo)-s.breakFrom) : 0)
            if crossing && (r.phase == .working || justBreak) && (!fromBreak || r.paid>previousHourPaid) {
                emit(.hour,hourKey,s.hourReminder)
            }
        }
        return result
    }
}

// Horizontal oscillation inside the pet. A diagonal pass, tiny jitter or a slow visit is not a rub.
struct Rub {
    var lastX:Double?
    var lastTime:Double = -.infinity
    var direction=0, turns=0
    var travel:Double=0
    var peak:Double=0
    var began:Double=0
    var lastAction:Double = -.infinity
    mutating func clear(){lastX=nil;direction=0;turns=0;travel=0}
    mutating func sample(x:Double, y:Double, time:Double) -> Bool {
        guard (0.05...0.96).contains(x), (0.05...0.84).contains(y), time-lastAction>1.4 else {clear();return false}
        if time-lastTime>0.43 || time-began>1.25 {clear()}
        lastTime=time
        guard let last=lastX else {lastX=x;peak=x;began=time;return false}
        let dx=x-last
        guard abs(dx)>0.005 else{return false}
        lastX=x;travel+=abs(dx)
        let next=dx>0 ? 1 : -1
        if next==direction || direction==0 {direction=next;peak=x}
        else if abs(x-peak)>=0.095 {direction=next;turns+=1;peak=x}
        if turns>=2 && travel>=0.50 {
            clear();lastAction=time;return true
        }
        return false
    }
}
struct SurpriseBag {
    var bag=[Pose]()
    var previous:Pose?
    var next:TimeInterval=0
    mutating func plan(after time:TimeInterval) {
        next=time+Double.random(in:900...1200)
    }
    mutating func take() -> Pose {
        if bag.isEmpty {
            bag=Pose.antics.shuffled()
            if bag.last==previous {bag.swapAt(0,bag.count-1)}
        }
        let choice=bag.removeLast()
        previous=choice
        return choice
    }
}


// Direct touch only. Previews, reminder animations and the random rotation never add taps.
struct Reactions {
    private var last:Pose?
    private var lastTime:TimeInterval = -.infinity
    private var n=0
    mutating func receive(_ pose:Pose,at t:TimeInterval)->Pose {
        let window=pose == .snuggle ? 4.5:1.1
        if last != pose || t-lastTime>window || t<lastTime {n=0}
        lastTime=t;last=pose;n+=1
        if pose == .smack && n>=3 {n=0;return .cry}
        if pose == .snuggle && n>=2 {n=0;return .laugh}
        return pose
    }
}
