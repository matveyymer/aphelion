from pathlib import Path
from pxr import Usd,UsdGeom,Sdf
from PIL import Image,ImageDraw
import json,hashlib
import sys
p=Path(sys.argv[1] if len(sys.argv)>1 else '.').resolve()
labels={'computer_keyboard_a01':'Keyboard','computer_mouse_office_b01':'Mouse','computer_monitor_office_a01':'Monitor','computer_desktop_tower_a01':'Desktop computer','misc_headphones_a01':'Headphones','misc_speaker_a01':'Speaker','decor_guitar_a01':'Guitar','robotics_small_bot_a01':'Small robot','appliance_radio_old_a01':'Vintage radio','misc_toy_phantomMask_a01':'Toy mask','misc_cassette_audioCased_a01':'Audio cassette','misc_ball_baseball_a01':'Baseball','vehicle_bicycle_green_a01':'Green bicycle','personal_duffelBag_a01':'Duffel bag','measurement_clock_alarm_a01':'Alarm clock','personal_clutchBag_chainStrap_a01':'Chain strap clutch','misc_golfBall_a01':'Golf ball','decor_figure_jensenVintage_a01':'Vintage figurine','misc_toy_pongPaddle_bat_a02':'Table tennis paddle'}
rows=[]
for f in sorted(p.glob('*.usdz')):
    name=f.stem;src=p/(name+'.source.json')
    if not src.exists():continue
    row=json.loads(src.read_text());s=Usd.Stage.Open(str(f));bbox=UsdGeom.BBoxCache(Usd.TimeCode.Default(),[UsdGeom.Tokens.default_,UsdGeom.Tokens.render]).ComputeWorldBound(s.GetDefaultPrim()).ComputeAlignedRange()
    meshes=[UsdGeom.Mesh(prim) for prim in s.Traverse() if prim.IsA(UsdGeom.Mesh)]
    textures={a.Get().path for prim in s.Traverse() for a in prim.GetAttributes() if a.GetTypeName()==Sdf.ValueTypeNames.Asset and a.Get() and a.Get().path}
    tris=sum(sum(max(0,k-2) for k in m.GetFaceVertexCountsAttr().Get()) for m in meshes)
    row.update(id=name,category='surprise',label=labels.get(name,name),file=f.name,thumbnail=name+'.png' if (p/(name+'.png')).is_file() else None,byteSize=f.stat().st_size,fileSHA256=hashlib.sha256(f.read_bytes()).hexdigest(),meshCount=len(meshes),triangleCount=tris,textureCount=len(textures),upAxis='Y',metersPerUnit=UsdGeom.GetStageMetersPerUnit(s),boundsMin=list(bbox.GetMin()),boundsMax=list(bbox.GetMax()),recommendedSceneExtentMeters=.25,conversion='Verified source render assets flattened into USDZ; textures resized to 384px or less; simulator-specific and MDL nodes removed.')
    if name in {'misc_cassette_audioCased_a01','misc_headphones_a01','computer_desktop_tower_a01','vehicle_bicycle_green_a01','appliance_radio_old_a01','decor_guitar_a01','misc_speaker_a01'}:row['conversion'] += ' Mobile topology decimation preserving original shape, UV coordinates and material subsets.'
    rows.append(row)
(p/'manifest.json').write_text(json.dumps(dict(source='https://huggingface.co/datasets/nvidia/simready-assets',license='CC BY 4.0',models=rows),indent=2)+'\n')
im=Image.new('RGB',(4*225,((len(rows)+3)//4)*230),'#d4d4d4');d=ImageDraw.Draw(im)
for i,r in enumerate(rows):
    if not r['thumbnail']:continue
    thumb=Image.open(p/r['thumbnail']).convert('RGBA');thumb.thumbnail((200,185));x=(i%4)*225;y=(i//4)*230;im.paste(thumb,(x+(225-thumb.width)//2,y),thumb);d.text((x+6,y+190),r['label'],fill='#000000');d.text((x+6,y+204),f"{r['triangleCount']:,} tri; {r['byteSize']/1024**2:.1f} MiB",fill='#000000')
if rows:im.save(p/'contact-sheet.png')
print(len(rows),sum(r['byteSize'] for r in rows))
