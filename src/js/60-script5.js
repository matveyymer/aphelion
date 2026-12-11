
// Космические события: настройки, список ближайших и локальные напоминания (iOS/Android через @capacitor/local-notifications)
(function(){
const E=window.AphEvents;if(!E)return;
const en=()=>document.documentElement.lang==='en';
const t=(ru,e)=>en()?e:ru, P=o=>en()?o.en:o.ru;
const lsGet=k=>{try{return localStorage.getItem(k);}catch(_){return null;}},lsSet=(k,v)=>{try{localStorage.setItem(k,v);}catch(_){}};
const DEF={on:false,lead:'eve',kinds:{eclipse:1,planet:1,conj:1,season:1,meteor:1,super:1,apsis:0,moon:0}};
let cfg;try{cfg=Object.assign({},DEF,JSON.parse(lsGet('aph_ev')||'{}'));cfg.kinds=Object.assign({},DEF.kinds,cfg.kinds);}catch(_){cfg=JSON.parse(JSON.stringify(DEF));}
const save=()=>lsSet('aph_ev',JSON.stringify(cfg));
const KN={eclipse:['Затмения','Eclipses','Солнечные и лунные'],planet:['Противостояния и элонгации','Oppositions & elongations','Марс, Юпитер, Сатурн, Венера, Меркурий'],conj:['Сближения планет','Planet conjunctions','Планеты рядом на небе'],season:['Солнцестояния и равноденствия','Solstices & equinoxes','Начало сезонов'],meteor:['Метеорные потоки','Meteor showers','Пики Персеид, Геминид и других'],super:['Суперлуния','Supermoons','Полнолуние у перигея'],apsis:['Перигелий и афелий Земли','Earth perihelion & aphelion','Ближайшая и дальняя точки орбиты'],moon:['Фазы Луны','Moon phases','Новолуние, четверти, полнолуние']};
const KNE={eclipse:'Solar and lunar',planet:'Mars, Jupiter, Saturn, Venus, Mercury',conj:'Planets close together',season:'Start of seasons',meteor:'Perseids, Geminids and more',super:'Full Moon near perigee',apsis:'Closest and farthest points of the orbit',moon:'New, quarters, full'};
const LN=()=>{const C=window.Capacitor;return C&&C.isNativePlatform&&C.isNativePlatform()&&C.Plugins&&C.Plugins.LocalNotifications||null;};
const enabledKinds=()=>Object.keys(cfg.kinds).filter(k=>cfg.kinds[k]);
let eventDate=-1,eventCache=[];
function upcomingEvents(now=Date.now()){
  const day=86400000,start=Math.floor(now/day)*day;
  if(eventDate!==start){
    eventDate=start;
    eventCache=E.list(start,start+401*day);
  }
  const kinds=new Set(enabledKinds());
  return eventCache.filter(e=>e.t>=now&&e.t<=now+400*day&&kinds.has(e.kind));
}
function notifyTime(ev){
  const d=new Date(ev.t);
  if(cfg.lead==='now')return ev.t;
  if(cfg.lead==='hour')return ev.t-3600000;
  const e=new Date(d.getFullYear(),d.getMonth(),d.getDate()-1,18,0,0); // накануне в 18:00 по местному времени
  return e.getTime();
}
async function schedule(){
  const ln=LN();if(!ln)return {native:false};
  try{
    const pend=await ln.getPending();if(pend&&pend.notifications&&pend.notifications.length)await ln.cancel({notifications:pend.notifications.map(n=>({id:n.id}))});
    if(!cfg.on)return {native:true,n:0};
    let perm=await ln.checkPermissions();if(perm.display!=='granted')perm=await ln.requestPermissions();
    if(perm.display!=='granted')return {native:true,denied:true};
    const now=Date.now(),evs=upcomingEvents(now),items=[];
    const KI=E.KINDS;
    for(const ev of evs){const at=notifyTime(ev);if(at<now+60000)continue;
      items.push({id:(Math.floor(ev.t/60000)%2000000)*10+Math.max(0,KI.indexOf(ev.kind)),title:P(ev.title),body:fmtWhen(ev.t,ev.kind)+'. '+P(ev.body),schedule:{at:new Date(at),allowWhileIdle:true}});
      if(items.length>=60)break;}
    if(items.length)await ln.schedule({notifications:items});
    return {native:true,n:items.length};
  }catch(e){return {native:true,err:String(e&&e.message||e)};}
}
function fmtWhen(ms,kind){try{return new Date(ms).toLocaleString(en()?'en':'ru',{weekday:'short',day:'numeric',month:'long',...(kind==='meteor'?{}:{hour:'2-digit',minute:'2-digit'})});}catch(_){return new Date(ms).toISOString();}}
function build(){
  const hub=document.getElementById('evHub'), prefs=document.getElementById('prefs');
  const events=document.getElementById('events'), news=document.getElementById('news');
  const open=document.getElementById('evOpen'), close=document.getElementById('evClose');
  const labels={events:t('Ближайшие события','Upcoming events'),news:t('Новости','News'),prefs:t('Настройки','Settings')};
  prefs.replaceChildren();
  const sec=document.createElement('div');sec.className='grp';prefs.append(sec);
  const kinds=Object.keys(KN).map(k=>'<button class="tg" data-k="'+k+'"><span class="st"><b>'+t(KN[k][0],KN[k][1])+'</b><i>'+t(KN[k][2],KNE[k])+'</i></span></button>').join('');
  sec.innerHTML=''
   +'<div class="pcard"><button class="tg" id="evOn"><span class="st"><b>'+t('Напоминания','Reminders')+'</b><i id="evNote"></i></span></button></div>'
   +'<div class="pwrap"><div class="lbl">'+t('Когда напоминать','When to remind')+'</div><div class="seg" id="evLead"><button data-v="eve">'+t('Накануне','Day before')+'</button><button data-v="hour">'+t('За час','1 hour before')+'</button><button data-v="now">'+t('В момент','At the time')+'</button></div>'
   +'<div class="lbl">'+t('О чём напоминать','What to remind about')+'</div><div class="pcard" id="evKinds">'+kinds+'</div></div>'
   ;
  events.innerHTML='<div id="evList"></div><button id="evMore">'+t('Показать больше','Show more')+'</button>';
  let request=0;
  // Новости: сначала показываем сохранённый список, параллельно обновляем; без сети остаётся сохранённое; запасной источник — Spaceflight News
  const NK='aph_news_';let shown=10,newsList=[],newsNote='';
  const cacheGet=lang=>{try{const v=JSON.parse(localStorage.getItem(NK+lang)||'null');return v&&Array.isArray(v.items)?v:null;}catch(_){return null;}};
  const cacheSet=(lang,items)=>{try{localStorage.setItem(NK+lang,JSON.stringify({t:Date.now(),items:items.slice(0,40)}));}catch(_){}};
  const ago=ms=>{const m=Math.max(0,Math.round((Date.now()-ms)/60000));
    if(m<2)return t('только что','just now');if(m<60)return m+t(' мин назад',' min ago');
    const h=Math.round(m/60);if(h<24)return h+t(' ч назад',' h ago');const d=Math.round(h/24);return d+t(' дн. назад',' d ago');};
  const toMs=v=>{if(!v)return 0;const x=String(v).trim();const ms=Date.parse(/^\d{4}-\d\d-\d\d \d\d:\d\d:\d\d$/.test(x)?x.replace(' ','T')+'Z':x);return isNaN(ms)?0:ms;};
  const getJson=async url=>{
    const cap=window.Capacitor,http=cap?.isNativePlatform?.()?cap.Plugins?.CapacitorHttp:null;
    return await Promise.race([window.aphRequestRemote(url,true,http),new Promise((_,rej)=>setTimeout(()=>rej(new Error('timeout')),12000))]);
  };
  const fromSpaceflight=async()=>{const d=await getJson('https://api.spaceflightnewsapi.net/v4/articles/?limit=30');
    return (d.results||[]).map(r=>({title:r.title,url:r.url,site:r.news_site||'Spaceflight News',ts:toMs(r.published_at),img:r.image_url,en:1}));};
  const fromHabr=async()=>{const d=await getJson('https://api.rss2json.com/v1/api.json?rss_url='+encodeURIComponent('https://habr.com/ru/rss/hubs/space/news/'));
    return (d.items||[]).map(i=>({title:i.title,url:i.link,site:'Хабр',ts:toMs(i.pubDate),
      img:i.thumbnail||i.enclosure?.link||i.enclosure?.thumbnail||i.description?.match(/<img\b[^>]*?\bsrc=["'](https:\/\/[^"']+)["']/i)?.[1]}));};
  const clean=list=>{const seen=new Set(),out=[];
    for(const x of list){if(!x||!x.title||!/^https:\/\//i.test(x.url||''))continue;const k=x.url.replace(/[#?].*$/,'');if(seen.has(k))continue;seen.add(k);
      out.push({title:String(x.title).replace(/\s+/g,' ').trim(),url:x.url,site:x.site||'',ts:x.ts||0,img:/^https:\/\//i.test(x.img||'')?x.img:'',en:x.en?1:0});}
    return out.sort((a,b)=>b.ts-a.ts);};
  function renderNews(){
    news.replaceChildren();
    if(newsNote){const n=document.createElement('p');n.className='nnote';n.textContent=newsNote;news.append(n);}
    for(const x of newsList.slice(0,shown)){
      const link=document.createElement('a'),meta=document.createElement('small'),title=document.createElement('strong');
      link.href=x.url;link.target='_blank';link.rel='noopener noreferrer';
      if(x.img){const im=document.createElement('img');im.alt='';im.loading='lazy';im.decoding='async';im.referrerPolicy='no-referrer';im.onerror=()=>im.remove();im.src=x.img;link.append(im);}
      meta.textContent=x.site+(x.ts?' · '+new Date(x.ts).toLocaleDateString(en()?'en':'ru',{day:'numeric',month:'long'})+' · '+ago(x.ts):'')+(x.en&&!en()?' · EN':'');
      title.textContent=x.title;link.append(meta,title);news.append(link);
    }
    if(newsList.length>shown){const more=document.createElement('button');more.className='nmore';more.textContent=t('Показать ещё','Show more');more.onclick=()=>{shown+=10;renderNews();};news.append(more);}
  }
  function newsSkeleton(){news.replaceChildren();for(let i=0;i<4;i++){const d=document.createElement('div');d.className='nsk';news.append(d);}}
  async function loadNews(){
    const current=++request,lang=en()?'en':'ru',cached=cacheGet(lang);
    shown=10;
    if(cached&&cached.items.length){newsList=cached.items;newsNote=t('Обновляем…','Updating…');renderNews();}else newsSkeleton();
    try{
      let items=[],fell=false;
      if(lang==='en')items=await fromSpaceflight();
      else{try{items=await fromHabr();}catch(_){items=[];}
        if(!items.length){items=await fromSpaceflight();fell=true;}}
      items=clean(items);
      if(!items.length)throw new Error('empty');
      cacheSet(lang,items);
      if(current!==request||news.hidden)return;
      newsList=items;newsNote=fell?t('Русские новости сейчас недоступны — показаны английские.','Russian news is unavailable right now — showing English.'):'';
      renderNews();
    }catch(_){
      if(current!==request||news.hidden)return;
      if(cached&&cached.items.length){newsList=cached.items;newsNote=t('Нет связи — показаны сохранённые новости ('+ago(cached.t)+').','Offline — showing saved news ('+ago(cached.t)+').');renderNews();
        const retry=document.createElement('button');retry.className='nmore';retry.textContent=t('Повторить','Retry');retry.onclick=loadNews;news.append(retry);return;}
      news.textContent=t('Не удалось загрузить новости. ','Could not load news. ');
      const retry=document.createElement('button');retry.className='nmore';retry.textContent=t('Повторить','Retry');retry.onclick=loadNews;news.append(retry);
    }
  }
  document.getElementById('evPrefs').replaceChildren(document.querySelector('#dset svg').cloneNode(true));
  const buttons=hub.querySelectorAll('[data-page]');
  function show(page){
    document.getElementById('evTitle').textContent=labels[page];
    for(const button of buttons){
      const active=button.dataset.page===page;
      button.classList.toggle('on',active&&button.dataset.page!=='prefs');button.setAttribute('aria-pressed',String(active));
      document.getElementById(button.dataset.page).hidden=!active;
    }
    hub.scrollTop=0;
    if(page==='news')loadNews();
    if(page==='events')sync();
  }
  for(const button of buttons){
    const page=button.dataset.page;
    if(page!=='prefs')button.textContent=labels[page];
    button.setAttribute('aria-label',labels[page]);button.title=labels[page];button.onclick=()=>show(page);
  }
  open.title=t('Космические события и новости','Space events and news');open.setAttribute('aria-label',open.title);
  open.onclick=()=>{show('events');hub.showModal();const ti=document.getElementById('evTitle');if(ti){ti.tabIndex=-1;ti.focus({preventScroll:true});}};
  close.setAttribute('aria-label',t('Назад','Back'));close.onclick=()=>hub.close();
  if(!document.getElementById('evCss')){const st=document.createElement('style');st.id='evCss';st.textContent='#evList{padding:2px 16px 6px;text-transform:none;letter-spacing:0;font-weight:400}#evList .ev{display:block;padding:10px 0;border-top:1px solid rgba(128,128,128,.22)}#evList .ev:first-child{border-top:0}#evList .ev time{display:block;font:500 12px var(--f-body);color:var(--dim)}#evList .ev b{display:block;font:600 15px/1.3 var(--f-body);margin-top:2px}#evList .ev span{display:block;font:400 13px/1.4 var(--f-body);color:var(--dim);margin-top:3px}#setp .grp>button.advb{min-height:56px;background:var(--fill2);color:var(--fg);font:600 17px var(--f-body);padding:8px 22px;display:flex;align-items:center;justify-content:space-between}#setp .grp>button.advb::after{content:"";width:9px;height:9px;border-right:2px solid var(--dim);border-bottom:2px solid var(--dim);transform:rotate(45deg);float:none;margin:-4px 4px 0 0;transition:transform .2s}#setp .grp>button.advb[aria-expanded=true]::after{transform:rotate(225deg);margin:4px 4px 0 0}';document.head.appendChild(st);}
  let all=false;
  const sync=()=>{
    document.getElementById('evOn').classList.toggle('on',!!cfg.on);document.getElementById('evOn').setAttribute('role','switch');document.getElementById('evOn').setAttribute('aria-checked',String(!!cfg.on));
    sec.classList.toggle('off',!cfg.on);
    document.querySelectorAll('#evLead button').forEach(b=>b.classList.toggle('on',b.dataset.v===cfg.lead));
    sec.querySelectorAll('.tg[data-k]').forEach(b=>{b.classList.toggle('on',!!cfg.kinds[b.dataset.k]);b.setAttribute('role','switch');b.setAttribute('aria-checked',String(!!cfg.kinds[b.dataset.k]));});
    document.getElementById('evMore').textContent=all?t('Свернуть','Show less'):t('Показать больше','Show more');
    const evs=upcomingEvents();
    document.getElementById('evList').innerHTML=(evs.length?evs.slice(0,all?40:6).map(e=>'<div class="ev"><time>'+fmtWhen(e.t,e.kind)+'</time><b>'+P(e.title)+'</b><span>'+P(e.body)+'</span></div>').join(''):'<div class="ev"><span>'+t('Нет событий в выбранных категориях.','No events in the selected categories.')+'</span></div>');
    document.getElementById('evMore').style.display=evs.length>6?'':'none';document.getElementById('evMore').setAttribute('aria-expanded',String(all));
  };
  const note=r=>{const n=document.getElementById('evNote');
    if(!LN())n.textContent=t('Работают в приложении на iPhone и Android. Здесь доступен календарь событий.','Work in the iPhone and Android app. A calendar of events is available here.');
    else if(r&&r.denied)n.textContent=t('Нет разрешения: включите уведомления для Aphelion в настройках телефона.','Permission denied: enable notifications for Aphelion in the phone settings.');
    else if(r&&r.err)n.textContent=t('Не удалось запланировать: ','Could not schedule: ')+r.err;
    else if(!cfg.on)n.textContent=t('Выключены. Включите, чтобы получать напоминания о затмениях, противостояниях и других событиях.','Off. Turn on to get reminders about eclipses, oppositions and other events.');
    else n.textContent=t('Запланировано напоминаний: ','Scheduled reminders: ')+((r&&r.n)||0);};
  const apply=async()=>{save();sync();const r=await schedule();note(r);};
  document.getElementById('evOn').onclick=()=>{cfg.on=!cfg.on;apply();};
  document.getElementById('evLead').onclick=e=>{const b=e.target.closest('button');if(!b)return;cfg.lead=b.dataset.v;apply();};
  sec.querySelectorAll('.tg[data-k]').forEach(b=>b.onclick=()=>{cfg.kinds[b.dataset.k]=cfg.kinds[b.dataset.k]?0:1;apply();});
  document.getElementById('evMore').onclick=()=>{all=!all;sync();};
  show('events');note(null);
  // при каждом запуске пересчитываем расписание (список событий скользит вперёд)
  if(cfg.on)setTimeout(()=>schedule().then(note),4000);
}
if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',()=>setTimeout(build,0));else setTimeout(build,0);
const sl=window.setLang;if(typeof sl==='function')window.setLang=function(l){const r=sl.apply(this,arguments);try{build();}catch(_){}return r;};
window.__evBuild=build;
})();

