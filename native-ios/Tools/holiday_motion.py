"""Composite periodic light, snow and fire passes. Argument: ffmpeg executable."""
import sys, numpy as np, subprocess as sp, pathlib,json,time
ff=sys.argv[1];cache=pathlib.Path('../work/rooms');out=pathlib.Path('native-ios/Resources/Holiday')
def run(*args):return sp.check_output([ff,'-y','-loglevel','error',*map(str,args)])
for name in sys.argv[2:] or 'fireplace classic modern scandinavian loft library pastel observatory'.split():
 spec=json.loads((cache/(name+'.json')).read_text())
 base=np.frombuffer(run('-i',cache/(name+'.png'),'-f','rawvideo','-pix_fmt','rgb24','-'),np.uint8).reshape(1920,1080,3)
 rng=np.random.default_rng(219)
 (x0,y0),(x1,y1)=spec['window'];fx,fy=spec['fire']
 snow=rng.random((160,3));X,Y=np.meshgrid(np.arange(-118,118),np.arange(190,-30,-1));a=X.astype('f');h=Y.astype('f')
 def frame(k):
  u=k/120;t=u*np.pi*2
  im=base.copy()
  for x,y,r in snow:
   xx=int(x0+((x+.022*np.sin(t*2+y*24))%1)*(x1-x0));yy=int(y0+((y+u*(1+int(2*r)))%1)*(y1-y0))
   if 7<xx<1073 and abs(xx-(x1+x0)/2)>11 and x0+10<xx<x1-12 and y0+4<yy<y1-4:
    p=im[yy-1:yy+2,xx-1:xx+2];p[:]=p+(234.-p)*np.array([[.06,.28,.06],[.26,.86,.26],[.06,.28,.06]])[:,:,None]*(.4+.6*r)
  for j,(x,y) in enumerate(spec['lights']):
   if 21<x<1059:
    glow=(.58+.36*np.cos(t*(1+j%4)+j*2.4))*np.exp(-(a[90:130,98:138]**2+(h[90:130,98:138]-80)**2)/98)
    p=im[y-20:y+20,x-20:x+20];p[:]=np.minimum(255,p+glow[:,:,None]*[74,38,10])
  flame=np.zeros_like(a)
  for j in range(9):
   ht=81+35*np.sin(t*(4+j)+j)+19*np.cos(t*13+2*j)
   curve=a-(j-4)*21-(4+h*.09)*np.sin(t*(7+j%4)-h*.048+j*3)
   amp=np.maximum(0,1-h/ht)
   flame+=amp*np.exp(-(curve/(2+amp*15))**2)
  flame*=np.clip((h+13)/25,0,1)
  warm=np.exp(-(a*a+(h-36)**2)/9100)*(.87+.13*np.cos(7*t))
  p=im[fy-190:fy+30,fx-118:fx+118]
  p[:]=np.clip(p+flame[:,:,None]*[340,141,33]+warm[:,:,None]*[52,21,4],0,255)
  return im
 assert np.max(np.abs(frame(120).astype(int)-frame(0)))<=1
 p=sp.Popen([ff,'-y','-loglevel','error','-f','rawvideo','-s','1080x1920','-pix_fmt','rgb24','-r','24','-i','-','-an','-c:v','h264_nvenc','-preset','p5','-cq','19','-b:v','0','-g','120','-pix_fmt','yuv420p','-movflags','+faststart',str(out/(name+'.mp4'))],stdin=sp.PIPE)
 for k in range(120):p.stdin.write(frame(k).tobytes())
 p.stdin.close();assert p.wait()==0
 run('-i',out/(name+'.mp4'),'-frames:v',1,'-vf','scale=360:640','-q:v',2,out/(name+'.jpg'))
 print(name,flush=True)
