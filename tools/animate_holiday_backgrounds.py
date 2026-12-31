#!/usr/bin/env python3
"""Compose a fixed-camera cinemagraph from ImageGen photography, no 3D rendering."""
import argparse, hashlib, math, pathlib, random, shutil, subprocess, sys
from PIL import Image, ImageOps, ImageDraw, ImageFilter
import numpy as np

W,H=720,1280
FPS,SECS=24,8
N=FPS*SECS
D=pathlib.Path(__file__).parent
SOURCE=D/"sources"
# Masks in normalized image coordinates. Each tuple is one glass pane.
CFG = {
 "fireplace": {
    "panes":[(.584,.233,.741,.345),(.754,.233,.932,.345),(.584,.355,.741,.482),(.754,.355,.925,.482)],
    "fire":(0.001,.448,.122,.563), "lights":[(.087,.51,.30,.14,1.0),(.403,.324,.08,.10,.28)]},
 "classic": {
    "panes":[(.043,.218,.141,.295),(.155,.218,.25,.295),(.273,.218,.301,.295),
             (.043,.31,.141,.409),(.155,.31,.25,.409),(.043,.422,.141,.49),(.155,.422,.25,.49)],
    "fire":(.841,.481,.998,.58), "lights":[(.947,.53,.24,.18,1.0),(.515,.13,.30,.13,.22)]},
 "modern": {
    "panes":[(.152,.218,.311,.54),(.337,.218,.698,.54),(.721,.218,.838,.54)],
    "lights":[(.075,.412,.11,.13,.25),(.02,.218,.15,.22,.12)]},
 "loft": {
    "panes":[(x0,y0,x1,y1) for x0,x1 in [(.187,.269),(.282,.385),(.424,.497),(.51,.589),(.603,.697),(.735,.816),(.829,.911),(.925,.994)] for y0,y1 in [(.184,.241),(.254,.306),(.319,.370),(.383,.424),(.436,.487)]],
    "lights":[(.111,.061,.14,.08,.28),(.673,.143,.17,.10,.35),(.093,.486,.11,.13,.45)]},
 "library": {
    "panes":[(x0,y0,x1,y1) for x0,x1 in [(0.220,0.338),(0.393,0.499),(0.513,0.591),(0.635,0.784)] for y0,y1 in [(0.158,0.224),(.235,.266),(.286,.333),(.346,.398),(.410,.442),(.452,.49)]],
    "lights":[(.046,.312,.11,.13,.34),(.862,.465,.15,.14,.48),(.52,.125,.35,.08,.30)]},
 "pastel": {
    "panes":[(x0,y0,x1,y1) for x0,x1 in [(.322,.385),(.401,.508),(.526,.638),(.655,.724)] for y0,y1 in [(.262,.342),(.356,.452),(.462,.482)]],
    "lights":[(.062,.432,.095,.10,.35),(.939,.355,.15,.14,.44)]},
 "observatory": {
    "panes":[(.145,.403,.245,.522),(.278,.403,.484,.522),(.514,.403,.715,.522),(.741,.403,.858,.522)],
    "lights":[(.941,.384,.14,.15,.38),(.043,.208,.10,.20,.19)]},
 "scandinavian": {
    "panes":[(.299,.166,.398,.405),(.416,.166,.64,.405),(.654,.166,.752,.405)],
    "lights":[(.5,.092,.47,.06,.32),(.185,.352,.11,.11,.32)]},
}
def rect(r):
    x0,y0,x1,y1=r; return int(x0*W),int(y0*H),int(x1*W),int(y1*H)

def setup(name,path):
    source=SOURCE/f"{name}.png"
    if pathlib.Path(path).resolve()!=source.resolve(): shutil.copyfile(path,source)
    im=ImageOps.fit(Image.open(source).convert("RGB"),(W,H),Image.Resampling.LANCZOS)
    im.save(D/f"{name}.jpg",quality=92,optimize=True,subsampling=0)
    base=np.asarray(im,dtype=np.uint8)
    c=CFG[name]
    rng=random.Random(int(hashlib.sha256(name.encode()).hexdigest()[:8],16))
    particles=[]
    for pane in c["panes"]:
        x0,y0,x1,y1=rect(pane)
        area=(x1-x0)*(y1-y0)
        for k in range(max(3,int(area/2350))):
            particles.append((x0,y0,x1-x0,y1-y0,rng.random(),rng.random(),
                rng.uniform(.4,1.5),rng.uniform(31,124),rng.randrange(1,3),rng.uniform(0,2*math.pi),rng.uniform(1.5,5)))
    # Prepare small local lighting masks.
    masks=[]
    for cx,cy,sx,sy,amp in c.get("lights",[]):
        # A compact Gaussian, with no artificial global exposure pumping.
        x0=max(0,int((cx-2.7*sx)*W)); x1=min(W,int((cx+2.7*sx)*W))
        y0=max(0,int((cy-2.7*sy)*H)); y1=min(H,int((cy+2.7*sy)*H))
        y,x=np.mgrid[y0:y1,x0:x1]
        m=np.exp(-.5*((x/W-cx)/sx)**2-.5*((y/H-cy)/sy)**2).astype(np.float32)*amp
        crop=base[y0:y1,x0:x1].astype(np.float32)
        masks.append((x0,y0,x1,y1,m,crop))
    # Fire is animated by warping the real generated flame pixels inside its hearth.
    fire=c.get("fire")
    fparams=None
    if fire:
        x0,y0,x1,y1=rect(fire)
        f=base[y0:y1,x0:x1].astype(np.float32)
        h,w=f.shape[:2]
        yy,xx=np.mgrid[:h,:w]
        R,G,B=f[:,:,0],f[:,:,1],f[:,:,2]
        chroma=np.clip((R-G-8)/55,0,1)*np.clip((R-B-35)/100,0,1)*np.clip((R-100)/120,0,1)
        # Gate the warp to orange and yellow fire pixels, and taper near crop edges.
        soft=np.array(Image.fromarray(np.uint8(chroma*255)).filter(ImageFilter.GaussianBlur(2.2))).astype(np.float32)/255.
        edge=np.minimum(np.minimum(xx+1,w-xx),np.minimum(yy+1,h-yy))
        mask=soft*np.clip(edge/8.,0,1)
        fparams=(x0,y0,x1,y1,f,xx,yy,mask)
    return base,particles,masks,fparams

def render(name,path):
    base,particles,masks,fparams=setup(name,path)
    output=D/f"{name}.mp4"
    cmd=["ffmpeg","-y","-hide_banner","-loglevel","error","-f","rawvideo","-pix_fmt","rgb24","-s",f"{W}x{H}","-r",str(FPS),"-i","-","-an","-c:v","libx264","-preset","medium","-crf","23","-maxrate","1250k","-bufsize","2500k","-pix_fmt","yuv420p","-movflags","+faststart","-threads","2",str(output)]
    p=subprocess.Popen(cmd,stdin=subprocess.PIPE)
    for i in range(N):
        t=i/N
        a=2*math.pi*t
        flicker=.52*math.sin(5*a+.4)+.22*math.sin(13*a+1.3)+.14*math.sin(21*a+.2)+.12*math.sin(3*a)
        frame=base.copy()
        for index,(x0,y0,x1,y1,m,crop) in enumerate(masks):
            intensity=flicker if fparams and index==0 else .65*math.sin((index+2)*a+index)+.35*math.sin((index+5)*a+1)
            coeff=m*intensity*.037
            # Fire and candle glow subtly warms the nearby surfaces.
            val=frame[y0:y1,x0:x1].astype(np.float32)
            val += crop*coeff[:,:,None]*np.array([1.25,.9,.62],np.float32)
            frame[y0:y1,x0:x1]=np.clip(val,0,255).astype(np.uint8)
        if fparams:
            x0,y0,x1,y1,f,xx,yy,m=fparams
            h,w=f.shape[:2]
            # A few pixels of upward distortion simulate a changing flame tongue.
            # The periodic field is continuous at the clip boundary.
            dx=1.8*np.sin((yy/9)+9*a)+.9*np.sin((yy/6)+(xx/10)-13*a)
            dy=2.2*np.sin(xx/8-10*a)+.7*np.sin(xx/4+yy/11+17*a)
            px=np.clip(xx+dx,0,w-1.001); py=np.clip(yy+dy,0,h-1.001)
            ix=px.astype(np.int32); iy=py.astype(np.int32); wx=(px-ix)[:,:,None]; wy=(py-iy)[:,:,None]
            warped=(f[iy,ix]*(1-wx)+f[iy,ix+1]*wx)*(1-wy)+(f[iy+1,ix]*(1-wx)+f[iy+1,ix+1]*wx)*wy
            intensity=(1+.13*flicker+.06*np.sin(yy/10+12*a))[:,:,None]
            target=np.clip(warped*intensity,0,255)
            curr=frame[y0:y1,x0:x1].astype(np.float32)
            frame[y0:y1,x0:x1]=np.uint8(np.clip(curr*(1-m[:,:,None])+target*m[:,:,None],0,255))
        pil=Image.fromarray(frame)
        draw=ImageDraw.Draw(pil,"RGBA")
        for x0,y0,w,h,rx,ry,radius,alpha,speed,phase,travel in particles:
            v=(ry+t*speed)%1.
            # Each particle begins and ends at pane edge invisibly, never crossing mullions.
            u=rx+travel/w*math.sin(a*speed+phase)
            if not 0.013<u<.987:continue
            fade=min(1,v/.095,(1-v)/.095,u/.05,(1-u)/.05)
            if fade<=0:continue
            x=x0+u*w;y=y0+v*h
            r=radius
            draw.ellipse((x-r,y-r,x+r,y+r),fill=(216,234,252,int(alpha*fade)))
        p.stdin.write(np.asarray(pil,dtype=np.uint8).tobytes())
    p.stdin.close()
    if p.wait()!=0: raise RuntimeError(f"ffmpeg failed on {name}")
    if output.stat().st_size > 1_500_000: raise RuntimeError(f"{name} output over 1.5 MB: {output.stat().st_size}")
    print(f"{name}: {output.stat().st_size:,} bytes",flush=True)

if __name__=="__main__":
    ap=argparse.ArgumentParser();ap.add_argument("name",choices=tuple(CFG));ap.add_argument("image");ap.add_argument("--output-dir",type=pathlib.Path,required=True);a=ap.parse_args()
    D=a.output_dir.resolve();D.mkdir(parents=True,exist_ok=True)
    SOURCE=D/"sources";SOURCE.mkdir(exist_ok=True)
    render(a.name,a.image)
