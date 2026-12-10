// ---- Физика: сохранение переключателей, загрузка эфемерид JPL (интерфейс — в «Математической точности», p10k.js) ----
function physSave(){try{localStorage.setItem('ss_phys',JSON.stringify(PHYS));}catch(e){}}
function physApply(){
  const e=NBS.eng;if(e){e.gr=PHYS.gr?NB_C:0;e.adapt=!!PHYS.adapt;}
  for(const S of NBS.subs){S.e.j2=PHYS.j2&&S.e.j2def?S.e.j2def:null;S.e.gr=PHYS.gr?NB_C:0;}
  NBS.base=NBS.eng?NBS.eng.diag():null; // после смены модели отсчёт дрейфа начинается заново
}
physApply();
const EPHST={src:'none',msg:''};
const CRAFT_IDS={voyager1:-31,voyager2:-32,pioneer10:-23,pioneer11:-24,newhorizons:-98,jwst:-170,soho:-21};
function craftEphemerisValid(data){
  return data?.schema===1&&data.source==='JPL Horizons'&&
    data.frame==='ECLIPJ2000'&&data.center===10&&data.time==='TDB'&&data.units==='AU-D'&&
    Object.keys(data.tracks||{}).length===Object.keys(CRAFT_IDS).length&&Object.entries(CRAFT_IDS).every(([id,num])=>{
      const track=data.tracks?.[id];
      return track?.id===num&&typeof track.solution==='string'&&/^[\w.+-]+$/.test(track.solution)&&
        Number.isFinite(track.first)&&Number.isFinite(track.step)&&track.step>0&&Array.isArray(track.states)&&
        track.states.length>=2&&track.states.every(v=>Array.isArray(v)&&v.length===6&&v.every(Number.isFinite));
    });
}
(async function(){
  try{
    const response=await fetch('ephem/spacecraft.json');
    const data=response.ok?await response.json():null;
    if(craftEphemerisValid(data)){CRAFT_EPH=data.tracks;NBS.eng=null;}
  }catch(e){}
})();
function ephValid(j){
  return j?.schema===2&&j.frame==='ECLIPJ2000'&&j.center===10&&j.time==='TDB'&&j.units==='AU-D'&&
    Array.isArray(j.epochs)&&j.epochs.length>0&&j.epochs.every((d,i)=>Number.isFinite(d)&&(i===0||d>j.epochs[i-1]))&&
    EPH_IDS.every(id=>{
      const states=j.bodies?.[id];
      return typeof j.solutions?.[id]==='string'&&j.solutions[id].length>0&&Array.isArray(states)&&
        states.length===j.epochs.length&&states.every(v=>Array.isArray(v)&&v.length===6&&v.every(Number.isFinite));
    });
}
function ephUse(j,src){
  if(!ephValid(j))return false;
  if(EPHST.src==='jpl'&&src!=='jpl')return false;
  EPH=j;NBS.eng=null;EPHST.src=src;return true;
}
function lunarUse(buffer){
  if(!buffer||buffer.byteLength<=20)return false;
  const data=new DataView(buffer);
  if(!Number.isFinite(data.getFloat64(0,true))||data.getFloat64(8,true)!==345600||
     data.getUint32(16,true)!==13||(data.byteLength-20)%(24*13)!==0)return false;
  LUNAR=data;NBS.eng=null;return true;
}
function lunarDecode(base64){
  return Uint8Array.from(atob(base64),c=>c.charCodeAt(0)).buffer;
}
(async function(){
  try{
    const [planet,lunar]=await Promise.allSettled([
      fetch('ephem/de.json').then(r=>r.ok?r.json():null),
      fetch('ephem/moon.bin').then(r=>r.ok?r.arrayBuffer():null)
    ]);
    if(!LUNAR&&!(lunar.status==='fulfilled'&&lunarUse(lunar.value))){
      try{lunarUse(lunarDecode(localStorage.getItem('aph_lunar')||''));}catch(e){}
    }
    if(EPHST.src==='jpl')return;
    try{
      const saved=JSON.parse(localStorage.getItem('aph_eph')||'null');
      if(saved?.source==='JPL Horizons'&&ephUse(saved,'cache'))return;
    }catch(e){}
    if(planet.status==='fulfilled')ephUse(planet.value,'file');
  }catch(e){}
})();
async function ephFetchJPL(){
  const cap=window.Capacitor;
  const http=cap?.isNativePlatform?.()?cap.Plugins?.CapacitorHttp:null;
  const root='https://raw.githubusercontent.com/matveyymer/aphelion/main/www/ephem/';
  const planets=await requestOta(root+'horizons.json',true,http);
  if(planets?.source!=='JPL Horizons'||!ephUse(planets,'jpl'))throw Error('Некорректный файл Horizons');
  localStorage.setItem('aph_eph',JSON.stringify(planets));
  if(!LUNAR){
    const file=await requestOta('https://api.github.com/repos/matveyymer/aphelion/contents/www/ephem/moon.bin?ref=main',true,http);
    if(file.encoding!=='base64'||!lunarUse(lunarDecode(file.content)))throw Error('Некорректный файл Луны');
    localStorage.setItem('aph_lunar',file.content);
  }
}
// ---- Динамика вращения планет: ось s (единичный вектор момента импульса) прецессирует под действием гравитационных моментов ----
// Момент от точечного тела массы GM на расстоянии r вдоль r̂: τ = 3·GM/r³·(C−A)·(r̂·ŝ)·(r̂×ŝ), поэтому
//   ds/dt = 3·GM·H/(r³·ω)·(r̂·ŝ)·(r̂×ŝ),  H = (C−A)/C — динамическая сплюснутость, ω — угловая скорость вращения.
// Среднее по орбите даёт классическую прецессию ψ̇ = 3·GM·H·cosε / (2·ω·a³·(1−e²)^{3/2}) (около 50,3″/год у Земли от Солнца и Луны).
const SPIN={ // H, C/(M·R²)
  venus:{H:1.35e-5,c:.33},earth:{H:.0032738,c:.3307},mars:{H:.005353,c:.3662},jupiter:{H:.05802,c:.2540},saturn:{H:.07760,c:.2100},uranus:{H:.01486,c:.2250},neptune:{H:.01476,c:.2310}
};
const SPIN_G=6.6743e-11,SPIN_GMMOON=NB_GMSUN/27068708.7; // GM Луны, а.е.³/сут²
const SPS={t:null,ax:{},ax0:{}};
function spinGM(id){return nbGM(id);}
function spinRate(b,s,ax){ // вековая прецессия (рад/сут) от Солнца (+ Луны для Земли)
  const sp=SPIN[b.id],w=2*Math.PI/b.rot,ce=s[2]; // ω со знаком: у Венеры и Урана вращение обратное
  let k=NB_GMSUN/Math.pow(b.a,3)/Math.pow(1-b.e*b.e,1.5);
  if(b.id==='earth')k+=SPIN_GMMOON/Math.pow(384400/KM_AU,3);
  return 1.5*k*sp.H*ce/w;
}
function spinInit(){
  for(const id in SPIN){
    const b=byId[id];if(!b||!AXN[id]||!b.rot)continue;
    const s0=AXN[id].slice();SPS.ax0[id]=s0;
    const ph=-spinRate(b,s0)*SPS.t; // с J2000 до сейчас ось сместилась вокруг полюса эклиптики (прецессия ретроградна, поэтому знак минус)
    const c=Math.cos(ph),n=Math.sin(ph),s=[s0[0]*c-s0[1]*n,s0[0]*n+s0[1]*c,s0[2]];
    SPS.ax[id]=AXN[id]=s; // отдельный массив: плоскости орбит спутников (PB) остаются прежними
  }
}
function spinStep(d){
  if(SPS.t===null){SPS.t=d;spinInit();return;}
  let dt=d-SPS.t;if(dt<=0){SPS.t=d;return;}SPS.t=d;
  const n=Math.min(200,Math.ceil(dt/.5)),h=dt/n;
  for(const id in SPS.ax){
    const b=byId[id],s=SPS.ax[id],sp=SPIN[id],w=2*Math.PI/b.rot;if(!b.P3)continue;
    const src=[[-b.P3[0],-b.P3[1],-b.P3[2],NB_GMSUN]];
    if(id==='earth'&&byId.moon&&byId.moon.P3)src.push([byId.moon.P3[0]-b.P3[0],byId.moon.P3[1]-b.P3[1],byId.moon.P3[2]-b.P3[2],SPIN_GMMOON]);
    for(let i=0;i<n;i++){
      let fx=0,fy=0,fz=0;
      for(const q of src){
        const r=Math.hypot(q[0],q[1],q[2]),ux=q[0]/r,uy=q[1]/r,uz=q[2]/r,dp=ux*s[0]+uy*s[1]+uz*s[2],k=3*q[3]*sp.H/(r*r*r*w)*dp;
        fx+=k*(uy*s[2]-uz*s[1]);fy+=k*(uz*s[0]-ux*s[2]);fz+=k*(ux*s[1]-uy*s[0]);
      }
      s[0]+=fx*h;s[1]+=fy*h;s[2]+=fz*h;const m=Math.hypot(s[0],s[1],s[2]);s[0]/=m;s[1]/=m;s[2]/=m;
    }
  }
}
// шаг вращения после расстановки тел каждый кадр
{const _pa=placeAll;placeAll=function(d){_pa(d);spinStep(d);};}
// сводка для Настроек: ω, наклон оси к эклиптике, момент импульса L = C·ω и вековая прецессия
function spinTable(){
  const rows=[];
  for(const id in SPS.ax){
    const b=byId[id],s=SPS.ax[id],sp=SPIN[id],w=2*Math.PI/(Math.abs(b.rot)*86400);
    const M=spinGM(id)*Math.pow(KM_AU,3)/7464960000*1e9/SPIN_G,R=b.rkm*1e3,C=sp.c*M*R*R;
    rows.push({id,name:b.name,w,eps:Math.acos(Math.max(-1,Math.min(1,s[2])))*180/Math.PI,L:C*w,psi:spinRate(b,s)*365.25*206264.806});
  }
  return rows;
}

// Меркурий: резонанс 3:2, ось в состоянии Кассини — вдоль нормали к орбите. Нормаль берётся из настоящей орбиты N-body (L = r×v), сглаженной по периоду 88 суток.
// Луна: орбита наклонена к эклиптике на 5,145° и прецессирует (узел делает оборот за 18,6 года под действием Солнца); ось — в состоянии Кассини 2: в одной плоскости с полюсом эклиптики и нормалью орбиты, по другую сторону от полюса, наклон 1,543°.
const SPC={m:null,l:null,t:null};
function spinNorm(x,v){const nx=x[1]*v[2]-x[2]*v[1],ny=x[2]*v[0]-x[0]*v[2],nz=x[0]*v[1]-x[1]*v[0],m=Math.hypot(nx,ny,nz);return [nx/m,ny/m,nz/m];}
function spinCassini(d){
  const e=NBS.eng;if(!e)return;
  const dt=SPC.t===null?1e9:Math.max(0,d-SPC.t);SPC.t=d;
  const ema=(old,n,tau)=>{if(!old)return n.slice();const a=1-Math.exp(-dt/tau),r=[old[0]+(n[0]-old[0])*a,old[1]+(n[1]-old[1])*a,old[2]+(n[2]-old[2])*a],m=Math.hypot(...r);return [r[0]/m,r[1]/m,r[2]/m];};
  const im=NBS.idx.mercury;
  if(im!==undefined){const x=[0,1,2].map(i=>e.x[im][i]-e.x[0][i]),v=[0,1,2].map(i=>e.v[im][i]-e.v[0][i]);SPC.m=ema(SPC.m,spinNorm(x,v),88);
    const a=AXN.mercury;if(a){a[0]=SPC.m[0];a[1]=SPC.m[1];a[2]=SPC.m[2];}}
  const S=NBS.subs.find(q=>q.host.id==='earth'),k=S?S.sats.findIndex(o=>o.id==='moon'):-1;
  if(S&&k>=0){const q=S.e,x=[0,1,2].map(i=>q.x[k+1][i]-q.x[0][i]),v=[0,1,2].map(i=>q.v[k+1][i]-q.v[0][i]);SPC.l=ema(SPC.l,spinNorm(x,v),20);
    const n=SPC.l,h=Math.hypot(n[0],n[1]),t=1.543*Math.PI/180,a=AXN.moon;
    if(a&&h>1e-9){a[0]=-Math.sin(t)*n[0]/h;a[1]=-Math.sin(t)*n[1]/h;a[2]=Math.cos(t);}}
}
{const _pa3=placeAll;placeAll=function(d){_pa3(d);spinCassini(d);};}
