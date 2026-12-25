using System;
using System.Globalization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Linq;

namespace WenXinWuKui
{
    // 设置窗只编辑副本，取消时不改动正在计薪的班次。
    sealed class SettingsDialog : Window
    {
        public Settings Value;
        StackPanel page;
        readonly TabControl tabs=new TabControl{BorderThickness=new Thickness(0)};
        public static Brush Color(string code) => (Brush)new BrushConverter().ConvertFromString(code);
        static Thickness Space(double x,double y)=>new Thickness(x,y,x,y);
        void Tab(string text)
        {
            page=new StackPanel{Margin=Space(12,8)};
            tabs.Items.Add(new TabItem{Header=text,Content=page,Padding=Space(16,8)});
        }
        T Row<T>(string label,T field) where T:FrameworkElement
        {
            var row=new DockPanel{Margin=Space(0,6)};
            row.Children.Add(new TextBlock{Text=label,VerticalAlignment=VerticalAlignment.Center,Width=150});
            row.Children.Add(field); page.Children.Add(row);
            return field;
        }
        TextBox Field(string title,string value) => Row(title,new TextBox{Text=value,Padding=Space(7,4)});
        CheckBox Toggle(string title,bool value)
        {
            var box=new CheckBox{Content=title,IsChecked=value,Margin=Space(0,7)};
            page.Children.Add(box);
            return box;
        }
        static string Clock(int time)=>String.Format("{0:00}:{1:00}",time/60,time%60);
        static int Parse(TextBox box)
        {
            if(!DateTime.TryParseExact(box.Text.Trim(),new[]{"H:mm","HH:mm"},CultureInfo.InvariantCulture,DateTimeStyles.None,out var t))
                throw new FormatException();
            return t.Hour*60+t.Minute;
        }
        static decimal Number(string raw)
        {
            if(!decimal.TryParse(raw,NumberStyles.AllowDecimalPoint,CultureInfo.InvariantCulture,out decimal n) ||
               n!=Math.Round(n,2)) throw new FormatException();
            return n;
        }
        public SettingsDialog(Settings s)
        {
            Value=s.Copy();
            Title="问薪无愧 · 设置"; Width=458; Height=598;
            MaxHeight=SystemParameters.WorkArea.Height;
            WindowStartupLocation=WindowStartupLocation.CenterScreen;
            ResizeMode=ResizeMode.NoResize;
            Topmost=true; Background=Brushes.White; Foreground=Color("#172638");
            FontFamily=new FontFamily("Microsoft YaHei UI"); FontSize=14;
            var stack=new StackPanel{Margin=new Thickness(22,16,22,14)};
            Content=new ScrollViewer{Content=stack,VerticalScrollBarVisibility=ScrollBarVisibility.Auto};
            stack.Children.Add(new TextBlock{Text="问薪无愧",FontSize=25,FontWeight=FontWeights.Bold});
            stack.Children.Add(new TextBlock{Text="你上班，我数钱。月薪只保存在本机。",Foreground=Brushes.SlateGray,Margin=new Thickness(0,4,0,16)});
            stack.Children.Add(tabs);
            Tab("计薪与班次");
            var salary=Row("固定月薪（可空）",new PasswordBox{Padding=Space(7,4),Password=s.Salary==0 ? "":s.Salary.ToString(CultureInfo.InvariantCulture)});
            var days=Field("月计薪天数",s.Days.ToString(CultureInfo.InvariantCulture));
            var payday=Field("每月发薪日",s.Payday.ToString());
            var start=Field("上班时间",Clock(s.Start)); var end=Field("下班时间",Clock(s.End));
            var rest=Toggle("扣除休息时间",s.Break);
            var lunch=Field("休息开始",Clock(s.Lunch)); var back=Field("休息结束",Clock(s.Back));
            var week=new WrapPanel{Margin=Space(0,8)};
            var boxes="一二三四五六日".Select((letter,i)=>new CheckBox{Content=letter.ToString(),
                IsChecked=(s.Week&(1<<i))!=0,Margin=Space(6,2)}).ToArray();
            foreach(var b in boxes) week.Children.Add(b);
            page.Children.Add(week);
            Tab("桌宠与声音");
            var unit=Row("悬浮金额",new ComboBox{ItemsSource=new[]{"每小时","每分钟"},SelectedIndex=s.MinuteDisplay?1:0,Padding=Space(6,4)});
            var countdown=Row("倒计时",new ComboBox{ItemsSource=new[]{"分钟","小时","秒","时分","时分秒"},
                SelectedIndex=(int)s.Countdown,Padding=Space(6,4)});
            var size=Field("大小（80–220）",s.Size.ToString());
            var gap=Field("角落边距（0–44）",s.Gap.ToString());
            var edge=Toggle("拖到左右边缘时半藏",s.AutoEdge);
            var hide=Toggle("隐藏全部金额",s.Privacy);
            var quiet=Toggle("安静模式",s.Quiet);
            var sound=Toggle("互动音效与提醒声音",s.Sound);
            var volume=Row("音量",new Slider{Minimum=0,Maximum=100,Value=s.Volume});
            var jokes=Toggle("每隔 15 到 20 分钟随机搞怪",s.Antics);
            Tab("提醒");
            var hour=Toggle("整点提醒已赚金额",s.Hour);
            var home=Toggle("到点提醒下班",s.Home);
            var pay=Toggle("发薪日提醒",s.Pay);
            var overtime=Toggle("加班每满一小时提醒时薪变化",s.Extra);
            var auto=Toggle("工作日下班后自动计加班",s.Automatic);
            var footer=new StackPanel{Orientation=Orientation.Horizontal,HorizontalAlignment=HorizontalAlignment.Right,Margin=Space(0,8)};
            var cancel=new Button{Content="取消",IsCancel=true,Padding=Space(20,6),Margin=Space(6,0)};
            var ok=new Button{Content="保存",IsDefault=true,Padding=Space(20,6),Background=Color("#087B67"),Foreground=Brushes.White};
            footer.Children.Add(cancel);footer.Children.Add(ok);stack.Children.Add(footer);
            ok.Click+=(sender,e)=>{
                var v=Value;
                try {
                    v.Salary=String.IsNullOrWhiteSpace(salary.Password)?0:Number(salary.Password.Trim());
                    v.Days=Number(days.Text.Trim()); v.Payday=int.Parse(payday.Text);
                    v.Start=Parse(start); v.End=Parse(end); v.Break=rest.IsChecked==true;
                    v.Lunch=Parse(lunch); v.Back=Parse(back);
                    v.Week=boxes.Select((b,i)=>b.IsChecked==true ? 1<<i:0).Sum();
                    v.MinuteDisplay=unit.SelectedIndex==1;
                    v.Countdown=(CountdownStyle)countdown.SelectedIndex;
                    v.Size=int.Parse(size.Text); v.Gap=int.Parse(gap.Text);
                    v.AutoEdge=edge.IsChecked==true;v.Sound=sound.IsChecked==true;v.Volume=(int)volume.Value;
                    v.Privacy=hide.IsChecked==true;v.Quiet=quiet.IsChecked==true;v.Antics=jokes.IsChecked==true;
                    v.Hour=hour.IsChecked==true;v.Home=home.IsChecked==true;v.Pay=pay.IsChecked==true;
                    v.Extra=overtime.IsChecked==true;v.Automatic=auto.IsChecked==true;
                    if(v.Error()!=null){ MessageBox.Show(this,v.Error(),Title); return; }
                    DialogResult=true;
                } catch(Exception ex) when(ex is FormatException || ex is OverflowException){
                    MessageBox.Show(this,"请使用 09:00 格式填写时间。月薪与天数最多两位小数，其余数字请填整数。",Title);
                }
            };
        }
    }
}
