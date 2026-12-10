// ===== Автообновление: веб-часть приложения тянется из GitHub и применяется при следующем запуске =====
async function requestOta(url,json,iosHttp){
  if(iosHttp){
    const response=await iosHttp.get({
      url,responseType:'text',connectTimeout:10000,readTimeout:20000,
      headers:{'Cache-Control':'no-cache'}
    });
    if(response.status<200||response.status>=300)throw new Error('HTTP '+response.status);
    if(json)return typeof response.data==='string'?JSON.parse(response.data):response.data;
    if(typeof response.data!=='string')throw new Error('GitHub вернул ответ без HTML');
    return response.data;
  }
  const response=await fetch(url,{cache:'no-store'});
  if(!response.ok)throw new Error('HTTP '+response.status);
  return json?response.json():response.text();
}
const OTA=(function(){
  const URL='https://raw.githubusercontent.com/matveyymer/aphelion/main/www/',V=window.__V|0;
  const cap=window.Capacitor;
  const native=Boolean(cap?.isNativePlatform?.()||window.__TAURI__||window.__TAURI_INTERNALS__);
  const iosHttp=native&&cap?.getPlatform?.()==='ios'?cap.Plugins?.CapacitorHttp:null;
  const ls=(k,d)=>{try{const v=localStorage.getItem(k);return v===null?d:v;}catch(e){return d;}};
  const lset=(k,v)=>{localStorage.setItem(k,v);};
  const o={V,native,auto:ls('aph_auto','1')!=='0',last:+ls('aph_last','0'),msg:'',pending:0,busy:false};
  let cached=null;try{cached=JSON.parse(ls('aph_ota','null'));}catch(e){}
  o.src=cached&&cached.v>=V&&window.__OTA_USED?'загруженная из GitHub':'встроенная';
  o.ver=window.__OTA_USED&&cached?cached.v:V;
  o.skip=+ls('aph_skip','0')||0;o.avail=0;o.notes=null;
  const en=()=>document.documentElement.lang==='en';
  const tx=(ru,e)=>en()?e:ru;
  o.check=async function(manual){
    if(o.busy||o.installing)return;o.busy=true;o.msg=tx('Проверяю GitHub…','Checking GitHub…');o.ui&&o.ui();
    try{
      const ver=await requestOta(URL+'version.json?t='+Date.now(),true,iosHttp);
      if(!Number.isSafeInteger(ver.v)||ver.v<=0)throw new Error('некорректная версия');
      o.last=Date.now();try{lset('aph_last',String(o.last));}catch(e){}
      if(ver.v<=o.ver||o.pending===ver.v){o.avail=0;o.msg=tx('Установлена последняя версия (','You have the latest version (')+o.ver+')';return;}
      o.avail=ver.v;
      try{o.notes=await requestOta(URL+'changelog.json?t='+Date.now(),true,iosHttp);}catch(e){o.notes=null;}
      o.msg=tx('Доступна версия ','Version ')+ver.v+tx('',' is available');
      if(manual||o.skip!==ver.v)o.prompt();
    }catch(e){o.msg=manual?tx('Не удалось проверить · ','Could not check · ')+(e&&e.message||e):'';}
    finally{o.busy=false;o.ui&&o.ui();}
  };
  o.changes=function(){
    const c=o.notes&&typeof o.notes==='object'?o.notes:{},out=[];
    Object.keys(c).map(Number).filter(v=>v>o.ver&&v<=o.avail).sort((a,b)=>b-a).slice(0,3).forEach(v=>{
      const e=c[v],list=Array.isArray(e)?e:((en()?e.en:e.ru)||e.ru||[]);
      for(const t of list)if(typeof t==='string')out.push(t);
    });
    return out.slice(0,10);
  };
  o.install=async function(){
    if(o.installing||!o.avail)return false;o.installing=true;
    const v=o.avail;
    try{
      o.msg=tx('Скачиваю версию ','Downloading version ')+v+'…';o.ui&&o.ui();
      const html=await requestOta(URL+'index.html?t='+Date.now(),false,iosHttp);
      if(html.length<200000||!/^<!doctype html>/i.test(html)||!/<\/html>\s*$/i.test(html))throw new Error(tx('файл обновления повреждён','the update file is damaged'));
      const m=html.match(/window\.__V=(\d+)/);if(!m||+m[1]!==v)throw new Error(tx('версия в файле не совпала','file version mismatch'));
      lset('aph_ota',JSON.stringify({v,html}));
      try{localStorage.removeItem('aph_skip');}catch(e){}
      o.pending=v;o.msg=tx('Версия ','Version ')+v+tx(' установлена. Перезапуск…',' installed. Restarting…');
      setTimeout(()=>location.reload(),350);
      return true;
    }catch(e){
      o.msg=tx('Не удалось обновить · ','Update failed · ')+(e&&e.message||e);return false;
    }finally{o.installing=false;o.ui&&o.ui();}
  };
  o.skipVersion=function(){o.skip=o.avail;try{lset('aph_skip',String(o.avail));}catch(e){}o.ui&&o.ui();};
  o.prompt=function(){
    if(!o.avail)return;
    const wel=document.getElementById('welcome');
    if(wel&&!wel.hidden){setTimeout(o.prompt,5000);return;}
    let d=document.getElementById('updDlg');if(d)d.remove();
    d=document.createElement('div');d.id='updDlg';d.setAttribute('role','dialog');d.setAttribute('aria-modal','true');d.setAttribute('aria-labelledby','updT');
    const list=o.changes();
    const esc=t=>String(t).replace(/[&<>]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;'}[c]));
    d.innerHTML='<div class="ud-card"><div class="ud-t" id="updT">'+tx('Вышла новая версия','A new version is out')+'</div>'
      +'<div class="ud-v">v'+o.ver+' → v'+o.avail+'</div>'
      +'<div class="ud-h">'+tx('Что изменилось','What changed')+'</div>'
      +'<ul class="ud-l">'+(list.length?list.map(t=>'<li>'+esc(t)+'</li>').join(''):'<li>'+tx('Улучшения и исправления.','Improvements and fixes.')+'</li>')+'</ul>'
      +'<div class="ud-m" id="updM" aria-live="polite"></div>'
      +'<div class="ud-b"><button id="updGo" class="ud-p">'+tx('Обновить','Update')+'</button><button id="updSkip" class="ud-s">'+tx('Пропустить','Skip')+'</button></div>'
      +'<div class="ud-n">'+tx('Пропущенное обновление можно установить позже в настройках.','You can install a skipped update later in Settings.')+'</div></div>';
    document.body.appendChild(d);
    const go=d.querySelector('#updGo'),sk=d.querySelector('#updSkip'),msg=d.querySelector('#updM');
    sk.onclick=()=>{o.skipVersion();d.remove();};
    d.addEventListener('keydown',e=>{if(e.key==='Escape'&&!o.installing){o.skipVersion();d.remove();}});
    go.onclick=async()=>{
      go.disabled=sk.disabled=true;msg.textContent=tx('Скачиваю…','Downloading…');
      const ok=await o.install();
      if(!ok){msg.textContent=o.msg;go.disabled=sk.disabled=false;}
    };
    go.focus();
  };
  o.apply=()=>{location.reload();};
  // защита от сбоя: если обновлённая версия успешно проработала 6 секунд, снимаем флаг
  setTimeout(()=>{try{sessionStorage.removeItem('aph_boot');localStorage.removeItem('aph_boot');}catch(e){}},6000);
  function checkWhenDue(){
    if(o.auto&&!document.hidden&&!o.pending&&Date.now()-o.last>6*3600e3)o.check(false);
  }
  if(native){
    setTimeout(checkWhenDue,5000);
    document.addEventListener('visibilitychange',checkWhenDue);
  }
  return o;
})();
window.aphRequestRemote=requestOta;window.OTA=OTA;
(function(){
  const setp=$('setp');if(!setp)return;
  const mh=[...setp.querySelectorAll('.mh')].find(e=>e.textContent==='Карта');
  const w=document.createElement('div');w.className='upd';
  w.innerHTML='<div class="mh">Обновления</div><div class="grp">'
   +'<button class="tg" id="sAuto"><span class="st"><b>Сообщать о новых версиях</b><i>Покажем окно с изменениями: обновить или пропустить</i></span></button>'
   +'<div class="kv2"><span>Версия</span><b id="uVer"></b></div><div class="kv2"><span>Последняя проверка</span><b id="uLast"></b></div>'
   +'<button id="uNew" hidden><span class="st"><b id="uNewT">Обновить</b><i id="uNewI"></i></span></button>'
   +'<button id="uChk"><span class="st"><b>Проверить сейчас</b><i id="uMsg"></i></span></button><button id="uApp" hidden><span class="st"><b>Перезапустить и применить</b><i>Откроется новая версия</i></span></button></div>';
  while(w.firstChild)setp.appendChild(w.firstChild);
  const el=id=>setp.querySelector('#'+id);
  const ui=()=>{
    el('sAuto').classList.toggle('on',OTA.auto);
    el('uVer').textContent='v'+OTA.ver+' · '+OTA.src;
    el('uLast').textContent=OTA.last?new Date(OTA.last).toLocaleString('ru-RU',{day:'numeric',month:'short',hour:'2-digit',minute:'2-digit'}):'ещё не было';
    el('uMsg').textContent=OTA.msg||(OTA.native?'Скачает новую веб-часть из репозитория GitHub':'В браузере обновляется сама страница; автозагрузка работает в приложении iOS/Windows');
    el('uChk').disabled=OTA.busy||OTA.installing;el('uApp').hidden=!OTA.pending;
    const en2=document.documentElement.lang==='en',nw=el('uNew');nw.hidden=!OTA.avail||!!OTA.pending;
    if(OTA.avail){el('uNewT').textContent=(en2?'Update to v':'Обновить до v')+OTA.avail;el('uNewI').textContent=OTA.skip===OTA.avail?(en2?'You skipped this version. You can still install it.':'Вы пропустили эту версию, но можно установить сейчас'):(en2?'See what changed':'Посмотреть, что изменилось');}
  };
  OTA.ui=ui;
  el('sAuto').onclick=()=>{OTA.auto=!OTA.auto;try{localStorage.setItem('aph_auto',OTA.auto?'1':'0');}catch(e){}ui();};
  el('uChk').onclick=()=>OTA.check(true);
  el('uApp').onclick=OTA.apply;
  el('uNew').onclick=()=>OTA.prompt();
  ui();
})();
// запасной отступ под строку состояния в нативной оболочке, если система не сообщила safe-area
(function(){
  try{
    const cap=window.Capacitor&&Capacitor.isNativePlatform&&Capacitor.isNativePlatform();if(!cap)return;
    const t=document.createElement('div');t.style.cssText='position:fixed;top:0;left:0;padding-top:env(safe-area-inset-top,0px);visibility:hidden';document.body.appendChild(t);
    const v=parseFloat(getComputedStyle(t).paddingTop)||0;t.remove();
    if(v<1){const tall=Math.max(innerWidth,innerHeight)/Math.min(innerWidth,innerHeight)>2;document.documentElement.style.setProperty('--sat',(tall?50:20)+'px');}
  }catch(e){}
})();

