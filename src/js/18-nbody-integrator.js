// ===== Точная физика: взаимное притяжение N тел. Алгоритм совпадает с Rust-ядром (nbody-rs/src/lib.rs) =====
// NAIF gm_de440.tpc, system GMs in km³/s² converted to AU³/day².
const NB_GM_SCALE=86400**2/149597870.7**3;
const NB_JPL_GM={sun:132712440041.27942,mercury:22031.8685514,venus:324858.592,earth:403503.2356254802,mars:42828.3758157561,jupiter:126712764.1,saturn:37940584.8418,uranus:5794556.4,neptune:6836527.100580399,pluto:975.5};
const NB_GMSUN=NB_JPL_GM.sun*NB_GM_SCALE;
const EPH_IDS=['mercury','venus','earth','mars','jupiter','saturn','uranus','neptune','pluto'];
const NB_RATIO={mercury:6023600,venus:408523.71,earth:328900.56,mars:3098708,jupiter:1047.3486,saturn:3497.898,uranus:22902.98,neptune:19412.24,pluto:1.35e8,ceres:2.12e9,eris:1.2e8,haumea:4.97e8,makemake:6.4e8,gonggong:1.1e9,quaoar:1.3e9,sedna:1e10};
const nbGM=id=>NB_JPL_GM[id]===undefined?NB_GMSUN/NB_RATIO[id]:NB_JPL_GM[id]*NB_GM_SCALE;
const NB_C=173.1446326846693; // скорость света, а.е./сут
const NB_W1=1.3512071919596578,NB_W0=-1.7024143839193153;
class NBody{
  constructor(){this.n=0;this.gm=[];this.x=[];this.v=[];this.t=0;}
  add(gm,x,v){this._a=null;this.gm.push(gm);this.x.push(x.slice());this.v.push(v.slice());return this.n++;}
  barycentre(){
    let m=0;const cx=[0,0,0],cv=[0,0,0];
    for(let i=0;i<this.n;i++){m+=this.gm[i];for(let k=0;k<3;k++){cx[k]+=this.gm[i]*this.x[i][k];cv[k]+=this.gm[i]*this.v[i][k];}}
    if(m===0)return;
    for(let i=0;i<this.n;i++)for(let k=0;k<3;k++){this.x[i][k]-=cx[k]/m;this.v[i][k]-=cv[k]/m;}
  }
  accel(a,x=this.x,v=this.v){
    const n=this.n,gm=this.gm;
    for(let i=0;i<n;i++){a[i][0]=0;a[i][1]=0;a[i][2]=0;}
    for(let i=0;i<n;i++)for(let j=i+1;j<n;j++){
      if(gm[i]===0&&gm[j]===0)continue;
      const dx=x[j][0]-x[i][0],dy=x[j][1]-x[i][1],dz=x[j][2]-x[i][2],r2=dx*dx+dy*dy+dz*dz;
      if(r2===0)throw new RangeError("Coincident gravitating bodies");
      const inv=1/(r2*Math.sqrt(r2));
      a[i][0]+=gm[j]*dx*inv;a[i][1]+=gm[j]*dy*inv;a[i][2]+=gm[j]*dz*inv;
      a[j][0]-=gm[i]*dx*inv;a[j][1]-=gm[i]*dy*inv;a[j][2]-=gm[i]*dz*inv;
    }
    // релятивизм (1PN, поле центрального тела №0): a = GM/(c²r³)·[(4GM/r − v²)·r + 4(r·v)·v]; даёт 43″/век прецессии Меркурия
    const G=this.gr;
    if(G&&gm[0]>0&&n>1){const mu=gm[0],c2=G*G;
      for(let i=1;i<n;i++){
        const rx=x[i][0]-x[0][0],ry=x[i][1]-x[0][1],rz=x[i][2]-x[0][2],ux=v[i][0]-v[0][0],uy=v[i][1]-v[0][1],uz=v[i][2]-v[0][2];
        const r2=rx*rx+ry*ry+rz*rz,r=Math.sqrt(r2),A=4*mu/r-(ux*ux+uy*uy+uz*uz),B=4*(rx*ux+ry*uy+rz*uz),f=mu/(c2*r2*r);
        const gx=f*(A*rx+B*ux),gy=f*(A*ry+B*uy),gz=f*(A*rz+B*uz);
        a[i][0]+=gx;a[i][1]+=gy;a[i][2]+=gz;
        if(gm[i]>0){const q=gm[i]/mu;a[0][0]-=q*gx;a[0][1]-=q*gy;a[0][2]-=q*gz;}
      }}
    // сплюснутость центрального тела (J2): a = −(3/2)·J2·GM·R²/r⁴·[(1−5s²)·r̂ + 2s·k], s = (r̂·k), k — ось вращения
    const J=this.j2;
    if(J&&n>1){const k=J.k;
      for(let i=1;i<n;i++){
        const rx=x[i][0]-x[0][0],ry=x[i][1]-x[0][1],rz=x[i][2]-x[0][2],r2=rx*rx+ry*ry+rz*rz,r=Math.sqrt(r2),s=(rx*k[0]+ry*k[1]+rz*k[2])/r,f=-1.5*J.c/(r2*r2),g=1-5*s*s;
        const jx=f*(g*rx/r+2*s*k[0]),jy=f*(g*ry/r+2*s*k[1]),jz=f*(g*rz/r+2*s*k[2]);
        a[i][0]+=jx;a[i][1]+=jy;a[i][2]+=jz;
        if(gm[i]>0){const q=gm[i]/gm[0];a[0][0]-=q*jx;a[0][1]-=q*jy;a[0][2]-=q*jz;}
      }}
    // приливное влияние дальних тел (список ext: другие планеты, звёзды); R — положение тела относительно центра системы
    const X=this.ext;
    if(X)for(const q of X){const R=q.R,R2=R[0]*R[0]+R[1]*R[1]+R[2]*R[2],Ri=1/(R2*Math.sqrt(R2)),g=q.gm;
      for(let i=0;i<n;i++){const dx=R[0]-x[i][0],dy=R[1]-x[i][1],dz=R[2]-x[i][2],d2=dx*dx+dy*dy+dz*dz,di=1/(d2*Math.sqrt(d2));
        a[i][0]+=g*(dx*di-R[0]*Ri);a[i][1]+=g*(dy*di-R[1]*Ri);a[i][2]+=g*(dz*di-R[2]*Ri);}}
    // приливное влияние далёкого тела (Солнца) в системе, летящей вместе с центром масс подсистемы
    const T=this.tide;
    if(T){const R=T.R,R2=R[0]*R[0]+R[1]*R[1]+R[2]*R[2],Ri=1/(R2*Math.sqrt(R2));
      for(let i=0;i<n;i++){const dx=R[0]-x[i][0],dy=R[1]-x[i][1],dz=R[2]-x[i][2],d2=dx*dx+dy*dy+dz*dz,di=1/(d2*Math.sqrt(d2));
        a[i][0]+=T.gm*(dx*di-R[0]*Ri);a[i][1]+=T.gm*(dy*di-R[1]*Ri);a[i][2]+=T.gm*(dz*di-R[2]*Ri);}}
  }
  drift(h){for(let i=0;i<this.n;i++)for(let k=0;k<3;k++)this.x[i][k]+=this.v[i][k]*h;}
  kick(h){
    if(!this._a)this._a=Array.from({length:this.n},()=>[0,0,0]);
    this.accel(this._a);
    for(let i=0;i<this.n;i++)for(let k=0;k<3;k++)this.v[i][k]+=this._a[i][k]*h;
  }
  // RK4 evaluates the velocity-dependent 1PN acceleration at each stage.
  stepRelativistic(h){
    const x=this.x,v=this.v;
    const work=this._rk&&this._rk.x.length===this.n?this._rk:(this._rk={
      x:x.map(()=>[0,0,0]),v:v.map(()=>[0,0,0]),
      a:Array.from({length:4},()=>x.map(()=>[0,0,0])),
      dx:x.map(()=>[0,0,0]),dv:x.map(()=>[0,0,0])
    });
    for(let stage=0;stage<4;stage++){
      const weight=stage===0||stage===3?1:2;
      if(stage===0){for(let i=0;i<this.n;i++){work.dx[i].fill(0);work.dv[i].fill(0);}}
      const xs=stage===0?x:work.x,vs=stage===0?v:work.v;
      this.accel(work.a[stage],xs,vs);
      for(let i=0;i<this.n;i++)for(let k=0;k<3;k++){
        work.dx[i][k]+=weight*vs[i][k];
        work.dv[i][k]+=weight*work.a[stage][i][k];
        if(stage<3){
          const dt=stage===2?h:h/2;
          const nextX=x[i][k]+dt*vs[i][k];
          work.v[i][k]=v[i][k]+dt*work.a[stage][i][k];
          work.x[i][k]=nextX;
        }
      }
    }
    for(let i=0;i<this.n;i++)for(let k=0;k<3;k++){
      x[i][k]+=h/6*work.dx[i][k];v[i][k]+=h/6*work.dv[i][k];
    }
  }
  step(dt){
    if(this.gr){this.stepRelativistic(dt);this.t+=dt;return;}
    // Yoshida fourth order for position-dependent forces with a fixed step.
    const c1=NB_W1/2,c2=(NB_W0+NB_W1)/2;
    this.drift(c1*dt);this.kick(NB_W1*dt);this.drift(c2*dt);this.kick(NB_W0*dt);this.drift(c2*dt);this.kick(NB_W1*dt);this.drift(c1*dt);
    this.t+=dt;
  }
  // Шаг по физическому времени не зависит от частоты кадров: любой промежуток разбивается на подшаги не длиннее hmax,
  // а при включённом адаптивном режиме — ещё и не длиннее η·(самое короткое динамическое время пары тел √(r³/GM)).
  advanceTo(tEnd,dt){
    const ad=this.adapt,hmax=ad&&this.hmax?this.hmax:dt;
    if(!Number.isFinite(tEnd)||!Number.isFinite(hmax)||hmax<=0)throw new RangeError("Invalid integration interval");
    const direction=Math.sign(tEnd-this.t);
    while(Math.abs(tEnd-this.t)>1e-10){
      let h=hmax;
      if(ad)h=Math.min(h,Math.max(this.hmin||1e-5,(this.eta||.002)*this.tauMin()));
      h=Math.min(h,Math.abs(tEnd-this.t));
      if(this.t+direction*h===this.t)throw new RangeError("Integration step below time precision");
      this.step(direction*h);this.hLast=h;this.nstep=(this.nstep||0)+1;
      if(ad&&this.tol&&this.nstep%(this.ctl||32)===0)this.control(direction*h);
    }
  }
  tauMin(){
    let m=Infinity;const n=this.n,x=this.x,gm=this.gm;
    for(let i=0;i<n;i++)for(let j=i+1;j<n;j++){const g=gm[i]+gm[j];if(g<=0)continue;const dx=x[j][0]-x[i][0],dy=x[j][1]-x[i][1],dz=x[j][2]-x[i][2],r2=dx*dx+dy*dy+dz*dz,t2=r2*Math.sqrt(r2)/g;if(t2<m)m=t2;}
    return Math.sqrt(m);
  }
  clone(){const c=new NBody();c.n=this.n;c.gm=this.gm.slice();c.x=this.x.map(a=>a.slice());c.v=this.v.map(a=>a.slice());c.t=this.t;c.gr=this.gr;c.j2=this.j2;c.tide=this.tide?{gm:this.tide.gm,R:this.tide.R.slice()}:null;c.ext=this.ext;return c;}
  // оценка локальной ошибки шага h методом удвоения шага: (x_h − x_{2·h/2})/(2⁴−1), максимум по телам, а.е.
  localError(h){
    const A=this.clone(),B=this.clone();A.step(h);B.step(h/2);B.step(h/2);let m=0;
    for(let i=0;i<this.n;i++)for(let k=0;k<3;k++)m=Math.max(m,Math.abs(A.x[i][k]-B.x[i][k]));
    return m/15;
  }
  // контроль ошибки: если оценка выше допуска tol (а.е. на шаг) — уменьшаем η, если с большим запасом ниже — осторожно увеличиваем
  control(h){
    const e=this.localError(h);this.err=e;
    if(e>this.tol)this.eta=Math.max(1e-4,this.eta*Math.max(.5,.9*Math.pow(this.tol/e,.2)));
    else if(e<this.tol*.25)this.eta=Math.min(this.etaMax||.02,this.eta*1.15);
  }
  momentum(){const p=[0,0,0];for(let i=0;i<this.n;i++)for(let k=0;k<3;k++)p[k]+=this.gm[i]*this.v[i][k];return p;}
  angMom(){const L=[0,0,0];for(let i=0;i<this.n;i++){const x=this.x[i],v=this.v[i],m=this.gm[i];L[0]+=m*(x[1]*v[2]-x[2]*v[1]);L[1]+=m*(x[2]*v[0]-x[0]*v[2]);L[2]+=m*(x[0]*v[1]-x[1]*v[0]);}return L;}
  // сводка законов сохранения относительно начального состояния base (результат этой же функции)
  diag(base){
    const E=this.energy(),P=this.momentum(),L=this.angMom(),nrm=a=>Math.hypot(a[0],a[1],a[2]);
    let pm=0;for(let i=0;i<this.n;i++)pm+=this.gm[i]*Math.hypot(this.v[i][0],this.v[i][1],this.v[i][2]);
    const d={E,P,L,Pn:pm?nrm(P)/pm:0,Ln:nrm(L)};
    if(base){d.dE=(E-base.E)/Math.abs(base.E);d.dL=nrm([L[0]-base.L[0],L[1]-base.L[1],L[2]-base.L[2]])/(base.Ln||1);}
    return d;
  }
  energy(){
    let e=0;
    for(let i=0;i<this.n;i++){
      const v=this.v[i];e+=.5*this.gm[i]*(v[0]*v[0]+v[1]*v[1]+v[2]*v[2]);
      for(let j=i+1;j<this.n;j++)if(this.gm[i]&&this.gm[j])e-=this.gm[i]*this.gm[j]/Math.hypot(this.x[i][0]-this.x[j][0],this.x[i][1]-this.x[j][1],this.x[i][2]-this.x[j][2]);
    }
    return e/NB_GMSUN;
  }
}
if(typeof module!=='undefined')module.exports={NBody,NB_GMSUN,NB_C};

