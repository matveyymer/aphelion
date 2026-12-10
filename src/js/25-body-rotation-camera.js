// Угол поворота тела: оборот за настоящий период вращения в симулируемом времени; у спутников всегда одна сторона к планете
function spinOf(b){
  if(b.rot){const T=2*Math.PI;return ((((T*(tsim-DT_TDB)/b.rot)%T)+T)%T)+(b.ph||0);}
  if(b.mode==='moon'&&b.th!==undefined&&!CHAOTIC_SPIN.has(b.id))return b.th+(b.ph||0);
  return b.ph||0;
}
const TEXFILES=['t1b','t1c','t1d','t1e','t1f','t1g','t1h',"ariel", "callisto", "charon", "dione", "enceladus", "europa", "ganymede", "iapetus", "io", "miranda", "oberon", "pluto", "proximab", "rhea", "tethys", "titan", "titania", "triton", "umbriel"].concat(['earth','clouds','earthnight','moon','mars','mercury','neptune','sun','uranus','venus','jupiter','saturn','ceres','haumea','makemake','eris']),TEXS={};
// The local maps are the offline tier. Large or higher-resolution maps load on demand.
const TEXH={},TEXHS={},TEXHL=[],TEXSIZE={};
const HIG={mercury:8192,venus:8192,earth:8192,moon:8192,mars:8192,jupiter:4096,saturn:4096,sun:4096};
function texHiOn(){
  if(GFX.tex===1||(typeof simRun!=='undefined'&&simRun)||!GL||GL.isContextLost())return false;
  return GFX.tex>=2||(matchMedia('(pointer:fine)').matches&&innerWidth>=900&&GL.getParameter(GL.MAX_TEXTURE_SIZE)>=8192);
}
// Нижняя оценка памяти устройства, ГБ: браузер сообщает её грубо (Chrome — до 8) или не сообщает вовсе (Safari: берём по экрану iPhone/iPad)
function memLow(){
  if(navigator.deviceMemory)return navigator.deviceMemory;
  const ua=navigator.userAgent;if(!(/iPhone|iPad|iPod/.test(ua)||(/Macintosh/.test(ua)&&navigator.maxTouchPoints>1)))return 0;
  const a=Math.min(screen.width,screen.height),b=Math.max(screen.width,screen.height);
  if(a>=700)return b>=1180?8:3;
  return b<=667?2:b<=736?2:b<=812?3:b<=844?4:b<=852?6:b<=874?8:b<=896?3:b<=926?4:b<=932?6:8;
}
function texWidth(id,radius){
  const limit=GL.getParameter(GL.MAX_TEXTURE_SIZE),memory=navigator.deviceMemory||0,src=HIG[id];
  const desktop=matchMedia('(pointer:fine)').matches,mode=GFX.tex===2?3:GFX.tex;
  if(mode===4)return Math.min(src,limit,4096);                 // «Быстро»: не выше 4K везде
  if(mode===0&&!desktop)return 0;                              // «Авто» на телефоне: карты из комплекта
  if(id==="earth"&&mode===3&&desktop&&memory>=8&&limit>=16384&&radius>=900&&typeof createImageBitmap==="function")return 16384;
  const strong=desktop?memory>=8:(mode===3&&limit>=8192&&memLow()>=6); // «Красиво» на телефоне: 8K только при ≥ 6 ГБ
  return Math.min(src,limit,strong?8192:4096);
}
function texHiDrop(id){
  if(TEXH[id])GL.deleteTexture(TEXH[id]);
  delete TEXH[id];
  const i=TEXHL.indexOf(id);if(i>=0)TEXHL.splice(i,1);
  if(TEXHS[id]?.loaded)delete TEXHS[id];
}
function texApply(){
  for(const id of TEXHL.slice())texHiDrop(id);
  for(const id of Object.keys(TEXHS))delete TEXHS[id];
}
function texImage(url,remote=false){
  return new Promise((resolve,reject)=>{
    const im=new Image();
    if(remote)im.crossOrigin='anonymous';
    im.onload=()=>resolve(im);im.onerror=reject;im.src=url;
  });
}
async function texHiReq(id,radius,fallback=false){
  const width=fallback?8192:texWidth(id,radius);
  if(width<=(TEXSIZE[id]||0)||(!fallback&&TEXHS[id]?.width>=width)||Object.values(TEXHS).some(s=>s.loading))return;
  const request=TEXHS[id]={width:fallback?16384:width,loading:true,loaded:false},generation=GLGEN;
  const current=()=>generation===GLGEN&&request===TEXHS[id]&&texHiOn();
  let bitmap,tx;
  try{
    const local='tex/hi/'+id+(width===16384?'-16k':'')+'.jpg';
    let im=await mediaImage(local);
    if(!current())return;
    if(im.naturalWidth>width){
      const height=Math.round(im.naturalHeight*width/im.naturalWidth);
      if(typeof createImageBitmap==="function"){
        im=bitmap=await createImageBitmap(im,{resizeWidth:width,resizeHeight:height,resizeQuality:"high"});
      }else{
        const cv=document.createElement("canvas");cv.width=width;cv.height=height;
        cv.getContext("2d").drawImage(im,0,0,width,height);im=cv;
      }
    }
    if(!current()||im.width<=(TEXSIZE[id]||0))return;
    // Keep one high-resolution map in GPU memory, while the offline maps remain available.
    for(const other of TEXHL.slice())texHiDrop(other);
    TEXHS[id]=request;
    tx=GL.createTexture();GL.activeTexture(GL.TEXTURE1);GL.bindTexture(GL.TEXTURE_2D,tx);
    GL.pixelStorei(GL.UNPACK_FLIP_Y_WEBGL,false);
    GL.texImage2D(GL.TEXTURE_2D,0,GL.RGB8,GL.RGB,GL.UNSIGNED_BYTE,im);
    const mip=im.width<=8192;
    if(mip)GL.generateMipmap(GL.TEXTURE_2D);
    else GL.texParameteri(GL.TEXTURE_2D,GL.TEXTURE_MAX_LEVEL,0);
    GL.texParameteri(GL.TEXTURE_2D,GL.TEXTURE_MIN_FILTER,mip?GL.LINEAR_MIPMAP_LINEAR:GL.LINEAR);
    GL.texParameteri(GL.TEXTURE_2D,GL.TEXTURE_MAG_FILTER,GL.LINEAR);
    GL.texParameteri(GL.TEXTURE_2D,GL.TEXTURE_WRAP_S,GL.REPEAT);
    GL.texParameteri(GL.TEXTURE_2D,GL.TEXTURE_WRAP_T,GL.CLAMP_TO_EDGE);
    if(GL.getError()!==GL.NO_ERROR)throw new Error("High-resolution texture upload failed");
    TEXH[id]=tx;TEXHL.push(id);request.loaded=true;tx=null;
  }catch(e){
    if(tx&&generation===GLGEN)GL.deleteTexture(tx);
    if(width===16384&&current()&&!TEXH[id])queueMicrotask(()=>{
      if(current())texHiReq(id,radius,true);
    });
  }finally{
    if(bitmap)bitmap.close();
    if(generation===GLGEN&&!GL.isContextLost())GL.activeTexture(GL.TEXTURE0);
    request.loading=false;
  }
}
const NASA_MAPS=['t1b','t1c','t1d','t1e','t1f','t1g','t1h',"ariel", "callisto", "ceres", "charon", "dione", "enceladus", "europa", "ganymede", "iapetus", "io", "miranda", "oberon", "pluto", "proximab", "rhea", "tethys", "titan", "titania", "triton", "umbriel"];
const TEXMAP={...Object.fromEntries(NASA_MAPS.map(id=>[id,2])),sun:4,earth:1,moon:2,mars:2,mercury:2,venus:3,uranus:3,neptune:3,jupiter:3,saturn:3,ceres:2,haumea:2,makemake:2,eris:2};
const TEXFICT={haumea:1,makemake:1,eris:1}; // условные художественные карты: реальных снимков поверхности нет
// Реальные оси вращения (J2000): направление полюса в эклиптических координатах переводится в систему шейдера
// (x вправо, y вверх = нормаль к орбитам, z к зрителю), поэтому наклон и сезоны у всех тел настоящие
const AXN={};
(()=>{
  const q=(a,d)=>{a*=D2R;d*=D2R;return eq2ecl([Math.cos(d)*Math.cos(a),Math.cos(d)*Math.sin(a),Math.sin(d)]);};
  for(const id in PB)AXN[id]=PB[id].n;
  AXN.sun=q(286.13,63.87);AXN.venus=q(272.76,67.16);AXN.ceres=q(291.42,66.76);AXN.moon=[0,.0269,.99964];
  for(const o of OBJS)if(o.mode==='moon'&&!AXN[o.id]&&o.parent&&PB[o.parent.id]&&!o.isCraft&&o.cat==='moon')AXN[o.id]=PB[o.parent.id].n;
})();
// Система камеры: x вправо, y вверх, z к зрителю. При TILT=0 камера смотрит на эклиптику сверху (север к зрителю),
// при TILT=90° — сбоку (север вверх). Вращение вокруг оси x: y'=y·cos+z·sin, z'=−y·sin+z·cos (то же, что tY и o.z).
function axisView(b,g){
  let N=AXN[b.id];
  if(!N){const f=(g&&g.axis)||[0,.955,.3];N=[f[0],-f[2],f[1]];} // запасной вариант записан в осях шейдера (сбоку) → в эклиптические
  const x=N[0],y=N[1]*TC+N[2]*TS,z=-N[1]*TS+N[2]*TC,l=Math.hypot(x,y,z)||1;
  return [x/l,y/l,z/l];
}

const SPECIAL={mars:1,iapetus:2,pluto:3,charon:4,europa:5,ceres:6,moon:7,triton:8,mercury:0,eris:9,ganymede:9};
// Атмосфера: [r,g,b, толщина в радиусах планеты]; цвет уже умножен на яркость
const ATM={venus:[1,.8,.5,.09,.95],earth:[.38,.65,1,.055,.85],mars:[.95,.62,.45,.026,.4],titan:[1,.62,.22,.07,.85],jupiter:[.9,.82,.7,.02,.3],saturn:[.95,.88,.65,.02,.32],uranus:[.55,.92,.98,.04,.65],neptune:[.4,.55,1,.04,.65],pluto:[.55,.65,1,.03,.35],triton:[.8,.8,.9,.015,.18]};
function atmOf(b,g){
  const a=ATM[b.id];if(a)return[a[0]*a[4],a[1]*a[4],a[2]*a[4],a[3]];
  const gl=g&&g.glow;if(gl&&gl[3]>0&&b.cat!=='star')return[gl[0]*Math.min(1,gl[3]*2.4),gl[1]*Math.min(1,gl[3]*2.4),gl[2]*Math.min(1,gl[3]*2.4),.03];
  return[0,0,0,0];
}
// Вытянутые тела: sqrt(большая/малая) полуось. Спутники повёрнуты длинной осью к планете, остальные — поперёк оси вращения
// Сплюснутость у полюсов (1 − b/a): быстро вращающиеся газовые гиганты
const FLAT={jupiter:.06487,saturn:.09796,uranus:.0229,neptune:.0171};
const ELL={haumea:1.38,phobos:1.14,deimos:1.12,amalthea:1.3,hyperion:1.24,janus:1.08,epimetheus:1.1,himalia:1.1,nix:1.2,hydra:1.2};
function glSpheres(list){
  GL.viewport(0,0,glc.width,glc.height);GL.clearColor(0,0,0,0);GL.clear(GL.COLOR_BUFFER_BIT);
  ptsDraw();
  if(!list.length)return;
  const t=performance.now()/1000;
  GL.uniform2f(GLU.uRes,W,H);GL.uniform1f(GLU.uTime,t);
  for(const s of list){
    const b=s.b,g=b.gp||GP.pluto;
    GL.uniform2f(GLU.uC,s.x,s.y);GL.uniform1f(GLU.uR,s.R);
    if(!b.textureSeed){
      let hash=2166136261;
      for(const char of b.id)hash=Math.imul(hash^char.charCodeAt(0),16777619);
      b.textureSeed=g.seed||[hash&255,(hash>>>8)&255,(hash>>>16)&255].map(x=>x/11);
    }
    GL.uniform3fv(GLU.uSeed,b.textureSeed);GL.uniform1i(GLU.uK,g.k);GL.uniform1i(GLU.uSp,SPECIAL[b.id]||b.spc||0);
    GL.uniform1i(GLU.uOct,Math.max(3,Math.min(ftEma>30?5:ftEma>22?6:8,Math.floor(Math.log2(Math.max(s.R,8))-.5))));
    GL.uniform3fv(GLU.uC1,g.c1);GL.uniform3fv(GLU.uC2,g.c2);GL.uniform3fv(GLU.uC3,g.c3||[0,0,0]);
    GL.uniform4fv(GLU.uP,g.P||[0,0,0,0]);GL.uniform4fv(GLU.uGlow,g.glow||[0,0,0,0]);
    {const at=atmOf(b,g);GL.uniform4f(GLU.uAtm,at[0],at[1],at[2],at[3]);}
    const ax=axisView(b,g);
    GL.uniform3f(GLU.uAxis,ax[0],ax[1],ax[2]);
    {const k=ELL[b.id];if(k&&s.R>4){let ang;if(b.mode==='moon'&&b.parent&&b.parent.pos&&!CHAOTIC_SPIN.has(b.id)&&b.id!=='haumea'){ang=Math.atan2(-(toY(b.parent.pos[1])-s.y),toX(b.parent.pos[0])-s.x);}else ang=Math.atan2(ax[1],ax[0])+Math.PI/2;
      GL.uniform3f(GLU.uEl,k,ang,0);b._ee=[s.R*k,s.R/k,ang];}else{b._ee=null;const fl=FLAT[b.id];
      if(fl){const q=1-fl,al=Math.hypot(ax[0],ax[1],ax[2])||1,az=ax[2]/al,m=Math.sqrt(q*q+(1-q*q)*az*az);GL.uniform3f(GLU.uEl,1,Math.atan2(ax[1],ax[0]),m);b._ee=[s.R*m,s.R,Math.atan2(ax[1],ax[0])];}
      else GL.uniform3f(GLU.uEl,1,0,0);}}
    GL.uniform1f(GLU.uSpin,spinOf(b));
    const zn=ZON[b.id]||[0,0];GL.uniform1i(GLU.uZm,zn[0]);GL.uniform1f(GLU.uZon,zn[1]);GL.uniform1f(GLU.uTs,tsim);
    const Lv=lightView(b);
    GL.uniform3f(GLU.uL,Lv[0],Lv[1],Lv[2]+.3); // реальное направление на Солнце + небольшая подсветка со стороны зрителя
    if(HIG[b.id]&&s.R>90&&!(mapModel?.body===b&&!mapModel.failed)&&texHiOn()&&(TEXHL.length===0||TEXHL[0]===b.id||b===follow))texHiReq(b.id,s.R);
    const tm=TEXMAP[b.id]||0,tk=TEXH[b.id]||TEXS[b.id==='moon'?'moon':b.id];
    if(tm&&tk&&(tm!==1||(TEXS.clouds&&TEXS.earthnight))){GL.activeTexture(GL.TEXTURE1);GL.bindTexture(GL.TEXTURE_2D,tk);
      if(tm===1){GL.activeTexture(GL.TEXTURE2);GL.bindTexture(GL.TEXTURE_2D,TEXH.clouds||TEXS.clouds);GL.activeTexture(GL.TEXTURE3);GL.bindTexture(GL.TEXTURE_2D,TEXH.earthnight||TEXS.earthnight);}
      GL.activeTexture(GL.TEXTURE0);GL.uniform1i(GLU.uTm,tm);}else GL.uniform1i(GLU.uTm,0);
    GL.drawArrays(GL.TRIANGLE_STRIP,0,4);
  }
}
