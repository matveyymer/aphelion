import subprocess,tempfile,json
from pathlib import Path
from pxr import UsdGeom,Vt,Gf
def decimate(clean,target_faces=18000):
    items=[]
    mesh_faces=[]
    for q in clean.Traverse():
        if q.IsA(UsdGeom.Mesh):
            m=UsdGeom.Mesh(q);counts=m.GetFaceVertexCountsAttr().Get();mesh_faces.append((q,m,len(counts),sum(n-2 for n in counts)))
    total=sum(t for _,_,n,t in mesh_faces)
    if total <= target_faces:return
    for q,m,n,t in mesh_faces:
        if t<2500:continue
        counts=m.GetFaceVertexCountsAttr().Get();idx=m.GetFaceVertexIndicesAttr().Get();points=m.GetPointsAttr().Get();faces=[];i=0
        for c in counts:faces.append(list(idx[i:i+c]));i+=c
        subsets=UsdGeom.Subset.GetAllGeomSubsets(m);mat_ids=[0]*n
        for si,s in enumerate(subsets,1):
            for fi in s.GetIndicesAttr().Get():mat_ids[fi]=si
        uvp=UsdGeom.PrimvarsAPI(q).GetPrimvar('st');uv=[]
        if uvp and uvp.HasValue():
            u=uvp.ComputeFlattened();interp=uvp.GetInterpolation()
            if interp=='faceVarying':uv=[list(x) for x in u]
            elif interp in ['vertex','varying']:uv=[list(u[x]) for x in idx]
        items.append(dict(path=str(q.GetPath()),points=[list(x) for x in points],faces=faces,uv=uv,materials=len(subsets)+1,mat_ids=mat_ids,ratio=min(1,max(500,target_faces*t/total)/t)))
    with tempfile.TemporaryDirectory() as temp:
      p=Path(temp)/'mesh.json';p.write_text(json.dumps(items));subprocess.run(['blender','-b','-t','2','--factory-startup','--python',str(Path(__file__).with_name('decimate_blender.py')),'--',str(p)],check=True,stdout=subprocess.DEVNULL)
      for item in json.loads(p.read_text()):
        q=clean.GetPrimAtPath(item['path']);m=UsdGeom.Mesh(q)
        m.GetPointsAttr().Set(Vt.Vec3fArray([Gf.Vec3f(*x) for x in item['points']]));m.GetFaceVertexCountsAttr().Set(Vt.IntArray([len(f) for f in item['faces']]));m.GetFaceVertexIndicesAttr().Set(Vt.IntArray([i for f in item['faces'] for i in f]))
        api=UsdGeom.PrimvarsAPI(q)
        for pv in api.GetPrimvars():api.RemovePrimvar(pv.GetPrimvarName())
        if item['uv']:
          from pxr import Sdf
          api.CreatePrimvar('st',Sdf.ValueTypeNames.TexCoord2fArray,UsdGeom.Tokens.faceVarying).Set(Vt.Vec2fArray([Gf.Vec2f(*uv) for uv in item['uv']]))
        m.GetNormalsAttr().Set(Vt.Vec3fArray([Gf.Vec3f(*n) for n in item['normals']]));m.SetNormalsInterpolation(UsdGeom.Tokens.vertex)
        m.GetExtentAttr().Set(UsdGeom.PointBased.ComputeExtent(m.GetPointsAttr().Get()));m.GetSubdivisionSchemeAttr().Set('none')
        for si,s in enumerate(UsdGeom.Subset.GetAllGeomSubsets(m),1):s.GetIndicesAttr().Set(Vt.IntArray([i for i,v in enumerate(item['mat_ids']) if v==si]))
