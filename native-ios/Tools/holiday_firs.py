"""Blender -> iOS triangle stream: XYZ int16 at 1/8192m, signed normal XYZ, material byte."""
import bpy as b,math,random,pathlib,struct
from mathutils import Vector as V
out=pathlib.Path('native-ios/Resources/Holiday')
names='spruce silver snowy slim alpine golden midnight pink'.split()
for i,name in enumerate(names):
 b.ops.wm.read_factory_settings(use_empty=True);s=b.context.scene
 H=[3,2.92,2.92,3.22,2.65,2.92,2.92,2.92][i];W=[1.23,1.13,1.13,.82,1.37,1.13,1.13,1.13][i]
 palette=[(.023,.145,.076),(.14,.32,.38),(.05,.18,.135),(.025,.2,.085),(.075,.215,.055),(.66,.38,.08),(.03,.084,.25),(.73,.235,.41)]
 mats=[]
 for color in [(.12,.055,.016)]+[tuple(c*f for c in palette[i]) for f in (.52,1,1.55)]+[(.88,.93,1)]:
  m=b.data.materials.new('fir');m.use_nodes=True;m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(*color,1);mats.append(m)
 up=V((0,0,1))
 for lod in [1,0]:
  random.seed(432+i);R=random.uniform;verts=[];faces=[];colors=[]
  def tri(a,b,c,j):
   k=len(verts);verts.extend((a,b,c));faces.append((k,k+1,k+2));colors.append(j)
  def stalk(a,b,w,j):
   d=(b-a).normalized();l=d.orthogonal().normalized()*w;r=d.cross(l)
   for p,q in [(l,r),(r,-l),(-l,-r),(-r,l)]:tri(a+p,a+q,b,j)
  stalk(V((0,0,0)),up*H,.092,0)
  for k in range(142 if i==4 else 119):
   t=k/147 if i==4 else k/123
   angle=k*2.39996+R(-.19,.19);rad=W*(1-t)*R(.75,.98)
   d=V((math.cos(angle),math.sin(angle),0));side=up.cross(d)
   p=up*(.34+t*(H-.45));slope=R(-.19,.09)
   def at(u):return p+rad*(d*u+up*(slope*u-.29*u*(1-u)))+up*.052*u
   stalk(p,at(1),.018,0)
   for j in range(10):
    u=.09+j*.097
    for sign in (-1,1):
     start=at(u);v=(d*.56+side*sign*R(.48,1.08)+up*R(.06,.63)).normalized()
     length=(.025+.055*(1-t)+rad*.24*(1-u))*R(.79,1.2)
     end=start+v*length
     perp=v.cross(up).normalized();binormal=perp.cross(v)
     snowy=i==2 and R(0,1)>.43
     for f in range(3):
      o=(perp*math.cos(f*1.05)+binormal*math.sin(f*1.05))*(.044 if lod else .031)
      tri(start-o,start+o,end+v*.04,4 if snowy and f==1 else 1+j%2)
     seed=random.getstate()
     for n in range(6 if lod else 22):
      a=n*2.4;z=start+v*length*R(0,1);q=perp*math.cos(a)+binormal*math.sin(a)
      width=v.cross(q)*(.007 if lod else .0037)
      tri(z-width,z+width,z+(v*.7+q)*R(.043,.094),4 if snowy and q.z>0 else random.choice([1,2,2,3]))
     random.setstate(seed)
  mesh=b.data.meshes.new(name);mesh.from_pydata(verts,[],faces);mesh.update()
  for m in mats:mesh.materials.append(m)
  mesh.polygons.foreach_set('material_index',colors)
  data=bytearray();pack=struct.Struct('<hhhbbbB').pack
  for p in mesh.polygons:
   n=p.normal
   if n.z<0:n=-n
   for k in p.vertices:
    x,y,z=mesh.vertices[k].co
    data.extend(pack(int(x*8192),int(z*8192),-int(y*8192),int(n.x*126),int(n.z*126),-int(n.y*126),p.material_index))
  (out/(name+str(lod)+'.fir')).write_bytes(data)
  if not lod:
   obj=b.data.objects.new(name,mesh);s.collection.objects.link(obj)
 s.render.engine='CYCLES';s.cycles.samples=8;s.cycles.use_denoising=True
 prefs=b.context.preferences.addons['cycles'].preferences;prefs.compute_device_type='OPTIX';prefs.refresh_devices()
 for dev in prefs.devices:dev.use=dev.type=='OPTIX'
 s.cycles.device='GPU';s.render.resolution_x=256;s.render.resolution_y=320;s.render.resolution_percentage=100;s.render.film_transparent=True
 b.ops.object.camera_add(location=(0,-6,H*.55));s.camera=b.context.object;s.camera.data.type='ORTHO';s.camera.data.ortho_scale=max(H+.24,W*2.7)
 s.camera.rotation_euler=(up*(H*.5)-s.camera.location).to_track_quat('-Z','Y').to_euler()
 for pos in [(-2,-3,4),(3,1,4),(2,-3,1)]:
  b.ops.object.light_add(type='AREA',location=pos);o=b.context.object;o.data.energy=320;o.data.size=3;o.rotation_euler=(up*1.5-o.location).to_track_quat('-Z','Y').to_euler()
 s.render.filepath=str((out/(name+'.png')).resolve());b.ops.render.render(write_still=True)
 print('DONE',name,flush=True)
