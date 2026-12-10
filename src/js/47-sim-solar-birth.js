// ---------- 3. Рождение Солнечной системы: коллапс облака → протозвезда и диск → планетезимали → гиганты ----------
// В начале никакой звезды нет: есть вращающееся облако газа и пыли. Его вещество падает к центру (притяжение — масса внутри радиуса:
// вещество облака + уже упавшее на звезду). У вещества с большим моментом импульса падение останавливается центробежной силой,
// оно оседает в диск; остальное попадает в протозвезду. Дальше в диске растут планетезимали и гиганты, газ рассеивается.
const FM={nd:24000,md:4e-8,cell:.3,half:18,R0:30,T0:150,mp:1/24000,bin:.25,nb:200};
const formSmall=()=>QSAVE||Math.min(innerWidth,innerHeight)<700;
function simFormInit(){
  FM.nd=formSmall()?12000:24000;FM.mp=1/FM.nd;
  const nd=FM.nd,dx=new Float32Array(nd*3),dv=new Float32Array(nd*3),al=new Uint8Array(nd).fill(1);
  const cl=[];for(let k=0;k<70;k++){const r=FM.R0*Math.pow(srnd(),.7),c=srnd()*2-1,s=Math.sqrt(1-c*c),t=srnd()*6.2832;cl.push([r*s*Math.cos(t),r*c,r*s*Math.sin(t),1.2+3*srnd()]);}
  const Om=.0039;
  for(let i=0;i<nd;i++){
    let x,y,z;
    if(srnd()<.45){const k=cl[(srnd()*cl.length)|0];x=k[0]+sgauss()*k[3];y=k[1]+sgauss()*k[3];z=k[2]+sgauss()*k[3];}
    else{const r=FM.R0*Math.pow(srnd(),.62),c=srnd()*2-1,s=Math.sqrt(1-c*c),t=srnd()*6.2832;x=r*s*Math.cos(t);y=r*c;z=r*s*Math.sin(t);}
    const rr=Math.hypot(x,y,z);if(rr>FM.R0*1.25){const f=FM.R0*1.25/rr;x*=f;y*=f;z*=f;}
    dx[i*3]=x;dx[i*3+1]=y;dx[i*3+2]=z;
    dv[i*3]=-Om*z*(1+sgauss()*.15)+sgauss()*.004;dv[i*3+1]=sgauss()*.004;dv[i*3+2]=Om*x*(1+sgauss()*.15)+sgauss()*.004;
  }
  const M=0,px=new Float32Array(500*3),pv=new Float32Array(500*3),pm=new Float32Array(500);
  const gi=[{m:1e-3,a0:5.2,a1:3.3,c:[.95,.78,.5]},{m:3e-4,a0:9,a1:7,c:[.9,.85,.6]},{m:6e-5,a0:12.5,a1:14.2,c:[.5,.75,1]},{m:6e-5,a0:15,a1:16.2,c:[.4,.6,1]}];
  gi.forEach(g=>{g.th=srnd()*6.2832;g.a=g.a0;g.mm=0;g.x=g.a0;g.z=0;});
  const jet=[];for(let k=0;k<700;k++)jet.push({p:srnd(),s:(srnd()<.5?1:-1),w:.04+.07*srnd(),a:srnd()*6.2832,v:.7+.6*srnd()});
  Object.assign(SIMV,{q:1,fr:0,dx,dv,al,M,px,pv,pm,gi,jet,t:0,nAlive:nd,ms:.004,acc:0,enc:new Float32Array(FM.nb+2),cnt:new Float32Array(FM.nb+2)});
  Object.assign(CAM,{yaw:.4,pitch:.5,dist:46,minD:32,maxD:120,fov:.8,auto:true});
  ctl('<button id="sp" class="panel">Пауза</button><label class="sl">Скорость<input id="sd" type="range" min="0.2" max="12" step="0.1" value="3"></label><button id="rs" class="panel">Заново</button>');
  simSpeed=3;
  $('sd').oninput=e=>{simSpeed=+e.target.value;};
}
function formAcc(x,y,z,out,mc){ // центральная масса mc + гиганты
  const r2=x*x+y*y+z*z+.0025,k=mc/(r2*Math.sqrt(r2));let ax=-x*k,ay=-y*k,az=-z*k;
  for(const g of SIMV.gi){if(g.mm<1e-7)continue;const dx=x-g.x,dz=z-g.z,d2=dx*dx+y*y+dz*dz+(.45*g.a*Math.cbrt(g.mm/3))**2+1e-4,kk=g.mm/(d2*Math.sqrt(d2));ax-=dx*kk;ay-=y*kk;az-=dz*kk;}
  out[0]=ax;out[1]=ay;out[2]=az;
}
function formMenc(V,r){const f=r/FM.bin,b=Math.min(FM.nb,f|0),fr=f-(f|0);return V.ms+FM.mp*(V.enc[b]+fr*V.cnt[b]);}
function simFormStep(dt){
  if(simPaused)return;const V=SIMV,collapse=V.t<FM.T0;
  // адаптация нагрузки: если кадр дольше ~26 мс — меньше шагов за кадр, если быстро — постепенно возвращаем
  V.q=dt>.026?Math.max(.34,V.q*.94):Math.min(1,V.q*1.01);V.fr++;
  // шаги зависят от реального времени, а не от FPS: длительность симуляции одна и та же на любом устройстве
  // Плавный ход: за кадр симуляция продвигается на dT = реальное время × скорость, постоянной скоростью (не рывками).
  // Число шагов выбирается по измеренной стоимости шага, а шаг h = dT/n подстраивается, поэтому на слабом устройстве время
  // идёт так же быстро, просто с более крупным шагом (в пределах устойчивости).
  const wc=1-sstep((V.t-(FM.T0-20))/40),hmax=.04+.06*wc,dT=Math.min(.05,dt)*simSpeed*(4.5+3.5*wc);
  const cost=V.cost||.3,allow=Math.max(1,Math.min(60,Math.floor(11/cost)));
  const steps=Math.max(1,Math.min(Math.ceil(dT/hmax),allow)),h=Math.min(dT/steps,hmax*2.2);const A=[0,0,0],tb=performance.now();
  for(let s=0;s<steps;s++){
    const tt=V.t-FM.T0,mig=sstep(tt/95),grow=sstep((tt-8)/40),disp=sstep((tt-90)/80);
    for(const g of V.gi){g.a=g.a0+(g.a1-g.a0)*mig;g.th+=Math.pow(g.a,-1.5)*Math.sqrt(Math.max(V.ms,.05))*h;g.mm=tt>0?g.m*grow:0;g.x=g.a*Math.cos(g.th);g.z=g.a*Math.sin(g.th);}
    // профиль массы внутри радиуса
    if(V.t<FM.T0+30&&(V.fr+s)%3===0){ // профиль массы нужен при коллапсе; в диске звезда уже доминирует
      V.cnt.fill(0);
      for(let i=0;i<FM.nd;i++){if(!V.al[i])continue;const o=i*3,r=Math.sqrt(V.dx[o]**2+V.dx[o+1]**2+V.dx[o+2]**2),b=Math.min(FM.nb,(r/FM.bin)|0);V.cnt[b]++;}
      let c=0;for(let b=0;b<=FM.nb;b++){V.enc[b]=c;c+=V.cnt[b];}}
    const kd=.3*h;
    for(let i=0;i<FM.nd;i++){if(!V.al[i])continue;const o=i*3;
      const X=V.dx[o],Y=V.dx[o+1],Z=V.dx[o+2],r=Math.sqrt(X*X+Y*Y+Z*Z);
      if(r<.3){V.al[i]=0;V.ms+=FM.mp;continue;}
      formAcc(X,Y,Z,A,formMenc(V,r));
      V.dv[o]+=A[0]*h*.5;V.dv[o+1]+=A[1]*h*.5;V.dv[o+2]+=A[2]*h*.5;
      V.dx[o]+=V.dv[o]*h;V.dx[o+1]+=V.dv[o+1]*h;V.dx[o+2]+=V.dv[o+2]*h;
      const X2=V.dx[o],Y2=V.dx[o+1],Z2=V.dx[o+2],r2=Math.sqrt(X2*X2+Y2*Y2+Z2*Z2);
      formAcc(X2,Y2,Z2,A,formMenc(V,r2));
      V.dv[o]+=A[0]*h*.5;V.dv[o+1]+=A[1]*h*.5;V.dv[o+2]+=A[2]*h*.5;
      // газ в диске: трение тянет вещество к круговой орбите и гасит вертикальное движение
      const rc=Math.hypot(X2,Z2);
      if(rc>.3&&rc<16&&Math.abs(Y2)<.3*rc+.2){
        const vc=Math.sqrt(formMenc(V,r2)/rc)*(tt>-20&&rc<9?.9:1),tx=-Z2/rc*vc,tz=X2/rc*vc; // вязкость: внутренняя часть диска медленно стекает на звезду
        V.dv[o]+=(tx-V.dv[o])*kd;V.dv[o+2]+=(tz-V.dv[o+2])*kd;V.dv[o+1]-=V.dv[o+1]*kd*2;V.dx[o+1]-=Y2*kd*.8;
      }
      if(tt>0&&rc>19&&srnd()<.004){V.al[i]=0;continue;}
      if(disp>0&&srnd()<disp*8e-4){V.al[i]=0;if(rc<5){V.ms+=FM.mp;}}
    }
    // зародыши планетезималей появляются в диске, когда он уже сформирован
    if(tt>0&&V.M<500&&srnd()<.12){const j=V.M++,o=j*3,r=1.2+13*Math.pow(srnd(),1.3),th=srnd()*6.2832,vc=Math.sqrt(V.ms)*Math.pow(r,-.5);
      V.px[o]=r*Math.cos(th);V.px[o+1]=sgauss()*.004*r;V.px[o+2]=r*Math.sin(th);
      V.pv[o]=-vc*Math.sin(th)+sgauss()*.01*vc;V.pv[o+1]=0;V.pv[o+2]=vc*Math.cos(th)+sgauss()*.01*vc;V.pm[j]=2e-8*(1+srnd()*4);}
    for(let j=0;j<V.M;j++){const o=j*3;
      formAcc(V.px[o],V.px[o+1],V.px[o+2],A,V.ms);V.pv[o]+=A[0]*h*.5;V.pv[o+1]+=A[1]*h*.5;V.pv[o+2]+=A[2]*h*.5;
      V.px[o]+=V.pv[o]*h;V.px[o+1]+=V.pv[o+1]*h;V.px[o+2]+=V.pv[o+2]*h;
      formAcc(V.px[o],V.px[o+1],V.px[o+2],A,V.ms);V.pv[o]+=A[0]*h*.5;V.pv[o+1]+=A[1]*h*.5;V.pv[o+2]+=A[2]*h*.5;
    }
    // расчистка щелей гигантами
    if((V.fr+s)%3===0)for(const g of V.gi){const rh=g.a*Math.cbrt(g.mm/3),w=2.6*rh;if(w<.01)continue;
      const kick=3*h*.012*g.mm/1e-3*Math.min(1,g.a/5);
      for(let i=0;i<FM.nd;i++){if(!V.al[i])continue;const o=i*3,r=Math.hypot(V.dx[o],V.dx[o+2]),d=r-g.a;if(Math.abs(d)<w){const f=kick*(1-Math.abs(d)/w)*(d>=0?1:-1)/r;V.dv[o]+=V.dx[o]*f;V.dv[o+2]+=V.dx[o+2]*f;}}}
    V.t+=h;
  }
  {const c=(performance.now()-tb)/steps;V.cost=V.cost?V.cost*.9+c*.1:c;}
  if(V.M>0&&V.t>FM.T0&&V.fr%2===0)formAccrete();
}
function formAccrete(){
  const V=SIMV,C=FM.cell,H=FM.half,G=Math.ceil(2*H/C),head=new Int32Array(G*G).fill(-1),nx=new Int32Array(FM.nd);
  for(let i=0;i<FM.nd;i++){if(!V.al[i])continue;const o=i*3,cx=((V.dx[o]+H)/C)|0,cz=((V.dx[o+2]+H)/C)|0;if(cx<0||cz<0||cx>=G||cz>=G){V.al[i]=0;continue;}const c=cz*G+cx;nx[i]=head[c];head[c]=i;}
  for(let j=0;j<V.M;j++){
    const o=j*3,m=V.pm[j],rc=.09+5*Math.cbrt(m),cx=((V.px[o]+H)/C)|0,cz=((V.px[o+2]+H)/C)|0,rr=Math.ceil(rc/C);
    for(let a=cx-rr;a<=cx+rr;a++)for(let b=cz-rr;b<=cz+rr;b++){if(a<0||b<0||a>=G||b>=G)continue;
      for(let i=head[b*G+a];i>=0;i=nx[i]){if(!V.al[i])continue;const p=i*3,ex=V.dx[p]-V.px[o],ey=V.dx[p+1]-V.px[o+1],ez=V.dx[p+2]-V.px[o+2];
        if(ex*ex+ey*ey+ez*ez<rc*rc){const mm=V.pm[j],t=mm+FM.md;for(let k=0;k<3;k++)V.pv[o+k]=(V.pv[o+k]*mm+V.dv[p+k]*FM.md)/t;V.pm[j]=t;V.al[i]=0;}}}
  }
  // столкновения планетезималей
  for(let a=0;a<V.M;a++){for(let b=a+1;b<V.M;b++){
    const oa=a*3,ob=b*3,dx=V.px[oa]-V.px[ob],dz=V.px[oa+2]-V.px[ob+2];if(Math.abs(dx)>.5||Math.abs(dz)>.5)continue;
    const dy=V.px[oa+1]-V.px[ob+1],ra=.03+2.4*Math.cbrt(V.pm[a]),rb=.03+2.4*Math.cbrt(V.pm[b]);
    if(dx*dx+dy*dy+dz*dz<(ra+rb)*(ra+rb)){
      const ma=V.pm[a],mb=V.pm[b],t=ma+mb;for(let k=0;k<3;k++){V.px[oa+k]=(V.px[oa+k]*ma+V.px[ob+k]*mb)/t;V.pv[oa+k]=(V.pv[oa+k]*ma+V.pv[ob+k]*mb)/t;}V.pm[a]=t;
      const L=V.M-1;if(b!==L){for(let k=0;k<3;k++){V.px[ob+k]=V.px[L*3+k];V.pv[ob+k]=V.pv[L*3+k];}V.pm[b]=V.pm[L];}V.M=L;b--;}
  }}
  for(let j=V.M-1;j>=0;j--){const o=j*3,r=Math.hypot(V.px[o],V.px[o+2]);if(r<.35||r>34){const L=V.M-1;if(j!==L){for(let k=0;k<3;k++){V.px[o+k]=V.px[L*3+k];V.pv[o+k]=V.pv[L*3+k];}V.pm[j]=V.pm[L];}V.M=L;}}
}
function simFormDraw(){
  const V=SIMV;let n=0,alive=0;const tt=V.t-FM.T0,cf=1-sstep((V.t-FM.T0+30)/70),disp=sstep((tt-90)/80);
  // протозвезда: растёт по мере падения вещества
  const sm=Math.sqrt(V.ms);
  putP(n++,0,0,0,1,.72+.2*sm,.45+.4*sm,.5+5*sm,.08+.5*sm);
  putP(n++,0,0,0,1,.6,.4,.08+.5*sm,.5+2.2*sm);
  // биполярные струи: активны, пока идёт интенсивная аккреция
  const ja=sstep((V.t-35)/40)*(1-sstep((tt-30)/80));
  if(ja>.02)for(const q of V.jet){const S=14,s=((q.p+V.t*.012*q.v)%1)*S,w=q.w*(.4+s*.35);
    putP(n++,Math.cos(q.a)*w,q.s*s,Math.sin(q.a)*w,.55,.78,1,ja*.5*(1-s/S),.07);}
  for(let i=0;i<FM.nd;i++){if(!V.al[i])continue;alive++;const o=i*3,r=Math.hypot(V.dx[o],V.dx[o+1],V.dx[o+2]),rc=Math.hypot(V.dx[o],V.dx[o+2]),ice=sstep((rc-2.6)/.8);
    const heat=Math.exp(-r/2.2);
    // облако: холодная буро-красная пыль, ближе к центру теплее; диск: каменная внутри, ледяная снаружи
    const cr=cf*(.62+.38*heat)+(1-cf)*(1-.45*ice),cg=cf*(.4+.4*heat)+(1-cf)*.7,cb=cf*(.36+.3*heat)+(1-cf)*(.5+.5*ice);
    putP(n++,V.dx[o],V.dx[o+1],V.dx[o+2],cr,cg,cb,(cf*.05+(1-cf)*.04)*(1-.8*disp)*(1+2*heat),(cf*.55+(1-cf)*.9)/(.5+Math.min(r,14)*.12));}
  for(let j=0;j<V.M;j++){const o=j*3,r=Math.hypot(V.px[o],V.px[o+2]),ice=sstep((r-2.6)/.8),m=V.pm[j];
    putP(n++,V.px[o],V.px[o+1],V.px[o+2],1-.4*ice,.75+.1*ice,.62+.38*ice,.9,.045+6*Math.cbrt(m));}
  if(tt>2)for(const g of V.gi)if(g.mm>1e-7)putP(n++,g.x,0,g.z,g.c[0],g.c[1],g.c[2],2.2,.12+3.2*Math.cbrt(g.mm));
  V.nAlive=alive;
  sceneBegin();drawPts(n);sceneEnd(.8,1.35);
  const my=V.t<FM.T0?.5*V.t/FM.T0:.5+tt*.2;
  const ph=V.t<FM.T0*.45?'Холодное вращающееся облако газа и пыли начинает коллапсировать. Звезды ещё нет.':V.t<FM.T0?'В центре растёт протозвезда, вещество с большим моментом импульса оседает в диск, из полюсов бьют струи.':tt<30?'Протопланетный диск: пылинки слипаются в камни и глыбы.':tt<70?'Рост планетезималей и планетарных зародышей.':'Гиганты вырастают, расчищают щели и мигрируют, газ рассеивается звёздным ветром.';
  setCap('<span class="cn">Прошло около '+my.toFixed(2)+' млн лет · масса протозвезды '+V.ms.toFixed(2)+' M☉'+(V.M?' · планетезималей: '+V.M:'')+'</span><b>Рождение Солнечной системы</b>'+ph);
}

