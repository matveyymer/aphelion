"""Blown glass and fluted holiday ornaments, in the same packed format as the needles."""
import bpy, math, pathlib, struct
out=pathlib.Path('native-ios/Resources/Holiday')
profiles=[
 [0,.08,.15,.22,.28,.32,.4,.42,.27,.11],
 [0,.3,.56,.67,.73,.66,.55,.39,.18,.12],
 [0,.35,.57,.5,.28,.35,.52,.47,.26,.09],
 [0,.21,.29,.53,.76,.5,.23,.19,.23,.13],
 [0,.34,.62,.76,.82,.82,.76,.62,.34,.1],
 [0,.13,.25,.44,.63,.63,.44,.25,.13,.11],
 [0,.64,.65,.38,.36,.31,.24,.21,.18,.08],
 [0,.09,.23,.25,.2,.48,.56,.38,.19,.09],
 [0,.26,.45,.52,.47,.32,.31,.3,.16,.1],
 [0,.12,.37,.42,.25,.41,.37,.21,.1,.09]]
for j in range(30):
 a=j//3;b=j%3;v=[];f=[];m=[];n=36
 for k in range(28):
  t=k/27;h=min(8,k//3);u=t*9-h
  r=(profiles[a][h]*(1-u)+profiles[a][h+1]*u)*(.85+b*.09)
  for z in range(n):
   theta=z*math.tau/n
   rad=.115*r*(1+(.05+b*.05)*math.cos((6+3*b)*theta+t*b*4))
   v.append((rad*math.cos(theta),rad*math.sin(theta),.11-(1-t)*(.31 if a==0 else .21+b*.012)))
   if k:
    l=(k-1)*n+z;q=(k-1)*n+(z+1)%n
    f.extend([(l,q,l+n),(q,q+n,l+n)])
    m.extend([0 if k in ((9,19),(13,14,22),(6,21,25))[b] else 2]*2)
 mesh=bpy.data.meshes.new('glass');mesh.from_pydata(v,[],f);mesh.update()
 data=bytearray()
 for face,idx in zip(mesh.polygons,m):
  for k in face.vertices:
   p=mesh.vertices[k];x,y,z=p.co;l,u,g=p.normal
   data.extend(struct.pack('<hhhbbbB',int(x*8192),int(z*8192),-int(y*8192),int(l*126),int(g*126),-int(u*126),idx))
 (out/f'glass{j}.fir').write_bytes(data)
