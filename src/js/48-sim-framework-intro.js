// ---------- каркас ----------
const SIMF={bang:[simBangInit,simBangStep,simBangDraw],gal:[simGalInit,simGalStep,simGalDraw],form:[simFormInit,simFormStep,simFormDraw],bh:[simBhInit,simBhStep,simBhDraw],mw:[simMwInit,simMwStep,simMwDraw]};
function simSet(id){
  simId=id;simPaused=false;simSpeed=1;SIMV._ct=0;SIMV._ch=null;
  simTop.querySelectorAll('button').forEach(b=>b.classList.toggle('on',b.dataset.s===id));
  if(!gl||GLX.lost)return;
  glSize();SIMF[id][0]();bindCtl();
}
function bindCtl(){
  const sp=$('sp'),rs=$('rs');
  if(sp)sp.onclick=()=>{simPaused=!simPaused;sp.textContent=simPaused?'Играть':'Пауза';};
  if(rs)rs.onclick=()=>simSet(simId);
}
let simFrame=0;
function simLoop(now){
  if(!simRun)return;
  if(GLX.lost||GFX.skip(now)){simFrame=requestAnimationFrame(simLoop);return;}
  // A deliberate FPS limit is not a sign of insufficient rendering performance.
  const slowFrame=Math.max(19.5,GFX.lim?1160/GFX.lim:0);
  {const raw=GFX.sl?now-GFX.sl:16;GFX.sl=now;if(raw<250){GFX.se+=(raw-GFX.se)*.1;
   if(GFX.cool>0)GFX.cool--;
   else if(!GFX.res&&!GFX.simQ&&GFX.se>slowFrame&&GFX.simScale>.32){GFX.simScale=Math.max(.32,GFX.simScale*.82);GFX.cool=30;GFX.se=16;try{glSize();}catch(_){}}
   else if(!GFX.res&&!GFX.simQ&&GFX.se<13.5&&GFX.simScale<1&&!GFX.lim){GFX.simScale=Math.min(1,GFX.simScale*1.12);GFX.cool=120;try{glSize();}catch(_){}}}}
  const dt=Math.max(0,Math.min(.1,(now-simLast)/1000||.016));simLast=now;
  if(CAM.auto&&simId==='form'){ // автокамера плавно сближается и опускается к диску, без скачков
    const k=sstep((SIMV.t-(FM.T0-30))/90),dT=46-16*k,pT=.5-.14*k,f=1-Math.exp(-Math.min(.1,dt)*2.5);
    CAM.dist+=(Math.max(CAM.minD,dT)-CAM.dist)*f;CAM.pitch+=(pT-CAM.pitch)*f;
  }
  if(CAM.auto&&!A11Y.rm)CAM.yaw+=dt*.07;
  SIMF[simId][1](dt);SIMF[simId][2]();
  simFrame=requestAnimationFrame(simLoop);
}
function simStart(){
  if(simRun)return;
  try{simRun=true;texApply();}finally{simRun=false;}
  if(GLX.lost){simRun=true;simFrame=requestAnimationFrame(simLoop);return;}
  if(!glInit()){simCap.textContent='Для симуляций нужен WebGL2, его нет в этом браузере.';return;}
  SW=innerWidth;SH=innerHeight;
  if(!SIMV.started){SIMV.started=1;simSet(simId);}else glSize();
  simRun=true;simLast=performance.now();simFrame=requestAnimationFrame(simLoop);
}
function simStop(){simRun=false;cancelAnimationFrame(simFrame);simFrame=0;}
simTop.addEventListener('click',e=>{const b=e.target.closest('button[data-s]');if(b)simSet(b.dataset.s);});
addEventListener('resize',()=>{if(simRun){SW=innerWidth;SH=innerHeight;glSize();}});
// ---- вступительная заставка: белые точки поднимаются снизу вверх и складываются в слово Aphelion ----
(function(){
  if(window.__intro)return;window.__intro=1;
  const rm=!!(window.A11Y&&A11Y.rm)||(window.matchMedia&&matchMedia('(prefers-reduced-motion:reduce)').matches);
  const ov=document.createElement('div');ov.id='intro';
  ov.style.cssText='position:fixed;inset:0;z-index:3000;background:#000;transition:opacity .4s ease;touch-action:none';
  const cv=document.createElement('canvas');cv.style.cssText='width:100%;height:100%;display:block';ov.appendChild(cv);
  document.body.appendChild(ov);
  let done=false;function end(){if(done)return;done=true;ov.style.opacity='0';ov.style.pointerEvents='none';setTimeout(()=>ov.remove(),500);}
  if(rm){setTimeout(end,350);return;}
  const dpr=Math.min(1.5,window.devicePixelRatio||1),W=cv.width=Math.round(innerWidth*dpr),H=cv.height=Math.round(innerHeight*dpr),c=cv.getContext('2d');
  // цели: пиксели слова
  const tc=document.createElement('canvas'),fs=Math.min(W*.2,H*.16);tc.width=W;tc.height=Math.round(fs*1.6);
  const tx=tc.getContext('2d');tx.fillStyle='#fff';tx.font='700 '+fs+'px system-ui,-apple-system,Segoe UI,Roboto,sans-serif';tx.textAlign='center';tx.textBaseline='middle';
  tx.fillText('Aphelion',W/2,tc.height/2);
  const d=tx.getImageData(0,0,tc.width,tc.height).data,step=Math.max(3,Math.round(fs/30)),P=[],oy=(H-tc.height)/2;
  for(let y=0;y<tc.height;y+=step)for(let x=0;x<W;x+=step)if(d[(y*W+x)*4+3]>128)P.push({tx:x,ty:y+oy});
  let seed=7;const R=()=>(seed=(seed*16807)%2147483647)/2147483647;
  for(const p of P){p.x=R()*W;p.y=H+R()*H*.35;p.dl=R()*.85;p.r=(.8+R()*1.2)*dpr;p.dr=R();}
  // фоновые «случайные» точки, поднимающиеся без цели
  const F=[];for(let i=0;i<110;i++)F.push({x:R()*W,y:H*(1+R()),v:.3+R()*.6,r:(.5+R()*1.1)*dpr});
  // сбор слова, короткая пауза, растворение: всё на мягких кривых без рывков
  const T1=2.7,T2=3.4,T3=4.5,GD=1.75,Q=8;let tt=0,last=0,closing=false;
  const sm=k=>k<=0?0:k>=1?1:k*k*k*(k*(k*6-15)+10);
  const sine=k=>k<=0?0:k>=1?1:.5-.5*Math.cos(Math.PI*k);
  function frame(now){
    if(done)return;if(last)tt+=Math.min(.1,(now-last)/1000);last=now;const t=tt;c.fillStyle='#000';c.fillRect(0,0,W,H);
    c.fillStyle='#fff';c.globalAlpha=.3;c.beginPath();
    for(const f of F){const y=f.y-f.v*t*H*.32;if(y<-10)continue;c.moveTo(f.x+f.r,y);c.arc(f.x,y,f.r,0,6.2832);}
    c.fill();
    // точки группируются по прозрачности: одна заливка на группу вместо тысячи
    const B=[];for(let i=0;i<=Q;i++)B.push([]);
    for(const p of P){
      let x,y,a=1;
      if(t<T1){const e=sm((t-p.dl)/GD);x=p.x+(p.tx-p.x)*e;y=p.y+(p.ty-p.y)*e;a=.12+.88*sine(e*1.25);}
      else if(t<T2){x=p.tx+Math.sin(t*3+p.dr*6)*.5*dpr;y=p.ty+Math.cos(t*2.6+p.dr*6)*.5*dpr;}
      else{const e=sine((t-T2)/(T3-T2));x=p.tx;y=p.ty-e*H*(.3+p.dr*.5);a=1-e;}
      const q=Math.round(Math.max(0,Math.min(1,a))*Q);if(q>0)B[q].push(x,y,p.r);
    }
    for(let q=1;q<=Q;q++){const L=B[q];if(!L.length)continue;c.globalAlpha=q/Q;c.beginPath();for(let i=0;i<L.length;i+=3){c.moveTo(L[i]+L[i+2],L[i+1]);c.arc(L[i],L[i+1],L[i+2],0,6.2832);}c.fill();}
    c.globalAlpha=1;
    if(t>T3-.3&&!closing){closing=true;ov.style.opacity='0';ov.style.pointerEvents='none';}
    if(t>T3){end();return;}
    requestAnimationFrame(frame);
  }
  requestAnimationFrame(frame);
  ov.addEventListener('pointerdown',end);addEventListener('keydown',end,{once:true});
  setTimeout(end,15000);
})();
