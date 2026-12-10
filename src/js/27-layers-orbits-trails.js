// ===== Слои, рисование и подписи =====
document.body.insertBefore(glc,cv.nextSibling);document.body.insertBefore(fgc,glc.nextSibling);document.body.insertBefore(mapModelStage,fgc);
let GLOK=false;try{GLOK=initGL();}catch(e){GLOK=false;console.warn(e);}
glc.addEventListener('webglcontextlost',e=>{
  e.preventDefault();GLGEN++;window.GLOST++;GLOK=false;
  Object.keys(PTS).forEach(key=>delete PTS[key]);
  PTS.ok=false;PTS.fail=false;
  for(const cache of [TEXS,TEXH,TEXHS,TEXSIZE])Object.keys(cache).forEach(key=>delete cache[key]);
  TEXHL.length=0;
});
glc.addEventListener('webglcontextrestored',()=>{
  try{GLOK=initGL();}catch(e){GLOK=false;console.warn(e);}
});
let FDPR=1; // слой подписей и маркеров всегда рисуется в родном разрешении экрана, независимо от адаптивного DPR карты
function resizeLayers(){
  FDPR=Math.min(Math.max(window.devicePixelRatio||1,1),3);
  glc.width=Math.round(W*DPR);glc.height=Math.round(H*DPR);
  fgc.width=Math.round(W*FDPR);fgc.height=Math.round(H*FDPR);
  fctx.setTransform(FDPR,0,0,FDPR,0,0);
}
const snap=v=>Math.round(v*FDPR)/FDPR;
const HIT=[];
const CATCOL={meteor:'#ffd27a',star:'#ffd9a0',dwarf:'#b9c4d8',comet:'#9fdcff',craft:'#5ee7a8',scope:'#ffd36b',moon:'#cfcfcf',exo:'#9ad0ff'};
function visible(o){
  if(o.mode==='moon'||o.mode==='lag')return (o.aAU||o.off)*cam.ppa>10;
  if(o.mode==='bin'&&o.who==='B')return Math.hypot(o.pos[0]-o.pair.pos[0],o.pos[1]-o.pair.pos[1])*cam.ppa>8;
  return true;
}
function orbitAlpha(o){
  if(o===follow)return .75;
  if(o.cat==='planet')return .22;
  if(o.cat==='dwarf')return .2;
  if(o.cat==='star')return .4;
  if(o.cat==='comet')return .045; // вытянутые орбиты комет пересекают всю карту: без выбора почти не видны
  return .1;
}
// Источник точек орбиты: функция E -> [x,y,z] по текущим элементам и текущая эксцентрическая аномалия объекта
function orbitSampler(o,d){
  const s=orbitSampler0(o,d);if(!s||TILT<=1e-4)return s;
  const f=s.fn;return Object.assign({},s,{fn:E=>{const p=f(E);return [p[0],tY(p[1],p[2]||0),-p[1]*TS+(p[2]||0)*TC];}});
}
function osculatingOrbit(r,v,mu,origin){
  const dot=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
  const radius=Math.hypot(...r),h=cross3(r,v),hLen=Math.hypot(...h);
  if(radius===0||hLen===0||!(mu>0))return null;
  const reciprocalA=2/radius-dot(v,v)/mu;
  if(!(reciprocalA>0))return null;
  const a=1/reciprocalA,ev=cross3(v,h).map((x,i)=>x/mu-r[i]/radius),e=Math.hypot(...ev);
  if(e>=1)return null;
  const normal=h.map(x=>x/hLen),p=e>1e-10?ev.map(x=>x/e):r.map(x=>x/radius),q=cross3(normal,p);
  const b=a*Math.sqrt(1-e*e),E0=Math.atan2(dot(r,q)/b,dot(r,p)/a+e);
  return {a,e,E0,fn:E=>{
    const x=a*(Math.cos(E)-e),y=b*Math.sin(E);
    return origin.map((o,i)=>o+x*p[i]+y*q[i]);
  }};
}
function orbitSampler0(o,d){
  const main=NBS.eng,index=NBS.idx[o.id];
  if(main&&index!==undefined&&(o.Lr!==undefined||o.mode==="kep")&&o.P3){
    const system=NBS.subs.find(group=>group.host===o&&group.helio);
    const relativeV=main.v[index].map((v,i)=>v-main.v[0][i]+(system?system.e.v[0][i]:0));
    return osculatingOrbit(o.P3,relativeV,main.gm[0]+main.gm[index],[0,0,0]);
  }
  if(o.mode==="moon"&&o.P3&&o.parent.P3){
    const system=NBS.subs.find(group=>group.host===o.parent);
    const index=system?system.sats.indexOf(o):-1;
    if(index>=0){
      const {x,v,gm}=system.e,k=index+1;
      return osculatingOrbit(x[k].map((value,i)=>value-x[0][i]),v[k].map((value,i)=>value-v[0][i]),gm[0]+gm[k],o.parent.P3);
    }
  }
  const T2=2*Math.PI,wrap=m=>((m%T2)+T2)%T2;
  if(o.Lr!==undefined&&!o.fixed){
    const T=d/36525,vp=o.w+o.wr*T,N=o.N+o.nr*T,L=o.L+o.Lr*T,M=wrap((L-vp)*D2R);
    return{fn:E=>orbXYZ(o.a,o.e,o.I*D2R,N*D2R,(vp-N)*D2R,E),E0:kepler(M,o.e),a:o.a,e:o.e};
  }
  if(o.mode==='kep'){
    const M=wrap(T2*(d-o.tp)/o.P);
    return{fn:E=>orbXYZ(o.a,o.e,o.I,o.N,o.w,E),E0:kepler(M,o.e),a:o.a,e:o.e};
  }
  if(o.mode==='moon'){
    const b=o.basis,par=o.parent,a=o.aAU,T=2*Math.PI;
    const pp=par.P3||[par.pos[0],par.pos[1],par.z||0];
    const ee=o.ecc||0,cw=Math.cos(o.ecw||0),sw=Math.sin(o.ecw||0),k=Math.sqrt(1-ee*ee);
    return{fn:t=>{const X=a*(Math.cos(t)-ee),Y=a*k*Math.sin(t),c=X*cw-Y*sw,s=X*sw+Y*cw;
      return b?[pp[0]+c*b.u[0]+s*b.v[0],pp[1]+c*b.u[1]+s*b.v[1],pp[2]+c*b.u[2]+s*b.v[2]]:[pp[0]+c,pp[1]+s,pp[2]];},
      E0:ee&&o.Me!==undefined?(((o.Me%T)+T)%T):(((o.th%T)+T)%T),dir:o.P<0?-1:1,a,e:ee};
  }
  if(o.mode==='bin'){
    const binary=NBS.bin;
    if(binary&&o.P3&&o.pair.P3){
      const i=o===binary.A?0:1,j=1-i,{gm,v}=binary.e,total=gm[0]+gm[1],fraction=gm[j]/total;
      const offset=o.P3.map((p,k)=>fraction*(p-o.pair.P3[k]));
      const speed=v[i].map((p,k)=>fraction*(p-v[j][k]));
      return osculatingOrbit(offset,speed,total*fraction**3,o.P3.map((p,k)=>p-offset[k]));
    }
    const k=o.who==='A'?-BIN.fA:BIN.fB,M=wrap(T2*((2000+d/365.25)-BIN.T0)/BIN.P);
    return{fn:E=>{const r=binRel(E);return[BAR[0]+k*r[0],BAR[1]+k*r[1],BAR[2]+k*r[2]];},E0:kepler(M,BIN.e),a:o.a,e:o.e};
  }
  return null;
}
// Ближайшая к центру экрана точка орбиты (грубый перебор, затем уточнение) и половина окна по E, которая накрывает экран
function orbitWindow(s){
  const cx=W/2,cy=H/2,dist=E=>{const p=s.fn(E),dx=toX(p[0])-cx,dy=toY(p[1])-cy;return dx*dx+dy*dy;};
  let bE=s.E0,bd=1e300;
  for(let i=0;i<180;i++){const E=i/180*2*Math.PI,dd=dist(E);if(dd<bd){bd=dd;bE=E;}}
  let step=2*Math.PI/180;
  for(let r=0;r<6;r++){
    let nb=bE;
    for(let k=-10;k<=10;k++){const E=bE+step*k/10,dd=dist(E);if(dd<bd){bd=dd;nb=E;}}
    bE=nb;step/=10;
  }
  const h=1e-6,pa=s.fn(bE),pb=s.fn(bE+h),sp=Math.hypot(pb[0]-pa[0],pb[1]-pa[1])/h*cam.ppa;
  if(!(sp>0))return null;
  return{bE,dl:Math.min(Math.PI,Math.max(W,H)*2.4/sp)};
}
function parseRGBA(st){const m=st.match(/rgba\(([\d.]+),\s*([\d.]+),\s*([\d.]+),\s*([\d.]+)\)/);return m?[+m[1]/255,+m[2]/255,+m[3]/255,+m[4]]:[.85,.85,.85,.15];}
function strokeOrbit(o,style){
  const s=orbitSampler(o,tsim);if(!s)return;
  const ext=s.a*(1+s.e)*cam.ppa,turn=2*Math.PI;
  if(ext<4)return;
  {const k=Math.min(1,(ext-4)/36);if(k<1){const mm=String(style).match(/rgba\(([^)]*),\s*([\d.]+)\)/);if(mm)style='rgba('+mm[1]+','+(+mm[2]*k).toFixed(4)+')';}}
  const win=ext<4000?{bE:s.E0-Math.PI,dl:Math.PI}:orbitWindow(s);
  if(!win)return;
  const n=Math.max(72,Math.min(600,Math.ceil(4*Math.sqrt(ext))));
  const from=win.bE-win.dl,to=win.bE+win.dl;
  const phase=from+((s.E0-from)%turn+turn)%turn;
  const dir=s.dir||1,sel=o===follow;
  const c=PTS.ok?parseRGBA(style):null;
  if(!c){ctx.strokeStyle=style;ctx.beginPath();}
  let previous;
  const put=E=>{
    const p=s.fn(E),x=toX(p[0]),y=toY(p[1]);
    if(!previous){if(!c)ctx.moveTo(x,y);}
    else if(!c)ctx.lineTo(x,y);
    else{
      const [px,py]=previous;
      if(!((x<-80&&px<-80)||(x>W+80&&px>W+80)||(y<-80&&py<-80)||(y>H+80&&py>H+80))){
        const behind=((s.E0-E)*dir%turn+turn)%turn;
        const alpha=sel?1:.28+.72*Math.pow(1-behind/turn,1.6);
        ptsLine(px,py,x,y,c[0],c[1],c[2],Math.min(1,c[3]*2.3)*alpha);
      }
    }
    previous=[x,y];
  };
  put(from);
  for(let k=1;k<=n;k++){
    const before=from+(to-from)*(k-1)/n,E=from+(to-from)*k/n;
    if(phase>before&&phase<E)put(phase);
    put(E);
  }
  if(!c)ctx.stroke();
}
// Следы: короткий угасающий хвост позади тела строго по его орбите (около 120 px, не длиннее трети оборота)
function drawTrails(){
  if(!TRAILS)return;
  ctx.lineWidth=2;ctx.lineCap='round';
  for(const o of OBJS){
    if(o.fixed||o.mode==='fixed'||o.mode==='static'||o.mode==='lag')continue;
    if(o.mode==='moon'&&o!==follow&&o.parent!==follow)continue;
    if(!visible(o))continue;
    const x0=toX(o.pos[0]),y0=toY(o.pos[1]);
    if(x0<-150||x0>W+150||y0<-150||y0>H+150)continue;
    const s=orbitSampler(o,tsim);if(!s)continue;
    const dir=s.dir||1,h=1e-4,pb=s.fn(s.E0-dir*h);
    const px=Math.hypot(toX(pb[0])-x0,toY(pb[1])-y0)/h;
    if(!(px>0))continue;
    const span=Math.min(120/px,Math.PI*.66);if(span*px<6)continue;
    const col=o===follow?'100,210,255':(o.cat==='comet'?'159,220,255':(o.cat==='craft'||o.cat==='scope'?'94,231,168':'235,235,235'));
    const N=22;let px0=x0,py0=y0;
    if(PTS.ok){const cc=col.split(',').map(v=>v/255);
      for(let i=1;i<=N;i++){const p=s.fn(s.E0-dir*span*i/N),x=toX(p[0]),y=toY(p[1]);
        ptsSeg(px0,py0,x,y,.7*(1-.6*(i-1)/N),cc[0],cc[1],cc[2],.55*Math.pow(1-(i-1)/N,1.6));px0=x;py0=y;}
      continue;}
    for(let i=1;i<=N;i++){
      const p=s.fn(s.E0-dir*span*i/N),x=toX(p[0]),y=toY(p[1]);
      ctx.strokeStyle='rgba('+col+','+(.8*Math.pow(1-(i-1)/N,1.4)).toFixed(3)+')';
      ctx.beginPath();ctx.moveTo(px0,py0);ctx.lineTo(x,y);ctx.stroke();px0=x;py0=y;
    }
  }
}
function drawOrbits2(){
  ctx.lineWidth=1;
  for(const o of OBJS){
    const sel=o===follow,track=sel&&CRAFT_EPH?.[o.id];
    const current=track&&craftPosition(track,tsim);
    if(current){
      const from=Math.max(track.first,tsim-60),to=Math.min(track.first+(track.states.length-1)*track.step,tsim+60);
      const path=[...Array.from({length:81},(_,i)=>from+(to-from)*i/80),tsim].sort((a,b)=>a-b);
      ctx.strokeStyle='rgba(94,231,168,.64)';ctx.beginPath();
      path.forEach((d,i)=>{
        const [x,y,z]=craftPosition(track,d);
        if(i)ctx.lineTo(toX(x),toY(tY(y,z)));else ctx.moveTo(toX(x),toY(tY(y,z)));
      });
      ctx.stroke();continue;
    }
    if(o.fixed||o.mode==='lag'||o.mode==='fixed'||o.mode==='static')continue;
    if(o.mode==='moon'){
      const rp=o.aAU*cam.ppa;if(rp<4)continue;
      if(Math.hypot(toX(o.parent.pos[0])-W/2,toY(o.parent.pos[1])-H/2)-rp>Math.hypot(W,H))continue;
      strokeOrbit(o,sel?'rgba(100,210,255,.75)':'rgba(215,215,215,.16)');
    }else{
      const color=sel?'100,210,255':o.cat==='comet'?'159,220,255':o.cat==='craft'?'94,231,168':'215,215,215';
      strokeOrbit(o,'rgba('+color+','+orbitAlpha(o)+')');
    }
  }
}
// Кольца Сатурна в радиусах планеты: кольцо C, яркое B, щель Кассини, кольцо A со щелью Энке, тонкое F
const RSEG=[[0.0018,0.09,255,255,255],[0.0055,0.19,255,253,255],[0.0091,0.2,253,251,255],[0.0128,0.17,255,255,255],[0.0164,0.18,255,255,255],[0.0201,0.16,255,255,255],[0.0237,0.31,236,234,240],[0.0274,0.39,224,222,228],[0.031,0.21,250,251,255],[0.0347,0.18,255,254,255],[0.0383,0.32,235,233,239],[0.042,0.37,227,225,231],[0.0456,0.28,239,240,243],[0.0493,0.15,255,255,255],[0.0529,0.32,235,232,238],[0.0566,0.41,222,219,225],[0.0602,0.38,225,224,229],[0.0639,0.41,222,219,226],[0.0675,0.43,220,217,223],[0.0712,0.47,213,212,217],[0.0748,0.39,224,224,227],[0.0785,0.42,222,218,224],[0.0821,0.53,205,203,210],[0.0858,0.52,206,203,211],[0.0894,0.49,211,207,215],[0.0931,0.55,202,201,208],[0.0967,0.56,201,199,206],[0.1004,0.48,212,209,216],[0.104,0.43,220,216,222],[0.1077,0.55,202,199,207],[0.1113,0.59,198,194,202],[0.115,0.59,198,194,202],[0.1186,0.5,209,207,213],[0.1223,0.54,203,201,208],[0.1259,0.56,202,200,206],[0.1296,0.55,203,200,206],[0.1332,0.56,201,199,205],[0.1369,0.51,208,206,212],[0.1405,0.51,208,204,211],[0.1442,0.56,202,199,205],[0.1478,0.57,200,198,204],[0.1515,0.58,199,196,203],[0.1551,0.68,186,181,190],[0.1588,0.67,186,185,192],[0.1624,0.56,202,199,205],[0.1661,0.5,209,207,212],[0.1697,0.59,197,196,202],[0.1734,0.53,205,202,209],[0.177,0.51,209,206,211],[0.1807,0.85,166,159,171],[0.1843,0.55,201,203,207],[0.188,0.46,215,215,218],[0.1916,0.5,210,207,213],[0.1953,0.39,226,223,229],[0.1989,0.57,199,199,204],[0.2026,0.47,214,211,218],[0.2062,0.55,202,200,207],[0.2099,0.7,184,179,187],[0.2135,0.7,183,182,188],[0.2172,0.45,216,216,219],[0.2208,0.57,202,196,204],[0.2245,0.6,194,195,199],[0.2281,0.48,213,210,215],[0.2318,0.78,175,169,177],[0.2354,0.74,178,174,182],[0.2391,0.66,188,186,191],[0.2427,0.89,160,157,161],[0.2464,0.64,192,190,192],[0.25,0.75,178,175,179],[0.2536,0.8,173,169,172],[0.2573,0.86,166,162,165],[0.2609,0.87,164,161,162],[0.2646,0.93,161,151,153],[0.2682,0.94,155,145,144],[0.2719,0.94,151,144,142],[0.2755,0.94,152,146,144],[0.2792,0.94,154,147,144],[0.2828,0.94,154,148,146],[0.2865,0.94,155,148,145],[0.2901,0.94,154,148,145],[0.2938,0.94,155,149,145],[0.2974,0.94,153,145,143],[0.3011,0.94,153,146,143],[0.3047,0.94,155,149,146],[0.3084,0.94,151,146,145],[0.312,0.94,152,147,144],[0.3157,0.94,152,144,143],[0.3193,0.94,152,147,144],[0.323,0.94,152,146,144],[0.3266,0.94,150,145,144],[0.3303,0.94,153,145,145],[0.3339,0.94,152,141,140],[0.3376,0.94,153,147,143],[0.3412,0.94,154,146,143],[0.3449,0.94,152,146,143],[0.3485,0.94,152,145,143],[0.3522,0.94,150,145,142],[0.3558,0.94,152,145,143],[0.3595,0.94,151,144,143],[0.3631,0.94,151,143,143],[0.3668,0.94,151,142,141],[0.3704,0.94,157,143,141],[0.3741,0.94,157,145,138],[0.3777,0.94,158,147,146],[0.3814,0.94,157,150,145],[0.385,0.94,152,141,139],[0.3887,0.94,160,149,137],[0.3923,0.94,159,147,138],[0.396,0.94,162,147,137],[0.3996,0.94,164,152,144],[0.4033,0.94,160,145,142],[0.4069,0.91,163,156,153],[0.4106,0.94,152,141,137],[0.4142,0.94,162,149,145],[0.4179,0.92,164,155,150],[0.4215,0.94,158,149,150],[0.4252,0.94,158,152,152],[0.4288,0.93,164,152,151],[0.4325,0.94,152,145,144],[0.4361,0.94,157,149,148],[0.4398,0.94,156,148,141],[0.4434,0.94,158,144,135],[0.4471,0.94,154,141,132],[0.4507,0.94,157,145,134],[0.4544,0.94,162,148,137],[0.458,0.94,161,145,137],[0.4617,0.94,164,150,139],[0.4653,0.94,165,152,140],[0.469,0.94,161,148,137],[0.4726,0.94,163,150,138],[0.4763,0.94,166,151,139],[0.4799,0.94,160,148,135],[0.4836,0.94,157,147,134],[0.4872,0.94,165,155,139],[0.4909,0.93,167,155,143],[0.4945,0.92,168,156,144],[0.4982,0.85,175,165,156],[0.5018,0.94,165,154,143],[0.5055,0.92,167,155,145],[0.5091,0.94,158,148,138],[0.5128,0.94,159,151,138],[0.5164,0.94,163,153,143],[0.5201,0.92,168,157,146],[0.5237,0.83,175,167,162],[0.5274,0.89,168,159,153],[0.531,0.92,165,155,149],[0.5347,0.94,163,152,142],[0.5383,0.94,161,151,139],[0.542,0.94,158,147,137],[0.5456,0.94,156,145,136],[0.5493,0.94,157,146,136],[0.5529,0.94,156,146,135],[0.5566,0.94,158,146,137],[0.5602,0.94,158,149,140],[0.5639,0.94,158,148,142],[0.5675,0.94,153,146,136],[0.5712,0.93,165,157,146],[0.5748,0.94,160,149,145],[0.5785,0.94,160,151,143],[0.5821,0.92,164,156,147],[0.5858,0.94,156,147,140],[0.5894,0.94,159,148,145],[0.5931,0.94,156,148,141],[0.5967,0.94,161,154,144],[0.6004,0.94,156,148,139],[0.604,0.94,160,150,144],[0.6077,0.94,157,146,141],[0.6113,0.94,159,150,144],[0.615,0.94,158,147,143],[0.6186,0.94,157,153,140],[0.6223,0.91,166,155,152],[0.6259,0.94,158,150,144],[0.6296,0.85,171,163,161],[0.6332,0.94,158,149,150],[0.6369,0.94,149,142,145],[0.6405,0.94,146,141,142],[0.6442,0.94,143,138,144],[0.6478,0.93,157,155,153],[0.6515,0.25,245,242,248],[0.6551,0.43,218,220,220],[0.6588,0.65,188,188,192],[0.6624,0.5,209,208,212],[0.6661,0.46,214,214,218],[0.6697,0.48,212,210,215],[0.6734,0.45,214,216,218],[0.677,0.51,209,207,212],[0.6807,0.32,235,233,237],[0.6843,0.23,247,247,250],[0.688,0.42,219,221,222],[0.6916,0.48,212,211,215],[0.6953,0.71,180,183,186],[0.6989,0.94,143,142,151],[0.7026,0.71,182,180,185],[0.7062,0.79,172,172,176],[0.7099,0.85,163,165,167],[0.7135,0.89,159,159,162],[0.7172,0.92,156,156,157],[0.7208,0.94,143,141,146],[0.7245,0.94,141,139,142],[0.7281,0.94,143,139,142],[0.7318,0.94,144,141,142],[0.7354,0.94,146,143,144],[0.7391,0.94,145,143,143],[0.7427,0.94,146,142,142],[0.7464,0.94,146,141,144],[0.75,0.94,148,145,147],[0.7536,0.94,146,144,146],[0.7573,0.94,158,154,152],[0.7609,0.92,160,155,154],[0.7646,0.88,164,163,159],[0.7682,0.92,160,155,153],[0.7719,0.9,162,159,157],[0.7755,0.88,165,161,158],[0.7792,0.91,162,157,155],[0.7828,0.89,165,160,156],[0.7865,0.87,166,163,159],[0.7901,0.86,166,165,160],[0.7938,0.86,166,165,160],[0.7974,0.88,165,163,159],[0.8011,0.88,165,162,158],[0.8047,0.87,166,163,160],[0.8084,0.88,164,162,159],[0.812,0.88,165,160,158],[0.8157,0.89,164,159,158],[0.8193,0.88,165,160,158],[0.823,0.88,163,162,159],[0.8266,0.87,166,161,159],[0.8303,0.88,166,161,159],[0.8339,0.86,167,163,160],[0.8376,0.89,163,160,158],[0.8412,0.88,165,160,159],[0.8449,0.87,166,162,159],[0.8485,0.91,159,158,154],[0.8522,0.9,162,160,156],[0.8558,0.87,166,162,159],[0.8595,0.89,164,159,158],[0.8631,0.87,166,163,159],[0.8668,0.89,164,159,157],[0.8704,0.87,166,163,158],[0.8741,0.94,157,153,151],[0.8777,0.89,162,161,157],[0.8814,0.88,166,161,157],[0.885,0.88,163,163,158],[0.8887,0.87,166,159,161],[0.8923,0.12,255,255,255],[0.896,0.87,165,165,157],[0.8996,0.94,153,148,148],[0.9033,0.94,150,147,144],[0.9069,0.94,148,147,145],[0.9106,0.94,150,145,146],[0.9142,0.94,147,145,144],[0.9179,0.94,146,145,143],[0.9215,0.94,144,145,143],[0.9252,0.94,144,145,143],[0.9288,0.94,144,144,144],[0.9325,0.94,140,141,143],[0.9361,0.94,138,138,143],[0.9398,0.91,156,153,165],[0.9434,0.06,255,255,255],[0.9471,0,255,255,255],[0.9507,0,255,255,255],[0.9544,0,255,255,255],[0.958,0,255,255,255],[0.9617,0,255,255,255],[0.9653,0,255,255,255],[0.969,0,255,255,255],[0.9726,0,255,255,255],[0.9763,0,255,255,255],[0.9799,0,255,255,255],[0.9836,0,255,255,255],[0.9872,0,255,255,255],[0.9909,0,255,255,255],[0.9945,0.13,255,255,255],[0.9982,0.06,255,255,255]];
const RING_ST=RSEG.map(([t,a,r,g,b])=>[t,'rgba('+r+','+g+','+b+','+a+')']);
// Тонкие кольца Урана, Нептуна и Юпитера: полосы [внутренний радиус, внешний радиус, непрозрачность] в радиусах планеты
const RINGSPEC={
 uranus:{col:'178,176,172',b:[[1.640,1.652,.2],[1.658,1.668,.2],[1.672,1.684,.2],[1.757,1.769,.22],[1.794,1.806,.22],[1.855,1.867,.2],[1.872,1.884,.22],[1.898,1.910,.2],[1.966,1.978,.24],[2.008,2.030,.5],[2.55,2.9,.035],[3.4,3.9,.02]]},
 neptune:{col:'170,178,200',b:[[1.66,1.74,.07],[2.155,2.168,.3],[2.17,2.31,.05],[2.31,2.334,.12],[2.545,2.568,.36]]},
 jupiter:{col:'200,170,140',b:[[1.29,1.71,.035],[1.71,1.805,.2],[1.8,2.55,.03]]}
};
function drawThinRings(c,x,y,R,front,o,sp){
  const n=axisView(o,GP[o.id]),s=Math.hypot(n[0],n[1]);
  let e1=s>1e-4?[n[1]/s,-n[0]/s,0]:[1,0,0];
  const e2=[n[1]*e1[2]-n[2]*e1[1],n[2]*e1[0]-n[0]*e1[2],n[0]*e1[1]-n[1]*e1[0]];
  c.save();c.translate(x,y);c.transform(e1[0],-e1[1],e2[0],-e2[1],0,0);
  const a0=front?Math.PI-.004:-.004,a1=front?2*Math.PI+.004:Math.PI+.004;
  for(const [ri,ro,al] of sp.b){
    let rI=ri*R,rO=ro*R,a=al;const w=rO-rI;
    if(w<1.1){const mid=(rI+rO)/2;rI=mid-.55;rO=mid+.55;a=al*Math.max(.45,Math.pow(w/1.1,.5));}
    if(rO<2)continue;
    c.fillStyle='rgba('+sp.col+','+Math.min(.9,a)+')';
    c.beginPath();c.arc(0,0,rO,a0,a1);c.arc(0,0,rI,a1,a0,true);c.closePath();c.fill();
  }
  c.restore();
}
function drawRings2(c,x,y,R,front,o){
  if(o&&RINGSPEC[o.id]){drawThinRings(c,x,y,R,front,o,RINGSPEC[o.id]);return;}
  // Кольца лежат в экваториальной плоскости планеты. Плоскость задаётся осью вращения в системе камеры:
  // сверху кольца видны почти кругом, сбоку — тонкой линией. Рисуем в координатах плоскости и проецируем аффинно.
  const n=o?axisView(o,GP[o.id]):[0,.955,.3];
  const s=Math.hypot(n[0],n[1]);
  let e1=s>1e-4?[n[1]/s,-n[0]/s,0]:[1,0,0];                       // большая ось: n × z
  const e2=[n[1]*e1[2]-n[2]*e1[1],n[2]*e1[0]-n[0]*e1[2],n[0]*e1[1]-n[1]*e1[0]]; // n × e1
  c.save();c.translate(x,y);
  c.transform(e1[0],-e1[1],e2[0],-e2[1],0,0);                    // y экрана направлен вниз
  const g=c.createRadialGradient(0,0,1.24*R,0,0,2.34*R);
  for(const [t,col] of RING_ST)g.addColorStop(t,col);
  c.fillStyle=g;c.beginPath();
  // ближняя к зрителю половина кольца: точки с z>0, при этом z(α)=−s·sinα, значит это α∈(π,2π)
  const a0=front?Math.PI-.004:-.004,a1=front?2*Math.PI+.004:Math.PI+.004;
  c.arc(0,0,2.34*R,a0,a1);c.arc(0,0,1.24*R,a1,a0,true);c.closePath();c.fill();
  // тень планеты: цилиндр радиуса R вдоль направления от Солнца, пересечённый с плоскостью колец (эллипс, у тела на стороне, противоположной Солнцу)
  if(o){
    const L=lightView(o),l1=L[0]*e1[0]+L[1]*e1[1]+L[2]*e1[2],l2=L[0]*e2[0]+L[1]*e2[1]+L[2]*e2[2],q=Math.hypot(l1,l2);
    if(q>1e-3){
      const ln=Math.sqrt(Math.max(1e-4,1-q*q)),U=Math.min(R/ln,3*R),th=Math.atan2(l2,l1);
      c.save();c.clip();c.rotate(th+Math.PI);  // локальная ось +x направлена от Солнца
      const pts=[];for(let i=0;i<=24;i++){const u=U*i/24,f=Math.sqrt(Math.max(0,1-(u*ln/R)*(u*ln/R)));pts.push([u,R*1.0*f]);}
      const sg=c.createLinearGradient(0,-1.12*R,0,1.12*R);
      sg.addColorStop(0,'rgba(0,0,0,0)');sg.addColorStop(.14,'rgba(2,3,6,.78)');sg.addColorStop(.86,'rgba(2,3,6,.78)');sg.addColorStop(1,'rgba(0,0,0,0)');
      c.fillStyle=sg;c.beginPath();c.moveTo(0,-R*1.12);
      for(const [u,v] of pts)c.lineTo(u,-v*1.12);
      for(let i=pts.length-1;i>=0;i--)c.lineTo(pts[i][0],pts[i][1]*1.12);
      c.lineTo(0,R*1.12);c.closePath();c.fill();
      c.restore();}
  }
  c.restore();
}
