// Нейтронная звезда: ядро, дипольное магнитное поле и два луча. Магнитная ось наклонена к оси вращения и вращается вместе со звездой —
// лучи описывают конусы, как у маяка, а сама звезда остаётся на месте. Всё считается в 3D и проецируется на экран.
function drawPulsar2D(o,x,y,R){
  const u=Math.min(Math.max(R,3.5),2500),c=ctx,t=performance.now()/1000;
  const phi=t/o.psrP*6.2832,al=.9,io=.95,tilt=-.5;
  const sA=Math.sin(al),cA=Math.cos(al),sI=Math.sin(io),cI=Math.cos(io),ct=Math.cos(tilt),st=Math.sin(tilt);
  const P=v=>{const X=v[0],Y=-v[1]*cI+v[2]*sI;return [X*ct-Y*st,-(X*st+Y*ct),v[1]*sI+v[2]*cI];}; // [экран x, экран y (вниз), глубина к зрителю]
  const m=[sA*Math.cos(phi),sA*Math.sin(phi),cA];
  const fade=Math.max(0,Math.min(1,(u-5)/14)); // поле и лучи проявляются при приближении
  const len=Math.min(u*26,Math.max(W,H)*.85),bw=Math.max(u*.5,2.2);
  const beam=sg=>{
    const q=P([m[0]*sg,m[1]*sg,m[2]*sg]),d=q[2],ex=x+q[0]*len,ey=y+q[1]*len;
    const L=Math.hypot(q[0],q[1]);if(L<1e-3)return;
    const nx=-q[1]/L,ny=q[0]/L,k=(.14+.86*Math.max(0,d))*o.psrBeam*fade*(d<0?.55:1);
    const gr=c.createLinearGradient(x,y,ex,ey);gr.addColorStop(0,'rgba(200,225,255,'+(.85*k)+')');gr.addColorStop(1,'rgba(120,170,255,0)');
    // мягкий конус из нескольких слоёв: узкий и яркий у звезды, широкий и прозрачный на краю («песочные часы»)
    c.fillStyle=gr;
    const wf=Math.max(.16,Math.min(.34,.34*L+.1));
    for(let li=0;li<40;li++){
      const f=1-li*.024,w1=bw*.5*f,w2=Math.max(bw*1.8,len*L*wf)*f;
      c.globalAlpha=.05;c.beginPath();c.moveTo(x+nx*w1,y+ny*w1);c.lineTo(ex+nx*w2,ey+ny*w2);c.lineTo(ex-nx*w2,ey-ny*w2);c.lineTo(x-nx*w1,y-ny*w1);c.closePath();c.fill();
    }
    c.globalAlpha=1;
    if(d>0){const rr=u*(1.3+1.6*d),gg=c.createRadialGradient(x,y,0,x,y,rr);gg.addColorStop(0,'rgba(215,232,255,'+(.4*d*k)+')');gg.addColorStop(1,'rgba(150,190,255,0)');c.fillStyle=gg;c.beginPath();c.arc(x,y,rr,0,6.2832);c.fill();}
  };
  c.save();c.globalCompositeOperation='lighter';
  let g=c.createRadialGradient(x,y,0,x,y,u*7);
  g.addColorStop(0,'rgba(170,205,255,.5)');g.addColorStop(.18,'rgba(110,160,255,.2)');g.addColorStop(1,'rgba(80,120,255,0)');
  c.fillStyle=g;c.beginPath();c.arc(x,y,u*7,0,6.2832);c.fill();
  beam(1);beam(-1); // дальний луч идёт за звездой, ближний — поверх
  c.globalCompositeOperation='source-over';
  g=c.createRadialGradient(x-u*.2,y-u*.2,0,x,y,u);
  g.addColorStop(0,'#f4f8ff');g.addColorStop(.6,'#a9c6ff');g.addColorStop(1,'#4d73d6');
  c.fillStyle=g;c.beginPath();c.arc(x,y,u*.62+.4,0,6.2832);c.fill();
  // горячие пятна на магнитных полюсах: по ним видно, что звезда вращается
  for(const sg of [1,-1]){const q=P([m[0]*sg,m[1]*sg,m[2]*sg]);if(q[2]>0){
    const hx=x+q[0]*u*.5,hy=y+q[1]*u*.5,hr=u*.2,hg=c.createRadialGradient(hx,hy,0,hx,hy,hr);
    hg.addColorStop(0,'rgba(255,255,255,'+Math.min(1,q[2]*1.4)+')');hg.addColorStop(1,'rgba(255,255,255,0)');c.fillStyle=hg;c.beginPath();c.arc(hx,hy,hr,0,6.2832);c.fill();}}
  c.restore();
}
// ---- Пульсар в шейдере (WebGL2) ----
// Модель: наклонный вращающийся диполь. Свет вокруг нейтронной звезды искривляется (формула Белоборова 2002:
// 1−cosα = (1−cosψ)(1−rs/R)), поэтому видно больше половины поверхности. На магнитных полюсах — горячие пятна,
// от них идут два конуса излучения вдоль магнитной оси; ось вращается вместе со звездой. Лучи интегрируются вдоль луча зрения.
let PSR_GL=undefined;
function psrGL(){
  if(PSR_GL!==undefined)return PSR_GL;
  PSR_GL=null;
  try{
    const cv=document.createElement('canvas');cv.width=cv.height=640;
    const gl=cv.getContext('webgl2',{alpha:true,premultipliedAlpha:true,antialias:false,depth:false,stencil:false,preserveDrawingBuffer:false});
    if(!gl)return null;
    const vs='#version 300 es\nin vec2 a;out vec2 v;void main(){v=a*.5+.5;gl_Position=vec4(a,0.,1.);}';
    const fs=`#version 300 es
precision highp float;
in vec2 v;out vec4 o;
uniform float uHw,uPhi,uAm,uIo,uTilt,uBeam,uX,uRot,uPx,uAA;
uniform int uN;
uniform vec2 uC;
float h(vec2 p){return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);}
void main(){
  vec2 q=(gl_FragCoord.xy-uC)/uPx;float b=length(q);
  vec3 s=normalize(vec3(sin(uIo)*sin(uTilt),sin(uIo)*cos(uTilt),cos(uIo)));
  vec3 e1=normalize(cross(s,vec3(0.,0.,1.)));vec3 e2=cross(s,e1);
  vec3 m=cos(uAm)*s+sin(uAm)*(cos(uPhi)*e1+sin(uPhi)*e2);
  float b0=1./sqrt(1.-uX);
  vec3 rgb=vec3(0.);float disc=0.;
  if(b<b0){
    float sa=b*sqrt(1.-uX),ca=sqrt(max(0.,1.-sa*sa));
    float cp=1.-(1.-ca)/(1.-uX),sp=sqrt(max(0.,1.-cp*cp));
    vec2 dr=b>1e-4?q/b:vec2(1.,0.);
    vec3 n=vec3(sp*dr,cp);
    float d1=acos(clamp(dot(n,m),-1.,1.)),d2=acos(clamp(dot(n,-m),-1.,1.));
    float k=.5/(.17*.17);
    float spot=exp(-d1*d1*k)+exp(-d2*d2*k);
    float aa=smoothstep(b0,b0-uAA,b);
    vec3 surf=vec3(.42,.58,1.)*(.28+.72*pow(ca,.6))+vec3(.9,.95,1.)*spot*(.7+.7*ca)*1.5;
    rgb=surf*aa;disc=aa;
  }
  // конусы излучения вдоль ±m, интеграл вдоль луча зрения
  float discA=smoothstep(b0,b0-uAA,b);
  float acc=0.;float dz=2.*uHw/float(uN);float j=h(gl_FragCoord.xy+uRot);
  for(int i=0;i<72;i++){
    if(i>=uN)break;
    float z=-uHw+(float(i)+j)*dz;
    vec3 P=vec3(q,z);float r=length(P);if(r<1.04)continue;
    float c=dot(P/r,m);float s2=1.-c*c;
    acc+=exp(-s2/.11)/(r*r*.45+1.)*dz*(.35+.65*smoothstep(1.,3.,r))*(z<0.?1.-discA:1.);
  }
  vec3 bc=vec3(.6,.78,1.)*acc*1.15*uBeam;
  vec3 halo=vec3(.28,.45,1.)*.55*exp(-max(b-b0,0.)*1.7)/(1.+b*.3);
  float eg=1.-smoothstep(.55*uHw,uHw,b);
  rgb+=(bc+halo*smoothstep(b0-uAA,b0+uAA,b))*eg;
  float a=clamp(max(max(rgb.r,rgb.g),max(rgb.b,disc)),0.,1.);
  o=vec4(min(rgb,vec3(a)),a);
}`;
    const sh=(t,src)=>{const x=gl.createShader(t);gl.shaderSource(x,src);gl.compileShader(x);if(!gl.getShaderParameter(x,gl.COMPILE_STATUS))throw new Error(gl.getShaderInfoLog(x));return x;};
    const pr=gl.createProgram();gl.attachShader(pr,sh(gl.VERTEX_SHADER,vs));gl.attachShader(pr,sh(gl.FRAGMENT_SHADER,fs));gl.linkProgram(pr);
    if(!gl.getProgramParameter(pr,gl.LINK_STATUS))throw new Error('link');
    const bf=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,bf);gl.bufferData(gl.ARRAY_BUFFER,new Float32Array([-1,-1,1,-1,-1,1,1,1]),gl.STATIC_DRAW);
    const loc=gl.getAttribLocation(pr,'a');gl.enableVertexAttribArray(loc);gl.vertexAttribPointer(loc,2,gl.FLOAT,false,0,0);
    const U={};for(const n of ['uHw','uPhi','uAm','uIo','uTilt','uBeam','uX','uRot','uPx','uAA','uC','uN'])U[n]=gl.getUniformLocation(pr,n);
    PSR_GL={cv,gl,pr,U};
  }catch(e){PSR_GL=null;}
  return PSR_GL;
}
function drawPulsar(o,x,y,R){
  const G=psrGL();if(!G)return drawPulsar2D(o,x,y,R);
  const u=Math.min(Math.max(R,3.5),2500),Hw=Math.max(130,Math.min(u*14,Math.max(W,H)*1.5)),t=performance.now()/1000;
  // рисуем только видимую часть области в родном разрешении экрана — иначе края получаются «лесенкой»
  const x0=Math.max(0,Math.floor(x-Hw)),x1=Math.min(W,Math.ceil(x+Hw)),y0=Math.max(0,Math.floor(y-Hw)),y1=Math.min(H,Math.ceil(y+Hw));
  if(x1<=x0||y1<=y0)return;
  const pre=(typeof GFX!=='undefined'&&GFX.preset)||-1,fastQ=pre===1,hiQ=pre===2; // «Быстро» / «Красиво» из настроек графики
  let sc=Math.min(window.devicePixelRatio||1,fastQ?1:2);const lim=fastQ?.8e6:hiQ?2.4e6:1.7e6,area=(x1-x0)*(y1-y0)*sc*sc;if(area>lim)sc*=Math.sqrt(lim/area);
  const cw=Math.max(2,Math.min(2048,Math.round((x1-x0)*sc))),ch=Math.max(2,Math.min(2048,Math.round((y1-y0)*sc)));
  const {gl,U}=G;if(G.cv.width!==cw||G.cv.height!==ch){G.cv.width=cw;G.cv.height=ch;}
  gl.viewport(0,0,cw,ch);gl.useProgram(G.pr);
  gl.uniform1f(U.uHw,Hw/u);gl.uniform1f(U.uPhi,t/o.psrP*6.2832);gl.uniform1f(U.uAm,.95);gl.uniform1f(U.uIo,1.0);gl.uniform1f(U.uTilt,-.5);
  gl.uniform1i(U.uN,fastQ?20:hiQ?56:36);gl.uniform1f(U.uBeam,o.psrBeam);gl.uniform1f(U.uX,.4);gl.uniform1f(U.uRot,t%7);
  gl.uniform1f(U.uPx,u*cw/(x1-x0));gl.uniform1f(U.uAA,1.6/(u*cw/(x1-x0)));gl.uniform2f(U.uC,(x-x0)*cw/(x1-x0),(y1-y)*ch/(y1-y0));
  gl.clearColor(0,0,0,0);gl.clear(gl.COLOR_BUFFER_BIT);gl.drawArrays(gl.TRIANGLE_STRIP,0,4);
  ctx.drawImage(G.cv,x0,y0,x1-x0,y1-y0);
}
function render(){
  const modelBody=updateMapModel();
  if(GFX.bg)drawBackground();else{ctx.globalAlpha=1;ctx.fillStyle='#000';ctx.fillRect(0,0,W,H);}
  if(GFX.bg){drawLyRings();drawOort();drawBelts();}if(GFX.orb)drawOrbits2();drawTrails();
  fctx.clearRect(0,0,W,H);HIT.length=0;
  const spheres=[],labels=[];
  for(const o of OBJS){
    if(!visible(o))continue;
    const x=toX(o.pos[0]),y=toY(o.pos[1]),R=o.isCraft?0:o.r*cam.ppa;
    if(x+R<-60||x-R>W+60||y+R<-60||y-R>H+60)continue;
    if(o.glowC)drawGlowSun(x,y,R,o.glowC);
    if(o.ns)drawPulsar(o,x,y,R);
    if(o.rings&&!(o===modelBody&&o.id==='saturn')&&R>4&&R<4000)drawRings2(ctx,x,y,R,false,o);
    const sphere=!o.isCraft&&!o.ns&&R>=6&&R<2e7;
    if(sphere&&o!==modelBody)spheres.push({b:o,x,y,R});
    HIT.push({o,x,y,r:sphere?R:0});
    labels.push({o,x,y,R,sphere});
  }
  spheres.sort((a,b)=>b.R-a.R);
  if(GLOK)glSpheres(spheres);
  else for(const s of spheres){if(s.b.tex)drawSphere(s.b,s.x,s.y,s.R);else{ctx.fillStyle=s.b.color;ctx.beginPath();ctx.arc(s.x,s.y,Math.min(s.R,6000),0,6.2832);ctx.fill();}}
  const rects=[];
  const tryLabel=(txt,x,y,col)=>{
    if(!GFX.lab)return;
    fctx.font='500 12.5px Inter,-apple-system,"SF Pro Text","Segoe UI",system-ui,sans-serif';const w=fctx.measureText(txt).width,h=14;x=snap(x);y=snap(y);
    const r={x:x,y:y-h+3,w,h};
    for(const q of rects)if(r.x<q.x+q.w+4&&r.x+r.w+4>q.x&&r.y<q.y+q.h&&r.y+r.h>q.y)return;
    rects.push(r);fctx.textBaseline='alphabetic';fctx.fillStyle='rgba(0,0,0,.55)';fctx.textAlign='left';fctx.fillText(txt,x+.5,y+.9);fctx.fillStyle=col||'#e8edf8';fctx.fillText(txt,x,y);
  };
  const prio={planet:0,star:1,exo:1.5,dwarf:2,moon:3,scope:4,craft:5,comet:6,meteor:7};
  labels.sort((a,b)=>((b.o===follow)-(a.o===follow))||(prio[a.o.cat]-prio[b.o.cat]));
  for(const l of labels){
    const o=l.o,x=l.x,y=l.y,R=l.R,sel=o===follow,big=l.sphere||(o.ns&&R>=4);   // у нейтронной звезды крупный диск — как у сферы: кольцо и подпись идут вокруг диска, а не поверх него
    if(o.rings&&!(o===modelBody&&o.id==='saturn')&&R>4&&R<4000)drawRings2(fctx,x,y,R,true,o);
    if(o.cat==='comet')drawTail(o,x,y);
    const metresToPixels=cam.ppa/(KM_AU*1000);
    const voyagerClose=GFX.models&&o.id==='voyager1'&&metresToPixels>=1.8;
    if(o!==modelBody){
      if(voyagerClose)drawVoyager(x,y,metresToPixels);
      else if(!l.sphere&&!(o.ns&&R>=4))drawMarker(o,x,y,sel);
    }else if(voyagerClose)drawVoyagerRuler(x,y,metresToPixels);
    let ra=1;if(big){const m=Math.min(W,H);ra=Math.max(0,Math.min(1,(m*.5-R)/(m*.16)));}   // кольцо выбора плавно гаснет, когда диск занимает почти весь экран
    if(sel&&ra>.02){fctx.globalAlpha=ra;fctx.strokeStyle='#64d2ff';fctx.lineWidth=1.5;fctx.beginPath();if(voyagerClose&&(voyagerPreview||o===modelBody))fctx.ellipse(x,y,7.5*metresToPixels+6,7*metresToPixels+6,0,0,6.2832);else if(l.sphere&&o._ee&&R>4&&R<6000)fctx.ellipse(x,y,o._ee[0]+6,o._ee[1]+6,-o._ee[2],0,6.2832);else fctx.arc(x,y,big?Math.min(R+6,6000):10,0,6.2832);fctx.stroke();fctx.globalAlpha=1;}
    if(voyagerClose)continue;
    if(big&&R>Math.min(W,H)*.34)continue;
    let show=true;
    if(o.cat==='planet'&&!o.fixed)show=o.a*cam.ppa>14;
    if(x<4||y<4||x>W-4||y>H-4)show=false;
    if(show)tryLabel(TR(o.name)+(o.cat==='star'&&o.dly&&cam.ppa<.5?'  ·  '+String(o.dly).replace('.',',')+' св. г.':''),x+Math.min(big?R*(o.rings?2.5:1):6,420)+7,y+4,sel?'#64d2ff':null);
  }
  
}

for(const id of ['uranus','neptune','jupiter'])if(byId[id])byId[id].rings=true;
let lastW=0,lastH=0,DPRCAP=2,slowN=0,ftEma=16;
function resize(){
  // экранная клавиатура сжимает окно по высоте: пока поле поиска в фокусе, карту не пересчитываем и не растягиваем
  if(lastW&&innerWidth===lastW&&innerHeight<lastH&&document.activeElement&&document.activeElement.id==='q')return;
  DPR=Math.min(devicePixelRatio||1,DPRCAP);W=innerWidth;H=innerHeight;lastW=W;lastH=H;
  for(const c of [cv,glc,fgc])c.style.height=H+'px';
  cv.width=W*DPR;cv.height=H*DPR;ctx.setTransform(DPR,0,0,DPR,0,0);
  resizeLayers();
}
addEventListener('resize',resize);resize();
// iOS при повороте иногда отдаёт устаревший размер окна — перепроверяем после поворота и по таймеру
(function(){
  const chk=()=>{if(innerWidth!==lastW||innerHeight!==lastH){resize();if(typeof simRun!=='undefined'&&simRun){SW=innerWidth;SH=innerHeight;glSize();}}};
  const later=()=>{for(const t of [60,200,500,1000,2000])setTimeout(chk,t);};
  addEventListener('orientationchange',later);addEventListener('resize',later);
  addEventListener('pageshow',chk);document.addEventListener('visibilitychange',()=>{if(!document.hidden)chk();});
  if(window.visualViewport)visualViewport.addEventListener('resize',later);
  setInterval(()=>{if(!(document.activeElement&&document.activeElement.id==='q'))chk();},1500);
})();

