"""Review a real collection with the exported meshes from the application bundle."""
import bpy as b, pathlib, struct, colorsys, math
from mathutils import Vector as V
root=pathlib.Path('native-ios/Resources/Holiday').resolve()
b.ops.wm.read_factory_settings(use_empty=True);s=b.context.scene
prefs=b.context.preferences.addons['cycles'].preferences;prefs.compute_device_type='OPTIX';prefs.refresh_devices()
for dev in prefs.devices:dev.use=dev.type=='OPTIX'
s.render.engine='CYCLES';s.cycles.device='GPU';s.cycles.samples=24;s.cycles.use_denoising=True
s.render.resolution_x=1080;s.render.resolution_y=1920;s.render.resolution_percentage=100
s.view_settings.view_transform='Standard'
b.ops.object.camera_add(location=(0,-6.8,2.04));cam=b.context.object;s.camera=cam
cam.data.sensor_fit='VERTICAL';cam.data.lens=cam.data.sensor_height/(2*math.tan(math.radians(19.5)))
cam.rotation_euler=(V((0,.25,1.62))-cam.location).to_track_quat('-Z','Y').to_euler()
b.ops.mesh.primitive_plane_add(size=2);p=b.context.object;p.parent=cam;p.location=(0,0,-12);p.scale=(12*math.tan(math.radians(19.5))*9/16,12*math.tan(math.radians(19.5)),1)
m=b.data.materials.new('back');m.use_nodes=True;p.data.materials.append(m)
tex=m.node_tree.nodes.new('ShaderNodeTexImage');tex.image=b.data.images.load(str(root/'fireplace.jpg'))
em=m.node_tree.nodes.new('ShaderNodeEmission');m.node_tree.links.new(tex.outputs[0],em.inputs[0]);m.node_tree.links.new(em.outputs[0],m.node_tree.nodes['Material Output'].inputs[0])
def mesh(key,pos,scale,i=0):
 vs=[];cs=[]
 for x,y,z,l,u,g,j in struct.iter_unpack('<hhhbbbB',(root/(key+'.fir')).read_bytes()):
  vs.append((x/8192,-z/8192,y/8192));cs.append(j)
 geo=b.data.meshes.new(key);geo.from_pydata(vs,[],[(k,k+1,k+2) for k in range(0,len(vs),3)])
 colors=[colorsys.hsv_to_rgb((i*.618+.96)%1,.76,.83),(.12,.145,.22),(1,.72,.32),(.35,.92,1),(.94,.96,1)]
 if key.startswith('spruce'):colors=[(.31,.15,.08),(.04,.23,.13),(.1,.39,.24),(.25,.55,.34),(.9,.95,1)]
 if key.startswith('glass'):colors=[(1,.73,.3),(.2,.4,.8),[(.78,.07,.18),(.48,.81,1),(.96,.66,.16)][i%3]]
 for c in colors:
  mat=b.data.materials.new('coat');mat.use_nodes=True;n=mat.node_tree.nodes['Principled BSDF'];n.inputs['Base Color'].default_value=tuple(v**2.2 for v in c)+(1,);n.inputs['Roughness'].default_value=.64 if key.startswith('spruce') else .19;geo.materials.append(mat)
 geo.polygons.foreach_set('material_index',cs[::3]);o=b.data.objects.new(key,geo);s.collection.objects.link(o);o.location=pos;o.scale=(scale,)*3
mesh('spruce0',(0,0,0),1)
for k in range(34):
 t=.22+k%6*.118;a=k//6*math.pi/3+k%6*.49-.34;r=1.23*(1-t)*.8+.084
 mesh('glass'+str(k%30),(r*math.sin(a),-r*math.cos(a),3*t+.15),1,k)
for i in range(3):mesh('prize'+str(i*10+2),((i-1)*.32,-.91,0),.29,i*10+2)
mesh('wrap3',(-.74,-.45,0),.43,3);mesh('wrap12',(.72,-.41,0),.49,12)
for pos in [(-2,-3,4),(3,1,3),(2,-3,1)]:
 b.ops.object.light_add(type='AREA',location=pos);o=b.context.object;o.data.energy=165;o.data.size=2;o.rotation_euler=(V((0,0,1.5))-o.location).to_track_quat('-Z','Y').to_euler()
s.render.filepath=str(pathlib.Path('../outputs/Aphelion-Holiday.png').resolve());b.ops.render.render(write_still=True)
