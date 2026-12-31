"""Validate bundled holiday models, source attribution, and room videos."""
from pathlib import Path, PurePosixPath
import argparse
import hashlib
import json
import subprocess as sp
import zipfile

parser = argparse.ArgumentParser()
parser.add_argument('ffmpeg', nargs='?', help='optional FFmpeg path for decoded loop checks')
parser.add_argument('--bundle', type=Path, help='also verify byte-identical app bundle resources')
args=parser.parse_args()
root=Path(__file__).resolve().parents[1]/'Resources'/'Holiday'
for name in 'spruce silver snowy slim alpine golden midnight pink'.split():
    for level in (0,1):
        assert (root/f'{name}{level}.fir').is_file()
    assert (root/f'{name}0.fir').stat().st_size>(root/f'{name}1.fir').stat().st_size
for name,count in [('prize',50),('wrap',50),('glass',30)]:
    for i in range(count):
        assert (root/f'{name}{i}.fir').is_file()
        if name!='glass': assert (root/f'{name}{i}.png').is_file()
for path in root.glob('*.fir'):
    data=path.read_bytes()
    assert 0<len(data)<=3000000 and len(data)%30==0,path
    assert max(data[9::10])<=(2 if path.stem.startswith('glass') else 4)
for path in root.glob('*.png'):
    assert path.read_bytes()[-8:]==b'IEND\xaeB`\x82',path
print('Validated legacy meshes and PNGs',flush=True)

credits=json.loads((root/'simready-decor-credits.json').read_text())
assert credits and len({entry['asset'] for entry in credits})==len(credits)
for entry in credits:
    path=root/entry['file']
    assert entry['license']=='CC BY 4.0' and entry['source'].startswith('https://huggingface.co/datasets/nvidia/simready-assets/')
    assert hashlib.sha256(path.read_bytes()).hexdigest()==entry['fileSHA256'],path
    assert path.stat().st_size==entry['byteSize'] and path.stat().st_size<=8*1024*1024,path
    with zipfile.ZipFile(path) as z:
        assert z.testzip() is None,path
        names=z.namelist()
        assert names and names[0].endswith(('.usdc','.usda','.usd')),path
        for name in names:
            member=PurePosixPath(name)
            assert not member.is_absolute() and '..' not in member.parts and '\\' not in name,name
        assert any(name.lower().endswith(('.png','.jpeg','.jpg')) for name in names),path
    if entry.get('thumbnail'): assert (root/entry['thumbnail']).is_file()
assert (root/'SimReady-LICENSE.txt').is_file()
assert sum(e['byteSize'] for e in credits)<=20*1024*1024
print(f'Validated {len(credits)} source-attributed SimReady USDZs',flush=True)

videos=json.loads((root/'room-video-manifest.json').read_text())
assert len(videos)==8
for entry in videos:
    name=entry['room']; path=root/(name+'.mp4'); poster=root/(name+'.jpg')
    assert path.stat().st_size>50000 and poster.is_file()
    assert hashlib.sha256(path.read_bytes()).hexdigest()==entry['videoSHA256']
    assert hashlib.sha256(poster.read_bytes()).hexdigest()==entry['posterSHA256']
    if args.ffmpeg:
        import numpy as np
        buf=sp.check_output([args.ffmpeg,'-v','error','-xerror','-i',str(path),'-vf','scale=135:240','-pix_fmt','gray','-f','rawvideo','-'])
        a=np.frombuffer(buf,np.uint8).reshape(-1,240,135).astype(float)
        assert a.shape[0] == entry['frames'],name
        diffs=np.abs(a-np.roll(a,1,axis=0)).mean(axis=(1,2))
        assert diffs[0]<max(1.2,np.percentile(diffs,99)*2.5) and diffs.mean()>.001,(name,diffs[0])
        print(name,'seam',round(diffs[0],4),'p99',round(np.percentile(diffs,99),4),flush=True)
if args.bundle:
    bundled=args.bundle/'Holiday'
    names=['SimReady-LICENSE.txt','simready-decor-credits.json','room-video-manifest.json']+[e['file'] for e in credits]+[e['thumbnail'] for e in credits if e.get('thumbnail')]+[entry['room']+ext for entry in videos for ext in ('.mp4','.jpg')]
    for name in names:
        assert (root/name).read_bytes()==(bundled/name).read_bytes(),name
    print('Verified holiday assets in iOS app bundle',flush=True)
