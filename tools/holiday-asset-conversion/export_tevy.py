import json,hashlib,numpy as np
from pathlib import Path
from pxr import Usd,UsdGeom,UsdShade,Sdf,Vt,Gf,UsdUtils
D=Path(__file__).parent;g=json.loads((D/'tevy-decoded.gltf').read_text());b=(D/'tevy-decoded.bin').read_bytes()
T={5121:np.uint8,5120:np.int8,5123:np.uint16,5122:np.int16,5125:np.uint32,5126:np.float32};N={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
def read(idx):
 a=g['accessors'][idx];v=g['bufferViews'][a['bufferView']];t=np.dtype(T[a['componentType']]);n=N[a['type']];count=a['count'];o=(a.get('byteOffset',0)+v.get('byteOffset',0));stride=v.get('byteStride',t.itemsize*n)
 x=np.ndarray((count,n),dtype=t,buffer=b,offset=o,strides=(stride,t.itemsize)).copy()
 if a.get('normalized'):x=np.maximum(x.astype(np.float32)/np.iinfo(t).max,-1)
 return x
parts={}
for no in g['nodes']:
 if no['name'] not in ['branches','needles','stand','trunk']:continue
 for i,p in enumerate(g['meshes'][no['mesh']]['primitives']):
  a=p['attributes'];pos=read(a['POSITION'])*np.array(no['scale'])+np.array(no['translation']);norm=read(a['NORMAL']);norm/=np.maximum(np.linalg.norm(norm,axis=1)[:,None],1e-5)
  uv=read(a['TEXCOORD_0']) if 'TEXCOORD_0' in a else None
  if uv is not None:uv[:,1]=1-uv[:,1]
  parts[no['name']+str(i)]=dict(p=pos,n=norm,uv=uv,f=read(p['indices']).reshape(-1,3).astype('i4'),mat=g['materials'][p['material']])
pts=np.concatenate([p['p'] for p in parts.values()]);lo,hi=pts.min(0),pts.max(0);center=np.array([(lo[0]+hi[0])/2,lo[1],(lo[2]+hi[2])/2]);scale=3/(hi[1]-lo[1])
for p in parts.values():p['p']=(p['p']-center)*scale
out=D/'tevy-fir.usdc';out.unlink(missing_ok=True);stage=Usd.Stage.CreateNew(str(out));UsdGeom.SetStageUpAxis(stage,'Y');UsdGeom.SetStageMetersPerUnit(stage,1);root=UsdGeom.Xform.Define(stage,'/Fir');stage.SetDefaultPrim(root.GetPrim());UsdGeom.Scope.Define(stage,'/Fir/Materials')
for name,p in parts.items():
 path='/Fir/Materials/'+name;mat=UsdShade.Material.Define(stage,path);s=UsdShade.Shader.Define(stage,path+'/Surface');s.CreateIdAttr('UsdPreviewSurface')
 P=p['mat']['pbrMetallicRoughness'];s.CreateInput('roughness',Sdf.ValueTypeNames.Float).Set(.85);s.CreateInput('metallic',Sdf.ValueTypeNames.Float).Set(0.);s.CreateInput('useSpecularWorkflow',Sdf.ValueTypeNames.Int).Set(1);s.CreateInput('specularColor',Sdf.ValueTypeNames.Color3f).Set(Gf.Vec3f(.02));color=P.get('baseColorFactor',[1,1,1,1]);s.CreateInput('diffuseColor',Sdf.ValueTypeNames.Color3f).Set(Gf.Vec3f(*color[:3]))
 def tex(label,index,srgb):
  read=UsdShade.Shader.Define(stage,path+'/UV_'+label);read.CreateIdAttr('UsdPrimvarReader_float2');read.CreateInput('varname',Sdf.ValueTypeNames.Token).Set('st');read.CreateOutput('result',Sdf.ValueTypeNames.Float2)
  t=UsdShade.Shader.Define(stage,path+'/'+label);t.CreateIdAttr('UsdUVTexture');t.CreateInput('file',Sdf.ValueTypeNames.Asset).Set(Sdf.AssetPath('tex'+str(index)+'.png'));t.CreateInput('st',Sdf.ValueTypeNames.Float2).ConnectToSource(read.ConnectableAPI(),'result');t.CreateInput('sourceColorSpace',Sdf.ValueTypeNames.Token).Set('sRGB' if srgb else 'raw');t.CreateInput('wrapS',Sdf.ValueTypeNames.Token).Set('repeat');t.CreateInput('wrapT',Sdf.ValueTypeNames.Token).Set('repeat');t.CreateOutput('rgb',Sdf.ValueTypeNames.Float3);t.CreateOutput('a',Sdf.ValueTypeNames.Float)
  return t
 if 'baseColorTexture' in P:
  ti=g['textures'][P['baseColorTexture']['index']]['source'];t=tex('Color',ti,True);t.CreateInput('scale',Sdf.ValueTypeNames.Float4).Set(Gf.Vec4f(*color));s.GetInput('diffuseColor').ConnectToSource(t.ConnectableAPI(),'rgb')
  if p['mat'].get('alphaMode')=='MASK':
   s.CreateInput('opacity',Sdf.ValueTypeNames.Float).ConnectToSource(t.ConnectableAPI(),'a');s.CreateInput('opacityThreshold',Sdf.ValueTypeNames.Float).Set(.5)
 # avoid tangent-space normal mapping portability issue on iOS; authentic texture and supplied normals retained.
 mat.CreateSurfaceOutput().ConnectToSource(s.ConnectableAPI(),'surface')
 m=UsdGeom.Mesh.Define(stage,'/Fir/'+name);m.CreateSubdivisionSchemeAttr('none');m.CreateDoubleSidedAttr(p['mat'].get('doubleSided',False));m.CreatePointsAttr(Vt.Vec3fArray.FromNumpy(p['p'].astype('f4')));m.CreateFaceVertexCountsAttr(Vt.IntArray.FromNumpy(np.full(len(p['f']),3,dtype='i4')));m.CreateFaceVertexIndicesAttr(Vt.IntArray.FromNumpy(p['f'].ravel()));m.CreateNormalsAttr(Vt.Vec3fArray.FromNumpy(p['n'].astype('f4')));m.SetNormalsInterpolation('vertex');m.CreateExtentAttr(Vt.Vec3fArray([Gf.Vec3f(*p['p'].min(0)),Gf.Vec3f(*p['p'].max(0))]))
 if p['uv'] is not None:UsdGeom.PrimvarsAPI(m).CreatePrimvar('st',Sdf.ValueTypeNames.TexCoord2fArray,'vertex').Set(Vt.Vec2fArray.FromNumpy(p['uv'].astype('f4')))
 UsdShade.MaterialBindingAPI.Apply(m.GetPrim()).Bind(mat)
stage.GetRootLayer().Save(); package=D/'tevy-fir.usdz';package.unlink(missing_ok=True);assert UsdUtils.CreateNewARKitUsdzPackage(Sdf.AssetPath(str(out)),str(package))
pts=np.concatenate([p['p'] for p in parts.values()]);lo,hi=pts.min(0),pts.max(0);fol=parts['needles0']['p'];profile=[]
for h in np.arange(0,1.001,.1):
 sel=fol[np.abs(fol[:,1]-h*3)<.16];rho=np.hypot(sel[:,0],sel[:,2]);profile.append({'h':round(float(h),2),'radiusP90':float(np.percentile(rho,90)) if len(rho) else 0,'radiusMax':float(rho.max()) if len(rho) else 0})
report={'asset':'Tevy Christmas Tree v1 LOD0, undecorated adaptation','source':'https://tevy.dev/models/christmas-tree','download':'https://tevy.dev/models/christmas-tree/v1/lod0.glb','license':'CC0-1.0','changes':'Removed baubles, ornaments, and light meshes; transcoded source colors and foliage alpha; matte PBR, normalized to 3m height. Stand included.','axis':'Y','height':3.,'boundsMin':lo.tolist(),'boundsMax':hi.tolist(),'width':float(hi[0]-lo[0]),'depth':float(hi[2]-lo[2]),'triangles':sum(len(p['f']) for p in parts.values()),'profile':profile,'bytes':package.stat().st_size,'sha256':hashlib.sha256(package.read_bytes()).hexdigest()}
(D/'tevy-manifest.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
np.savez(D/'tevy-preview.npz',**{name+'_'+key:p[key] for name,p in parts.items() for key in ['p','f','uv','n'] if p[key] is not None})
