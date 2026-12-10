// ---- линейка расстояний (логарифмическая) ----
const LMIN=Math.log10(0.003), LMAX=Math.log10(400000), track=$('rtrack');
const IDMAP={'Солнце':'sun','Земля':'earth','Юпитер':'jupiter','Нептун':'neptune'};
MARKS.filter(m=>m.n!=='Меркурий'&&m.n!=='Гелиопауза').forEach((m,i)=>{
  const t=document.createElement('button');t.className='tick'+(m.big?' big':'');
  t.style.left=((Math.log10(m.au)-LMIN)/(LMAX-LMIN)*100)+'%';
  if(i%2)t.style.marginTop='12px';
  t.innerHTML='<i></i><span>'+m.n+'</span>';
  t.title=m.n+': '+(m.au<1?'0,005':m.au.toLocaleString('ru-RU'))+' а.е.';
  t.onclick=()=>{
    if(m.n==='α Центавра')return goAC();
    const id=IDMAP[m.n];
    if(id)return focusBody(byId[id]);
    follow=null;setActive('');
    fly(0,0,(W/2)/(m.au*1.3),3000);
    infoAvail(false);
  };
  track.appendChild(t);
});

// ---- время ----
const dateEl=$('date'),pp=$('pp');
const dtxt=()=>{const d=new Date(J2000+(tsim-DT_TDB)*864e5);return '<b>'+d.toLocaleTimeString('ru-RU',{hour:'2-digit',minute:'2-digit',second:'2-digit'})+'</b><i>'+d.toLocaleDateString('ru-RU',{day:'numeric',month:'long',year:'numeric'})+'</i>';};
document.querySelectorAll('[data-sp]').forEach(b=>b.onclick=()=>{speed=+b.dataset.sp;auto=false;paused=false;pp.textContent='⏸';sync();});
$('auto').onclick=()=>{auto=true;paused=false;pp.textContent='⏸';sync();};
function sync(){document.querySelectorAll('[data-sp]').forEach(b=>b.classList.toggle('on',!auto&&Math.abs(+b.dataset.sp-speed)<1e-7&&!paused));$('auto').classList.toggle('on',auto&&!paused);}
// авто: выбранный объект делает полный оборот примерно за 4 минуты, спутники и аппараты не мелькают

// Скорость подбирается физически: у планеты оборот вокруг оси ≈ 90 с, но видимые спутники не быстрее одного оборота за 20 с (аппараты за 12 с)
function fmtRate(d){
  if(d<1/24)return (d*1440).toLocaleString('ru-RU',{maximumFractionDigits:d*1440<10?1:0})+' мин/с';
  if(d<1)return (d*24).toLocaleString('ru-RU',{maximumFractionDigits:d*24<10?1:0})+' ч/с';
  if(d<365)return d.toLocaleString('ru-RU',{maximumFractionDigits:d<10?1:0})+' д/с';
  return (d/365.25).toLocaleString('ru-RU',{maximumFractionDigits:1})+' л/с';
}
pp.onclick=()=>{paused=!paused;pp.textContent=paused?'▶':'⏸';sync();};
$('now').onclick=()=>{tsim=dayNow();auto=true;paused=false;pp.textContent='⏸';sync();};
sync();

// ---- мышь, касания ----
const ptrs=new Map();let moved=0,pinch0=0,thr=4,pinchGesture=false;
function voyagerMaxPpa(){return KM_AU*1000*Math.min(W,H)*.06;}
function zoomAt(sx,sy,k){
  const wx=fromX(sx),wy=fromY(sy);
  // у выбранного тела приближение ограничено: поверхность занимает не больше ~3 экранов, иначе шейдер «вылетает» за пределы точности и тормозит
  const maxPpa=follow?.id==='voyager1'?voyagerMaxPpa():MAX_PPA;
  let hi=maxPpa;if(follow&&follow.rkm&&follow.id!=='voyager1')hi=Math.min(hi,3*Math.max(W,H)/(follow.rkm/KM_AU));
  cam.ppa=clamp(cam.ppa*k,MIN_PPA,k>1?Math.max(Math.min(hi,maxPpa),Math.min(cam.ppa,maxPpa)):maxPpa);
  if(!follow){cam.x=wx-(sx-W/2)/cam.ppa;cam.y=wy+(sy-H/2)/cam.ppa;}
}
cv.addEventListener('pointerdown',e=>{
  if(!ptrs.size){
    moved=0;thr=e.pointerType==='touch'?14:4;pinchGesture=false;
  }
  cv.setPointerCapture(e.pointerId);ptrs.set(e.pointerId,[e.clientX,e.clientY]);cv.classList.add('drag');
  if(ptrs.size===2){
    pinchGesture=true;
    const [a,b]=[...ptrs.values()];pinch0=Math.hypot(a[0]-b[0],a[1]-b[1]);
  }
});
cv.addEventListener('pointermove',e=>{
  const p=ptrs.get(e.pointerId);if(!p)return;
  ptrs.set(e.pointerId,[e.clientX,e.clientY]);
  if(ptrs.size===1&&!pinchGesture){
    const dx=e.clientX-p[0],dy=e.clientY-p[1];
    moved+=Math.abs(dx)+Math.abs(dy);
    if(moved>thr&&follow?.id!=='voyager1'){flight=null;if(follow){follow=null;setActive('');}cam.x-=dx/cam.ppa;cam.y+=dy/cam.ppa;}
  }else if(ptrs.size===2){
    const [a,b]=[...ptrs.values()],d=Math.hypot(a[0]-b[0],a[1]-b[1]);
    if(pinch0>0&&d>0){flight=null;zoomAt((a[0]+b[0])/2,(a[1]+b[1])/2,d/pinch0);}
    pinch0=d;
  }
});
function endPtr(e){
  if(e.type==='pointerup'&&!pinchGesture&&ptrs.size===1&&moved<=thr&&ptrs.has(e.pointerId))pick(e.clientX,e.clientY);
  ptrs.delete(e.pointerId);
  if(!ptrs.size)cv.classList.remove('drag');
  pinch0=0;
}
cv.addEventListener('pointerup',endPtr);cv.addEventListener('pointercancel',endPtr);
cv.addEventListener('lostpointercapture',e=>{if(ptrs.has(e.pointerId))endPtr(e);});
cv.addEventListener('wheel',e=>{e.preventDefault();flight=null;zoomAt(e.clientX,e.clientY,Math.exp(-e.deltaY*(e.ctrlKey?.01:.0016)));},{passive:false});
function pick(sx,sy){
  // сначала берём самые мелкие объекты, чтобы спутник можно было выбрать на фоне планеты
  const c=HIT.filter(h=>Math.hypot(h.x-sx,h.y-sy)<Math.max(16,h.r+6)).sort((a,b)=>a.r-b.r||Math.hypot(a.x-sx,a.y-sy)-Math.hypot(b.x-sx,b.y-sy));
  if(c.length){
    const b=c[0].o;
    if(GFX.models&&b.id==='voyager1'&&follow===b&&cam.ppa/(KM_AU*1000)>=1.8)showNasaModel(b);
    else focusBody(b);
  }
}

// кнопки масштаба для телефона и мыши

