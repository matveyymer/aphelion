// ===== Симуляции (WebGL2): Большой взрыв, столкновение галактик, рождение Солнечной системы, чёрная дыра =====
const SIMS=[
 {id:'bang',t:'Большой взрыв'},{id:'gal',t:'Столкновение галактик'},{id:'form',t:'Рождение системы'},{id:'bh',t:'Чёрная дыра'},{id:'mw',t:'Млечный Путь'}
];
const simp=document.createElement('div');simp.id='simp';simp.hidden=true;
simp.innerHTML='<canvas id="simcv" style="touch-action:none"></canvas><div id="simtop"></div><div id="simcap"></div><div id="simctl"></div>';
document.body.insertBefore(simp,$('bottom'));
const simcv=$('simcv'),simTop=$('simtop'),simCap=$('simcap'),simCtl=$('simctl');
simTop.innerHTML=SIMS.map(s=>'<button data-s="'+s.id+'">'+s.t+'</button>').join('');
let simId='bang',simRun=false,simPaused=false,simSpeed=1,SW=0,SH=0,GW=2,GH=2,simLast=0;
const srnd=(()=>{let s=12345;return()=>{s=(s*1664525+1013904223)>>>0;return s/4294967296;};})();
const sgauss=()=>{let u=0;for(let i=0;i<4;i++)u+=srnd();return (u-2)*1.7;};
const ctl=(h)=>{simCtl.innerHTML=h;};
const SIMV={};
const CAM={yaw:.6,pitch:.5,dist:3,auto:true,minD:.4,maxD:200,fov:.8};

// ---- WebGL2 ----
let gl=null,GLX={};
const VSQ='#version 300 es\nvoid main(){vec2 p=vec2((gl_VertexID<<1)&2,gl_VertexID&2);gl_Position=vec4(p*2.-1.,0.,1.);}';
function mkProg(vs,fs){
  const sh=(t,s)=>{const o=gl.createShader(t);gl.shaderSource(o,s);gl.compileShader(o);if(!gl.getShaderParameter(o,gl.COMPILE_STATUS))console.error(gl.getShaderInfoLog(o));return o;};
  const p=gl.createProgram();gl.attachShader(p,sh(gl.VERTEX_SHADER,vs));gl.attachShader(p,sh(gl.FRAGMENT_SHADER,fs));gl.linkProgram(p);
  if(!gl.getProgramParameter(p,gl.LINK_STATUS))console.error(gl.getProgramInfoLog(p));
  const u={};const n=gl.getProgramParameter(p,gl.ACTIVE_UNIFORMS);for(let i=0;i<n;i++){const a=gl.getActiveUniform(p,i);u[a.name]=gl.getUniformLocation(p,a.name);}
  return {p,u};
}
function mkTex(w,h,hdr){
  const t=gl.createTexture();gl.bindTexture(gl.TEXTURE_2D,t);
  if(hdr)gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA16F,w,h,0,gl.RGBA,gl.HALF_FLOAT,null);else gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA8,w,h,0,gl.RGBA,gl.UNSIGNED_BYTE,null);
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE);
  const f=gl.createFramebuffer();gl.bindFramebuffer(gl.FRAMEBUFFER,f);gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,gl.TEXTURE_2D,t,0);
  return {t,f,w,h};
}
simcv.addEventListener('webglcontextlost',e=>{e.preventDefault();window.GLOST=(window.GLOST||0)+1;if(window.GERR)GERR.push('sim GL context lost');GLX.lost=true;});
simcv.addEventListener('webglcontextrestored',()=>{
  gl=null;
  for(const key of Object.keys(GLX))delete GLX[key];
  for(const key of ['gbuf','gcol','gvp','gvd'])delete SIMV[key];
  SIMV.started=0;
  if(!glInit())return;
  if(simRun){simSet(simId);SIMV.started=1;simLast=performance.now();}
});
function glInit(){
  if(gl||GLX.failed)return !!gl;
  gl=simcv.getContext('webgl2',{antialias:false,alpha:false,powerPreference:'high-performance'});
  if(!gl){GLX.failed=true;return false;}
  GLX.hdr=!!gl.getExtension('EXT_color_buffer_float')||!!gl.getExtension('EXT_color_buffer_half_float');
  GLX.pt=mkProg(
   '#version 300 es\nin vec3 aP;in vec4 aC;in float aS;uniform mat4 uVP;uniform float uSc;out vec4 vC;\nvoid main(){vec4 c=uVP*vec4(aP,1.);gl_Position=c;float w=max(c.w,.01);gl_PointSize=clamp(aS*uSc/w,1.,110.);vC=aC;if(c.w<=0.)gl_Position=vec4(2.,2.,2.,1.);}',
   '#version 300 es\nprecision highp float;in vec4 vC;out vec4 o;\nvoid main(){vec2 d=gl_PointCoord*2.-1.;float r2=dot(d,d);if(r2>1.)discard;float g=exp(-r2*4.2)*(1.-smoothstep(.72,1.,r2));o=vec4(vC.rgb*vC.a*g,1.);}');
  GLX.dn=mkProg(VSQ,'#version 300 es\nprecision highp float;uniform sampler2D uT;uniform vec2 uTx;out vec4 o;\nvoid main(){vec2 uv=gl_FragCoord.xy*uTx;vec4 s=texture(uT,uv+uTx*vec2(-1.,-1.))+texture(uT,uv+uTx*vec2(1.,-1.))+texture(uT,uv+uTx*vec2(-1.,1.))+texture(uT,uv+uTx*vec2(1.,1.));s*=.25;vec4 c=texture(uT,uv)*2.+texture(uT,uv+uTx*vec2(2.,0.))+texture(uT,uv-uTx*vec2(2.,0.))+texture(uT,uv+uTx*vec2(0.,2.))+texture(uT,uv-uTx*vec2(0.,2.));o=s*.6+(c/6.)*.4;}');
  GLX.cp=mkProg(VSQ,'#version 300 es\nprecision highp float;uniform sampler2D uS,uB1,uB2,uB3;uniform vec2 uRes;uniform float uK,uE;out vec4 o;\nuniform float uHd;void main(){vec2 uv=gl_FragCoord.xy/uRes;vec3 c=texture(uS,uv).rgb+uK*(texture(uB1,uv).rgb*.34+texture(uB2,uv).rgb*.42+texture(uB3,uv).rgb*.55);c=1.-exp(-c*uE);c=pow(c,vec3(.92));vec2 q=uv-.5;c*=1.-dot(q,q)*.45;c*=1.+uHd*1.4*smoothstep(.55,1.,max(c.r,max(c.g,c.b)));o=vec4(c,1.);}');
  gl.bindVertexArray(null);
  GLX.vao=gl.createVertexArray();gl.bindVertexArray(GLX.vao);
  GLX.buf=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,GLX.buf);gl.bufferData(gl.ARRAY_BUFFER,8*4*90000,gl.DYNAMIC_DRAW);
  const L=(n,s,o)=>{const a=gl.getAttribLocation(GLX.pt.p,n);gl.enableVertexAttribArray(a);gl.vertexAttribPointer(a,s,gl.FLOAT,false,32,o);};
  L('aP',3,0);L('aC',4,12);L('aS',1,28);
  GLX.empty=gl.createVertexArray();
  GLX.bh=mkProg(VSQ,BH_FS);
  return true;
}
function deleteSimTarget(target){
  if(!target)return;
  gl.deleteFramebuffer(target.f);gl.deleteTexture(target.t);
}
function glSize(){
  if(!gl||GLX.lost)return;
  const mob=matchMedia('(pointer:coarse)').matches,cap=(simId==='bh'?(BH_PREF.model==='kerr'?.38e6:1.1e6):2.6e6)*(QSAVE?.5:1)*(mob?.6:1);
  let d=Math.min(GFX.res||2,devicePixelRatio||1)*(GFX.simQ===1?.55:GFX.simQ===2?1:GFX.simScale);const kx=(GFX.res>2&&!mob)?2.2:1;if(SW*SH*d*d>cap*kx)d=Math.sqrt(cap*kx/(SW*SH));
  const width=Math.max(2,Math.round(SW*d)),height=Math.max(2,Math.round(SH*d));
  if(GLX.sc&&GW===width&&GH===height&&GLX.bloom===GFX.bloom&&GLX.displayHDR===GFX.hdr){
    simcv.style.width=SW+'px';simcv.style.height=SH+'px';
    return;
  }
  deleteSimTarget(GLX.sc);
  for(const target of GLX.bl||[])deleteSimTarget(target);
  GW=width;GH=height;GLX.bloom=GFX.bloom;GLX.displayHDR=GFX.hdr;
  simcv.width=GW;simcv.height=GH;simcv.style.width=SW+'px';simcv.style.height=SH+'px';GFX.hdrCfg(simcv,gl);
  GLX.sc=mkTex(GW,GH,GLX.hdr);
  if(GLX.hdr&&gl.checkFramebufferStatus(gl.FRAMEBUFFER)!==gl.FRAMEBUFFER_COMPLETE){deleteSimTarget(GLX.sc);GLX.hdr=false;GLX.sc=mkTex(GW,GH,false);if(window.GERR)GERR.push('HDR-буфер не поддерживается, использую 8 бит');}
  let w=GW,h=GH;GLX.bl=[];for(let i=0;GFX.bloom&&i<3;i++){w=Math.max(2,w>>1);h=Math.max(2,h>>1);GLX.bl.push(mkTex(w,h,GLX.hdr));}
}

// ---- матрицы и камера ----
function mPersp(f,a,n,fa){const t=1/Math.tan(f/2),m=new Float32Array(16);m[0]=t/a;m[5]=t;m[10]=(fa+n)/(n-fa);m[11]=-1;m[14]=2*fa*n/(n-fa);return m;}
function mMul(a,b){const o=new Float32Array(16);for(let c=0;c<4;c++)for(let r=0;r<4;r++){let s=0;for(let k=0;k<4;k++)s+=a[k*4+r]*b[c*4+k];o[c*4+r]=s;}return o;}

function camBasis(){
  const e=camEye(),l=Math.hypot(...e),f=[-e[0]/l,-e[1]/l,-e[2]/l];
  let r=[-f[2],0,f[0]];const rl=Math.hypot(r[0],r[2])||1;r=[r[0]/rl,0,r[2]/rl];
  const u=[r[1]*f[2]-r[2]*f[1],r[2]*f[0]-r[0]*f[2],r[0]*f[1]-r[1]*f[0]];
  return {e,f,r,u};
}
function mView(){
  const B=camBasis(),e=B.e,f=B.f,r=B.r,u=B.u;
  const m=new Float32Array(16);
  m[0]=r[0];m[4]=r[1];m[8]=r[2];m[1]=u[0];m[5]=u[1];m[9]=u[2];m[2]=-f[0];m[6]=-f[1];m[10]=-f[2];m[15]=1;
  m[12]=-(r[0]*e[0]+r[1]*e[1]+r[2]*e[2]);m[13]=-(u[0]*e[0]+u[1]*e[1]+u[2]*e[2]);m[14]=(f[0]*e[0]+f[1]*e[1]+f[2]*e[2]);
  return m;
}
// Keep the camera outside the scene and use a narrower field of view for close-ups.
const SIM_FOV=.8,SIM_MIN_FOV=.46;
function zoomSimulation(factor){
  if(!Number.isFinite(factor)||factor<=0)return;
  // Once the minimum distance is reached, zoom optically in both directions.
  const optical=Math.tan(SIM_FOV/2)/Math.tan(CAM.fov/2);
  const viewDistance=CAM.dist/optical*factor;
  const near=CAM.minD;
  const maxOptical=Math.tan(SIM_FOV/2)/Math.tan(SIM_MIN_FOV/2);
  CAM.dist=Math.max(near,Math.min(CAM.maxD,viewDistance));
  CAM.fov=2*Math.atan(Math.tan(SIM_FOV/2)/Math.min(maxOptical,Math.max(1,near/viewDistance)));
  CAM.auto=false;
}
{
 const pointers=new Map();let pinching=false;
 simcv.addEventListener('pointerdown',e=>{
   if(!pointers.size)pinching=false;
   simcv.setPointerCapture(e.pointerId);pointers.set(e.pointerId,[e.clientX,e.clientY]);
   if(pointers.size===2)pinching=true;
   CAM.auto=false;
 });
 simcv.addEventListener('pointermove',e=>{
   const previous=pointers.get(e.pointerId);if(!previous)return;
   pointers.set(e.pointerId,[e.clientX,e.clientY]);
   if(pointers.size===1&&!pinching){
     CAM.yaw-=(e.clientX-previous[0])*.006;
     CAM.pitch=Math.max(-1.52,Math.min(1.52,CAM.pitch+(e.clientY-previous[1])*.006));
   }else if(pointers.size===2){
     const [,other]=[...pointers.entries()].find(([id])=>id!==e.pointerId);
     const before=Math.hypot(previous[0]-other[0],previous[1]-other[1]);
     const after=Math.hypot(e.clientX-other[0],e.clientY-other[1]);
     if(before>5&&after>5)zoomSimulation(before/after);
   }
 });
 const release=e=>pointers.delete(e.pointerId);
 for(const event of ['pointerup','pointercancel','lostpointercapture'])simcv.addEventListener(event,release);
 simcv.addEventListener('wheel',e=>{e.preventDefault();zoomSimulation(Math.exp(e.deltaY*.0012));},{passive:false});
}

// ---- отрисовка ----
const PD=new Float32Array(8*90000);
// подпись: обновляется не чаще 4 раз в секунду и только при изменении текста (иначе вёрстка дёргается)
function setCap(h){const t=performance.now();if(h===SIMV._ch||t-(SIMV._ct||0)<250)return;SIMV._ch=h;SIMV._ct=t;
  const i=h.indexOf('</b>');simCap.innerHTML=i>0?h.slice(0,i+4)+'<span class="cd">'+h.slice(i+4)+'</span>':h;}
simCap.addEventListener('click',()=>simCap.classList.toggle('open'));
function putP(i,x,y,z,r,g,b,a,s){const o=i*8;PD[o]=x;PD[o+1]=y;PD[o+2]=z;PD[o+3]=r;PD[o+4]=g;PD[o+5]=b;PD[o+6]=a;PD[o+7]=s;}
function sceneBegin(){gl.bindFramebuffer(gl.FRAMEBUFFER,GLX.sc.f);gl.viewport(0,0,GW,GH);gl.clearColor(0,0,0,1);gl.clear(gl.COLOR_BUFFER_BIT);}
function ptSetup(){
  gl.useProgram(GLX.pt.p);
  const VP=mMul(mPersp(CAM.fov,GW/GH,Math.max(.01,CAM.dist*.002),CAM.maxD*6),mView());
  gl.uniformMatrix4fv(GLX.pt.u.uVP,false,VP);gl.uniform1f(GLX.pt.u.uSc,GH/(2*Math.tan(CAM.fov/2)));
}
function drawPts(n){
  ptSetup();gl.bindVertexArray(GLX.vao);
  gl.bindBuffer(gl.ARRAY_BUFFER,GLX.buf);gl.bufferSubData(gl.ARRAY_BUFFER,0,PD,0,n*8);
  gl.enable(gl.BLEND);gl.blendFunc(gl.ONE,gl.ONE);gl.drawArrays(gl.POINTS,0,n);gl.disable(gl.BLEND);
}
function sceneEnd(k,ex){
  gl.disable(gl.BLEND);gl.useProgram(GLX.dn.p);gl.bindVertexArray(GLX.empty);
  let src=GLX.sc;
  for(const L of GLX.bl){
    gl.bindFramebuffer(gl.FRAMEBUFFER,L.f);gl.viewport(0,0,L.w,L.h);
    gl.activeTexture(gl.TEXTURE0);gl.bindTexture(gl.TEXTURE_2D,src.t);gl.uniform1i(GLX.dn.u.uT,0);gl.uniform2f(GLX.dn.u.uTx,1/src.w,1/src.h);
    // координаты фрагмента относятся к L, а выборка идёт по нормированным uv
    gl.uniform2f(GLX.dn.u.uTx,1/L.w,1/L.h);
    gl.drawArrays(GL_TRI,0,3);src=L;
  }
  gl.bindFramebuffer(gl.FRAMEBUFFER,null);gl.viewport(0,0,GW,GH);gl.useProgram(GLX.cp.p);
  const T=[GLX.sc,...Array.from({length:3},(_,i)=>GLX.bl[i]||GLX.sc)],nm=['uS','uB1','uB2','uB3'];
  T.forEach((t,i)=>{gl.activeTexture(gl.TEXTURE0+i);gl.bindTexture(gl.TEXTURE_2D,t.t);gl.uniform1i(GLX.cp.u[nm[i]],i);});
  gl.uniform2f(GLX.cp.u.uRes,GW,GH);gl.uniform1f(GLX.cp.u.uK,GFX.bloom?k:0);gl.uniform1f(GLX.cp.u.uHd,GFX.hdrReal?1:0);gl.uniform1f(GLX.cp.u.uE,ex);
  gl.drawArrays(GL_TRI,0,3);
}
const GL_TRI=4;
