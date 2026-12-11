// Measured periods are in the catalogue. These fixed viewing angles, compactnesses,
// heat maps and false-colour radio cones are illustrative, not measured geometries.
const PSR_VIS={
  radio:{i:.70,beta:.65,tilt:-.36,phase:.25,u:.36,spot:.100,hot:.74,base:[.72,.84,1.04],tint:[.94,.98,1],beam:1.0},
  quiet:{i:.43,beta:.31,tilt:.44,phase:.85,u:.34,spot:.40,hot:.17,base:[.69,.77,.91],tint:[1,.83,.62],beam:0}
};
function pulsarVisual(o,t){
  const p=PSR_VIS[o.psrRadio?'radio':'quiet'],P=o.psrP;
  const ph=2*Math.PI*(t/P%1)+p.phase;
  const si=Math.sin(p.i),ci=Math.cos(p.i),st=Math.sin(p.tilt),ct=Math.cos(p.tilt);
  const ca=Math.cos(p.beta),sa=Math.sin(p.beta),c=Math.cos(ph),s=Math.sin(ph);
  return {p,axis:[ca*si*st+sa*(c*ct+s*ci*st),ca*si*ct+sa*(-c*st+s*ci*ct),ca*ci-sa*s*si]};
}
function pulsarRadius(o,R){
  return Math.min(Math.max(R,3.5),2500)/Math.sqrt(1-PSR_VIS[o.psrRadio?'radio':'quiet'].u);
}
function pulsarZoom(R){
  const t=Math.max(0,Math.min(1,(R-4)/12));
  return t*t*(3-2*t);
}
const PSR_2D=new WeakMap();
// CPU fallback samples the same bent, self-emitting surface, rather than painting a lit ball.
function drawPulsar2D(o,x,y,R,{p,axis},t){
  const c=ctx,d=pulsarRadius(o,R),fade=pulsarZoom(R);
  c.save();
  if(p.beam>0&&fade>.001){
    c.globalCompositeOperation='lighter';
    const extent=Math.min(R*14,Math.max(W,H)*1.5);
    for(const side of [-1,1]){
      const vx=axis[0]*side,vy=-axis[1]*side,vz=axis[2]*side;
      const l=Math.hypot(vx,vy);
      if(l<.04)continue;
      const nx=-vy/l,ny=vx/l,k=.75+.25*Math.max(0,vz);
      const x0=x+vx*d*.48,y0=y+vy*d*.48,ex=x+vx*extent,ey=y+vy*extent;
      for(const [width,strength] of [[.088,.36],[.045,.49],[.020,.76]]){
        const w=extent*width,w0=R*width*.6;
        const gr=c.createLinearGradient(x0,y0,ex,ey);
        gr.addColorStop(0,'rgba(183,220,255,'+strength*k*fade+')');
        gr.addColorStop(.45,'rgba(101,135,214,'+(strength*.31*k*fade)+')');
        gr.addColorStop(1,'rgba(80,85,160,0)');
        c.fillStyle=gr;c.beginPath();c.moveTo(x0+nx*w0,y0+ny*w0);
        c.lineTo(ex+nx*w,ey+ny*w);c.lineTo(ex-nx*w,ey-ny*w);
        c.lineTo(x0-nx*w0,y0-ny*w0);c.closePath();c.fill();
      }
    }
  }
  c.globalCompositeOperation='source-over';
  const n=Math.min(144,Math.max(24,Math.ceil(d*2))),bucket=Math.floor(t*(p.beam?26:12));
  let cached=PSR_2D.get(o);
  if(!cached){
    const cv=document.createElement('canvas');
    cached={cv,ctx:cv.getContext('2d'),n:0,bucket:-1};
    PSR_2D.set(o,cached);
  }
  if(cached.n!==n||cached.bucket!==bucket){
    const a=cached.ctx;if(cached.cv.width!==n||cached.cv.height!==n)cached.cv.width=cached.cv.height=n;
    const im=a.createImageData(n,n),data=im.data;
    const k=1/(p.spot*p.spot), inv=1/(1-p.u);
    for(let j=0,i=0;j<n;j++)for(let x0=0;x0<n;x0++,i+=4){
      const dx=(2*x0+1)/n-1,dy=1-(2*j+1)/n,b2=dx*dx+dy*dy;
      if(b2>=1)continue;
      const ca=Math.sqrt(1-b2),cp=1-(1-ca)*inv,sp=Math.sqrt(Math.max(0,1-cp*cp));
      const s=b2>1e-8?sp/Math.sqrt(b2):0,mu=cp*axis[2]+s*(dx*axis[0]+dy*axis[1]);
      const hot=(Math.exp((mu-1)*k)+.68*Math.exp((-mu-1)*k))*p.hot;
      const limb=.42+.58*Math.pow(ca,p.beam?.54:.62);
      for(let z=0;z<3;z++){
        const v=(p.base[z]+p.tint[z]*hot)*limb;
        data[i+z]=Math.round(255*Math.min(1,v/(1+.17*v)));
      }
      data[i+3]=Math.round(255*Math.min(1,(1-Math.sqrt(b2))*n*.62));
    }
    a.putImageData(im,0,0);cached.n=n;cached.bucket=bucket;
  }
  if(p.beam){
    const halo=c.createRadialGradient(x,y,d*.86,x,y,d*2.3);
    halo.addColorStop(0,'rgba(113,170,255,.16)');halo.addColorStop(1,'rgba(89,135,231,0)');
    c.fillStyle=halo;c.beginPath();c.arc(x,y,d*2.3,0,2*Math.PI);c.fill();
  }
  c.drawImage(cached.cv,x-d,y-d,d*2,d*2);c.restore();
}

let PSR_GL;
function psrGL(){
  if(PSR_GL!==undefined)return PSR_GL;
  PSR_GL=null;
  try{
    const cv=document.createElement('canvas');cv.width=cv.height=64;
    const gl=cv.getContext('webgl2',{alpha:true,premultipliedAlpha:true,antialias:false,depth:false,stencil:false,preserveDrawingBuffer:false});
    if(!gl)return null;
    const vs='#version 300 es\nin vec2 a;void main(){gl_Position=vec4(a,0.,1.);}';
    const fs=`#version 300 es
precision highp float;
out vec4 o;
uniform vec2 uC,uPx;
uniform vec3 uAxis,uBase,uTint;
uniform float uX,uAA,uBeam,uSpot,uHot,uExtent;
uniform int uN;
float gauss(float x){return exp(-.5*x*x);}
void main(){
  vec2 q=(gl_FragCoord.xy-uC)/uPx;
  float b=length(q);
  // Beloborodov (2002) approximation; b is in circumferential radii.
  float b0=inversesqrt(1.-uX),disc=1.-smoothstep(b0-uAA,b0+uAA,b);
  vec3 rgb=vec3(0.);
  if(disc>0.){
    float ca=sqrt(max(0.,1.-pow(min(b/b0,1.),2.)));
    float cp=clamp(1.-(1.-ca)/(1.-uX),-1.,1.),sp=sqrt(max(0.,1.-cp*cp));
    vec3 n=vec3(b>1e-5?sp*q/b:vec2(0.),cp);
    float m=clamp(dot(n,uAxis),-1.,1.),k=1./(uSpot*uSpot);
    float hot=uHot*(exp((m-1.)*k)+.68*exp((-m-1.)*k));
    float limb=.42+.58*pow(ca,uHot>.4?.54:.62);
    vec3 surface=(uBase+hot*uTint)*limb;
    rgb=disc*surface/(1.+.17*surface);
  }
  // A false-colour emissivity overlay, not visible light scattering in a vacuum.
  // Integrate only for a radio source. A compact, darker cone edge fades before the viewport cutoff.
  if(uBeam>0.&&b<uExtent){
    float halfZ=sqrt(max(0.,uExtent*uExtent-b*b)),step=2./float(uN);
    vec2 acc=vec2(0.);
    for(int i=0;i<60;i++){
      if(i>=uN)break;
      // Denser sampling near the star resolves the narrow cones without pixel noise.
      float t=-1.+(float(i)+.5)*step;
      float z=halfZ*t*(.24+.76*abs(t)),dz=halfZ*step*(.24+1.52*abs(t));
      vec3 p=vec3(q,z);float r=length(p);
      if(r<1.01)continue;
      float m=clamp(dot(p/r,uAxis),-1.,1.),angle=sqrt(max(0.,1.-m*m));
      float spread=.75+.25*smoothstep(1.,5.,r);
      float core=gauss(angle/(.059*spread));
      float rim=gauss((angle-.097*spread)/(.021*spread));
      float fade=smoothstep(1.015,1.5,r)*(1.-smoothstep(.54*uExtent,uExtent,r));
      float base=fade*dz/(.46+r*r*.42)*(z<0.?1.-disc:1.)*(m<0.?.79:1.);
      acc+=base*vec2(core,rim);
    }
    rgb+=uBeam*(vec3(.31,.51,.82)*acc.x+vec3(.25,.32,.62)*acc.y*.53);
    // Evaluate a thin centre line analytically so it does not blink from z-sampling.
    float projection=length(uAxis.xy);
    if(projection>.072){
      vec2 direction=uAxis.xy/projection;
      float along=dot(q,direction);
      float axial=along/projection;
      float side=dot(q,vec2(-direction.y,direction.x)),r=abs(axial),z=axial*uAxis.z;
      float width=max(.68*uAA,r*.024);
      float spine=gauss(side/width)*smoothstep(1.,1.55,r)*(1.-smoothstep(.64*uExtent,uExtent,r));
      float bright=1./(.85+.25*r);
      rgb+=uBeam*spine*bright*(z<0.?1.-disc:1.)*vec3(.62,.88,1.28);
    }
  }
  float halo=(uHot>.4?.082:.018)*exp(-(uHot>.4?3.9:10.)*max(0.,b-b0))*(1.-disc);
  rgb+=halo*vec3(.54,.65,1.);
  float a=clamp(max(max(rgb.r,rgb.g),max(rgb.b,disc)),0.,1.);
  o=vec4(min(rgb,vec3(a)),a);
}`;
    const shader=(type,source)=>{
      const s=gl.createShader(type);gl.shaderSource(s,source);gl.compileShader(s);
      if(!gl.getShaderParameter(s,gl.COMPILE_STATUS))throw new Error(gl.getShaderInfoLog(s));
      return s;
    };
    const pr=gl.createProgram();
    gl.attachShader(pr,shader(gl.VERTEX_SHADER,vs));gl.attachShader(pr,shader(gl.FRAGMENT_SHADER,fs));gl.linkProgram(pr);
    if(!gl.getProgramParameter(pr,gl.LINK_STATUS))throw new Error(gl.getProgramInfoLog(pr));
    const bf=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,bf);gl.bufferData(gl.ARRAY_BUFFER,new Float32Array([-1,-1,1,-1,-1,1,1,1]),gl.STATIC_DRAW);
    const loc=gl.getAttribLocation(pr,'a');gl.enableVertexAttribArray(loc);gl.vertexAttribPointer(loc,2,gl.FLOAT,false,0,0);
    const U={};for(const n of ['uC','uPx','uAxis','uBase','uTint','uX','uAA','uBeam','uSpot','uHot','uExtent','uN'])U[n]=gl.getUniformLocation(pr,n);
    PSR_GL={cv,gl,pr,U};
    cv.addEventListener('webglcontextlost',()=>{if(PSR_GL?.cv===cv)PSR_GL=null;},{once:true});
  }catch(e){PSR_GL=null;}
  return PSR_GL;
}
// J0108's blue cloud is an optional artistic layer, never an observed accretion disk.
// The stable equatorial plane and the radio lighthouse have independent motion.
let PSR_DISPLAY='radio';
try{if(localStorage.getItem('aph_psr_display')==='art')PSR_DISPLAY='art';}catch(e){}
function pulsarDisplayMode(o){return o.psrRadio&&PSR_DISPLAY==='art'?'art':'radio';}
function setPulsarDisplayMode(mode){
  if(mode!=='art'&&mode!=='radio')return;
  PSR_DISPLAY=mode;
  try{localStorage.setItem('aph_psr_display',mode);}catch(e){}
}
function pulsarArtFrame(t,period){
  return {tilt:-.26,turn:2*Math.PI*(t/period%1),flow:2*Math.PI*(t/(5*period)%1)};
}
let PSR_CLOUD_TILE;
const PSR_CLOUD_PARTS=Array.from({length:112},(_,i)=>{
  let s=Math.imul(i+17,1597334677)>>>0;
  const rand=()=>{s=(Math.imul(s,1664525)+1013904223)>>>0;return s/4294967296;};
  return {a:i*2*Math.PI/112,r:.94+2.12*rand(),h:(rand()-.5)*.62,f:.44+rand()*.66,w:rand(),p:rand()*2*Math.PI};
});
function pulsarCloudTile(){
  if(PSR_CLOUD_TILE)return PSR_CLOUD_TILE;
  const cv=document.createElement('canvas');cv.width=cv.height=80;
  const c=cv.getContext('2d'),im=c.createImageData(80,80),data=im.data;
  for(let y=0,i=0;y<80;y++)for(let x=0;x<80;x++,i+=4){
    const a=(x-39.5)/40,b=(y-39.5)/40,r=Math.hypot(a,b);
    if(r>=1)continue;
    const n=.72+.14*Math.sin(8*a-5*b)+.09*Math.sin(14*a+2*b)+.07*Math.cos(21*b+7*a);
    data[i]=110;data[i+1]=172;data[i+2]=253;
    data[i+3]=Math.round(255*n*Math.exp(-2.1*r*r)*Math.pow(1-r*r,1.9));
  }
  c.putImageData(im,0,0);
  return PSR_CLOUD_TILE=cv;
}
function drawPulsarCloud(o,x,y,R,t,front){
  const fade=pulsarZoom(R);if(fade<.02)return;
  const c=ctx,d=pulsarRadius(o,R),{tilt,flow}=pulsarArtFrame(t,o.psrP),tile=pulsarCloudTile();
  const move=2*Math.PI*(t/(20*o.psrP)%1);
  c.save();c.translate(x,y);c.rotate(tilt);c.globalCompositeOperation='lighter';
  for(const q of PSR_CLOUD_PARTS){
    // In this illustrative flow, the inner bands run ahead of the outer bands.
    const speed=q.r<1.55?7:q.r<2.15?5:3,a=q.a+move*speed;
    const sa=Math.sin(a),ca=Math.cos(a);
    if((sa>=0)!==front)continue;
    const rd=q.r+.13*Math.sin(3*a-flow+q.p)+.077*Math.cos(7*a+q.p);
    const px=ca*rd*d,py=(.39*sa*rd+q.h+.065*Math.sin(a*8+flow+q.p))*d;
    const sizeX=q.f*d*(1+.21*Math.cos(a)),sizeY=q.f*d*.57;
    const clump=.70+.30*Math.sin(3*a+q.p-flow);
    c.globalAlpha=fade*(front?.46:.70)*clump*(.32+.68*q.w);
    c.drawImage(tile,px-sizeX,py-sizeY,sizeX*2,sizeY*2);
  }
  c.restore();
}

function drawPulsar(o,x,y,R,t=performance.now()/1000){
  const cloud=pulsarDisplayMode(o)==='art',r=Math.min(Math.max(R,3.5),2500);
  if(cloud)drawPulsarCloud(o,x,y,r,t,false);
  drawPulsarRadio(o,x,y,r,t);
  if(cloud)drawPulsarCloud(o,x,y,r,t,true);
}
function drawPulsarRadio(o,x,y,R,t){
  const model=pulsarVisual(o,t),{p,axis}=model;
  const u=Math.min(Math.max(R,3.5),2500),d=pulsarRadius(o,R);
  const gain=p.beam*pulsarZoom(u),extent=Math.min(14.0,Math.max(2.4,1.5*Math.max(W,H)/u));
  const hw=Math.ceil(gain>.001?Math.max(d+5,u*extent):d+Math.max(5,u*(p.beam?.92:.30)));
  const x0=Math.max(0,Math.floor(x-hw)),x1=Math.min(W,Math.ceil(x+hw)),y0=Math.max(0,Math.floor(y-hw)),y1=Math.min(H,Math.ceil(y+hw));
  if(x1<=x0||y1<=y0)return;
  const G=psrGL();if(!G||G.gl.isContextLost())return drawPulsar2D(o,x,y,u,model,t);
  const pre=(typeof GFX!=='undefined'&&GFX.preset)||-1,fast=pre===1,hi=pre===2;
  let sc=Math.min(window.devicePixelRatio||1,fast?1:2);
  const q=ftEma>30?.45:ftEma>22?.65:1,lim=(fast?.65e6:hi?1.65e6:1.05e6)*q,area=(x1-x0)*(y1-y0)*sc*sc;
  if(area>lim)sc*=Math.sqrt(lim/area);
  const cw=Math.max(2,Math.min(2048,Math.round((x1-x0)*sc))),ch=Math.max(2,Math.min(2048,Math.round((y1-y0)*sc)));
  const {gl,U}=G;
  if(G.cv.width!==cw||G.cv.height!==ch){G.cv.width=cw;G.cv.height=ch;}
  const px=u*cw/(x1-x0),py=u*ch/(y1-y0);
  gl.viewport(0,0,cw,ch);gl.useProgram(G.pr);
  gl.uniform1i(U.uN,Math.max(14,Math.round((fast?20:hi?56:36)*Math.max(.6,q))));
  gl.uniform1f(U.uBeam,gain);gl.uniform1f(U.uExtent,extent);gl.uniform1f(U.uX,p.u);
  gl.uniform1f(U.uSpot,p.spot);gl.uniform1f(U.uHot,p.hot);gl.uniform1f(U.uAA,1.04/Math.min(px,py));
  gl.uniform3fv(U.uAxis,axis);gl.uniform3fv(U.uBase,p.base);gl.uniform3fv(U.uTint,p.tint);
  gl.uniform2f(U.uPx,px,py);gl.uniform2f(U.uC,(x-x0)*cw/(x1-x0),(y1-y)*ch/(y1-y0));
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
    const planeR=o.ns&&R>=4?pulsarRadius(o,R):R;
    if(x+planeR<-60||x-planeR>W+60||y+planeR<-60||y-planeR>H+60)continue;
    if(o.glowC)drawGlowSun(x,y,R,o.glowC);
    if(o.ns)drawPulsar(o,x,y,R);
    if(o.rings&&!(o===modelBody&&o.id==='saturn')&&R>4&&R<4000)drawRings2(ctx,x,y,R,false,o);
    const sphere=!o.isCraft&&!o.ns&&R>=6&&R<2e7;
    if(sphere&&o!==modelBody)spheres.push({b:o,x,y,R});
    HIT.push({o,x,y,r:sphere||o.ns&&R>=4?planeR:0});
    labels.push({o,x,y,R:planeR,sphere});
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

