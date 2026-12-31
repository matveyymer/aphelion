import bpy,json,sys
from pathlib import Path
p=Path(sys.argv[-1]); inp=json.loads(p.read_text())
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
out=[]
for item in inp:
    m=bpy.data.meshes.new('source');m.from_pydata(item['points'],[],item['faces']);m.update()
    obj=bpy.data.objects.new('asset',m);bpy.context.collection.objects.link(obj);bpy.context.view_layer.objects.active=obj;obj.select_set(True)
    if item['uv']:
      uv=m.uv_layers.new(name='st')
      for i,v in enumerate(item['uv']):uv.data[i].uv=v
    for i in range(item['materials']):m.materials.append(bpy.data.materials.new('slot_'+str(i)))
    for i,poly in enumerate(m.polygons):poly.material_index=item['mat_ids'][i];poly.use_smooth=True
    mod=obj.modifiers.new('Mobile mesh simplification','DECIMATE');mod.ratio=item['ratio'];mod.use_collapse_triangulate=True
    bpy.ops.object.modifier_apply(modifier=mod.name)
    m=obj.data
    out.append(dict(path=item['path'],points=[list(v.co) for v in m.vertices],faces=[list(p.vertices) for p in m.polygons],uv=[list(v.uv) for v in m.uv_layers.active.data] if m.uv_layers.active else [],mat_ids=[p.material_index for p in m.polygons],normals=[list(v.normal) for v in m.vertices]))
    bpy.data.objects.remove(obj,do_unlink=True)
p.write_text(json.dumps(out))
