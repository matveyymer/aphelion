#!/usr/bin/env python3
"""Build Pluto/Charon and optional Triton offline textures from the archive, without synthesizing observations.

Requires NumPy, SciPy, Pillow. Local input files:
  {pluto,charon}-{mosaic,dtm}.img (PDS Small Bodies Node, nh_derived 4.0)
  pluto-src.jpg (NASA PIA11707, Ralph/MVIC color map)
  triton-src.jpg (optional NASA PIA18668, Voyager 2 mosaic)

Equirectangular products use positive-east longitude and planetocentric latitude.
The application stores zero longitude at the center and north at the top.
Relief JPEG RGB is numeric data: x/y slope encoded around 128, B surface coverage.
Missing terrain keeps neutral slopes. Unmapped regions are modeled only at render time.
"""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter

SOURCE = {
    "pluto": (24888, 12444, 1188300, 180, 4096),
    "charon": (12693, 6347, 606000, 0, 3072),
}
Image.MAX_IMAGE_PIXELS = 100_000_000


def feather(valid, pixels):
    # Repeat at longitude zero; there is no atlas seam on the planet.
    padded = np.pad(valid, ((0, 0), (pixels + 2, pixels + 2)), mode="wrap")
    distance = distance_transform_edt(padded)[:, pixels+2:-(pixels+2)]
    t = np.clip((distance - 1) / pixels, 0.0, 1.0).astype(np.float32)
    return t*t*(3-2*t)


def smoothed(a, sigma):
    return gaussian_filter(a, sigma, mode=("nearest", "wrap"))


def weighted(a, valid, sigma, fallback):
    weights = smoothed(valid.astype(np.float32), sigma)
    return np.divide(smoothed(a * valid, sigma), weights,
                     out=np.full_like(a, fallback), where=weights > 0.001)


def sample_pds(path, shape, width, dtm):
    dtype = "<f4" if dtm else "u1"
    if path.stat().st_size != shape[0] * shape[1] * np.dtype(dtype).itemsize:
        raise ValueError(f"Incomplete or unexpected PDS file: {path.name}")
    a = np.memmap(path, mode="r", dtype=dtype, shape=shape)
    # Average four near-cell-center taps without admitting no-data.
    x = (np.arange(width)+0.5)*shape[1]/width
    y = (np.arange(width//2)+0.5)*shape[0]/(width//2)
    step = shape[1]/width*.22
    data = np.zeros((width//2,width), np.float32)
    count = np.zeros(data.shape, np.uint8)
    for v in (-step, step):
        for u in (-step, step):
            iy = np.clip((y+v).astype(int),0,shape[0]-1)
            ix = ((x+u).astype(int) % shape[1])
            sample = np.asarray(a[iy[:,None],ix[None,:]], dtype=np.float32)
            valid = (np.isfinite(sample) & (np.abs(sample)<30000)) if dtm else (sample>0)
            count += valid
            data += np.where(valid, sample, 0)
    data /= np.maximum(1,count)
    return data, count>=2


def pds(path, shape, width, midpoint, dtm=False):
    a, m = sample_pds(path, shape, width, dtm)
    offset = round(width * midpoint / 360)
    return np.roll(a,offset,axis=1), np.roll(m,offset,axis=1)


def adjusted_photo(gray, valid):
    # A moderate display stretch, not calibrated albedo. No data stays excluded.
    lo, hi = np.percentile(gray[valid], [2,98])
    if hi<=lo:
        raise ValueError("Missing panchromatic contrast")
    v = np.clip((gray-lo)/(hi-lo),0,1)
    return .19+.70*np.power(v,.86)


def save_jpeg(path, rgb, quality):
    Image.fromarray(np.round(np.clip(rgb,0,1)*255).astype("uint8"),"RGB").save(
        path, quality=quality, subsampling=0, optimize=True)
    return hashlib.sha256(path.read_bytes()).hexdigest()


def build(src, out, name):
    x, y, radius, offset, w = SOURCE[name]
    gray, gv = pds(src/f"{name}-mosaic.img", (y,x), w, offset)
    g = adjusted_photo(gray,gv)
    if name == "pluto":
        color = Image.open(src/"pluto-src.jpg").convert("RGB")
        col = np.asarray(color.resize((w,w//2),Image.Resampling.LANCZOS),dtype=np.float32)/255
        col = np.roll(col,w//2,axis=1)
        cv = np.max(col,axis=2)>.055
        # Valid contiguous mission coverage is large; reject compressed black gaps
        # without mistaking dark terrain for no-data on the new mosaic.
        enough = smoothed(cv.astype(np.float32), 2.0)>.80
        cv &= enough
        weight = feather(cv,20)
        gray_base = weighted(g,gv,8,.60)
        high = np.clip(g-gray_base,-.23,.23) * feather(gv,18)
        # Keep Ralph colors/major markings. Only panchromatic contrast comes from LORRI.
        matched = np.clip(col*1.045+.45*high[...,None],0,1)
        rgb = weight[...,None]*matched + (1-weight[...,None])*g[...,None]*np.array([1.0,.935,.87],np.float32)
        valid = cv | gv
    else:
        rgb = np.stack([g,g,g],axis=2)
        valid = gv
    coverage = feather(valid,40)
    # Avoid mip/filter picking up a black hole just beyond the mask boundary.
    outside = coverage<.018
    for c in range(3):
        background = weighted(rgb[:,:,c],valid,18,.52 if name=="pluto" else .49)
        rgb[:,:,c] = np.where(outside,background,rgb[:,:,c])
    albedo = save_jpeg(out/f"{name}.jpg",rgb,91)

    # East/North slopes in metric surface distance, not derivatives of image brightness.
    # The valid mask fades out inside stereo coverage before encountering a no-data value.
    n=2048
    h, hv = pds(src/f"{name}-dtm.img",(y,x),n,offset,True)
    h = weighted(np.where(hv,h,0),hv,1.15,0.0)
    lat = np.pi*(.5-(np.arange(n//2)+.5)/(n//2))
    arc = radius*2*np.pi/n
    ea = (np.roll(h,-1,axis=1)-np.roll(h,1,axis=1))/(2*arc*np.maximum(.12,np.cos(lat[:,None])))
    no = -np.gradient(h,axis=0)/arc
    strength=feather(hv,16)
    rr=128/255+.49*strength*np.clip(ea/.55,-1,1)
    gg=128/255+.49*strength*np.clip(no/.55,-1,1)
    mask = np.asarray(Image.fromarray(coverage).resize((n,n//2),Image.Resampling.BOX))
    aux = save_jpeg(out/f"{name}relief.jpg",np.stack([rr,gg,mask],axis=2),92)
    cos=np.cos(lat)[:,None]
    pct=lambda a: round(float(np.sum(cos*a)/np.sum(cos*np.ones_like(a))*100),1)
    return {"id":name,"width":w,"height":w//2,"sha256":albedo,
            "reliefSHA":aux,"coveragePercent":pct(mask),"stereoPercent":pct(strength)}


def build_triton(src, out):
    # The photojournal release uses black for unobserved high northern regions.
    # Preserve the same equirectangular registration used in the existing atlas.
    # No registered stereo product is used here: R/G slopes are neutral.
    w=3072
    image=Image.open(src/"triton-src.jpg").convert("RGB")
    rgb=np.asarray(image.resize((w,w//2),Image.Resampling.LANCZOS),dtype=np.float32)/255
    valid=smoothed((np.max(rgb,axis=2)>.065).astype(np.float32),2.0)>.85
    latitude=np.pi*(.5-(np.arange(w//2)+.5)/(w//2))
    coverage=feather(valid,36)
    for c in range(3):
        neighbor=weighted(rgb[:,:,c],valid,13,.57)
        rgb[:,:,c]=np.where(coverage<.018,neighbor,rgb[:,:,c])
    sha=save_jpeg(out/"triton.jpg",rgb,92)
    n=2048
    mask=np.asarray(Image.fromarray(coverage).resize((n,n//2),Image.Resampling.BOX))
    zeros=np.full_like(mask,128.0/255.0)
    aux=save_jpeg(out/"tritonrelief.jpg",np.stack([zeros,zeros,mask],axis=2),92)
    weights=np.cos(latitude)[:,None]
    pct=np.sum(coverage*weights)/(w*np.sum(weights))*100
    return {"id":"triton","width":w,"height":w//2,"sha256":sha,
            "reliefSHA":aux,"coveragePercent":round(float(pct),1),"stereoPercent":0.0}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input",type=Path)
    parser.add_argument("output",type=Path)
    args=parser.parse_args()
    args.output.mkdir(parents=True,exist_ok=True)
    profiles=[build(args.input,args.output,name) for name in SOURCE]
    if (args.input/"triton-src.jpg").is_file():
        profiles.append(build_triton(args.input,args.output))
    print(json.dumps(profiles,indent=2))


if __name__=="__main__":
    main()
