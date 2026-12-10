// ---- подключение к странице ----
// Все тела движутся только под действием взаимного притяжения (N тел). Из орбитальных элементов берётся лишь начальное состояние
// на момент запуска, дальше работает интегратор Йошиды 4-го порядка. Подсистемы:
//  1) Солнечная система: Солнце, планеты, карликовые планеты (с массами), кометы и зонды (пробные тела);
//  2) спутники каждой планеты: в системе центра масс планеты с приливным влиянием Солнца, большие луны притягивают друг друга;
//  3) двойная Альфа Центавра и экзопланеты/компаньоны около других звёзд (каждая система отдельно);
//  4) пояса астероидов и Койпера: частицы-пробники в поле Солнца и планет.
// Не учитывается: сплюснутость планет (J2), приливное трение, релятивизм, давление света, выбросы газа у комет, орбитальные манёвры.
// физические опции (переключаются в Настройках → Физика): ОТО (1PN), сплюснутость планет J2, адаптивный шаг
const PHYS={gr:1,j2:1,adapt:1};
try{const q=JSON.parse(localStorage.getItem('ss_phys')||'null');if(q)Object.assign(PHYS,q);}catch(e){}
// J2 и экваториальный радиус (км) планет с лунами
const NB_J2={earth:[1.08263e-3,6378.137],mars:[1.96045e-3,3396.19],jupiter:[1.4736e-2,71492],saturn:[1.6298e-2,60268],uranus:[3.34343e-3,25559],neptune:[3.411e-3,24764]};
// начальные условия из эфемерид JPL (Horizons, DE440/441): файл ephem/de.json делает tools/fetch-ephemeris.mjs; без файла берутся элементы Стэндиша
let EPH=null,LUNAR=null,CRAFT_EPH=null;
function craftPosition(track,d){
  if(!track)return null;
  const time=(d-track.first)/track.step,last=track.states.length-1;
  if(time<0||time>last)return null;
  const i=Math.min(last-1,Math.floor(time)),u=time-i,u2=u*u,u3=u2*u;
  const left=track.states[i],right=track.states[i+1];
  // Cubic Hermite interpolant using the supplied positions and velocities.
  return [0,1,2].map(k=>(2*u3-3*u2+1)*left[k]+(u3-2*u2+u)*track.step*left[k+3]+
    (-2*u3+3*u2)*right[k]+(u3-u2)*track.step*right[k+3]);
}
function blendCraftBoundary(track,d,fallback){
  const first=track.first,last=first+track.step*(track.states.length-1);
  const before=d<first,elapsed=d-(before?first:last);
  const fraction=Math.min(1,Math.abs(elapsed)/7);
  if(fraction>=1)return fallback;
  const state=before?track.states[0]:track.states.at(-1);
  const blend=fraction*fraction*(3-2*fraction);
  return fallback.map((value,i)=>(1-blend)*(state[i]+elapsed*state[i+3])+blend*value);
}
// The relative Moon–Earth DE440s segment has three Chebyshev series per record.
function lunarState(data,d){
  if(!data)return null;
  const et=d*86400,first=data.getFloat64(0,true),interval=data.getFloat64(8,true),count=data.getUint32(16,true);
  const records=(data.byteLength-20)/(24*count);
  const index=Math.floor((et-first)/interval);
  if(index<0||index>=records)return null;
  const x=2*((et-first)/interval-index)-1;
  const value=[],velocity=[];
  for(let axis=0;axis<3;axis++){
    const base=20+(index*3+axis)*count*8;
    let prev=1,curr=x,dPrev=0,dCurr=1;
    let p=data.getFloat64(base,true)+data.getFloat64(base+8,true)*x,v=data.getFloat64(base+8,true);
    for(let k=2;k<count;k++){
      const next=2*x*curr-prev,dNext=2*curr+2*x*dCurr-dPrev,c=data.getFloat64(base+k*8,true);
      p+=c*next;v+=c*dNext;
      prev=curr;curr=next;dPrev=dCurr;dCurr=dNext;
    }
    value.push(p/KM_AU);velocity.push(v*172800/(interval*KM_AU));
  }
  return [eq2ecl(value),eq2ecl(velocity)];
}
const NBS={on:true,eng:null,idx:{},has:{},subs:[],bin:null,belt:null};
const KMS2AUD=NB_GM_SCALE;
const MOON_GM={moon:4902.80011845755,io:5959.9,europa:3202.7,ganymede:9887.8,callisto:7179.3,titan:8978.1,rhea:153.9,iapetus:120.5,dione:73.1,tethys:41.2,enceladus:7.2,mimas:2.5,triton:1427.6,charon:105.9,titania:228.2,oberon:205.3,ariel:90.3,umbriel:78.2,miranda:4.4,phobos:7.1e-4,deimos:9.8e-5};
const NB_STEP=.02,NB_GAP=.004; // максимальный шаг; разрыв по времени больше NB_GAP (сон вкладки) → состояние заново берётся из элементов
function nbSet(o,x,s){o.pos=[x[0]-s[0],x[1]-s[1]];o.z=x[2]-s[2];NBS.has[o.id]=1;}
// Аппарат на орбите около L1/L2 Земли: начальные условия — линейное решение ограниченной задачи трёх тел (колебания Лиссажу вокруг точки Лагранжа), переведённое в инерциальную систему
// по настоящим положению E и скорости V Земли (гелиоцентрические). Дальше аппарат летит в общем N-body; неустойчивая мода (рост в e раз за ≈23 суток) гасится
// малыми коррекциями раз в 20 суток, как у настоящих телескопов; накопленная величина коррекций показывается в Настройках → Физика.
const NB_LAG={Ax:.0004,Az:.0005};


function nbInit(d){
  const e=new NBody(),h=.05;NBS.idx={};NBS.has={};NBS.eph=0;NBS.lag=[];
  // ближайшая эпоха эфемерид (не дальше 400 суток), иначе — Кеплер на момент d
  let ei=-1,d0=d;
  if(EPH&&EPH.epochs){let bd=Infinity;EPH.epochs.forEach((t,i)=>{if(Math.abs(t-d)<bd){bd=Math.abs(t-d);ei=i;}});if(bd<=200)d0=EPH.epochs[ei];else ei=-1;}
  e.add(NB_GMSUN,[0,0,0],[0,0,0]);
  for(const b of OBJS){
    if(b.fixed||craftPosition(CRAFT_EPH?.[b.id],d))continue;
    const massive=NB_RATIO[b.id]&&(b.Lr!==undefined||b.cat==='dwarf');
    const lag=b.mode==='lag'&&NBS.idx.earth!==undefined;
    const test=!massive&&(b.cat==='comet'||lag||(b.cat==='craft'&&(b.mode==='kep'||b.mode==='fixed')));
    if(!massive&&!test)continue;
    const pl=x=>{if(b.mode==='kep'||b.mode==='fixed')placeObj(b,x);else place(b,x);return [b.pos[0],b.pos[1],b.z||0];};
    if(lag){const st=nbLagState(b,d0,e.x[NBS.idx.earth],e.v[NBS.idx.earth]);NBS.idx[b.id]=e.add(0,st[0],st[1]);(NBS.lag=NBS.lag||[]).push({o:b,t:d0,t0:d0,dv:0,n:0});continue;}
    const ev=ei>=0&&EPH.bodies[b.id]&&EPH.bodies[b.id][ei];
    if(ev){NBS.idx[b.id]=e.add(nbGM(b.id),ev.slice(0,3),ev.slice(3,6));NBS.eph=(NBS.eph|0)+1;continue;}
    const a=pl(d0-h),c=pl(d0+h),p=pl(d0);
    NBS.idx[b.id]=e.add(massive?nbGM(b.id):0,p,[(c[0]-a[0])/(2*h),(c[1]-a[1])/(2*h),(c[2]-a[2])/(2*h)]);
  }
  e.barycentre();e.t=d0;
  e.gr=PHYS.gr?NB_C:0;e.adapt=!!PHYS.adapt;e.eta=.002;e.etaMax=.02;e.hmax=.5;e.hmin=1e-5;e.tol=1e-10;e.ctl=64;
  NBS.base=e.diag();NBS.eng=e;
  if(d0!==d)e.advanceTo(d,NB_STEP);
  nbInitSubs(d);nbInitBelt(d);
}
// положение центра подсистемы в гелиоцентрической системе
function nbSysBase(host,s){const k=NBS.idx[host.id];return k===undefined?null:[NBS.eng.x[k][0]-s[0],NBS.eng.x[k][1]-s[1],NBS.eng.x[k][2]-s[2]];}
// Поворот состояния (положение и скорость) вокруг линии узлов (долгота восходящего узла Ω) на наклонение i: орбита Луны наклонена к эклиптике на 5,145°
function nbTilt(p,v,i,om){
  const kx=Math.cos(om),ky=Math.sin(om),ci=Math.cos(i),si=Math.sin(i);
  const rot=u=>{const kd=kx*u[0]+ky*u[1],cx=ky*u[2],cy=-kx*u[2],cz=kx*u[1]-ky*u[0];
    return [u[0]*ci+cx*si+kx*kd*(1-ci),u[1]*ci+cy*si+ky*kd*(1-ci),u[2]*ci+cz*si];};
  return [rot(p),rot(v)];
}
function nbInitSubs(d){
  NBS.subs=[];NBS.bin=null;
  // двойная Альфа Центавра A + B
  const A=byId.acA,B=byId.acB;
  if(A&&B){
    const ps=t=>{placeBinary(A,t);placeBinary(B,t);return [[A.pos[0],A.pos[1],A.z],[B.pos[0],B.pos[1],B.z]];};
    const hh=30,m=ps(d-hh),n=ps(d+hh),c=ps(d),e=new NBody();
    const T=BIN.P*365.25,GM=Math.pow(2*Math.PI/T,2)*Math.pow(BIN.a,3);
    [A,B].forEach((o,i)=>e.add(GM*(i?BIN.fA:1-BIN.fA),c[i],[0,1,2].map(k=>(n[i][k]-m[i][k])/(2*hh)))); // A тяжелее: доля массы B = fA
    e.t=d;NBS.bin={e,A,B,dt:30,b0:BAR.slice()};
  }
  const groups=new Map();
  for(const o of OBJS)if(o.mode==='moon'&&o.parent){if(!groups.has(o.parent))groups.set(o.parent,[]);groups.get(o.parent).push(o);}
  const s=NBS.eng.x[0];
  for(const [host,sats] of groups){
    const base=nbSysBase(host,s),e=new NBody();
    let gmH,gms=sats.map(o=>(MOON_GM[o.id]||0)*KMS2AUD),sum=gms.reduce((u,v)=>u+v,0);
    if(base){gmH=nbGM(host.id)-sum;}
    else{let k=0,n=0;for(const o of sats)if(o.P&&o.aAU){k+=Math.pow(2*Math.PI/o.P,2)*Math.pow(o.aAU,3);n++;}gmH=n?k/n:1e-12;}
    if(!base){ if(host.mode==='bin'){/* позиция берётся из двойной ниже */} else placeObj(host,d); }
    e.add(gmH,[0,0,0],[0,0,0]);
    let Pmin=1e9;
    const hp=host.pos.slice(),hz=host.z||0;
    for(const o of sats){
      const Po=Math.abs(o.P||1),hh=Po/2000;Pmin=Math.min(Pmin,Po);
      const rel=t=>{placeObj(o,t);return [o.pos[0]-hp[0],o.pos[1]-hp[1],(o.z||0)-hz];};
      host.pos=hp;host.z=hz; // родитель не двигается, пока считаем «рельсы»
      const a=rel(d-hh),c=rel(d+hh),p=rel(d);
      let pp=p,vv=[(c[0]-a[0])/(2*hh),(c[1]-a[1])/(2*hh),(c[2]-a[2])/(2*hh)];
      if(o.id==='moon'&&host.id==='earth'){[pp,vv]=lunarState(LUNAR,d)||nbTilt(p,vv,5.145*Math.PI/180,(125.0445479-.0529538083*d)*Math.PI/180);}
      e.add(gms[sats.indexOf(o)],pp,vv);
    }
    e.barycentre();e.t=d;
    if(base)e.tide={gm:NB_GMSUN,R:[-base[0],-base[1],-base[2]]};
    const jd=NB_J2[host.id],pb=typeof PB!=='undefined'&&PB[host.id];
    if(jd&&pb)e.j2def={c:gmH*jd[0]*Math.pow(jd[1]/149597870.7,2),k:pb.n};
    e.j2=PHYS.j2&&e.j2def?e.j2def:null;e.gr=PHYS.gr?NB_C:0;e.adapt=false;
    NBS.subs.push({host,sats,e,dt:Math.min(NB_STEP,Pmin/50),helio:!!base});
  }
}
function nbInitBelt(d){
  const parts=[].concat(asteroids,kuiper),n=parts.length,x=new Float64Array(n*3),v=new Float64Array(n*3);
  parts.forEach((p,i)=>{const th=p.th+p.w*d,r=p.a,vc=Math.sqrt(NB_GMSUN/r),w=p.w;
    x[i*3]=r*Math.cos(th);x[i*3+1]=r*Math.sin(th);x[i*3+2]=p.z;
    v[i*3]=-vc*Math.sin(th);v[i*3+1]=vc*Math.cos(th);v[i*3+2]=0;});
  NBS.belt={x,v,n,t:d};
}
function nbBeltStep(dt,s){
  const B=NBS.belt,e=NBS.eng,x=B.x,v=B.v,n=B.n;
  // планеты: положения относительно Солнца
  const P=[];for(const id in NBS.idx){const k=NBS.idx[id],g=e.gm[k];if(g>1e-9)P.push([e.x[k][0]-s[0],e.x[k][1]-s[1],e.x[k][2]-s[2],g,1/Math.pow(Math.hypot(e.x[k][0]-s[0],e.x[k][1]-s[1],e.x[k][2]-s[2]),3)]);}
  const acc=(i,out)=>{
    const X=x[i*3],Y=x[i*3+1],Z=x[i*3+2],r2=X*X+Y*Y+Z*Z,ri=1/(r2*Math.sqrt(r2));
    let ax=-NB_GMSUN*X*ri,ay=-NB_GMSUN*Y*ri,az=-NB_GMSUN*Z*ri;
    for(const p of P){const dx=p[0]-X,dy=p[1]-Y,dz=p[2]-Z,d2=dx*dx+dy*dy+dz*dz,di=1/(d2*Math.sqrt(d2));
      ax+=p[3]*(dx*di-p[0]*p[4]);ay+=p[3]*(dy*di-p[1]*p[4]);az+=p[3]*(dz*di-p[2]*p[4]);}
    out[0]=ax;out[1]=ay;out[2]=az;};
  const a=[0,0,0];
  for(let i=0;i<n;i++){acc(i,a);v[i*3]+=a[0]*dt/2;v[i*3+1]+=a[1]*dt/2;v[i*3+2]+=a[2]*dt/2;
    x[i*3]+=v[i*3]*dt;x[i*3+1]+=v[i*3+1]*dt;x[i*3+2]+=v[i*3+2]*dt;
    acc(i,a);v[i*3]+=a[0]*dt/2;v[i*3+1]+=a[1]*dt/2;v[i*3+2]+=a[2]*dt/2;}
}
function nbApply(d){
  if(!NBS.eng||Math.abs(d-NBS.eng.t)>NB_GAP)nbInit(d);
  const e=NBS.eng;e.advanceTo(d,NB_STEP);if(NBS.eph===undefined)NBS.eph=0;
  const s=e.x[0];
  for(const id in NBS.idx){nbSet(byId[id],e.x[NBS.idx[id]],s);}
  if(NBS.lag&&NBS.lag.length){
    for(const L of NBS.lag){const k=NBS.idx[L.o.id];
      if(d-L.t>=20){
        const dv=nbLagShoot(e,k,L.o,d,20);
        L.t=d;
        if(dv){
          for(let q=0;q<3;q++)e.v[k][q]+=dv[q];
          L.dv+=Math.hypot(...dv)*KM_AU/86400*1000;L.n++;
        }
      }
      const p=L.o.pos,z=L.o.z;placeObj(L.o,d);L.o.pos=p;L.o.z=z; // обновляет вспомогательные поля рисования
    }}

  // двойная звезда
  const Bn=NBS.bin;
  if(Bn){Bn.e.advanceTo(d,Bn.dt);{const sh=[Bn.b0[0]-BAR[0],Bn.b0[1]-BAR[1],Bn.b0[2]-BAR[2]];nbSet(Bn.A,Bn.e.x[0],sh);nbSet(Bn.B,Bn.e.x[1],sh);}}
  // подсистемы спутников
  for(const S of NBS.subs){
    const e2=S.e;
    let base;
    if(S.helio){base=nbSysBase(S.host,s);e2.tide.R=[-base[0],-base[1],-base[2]];
      // остальные планеты тоже возмущают спутники (Юпитер, Венера…): положение относительно планеты-хозяина
      if(!S.xl){S.xl=Object.keys(NBS.idx).filter(id=>NB_RATIO[id]&&byId[id].cat==='planet'&&id!==S.host.id).map(id=>({id,gm:nbGM(id),R:[0,0,0]}));e2.ext=S.xl;}
      const kh=NBS.idx[S.host.id],xh=e.x[kh];
      for(const q of S.xl){const xp=e.x[NBS.idx[q.id]];q.R[0]=xp[0]-xh[0];q.R[1]=xp[1]-xh[1];q.R[2]=xp[2]-xh[2];}}
    else{ if(S.host.mode!=='bin')placeObj(S.host,d); base=[S.host.pos[0],S.host.pos[1],S.host.z||0]; }
    e2.advanceTo(d,S.dt);
    const hb=base;
    const put=(o,x)=>{o.pos=[hb[0]+x[0],hb[1]+x[1]];o.z=hb[2]+x[2];NBS.has[o.id]=1;};
    if(S.helio)put(S.host,e2.x[0]);
    S.sats.forEach((o,i)=>{
      const x=e2.x[i+1];put(o,S.helio?x:x.map((p,k)=>p-e2.x[0][k]));
      const rx=x[0]-e2.x[0][0],ry=x[1]-e2.x[0][1],rz=x[2]-e2.x[0][2],b=o.basis,c=b?rx*b.u[0]+ry*b.u[1]+rz*b.u[2]:rx,q=b?rx*b.v[0]+ry*b.v[1]+rz*b.v[2]:ry;
      o.th=Math.atan2(q,c);
    });
  }
  // пояса
  const B=NBS.belt;
  if(B){if(Math.abs(d-B.t)>NB_GAP)nbInitBelt(d);else{const dt=d-NBS.belt.t;if(dt>0)nbBeltStep(dt,s);NBS.belt.t=d;}}
}
const GERR=[];window.GERR=GERR;window.GLOST=0;
(function(){const add=m=>{GERR.push(String(m).slice(0,160));if(GERR.length>12)GERR.shift();};
 addEventListener('error',e=>add((e.message||'error')+' @'+(e.lineno||'?')));addEventListener('unhandledrejection',e=>add('promise: '+(e.reason&&e.reason.message||e.reason)));
 const ce=console.error;console.error=function(){try{add(Array.prototype.join.call(arguments,' '));}catch(_){}return ce.apply(console,arguments);};})();
const cv=document.getElementById('cv'), ctx=cv.getContext('2d');
const $=id=>document.getElementById(id);
let W=0,H=0,DPR=1;
const MIN_PPA=0.00000008, MAX_PPA=1e12, AU_LY=63241.08;
const cam={x:0,y:0,ppa:12};      // центр обзора (а.е.) и пикселей на а.е.
const SLOW=1/24; // по умолчанию 1 час симуляции за секунду
let follow=null, tsim=dayNow(), speed=SLOW, paused=false, flight=null, auto=true, rateS=SLOW;

function rnd(seed){let s=seed;return()=>{s=(s*16807)%2147483647;return(s-1)/2147483646;};}
const R=rnd(42);
