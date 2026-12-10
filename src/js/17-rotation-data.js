// ===== Физика движения: периоды из законов Кеплера, вращение тел, плоскости орбит спутников =====
// Периоды вращения (сутки; минус — обратное вращение).
const ROT={sun:25.38,mercury:58.646,venus:-243.018,earth:.99726958,mars:1.0259568,jupiter:.41354,saturn:.44401,uranus:-.71833,neptune:.67125,pluto:-6.3872,
 ceres:.3781,haumea:.1631,makemake:.9511,eris:15.79,gonggong:.9333,quaoar:.7375,sedna:.42,
 halley:2.2,halebopp:.493,swift:2.8,'67p':.5167,neowise:.3125,encke:.4583,
 acA:28,acB:36.7,proxima:83.2};
// Измеренное несинхронное вращение. Текущее положение осей из этих данных не следует.
const CHAOTIC_SPIN=new Set(["hyperion","nix","hydra"]);
// Положение северного полюса вращения (α, δ, J2000): плоскость экватора планеты, в которой лежат орбиты её спутников
const POLE={earth:[0,90],mercury:[281.01,61.414],mars:[317.681,52.886],jupiter:[268.057,64.495],saturn:[40.589,83.537],uranus:[257.311,-15.175],neptune:[299.36,43.46],pluto:[132.993,-6.163]};
// Наклон орбиты аппаратов к экватору планеты, градусы; спутников с заметным наклоном
const INCL={iss:51.64,tiangong:41.47,hubble:28.47,chandra:76,tess:37,mro:92.7,bepi:90,iapetus:15.47,nereid:32.55};
function eq2ecl(v){return [v[0],v[1]*Math.cos(OBL)+v[2]*Math.sin(OBL),-v[1]*Math.sin(OBL)+v[2]*Math.cos(OBL)];}
const cross3=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
const PB={};
for(const id in POLE){
  const a=POLE[id][0]*D2R,d=POLE[id][1]*D2R;
  const n=[Math.cos(d)*Math.cos(a),Math.cos(d)*Math.sin(a),Math.sin(d)],u=[-Math.sin(a),Math.cos(a),0];
  PB[id]={n:eq2ecl(n),u:eq2ecl(u),v:eq2ecl(cross3(n,u))};
}
// Эксцентриситеты орбит спутников (средние значения)
const ECC={moon:.0549,phobos:.0151,deimos:.0003,io:.0041,europa:.0094,ganymede:.0013,callisto:.0074,amalthea:.0032,himalia:.1586,elara:.2108,pasiphae:.409,sinope:.25,thebe:.0175,metis:.0002,adrastea:.0015,
 mimas:.0196,enceladus:.0047,tethys:.0001,dione:.0022,rhea:.0010,titan:.0288,hyperion:.1230,iapetus:.0286,phoebe:.1635,epimetheus:.0098,janus:.0068,pandora:.0042,prometheus:.0022,atlas:.0012,pan:.0000,
 miranda:.0013,ariel:.0012,umbriel:.0039,titania:.0011,oberon:.0014,puck:.0001,portia:.0001,caliban:.159,sycorax:.5219,
 triton:.000016,nereid:.7507,proteus:.0005,larissa:.0014,galatea:.0001,despina:.0001,thalassa:.0002,naiad:.0003,
 charon:.0002,nix:.002,hydra:.006,styx:.0058,kerberos:.0033,dysnomia:.0062,hiiaka:.0513,namaka:.249,weywot:.14};
let hid=0;
for(const o of OBJS){
  if(ROT[o.id]!==undefined)o.rot=ROT[o.id];
  o.ph=(hid++*2.399963)%6.2832;
  if(o.mode!=='moon')continue;
  const par=o.parent,pb=PB[par.id];
  if(ECC[o.id]!==undefined&&!o.lonFn){o.ecc=ECC[o.id];o.ecw=(hid*1.713)%6.2832;}
  if(!o.isCraft&&o.cat==='moon'&&!CHAOTIC_SPIN.has(o.id))o.rot=o.P; // модель приливного захвата
  if(pb&&!o.lonFn){
    let u=pb.u,v=pb.v;
    if(INCL[o.id]!==undefined){
      const N=(hid*2.7)%6.2832,i=INCL[o.id]*D2R,cN=Math.cos(N),sN=Math.sin(N);
      const u0=[cN*pb.u[0]+sN*pb.v[0],cN*pb.u[1]+sN*pb.v[1],cN*pb.u[2]+sN*pb.v[2]],v0=cross3(pb.n,u0);
      u=u0;v=[v0[0]*Math.cos(i)+pb.n[0]*Math.sin(i),v0[1]*Math.cos(i)+pb.n[1]*Math.sin(i),v0[2]*Math.cos(i)+pb.n[2]*Math.sin(i)];
    }
    o.basis={u,v};
  }
}
// Зональные ветры (слои атмосферы вращаются с разной скоростью), рад/сутки относительно ядра: [режим, скорость]
// 1 — полосы с чередующимся направлением, 2 — весь слой облаков целиком (суперротация Венеры, период около 4 суток)
const ZON={jupiter:[1,.12],saturn:[1,.45],uranus:[1,.5],neptune:[1,1.2],venus:[2,-1.5]};
