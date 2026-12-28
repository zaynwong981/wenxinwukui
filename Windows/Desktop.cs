using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using Forms = System.Windows.Forms;
using static WenXinWuKui.SettingsDialog;

namespace WenXinWuKui
{
    sealed class Desktop
    {
        readonly string path;
        readonly Assets art=new Assets();
        readonly Random random=new Random();
        readonly Queue<Notice> pending=new Queue<Notice>();
        readonly Stopwatch watch=Stopwatch.StartNew();
        readonly DispatcherTimer timer=new DispatcherTimer();
        readonly Window pet=Panel(), bar=Panel(), card=Panel();
        readonly Image sprite=new Image{Stretch=Stretch.Fill};
        readonly Border pill=new Border{CornerRadius=new CornerRadius(13),Padding=new Thickness(8,3,8,3)};
        readonly TextBlock caption=Label("",12);
        readonly TextBlock earned=Label("",30), rate=Label("",13), progress=Label("",13), pay=Label("",13);
        readonly Button overtime=ButtonFor("今天要加班");
        readonly Forms.NotifyIcon tray;
        readonly double scale;
        Settings s;
        Reading r;
        string pose="still", message;
        double began, expires, linger, nextBlink, nextJoke, lastRub=-9, lastMove=-9, peak;
        double now => watch.Elapsed.TotalSeconds;
        int taps, direction, turns;
        readonly DispatcherTimer click=new DispatcherTimer();
        readonly DispatcherTimer dwell=new DispatcherTimer{Interval=TimeSpan.FromSeconds(3)};
        System.Drawing.Point? hoverPoint;
        bool reminder;
        bool dragging, expanded, hidden, editing, saveFailed, closing;
        System.Drawing.Point anchor;
        System.Drawing.Point down;
        DateTime lastMinute;
        int lastSecond=-1;
        readonly bool testing;
        static readonly Brush Night=SettingsDialog.Color("#192331"), Mint=SettingsDialog.Color("#70E3C6");
        static readonly string[] antics={"cheer","kick","howl","laugh","cry","invert","catchFish","lift","jackpot","espresso","waddle","hide"};
        readonly Queue<string> bag=new Queue<string>();

        static Window Panel()=>new Window{
            WindowStyle=WindowStyle.None,AllowsTransparency=true,Background=Brushes.Transparent,
            ResizeMode=ResizeMode.NoResize,Topmost=true,ShowInTaskbar=false,ShowActivated=false,
            FontFamily=new FontFamily("Microsoft YaHei UI"),UseLayoutRounding=true
        };
        static TextBlock Label(string text,double size)=>new TextBlock{
            Text=text,FontSize=size,Foreground=Brushes.White,FontWeight=FontWeights.SemiBold,
            VerticalAlignment=VerticalAlignment.Center,TextAlignment=TextAlignment.Center
        };
        static Button ButtonFor(string text)=>new Button{
            Content=text,FontSize=12,Padding=new Thickness(9,5,9,5),Margin=new Thickness(3,0,3,0),
            Background=Mint,BorderThickness=new Thickness(0),Foreground=Night,Cursor=Cursors.Hand
        };
        public Desktop(string file,Settings settings,bool test=false)
        {
            path=file;s=settings;testing=test;
            using(var g=System.Drawing.Graphics.FromHwnd(IntPtr.Zero))scale=g.DpiX/96.0;
            r=new Reading(s,DateTime.Now);
            pet.Title="问薪无愧 · 凑凑";pet.Content=sprite;
            sprite.Cursor=Cursors.Hand;
            RenderOptions.SetBitmapScalingMode(sprite,BitmapScalingMode.HighQuality);
            bar.Title="问薪无愧 · 倒计时";bar.Content=pill;
            pill.Child=new Viewbox{Child=caption,StretchDirection=StretchDirection.DownOnly};
            bar.Cursor=Cursors.Hand;bar.MouseLeftButtonUp+=(o,e)=>Expand();
            card.Width=280;card.Height=202;card.Title="问薪无愧 · 详情";
            var body=new StackPanel{VerticalAlignment=VerticalAlignment.Center};
            var head=Label("问薪无愧     ·     今日已赚",13);head.Foreground=Mint;
            body.Children.Add(head);body.Children.Add(new Viewbox{Child=earned,Height=46,StretchDirection=StretchDirection.DownOnly});
            body.Children.Add(progress);body.Children.Add(new Viewbox{Child=rate,Height=24,StretchDirection=StretchDirection.DownOnly});
            pay.Foreground=Mint;body.Children.Add(pay);
            var row=new StackPanel{Orientation=Orientation.Horizontal,HorizontalAlignment=HorizontalAlignment.Center,Margin=new Thickness(0,12,0,0)};
            var setup=ButtonFor("设置");setup.Click+=(o,e)=>Edit();
            var close=ButtonFor("收起");close.Click+=(o,e)=>Expand();
            overtime.Click+=(o,e)=>ToggleOvertime();
            row.Children.Add(overtime);row.Children.Add(setup);row.Children.Add(close);body.Children.Add(row);
            card.Content=new Border{Background=Night,CornerRadius=new CornerRadius(18),Padding=new Thickness(12,6,12,6),Child=body};
            foreach(var win in new[]{pet,bar,card})
            {
                win.Closing+=(o,e)=>{
                    if(closing)return;
                    e.Cancel=true;expanded=false;
                    if(o!=card)hidden=true;
                    Layout();
                };
                win.MouseEnter+=(o,e)=>{linger=0;Layout();};
                win.MouseLeave+=(o,e)=>{linger=now+1.15;Layout();};
                win.MouseRightButtonUp+=(o,e)=>Menu();
                win.KeyDown+=(o,e)=>{if(e.Key==Key.Escape){expanded=false;Layout();}};
            }
            click.Tick+=(o,e)=>FinishTap();
            dwell.Tick+=(o,e)=>FinishDwell(pet.IsMouseOver && hoverPoint==Forms.Cursor.Position && OnBody(Mouse.GetPosition(sprite)));
            pet.MouseEnter+=(o,e)=>WaitForDwell(Forms.Cursor.Position);
            pet.MouseLeave+=(o,e)=>StopDwell();
            pet.MouseRightButtonDown+=(o,e)=>CancelPending();
            pet.MouseLeftButtonDown+=(o,e)=>{
                BeginTap(e.ClickCount);down=Forms.Cursor.Position;
                anchor=new System.Drawing.Point(down.X-(int)((pet.Left+pet.Width/2)*scale),down.Y-(int)((pet.Top+pet.Height/2)*scale));
                pet.CaptureMouse();};
            pet.MouseMove+=Move;
            pet.MouseLeftButtonUp+=(o,e)=>{
                if(!pet.IsMouseCaptured)return;
                bool moved=dragging;dragging=false;pet.ReleaseMouseCapture();
                if(moved){Save();Draw();Layout();return;}
                if(new Rect(pet.RenderSize).Contains(e.GetPosition(pet)))EndTap();
            };
            pet.LostMouseCapture+=(o,e)=>{if(dragging){dragging=false;Save();Layout();}};
            nextBlink=now+5;Plan();
            if(!test)
            {
                tray=new Forms.NotifyIcon{Text="问薪无愧",Icon=System.Drawing.Icon.ExtractAssociatedIcon(
                    System.Reflection.Assembly.GetExecutingAssembly().Location),Visible=true};
                tray.MouseClick+=(o,e)=>{if(e.Button==Forms.MouseButtons.Right)Menu();else{hidden=false;Expand();}};
            }
            timer.Tick+=(o,e)=>Tick();
        }
        public void Start()
        {
            Draw();Layout();Tick();timer.Start();
        }
        public void Close()
        {
            closing=true;CancelPending();timer.Stop();art.Stop();
            if(tray!=null){tray.Visible=false;tray.Dispose();}
            bar.Close();card.Close();pet.Close();
        }
        void Save()
        {
            try{s.Save(path);saveFailed=false;}
            catch(Exception ex) when(ex is IOException || ex is UnauthorizedAccessException)
            {
                if(!saveFailed)MessageBox.Show("设置没有保存，请检查本地目录的写入权限。","问薪无愧");
                saveFailed=true;
            }
        }
        void Expand(){expanded=!expanded;Layout();}
        void ToggleOvertime()
        {
            if(!r.Work) s.Overrides[r.Key]=true;
            else s.Toggle(r);
            Changed();
        }
        void Changed()
        {
            CancelPending();message=null;pending.Clear();art.Stop();
            r=new Reading(s,DateTime.Now);Save();Draw();Layout();
        }
        void Edit()
        {
            if(editing)return;
            CancelPending();editing=true;
            var dialog=new SettingsDialog(s);
            if(dialog.ShowDialog()==true)
            {
                var v=dialog.Value;
                if(s.Start!=v.Start || s.End!=v.End || s.Week!=v.Week)v.Hours.Clear();
                s=v;Changed();
            }
            editing=false;
        }
        void Menu()
        {
            if(editing)return;
            CancelPending();
            var menu=new ContextMenu{Placement=System.Windows.Controls.Primitives.PlacementMode.MousePoint,FontFamily=pet.FontFamily};
            Action<ItemsControl,string,Action> add=(parent,title,click)=>{
                var item=new MenuItem{Header=title};item.Click+=(o,e)=>click();parent.Items.Add(item);
            };
            add(menu,hidden?"重新显示桌宠":expanded?"收起详情":"展开详情",()=>{hidden=false;Expand();});
            add(menu,"设置…",Edit);
            var loc=new MenuItem{Header="屏幕位置"};menu.Items.Add(loc);
            for(int i=0;i<4;i++)
            {
                int c=i;
                add(loc,new[]{"左上","右上","左下","右下"}[i],()=>{s.X=c%2;s.Y=c/2;s.Edge=0;Changed();});
            }
            add(loc,"左边探头",()=>{s.Edge=-1;Changed();});
            add(loc,"右边探头",()=>{s.Edge=1;Changed();});
            add(loc,"从侧边出来",()=>{s.Edge=0;Changed();});
            var tricks=new MenuItem{Header="来个绝活"};menu.Items.Add(tricks);
            add(tricks,"Hey? · 愣住了",()=>Act("puzzled"));
            string[] names={"举翅","飞踢","仰天长啸","唐笑","唐哭","倒立","抓鱼","飞碟","掉金币","喝咖啡","拎包下班","躲纸箱","挨揍","摸头"};
            int n=0;
            foreach(string key in antics.Concat(new[]{"smack","snuggle"})) add(tricks,names[n++],()=>Act(key));
            menu.Items.Add(new Separator());
            add(menu,(string)overtime.Content,ToggleOvertime);
            if(r.Work)add(menu,"今天调休",()=>{s.Overrides[r.Key]=false;s.Hours.Remove(r.Key);Changed();});
            add(menu,s.Privacy?"显示金额":"隐藏金额",()=>{s.Privacy=!s.Privacy;Changed();});
            add(menu,s.Sound?"静音":"打开声音",()=>{s.Sound=!s.Sound;Changed();});
            add(menu,s.Quiet?"退出安静模式":"安静模式",()=>{s.Quiet=!s.Quiet;Changed();});
            if(!hidden)add(menu,"暂时隐藏桌宠",()=>{hidden=true;expanded=false;Changed();});
            menu.Items.Add(new Separator());
            add(menu,"退出问薪无愧",()=>{Close();Application.Current.Shutdown();});
            menu.IsOpen=true;
        }
        static double Clamp(double x,double a,double b)=>Math.Max(a,Math.Min(x,b));
        void StopDwell(){dwell.Stop();hoverPoint=null;}
        void CancelPending(){click.Stop();StopDwell();}
        void BeginTap(int count)
        {
            taps=count>1 && click.IsEnabled ? taps+1:1;
            CancelPending();
        }
        void EndTap()
        {
            if(taps==3){FinishTap();return;}
            click.Interval=TimeSpan.FromMilliseconds(Math.Min(Forms.SystemInformation.DoubleClickTime,taps==1?220:165));
            click.Start();
        }
        void FinishTap()
        {
            click.Stop();
            if(!hidden && !dragging && !closing)Act(taps==1?"puzzled":taps==2?"smack":"cry");
        }
        bool OnBody(Point p)
        {
            var bitmap=sprite.Source as BitmapSource;
            if(bitmap==null || p.X<0 || p.Y<0 || p.X>=sprite.ActualWidth || p.Y>=sprite.ActualHeight)return false;
            int x=(int)(p.X*bitmap.PixelWidth/sprite.ActualWidth);
            int y=(int)(p.Y*bitmap.PixelHeight/sprite.ActualHeight);
            var pixel=new byte[4];
            if(bitmap.Format!=PixelFormats.Bgra32 && bitmap.Format!=PixelFormats.Pbgra32)
                bitmap=new FormatConvertedBitmap(bitmap,PixelFormats.Bgra32,null,0);
            bitmap.CopyPixels(new Int32Rect(x,y,1,1),pixel,4,0);
            return pixel[3]>30;
        }
        void WaitForDwell(System.Drawing.Point p)
        {
            if(hoverPoint==p || dragging || pet.IsMouseCaptured || editing || hidden || s.Quiet ||
               closing || Forms.Control.MouseButtons!=Forms.MouseButtons.None)return;
            dwell.Stop();hoverPoint=p;dwell.Start();
        }
        void FinishDwell(bool inside)
        {
            if(!dwell.IsEnabled)return;
            dwell.Stop();
            if(inside && !dragging && !pet.IsMouseCaptured && !editing && !hidden && !s.Quiet &&
               !closing && !(reminder && message!=null) && Forms.Control.MouseButtons==Forms.MouseButtons.None)
                Act("howl");
        }
        void Move(object sender,MouseEventArgs e)
        {
            var p=Forms.Cursor.Position;
            if(pet.IsMouseCaptured && e.LeftButton==MouseButtonState.Pressed)
            {
                if(!dragging && Math.Abs(p.X-down.X)+Math.Abs(p.Y-down.Y)<5*scale)return;
                dragging=true;expanded=false;
                var screen=Forms.Screen.FromPoint(p);
                var a=screen.WorkingArea;s.Screen=screen.DeviceName;
                s.X=Clamp((p.X-anchor.X-a.Left)/(double)a.Width,0,1);s.Y=Clamp((p.Y-anchor.Y-a.Top)/(double)a.Height,0,1);
                int edge=!s.AutoEdge?0:p.X-a.Left<18*scale?-1:a.Right-p.X<18*scale?1:0;
                if(s.Edge!=edge){s.Edge=edge;Draw();}
                Layout();return;
            }
            WaitForDwell(p);
            if(now-lastRub<1.4 || e.GetPosition(pet).Y>pet.Height*.8)return;
            if(now-lastMove>0.43){turns=direction=0;peak=p.X;}
            lastMove=now;
            double dx=p.X-peak;
            if(Math.Abs(dx)<pet.Width*scale*.09)return;
            if(direction!=0 && Math.Sign(dx)!=direction)turns++;
            direction=Math.Sign(dx);peak=p.X;
            if(turns>=2)
            {
                Act(now-lastRub<4.5?"laugh":"snuggle");lastRub=now;turns=0;
            }
        }
        static void Visible(Window w,bool show)
        {
            if(show && !w.IsVisible)w.Show();
            if(!show && w.IsVisible)w.Hide();
        }
        void Layout()
        {
            if(hidden){CancelPending();pet.Hide();bar.Hide();card.Hide();return;}
            var a=(Forms.Screen.AllScreens.FirstOrDefault(d=>d.DeviceName==s.Screen)??Forms.Screen.PrimaryScreen).WorkingArea;
            double x=a.Left/scale,y=a.Top/scale,w=a.Width/scale,h=a.Height/scale;
            double z=s.Size, gap=s.Gap;
            pet.Width=s.Edge==0?z:z/2;pet.Height=z;
            pet.Left=s.Edge<0?x:s.Edge>0?x+w-pet.Width:x+Clamp(s.X*w-z/2,gap,w-z-gap);
            pet.Top=y+Clamp(s.Y*h-z/2,gap,h-z-gap);
            Visible(pet,true);
            if(dragging){bar.Hide();card.Hide();return;}
            bool hover=pet.IsMouseOver || bar.IsMouseOver;
            bool talk=!String.IsNullOrEmpty(message);
            string text=r.Pill(s,hover,testing ? 0 : DateTime.Now.Second);
            if(talk)text=message.Trim();
            if(talk && text.Length>12 && !text.Contains("\n"))
            {
                int i=text.IndexOfAny(new[]{'，','。','！','？'},3)+1;
                text=text.Insert(i>=4 && i<=12?i:text.Length/2,"\n");
            }
            caption.Text=text;caption.Foreground=talk?Night:Brushes.White;
            pill.Background=talk?SettingsDialog.Color("#FFFCF6"):Night;
            bar.Width=talk?Math.Min(168,Math.Max(96,20+text.Split('\n').Max(t=>t.Length)*12)):134;
            bar.Height=text.Contains("\n")?42:24;
            bar.Left=Clamp(pet.Left+pet.Width/2-bar.Width/2,x,x+w-bar.Width);
            bar.Top=pet.Top+z+44<=y+h?pet.Top+z:pet.Top-bar.Height;
            Visible(bar,s.Edge==0 || hover || now<linger || talk || expanded);
            if(expanded)
            {
                card.Left=Clamp(pet.Left<x+w/2?Math.Max(pet.Left+pet.Width,bar.Left+bar.Width)+6:
                    Math.Min(pet.Left,bar.Left)-card.Width-6,x,x+w-card.Width);
                card.Top=Clamp(pet.Top+z/2-card.Height/2,y,y+h-card.Height);
                earned.Text=r.Amount(s);progress.Text=r.Title+"  ·  已计薪 "+r.Paid+" 分";
                rate.Text=s.Mask?"金额已隐藏":s.Salary==0?"设置月薪后开始计薪":
                    Reading.Rate(s.Rate)+"/分   ·   实际时薪 "+Reading.Money(r.Actual);
                pay.Text=(r.PayIn==0?"今天发薪":"距发薪 "+r.PayIn+" 天")+
                    (!s.Mask && r.Drop>0?"  ·  时薪下降 "+Reading.Money(r.Drop):"");
            }
            overtime.Content=!r.Work?"今天上班":r.Armed?(r.Remaining>0?"取消加班":"结束加班"):
                r.OT.Stop.HasValue?"继续加班":r.Remaining>0?"今天要加班":"从下班起计加班";
            Visible(card,expanded);
        }
        void Draw()
        {
            double d=art.Duration(pose);
            sprite.Source=art.Frame(pose,s.Edge,d<=0?0:(now-began)/d);
        }
        void Act(string name,Notice notice=null)
        {
            pose=name;began=now;
            message=notice?.Text??art.Line(name);
            reminder=notice!=null;
            expires=now+(reminder?7:name=="puzzled"?1.4:3.6);
            if(!testing && !hidden && s.Sound && !s.Quiet)art.Play(notice?.Sound??art.Poses[name][3],s.Volume);
            Draw();Layout();timer.Interval=TimeSpan.FromMilliseconds(56);
        }
        void Plan(){nextJoke=now+random.Next(900,1201);}
        void Tick()
        {
            var time=DateTime.Now;
            var minute=time.Date.AddMinutes(time.Hour*60+time.Minute);
            if(minute!=lastMinute)
            {
                var old=lastMinute==default(DateTime)?null:r;
                lastMinute=minute;r=new Reading(s,time);
                string cutoff=Settings.Key(time.AddDays(-7));
                int removed=s.Fired.RemoveAll(k=>String.CompareOrdinal(k,cutoff)<0);
                foreach(string key in s.Hours.Keys.Where(k=>String.CompareOrdinal(k,cutoff)<0).ToArray()){s.Hours.Remove(key);removed++;}
                foreach(string key in s.Overrides.Keys.Where(k=>String.CompareOrdinal(k,cutoff)<0).ToArray()){s.Overrides.Remove(key);removed++;}
                int count=s.Fired.Count;bool first=!s.Welcomed;
                foreach(var n in Notice.Collect(s,r,old))if(!hidden)pending.Enqueue(n);
                if(first || count!=s.Fired.Count || removed>0)Save();
                Layout();
            }
            if(hidden){timer.Interval=TimeSpan.FromSeconds(1);return;}
            if(s.Ticks && bar.IsVisible && String.IsNullOrEmpty(message) && lastSecond!=time.Second)
            {
                lastSecond=time.Second;
                caption.Text=r.Pill(s,pet.IsMouseOver || bar.IsMouseOver,time.Second);
            }
            if(linger>0 && now>=linger){linger=0;Layout();}
            if(message!=null && now>=expires){message=null;Layout();}
            if(!dragging && !editing && message==null && pending.Count>0)
            {
                var n=pending.Dequeue();Act(n.Pose,n);
            }
            if(pose!="still")
            {
                if(now-began>=art.Duration(pose)){pose="still";nextBlink=now+random.Next(4,10);}
                Draw();
            }
            else if(now>=nextBlink && !dragging){pose="blink";began=now;Draw();}
            if(now>=nextJoke)
            {
                Plan();
                if(!s.Quiet && s.Antics && !editing && !dragging && !pet.IsMouseOver && message==null)
                {
                    if(bag.Count==0)foreach(var item in antics.OrderBy(_=>random.Next()))bag.Enqueue(item);
                    Act(bag.Dequeue());
                }
            }
            timer.Interval=TimeSpan.FromMilliseconds(pose=="still"?400:56);
        }
        // 仅在 --test 下把程序自己的控件合成到演示底色，不读取桌面内容。
        void Preview()
        {
            var visual=new DrawingVisual();
            using(var dc=visual.RenderOpen())
            {
                var bg=new LinearGradientBrush(System.Windows.Media.Color.FromRgb(190,218,234),
                    System.Windows.Media.Color.FromRgb(235,248,240),-35);
                dc.DrawRectangle(bg,null,new Rect(0,0,514,278));
                Action<Window,double,double> add=(win,x,y)=>{
                    win.UpdateLayout();
                    var view=(FrameworkElement)win.Content;
                    dc.DrawRectangle(new VisualBrush(view),null,new Rect(x,y,view.ActualWidth,view.ActualHeight));
                };
                add(card,34,38);add(pet,344,53);add(bar,343,196);
            }
            var bmp=new RenderTargetBitmap(1028,556,192,192,PixelFormats.Pbgra32);
            bmp.Render(visual);
            var encoder=new PngBitmapEncoder();
            encoder.Frames.Add(BitmapFrame.Create(bmp));
            using(var f=File.Create("Windows.png"))encoder.Save(f);
        }
        public void Smoke()
        {
            Start();Expand();
            timer.Stop();
            r=new Reading(s,new DateTime(2026,12,25,15,23,0));
            message=null;pose="still";Draw();Layout();
            if(earned.Text!="¥646.00" || !progress.Text.Contains("157"))throw new Exception("计薪界面");
            caption.Text=r.Pill(s,true,0);
            Preview();
            if(!card.IsVisible || !bar.IsVisible || sprite.Source==null)throw new Exception("窗口缺失");
            foreach(int edge in new[]{-1,0,1})
            {
                s.Edge=edge;Draw();Layout();pet.UpdateLayout();
                if(pet.Width!=(edge==0?s.Size:s.Size/2.0))throw new Exception("贴边宽度");
            }
            BeginTap(1);EndTap();
            if(!click.IsEnabled || click.Interval.TotalMilliseconds>220 || message!=null)throw new Exception("单击应等待连击");
            FinishTap();
            if(pose!="puzzled" || message!="Hey?")throw new Exception("单击愣住了");
            message=null;BeginTap(1);EndTap();BeginTap(2);
            if(click.IsEnabled || message!=null)throw new Exception("双击取消单击");
            EndTap();
            if(click.Interval.TotalMilliseconds>165)throw new Exception("双击等待过长");
            FinishTap();
            if(pose!="smack")throw new Exception("双击挨揍");
            BeginTap(3);EndTap();FinishTap();
            if(pose!="puzzled")throw new Exception("已结算的手势不能参与下一轮连击");
            BeginTap(1);EndTap();BeginTap(2);EndTap();BeginTap(3);EndTap();
            if(pose!="cry" || click.IsEnabled)throw new Exception("三击唐哭");
            s.Quiet=false;
            var pt=new System.Drawing.Point(100,100);
            WaitForDwell(pt);
            if(!dwell.IsEnabled || dwell.Interval!=TimeSpan.FromSeconds(3))throw new Exception("停留三秒");
            StopDwell();FinishDwell(true);
            if(pose!="cry")throw new Exception("移出取消");
            WaitForDwell(pt);FinishDwell(true);WaitForDwell(pt);
            if(pose!="howl" || dwell.IsEnabled)throw new Exception("长啸只响一次");
            Act("snuggle");s.Privacy=true;Changed();
            if(earned.Text!="••••")throw new Exception("金额遮挡");
            var dlg=new SettingsDialog(s);
            dlg.Show();dlg.UpdateLayout();dlg.Close();Close();
        }
    }
}
