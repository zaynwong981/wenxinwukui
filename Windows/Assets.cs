using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Media;
using System.Reflection;
using System.Windows;
using System.Windows.Media.Imaging;

namespace WenXinWuKui
{
    sealed class Assets
    {
        public readonly Dictionary<string,string[]> Poses;
        readonly Random random=new Random();
        SoundPlayer player;
        BitmapImage sheet;
        string loaded;
        static Stream Open(string name) => Assembly.GetExecutingAssembly().GetManifestResourceStream(name)
            ?? throw new InvalidDataException("找不到资源 "+name);
        public Assets()
        {
            using(var reader=new StreamReader(Open("poses.tsv")))
                Poses=reader.ReadToEnd().Split(new[]{'\n'},StringSplitOptions.RemoveEmptyEntries)
                    .Select(line=>line.TrimEnd('\r').Split('\t')).ToDictionary(a=>a[0]);
        }
        public string Line(string pose)
        {
            var a=Poses[pose];
            return a.Length>4 ? a[random.Next(4,a.Length)]:"";
        }
        public double Duration(string pose) => double.Parse(Poses[pose][2],CultureInfo.InvariantCulture);
        public BitmapSource Frame(string pose,int side,double fraction)
        {
            string file=(side<0?"L-":side>0?"R-":"")+pose+".png";
            int width=side==0?224:112, count=int.Parse(Poses[pose][1]);
            if(file!=loaded)
            {
                using(var stream=Open(file))
                {
                    var picture=new BitmapImage();
                    picture.BeginInit();picture.CacheOption=BitmapCacheOption.OnLoad;picture.StreamSource=stream;
                    picture.EndInit();picture.Freeze();
                    if(picture.PixelWidth!=Math.Min(8,count)*width || picture.PixelHeight!=(count+7)/8*224)
                        throw new InvalidDataException(file);
                    sheet=picture;loaded=file;
                }
            }
            int i=(int)Math.Round((count-1)*Math.Min(1,Math.Max(0,fraction)));
            var frame=new CroppedBitmap(sheet,new Int32Rect(i%8*width,i/8*224,width,224));
            frame.Freeze();return frame;
        }
        // 两端共用标准 44 字节 WAV 头的 48 kHz 单声道原声，只在内存里调整播放音量。
        public static byte[] Pcm(string effect,int volume)
        {
            using(var stream=Open(effect+".wav"))
            using(var buffer=new MemoryStream())
            {
                stream.CopyTo(buffer);
                var data=buffer.ToArray();
                if(data.Length<=44 || (data.Length&1)!=0 || BitConverter.ToInt32(data,16)!=16 ||
                   BitConverter.ToInt16(data,20)!=1 || BitConverter.ToInt16(data,22)!=1 ||
                   BitConverter.ToInt32(data,24)!=48000 || BitConverter.ToInt16(data,34)!=16 ||
                   System.Text.Encoding.ASCII.GetString(data,36,4)!="data" ||
                   BitConverter.ToInt32(data,40)!=data.Length-44) throw new InvalidDataException(effect);
                if(volume==100)return data;
                for(int i=44;i+1<data.Length;i+=2)
                {
                    int v=BitConverter.ToInt16(data,i)*volume/100;
                    data[i]=(byte)v;data[i+1]=(byte)(v>>8);
                }
                return data;
            }
        }
        public void Stop(){player?.Stop();player?.Dispose();player=null;}
        public void Play(string effect,int volume)
        {
            Stop();
            if(volume<=0)return;
            player=new SoundPlayer(new MemoryStream(Pcm(effect,volume)));
            try{player.Load();player.Play();}
            catch(System.ComponentModel.Win32Exception){ Stop(); }
            catch(InvalidOperationException){ Stop(); }
        }
    }
}
