// ---------- 5. Млечный Путь: рукава, искривлённый диск, Sgr A*, Солнце с планетами ----------
// Единицы: 1 = 1 кпк, время в млн лет. Положения считаются аналитически от времени, поэтому ход симуляции
// не зависит от FPS и не накапливает ошибку. Масштабы по вертикали и размеры орбит планет преувеличены.
const MW={R:15,rs:8.2,v0:.2325,Wp:.0195,W:3.2,Tz:70,Ts:12};
const mwOm=r=>MW.v0/Math.sqrt(r*r+1.5);                 // почти плоская кривая вращения, твёрдое тело в центре
const mwWarp=(r,th)=>{const q=r/MW.R;return MW.W*Math.pow(q,2.2)*Math.sin(th-.5)+.28*q*Math.sin(r*.85+2*th);};
const MWP=[{r:.16,T:4.2,c:[.45,.7,1],n:'Земля'},{r:.27,T:6.6,c:[1,.78,.5],n:'Юпитер'},{r:.4,T:10.5,c:[1,.92,.7],n:'Сатурн'}];
const mwTilt=Math.PI/3,mwC=Math.cos(mwTilt),mwS=Math.sin(mwTilt);
function mwSun(t,o){
  const th=1.2+mwOm(MW.rs)*t,r=MW.rs+.18*Math.sin(t*.043);
  o[0]=r*Math.cos(th);o[2]=r*Math.sin(th);o[1]=.45*mwWarp(r,th)+.42*Math.sin(6.2832*t/MW.Tz);
}
function mwPl(t,k,o){
  mwSun(t,o);const p=MWP[k],a=6.2832*t/p.T+k*2.1,c=Math.cos(a)*p.r,s=Math.sin(a)*p.r;
  o[0]+=c;o[1]+=s*mwC;o[2]+=s*mwS;
}
function simMwInit(){
  const small=QSAVE||Math.min(innerWidth,innerHeight)<700,n=small?16000:36000;
  const r=new Float32Array(n),th=new Float32Array(n),w=new Float32Array(n),ph=new Float32Array(n),hy=new Float32Array(n),
    cr=new Float32Array(n*3),al=new Float32Array(n),sz=new Float32Array(n),arm=new Uint8Array(n);
  const pitch=1/Math.tan(.34);
  for(let i=0;i<n;i++){
    let rr,ok=0;
    while(!ok){const u=srnd();rr=-4.6*Math.log(1-u*(1-Math.exp(-3.2)));ok=srnd()<.5+.5*Math.pow(Math.cos(rr*1.15),2)&&rr>.7;} // концентрические полосы плотности
    const isArm=srnd()<.7;arm[i]=isArm?1:0;
    r[i]=rr;
    if(isArm){const k=(srnd()*4)|0;if(k%2===1&&srnd()<.5){i--;continue;}
      th[i]=Math.log(rr)*pitch+k*1.5708+sgauss()*(.1+.012*rr);}
    else th[i]=srnd()*6.2832;
    w[i]=(.12+.2*srnd())*(isArm?1:0);ph[i]=srnd()*6.2832;
    hy[i]=sgauss()*(.05+.035*rr);
    const inner=Math.exp(-rr/2.2),f=isArm?1:.4;
    cr[i*3]=(.62+.38*inner+.2*(1-inner))*f+.1;cr[i*3+1]=(.68+.1*inner)*f+.1;cr[i*3+2]=(1-.35*inner)*f+.15;
    al[i]=(isArm?.5:.12)*(.45+.55*srnd())/(1+2.2*inner);
    sz[i]=.06+.06*srnd()+(isArm?.02:0);
  }
  // аккреционный диск и фотонное кольцо вокруг Sgr A*
  const nb=small?500:900,ba=new Float32Array(nb),br=new Float32Array(nb);
  for(let i=0;i<nb;i++){br[i]=.3+.9*Math.pow(srnd(),1.6);ba[i]=srnd()*6.2832;}
  const tl=[];for(let k=0;k<4;k++)tl.push({x:new Float32Array(1400*3),n:0,head:0,last:-1e9});
  Object.assign(SIMV,{r,th,w,ph,hy,cr,al,sz,arm,n,nb,ba,br,t:0,tl,ts:[0,0,0],cur:null});
  Object.assign(CAM,{yaw:.5,pitch:.42,dist:27,minD:20,maxD:90,fov:.8,auto:true});
  ctl('<button id="sp" class="panel">Пауза</button><label class="sl">Скорость<input id="sd" type="range" min="0.1" max="4" step="0.05" value="1"></label><button id="rs" class="panel">Заново</button>');
  simSpeed=1;$('sd').oninput=e=>{simSpeed=+e.target.value;};
}
function mwPushTrails(t){
  const V=SIMV,o=[0,0,0];
  // следы выбираются с постоянным шагом по времени: у Солнца 0,5 млн лет, у планет 0,12 млн лет
  for(let k=0;k<4;k++){
    const T=V.tl[k],ds=k===0?.5:.12;
    if(T.last<-1e8)T.last=t-ds*2;
    if(t-T.last>ds*60)T.last=t-ds*60;
    while(T.last+ds<=t){T.last+=ds;if(k===0)mwSun(T.last,o);else mwPl(T.last,k-1,o);
      const h=T.head*3;T.x[h]=o[0];T.x[h+1]=o[1];T.x[h+2]=o[2];T.head=(T.head+1)%1400;if(T.n<1400)T.n++;}
  }
}
function simMwStep(dt){
  if(simPaused)return;const V=SIMV;V.t+=Math.min(.05,dt)*simSpeed*MW.Ts;mwPushTrails(V.t);
}
function simMwDraw(){
  const V=SIMV,t=V.t;let n=0;
  const Wp=MW.Wp*t;
  for(let i=0;i<V.n;i++){
    const rr=V.r[i];let a;
    if(V.arm[i])a=V.th[i]+Wp+V.w[i]*Math.sin(t*.05+V.ph[i]);else a=V.th[i]+mwOm(rr)*t;
    const y=mwWarp(rr,a)+V.hy[i];
    putP(n++,rr*Math.cos(a),y,rr*Math.sin(a),V.cr[i*3],V.cr[i*3+1],V.cr[i*3+2],V.al[i],V.sz[i]);
  }
  // Sgr A*: наклонный аккреционный диск, быстрее вращается ближе к дыре; центр остаётся тёмным
  const ti=.35,ci=Math.cos(ti),si=Math.sin(ti);
  for(let i=0;i<V.nb;i++){const r=V.br[i],a=V.ba[i]+t*.9/Math.pow(r,1.5)*.25,x=r*Math.cos(a),z=r*Math.sin(a),hot=Math.exp(-(r-.3)*2.2);
    putP(n++,x,z*si,z*ci,1,.55+.4*hot,.25+.6*hot*hot,.5*(.3+hot),.05+.09*hot);}
  for(let i=0;i<90;i++){const a=i/90*6.2832;putP(n++,.26*Math.cos(a),.26*Math.sin(a)*si,.26*Math.sin(a)*ci,1,.9,.7,.5,.06);}
  for(let i=0;i<14;i++){const a=i/14*6.2832;putP(n++,1.1*Math.cos(a),1.1*Math.sin(a)*si,1.1*Math.sin(a)*ci,1,.6,.3,.07,.9);}
  // следы
  const cols=[[.7,.8,1],[.5,.75,1],[1,.8,.55],[1,.93,.72]],o=[0,0,0];
  for(let k=0;k<4;k++){const T=V.tl[k],m=T.n,sa=k===0?.22:.4,ss=k===0?.03:.02;
    for(let j=0;j<m;j++){const idx=((T.head-m+j)%1400+1400)%1400*3,f=(j+1)/m;
      putP(n++,T.x[idx],T.x[idx+1],T.x[idx+2],cols[k][0],cols[k][1],cols[k][2],sa*f*f,ss+.012*f);}}
  mwSun(t,o);
  putP(n++,o[0],o[1],o[2],1,.7,.25,2.6,.5);putP(n++,o[0],o[1],o[2],1,.85,.55,1.3,.14);
  for(let k=0;k<3;k++){mwPl(t,k,o);const c=MWP[k].c;putP(n++,o[0],o[1],o[2],c[0],c[1],c[2],2,.07+.025*k);}
  // свечение центра
  putP(n++,0,0,0,1,.65,.35,.12,2.4);
  sceneBegin();drawPts(n);sceneEnd(.85,1.3);
  const rev=(Wp*0+mwOm(MW.rs)*t)/6.2832;
  setCap('<span class="cn">Время: '+Math.round(t)+' млн лет · витков Солнца вокруг центра: '+rev.toFixed(2)+' · '+(V.n+V.nb).toLocaleString('ru-RU')+' звёзд</span><b>Млечный Путь</b>Солнце (8,2 кпк от центра, 230 км/с) делает оборот за ~225 млн лет и каждые ~70 млн лет колеблется вверх и вниз сквозь диск. Планеты ходят вокруг него, поэтому след Солнца — винт. В центре чёрная дыра Sgr A* (4,3 млн масс Солнца). Вертикальный масштаб и орбиты планет преувеличены.');
}
