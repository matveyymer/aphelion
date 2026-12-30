from pathlib import Path
import sys,subprocess as sp,struct,json
root=Path(__file__).resolve().parents[1]/'Resources'/'Holiday'
for name in 'spruce silver snowy slim alpine golden midnight pink'.split():
 for level in (0,1):
  assert (root/f'{name}{level}.fir').is_file()
 assert (root/f'{name}0.fir').stat().st_size>(root/f'{name}1.fir').stat().st_size
for name,count in [('prize',50),('wrap',50),('glass',30)]:
 for i in range(count):
  assert (root/f'{name}{i}.fir').is_file()
  if name!='glass':assert (root/f'{name}{i}.png').is_file()
for path in root.glob('*.fir'):
 data=path.read_bytes()
 assert 0<len(data)<=3000000 and len(data)%30==0,path
 assert max(data[9::10])<=(2 if path.stem.startswith('glass') else 4)
for path in root.glob('*.png'):
 assert path.read_bytes()[-8:]==b'IEND\xaeB\x60\x82',path
print('Validated meshes and PNGs',flush=True)
for name in 'fireplace classic modern scandinavian loft library pastel observatory'.split():
 path=root/(name+'.mp4')
 assert path.stat().st_size>50000 and (root/(name+'.jpg')).is_file()
 if len(sys.argv)>1:
  import numpy as np
  buf=sp.check_output([sys.argv[1],'-v','error','-xerror','-i',str(path),'-vf','scale=135:240','-pix_fmt','gray','-f','rawvideo','-'])
  a=np.frombuffer(buf,np.uint8).reshape(120,240,135).astype(float)
  diffs=np.abs(a-np.roll(a,1,axis=0)).mean(axis=(1,2))
  assert diffs[0]<max(.1,np.percentile(diffs,99)*2) and diffs.mean()>.001
  print(name,'seam',round(diffs[0],4),'p99',round(np.percentile(diffs,99),4),flush=True)
