// ---------- 1. Большой взрыв: приближение Зельдовича в расширяющейся Вселенной ----------
const BANG_KEYS=[-3.4,-3.4,-0.95,-0.82,-0.7,-0.52,-0.36,-0.17,0];
const sstep=x=>{x=Math.max(0,Math.min(1,x));return x*x*(3-2*x);};
function aOf(u){u=Math.max(0,Math.min(8,u));const i=Math.min(7,Math.floor(u)),f=u-i;
  const ff=(i===1)?f*f*f*(f*(f*6-15)+10):sstep(f)*.5+f*.5; // инфляция — резкий скачок
  return Math.exp(BANG_KEYS[i]+(BANG_KEYS[i+1]-BANG_KEYS[i])*ff);}
function simBangInit(){
  const G=QSAVE?36:48,N0=G*G*G;const q=new Float32Array(N0*3),S=new Float32Array(N0),ps=new Float32Array(N0*3);
  const K=46,W=[];let ws=0;
  for(let i=0;i<K;i++){let x,y,z,l;do{x=srnd()*2-1;y=srnd()*2-1;z=srnd()*2-1;l=x*x+y*y+z*z;}while(l>1||l<.05);l=Math.sqrt(l);
    const k=1.6+srnd()*6.4,w=Math.pow(k,-.8)*(.5+srnd());ws+=w;W.push({d:[x/l,y/l,z/l],k:k*6.2832,w,ph:srnd()*6.2832});}
  for(const w of W)w.w*=3.4/ws;
  let n=0;
  for(let i=0;i<G;i++)for(let j=0;j<G;j++)for(let k=0;k<G;k++){
    const x=(i/(G-1)-.5),y=(j/(G-1)-.5),z=(k/(G-1)-.5);if(x*x+y*y+z*z>.25)continue;
    q[n*3]=x;q[n*3+1]=y;q[n*3+2]=z;
    let px=0,py=0,pz=0,s=0;
    for(const w of W){const a=w.k*(w.d[0]*x+w.d[1]*y+w.d[2]*z)+w.ph,sn=Math.sin(a)*w.w/w.k;px+=w.d[0]*sn;py+=w.d[1]*sn;pz+=w.d[2]*sn;s+=w.w*Math.cos(a);}
    ps[n*3]=px;ps[n*3+1]=py;ps[n*3+2]=pz;S[n]=s;n++;
  }
  // оболочка реликтового излучения: пятна анизотропии
  const M=7000,sh=new Float32Array(M*4);
  for(let i=0;i<M;i++){const z=srnd()*2-1,t=srnd()*6.2832,r=Math.sqrt(1-z*z);sh[i*4]=r*Math.cos(t);sh[i*4+1]=z;sh[i*4+2]=r*Math.sin(t);
    sh[i*4+3]=.55+.45*(Math.sin(sh[i*4]*5+1)*Math.sin(sh[i*4+1]*4+2)*Math.sin(sh[i*4+2]*6)+sgauss()*.35);}
  // самые плотные узлы — места рождения первых звёзд и галактик
  const idx=[...Array(n).keys()].sort((p,r)=>1/Math.max(.08,Math.abs(1+S[r]))-1/Math.max(.08,Math.abs(1+S[p]))),hi=idx.slice(0,1100);
  Object.assign(SIMV,{N:n,q,ps,S,sh,M,u:0,hi});
  Object.assign(CAM,{yaw:.7,pitch:.35,dist:5.2,minD:4.2,maxD:14,fov:.8,auto:true});
  ctl('<button id="sp" class="panel">Пауза</button><input id="sl" type="range" min="0" max="8" step="0.001" value="0"><button id="rs" class="panel">С начала</button>');
  $('sl').oninput=e=>{SIMV.u=+e.target.value;simPaused=true;$('sp').textContent='Играть';};
}
function simBangStep(dt){if(!simPaused){SIMV.u+=dt*.5*simSpeed;if(SIMV.u>8)SIMV.u=8;}const sl=$('sl');if(sl)sl.value=SIMV.u;}
function simBangDraw(){
  const V=SIMV,u=V.u,a=aOf(u),e=Math.max(0,Math.min(8,Math.floor(u))),ep=EPOCHS[e];
  const D=u<4?0:Math.pow((u-4)/4,1.15),sc=2*a;
  const hot=Math.max(0,1-u/4);                     // плазма: белая → оранжевая
  const dark=sstep((u-4)/1)*(1-sstep((u-5.2)/1.8)); // тёмные века
  let n=0;
  for(let i=0;i<V.N;i++){
    const o=i*3,x=V.q[o],y=V.q[o+1],z=V.q[o+2];
    const jx=u<4?(Math.sin(i*12.9+u*7)*.004):0;
    const px=(x+D*V.ps[o])*sc+jx,py=(y+D*V.ps[o+1])*sc,pz=(z+D*V.ps[o+2])*sc;
    let rho=1/Math.max(.08,Math.abs(1+D*V.S[i]));rho=Math.min(rho,14);
    let r,g,b,al;
    if(u<4){const t=u/4,rr=Math.hypot(x,y,z),core=Math.exp(-rr*3.2),sw=.5+.5*Math.sin(i*.37+u*5+rr*14);
      r=1;g=.95-.45*t+.1*core*(1-t);b=.85-.7*t+.15*core*(1-t)*sw;al=(.45+.25*core*(1-t))*(1-t*.55)*(.85+.15*sw);} // плазма: раскалённый белый центр, остывание к оранжевому
    else{const dn=Math.min(1,rho/6),w=Math.min(1,dn*1.6);
      // пустоты — глубокий индиго, нити — сине-белые, узлы — тёплое золото
      r=(.22+.35*w+.5*Math.max(0,dn-.55)*2.2);g=(.28+.42*w+.25*Math.max(0,dn-.55)*2.2);b=(.55+.4*w-.2*Math.max(0,dn-.55)*2.2);
      al=(.05+.55*Math.min(1,Math.pow(rho,.8)/5))*(.35+.65*sstep((u-5)/3))*(1-.5*dark);}
    putP(n++,px,py,pz,r,g,b,al,.012+.01*Math.min(1,rho/6));
  }
  if(u>5.2){ // первые звёзды (мерцают) и затем галактики в плотнейших узлах
    const fs=sstep((u-5.2)/1.3),fg=sstep((u-6.6)/1.2);
    for(let k=0;k<V.hi.length;k++){const i=V.hi[k],o=i*3,tw=.65+.35*Math.sin(k*1.7+u*9);
      const px=(V.q[o]+D*V.ps[o])*sc,py=(V.q[o+1]+D*V.ps[o+1])*sc,pz=(V.q[o+2]+D*V.ps[o+2])*sc;
      putP(n++,px,py,pz,.7,.85,1,fs*tw*(.7+.8*(k<250?1:0)),.014+.01*(k<250?1:0));
      if(k<220&&fg>0)putP(n++,px,py,pz,1,.84,.58,fg*.55,.05+.03*(1-k/220));}
  }
  if(u>=4){ // оболочка CMB растёт вместе с масштабным фактором
    const R=1.45*a,fl=.9*Math.exp(-(u-4)*.6)+.18,ap=sstep((u-4)/.35);
    for(let i=0;i<V.M;i++){const k=i*4,t=V.sh[k+3];putP(n++,V.sh[k]*R,V.sh[k+1]*R,V.sh[k+2]*R,1,.42+.2*t,.14+.1*t,fl*ap*(.35+.9*t),.02+.012*t);}
  }
  if(u<1.4){const f=1-u/1.4;putP(n++,0,0,0,1,.95,.8,6*f,.12+.3*(1-f));}
  sceneBegin();drawPts(n);sceneEnd(.7+.5*hot,1.5);
  setCap('<span class="cn">'+ep.t+' после Большого взрыва</span><b>'+ep.n+'</b>'+ep.d+'<br><span class="cn" style="margin-top:6px">Масштабный фактор a = '+a.toFixed(a<.01?4:3)+(u>=4?' · оболочка реликтового излучения расширяется как a(t)':'')+'</span>');
}

