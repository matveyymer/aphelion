#!/usr/bin/env python3
"""Offline, deterministic, silent illustration for the V3101 Cyg card.

No photographs or AI-generated material. The orbit and approximate radii follow
Core/CompactBinary.swift. The gas filament follows the same restricted circular
three-body illustration as Core/AccretionFlow.swift. Temperature colours, disk
texture and thickness, camera and animation timescales are illustrative.

Requires numpy, scipy, Pillow and ffmpeg. Writes a progressive-download H.264
asset at exactly one camera revolution with periodic material animation.
"""
import argparse
import math
import subprocess
from pathlib import Path
from multiprocessing import Pool

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, zoom

HERE = Path(__file__).resolve().parents[2] / "Resources"
MU = 0.041 / (0.47 + 0.041)
WD = np.array([-MU, 0., 0.])
DONOR = np.array([1. - MU, 0., 0.])
PERIOD = 77.07 * 60
SEP_KM = (1.32712440018e11 * (0.47 + 0.041) * (PERIOD / (2 * math.pi)) ** 2) ** (1 / 3)
WD_R = .0152 * 695700 / SEP_KM
DONOR_R = .095 * 695700 / SEP_KM
DISK_R = .24 * 695700 / SEP_KM
TAU = 2 * math.pi


def force(p):
    left, right = p - WD[:2], p - DONOR[:2]
    return p - (1-MU)*left / np.linalg.norm(left)**3 - MU*right / np.linalg.norm(right)**3


def stream_path():
    low, high = WD[0] + WD_R, DONOR[0] - .001
    for _ in range(60):
        mid = (low + high) / 2
        if force(np.array([mid, 0.]))[0] > 0:
            high = mid
        else:
            low = mid
    l1 = (low + high) / 2
    p, v, h = np.array([l1-.004, 0.]), np.array([-.028, 0.]), .0025
    path = [p.copy()]
    def accel(p, v):
        return force(p) + np.array([2*v[1], -2*v[0]])
    for _ in range(1200):
        a = accel(p, v)
        mv = v + a*h/2
        nextp = p + mv*h
        v += accel(p + v*h/2, mv)*h
        r0, r1 = np.linalg.norm(p-WD[:2]), np.linalg.norm(nextp-WD[:2])
        if r1 <= DISK_R:
            path.append(p + (nextp-p)*(r0-DISK_R)/(r0-r1))
            break
        p = nextp
        path.append(p.copy())
    path = np.array(path)
    lengths = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
    grid = np.linspace(0, lengths[-1], 145)
    xyz = np.c_[np.interp(grid, lengths, path[:,0]), np.interp(grid, lengths, path[:,1]), np.zeros(len(grid))]
    return l1, xyz


L1, STREAM = stream_path()
# The donor fills its Roche lobe: use the critical rotating equipotential,
# not a symmetric ellipsoid stretched to L1 in both directions. Its rounded
# body has only a localized cusp facing the stream. The other hemisphere stays
# close to spherical. The map's volume-equivalent radius remains unchanged.
DONOR_BOUND = DONOR[0] - L1 + .006
ROCHE_CRITICAL = -(1-MU)/abs(L1-WD[0]) - MU/abs(L1-DONOR[0]) - .5*L1**2
IMPACT = math.atan2(STREAM[-1,1], STREAM[-1,0]-WD[0])


class Scene:
    def __init__(self, w, h):
        self.w, self.h = w,h
        self.scale = w/2.30
        self.ox,self.oy = w/2,h/2
        self.X,self.Y = np.meshgrid(((np.arange(w)+.5-self.ox)/self.scale).astype(np.float32),
                                  ((self.oy-np.arange(h)-.5)/self.scale).astype(np.float32))
        rad = np.hypot(self.X, self.Y)
        self.background = np.zeros((h,w,3), dtype=np.float32)
        self.background[:] = (0.0018,0.0022,0.0040)
        self.background += np.exp(-2.8*rad**2)[...,None]*np.array([.001,.0014,.0030],dtype=np.float32)
        self.focus = np.array([.28,0.,0.],dtype=np.float32)

    def camera(self, phase):
        # Co-rotating frame with a slow observer orbit; inclination is the
        # visualization's camera angle (not the Earth's observed inclination).
        yaw = -1.32 + TAU*phase
        inclination = .88 + .075*math.sin(TAU*phase)
        self.viewer = np.array([math.sin(inclination)*math.cos(yaw),
                                math.sin(inclination)*math.sin(yaw),math.cos(inclination)],dtype=np.float32)
        self.right = np.array([-math.sin(yaw),math.cos(yaw),0.],dtype=np.float32)
        self.up = np.cross(self.viewer,self.right)
        self.rgb = self.background.copy()
        self.depth = np.full((self.h,self.w),-1e6,np.float32)

    def project(self, p):
        rel = p-self.focus
        return (self.ox+self.scale*float(rel@self.right),
                self.oy-self.scale*float(rel@self.up),
                float(rel@self.viewer))

    def clip_roi(self, x, y, rr):
        return (slice(max(0,int(y-rr)), min(self.h,int(y+rr+1))),
                slice(max(0,int(x-rr)), min(self.w,int(x+rr+1))))

    def donor_potential(self, q):
        """Roche potential relative to the L1 surface, in donor-centred axes."""
        a = q + (DONOR-WD).astype(np.float32)
        x = q[...,0]+DONOR[0]
        return (-(1-MU)/np.maximum(np.sqrt(np.sum(a*a,axis=-1)),1e-6)
                -MU/np.maximum(np.sqrt(np.sum(q*q,axis=-1)),1e-6)
                -.5*(x*x+q[...,1]**2) - ROCHE_CRITICAL)

    def donor_surface(self, s):
        """Front ray intersection with donor-only critical equipotential.

        A conservative bounding sphere brackets the search. Restrict the
        ray to the donor side of L1 so the primary lobe cannot leak into the
        silhouette; march to the first interior point, then bisect the root.
        """
        disc = DONOR_BOUND**2 - np.sum(s*s,axis=-1)
        half = np.sqrt(np.maximum(disc,0))
        near, far = half.copy(), -half
        vx = self.viewer[0]
        if abs(vx)>1e-6:
            plane=(L1-DONOR[0]-s[...,0])/vx
            if vx>0: far=np.maximum(far,plane)
            else: near=np.minimum(near,plane)
        valid=(disc>=0)&(near>far)
        # Only work on pixels inside the bounding sphere.
        rays=s[valid]; high=near[valid]; end=far[valid]
        span=high-end; delta=span/24
        upper=high.copy(); lower=high.copy()
        inside=np.zeros(len(high),dtype=bool)
        min_phi=np.full(len(high),np.inf,np.float32)
        for j in range(1,25):
            t=high-j*delta
            phi=self.donor_potential(rays+t[...,None]*self.viewer)
            min_phi=np.minimum(min_phi,phi)
            new=(phi<=0)&~inside
            lower[new]=t[new]; upper[new]=t[new]+delta[new]
            inside |= new
        # 12 bisections locate the front surface to below one image pixel.
        for _ in range(12):
            t=(upper+lower)*.5
            mask=self.donor_potential(rays+t[...,None]*self.viewer)<=0
            lower=np.where(mask,t,lower); upper=np.where(mask,upper,t)
        t=(upper+lower)*.5
        q=rays+t[...,None]*self.viewer
        # Outward normal is the gradient of the rotating equipotential.
        a=q+(DONOR-WD).astype(np.float32)
        g=(1-MU)*a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-6)**3
        g+=MU*q/np.maximum(np.linalg.norm(q,axis=-1,keepdims=True),1e-6)**3
        g[...,0]-=q[...,0]+DONOR[0]; g[...,1]-=q[...,1]
        g/=np.maximum(np.linalg.norm(g,axis=-1,keepdims=True),1e-6)
        result_t=np.zeros(disc.shape,np.float32); result_t[valid]=t
        result_n=np.zeros(s.shape,np.float32); result_n[valid]=g
        hit=np.zeros(disc.shape,bool); hit[valid]=inside
        # The sampled ray's deficit relative to L1 softly feathers the limb.
        edge=np.zeros(disc.shape,np.float32)
        edge[valid]=np.clip(-min_phi*self.scale*2.5,0,1)
        return result_t,result_n,hit,edge

    def sphere(self, center, radii, phase, white=False):
        cx,cy,cd=self.project(center)
        rr = (max(radii) if white else DONOR_BOUND)*self.scale+2
        box=self.clip_roi(cx,cy,rr)
        xx=(self.X[box]-(cx-self.ox)/self.scale)
        yy=(self.Y[box]-(self.oy-cy)/self.scale)
        # Solve ray/ellipsoid intersection, front root, in world axes.
        s = np.stack([xx*self.right[i]+yy*self.up[i] for i in range(3)],axis=-1)
        if white:
            inv = 1/np.array(radii,dtype=np.float32)**2
            a = float(np.sum(self.viewer**2*inv))
            b = np.sum(s*self.viewer*inv,axis=-1)
            disc=b*b-a*(np.sum(s*s*inv,axis=-1)-1)
            t=(-b+np.sqrt(np.maximum(disc,0)))/a
            q=s+t[...,None]*self.viewer
            raw=q*inv
            normal=raw/np.maximum(np.linalg.norm(raw,axis=-1,keepdims=True),1e-6)
            surface=disc>=0
            edge=np.clip(np.sqrt(np.maximum(disc,0))*self.scale/max(1,a**.5)*1.6,0,1)
        else:
            t,normal,surface,edge=self.donor_surface(s)
            q=s+t[...,None]*self.viewer
        depth=cd+t
        hit=surface&(depth>self.depth[box])
        if not hit.any(): return
        ct=np.clip(np.sum(normal*self.viewer,axis=-1),0,1)
        xn,yn,zn=np.moveaxis(q/np.asarray(radii),-1,0)
        az=np.arctan2(yn,xn)
        latitude=np.arcsin(np.clip(zn,-1,1))
        if white:
            # Tiny luminous, hot degenerate star; gentle limb darkening.
            turbulence = .96+.04*np.sin(26*xn+11*yn)*np.sin(24*zn+8*yn)
            shade=(.57+.43*ct**.55)*turbulence
            color=shade[...,None]*np.array([3.4,4.4,6.5],dtype=np.float32)
        else:
            # Brown dwarf: mottled warm clouds and weak intrinsic heat, with
            # a softly illuminated hemisphere facing the white dwarf.
            u=az + .11*np.sin(7*latitude+3*az-2*TAU*phase)
            clouds=(.52+.09*np.sin(5*xn+4*yn-3*zn+2*TAU*phase)
                    +.08*np.sin(13*xn-10*yn+14*zn+1.3*np.sin(6*zn-4*xn))
                    +.065*np.sin(24*xn+19*yn-13*zn)*np.sin(9*xn+31*zn)
                    +.045*np.sin(63*xn+29*yn+11*zn)*np.sin(47*zn-17*yn))
            # No solid gas-giant paint bands; use smooth swirling cloud patches.
            clouds=np.clip(clouds,.25,.84)
            illumination=np.maximum(-normal[...,0],0)
            rim=(.16+.84*ct**.6)
            intrinsic=(.035+.16*clouds)*rim
            heated=(illumination**1.1)*(.16+.29*clouds)*(.5+.5*ct)
            color=intrinsic[...,None]*np.array([.84,.16,.086],np.float32)
            color+=heated[...,None]*np.array([1.28,.46,.25],np.float32)
            color+=((1-ct)**3*.012)[...,None]*np.array([1.10,.44,.28],np.float32)
        pix=self.rgb[box]; d=self.depth[box]
        weight=edge[hit,None]
        pix[hit]=pix[hit]*(1-weight)+color[hit]*weight
        d[hit]=depth[hit]

    def disk(self, phase):
        # Actual plane intersection with orthographic rays. A soft outward
        # atmosphere, warm turbulent surface and a slowly varying bright spot.
        x0=self.focus[0]+self.X*self.right[0]+self.Y*self.up[0]
        y0=self.focus[1]+self.X*self.right[1]+self.Y*self.up[1]
        z0=self.focus[2]+self.X*self.right[2]+self.Y*self.up[2]
        t=-z0/self.viewer[2]
        x=x0+t*self.viewer[0]-WD[0]
        y=y0+t*self.viewer[1]-WD[1]
        r=np.hypot(x,y)
        theta=np.arctan2(y,x)
        depth=t
        rin=WD_R*1.09
        mask=(r<DISK_R*1.05)&(r>rin*.88)&(depth>self.depth)
        rr=r[mask]; th=theta[mask]
        p=TAU*phase
        k=np.clip((rr-rin)/(DISK_R-rin),0,1)
        # Blended transient spiral shocks / fine turbulence moving periodically.
        twist=th-3.5*rr
        broad=.5+.5*np.sin(2*twist+2*p+.45*np.sin(5*th-3*p))
        fine=.5+.5*np.sin(9*th-35*rr+4*p+1.3*np.sin(5*th+41*rr-2*p))
        fil=.5+.5*np.sin(19*th+86*rr+3*p+.8*np.sin(8*th+2*p))
        streams=(.50+.50*np.sin(5*th-52*rr+3*p+.85*np.sin(8*th+57*rr-2*p)))
        clumpy=np.clip(.16+.47*broad+.22*fine+.13*fil+.21*streams,.10,1.22)
        heat=np.power(1-k,.7)
        inner=np.clip((.35-k)/.35,0,1)
        # Inside-to-outside thermal colour gradient; the white-blue central
        # star remains distinguishable from the broad orange accretion disk.
        warm=np.stack([1.45-.62*inner,.20+.54*heat+.46*inner,.055+.17*heat+1.45*inner],axis=-1)
        lum=(.035+.87*np.exp(-4.0*k))*clumpy*(.78+.22*np.cos(2*th-p))
        # The outermost trails diffuse into space instead of ending as a hard rim.
        fade=np.clip((DISK_R*(1.011+.024*np.sin(4*th+p)+.012*np.sin(8*th-2*p))-rr)/(DISK_R*.115),0,1)
        alpha=np.clip((rr-rin)*self.scale*1.8,0,1)*fade*(.64+.36*streams)
        # A diffuse impact at the stream/circular disk intersection.
        dx=x[mask]-DISK_R*np.cos(IMPACT)
        dy=y[mask]-DISK_R*np.sin(IMPACT)
        shock=np.exp(-(dx*dx+dy*dy)/(.045**2))*(.78+.22*np.sin(3*p))
        hot_color=np.array([3.0,1.35,.35])
        shade=warm*lum[...,None]+shock[...,None]*hot_color
        pix=self.rgb[mask]
        self.rgb[mask]=pix*(1-alpha[...,None]*.91)+shade*alpha[...,None]
        solid=np.zeros_like(mask)
        solid[mask]=alpha>.43
        self.depth[solid]=depth[solid]

    def gas(self, phase):
        # Rasterize a continuous 3D stream into a diffuse emission field,
        # depth-test each small gas kernel against the stars and disk.
        for i,point in enumerate(STREAM):
            u=i/(len(STREAM)-1)
            if u<.018: continue
            pt=point.copy()
            pt[2]=.004+.024*math.sin(math.pi*u)*math.sin(5*u*math.pi-TAU*phase)
            px,py,z=self.project(pt)
            width=(.006+.011*math.sin(math.pi*u)+.005*u)*self.scale
            box=self.clip_roi(px,py,width*3.1+1)
            sx=(self.X[box]-(px-self.ox)/self.scale)*self.scale/width
            sy=(self.Y[box]-(self.oy-py)/self.scale)*self.scale/width
            density=np.exp(-(sx*sx+sy*sy)*.55)
            # Smooth phase-locked, traveling gas texture, no jump at loop.
            pulse=.58+.28*np.sin(TAU*(7*u-4*phase))+.12*np.sin(TAU*(15*u-5*phase))
            warm=np.array([1.6,.31+.4*u,.055+.16*u])
            attenuation=np.where(z>=self.depth[box]-.006,1.,.0)
            weight=(.032+.009*u)*pulse*density*attenuation
            self.rgb[box]+=weight[...,None]*warm

    def render(self, phase):
        phase %= 1
        self.camera(phase)
        # Opaque stellar surfaces first, then the disk and gas with ray depth.
        self.sphere(WD,[WD_R]*3,phase,white=True)
        self.sphere(DONOR,[DONOR_R]*3,phase)
        self.disk(phase)
        self.gas(phase)
        # Soft broad bloom, calculated at quarter resolution with linear HDR.
        small=self.rgb[::4,::4]
        emission=np.maximum(small-.095,0)
        glow=sum(strength*gaussian_filter(emission,(sigma,sigma,0))
                 for sigma,strength in [(1.2,.30),(3.7,.15),(8,.055)])
        self.rgb += zoom(glow,(self.h/glow.shape[0],self.w/glow.shape[1],1),order=1)[:self.h,:self.w]
        # Filmic contrast and scene-linear -> display transfer function.
        x=np.maximum(self.rgb,0)
        display=np.clip((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0,1)
        display=np.where(display<=.0031308,display*12.92,1.055*display**(1/2.4)-.055)
        return np.clip(display*255+.5,0,255).astype(np.uint8)


def _init_worker(w,h):
    global _scene
    _scene=Scene(w,h)

def _make_frame(phase):
    return _scene.render(phase).tobytes()

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--width",type=int,default=960)
    p.add_argument("--height",type=int,default=600)
    p.add_argument("--fps",type=int,default=24)
    p.add_argument("--duration",type=int,default=18)
    p.add_argument("--poster-only",action="store_true")
    p.add_argument("--workers",type=int,default=3)
    p.add_argument("--output",type=Path,default=HERE/"V3101Accretion.mp4")
    args=p.parse_args()
    s=Scene(args.width,args.height)
    first=s.render(0)
    # An exact full-phase repeat is the loop invariant; avoid duplicating the
    # closing frame in the encoded sequence.
    assert np.array_equal(first,s.render(1))
    poster=args.output.with_suffix(".jpg")
    Image.fromarray(first).save(poster,quality=93,subsampling=0)
    if args.poster_only: return
    cmd=["ffmpeg","-hide_banner","-loglevel","error","-y","-f","rawvideo","-pix_fmt","rgb24",
         "-s",f"{args.width}x{args.height}","-r",str(args.fps),"-i","-","-an",
         "-c:v","libx264","-crf","19","-preset","fast","-threads","3","-pix_fmt","yuv420p",
         "-color_primaries","bt709","-color_trc","bt709","-colorspace","bt709",
         "-movflags","+faststart",str(args.output)]
    frames=args.duration*args.fps
    proc=subprocess.Popen(cmd,stdin=subprocess.PIPE)
    try:
        with Pool(args.workers,initializer=_init_worker,initargs=(args.width,args.height)) as pool:
            for i,frame in enumerate(pool.imap(_make_frame,(i/frames for i in range(frames)),chunksize=1)):
                proc.stdin.write(frame)
                if i%args.fps==0: print(f"{i}/{frames}",flush=True)
        proc.stdin.close()
        if proc.wait()!=0: raise RuntimeError("ffmpeg failed")
    except BaseException:
        proc.kill()
        raise

if __name__=="__main__":
    main()
