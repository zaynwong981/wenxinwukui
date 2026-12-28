using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Runtime.Serialization.Json;

namespace WenXinWuKui
{
    public class Overtime
    {
        public int? Stop;
        public int Skip;
        public bool Disabled;
    }

    public enum CountdownStyle { Minutes, Hours, Seconds, HourMinute, Clock }

    public class Settings
    {
        public decimal Salary, Days = 21.75m;
        public int Payday = 10, Start = 540, End = 1080, Lunch = 720, Back = 780;
        public bool Break = true, Automatic, Quiet, Privacy, Sound = true, Antics = true, AutoEdge = true;
        public bool Hour = true, Home = true, Pay = true, Extra = true, Welcomed;
        // 旧配置的默认值为每小时金额和剩余分钟。
        public bool MinuteDisplay;
        public CountdownStyle Countdown;
        public bool Ticks => Countdown==CountdownStyle.Hours || Countdown==CountdownStyle.Seconds || Countdown==CountdownStyle.Clock;
        public int Week = 31, Size = 132, Gap, Edge, Volume = 34;
        public double X = 1, Y = 1;
        public string Screen = "";
        public Dictionary<string, bool> Overrides = new Dictionary<string, bool>();
        public Dictionary<string, Overtime> Hours = new Dictionary<string, Overtime>();
        public List<string> Fired = new List<string>();
        public int Span => (End - Start + 1440) % 1440;
        public int From => (Lunch - Start + 1440) % 1440;
        public int To => (Back - Start + 1440) % 1440;
        public int Minutes => Span - (Break ? To - From : 0);
        public bool Mask => Privacy || Quiet;
        public decimal Rate => Salary / Days / Minutes;
        public Settings Copy() => (Settings)MemberwiseClone();
        public string Error()
        {
            if (Salary < 0 || Salary > 999999999.99m || Days < 1 || Days > 31 || Payday < 1 || Payday > 31)
                return "请核对月薪、计薪天数和发薪日。";
            if (Week < 1 || Week > 127) return "请至少选择一个工作日。";
            if (new[]{Start, End, Lunch, Back}.Any(t=>t<0 || t>=1440) || Span==0) return "请核对上下班时间。";
            if (Break && !(From>0 && From<To && To<Span)) return "午休起止时间须在班次内，结束晚于开始。";
            if (Size<80 || Size>220 || Gap<0 || Gap>44 || Volume<0 || Volume>100 ||
                Math.Abs((double)Edge)>1 || !(X>=0 && X<=1 && Y>=0 && Y<=1) ||
                Hours==null || Overrides==null || Fired==null) return "配置格式异常。";
            return null;
        }
        public static string Key(DateTime d) => d.ToString("yyyyMMdd", CultureInfo.InvariantCulture);
        public bool Works(DateTime d) => Overrides.TryGetValue(Key(d),out bool value) ? value :
            (Week & (1 << (((int)d.DayOfWeek+6)%7))) != 0;
        public void Toggle(Reading r)
        {
            if (r.Armed)
            {
                if (r.Possible>0) r.OT.Stop = r.Possible;
                else r.OT.Disabled=true;
            }
            else if (r.OT.Stop.HasValue && !r.OT.Disabled)
            {
                r.OT.Skip+=Math.Max(0,r.Possible-r.OT.Stop.Value);
                r.OT.Stop=null;
            }
            else r.OT = new Overtime();
            Hours[r.Key]=r.OT;
        }

        public static Settings Load(string path)
        {
            if (!File.Exists(path)) return new Settings();
            using (var f=File.OpenRead(path))
            {
                var s=(Settings)new DataContractJsonSerializer(typeof(Settings)).ReadObject(f);
                if (s==null || s.Error()!=null) throw new InvalidDataException("配置无效。");
                return s;
            }
        }
        public void Save(string path)
        {
            Directory.CreateDirectory(Path.GetDirectoryName(path));
            string tmp=path+".tmp";
            using (var f=File.Create(tmp))
                new DataContractJsonSerializer(typeof(Settings)).WriteObject(f,this);
            if (File.Exists(path)) File.Replace(tmp,path,null);
            else File.Move(tmp,path);
        }
    }

    public class Reading
    {
        public string Key, Today, Title, Short;
        public int Clock, Paid, Elapsed, Remaining, Possible, Extra, PayIn;
        public bool Work, Rest, Armed;
        public Overtime OT;
        public decimal Earned, Actual, Drop;
        public static string Money(decimal value, int digits=2) =>
            "¥"+Math.Round(value,digits,MidpointRounding.AwayFromZero).ToString("N"+digits,CultureInfo.InvariantCulture);
        public static string Rate(decimal value) => value<0.0001m ? "<¥0.0001" : Money(value,value<0.01m ? 4:value<0.1m ? 3:2);
        public static string Duration(CountdownStyle style,int minutes,int second,bool elapsed=false)
        {
            int total=Math.Max(0,minutes*60+(elapsed?second:-second));
            switch(style)
            {
                case CountdownStyle.Hours:
                    return total>0 && total<18 ? "<0.01时" : (total/3600d).ToString("F2",CultureInfo.InvariantCulture)+"时";
                case CountdownStyle.Seconds:return total+"秒";
                case CountdownStyle.HourMinute:return minutes/60+"时"+minutes%60+"分";
                case CountdownStyle.Clock:return String.Format(CultureInfo.InvariantCulture,"{0:00}:{1:00}:{2:00}",total/3600,total/60%60,total%60);
                default:return minutes+"分";
            }
        }
        public string Pill(Settings s,bool hover,int second)
        {
            bool show=hover && s.Salary>0 && !s.Mask;
            string text;
            if(!Work)text="今日休息";
            else if(Elapsed<0)text=(show?"上班":"距上班 ")+Duration(s.Countdown,-Elapsed,second);
            else if(Remaining>0)text=(show?"剩":"距下班 ")+Duration(s.Countdown,Remaining,second);
            else if(Armed)text="加班"+Duration(s.Countdown,Extra,second,true);
            else text="已下班";
            if(!show)return text;
            string rate=s.MinuteDisplay?Rate(s.Rate)+"/分":Rate(s.Salary*60/s.Days/s.Minutes)+"/时";
            return "💰 "+rate+" · "+text;
        }
        public string Amount(Settings s) => s.Mask ? "••••" : s.Salary==0 ? "待设置" : Money(Earned);
        public Reading(Settings s, DateTime now)
        {
            DateTime today=now.Date, prev=today.AddDays(-1);
            Clock=now.Hour*60+now.Minute;
            Today=Settings.Key(today);
            s.Hours.TryGetValue(Settings.Key(prev),out var yesterday);
            bool running=yesterday==null ? s.Automatic : !yesterday.Disabled && !yesterday.Stop.HasValue;
            int after=Clock+1440-s.Start-s.Span;
            bool prior=s.Works(prev) && Clock<s.Start && (s.End<s.Start ?
                (after<360 || (running && after<720)) : (yesterday!=null && running && after<720));
            DateTime day=prior?prev:today;
            Work=s.Works(day);
            Key=Settings.Key(day);
            Elapsed=Clock-s.Start+(prior ? 1440:0);
            Remaining=Work ? Math.Max(0,s.Span-Elapsed):0;
            int p=Math.Max(0,Math.Min(Elapsed,s.Span));
            Paid=Work ? p-(s.Break ? Math.Max(0,Math.Min(p,s.To)-s.From):0):0;
            Rest=s.Break && Elapsed>=s.From && Elapsed<s.To;
            Possible=Work ? Math.Max(0,Elapsed-s.Span):0;
            if (!s.Hours.TryGetValue(Key,out OT)) OT=new Overtime{Disabled=!s.Automatic};
            Armed=Work && !OT.Disabled && !OT.Stop.HasValue;
            Extra=OT.Disabled ? 0:Math.Max(0,Math.Min(Possible,OT.Stop??Possible)-OT.Skip);
            Earned=s.Salary/s.Days*Paid/s.Minutes;
            Actual=s.Salary/s.Days*60/(s.Minutes+Extra);
            Drop=Math.Max(0,s.Rate*60-Actual);
            var month=new DateTime(today.Year,today.Month,1);
            for(int i=0;i<2;i++,month=month.AddMonths(1))
            {
                PayIn=(month.AddDays(Math.Min(s.Payday,DateTime.DaysInMonth(month.Year,month.Month))-1)-today).Days;
                if(PayIn>=0) break;
            }
            Title=!Work ? "今日休息":Elapsed<0 ? "距上班 "+(-Elapsed)+" 分钟":
                Remaining>0 ? "距下班 "+Remaining+" 分钟":Armed ? "加班 "+Extra+" 分钟":"已下班";
            Short=!Work ? "休息日":Elapsed<0 ? "未上班":Rest ? "午休中":
                Remaining>0 ? "剩"+Remaining+"分":Armed ? "加班"+Extra+"分":"已下班";
        }
    }

    public class Notice
    {
        public string Pose, Text, Sound;
        public Notice(string pose,string text,string sound=null){ Pose=pose; Text=text; Sound=sound; }
        public static List<Notice> Collect(Settings s,Reading r,Reading old)
        {
            var list=new List<Notice>();
            Action<string,bool,Notice> emit=(key,enabled,n)=>{
                if(s.Fired.Contains(key)) return;
                s.Fired.Add(key);
                if(enabled && !s.Quiet) list.Add(n);
            };
            string amount=s.Mask || s.Salary==0 ? "" : (r.Key==r.Today ? "今日已赚 ":"本班已赚 ")+r.Amount(s);
            if(!s.Welcomed)
            {
                s.Welcomed=true;
                if(!s.Quiet) list.Add(new Notice("wave","咕咕嘎嘎！你上班，我数钱！","giggle"));
            }
            if(r.PayIn==0 && (r.Clock>=Math.Min(540,s.Start)||(r.Work && r.Elapsed>=0 && r.Remaining>0 && !r.Rest)))
                emit(r.Today+"-pay",s.Pay,new Notice("jackpot","发薪日！这班总算没白上。"));
            if(!r.Work) return list;
            bool recent=old!=null && old.Key==r.Key && r.Elapsed>=old.Elapsed && r.Elapsed-old.Elapsed<20;
            if(r.Remaining==0 && (r.Possible==0 || recent && old.Remaining>0))
                emit(r.Key+"-home",s.Home,new Notice("waddle","到点了。再坐就亏了！\n"+amount));
            else if(r.Armed && r.Extra>=60 && (r.Extra%60==0 || recent && r.Extra/60>old.Extra/60))
                emit(r.Key+"-extra"+r.Extra/60,s.Extra,new Notice("alarm","已加班 "+r.Extra/60+" 小时"+
                    (amount=="" ? "" : "\n时薪下降 "+Reading.Money(r.Drop)),"yelp"));
            else if(r.Elapsed>0 && r.Remaining>0 && r.Paid>0 &&
                (r.Clock%60==0 || recent && r.Clock%60<5 && old.Clock/60!=r.Clock/60) &&
                (!r.Rest || r.Elapsed==s.From) && !(s.Break && r.Elapsed==s.To && s.To-s.From>=60))
                emit(r.Key+"-hour"+r.Clock/60,s.Hour,new Notice("jackpot",amount=="" ? "又到整点，伸个懒腰。":amount));
            return list;
        }
    }
}
