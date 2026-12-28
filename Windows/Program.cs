using System;
using System.IO;
using System.Linq;
using System.Threading;
using System.Windows;

namespace WenXinWuKui
{
    internal static class Program
    {
        [STAThread]
        static int Main(string[] args)
        {
            bool test=args.Length==1 && args[0]=="--test";
            using(var guard=new Mutex(true,test ? null : @"Local\WenXinWuKui",out bool first))
            {
                if(!first && !test)return 0;
                try
                {
                    var app=new Application{ShutdownMode=ShutdownMode.OnExplicitShutdown};
                    if(test){Checks.Run();app.Shutdown();return 0;}
                    string path=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                        "问薪无愧","settings.json");
                    var desktop=new Desktop(path,Settings.Load(path));
                    desktop.Start();
                    return app.Run();
                }
                catch(Exception ex)
                {
                    if(test)File.WriteAllText("test-error.txt",ex.ToString());
                    else MessageBox.Show("无法启动，已保留原设置。\n"+ex.Message,"问薪无愧");
                    return 1;
                }
            }
        }
    }

    static class Checks
    {
        static int count;
        static void Check(bool pass,string why)
        {
            if(!pass)throw new Exception(why);
            count++;
        }
        public static void Run()
        {
            var s=new Settings{Salary=20880,Welcomed=true};
            var today=new DateTime(2026,12,25);
            Reading At(int hour,int minute=0)=>new Reading(s,today.AddMinutes(hour*60+minute));
            for(int i=0;i<1440;i++)
            {
                var r=At(0,i);
                int paid=Math.Max(0,Math.Min(i-540,180))+Math.Max(0,Math.Min(i-780,300));
                Check(r.Paid==paid && r.Earned==2*paid,"分钟计薪 "+i);
            }
            Check(At(15,23).Earned==646 && At(15,23).Remaining==157,"15:23");
            var display=s.Copy();
            Check(At(14,32).Pill(display,true,0)=="💰 ¥120.00/时 · 剩208分","默认悬浮时薪");
            display.Countdown=CountdownStyle.Clock;
            Check(At(14,32).Pill(display,true,1)=="💰 ¥120.00/时 · 剩03:27:59","秒级倒计时");
            display.MinuteDisplay=true;
            Check(At(14,32).Pill(display,true,1).Contains("¥2.00/分"),"每分钟悬浮");
            display.Privacy=true;
            Check(!At(14,32).Pill(display,true,1).Contains("¥"),"隐藏金额");
            Check(Reading.Duration(CountdownStyle.Seconds,208,1)=="12479秒","总秒数");
            Check(Reading.Duration(CountdownStyle.Hours,208,0)=="3.47时","小时");
            Check(Reading.Duration(CountdownStyle.HourMinute,208,0)=="3时28分","时分");
            Check(Reading.Duration(CountdownStyle.Clock,1,59)=="00:00:01","最后一秒");
            Check(Reading.Duration(CountdownStyle.Clock,0,1,true)=="00:00:01","加班开始");
            Check(Notice.Collect(s,At(12),At(11,59)).Count==1,"午休前提醒");
            Check(Notice.Collect(s,At(13),At(12,59)).Count==0,"午休去重");
            s.Toggle(At(17));
            Check(Notice.Collect(s,At(18),At(17,59)).Count==1,"下班");
            Check(Notice.Collect(s,At(18),null).Count==0,"下班去重");
            Check(At(19).Extra==60 && Math.Round(At(19).Drop,2)==13.33m,"时薪");
            s.Toggle(At(19));s.Toggle(At(19,30));
            Check(At(20).Extra==90,"暂停");
            s.Privacy=true;
            Check(!Notice.Collect(s,At(20,30),At(20,29)).Single().Text.Contains("¥"),"加班隐私");
            Check(!Notice.Collect(s,At(11),At(10,59)).Single().Text.Contains("¥"),"整点隐私");
            s.Privacy=false;s.Quiet=true;
            Check(Notice.Collect(s,At(16),At(15,59)).Count==0,"安静模式");
            s=new Settings{Start=1320,End=360,Break=false,Payday=31};
            Check(At(26).Paid==240 && At(26).Key=="20261225","跨夜班次");
            Check(new Reading(s,new DateTime(2028,2,29)).PayIn==0,"闰月");
            Check(!At(40).Work,"周末");
            s.Overrides["20261226"]=true;Check(At(40).Work,"调休");
            var art=new Assets();
            Check(art.Poses.Count==19,"动作数");
            var effects=art.Poses.Values.Select(a=>a[3]).Distinct().ToArray();
            Check(effects.Length==8,"八段原声");
            Check(art.Poses["puzzled"][3]=="hey" && art.Poses["wave"][3]=="giggle" && art.Poses["smack"][3]=="hit" && art.Poses["howl"][3]=="howl","手势原声");
            foreach(string effect in effects)
            {
                byte[] full=Assets.Pcm(effect,100),half=Assets.Pcm(effect,50),mute=Assets.Pcm(effect,0);
                Check(full.Take(44).SequenceEqual(half.Take(44)) && full.Length==half.Length,"保留音频头和时长");
                Check(mute.Skip(44).All(b=>b==0) && full.Skip(44).Any(b=>b!=0),"静音及非空音频");
                int i=44;
                while(i<full.Length && BitConverter.ToInt16(half,i)==BitConverter.ToInt16(full,i)/2)i+=2;
                Check(i==full.Length,"原声音量");
                using(var sound=new System.Media.SoundPlayer(new MemoryStream(half)))sound.Load();
            }
            foreach(string key in art.Poses.Keys)
            {
                Check(Assets.Pcm(art.Poses[key][3],50).Length>44,"音效");
                foreach(int side in new[]{0,-1,1})
                    foreach(double f in new[]{0.0,.5,1.0})
                        Check(art.Frame(key,side,f).PixelHeight==224,"帧 "+key);
            }
            string dir=Path.Combine(Path.GetTempPath(),"wxwk-"+Guid.NewGuid().ToString("N"));
            string path=Path.Combine(dir,"settings.json");
            try
            {
                display.Save(path);
                Check(Settings.Load(path).Countdown==CountdownStyle.Clock && Settings.Load(path).MinuteDisplay,"显示偏好");
                s=new Settings{Salary=20880,Sound=false};
                s.Save(path);
                Check(Settings.Load(path).Salary==20880,"设置保存");
                new Desktop(path,s,true).Smoke();
                Check(Settings.Load(path).Privacy,"隐私持久化");
            }
            finally{if(Directory.Exists(dir))Directory.Delete(dir,true);}
            File.WriteAllText("test-ok.txt","PASS "+count+" checks, payroll, 57 sprite sheets, privacy, WPF windows and settings.");
        }
    }
}
