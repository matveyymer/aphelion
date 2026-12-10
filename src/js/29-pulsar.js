// Measured periods are in the catalogue. These fixed viewing angles, compactnesses,
// heat maps and false-colour radio cones are illustrative, not measured geometries.
const PSR_VIS={
  radio:{i:.77,beta:.66,tilt:-.74,phase:.25,u:.36,spot:.125,hot:.62,base:[.61,.72,.91],tint:[.91,.96,1],beam:1.0},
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
    const extent=Math.min(R*10,Math.max(W,H)*1.5);
    for(const side of [-1,1]){
      const vx=axis[0]*side,vy=-axis[1]*side,vz=axis[2]*side;
      const l=Math.hypot(vx,vy);
      if(l<.04)continue;
      const nx=-vy/l,ny=vx/l,k=.75+.25*Math.max(0,vz);
      const x0=x+vx*d*.48,y0=y+vy*d*.48,ex=x+vx*extent,ey=y+vy*extent;
      for(const [width,strength] of [[.15,.30],[.074,.33],[.032,.42]]){
        const w=extent*width,w0=R*width*.6;
        const gr=c.createLinearGradient(x0,y0,ex,ey);
        gr.addColorStop(0,'rgba(148,187,245,'+strength*k*fade+')');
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
      float core=gauss(angle/(.054*spread));
      float rim=gauss((angle-.126*spread)/(.028*spread));
      float fade=smoothstep(1.015,1.5,r)*(1.-smoothstep(.54*uExtent,uExtent,r));
      float base=fade*dz/(.46+r*r*.42)*(z<0.?1.-disc:1.)*(m<0.?.79:1.);
      acc+=base*vec2(core,rim);
    }
    rgb+=uBeam*(vec3(.40,.57,.87)*acc.x+vec3(.33,.31,.63)*acc.y*.76);
  }
  float halo=.018*exp(-10.*max(0.,b-b0))*(1.-disc);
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
// Fixed-axis artistic view for the radio pulsar. These are illustrative plasma
// structures, not detected smoke, a disk, or measured jets around J0108.
let PSR_DISPLAY='art';
try{if(localStorage.getItem('aph_psr_display')==='radio')PSR_DISPLAY='radio';}catch(e){}
function pulsarDisplayMode(o){return o.psrRadio&&PSR_DISPLAY==='art'?'art':'radio';}
function setPulsarDisplayMode(mode){
  if(mode!=='art'&&mode!=='radio')return;
  PSR_DISPLAY=mode;
  try{localStorage.setItem('aph_psr_display',mode);}catch(e){}
}
function pulsarArtFrame(t,period){
  const turn=2*Math.PI*(t/period%1),flow=2*Math.PI*(t/(5*period)%1);
  return {tilt:-.14,turn,flow,swirl:2*flow};
}
const PSR_ART_CACHE=new WeakMap();
function drawPulsarArt(o,x,y,R,t){
  const c=ctx,d=pulsarRadius(o,R),u=pulsarArtFrame(t,o.psrP),fade=pulsarZoom(R);
  c.save();c.translate(x,y);c.rotate(u.tilt);
  const ring=front=>{
    const t0=front?0:Math.PI,t1=t0+Math.PI,g=c.createLinearGradient(-2.5*d,0,2.5*d,0);
    g.addColorStop(0,'#374971');g.addColorStop(.23,'#738ab5');g.addColorStop(.41,'#697aa4');
    g.addColorStop(.64,'#8f79ad');g.addColorStop(.83,'#65749d');g.addColorStop(1,'#34425f');
    c.globalCompositeOperation='lighter';c.strokeStyle=g;
    for(let k=0;k<16;k++){
      const b=k/15-.5,ph=u.flow+k*.631;
      c.globalAlpha=fade*(front?1:.68)*(.018+.062*(1-2*Math.abs(b)));
      c.lineWidth=Math.max(.65,d*(.006+.043*(1-Math.abs(b)*1.65)));
      c.beginPath();
      for(let i=0;i<=52;i++){
        const a=t0+(t1-t0)*i/52;
        const wav=.087*Math.sin(a*4-ph)+.043*Math.sin(a*9+ph*2)+.024*Math.cos(a*17-ph*3);
        const rho=d*(2.1+b*.66+wav);
        const px=rho*Math.cos(a),py=.38*rho*Math.sin(a)+d*(.06*Math.sin(a*6+ph)+.026*Math.cos(a*15-ph*2));
        if(i===0)c.moveTo(px,py);else c.lineTo(px,py);
      }
      c.stroke();
    }
    for(let k=0;k<4;k++){
      const center=(u.flow+k*Math.PI/2)%(2*Math.PI);
      for(let shift=-1;shift<=1;shift++){
        const m=center+shift*2*Math.PI,lo=Math.max(t0,m-.42),hi=Math.min(t1,m+.42);
        if(lo>=hi)continue;
        const r=d*(2.0+k*.095);
        c.globalAlpha=fade*.2*(front?1:.55);c.lineWidth=Math.max(.75,d*.018);
        c.beginPath();
        for(let i=0;i<=14;i++){
          const a=lo+(hi-lo)*i/14,rr=r+d*.062*Math.sin(5*a-u.flow);
          const px=rr*Math.cos(a),py=.381*rr*Math.sin(a)+d*.035*Math.sin(7*a+u.flow);
          if(i)c.lineTo(px,py);else c.moveTo(px,py);
        }
        c.stroke();
      }
    }
  };
  const crown=sg=>{
    const g=c.createLinearGradient(0,sg*d*.72,0,sg*d*2.94);
    g.addColorStop(0,'rgba(171,202,255,0)');
    g.addColorStop(.16,'rgba(169,201,247,.91)');
    g.addColorStop(.32,'rgba(113,160,238,.83)');
    g.addColorStop(.62,'rgba(132,124,225,.50)');
    g.addColorStop(.85,'rgba(111,94,182,.22)');
    g.addColorStop(1,'rgba(95,77,156,0)');
    c.globalCompositeOperation='lighter';c.strokeStyle=g;
    for(let k=0;k<16;k++){
      const p=k*Math.PI/8,seed=Math.sin(k*171.27+sg*1.64),phase=p+sg*u.swirl;
      c.globalAlpha=fade*(.052+.07*(.5+.5*seed));
      c.lineWidth=Math.max(.65,d*(.009+.052*(1-k%4/4)));
      c.beginPath();
      for(let j=0;j<=52;j++){
        const f=j/52,tw=phase+(7.4+seed*.5)*f;
        const rad=d*(.115+.44*f+.11*Math.sin(Math.PI*f))*(1+seed*.15);
        const px=rad*Math.cos(tw)+d*.036*f*Math.sin(6*f+p-u.flow);
        const z=d*(.79+2.15*f)+rad*.27*Math.sin(tw);
        if(j)c.lineTo(px,sg*z);else c.moveTo(px,sg*z);
      }
      c.stroke();
    }
  };
  c.lineCap='round';c.lineJoin='round';
  if(fade>.01){
    ring(false);crown(-1);crown(1);
  }
  c.globalAlpha=1;c.globalCompositeOperation='source-over';
  // A compact self-emitting sphere. Only its surface pattern changes with the spin.
  const n=Math.min(128,Math.max(20,Math.ceil(d*1.72))),bucket=Math.floor(t*30);
  let cache=PSR_ART_CACHE.get(o);
  if(!cache){
    const cv=document.createElement('canvas');
    cache={cv,ctx:cv.getContext('2d'),n:0,bucket:-1};
    PSR_ART_CACHE.set(o,cache);
  }
  if(cache.n!==n||cache.bucket!==bucket){
    if(cache.cv.width!==n||cache.cv.height!==n)cache.cv.width=cache.cv.height=n;
    const im=cache.ctx.createImageData(n,n),data=im.data,s=.60,q=.80,lens=1/(1-PSR_VIS.radio.u);
    for(let row=0,k=0;row<n;row++)for(let col=0;col<n;col++,k+=4){
      const nx=(2*col+1)/n-1,ny=1-(2*row+1)/n,b2=nx*nx+ny*ny;
      if(b2>=1)continue;
      const ca=Math.sqrt(1-b2),cp=1-(1-ca)*lens,sp=Math.sqrt(Math.max(0,1-cp*cp)),iv=b2>1e-8?sp/Math.sqrt(b2):0;
      const sx=iv*nx,sy=iv*ny,mu=sy*s+cp*q,lon=Math.atan2(sy*q-cp*s,sx)-u.turn;
      const lat=Math.asin(Math.min(1,Math.max(-1,mu)));
      const cloud=.47*Math.sin(3*lon+2.7*Math.sin(lat*5+lon))+.33*Math.sin(7*lon-lat*9)+.2*Math.cos(12*lon+lat*17+.7*Math.sin(lat*16));
      const fine=.5+.5*Math.sin(17*lon+6*Math.cos(lat*19+8*lon));
      const limb=.41+.59*Math.pow(ca,.52),cap=.18*Math.pow(Math.abs(mu),7),heat=.125*cloud*Math.max(0,1-mu*mu)+.023*fine+cap;
      data[k]=Math.round(255*Math.min(1,limb*(.66+heat)));
      data[k+1]=Math.round(255*Math.min(1,limb*(.76+heat)));
      data[k+2]=Math.round(255*Math.min(1,limb*(.965+heat*.7)));
      data[k+3]=Math.round(255*Math.min(1,(1-Math.sqrt(b2))*n*.62));
    }
    cache.ctx.putImageData(im,0,0);cache.n=n;cache.bucket=bucket;
  }
  const halo=c.createRadialGradient(0,0,d*.87,0,0,d*1.35);
  halo.addColorStop(0,'rgba(135,175,244,.15)');halo.addColorStop(.46,'rgba(112,157,237,.06)');halo.addColorStop(1,'rgba(88,122,212,0)');
  c.fillStyle=halo;c.beginPath();c.arc(0,0,d*1.35,0,Math.PI*2);c.fill();
  c.drawImage(cache.cv,-d,-d,d*2,d*2);
  if(fade>.01)ring(true);
  c.restore();
}

function drawPulsar(o,x,y,R,t=performance.now()/1000){
  if(pulsarDisplayMode(o)==='art')return drawPulsarArt(o,x,y,Math.min(Math.max(R,3.5),2500),t);
  const model=pulsarVisual(o,t),{p,axis}=model;
  const u=Math.min(Math.max(R,3.5),2500),d=pulsarRadius(o,R);
  const gain=p.beam*pulsarZoom(u),extent=Math.min(11.2,Math.max(2.4,1.5*Math.max(W,H)/u));
  const hw=Math.ceil(gain>.001?Math.max(d+5,u*extent):d+Math.max(5,u*.30));
  const x0=Math.max(0,Math.floor(x-hw)),x1=Math.min(W,Math.ceil(x+hw)),y0=Math.max(0,Math.floor(y-hw)),y1=Math.min(H,Math.ceil(y+hw));
  if(x1<=x0||y1<=y0)return;
  const G=psrGL();if(!G||G.gl.isContextLost())return drawPulsar2D(o,x,y,u,model,t);
  const pre=(typeof GFX!=='undefined'&&GFX.preset)||-1,fast=pre===1,hi=pre===2;
  let sc=Math.min(window.devicePixelRatio||1,fast?1:2);
  const lim=fast?.65e6:hi?1.65e6:1.05e6,area=(x1-x0)*(y1-y0)*sc*sc;
  if(area>lim)sc*=Math.sqrt(lim/area);
  const cw=Math.max(2,Math.min(2048,Math.round((x1-x0)*sc))),ch=Math.max(2,Math.min(2048,Math.round((y1-y0)*sc)));
  const {gl,U}=G;
  if(G.cv.width!==cw||G.cv.height!==ch){G.cv.width=cw;G.cv.height=ch;}
  const px=u*cw/(x1-x0),py=u*ch/(y1-y0);
  gl.viewport(0,0,cw,ch);gl.useProgram(G.pr);
  gl.uniform1i(U.uN,fast?20:hi?56:36);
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

