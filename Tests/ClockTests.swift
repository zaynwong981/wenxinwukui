import Foundation
@main struct Checks {
    static var passed=0
    static func check(_ flag:@autoclosure ()->Bool,_ name:String = "",line:Int=#line){
        guard flag() else {print("FAIL \(line) \(name)");exit(1)}
        passed+=1
    }
    static func main(){
        let tz=TimeZone(identifier:"Asia/Shanghai")!
        let pay=PayClock(timeZone:tz)
        let fmt=DateFormatter()
        fmt.locale=Locale(identifier:"en_US_POSIX");fmt.dateFormat="yyyy-MM-dd HH:mm";fmt.timeZone=tz
        func date(_ t:String) ->Date {fmt.date(from:t.count==5 ? "2026-12-25 "+t : t)!}
        var s=Options()
        s.salaryCents=2088000 // 960 a day, 2 per minute
        var log=Session()
        func r(_ t:String) -> Reading {pay.read(at:date(t),s,log)}
        check(s.minutes==480);check(s.daily==960);check(s.hourly==120);check(s.minute==2)
        check(r("08:59").phase == .before && r("08:59").paid==0)
        check(r("09:00").phase == .working && r("09:00").remaining==540)
        check(r("09:01").earned==2);check(r("11:59").paid==179)
        check(r("12:00").phase == .lunch && r("12:00").paid==180)
        check(r("12:59").paid==180 && r("12:59").breakLeft==1)
        check(r("13:00").phase == .working && r("13:00").paid==180)
        check(r("17:59").paid==479 && r("17:59").remaining==1)
        check(r("18:00").phase == .done && r("18:00").earned==960)
        check(r("23:59").extra==0 && r("23:59").earned==960)
        check(r("2026-12-26 18:01").phase == .dayOff && r("2026-12-26 18:01").paid==0)
        log.specialDays["20261226"]=true
        check(r("2026-12-26 18:01").paid==480)
        log.specialDays["20261225"]=false;check(r("10:03").phase == .dayOff)
        log.specialDays.removeAll()
        let a=r("18:42");pay.changeOvertime(a,s,&log)
        check(r("19:00").phase == .extra && r("19:00").extra==60)
        check(abs((r("19:00").drop ?? 0)-13.33333333)<0.0001)
        check(r("20:00").actual==96 && r("20:00").earned==960)
        let b=r("19:00");pay.changeOvertime(b,s,&log)
        check(r("21:00").extra==60 && r("21:00").finished)
        let c=r("21:00");pay.changeOvertime(c,s,&log)
        check(r("21:15").extra==75)
        check(r("2026-12-26 00:15").extra==255)
        check(r("2026-12-26 10:00").phase == .dayOff)
        log=Session()
        s.payday=31
        check(r("2027-02-28 10:00").atPayday)
        check(r("2028-02-28 10:00").nextPay==1)
        check(r("2028-02-29 16:00").atPayday)
        check(r("2026-12-01 10:00").nextPay==30)
        s.payday=1;check(r("2026-12-31 23:59").nextPay==1)
        s.start=22*60;s.end=6*60;s.lunchStart=23*60+30;s.lunchEnd=30
        check(s.error==nil && s.minutes==420)
        check(r("2026-12-26 00:00").phase == .lunch && r("2026-12-26 00:00").paid==90)
        check(r("2026-12-26 00:31").paid==91)
        check(r("2026-12-26 05:59").remaining==1)
        check(r("2026-12-26 06:00").earned==960)
        check(r("2026-12-26 06:15").key=="20261225")
        s.lunchStart=180;s.lunchEnd=150;check(s.error != nil)
        s.hasBreak=false;check(s.minutes==480 && s.error==nil);s.start=s.end;check(s.error != nil)
        s=Options()
        s.salaryCents=1234567
        check(Formats.money(r("18:00").earned!)=="¥567.62")
        check(Formats.parse("9,876.54")==987654);check(Formats.parse("21.75")==2175)
        check(Formats.parse("0.001")==nil && Formats.parse("1,2")==nil && Formats.parse("-1")==nil)
        check(Formats.parse("123.4")==12340 && Formats.parse("1e3")==nil)
        check(Formats.input(10)=="0.1" && Formats.input(2025)=="20.25")
        check(Formats.rate(0.00001)=="<¥0.0001")
        s.payday=25
        var f=StateFile(settings:s)
        func events(_ t:String,from prev:String?=nil)->[Cue] {
            Reminders.collect(at:date(t),previous:prev.map(date),clock:pay,file:&f).map{$0.cue}
        }
        check(events("08:00")==[.welcome]);check(events("09:00")==[.payday])
        check(events("09:01").isEmpty);check(events("10:00")==[.hour]);check(events("10:00").isEmpty)
        check(events("11:02",from:"10:59")==[.hour])
        check(events("12:00")==[.hour]);check(events("13:00").isEmpty)
        check(events("14:00")==[.hour])
        check(events("18:00",from:"17:59")==[.home]);check(events("18:00").isEmpty)
        check(events("19:00").isEmpty)
        f.settings.overtimeDefault=true
        check(events("19:00")==[.overtime]);check(events("19:00").isEmpty)
        check(events("20:02",from:"19:58")==[.overtime])
        f.settings.quiet=true;check(events("21:00").isEmpty);f.settings.quiet=false
        check(events("21:00").isEmpty)
        check(events("22:35",from:"21:02").isEmpty)
        check(events("2026-12-26 18:00").isEmpty)
        s.privacy=true;check(!r("18:00").salary(s).contains("567"))
        check(!Persona.reminder(.hour,r("18:00"),s,variant:0).line.contains("¥"))
        var gesture=Rub()
        let samples=[0.24,0.34,0.55,0.71,0.59,0.44,0.28,0.35,0.43,0.58]
        func detected(_ samples:[Double],_ step:Double)->Int {
            gesture=Rub();var n=0
            for(i,x)in samples.enumerated(){if gesture.sample(x:x,y:0.3,time:Double(i)*step){n+=1}}
            return n
        }
        check(detected(samples,0.05)==1);check(detected(samples,0.6)==0)
        check(detected([0.1,0.32,0.42,0.55,0.67,0.84],0.03)==0)
        check(detected([0.2,0.24,0.23,0.21,0.24,0.20],0.02)==0)
        var bag=SurpriseBag(),prev:Pose?
        for _ in 0..<50 {
            var set=Set<String>()
            for _ in Pose.antics {
                bag.plan(after:15)
                let p=bag.take()
                check((915...1215).contains(bag.next));check(prev != p)
                prev=p
                set.insert(p.rawValue)
            }
            check(set.count==Pose.antics.count)
        }
        for start in [0, 37, 240, 537, 720, 1229, 1423] {
            s=Options();s.salaryCents=1257000;s.weekdays=Set(1...7)
            s.start=start;s.end=(start+540)%1440;s.lunchStart=(start+180)%1440;s.lunchEnd=(start+240)%1440
            check(s.error==nil)
            var last=0
            for t in 0...540 {
                let d=date("00:00").addingTimeInterval(Double(start+t)*60)
                let z=pay.read(at:d,s,Session())
                check(z.paid>=last && z.paid-last<=1 && z.remaining==540-t && z.key=="20261225","\(start) \(t)")
                last=z.paid
            }
            check(last==480)
        }
        // A saved first-release document has none of the new keys.
        var old=Options()
        old.salaryCents=2088000;old.corner = .topLeft;old.size=102
        old.payday=17;old.privacy=true;old.volume=0.22;old.overtimeDefault=true
        var oldFile=StateFile(settings:old)
        oldFile.log.welcomed=true;oldFile.log.fired.insert("20261225-pay")
        let legacy=try! JSONEncoder().encode(oldFile)
        let legacyString=String(data:legacy,encoding:.utf8)!
        check(!legacyString.contains("\"place\"") && !legacyString.contains("\"spacing\"") && !legacyString.contains("\"edgeEnabled\""))
        var loaded=try! JSONDecoder().decode(StateFile.self,from:legacy)
        check(loaded==oldFile && loaded.settings.autoEdge && loaded.settings.cornerGap==0)
        loaded.settings.peek(.left);check(loaded.settings.place?.side == .left)
        loaded.settings.stepOut();check(loaded.settings.place?.side == nil && loaded.settings.alignsLeft)
        loaded.settings.pin(.bottomRight);check(loaded.settings.place == nil && !loaded.settings.alignsLeft)
        loaded.settings.cornerGap=39;loaded.settings.autoEdge=false
        loaded.settings.place=PetPlace(x:0.278,y:0.713)
        let roundtrip=try! JSONDecoder().decode(StateFile.self,from:JSONEncoder().encode(loaded))
        check(roundtrip==loaded && loaded.log==oldFile.log && loaded.settings.salaryCents==old.salaryCents)
        check(loaded.settings.pillRate=="¥120.00/时" && loaded.settings.countdown == .minutes)
        var display=loaded.settings
        display.minuteDisplay=true;display.countdownStyle = .clock
        check(display.pillRate=="¥2.00/分")
        let after=try! JSONDecoder().decode(Options.self,from:JSONEncoder().encode(display))
        check(after==display && after.countdown == .clock)
        check(CountdownStyle.hours.text(208,second:0)=="3.47时")
        check(CountdownStyle.hourMinute.text(208,second:0)=="3时28分")
        check(CountdownStyle.minutes.text(208,second:59)=="208分")
        check(CountdownStyle.seconds.text(208,second:1)=="12479秒")
        check(CountdownStyle.clock.text(208,second:1)=="03:27:59")
        check(CountdownStyle.clock.text(1,second:59)=="00:00:01")
        check(CountdownStyle.clock.text(0,second:1,elapsed:true)=="00:00:01")
        display.salaryCents=1234567;display.minuteDisplay=false
        check(display.pillRate=="¥70.95/时")
        var reactions=Reactions()
        check(Persona.greeting().pose == .wave && Persona.greeting().soundKey=="giggle")
        check(Persona.sample(.hey).pose == .puzzled)
        check(Persona.sample(.hey).soundKey=="hey")
        check(Persona.interactive(.puzzled).line=="Hey?")
        for (pose,key) in [(Pose.puzzled,"hey"),(.smack,"hit"),(.cry,"cry"),(.howl,"howl")] {
            check(Persona.interactive(reactions.receive(pose,at:1)).soundKey==key)
        }
        check(reactions.receive(.snuggle,at:6) == .snuggle)
        check(reactions.receive(.snuggle,at:8.1) == .laugh)
        check(reactions.receive(.snuggle,at:10.7) == .snuggle)
        check(reactions.receive(.snuggle,at:15.4) == .snuggle)
        for p in [Pose.howl,.smack,.laugh,.cry,.snuggle,.kick] {
            let m=Persona.interactive(p)
            check(Persona.sample(m.cue).pose==p && m.soundKey==Persona.sample(m.cue).soundKey)
        }
        print("PASS · \(passed) assertions · shifts, breaks, payroll dates, overtime, alerts, privacy, gestures and 50 shuffled rounds.")
    }
}
