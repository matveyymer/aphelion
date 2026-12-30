"""Original miniature sculptures. One mesh per piece and gift wrap, rendered in Cycles."""
import bpy as b, math, pathlib, struct, colorsys, json
from mathutils import Vector as V
out=pathlib.Path('native-ios/Resources/Holiday')
def paint(j):
 o=b.context.object;o.data.materials.append(mats[j]);o['paint']=j
 for p in o.data.polygons:p.use_smooth=True
 return o
def orb(x,y,z,r,j,h=1):
 b.ops.mesh.primitive_uv_sphere_add(segments=14,ring_count=8,radius=r,location=(x,y,z));o=paint(j);o.scale.z=h;return o
def rod(a,c,r,j,tip=None):
 d=V(c)-V(a);b.ops.mesh.primitive_cone_add(vertices=16,radius1=r,radius2=r if tip is None else tip,depth=d.length,location=(V(a)+V(c))/2)
 o=paint(j);o.rotation_euler=d.to_track_quat('Z','Y').to_euler()
 for p in o.data.polygons:p.use_smooth=len(p.vertices)==4
 return o
def block(x,y,z,w,d,h,j,r=.025):
 b.ops.mesh.primitive_cube_add(size=1,location=(x,y,z));o=paint(j)
 for v in o.data.vertices:v.co=V((v.co.x*w,v.co.y*d,v.co.z*h))
 mod=o.modifiers.new('soft','BEVEL');mod.width=r;mod.segments=2;o.modifiers.new('normals','WEIGHTED_NORMAL')
 return o
def hoop(x,y,z,r,j,angle=0):
 b.ops.mesh.primitive_torus_add(major_radius=r,minor_radius=.018,major_segments=32,minor_segments=6,location=(x,y,z),rotation=(angle,0,.3));return paint(j)
def build(k,t):
 rod((0,0,0),(0,0,.058),.34,1);rod((0,0,.055),(0,0,.072),.326,2)
 if k in [0,1,2,3,8]:
  for side in (-1,1):
   x=side*.117;rod((x,0,.12),(x,0,.36),.08,1,.065);orb(x,-.044,.135,.101,0,.7)
   end=(side*(.28+t*.018),-.09,.365+(.08*t if side>0 else 0))
   rod((side*.15,0,.53),end,.063,0);orb(*end,.076,2)
  if k==3:
   block(0,0,.47,.36,.25,.32,0);block(0,0,.78,.52,.39,.38,4,.07);block(0,-.191,.79,.43,.07,.21,1)
   for j in range(t+1):
    x=(j-t/2)*.07;rod((x,0,.94),(x,0,1.08),.015,2);orb(x,0,1.08,.032,0)
  elif k==2:
   block(0,.14,.49,.45,.23,.47,0);orb(0,0,.45,.2,4,1.1);orb(0,0,.825,.284,4);orb(0,-.101,.833,.232,2,.82)
   hoop(0,0,.619,.193,0)
   for j in range(t+1):orb((j-t/2)*.046,-.194,.477,.024,0)
  else:
   orb(0,0,.452,.185,0,1.22);orb(0,0,.8,.241,1 if k==0 else 4)
  if k!=2:
   for side in (-1,1):
    e=orb(side*.088,-.217,.823,.051,1 if k in [1,8] else 3,1.24);e.rotation_euler.y=side*(.22+.1*t)
  if k==0:
   for side in (-1,1):
    for j in range(3):
     mid=(side*(.32+.04*j),.12,.78-j*.17)
     rod((0,.09,.5),mid,.029,2);rod(mid,(side*(.46+t*.016),0,.72-j*.22),.028,0,0)
    rod((side*.09,0,.98),(side*.18,0,1.14+.035*t),.062,0,0)
   orb(0,-.182,.48,.056,2,1.4)
  if k==1:
   rod((0,.12,.18),(0,.1,.63),.34,0,.15);hoop(0,0,.97,.205,2)
   for a in range(3+t):
    q=a*math.tau/(3+t);rod((.19*math.cos(q),.19*math.sin(q),.97),(.22*math.cos(q),.22*math.sin(q),1.11),.045,2,0)
  if k==8:
   rod((0,0,.94),(.06*t,0,1.25),.27,0,.017);orb(.06*t,0,1.25,.069,4)
   orb(0,-.237,.765,.056,2);hoop(0,0,.62,.19,0)
 elif k==4:
  rod((0,0,.07),(0,0,.54),.042,2);orb(0,0,.65,.335,0)
  for j in range(1+t):hoop(0,0,.65,.38+j*.034,2 if j%2==0 else 4,.25+.12*t)
  orb(.36,0,1,.074,4)
 elif k==5:
  for j in range(3):
   a=math.tau*j/3;rod((.28*math.cos(a),.28*math.sin(a),.07),(0,0,.65),.028,2)
  orb(0,0,.64,.1,1)
  def at(x):return (x,-x*.4,.78+x*(.4+.19*t))
  rod(at(-.34),at(.32),.113,0,.16);rod(at(.32),at(.37),.17,2);rod(at(.37),at(.38),.145,3)
  for l in (-.23,.14):rod(at(l),at(l+.027),.16,1)
 elif k==6:
  rod((0,0,.16),(0,0,.89),.17,4,.142);rod((0,0,.89),(0,0,1.21),.15,0,0);orb(0,-.136,.7,.101,2);orb(0,-.167,.7,.083,3)
  for j in range(3+t):
   q=math.tau*j/(3+t);rod((.26*math.cos(q),.26*math.sin(q),.07),(0,0,.65),.07,0,.01)
 elif k==7:
  rod((0,0,.07),(0,0,.62),.034,2);orb(0,0,.71,.21,1);hoop(0,0,.73,.26,2,.63)
  for side in (-1,1):
   for j in range(2+t):block(side*(.25+j*.06),0,.71,.056,.056,.32,3,.006)
  rod((0,0,.91),(0,0,1.09),.02,2);orb(0,0,1.1,.065,0)
 else:
  orb(0,0,.349,.29,4);orb(0,0,.795,.234,4);hoop(0,0,.615,.221,0)
  for side in (-1,1):orb(side*.086,-.216,.844,.032,1)
  rod((0,-.214,.785),(0,-.4,.78),.049,2,0);rod((0,0,.985),(0,0,1.12+t*.035),.176,0);hoop(0,0,.992,.225,1)
  for j in range(3):orb(0,-.28,.22+j*.114,.031,1)
for i in range(50):
 b.ops.wm.read_factory_settings(use_empty=True);s=b.context.scene
 prefs=b.context.preferences.addons['cycles'].preferences;prefs.compute_device_type='OPTIX';prefs.refresh_devices()
 for dev in prefs.devices:dev.use=dev.type=='OPTIX'
 s.render.engine='CYCLES';s.cycles.device='GPU';s.cycles.samples=6;s.cycles.use_denoising=True
 s.render.resolution_x=s.render.resolution_y=192;s.render.resolution_percentage=100;s.render.film_transparent=True
 mats=[];colors=[colorsys.hsv_to_rgb((i*.618+.96)%1,.76,.83),(.12,.145,.22),(1,.72,.32),(.35,.92,1),(.94,.96,1)]
 for j,c in enumerate(colors):
  m=b.data.materials.new('enamel');m.use_nodes=True;p=m.node_tree.nodes.get('Principled BSDF')
  p.inputs['Base Color'].default_value=tuple(x**2.2 for x in c)+(1,);p.inputs['Roughness'].default_value=.245;p.inputs['Metallic'].default_value=.68 if j==2 else .18;mats.append(m)
 b.ops.object.camera_add(location=(1.7,-4.3,2.12));s.camera=b.context.object;s.camera.data.type='ORTHO';s.camera.data.ortho_scale=1.54
 s.camera.rotation_euler=(V((0,0,.58))-s.camera.location).to_track_quat('-Z','Y').to_euler()
 for pos in [(-2,-3,4),(3,1,3),(2,-3,1)]:
  b.ops.object.light_add(type='AREA',location=pos);o=b.context.object;o.data.energy=225;o.data.size=2;o.rotation_euler=(V((0,0,.55))-o.location).to_track_quat('-Z','Y').to_euler()
 for kind in ['prize','wrap']:
  if kind=='prize':build(i//5,i%5)
  else:
   h=.58+.048*(i%6);w=.8+.04*(i%4);j=2 if i%2 else 4
   block(0,0,h/2,w,w,h,0);block(0,0,h,w+.04,w+.04,.108,0)
   for x,y in [(.112,w+.056),(w+.056,.112)]:block(0,0,h/2+.023,x,y,h+.085,j,.01)
   for side in [-1,1]:hoop(.106*side,0,h+.154,.116,j,1.32)
   for n in range(i%5+1):orb((n-i%5/2)*.114,-w/2-.014,h*.45,.035,2)
  b.context.view_layer.update();dg=b.context.evaluated_depsgraph_get();data=bytearray()
  for obj in list(s.objects):
   if obj.type!='MESH':continue
   o=obj.evaluated_get(dg);mesh=o.data;mesh.calc_loop_triangles();M=o.matrix_world;N=M.to_3x3().inverted().transposed()
   for tri in mesh.loop_triangles:
    for k in tri.vertices:
     v=mesh.vertices[k];x,y,z=M@v.co;l,u,g=(N@(v.normal if tri.use_smooth else tri.normal)).normalized()
     data.extend(struct.pack('<hhhbbbB',int(x*8192),int(z*8192),-int(y*8192),int(l*126),int(g*126),-int(u*126),obj['paint']))
  key=kind+str(i);(out/(key+'.fir')).write_bytes(data)
  s.render.filepath=str((out/(key+'.png')).resolve());b.ops.render.render(write_still=True)
  for obj in list(s.objects):
   if obj.type=='MESH':b.data.objects.remove(obj,do_unlink=True)
 print(i,flush=True)
