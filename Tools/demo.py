#!/usr/bin/env python3
"""Build the short local demo with the final recordings. Uses no microphone or screen capture."""
from pathlib import Path
import sys,os,subprocess as sp,wave,math,struct,shutil
root=Path(__file__).resolve().parents[1]
os.chdir(root)
out=Path('.build/demo')
out.mkdir(exist_ok=True,parents=True)
Path('.work/qa/edge').mkdir(parents=True,exist_ok=True)
ff=shutil.which('ffmpeg')
if not ff:
    import imageio_ffmpeg
    ff=imageio_ffmpeg.get_ffmpeg_exe()
bin=str(out/'preview')
sp.run(['swiftc','-swift-version','5','-O','-D','MOTION_PROOF','-module-cache-path','.build/ModuleCache']+
       ['Sources/'+name+'.swift' for name in ['PayClock','Personality','Canvas','Mascot','Penguin']]+
       ['Tools/Art.swift','Tools/Preview.swift','-o',bin],check=True)
segments=sp.check_output([bin,'--parts'],text=True).strip().splitlines()
rate=48000;fps=30;step=rate//fps
dest='Preview/贴边与原声演示.mp4'
with wave.open(str(out/'audio.wav'),'wb') as w:
    w.setparams((1,2,rate,0,'NONE','not compressed'))
    frames=0
    for i,row in enumerate(segments):
        name,count=row.split()
        print(name,frames/fps,int(count)/fps,flush=True)
        frames+=int(count)
        data=b''
        if name!='none':
            with wave.open('Resources/Voice/'+name+'.wav','rb') as src:
                assert (src.getframerate(),src.getsampwidth(),src.getnchannels())==(rate,2,1)
                data=src.readframes(src.getnframes())
        peaks=[max((abs(v[0]) for v in struct.iter_unpack('<h',data[n:n+2*step])),default=0) for n in range(0,len(data),2*step)]
        (out/f'{i}.bin').write_bytes(bytes(round(255*math.sqrt(p/max(peaks))) for p in peaks) if peaks else b'')
        block=bytes(4*step*2)+data
        assert len(block)<=int(count)*step*2
        w.writeframes(block.ljust(int(count)*step*2,b'\0'))
p=sp.Popen([bin],stdout=sp.PIPE)
try:
    sp.run([ff,'-loglevel','error','-y','-f','rawvideo','-pix_fmt','rgba','-s','960x540','-r',str(fps),'-i','pipe:0','-i',str(out/'audio.wav'),'-c:v','libx264','-pix_fmt','yuv420p','-crf','16','-preset','fast','-c:a','aac','-b:a','160k','-movflags','+faststart',dest],stdin=p.stdout,check=True)
finally:p.stdout.close()
assert p.wait()==0
print(dest,frames,frames/fps)
