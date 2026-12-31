"""Validate bundled holiday models, source attribution, and room videos."""
from pathlib import Path, PurePosixPath
import argparse
import hashlib
import io
import zlib
import json
import subprocess as sp
import zipfile

parser = argparse.ArgumentParser()
parser.add_argument('ffmpeg', nargs='?', help='optional FFmpeg path for decoded loop checks')
parser.add_argument('--bundle', type=Path, help='also verify byte-identical app bundle resources')
args=parser.parse_args()
root=Path(__file__).resolve().parents[1]/'Resources'/'Holiday'
assert not list(root.glob('*.fir')), 'Retired Blender mesh bundled'
assert not list(root.glob('prize*.png')) and not list(root.glob('wrap*.png')), 'Retired Blender thumbnails bundled'
for path in root.glob('*.png'):
    assert path.read_bytes()[-8:]==b'IEND\xaeB`\x82',path
fir=json.loads((root/'fir-source.json').read_text())
assert fir['license']=='CC0 1.0' and fir['author']=='Rob Tuytel / Poly Haven' and fir['source']=='https://polyhaven.com/a/fir_sapling_medium'
assert fir['axis']=='Y' and fir['triangles']<=320000 and fir['bytes']<=20*1024*1024
packing=fir['packing']
assert packing['format']=='raw-deflate-rfc1951' and 1<=len(packing['parts'])<=8
parts=[]
for i,entry in enumerate(packing['parts']):
    assert entry['file']==f'holiday-fir-part{i}.deflate'
    data=(root/entry['file']).read_bytes()
    assert len(data)==entry['byteSize'] and hashlib.sha256(data).hexdigest()==entry['sha256']
    parts.append(data)
packed=b''.join(parts)
assert len(packed)==packing['packedByteSize']
raw=zlib.decompress(packed,wbits=-15)
assert len(raw)==fir['bytes'] and hashlib.sha256(raw).hexdigest()==fir['sha256']
assert (root/'holiday-fir.png').is_file()
with zipfile.ZipFile(io.BytesIO(raw)) as z:
    assert z.testzip() is None and any(n.lower().endswith(('.png','.jpg','.jpeg')) for n in z.namelist())
print('Validated CC0 opaque Poly Haven fir; no retired Blender models in package',flush=True)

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
assert sum(e['byteSize'] for e in credits)<=28*1024*1024
print(f'Validated {len(credits)} source-attributed SimReady USDZs',flush=True)

videos=json.loads((root/'room-video-manifest.json').read_text())
assert len(videos)==9
for entry in videos:
    name=entry['room']; path=root/(name+'.mp4'); poster=root/(name+'.jpg')
    assert path.stat().st_size>50000 and poster.is_file()
    assert (entry['fps'],entry['frames'])==(24,192) and entry['colorSpace']=='bt709' and entry['silent'],name
    if name=='studio':
        assert (entry['width'],entry['height'])==(2160,3840),name
        assert entry['codec']=='hevc' and entry['codecTag']=='hvc1',name
        assert entry['license']=='CC0-1.0' and entry['sourceAuthor']=='Sergej Majboroda'
        assert all(a>=b for a,b in zip(entry['sourceCropDimensions'],(2160,3840)))
    else:
        assert (entry['width'],entry['height'],entry['codec'])==(1080,1920,'h264'),name
    assert path.stat().st_size <= 5*1024*1024, name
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
    names=['SimReady-LICENSE.txt','simready-decor-credits.json','room-video-manifest.json','holiday-fir.png','fir-source.json']+[e['file'] for e in packing['parts']]+[e['file'] for e in credits]+[e['thumbnail'] for e in credits if e.get('thumbnail')]+[entry['room']+ext for entry in videos for ext in ('.mp4','.jpg')]
    for name in names:
        assert (root/name).read_bytes()==(bundled/name).read_bytes(),name
    assert not list(bundled.glob('*.fir')) and not list(bundled.glob('prize*.png')) and not list(bundled.glob('wrap*.png'))
    print('Verified holiday assets in iOS app bundle',flush=True)
