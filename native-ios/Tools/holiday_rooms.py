"""Run from repository root with blender -b -P native-ios/tools/holiday_rooms.py."""
import bpy as b, math, random, pathlib, sys, json
from mathutils import Vector
from bpy_extras.object_utils import world_to_camera_view
out=pathlib.Path("native-ios/Resources/Holiday")
out.mkdir(exist_ok=True)
cache=pathlib.Path("../work/rooms").resolve()
cache.mkdir(parents=True,exist_ok=True)
def col(c):
 return tuple((int(c[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,)
def mat(c,tex=0,metal=0,emit=0):
 m=b.data.materials.new(c);m.use_nodes=True
 nodes=m.node_tree.nodes;link=m.node_tree.links.new
 p=nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=col(c)
 p.inputs['Metallic'].default_value=metal;p.inputs['Roughness'].default_value=.27 if metal else .62
 if emit:
  p.inputs['Emission Color'].default_value=col(c);p.inputs['Emission Strength'].default_value=emit
 if tex:
  n=nodes.new('ShaderNodeTexNoise');n.inputs['Scale'].default_value=tex;n.inputs['Detail'].default_value=6
  v=nodes.new('ShaderNodeVectorMath');v.operation='MULTIPLY';v.inputs[1].default_value=(1,16,8) if tex<10 else (1,1,1)
  link(nodes.new('ShaderNodeTexCoord').outputs['Object'],v.inputs[0]);link(v.outputs[0],n.inputs[0])
  ramp=nodes.new('ShaderNodeValToRGB')
  for e,f in zip(ramp.color_ramp.elements,(.32,1.35)):e.color=tuple(x*f for x in col(c)[:3])+(1,)
  link(n.outputs[0],ramp.inputs[0]);link(ramp.outputs[0],p.inputs['Base Color'])
  bump=nodes.new('ShaderNodeBump');bump.inputs['Strength'].default_value=.32;bump.inputs['Distance'].default_value=.008
  link(n.outputs[0],bump.inputs['Height']);link(bump.outputs[0],p.inputs['Normal'])
 return m
def cube(x,y,z,w,d,h,m,r=.008):
 b.ops.mesh.primitive_cube_add(size=1,location=(x,y,z));o=b.context.object
 for v in o.data.vertices:v.co=Vector((v.co.x*w,v.co.y*d,v.co.z*h))
 if r:
  a=o.modifiers.new('edge','BEVEL');a.width=min(r,min(w,d,h)*.47);a.segments=4
  o.modifiers.new('normals','WEIGHTED_NORMAL')
 o.data.materials.append(m);return o
def ball(x,y,z,r,m):
 b.ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=10,radius=r,location=(x,y,z));o=b.context.object;o.data.materials.append(m);return o
def lamp(pos,c,power,size,aim=None):
 b.ops.object.light_add(type='AREA' if aim else 'POINT',location=pos);o=b.context.object
 o.data.color=col(c)[:3];o.data.energy=power
 if aim:o.data.shape='DISK';o.data.size=size;o.rotation_euler=(Vector(aim)-o.location).to_track_quat('-Z','Y').to_euler()
 else:o.data.shadow_soft_size=size
def project(x,y,z):
 p=world_to_camera_view(s,cam,Vector((x,y,z)));return [round(p.x*1080),round((1-p.y)*1920)]
names='fireplace classic modern scandinavian loft library pastel observatory'.split()
for i,name in enumerate(names):
 if '--' in sys.argv and name not in sys.argv[sys.argv.index('--')+1:]:continue
 b.ops.wm.read_factory_settings(use_empty=True);s=b.context.scene;random.seed(721+i);R=random.uniform
 prefs=b.context.preferences.addons['cycles'].preferences;prefs.compute_device_type='OPTIX';prefs.refresh_devices()
 for dev in prefs.devices:dev.use=dev.type=='OPTIX'
 s.render.engine='CYCLES';s.cycles.device='GPU';s.cycles.samples=40;s.cycles.use_denoising=True;s.cycles.max_bounces=5
 s.render.resolution_x=1080;s.render.resolution_y=1920;s.render.resolution_percentage=100;s.view_settings.exposure=-.35
 b.ops.object.camera_add(location=(0,-6.8,2.04));cam=b.context.object;s.camera=cam
 cam.data.sensor_fit='VERTICAL';cam.data.lens=cam.data.sensor_height/(2*math.tan(math.radians(19.5)))
 cam.rotation_euler=(Vector((0,.25,1.62))-cam.location).to_track_quat('-Z','Y').to_euler()
 wall=mat('643833 345048 d3c9bd e9e4d8 926142 202330 937364 373640'.split()[i],27)
 oak=mat('784327 573525 a88a70 c89f73 895433 382321 925636 493b37'.split()[i],3)
 linen=mat('bb8e76 537263 d9cfc5 e5ded2 947254 4a505f b96632 7f858d'.split()[i],110)
 ivory=mat('eee0cb',54);brass=mat('cf9a55',0,.85);coal=mat('19171b',32);glass=mat('233955',0,.45,.75)
 bulb=mat('ffb765',0,0,9);snow=mat('aac7ef',0,0,.85);ember=mat('ff5520',0,0,4)
 for k in range(36):cube(0,3-k*.275,-.047,9,.273,.09,oak,.002)
 cube(0,3.12,2.6,10,.2,5.2,wall);cube(0,3,5,10,12,.2,ivory)
 for sign in (-1,1):cube(sign*3.2,0,2.5,.15,7,5,wall)
 cube(0,2.96,.09,7,.09,.18,oak)
 if i==4:
  for k in range(20):cube(0,2.97,.14+k*.25,7,.18,.248,oak,.045)
 if i in (0,1,5,6):
  for k in range(11):
   for x in (-.27,.27):cube((k-5)*.58+x,2.972,2.05,.028,.065,3.7,brass if i==5 else wall)
  for z in (.28,1.04,3.85,3.95):cube(0,2.965,z,7,.09,.052,wall)
 side=1 if i in (0,2,4,6) else -1
 wx=side*1.13;wy=2.81;ww=1.42 if i not in (2,7) else 2.35
 low=.16 if i in (2,5,7) else .85;high=3.72 if i!=3 else 3.22
 cube(wx,wy,(high+low)/2,ww,.06,high-low,glass)
 for j in range(14):
  x=wx+ww*(j-6.5)/14;h=R(.28,1.26)
  if i in (2,5,7):
   cube(x,2.768,low+h/2,ww/14,.025,h,coal,0)
   for k in range(int(h*11)):
    if R(0,1)>.4:cube(x,2.75,low+.04+.087*k,.034,.012,.032,bulb if k%3 else snow,0)
  else:
   verts=[];faces=[]
   for k in range(54):
    t=k/54;z=low+t*h*1.38
    for sign in (-1,1):
     tip=x+sign*(1-t)*R(.05,.25)
     for l in range(5):
      xx=x+(tip-x)*l/5;zz=z-(l/5)*.112
      start=len(verts);verts.extend([(xx,2.748,zz+.04),(xx,2.748,zz-.09),(tip+sign*R(0,.03),2.748,z-R(.08,.19))]);faces.append((start,start+1,start+2))
   mesh=b.data.meshes.new("pine");mesh.from_pydata(verts,[],faces);ob=b.data.objects.new("silhouette",mesh);s.collection.objects.link(ob);mesh.materials.append(mat('142740',0,0,.25))
 trim=coal if i in (2,5,7) else ivory if i==3 else oak
 for x in (-.5,0,.5):cube(wx+ww*x,2.70,(high+low)/2,.045,.13,high-low+.05,trim)
 for z in (low,high,high-.57):cube(wx,2.70,z,ww+.08,.13,.055,trim)
 if i not in (2,7):
  for k in range(10):cube(wx+side*(ww*.5-.18+k*.052),2.54+.048*math.sin(k*2),1.95,.094,.14,3.87,linen,.046)
 fx=-side*1.22
 stone=mat(['b8a692','dfd2be','63616a','f5eee8','918579','2b2a30','ba784d','515058'][i],15)
 cube(fx,2.54,2.32,1.48,.54,4.64,stone,.018)
 if i in (4,6,0):
  for row in range(24):
   for j in range(4):cube(fx-.6+j*.4+(row%2)*.09,2.248,row*.162+.08,.394,.05,.156,stone,.01)
 cube(fx,2.19,.56,1.08,.08,.85,coal,.03)
 for sign in (-1,1):cube(fx+sign*.61,2.13,.56,.14,.23,1.02,stone)
 cube(fx,2.16,1.12,1.62,.48,.115,oak if i!=5 else brass)
 cube(fx,2.08,.09,1.65,.72,.16,stone)
 for k in range(7):
  o=cube(fx+R(-.16,.16),2.03,.22+k*.035,.63,.13,.086,oak,.04);o.rotation_euler.y=R(-.37,.37)
  ball(fx+R(-.29,.29),1.96,.3,.034,ember)
 lamp((fx,1.93,.5),'ff863c',64,.29)
 if i in (0,1,4,6):
  for rad,m in ((.53,brass),(.48,coal)):
   b.ops.mesh.primitive_cylinder_add(vertices=96,radius=rad,depth=.045,location=(fx,2.17 if m==brass else 2.13,2.15),rotation=(math.pi/2,0,0));b.context.object.data.materials.append(m)
  for k in range(12):ball(fx+.42*math.sin(k*math.pi/6),2.09,2.15+.42*math.cos(k*math.pi/6),.016,brass)
  for a in (.52,-1.08):cube(fx+.16*math.sin(a),2.08,2.15+.16*math.cos(a),.022,.018,.34,brass).rotation_euler.y=a
 else:
  cube(fx,2.18,2.36,1.18,.07,1.6,brass);cube(fx,2.13,2.36,1.12,.05,1.54,linen)
  for k in range(3):ball(fx+R(-.18,.18),2.09,2.14+k*.23,.25,stone if k%2 else oak).scale.y=.06
 for k in range(3):
  h=.15+.08*k;x=fx+side*(.25+k*.12);cube(x,2,1.18+h/2,.067,.068,h,ivory,.03);ball(x,2,1.2+h,.019,bulb)
 if i in (1,4,5,6):
  for z in [1.1,1.88,2.66,3.44]:
   cube(0,2.49,z,.96,.43,.052,oak)
   for k in range(10):cube(-.4+.09*k,2.51,z+.24,.084,.29,.43+R(-.06,.06),random.choice([wall,oak,linen,ivory]))
 # lounge chair, stitched back and loose cushions
 x=side*(1.45 if i!=7 else 1.68)
 for k in (-1,1):
  for j in (-1,1):cube(x+k*.54,1.12+j*.33,.17,.067,.07,.34,brass)
 cube(x,1.12,.38,1.42,1.1,.26,linen,.12)
 for k in range(2):cube(x-.34+.68*k,.99,.55,.67,.87,.19,linen,.09)
 for k in range(7):cube(x-.6+.2*k,1.55,.86,.21,.33,.94,linen,.1).rotation_euler.x=-.14
 cube(x-side*.67,1.1,.66,.19,1.04,.48,linen,.09)
 for k in range(2):
  o=cube(x-side*.35+k*.36,1.19,.88,.53,.24,.56,ivory if k==0 else wall,.115);o.rotation_euler=(R(-.4,-.24),R(-.34,.4),R(-.18,.18))
 for k in range(4):
  o=ball(0,-.24,.01+k*.004,1,linen if k%2 else ivory);o.scale=(1.94-.066*k,1.49-.063*k,.011)
 lamp((wx,2.34,2.43),'abceff',210,1.85,(0,0,.8))
 lamp((-side*1.9,-1.35,3.62),['ffd1a1','ffdcba','fff4e5','ffede1','ffbd83','ffb670','ffcc99','f2e6ff'][i],[165,180,220,290,110,70,130,155][i],2.65,(0,1,1))
 lamp((0,.3,4.3),'ffdbb7',85,2.2,(0,0,0))
 lights=[]
 for k in range(35):
  x=-2.1+k*.124;z=3.95-.28*abs(math.sin(k*math.pi/17))
  ball(x,1.94,z,.021,bulb);lights.append(project(x,1.94,z))
  if k%6==2:lamp((x,1.92,z),'ffbd6c',5,.1)
 s.render.image_settings.file_format='PNG';s.render.filepath=str(cache/(name+'.png'))
 b.ops.render.render(write_still=True)
 data=dict(fire=project(fx,1.91,.34),window=[project(wx-ww/2,2.7,high-.62),project(wx+ww/2,2.7,max(low,1.36))],lights=lights)
 (cache/(name+'.json')).write_text(json.dumps(data))
 print('DONE',name,data['fire'],flush=True)
