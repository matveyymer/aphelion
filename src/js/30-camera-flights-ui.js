// ---- перелёты камеры ----
function fly(tx,ty,tppa,dur,body){
  tppa=clamp(tppa,MIN_PPA,body?.id==='voyager1'?voyagerMaxPpa():MAX_PPA);
  // чем больше меняется масштаб, тем дольше и плавнее перелёт (но не бесконечно)
  const dl=Math.abs(Math.log(tppa/cam.ppa));dur=Math.max(dur,Math.min(5200,1100+380*dl));if(window.A11Y&&A11Y.rm)dur=60; // «уменьшить движение»
  flight={t0:performance.now(),dur,x0:cam.x,y0:cam.y,l0:Math.log(cam.ppa),l1:Math.log(tppa),tx,ty,body:body||null,ox:0,oy:0};
  if(body){
    // экранное смещение объекта от центра в начале перелёта: оно плавно сводится к нулю, пока идёт приближение,
    // поэтому объект не уходит за край экрана
    let ox=(body.pos[0]-cam.x)*cam.ppa, oy=-(body.pos[1]-cam.y)*cam.ppa;
    const L=Math.hypot(ox,oy),lim=.5*Math.max(W,H);
    if(L>lim){ox*=lim/L;oy*=lim/L;}
    flight.ox=ox;flight.oy=oy;
  }
}
function stepCamera(now){
  if(flight){
    const p=Math.min(1,(now-flight.t0)/flight.dur), e=p*p*p*(p*(p*6-15)+10);
    cam.ppa=Math.exp(flight.l0+(flight.l1-flight.l0)*e);
    if(flight.body){
      const t=flight.body.pos,k=(1-e)/cam.ppa;
      cam.x=t[0]-flight.ox*k+vOff/cam.ppa;cam.y=t[1]+flight.oy*k;
    }else{
      // сдвиг привязан к масштабу (а не ко времени): центр уходит по экрану равномерно, без рывка в начале и «выскакивания» в конце
      const i0=1/Math.exp(flight.l0),i1=1/Math.exp(flight.l1),ic=1/cam.ppa;
      let s=Math.abs(i1-i0)>1e-12*Math.max(i0,i1)&&Math.abs(flight.l1-flight.l0)>.4?(ic-i0)/(i1-i0):e;
      s=Math.min(1,Math.max(0,s));
      cam.x=flight.x0+(flight.tx-flight.x0)*s;cam.y=flight.y0+(flight.ty-flight.y0)*s;
    }
    if(p>=1)flight=null;
  }else if(follow){cam.x=follow.pos[0]+vOff/cam.ppa;cam.y=follow.pos[1];}
}
// на компьютере открытая карточка справа не должна закрывать тело: центр обзора плавно сдвигается влево
let vOff=0;const mqWide=matchMedia('(min-width:701px)');
function stepOffset(dt){
  const wide=mqWide.matches,tgt=0; // панель «О теле» открывается поверх карты, вид не сдвигается
  vOff+=(tgt-vOff)*Math.min(1,dt*7);if(Math.abs(tgt-vOff)<.1)vOff=tgt;
}
let dockMode=null;
const info=$('info'), rail=$('rail'), infobtn=$('infobtn');
const _vt=new WeakMap();
function vis(el,show){
  clearTimeout(_vt.get(el));
  if(show){el.classList.remove('out');el.hidden=false;return;}
  if(el.hidden)return;
  el.classList.add('out');_vt.set(el,setTimeout(()=>{el.hidden=true;el.classList.remove('out');},190));
}
function setInfoOpen(o){vis(info,o);infobtn.classList.toggle('on',o);}
function infoAvail(a){infobtn.hidden=!a;if(!a)setInfoOpen(false);}
infobtn.onclick=()=>setInfoOpen(info.hidden);
info.addEventListener('click',e=>{if(e.target.closest('.x'))setInfoOpen(false);});
$('hidebtn').onclick=()=>{const c=document.body.classList.toggle('clean');$('hidebtn').textContent=c?'Показать интерфейс':'Скрыть интерфейс';};
const wikiLink=t=>'<p><a href="https://ru.wikipedia.org/wiki/'+encodeURI(t)+'" target="_blank" rel="noopener">Читать в Википедии</a></p>';
const XBTN='<button class="x" aria-label="Закрыть">✕</button>';
function setActive(id){rail.querySelectorAll('button[data-id]').forEach(b=>b.classList.toggle('on',b.dataset.id===id));}
function fmtP(P){
  const p=Math.abs(P),r=P<0?' (обратное вращение)':'';
  if(p<.1)return Math.round(p*1440)+' мин'+r;
  if(p<1)return (p*24).toLocaleString('ru-RU',{maximumFractionDigits:1})+' ч'+r;
  if(p<700)return p.toLocaleString('ru-RU',{maximumFractionDigits:p<10?2:0})+' сут'+r;
  return (p/365.256).toLocaleString('ru-RU',{maximumFractionDigits:p<36525?1:0})+' лет'+r;
}
const wikiHref=b=>b.wiki?'https://ru.wikipedia.org/wiki/'+encodeURI(b.wiki):'https://ru.wikipedia.org/w/index.php?search='+encodeURIComponent(b.name);
function infoLabel(b){
  if(b.id==='sun')return 'О звезде';
  switch(b.cat){
    case 'planet':return 'О планете';
    case 'dwarf':return 'О карликовой планете';
    case 'moon':return 'О спутнике';
    case 'star':return b.exo?'Об экзопланете':(b.companion?'О звезде-спутнике':'О звезде');
    case 'exo':return 'Об экзопланете';
    case 'comet':return 'О комете';
    case 'craft':return /зонд|Зонд/.test(b.type||'')?'О зонде':'Об аппарате';
    case 'scope':return 'О телескопе';
    case 'meteor':return 'О метеорном потоке';
  }
  return 'О теле';
}
let BM=[];try{BM=JSON.parse(localStorage.getItem('ss_bm')||'[]')}catch(_){}
const isBM=id=>BM.includes(id);
function saveBM(){try{localStorage.setItem('ss_bm',JSON.stringify(BM))}catch(_){}}
function craftSourceLabel(body,date){
  const track=CRAFT_EPH?.[body.id];
  return craftPosition(track,date)?'JPL Horizons · '+track.solution:TR('Расчётная модель');
}
function renderInfo(b){
  infobtn.innerHTML='<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><circle cx="12" cy="12" r="9.5"/><path d="M12 11v6"/><circle cx="12" cy="7.4" r=".6" fill="currentColor"/></svg>';infobtn.setAttribute('aria-label',infoLabel(b));infobtn.title=infoLabel(b);
  const row=(k,v,id)=>'<dt>'+k+'</dt><dd'+(id?' id="'+id+'"':'')+'>'+v+'</dd>';
  let h=XBTN+'<h2>'+b.name+'</h2><div class="sub">'+b.type+'</div><dl>';
  if(b.isCraft&&b.cat!=='meteor')h+=row('Траектория',craftSourceLabel(b,tsim),'i-craft-source');
  if(b.mode==='moon'){
    h+=row('Вокруг',b.parent.name)+row('Расстояние от центра',fmtLen(b.aAU))+row('Период обращения',fmtP(b.P))+(b.massTxt?row('Масса',b.massTxt):'')+(b.teq?row('Температура (расчёт)','≈ '+b.teq+' К'):'');
  }else if(b.mode==='lag'){
    h+=row('Положение',b.sign>0?'точка L2, за Землёй':'точка L1, перед Землёй')+row('От Земли',fmtLen(b.off));
  }else if(b.id!=='sun'){
    h+=row('От Солнца','','i-d')+row('Свет идёт','','i-l')+row('К эклиптике','','i-z')+(b.isCraft&&b.cat!=='meteor'?row('Сигнал до Земли','','i-s'):'');
    if(NBS.has[b.id])h+=row('Модель','N тел: взаимное притяжение');
    if(b.incDeg!=null)h+=row('Наклон орбиты',Math.abs(b.incDeg).toLocaleString('ru-RU',{maximumFractionDigits:1})+'°'+(b.incDeg>90?' (обратное вращение)':''));
    if(b.mode==='kep')h+=row('Ближе всего',fmtLen(b.a*(1-b.e)))+row('Дальше всего',fmtLen(b.a*(1+b.e)))+row('Период',fmtP(b.P)+(b.retro?' (обратное вращение)':''));
    else if(b.P&&!b.isCraft)h+=row('Период обращения',fmtP(b.P));
  }else h+=row('Период','≈ 230 млн лет вокруг центра Галактики');
  if(!b.isCraft)h+=row('Диаметр',Math.round(b.rkm*2).toLocaleString('ru-RU')+' км');
  if(b.day)h+=row('Сутки',b.day);
  if(b.moons)h+=row('Спутники',b.moons);
  h+='</dl><p>'+b.text+'</p>'+(NASA_MAPS.includes(b.id)?'<p>'+mediaText(b.exo?'NASA · художественная карта':'Карта из модели NASA',b.exo?'NASA · artist’s concept':'NASA surface map')+'</p>':b.id==='voyager1'?'<p>NASA / JPL-Caltech</p>':TEXFICT[b.id]?'<p style="font-size:11.5px;opacity:.6">Текстура условная, художественная (Solar System Scope, CC BY 4.0): настоящей карты поверхности с такой детализацией нет.</p>':TEXMAP[b.id]?'<p style="font-size:11.5px;opacity:.6">Текстура: Solar System Scope, NASA (CC BY 4.0)</p>':'<p style="font-size:11.5px;opacity:.6">Внешний вид сгенерирован процедурно: это не фотография, реальных снимков поверхности для этого тела в приложении нет.</p>')+'<p><a href="'+wikiHref(b)+'" target="_blank" rel="noopener">Читать в Википедии</a></p>';
  if(b.gallery){h+='<div class="rgal"><div class="rgh">'+mediaText('Первые снимки телескопа','First images from the telescope')+'</div><div class="rgs">';
    for(const g of b.gallery)h+='<figure><img src="'+g.u+'" alt="'+mediaText(g.ru,g.en)+'" loading="lazy" decoding="async" referrerpolicy="no-referrer" onerror="this.closest(\'figure\').classList.add(\'bad\')"><figcaption><b>'+mediaText(g.ru,g.en)+'</b><span>'+mediaText(g.dr,g.de)+'</span></figcaption></figure>';
    h+='</div><div class="rgc">NASA, STScI, Caltech/IPAC · '+mediaText('снимки загружаются из интернета','images load from the internet')+'</div></div>';}
  if(b.psrRadio)h+='<p id="psrModeNote" style="font-size:12px;opacity:.78"></p>';
  h+='<div class="object-actions"><button id="bmbtn" data-bm="'+b.id+'">'+(isBM(b.id)?'★ В закладках':'☆ В закладки')+'</button>';
  if(b.psrRadio)h+='<button id="psrModeBtn" type="button" aria-describedby="psrModeNote"></button>';
  if(MODEL_IDS.has(b.id))h+='<button id="nasaOpen" aria-label="'+mediaText('Рассмотреть 3D-модель NASA','Explore NASA 3D model')+'">'+mediaText('3D-модель','3D model')+'</button>';
  h+='</div><div class="object-actions v197-object-actions">';
  h+='<button id="accuracyPassportBtn" type="button" aria-haspopup="dialog">'+mediaText('Паспорт точности','Accuracy passport')+'</button>';
  if(canOrbit3D(b))
    h+='<button id="orbit3DBtn" type="button" aria-haspopup="dialog">'+mediaText('3D-облёт','Orbit in 3D')+'</button>';
  h+='</div>';
  info.innerHTML=h;
  info.querySelector('#accuracyPassportBtn').onclick=e=>{e.currentTarget.focus({preventScroll:true});openAccuracyPassport(b);};
  const orbit3DBtn=info.querySelector('#orbit3DBtn');
  if(orbit3DBtn)orbit3DBtn.onclick=e=>{e.currentTarget.focus({preventScroll:true});openOrbit3D(b);};
  const psrModeBtn=info.querySelector('#psrModeBtn');
  if(psrModeBtn){
    const sync=()=>{
      const art=pulsarDisplayMode(b)==='art';
      psrModeBtn.textContent=art?mediaText('Убрать голубое облако','Hide blue plasma cloud'):mediaText('Показать голубое облако','Show blue plasma cloud');
      info.querySelector('#psrModeNote').textContent=art
        ?mediaText('Голубое кольцо — художественный слой. Лучи по-прежнему вращаются вместе с магнитной осью.','The blue ring is an artistic layer. The beams still rotate with the magnetic axis.')
        :mediaText('Радиосхема: тонкие лучи в условных цветах, оборот за 0,808 с.','Radio-beam diagram: narrow false-colour beams, 0.808 s per rotation.');
    };
    psrModeBtn.onclick=()=>{setPulsarDisplayMode(pulsarDisplayMode(b)==='art'?'radio':'art');sync();};
    sync();
  }
  const nasaOpen=info.querySelector('#nasaOpen');if(nasaOpen){nasaOpen.hidden=!GFX.models;nasaOpen.onclick=()=>showNasaModel(b);}
  setInfoOpen(false);infoAvail(true);
}
function focusPpa(b){
  if(b.psrRadio)return Math.min(W*(pulsarDisplayMode(b)==='art'?.116:.096),H*.116)/b.r;
  if(GFX.models&&b.id==='voyager1')return KM_AU*1000*Math.min(W,H)*.032;
  if(!b.isCraft){const px=b.fixed?120:(b.rings?Math.min(78,H*.12):Math.min(110,Math.max(70,H*.16)));return px/b.r;}
  if(b.mode==='moon'||b.mode==='lag')return Math.min(W,H)*.28/(b.aAU||b.off);
  if(b.mode==='kep')return Math.min(W,H)*.3/b.a;
  return (W/2)/(sunDist(b)*1.3);
}
function focusBody(b){
  follow=b;showCat(b.cat);setActive(b.id);renderInfo(b);
  fly(b.pos[0],b.pos[1],focusPpa(b),2400,b);
}
function goSystem(instant){
  follow=null;setActive('all');infoAvail(false);
  const ppa=Math.min(W,H)*.42/45;
  if(instant){cam.x=0;cam.y=0;cam.ppa=ppa;}else fly(0,0,ppa,2000);
}
function goOort(){
  follow=null;setActive('oort');
  const toYr=a=>Math.round(a/3.586).toLocaleString('ru-RU');
  info.innerHTML=XBTN+'<h2>Облако Оорта</h2><div class="sub">Гипотетическая оболочка из ледяных тел</div><dl>'+
    '<dt>Внутренний край</dt><dd>≈ 2 000 а.е.</dd><dt>Внешний край</dt><dd>≈ 100 000 а.е.</dd>'+
    '<dt>Свет до внешнего</dt><dd>≈ 1,6 года</dd>'+
    '<dt>Вояджер-1 до внутреннего</dt><dd>≈ '+toYr(OORT_IN-173)+' лет</dd>'+
    '<dt>Вояджер-1 до внешнего</dt><dd>≈ '+toYr(OORT_OUT-173)+' лет</dd></dl>'+
    '<p>Облако считается источником долгопериодических комет. Прямо его ещё не наблюдали, границы известны приблизительно. Скорость Вояджера-1 принята 17 км/с (≈ 3,6 а.е. в год).</p>'+wikiLink('Облако_Оорта');
  setInfoOpen(false);infoAvail(true);
  fly(0,0,(W/2)/(OORT_OUT*1.15),4800);
}
// ---- панель объектов: вкладки категорий и список ----
let curCat='planet';
const tabsEl=document.createElement('div');tabsEl.id='tabs';
const listEl=document.createElement('div');listEl.id='list';
const qEl=document.createElement('input');qEl.id='q';qEl.type='search';qEl.placeholder='Поиск по телам';qEl.autocomplete='off';qEl.setAttribute('aria-label','Поиск по телам');
rail.append(qEl,tabsEl,listEl);
tabsEl.innerHTML=CATS.map(c=>'<button data-tab="'+c.id+'">'+c.t+'</button>').join('');
const OPENG=new Set(['planet']);
function buildList(){
  tabsEl.querySelectorAll('button').forEach(b=>b.classList.toggle('sel',b.dataset.tab===curCat));
  let h='';
  const item=o=>'<button data-id="'+o.id+'"><span class="dot" style="background:'+(o.cat==='moon'||o.cat==='planet'?o.color:(CATCOL[o.cat]||o.color))+'"></span>'+o.name+'</button>';
  const qv=qEl.value.trim().toLowerCase();
  if(qv){
    const res=OBJS.filter(o=>(o.name+' '+(o.wiki||'')).toLowerCase().includes(qv)).slice(0,40);
    listEl.innerHTML=res.length?res.map(item).join(''):'<div class="grp">Ничего не найдено</div>';
    setActive(follow?follow.id:'');return;
  }
  if(mqWide.matches){ // компьютер: разделы с подпунктами тел
    const groups=CATS;
    let g='';
    if(BM.length)g+='<div class="grp">Закладки</div>'+BM.filter(id=>byId[id]).map(id=>item(byId[id])).join('');
    for(const gr of groups){
      const list=OBJS.filter(o=>o.cat===gr.id);if(!list.length)continue;const open=OPENG.has(gr.id);
      g+='<button class="gh'+(open?' open':'')+'" data-g="'+gr.id+'">'+gr.t+'<span>'+list.length+'</span><i>›</i></button>';
      if(open){
        if(gr.id==='moon'){for(const p of BODIES){const ms=list.filter(o=>o.parent===p);if(ms.length)g+='<div class="grp">'+p.name+'</div>'+ms.map(item).join('');}}
        else g+=list.map(item).join('');
      }
    }
    listEl.innerHTML=g;setActive(follow?follow.id:'');return;
  }
  if(BM.length){listEl.innerHTML='<div class="grp">Закладки</div>'+BM.filter(id=>byId[id]).map(id=>item(byId[id])).join('');}
  else listEl.innerHTML='<div class="grp">Закладок пока нет: откройте «О планете» и нажмите «В закладки»</div>';
  setActive(follow?follow.id:'');return;
  if(curCat==='planet')h+='<button data-id="all"><span class="dot" style="background:#e6ebf5"></span>Вся система</button>';
  if(curCat==='moon'){
    for(const p of BODIES){const ms=OBJS.filter(o=>o.cat==='moon'&&o.parent===p);if(!ms.length)continue;h+='<div class="grp">'+p.name+'</div>'+ms.map(item).join('');}
  }else h+=OBJS.filter(o=>o.cat===curCat).map(item).join('');
  listEl.innerHTML=h;
  setActive(follow?follow.id:'all');
}
function showCat(c){if(c!==curCat){curCat=c;buildList();}}
tabsEl.addEventListener('click',e=>{const t=e.target.closest('button[data-tab]');if(!t)return;tourStop();qEl.value='';curCat=t.dataset.tab;buildList();});
qEl.addEventListener('input',()=>{tourStop();buildList();});
qEl.addEventListener('keydown',e=>{if(e.key==='Enter'){const b=listEl.querySelector('button[data-id]');if(b){focusBody(byId[b.dataset.id]);qEl.blur();showDock(null);}}});
listEl.addEventListener('click',e=>{
  const bt=e.target.closest('button');if(!bt)return;
  if(bt.classList.contains('gh')){const g=bt.dataset.g;OPENG.has(g)?OPENG.delete(g):OPENG.add(g);buildList();return;}
  tourStop();setTimeout(()=>showDock(null),0);
  if(bt.dataset.id==='all')goSystem();else focusBody(byId[bt.dataset.id]);
});
buildList();qEl.hidden=true;
$('oortbtn').onclick=goOort;
function goAC(){
  follow=null;setActive('');showCat('star');
  const yr=(AC.dist/3.57).toLocaleString('ru-RU',{maximumFractionDigits:0});
  info.innerHTML=XBTN+'<h2>Альфа Центавра</h2><div class="sub">Ближайшая звёздная система, 4,37 светового года</div><dl>'+
    '<dt>Расстояние</dt><dd>≈ '+Math.round(AC.dist).toLocaleString('ru-RU')+' а.е.</dd>'+
    '<dt>Свет идёт</dt><dd>≈ 4,4 года</dd>'+
    '<dt>Вояджер-1 летел бы</dt><dd>≈ '+yr+' лет</dd>'+
    '<dt>Звёзды</dt><dd>A, B и Проксима</dd></dl>'+
    '<p>A и B обращаются вокруг общего центра масс за 79,9 года, Проксима находится от них в 13 000 а.е. Выберите звезду во вкладке «Звёзды». Чтобы увидеть орбиту пары, приблизьте A и поставьте скорость 1 г/с или 10 л/с.</p>'+
    '<p><a href="https://ru.wikipedia.org/wiki/Альфа_Центавра" target="_blank" rel="noopener">Читать в Википедии</a></p>';
  setInfoOpen(false);infoAvail(true);
  const mx=(BAR[0]+PXP[0])/2,my=(BAR[1]+PXP[1])/2;
  fly(mx,my,(Math.min(W,H)*.34)/9000,9000);
}
$('acbtn').onclick=goAC;

