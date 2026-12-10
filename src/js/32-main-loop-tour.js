// ---- главный цикл ----
let last=performance.now(),frame=0;
function loop(now){
  if(dockMode==='model'||dockMode==='sim'){last=now;requestAnimationFrame(loop);return;}
  if(GFX.skip(now)){requestAnimationFrame(loop);return;}
  const dt=Math.min(.1,(now-last)/1000);last=now;
  // автоматическое облегчение: если кадры долго идут медленнее ~25 к/с, снижаем разрешение отрисовки
  if(dt>0&&dt<.1){ftEma+=(dt*1000-ftEma)*.05;if(ftEma>40&&DPRCAP>1&&!GFX.res){if(++slowN>90){DPRCAP=Math.max(1,DPRCAP-.5);slowN=0;ftEma=16;lastW=0;resize();}}else slowN=0;}
  // скорость времени меняется плавно, чтобы смена объекта не давала рывка
  rateS=1/86400; // время всегда реальное: 1 секунда за секунду
  camTrack();tsim=dayNow();stepTilt(dt);
  placeAll(tsim);
  stepOffset(dt);stepCamera(now);camLastY=cam.y;if(follow&&follow.P3){camWy=follow.P3[1];camWz=follow.P3[2];}render();
  if(frame++%4===0){
    $('rate').textContent=paused?'пауза':'≈ '+fmtRate(rateS);
    dateEl.innerHTML=dtxt();
    const half=W/2/cam.ppa,dsun=follow?sunDist(follow):Math.hypot(cam.x,cam.y),toOort=Math.max(0,OORT_IN-dsun);
    $('scale').textContent='Ширина экрана: '+fmtLen(half*2);
    $('dist').textContent='От Солнца до центра: '+fmtLen(dsun)+' · свет '+fmtLight(dsun)+' · до облака Оорта: '+(toOort>0?fmtLen(toOort):(dsun<OORT_OUT?'уже внутри':'пройдено, вы за его краем'));
    $('cursor').style.left=clamp((Math.log10(half)-LMIN)/(LMAX-LMIN),0,1)*100+'%';
    if(follow&&!info.hidden){
      const d=sunDist(follow),a=$('i-d'),l=$('i-l');
      const zz=$('i-z'),z=follow.P3?follow.P3[2]:(follow.z||0),ss=$('i-s');
      if(ss&&follow.P3){const e=byId.earth.P3;ss.textContent=fmtLight(Math.hypot(follow.P3[0]-e[0],follow.P3[1]-e[1],follow.P3[2]-e[2]));}
      const source=$('i-craft-source');
      if(source){const label=craftSourceLabel(follow,tsim);if(source.textContent!==label)source.textContent=label;}
      if(a)a.textContent=fmtLen(d);if(l)l.textContent=fmtLight(d);
      if(zz)zz.textContent=fmtLen(Math.abs(z))+(z>=0?' севернее':' южнее');
    }
  }
  // The updated page confirms its first fully processed map frame.
  window.__OTA_CONFIRM?.();
  requestAnimationFrame(loop);
}
placeAll(tsim);
dateEl.innerHTML=dtxt();$('rate').textContent='≈ '+fmtRate(rateS);
goSystem(true);
requestAnimationFrame(loop);

// ---- вид сбоку, следы ----
function tiltUI(){const s=TILT_T>.6;SIDE=s;$('sidebtn').classList.toggle('on',s);$('viewsub').textContent=s?'Вид сбоку: плоскость орбит видна с ребра.':(TILT_T>.02?'Наклон камеры: '+Math.round(TILT_T*180/Math.PI)+'°':'Вид сверху. Колесо — масштаб, перетаскивание — сдвиг.');$('sidebtn').textContent=s?'Вид сверху':'Вид сбоку';$('tiltr').value=Math.round(TILT_T*180/Math.PI);}
$('sidebtn').onclick=()=>{TILT_T=TILT_T>.6?0:Math.PI/2;tiltUI();flight=null;};
$('tiltr').oninput=e=>{TILT_T=+e.target.value*Math.PI/180;tiltUI();flight=null;};
// Центр обзора, когда камера свободна, хранится как точка (wy, wz) в мировых координатах: так наклон камеры не уводит её с цели
let camWy=0,camWz=0,camLastY=0;
function camTrack(){if(follow)return;const d=cam.y-camLastY;if(d){camWy+=d*TC;camWz+=d*TS;}}
function stepTilt(dt){
  if(Math.abs(TILT_T-TILT)<1e-4){if(TILT!==TILT_T){TILT=TILT_T;TC=Math.cos(TILT);TS=Math.sin(TILT);}return;}
  const oc=TC;TILT+=(TILT_T-TILT)*Math.min(1,dt*6);if(Math.abs(TILT_T-TILT)<.002)TILT=TILT_T;
  TC=Math.cos(TILT);TS=Math.sin(TILT);
  if(!follow)cam.y=camWy*TC+camWz*TS; // центр обзора — точка в пространстве: при наклоне камеры она остаётся на месте
}
$('trbtn').onclick=()=>{TRAILS=!TRAILS;$('trbtn').classList.toggle('on',TRAILS);};
// ---- экскурсия: камера сама облетает главные объекты ----
const TOUR=[
 ['all','Солнечная система','Восемь планет, пояс астероидов, пояс Койпера и кометы. Вид сверху на плоскость орбит.'],
 ['sun','Солнце','99,86 % массы системы. Свет идёт отсюда до Земли 8 минут 20 секунд.'],
 ['mercury','Меркурий','Самая близкая к Солнцу планета. Год здесь длится 88 суток.'],
 ['venus','Венера','Облака из серной кислоты и парниковый эффект: 465 °C на поверхности.'],
 ['earth','Земля и Луна','Единственное известное место с жизнью. Рядом летают МКС и телескопы.'],
 ['mars','Марс','Красная пустыня с самым высоким вулканом в системе, Олимпом.'],
 ['jupiter','Юпитер','Самая большая планета. Четыре галилеевых спутника обращаются как мини-система.'],
 ['saturn','Сатурн','Кольца из льда шириной 280 000 км и толщиной в десятки метров.'],
 ['uranus','Уран','Ледяной гигант, который «лежит на боку»: ось наклонена на 98°.'],
 ['neptune','Нептун','Самые быстрые ветры в системе, до 2 100 км/ч.'],
 ['pluto','Плутон','Карликовая планета на краю пояса Койпера. Цикл обращения 248 лет.'],
 ['voyager1','Вояджер-1','Самый далёкий объект, созданный человеком. Сигнал идёт до Земли больше суток.'],
 ['oort','Облако Оорта','Гипотетическая оболочка из ледяных тел до 100 000 а.е. от Солнца.'],
 ['ac','Альфа Центавра','Ближайшая звёздная система: 4,37 светового года. Свет летит сюда четыре года.']
];
let tourI=-1,tourT=null;
const tourBtn=$('tourbtn'),capEl=$('cap');
function tourStep(){
  if(tourI<0)return;
  const s=TOUR[tourI%TOUR.length];
  qEl.value='';
  if(s[0]==='all'){curCat='planet';buildList();goSystem();}
  else if(s[0]==='oort')goOort();
  else if(s[0]==='ac')goAC();
  else focusBody(byId[s[0]]);
  const dur=s[0]==='oort'||s[0]==='ac'?9500:8500;
  capEl.innerHTML='<span class="cn">Экскурсия · '+((tourI%TOUR.length)+1)+' из '+TOUR.length+'</span><b>'+s[1]+'</b>'+s[2]+'<span class="cp" style="--tt:'+dur/1000+'s"></span>';capEl.hidden=false;
  requestAnimationFrame(()=>requestAnimationFrame(()=>{const cp=capEl.querySelector('.cp');if(cp)cp.classList.add('run');}));
  tourT=setTimeout(()=>{tourI++;tourStep();},dur);
}
function tourStop(){
  if(tourI<0)return;
  tourI=-1;clearTimeout(tourT);capEl.hidden=true;tourBtn.classList.remove('on');tourBtn.textContent='Экскурсия';
}
tourBtn.onclick=()=>{
  if(tourI>=0){tourStop();return;}
  tourI=0;tourBtn.classList.add('on');tourBtn.textContent='Стоп';tourStep();
};
cv.addEventListener('pointerdown',tourStop);
cv.addEventListener('wheel',tourStop,{passive:true});


