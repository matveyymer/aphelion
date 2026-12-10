// Body-centred perspective camera. Does not write to the map camera or simulation clock.
function canOrbit3D(b){
  return !!(b&&!b.isCraft&&!b.ns&&Number.isFinite(b.rkm)&&b.rkm>0
    &&['planet','moon','dwarf','exo','star'].includes(b.cat));
}
const orbit3dDot=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
const orbit3dCross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
const orbit3dNorm=(a,f=[0,0,1])=>{const n=Math.hypot(...a);return n>1e-16?a.map(v=>v/n):f;};
const orbit3dWrap=a=>Math.atan2(Math.sin(a),Math.cos(a));
function orbit3dBasis(yaw,pitch){
  const c=Math.cos(pitch),s=Math.sin(pitch),a=Math.cos(yaw),b=Math.sin(yaw);
  const view=[c*a,c*b,s],right=[-b,a,0];
  return {view,right,up:orbit3dCross(view,right)};
}
function orbit3dNearHit(x,y,d){
  // Ray from (0,0,d) in camera coordinates; x,y are slopes relative to the focal length.
  const r=1/Math.hypot(x,y,1),z=-r,proj=d*z,det=proj*proj+1-d*d;
  if(det<0)return null;
  const k=(-proj-Math.sqrt(det))*r;
  return [k*x,k*y,d-k];
}
let orbit3dDialog=null;
function openOrbit3D(body){
  if(!canOrbit3D(body))return false;
  if(orbit3dDialog){orbit3dDialog.close();return false;}
  const L=(ru,en)=>document.documentElement.lang==='en'?en:ru;
  const host=hostStar(body)||byId.sun;
  const own=body.id in POLE||['sun','venus','moon','ceres'].includes(body.id);
  const modeled=!!AXN[body.id];
  const pole=orbit3dNorm(AXN[body.id]||[0,0,1]);
  const e1=orbit3dNorm(orbit3dCross(pole,Math.abs(pole[2])>.9998?[0,1,0]:[0,0,1]),[1,0,0]);
  const e2=orbit3dCross(pole,e1);
  const star=body.cat==='star',hasFile=TEXFILES.includes(body.id);
  function light(){
    if(star)return [0,0,1];
    const a=host?.P3||host?.p3,b=body.P3||body.p3;
    return a?.length===3&&b?.length===3?orbit3dNorm(a.map((v,i)=>v-b[i])):[1,0,0];
  }

  const dl=document.createElement('dialog');
  dl.className='aphelion-orbit3d';dl.setAttribute('aria-labelledby','orbit3d-title');
  const style=document.createElement('style');
  style.textContent=`
.aphelion-orbit3d{position:fixed;inset:0;margin:auto;box-sizing:border-box;border:1px solid #3e557188;border-radius:18px;width:min(100%,1060px);height:min(100dvh,870px);max-width:100vw;max-height:100dvh;background:#090e18;color:#eef4ff;padding:0;overflow:hidden;color-scheme:dark;box-shadow:0 18px 75px #0009}
.aphelion-orbit3d[open]{display:grid;grid-template-rows:auto minmax(0,1fr) auto}
.aphelion-orbit3d::backdrop{background:#02050ae6}
.aphelion-orbit3d :is(header,footer){background:#0d1625;padding:12px 15px;display:flex;gap:8px;align-items:center;flex-wrap:wrap}
.aphelion-orbit3d header{justify-content:space-between;padding-top:max(12px,env(safe-area-inset-top))}
.aphelion-orbit3d footer{padding-bottom:max(12px,env(safe-area-inset-bottom))}
.aphelion-orbit3d h2{font-size:clamp(16px,3.6vw,22px);line-height:1.15;margin:0 0 2px}
.aphelion-orbit3d p{margin:0;color:#aabbd1;font-size:12px;line-height:1.35}
.aphelion-orbit3d button{background:#172845;color:#eef4ff;border:1px solid #3d5983;border-radius:10px;min-width:42px;min-height:42px;padding:5px 10px;cursor:pointer;touch-action:manipulation;font:inherit;font-size:13px}
.aphelion-orbit3d button:focus-visible,.aphelion-orbit3d-stage:focus-visible{outline:2px solid #91d6ff;outline-offset:-2px}
.aphelion-orbit3d-stage{position:relative;overflow:hidden;background:radial-gradient(ellipse at 50% 40%,#111f37,#050910 65%,#04070d);min-height:0;touch-action:none;cursor:grab}
.aphelion-orbit3d-stage:active{cursor:grabbing}
.aphelion-orbit3d-stage canvas{width:100%;height:100%;display:block}
.aphelion-orbit3d-mark{position:absolute;pointer-events:none;transform:translate(-50%,-50%);border:1px solid #8bccff;border-radius:50%;width:23px;height:23px;display:grid;place-items:center;background:#031017e6;color:#b8e6ff;font:600 12px system-ui}
.aphelion-orbit3d-mark[hidden]{display:none}
.aphelion-orbit3d-help{flex:1 0 min(100%,260px)}
@media(max-width:650px){.aphelion-orbit3d{border-radius:0;border:0}.aphelion-orbit3d :is(header,footer){padding-left:max(8px,env(safe-area-inset-left));padding-right:max(8px,env(safe-area-inset-right))}}
`;
  const header=document.createElement('header'),titleBlock=document.createElement('div');
  const title=document.createElement('h2');title.id='orbit3d-title';title.textContent=L('3D-облёт · ','3D orbit · ')+TR(body.name);
  const source=document.createElement('p');
  source.textContent=(star?L('Собственное свечение','Self-luminous surface'):
    L('Источник света: ','Light source: ')+TR(host?.name||L('Солнце','Sun')))+' · '+
    (own?L('ось из модели Aphelion','axis from Aphelion model'):modeled?L('приближённая ось родительского тела','approximate parent-body axis'):L('ось неизвестна','axis unavailable'));
  titleBlock.append(title,source);
  function button(text,label,act){
    const x=document.createElement('button');x.type='button';x.textContent=text;
    if(label)x.setAttribute('aria-label',label);x.onclick=act;return x;
  }
  const closeBtn=button(L('К карте','Back'),L('Вернуться к карте','Return to map'),close);
  closeBtn.id='orbit3d-close';
  header.append(titleBlock,closeBtn);
  const stage=document.createElement('div');stage.className='aphelion-orbit3d-stage';
  stage.id='orbit3d-stage';stage.tabIndex=0;stage.setAttribute('aria-label',L('Область 3D-камеры','3D camera viewport'));
  let canvas=document.createElement('canvas');canvas.setAttribute('aria-hidden','true');stage.append(canvas);
  const north=document.createElement('span'),south=document.createElement('span');
  for(const [p,t] of [[north,L('С','N')],[south,L('Ю','S')]]){
    p.className='aphelion-orbit3d-mark';p.textContent=t;p.hidden=true;p.setAttribute('aria-hidden','true');stage.append(p);
  }
  const footer=document.createElement('footer'),notes=document.createElement('p');notes.className='aphelion-orbit3d-help';
  const hint=L('Потяните для облёта · щипок или +/− для зума. Сферическая модель, без рельефа и колец.',
    'Drag to orbit · pinch or +/− to zoom. Spherical model, no terrain or rings.');
  let fallback=false,photo=false;
  notes.textContent=hint;
  footer.append(button('−',L('Отдалить','Zoom out'),()=>zoom(1.18)),button('+',L('Приблизить','Zoom in'),()=>zoom(1/1.18)),
    button(L('Сброс','Reset'),null,reset));
  if(modeled)footer.append(button(L('Север','North'),L('Вид над северным полюсом','View above north pole'),()=>overPole(1)),
    button(L('Юг','South'),L('Вид над южным полюсом','View above south pole'),()=>overPole(-1)));
  footer.append(notes);
  dl.append(style,header,stage,footer);
  const restore=document.activeElement;
  document.body.append(dl);
  orbit3dDialog=dl;
  let closed=false,raf=0,busy=false,changed=true,lastDraw=-Infinity;
  let yaw=0,pitch=0,distance=3.55;
  const pointers=new Map();
  let renderer=orbit3dGPU(canvas);
  if(!renderer){fallback=true;canvas.remove();canvas=document.createElement('canvas');canvas.setAttribute('aria-hidden','true');stage.prepend(canvas);renderer=orbit3dCPU(canvas);}
  if(!renderer){notes.textContent=L('Не удалось запустить рендерер.','The renderer could not start.');}
  function updateNote(){
    notes.textContent=(fallback?L('Лёгкий режим · ','Lightweight mode · '):'')+
      (photo?L('Карта поверхности из приложения. ','Uses the app’s surface map. '):L('Условная поверхность. ','Illustrative surface. '))+hint;
  }
  function dirty(){changed=true;}
  function zoom(f){distance=Math.min(19,Math.max(1.28,distance*f));dirty();}
  function turn(dx,dy){yaw=orbit3dWrap(yaw-dx*.010);pitch=orbit3dWrap(pitch+dy*.010);dirty();}
  function reset(){const q=light();yaw=(star?0:Math.atan2(q[1],q[0]))+.73;pitch=.29;distance=3.55;dirty();}
  function overPole(sign){
    yaw=Math.atan2(pole[1]*sign,pole[0]*sign);pitch=Math.asin(Math.max(-1,Math.min(1,pole[2]*sign)));dirty();
  }
  function orbitPoint(p,b,w,h,f){
    const depth=orbit3dDot(p,b.view),persp=distance-depth;
    return {x:w/2+f*orbit3dDot(p,b.right)/persp,y:h/2-f*orbit3dDot(p,b.up)/persp,visible:distance*depth>1.01};
  }
  function paint(now){
    if(closed)return;
    raf=requestAnimationFrame(paint);
    if(!renderer||now-lastDraw<24||!changed&&now-lastDraw<550)return;
    changed=false;lastDraw=now;
    const w=stage.clientWidth,h=stage.clientHeight;if(w<2||h<2){changed=true;return;}
    const scl=Math.min(window.devicePixelRatio||1,fallback?1:1.7,(fallback?365:1120)/Math.max(w,h));
    const sw=Math.max(2,Math.round(w*scl)),sh=Math.max(2,Math.round(h*scl)),f=Math.min(w,h)*.94;
    if(canvas.width!==sw||canvas.height!==sh){canvas.width=sw;canvas.height=sh;}
    const b=orbit3dBasis(yaw,pitch);
    renderer.draw({sw,sh,f:f*scl,dist:distance,b,pole,e1,e2,light:light(),spin:spinOf(body),
      star,color:body.gp?.c2||[.58,.67,.8],base:body.gp?.c1||[.21,.29,.42],
      atm:atmOf(body,body.gp)});
    for(const [mark,axis] of [[north,pole],[south,pole.map(x=>-x)]]){
      const p=orbitPoint(axis,b,w,h,f);
      mark.hidden=!modeled||!p.visible||p.x<14||p.y<14||p.x>w-14||p.y>h-14;
      if(!mark.hidden){mark.style.left=p.x+'px';mark.style.top=p.y+'px';}
    }
  }
  function eventKey(ev){
    if(closed)return;
    if(ev.key==='Escape'){ev.preventDefault();ev.stopImmediatePropagation();close();return;}
    if(ev.altKey||ev.metaKey||ev.ctrlKey)return;
    const actions={ArrowLeft:()=>turn(-18,0),ArrowRight:()=>turn(18,0),ArrowUp:()=>turn(0,-18),ArrowDown:()=>turn(0,18),
      '+':()=>zoom(1/1.18),'=':()=>zoom(1/1.18),'-':()=>zoom(1.18),'0':reset};
    if(actions[ev.key]){ev.preventDefault();ev.stopImmediatePropagation();actions[ev.key]();}
    else if(ev.key!=='Tab')ev.stopImmediatePropagation(); // no map fly shortcuts while orbiting
  }
  function pointerDown(ev){
    if(ev.pointerType==='mouse'&&ev.button!==0)return;
    ev.preventDefault();stage.focus({preventScroll:true});
    try{stage.setPointerCapture(ev.pointerId);}catch(_){}
    pointers.set(ev.pointerId,[ev.clientX,ev.clientY]);
  }
  function pointerMove(ev){
    const prev=pointers.get(ev.pointerId);if(!prev)return;
    const q=[ev.clientX,ev.clientY];pointers.set(ev.pointerId,q);
    if(pointers.size===1){turn(q[0]-prev[0],q[1]-prev[1]);return;}
    const other=[...pointers].find(([id])=>id!==ev.pointerId)?.[1];if(!other)return;
    const a=Math.hypot(prev[0]-other[0],prev[1]-other[1]),b=Math.hypot(q[0]-other[0],q[1]-other[1]);
    if(a>8&&b>8)zoom(a/b);
  }
  const pointerEnd=ev=>pointers.delete(ev.pointerId);
  stage.addEventListener('pointerdown',pointerDown);stage.addEventListener('pointermove',pointerMove);
  for(const ev of ['pointerup','pointercancel','lostpointercapture'])stage.addEventListener(ev,pointerEnd);
  stage.addEventListener('wheel',ev=>{ev.preventDefault();zoom(Math.exp(Math.max(-.28,Math.min(.28,ev.deltaY*.0018))));},{passive:false});
  window.addEventListener('keydown',eventKey,true);
  window.addEventListener('resize',dirty);
  dl.addEventListener('cancel',ev=>{ev.preventDefault();close();});
  dl.addEventListener('close',close);
  canvas.addEventListener('webglcontextlost',ev=>{ev.preventDefault();close();},{once:true});
  try{dl.showModal();}catch(_){dl.setAttribute('open','');}
  closeBtn.focus({preventScroll:true});reset();updateNote();raf=requestAnimationFrame(paint);
  if(hasFile&&renderer){
    busy=true;
    // mediaImage validates and loads bundled/cached assets only; no new external downloads.
    mediaImage('tex/'+body.id+'.jpg').then(im=>{
      if(closed||!busy)return;
      photo=renderer.texture(im);updateNote();dirty();
    }).catch(()=>{});
  }
  function close(){
    if(closed)return;closed=true;busy=false;cancelAnimationFrame(raf);
    window.removeEventListener('keydown',eventKey,true);window.removeEventListener('resize',dirty);
    if(dl.open&&typeof dl.close==='function')dl.close();dl.remove();
    renderer?.dispose();orbit3dDialog=null;
    if(restore?.isConnected&&restore.getClientRects().length)restore.focus({preventScroll:true});
    else if(typeof infobtn!=='undefined'&&!infobtn.hidden)infobtn.focus({preventScroll:true});
  }
  return true;
}

function orbit3dGPU(canvas){
  let gl,program,buffer,tex;
  try{
    gl=canvas.getContext('webgl2',{alpha:true,antialias:false,premultipliedAlpha:false});
    if(!gl)return null;
    const compile=(kind,code)=>{
      const shader=gl.createShader(kind);gl.shaderSource(shader,code);gl.compileShader(shader);
      if(!gl.getShaderParameter(shader,gl.COMPILE_STATUS)){gl.deleteShader(shader);throw Error('orbit shader');}
      return shader;
    };
    const v=compile(gl.VERTEX_SHADER,`#version 300 es
    in vec2 px; void main(){gl_Position=vec4(px,0.,1.);}`);
    const f=compile(gl.FRAGMENT_SHADER,`#version 300 es
    precision highp float;
    out vec4 color;
    uniform vec2 uSize;
    uniform float uF,uD,uSpin;
    uniform vec3 uRight,uUp,uView,uPole,uE1,uE2,uLight,uC,uDark;
    uniform vec4 uAtmos;
    uniform int uStar,uPhoto;
    uniform sampler2D uMap;
    const float PI=3.14159265;
    void main(){
      vec2 p=(gl_FragCoord.xy-uSize*.5)/uF;
      vec3 ray=normalize(vec3(p,-1.));
      float a=ray.z*uD,det=a*a+1.-uD*uD;
      if(det<=0.){
        float impact=uD*length(ray.xy);
        float t=1.-smoothstep(1.,1.+max(.001,uAtmos.a),impact);
        float side=clamp(.4+dot(normalize(ray.x*uRight+ray.y*uUp+vec3(.0001)),uLight),.07,1.);
        color=vec4(uAtmos.rgb*t*side,t*.5);return;
      }
      float k=-a-sqrt(det);
      vec3 near=vec3(0.,0.,uD)+ray*k;
      vec3 n=normalize(uRight*near.x+uUp*near.y+uView*near.z);
      float lat=clamp(dot(n,uPole),-1.,1.);
      float lon=atan(dot(n,uE2),dot(n,uE1))-uSpin;
      float latA=asin(lat),br=.46+.2*sin(latA*23.+1.4*sin(lon*5.))+.16*sin(lon*9.+latA*12.)+.08*cos(lon*23.-latA*9.);
      vec2 uv=vec2(fract(lon/(PI*2.)+.5),.5-latA/PI);
      vec3 base=uPhoto==1?texture(uMap,uv).rgb:mix(uDark,uC,clamp(br,0.,1.));
      float shade=.024+.975*pow(max(0.,dot(n,uLight)),.67);
      if(uStar==1){shade=.56+.44*pow(max(0.,dot(n,-(ray.x*uRight+ray.y*uUp+ray.z*uView))),.53);base=mix(base,vec3(1.,.91,.78),.36);}
      vec3 lit=base*shade;
      float x=clamp(det/max(fwidth(det),.00001),0.,1.);
      color=vec4(clamp(lit,0.,1.),x);
    }`);
    program=gl.createProgram();gl.attachShader(program,v);gl.attachShader(program,f);gl.linkProgram(program);gl.deleteShader(v);gl.deleteShader(f);
    if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw Error('orbit link');
    buffer=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,buffer);
    gl.bufferData(gl.ARRAY_BUFFER,new Float32Array([-1,-1,1,-1,-1,1,1,1]),gl.STATIC_DRAW);
    const px=gl.getAttribLocation(program,'px');
    gl.enableVertexAttribArray(px);gl.vertexAttribPointer(px,2,gl.FLOAT,false,0,0);
    const U={};for(const key of ['uSize','uF','uD','uSpin','uRight','uUp','uView','uPole','uE1','uE2','uLight','uC','uDark','uAtmos','uStar','uPhoto','uMap'])U[key]=gl.getUniformLocation(program,key);
    tex=gl.createTexture();gl.bindTexture(gl.TEXTURE_2D,tex);
    gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,1,1,0,gl.RGBA,gl.UNSIGNED_BYTE,new Uint8Array([120,140,162,255]));
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.REPEAT);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE);
    let photo=false;
    return {
      texture(im){try{
        gl.bindTexture(gl.TEXTURE_2D,tex);gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,false);
        gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,im);
        photo=gl.getError()===gl.NO_ERROR;return photo;
      }catch(_){photo=false;return false;}},
      draw(o){
        gl.viewport(0,0,o.sw,o.sh);gl.useProgram(program);
        gl.activeTexture(gl.TEXTURE0);gl.bindTexture(gl.TEXTURE_2D,tex);
        gl.uniform1i(U.uMap,0);gl.uniform1i(U.uPhoto,photo?1:0);gl.uniform1i(U.uStar,o.star?1:0);
        gl.uniform2f(U.uSize,o.sw,o.sh);gl.uniform1f(U.uF,o.f);gl.uniform1f(U.uD,o.dist);gl.uniform1f(U.uSpin,o.spin);
        gl.uniform3fv(U.uRight,o.b.right);gl.uniform3fv(U.uUp,o.b.up);gl.uniform3fv(U.uView,o.b.view);
        gl.uniform3fv(U.uPole,o.pole);gl.uniform3fv(U.uE1,o.e1);gl.uniform3fv(U.uE2,o.e2);gl.uniform3fv(U.uLight,o.light);
        gl.uniform3fv(U.uC,o.color);gl.uniform3fv(U.uDark,o.base);gl.uniform4fv(U.uAtmos,o.atm);
        gl.drawArrays(gl.TRIANGLE_STRIP,0,4);
      },
      dispose(){gl.deleteTexture(tex);gl.deleteBuffer(buffer);gl.deleteProgram(program);gl.getExtension('WEBGL_lose_context')?.loseContext();}
    };
  }catch(_){
    if(gl){if(tex)gl.deleteTexture(tex);if(buffer)gl.deleteBuffer(buffer);if(program)gl.deleteProgram(program);}
    return null;
  }
}
function orbit3dCPU(canvas){
  const c=canvas.getContext('2d');if(!c)return null;
  let atlas=null,buf=null;
  const clamp=(x,a,b)=>Math.min(b,Math.max(a,x));
  return{
    texture(im){try{
      const tile=document.createElement('canvas');tile.width=512;tile.height=256;
      const a=tile.getContext('2d',{willReadFrequently:true});a.drawImage(im,0,0,512,256);
      atlas=a.getImageData(0,0,512,256).data;return true;
    }catch(_){return false;}},
    draw(o){
      if(!buf||buf.width!==o.sw||buf.height!==o.sh)buf=c.createImageData(o.sw,o.sh);
      const dst=buf.data;dst.fill(0);
      const nx=o.sw/2,ny=o.sh/2,r=o.f/Math.sqrt(o.dist*o.dist-1)+1;
      const x0=Math.max(0,Math.floor(nx-r)),x1=Math.min(o.sw,Math.ceil(nx+r)),y0=Math.max(0,Math.floor(ny-r)),y1=Math.min(o.sh,Math.ceil(ny+r));
      const B=o.b;
      // Work in camera coordinates and rotate the few fixed vectors rather than every ray.
      const project=a=>[orbit3dDot(a,B.right),orbit3dDot(a,B.up),orbit3dDot(a,B.view)];
      const N=project(o.pole),E=project(o.e1),F=project(o.e2),L=project(o.light);
      for(let y=y0;y<y1;y++)for(let x=x0;x<x1;x++){
        const p=orbit3dNearHit((x+.5-nx)/o.f,(ny-y-.5)/o.f,o.dist);
        if(!p)continue;
        const lat=clamp(orbit3dDot(p,N),-1,1),lng=Math.atan2(orbit3dDot(p,F),orbit3dDot(p,E))-o.spin;
        const ul=lng/(Math.PI*2)+.5,u=ul-Math.floor(ul),v=.5-Math.asin(lat)/Math.PI,ix=(y*o.sw+x)*4;
        const near=o.star?(.55+.45*Math.sqrt(Math.max(0,p[2]))):.024+.975*Math.pow(Math.max(0,orbit3dDot(p,L)),.67);
        if(atlas){
          const i=(clamp(Math.floor(v*256),0,255)*512+Math.floor(u*512))*4;
          for(let k=0;k<3;k++)dst[ix+k]=atlas[i+k]*near;
        }else{
          const d=clamp(.46+.20*Math.sin(Math.asin(lat)*23+1.4*Math.sin(lng*5))+.15*Math.sin(lng*9+lat*12),0,1);
          for(let k=0;k<3;k++)dst[ix+k]=(o.base[k]*(1-d)+o.color[k]*d)*near*255;
        }
        dst[ix+3]=255;
      }
      c.putImageData(buf,0,0);
    },
    dispose(){atlas=null;buf=null;}
  };
}
