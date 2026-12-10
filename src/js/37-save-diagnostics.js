// ===== Сохранение вида, фоновый звук, диагностика =====
(function(){
  const LS={g(k,d){try{const v=localStorage.getItem(k);return v===null?d:v;}catch(e){return d;}},s(k,v){try{localStorage.setItem(k,v);}catch(e){}}};
  const S={save:true};
  // ---- сохранение вида ----
  function snap(){try{LS.s('ss_view',JSON.stringify({f:follow?follow.id:null,x:cam.x,y:cam.y,p:cam.ppa,t:typeof TILT_T==='number'?TILT_T:0}));}catch(e){}}
  setInterval(()=>{if(S.save)snap();},2500);
  addEventListener('pagehide',()=>{if(S.save)snap();});
  document.addEventListener('visibilitychange',()=>{if(document.hidden&&S.save)snap();});
  if(S.save){setTimeout(()=>{try{
    const v=JSON.parse(LS.g('ss_view','null'));if(!v||!isFinite(v.p)||v.p<=0||!isFinite(v.x)||!isFinite(v.y))return;
    if(typeof v.t==='number'&&typeof TILT_T==='number'){TILT_T=v.t;if(typeof tiltUI==='function')tiltUI();}
    const b=v.f&&byId[v.f];
    if(b){follow=b;if(typeof setActive==='function')setActive(b.id);if(typeof renderInfo==='function')renderInfo(b);cam.x=b.pos?b.pos[0]:v.x;cam.y=b.pos?b.pos[1]:v.y;cam.ppa=v.p;}
    else{cam.x=v.x;cam.y=v.y;cam.ppa=v.p;}
  }catch(e){}},400);}
  // ---- диагностика ----
  function diag(){
    const pr=document.createElement('div');pr.style.cssText='position:fixed;left:0;top:0;padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left);visibility:hidden';document.body.appendChild(pr);
    const cs=getComputedStyle(pr),ins=[cs.paddingTop,cs.paddingRight,cs.paddingBottom,cs.paddingLeft].join(' / ');pr.remove();
    let gl='—',ext='';try{const c=document.createElement('canvas'),g=c.getContext('webgl2');if(g){const d=g.getExtension('WEBGL_debug_renderer_info');gl=d?g.getParameter(d.UNMASKED_RENDERER_WEBGL):g.getParameter(g.RENDERER);ext=g.getParameter(g.MAX_TEXTURE_SIZE)+' / float-render:'+!!g.getExtension('EXT_color_buffer_float');}else gl='WebGL2 недоступен';}catch(e){gl='ошибка: '+e.message;}
    const cap=window.Capacitor,plug=cap&&cap.Plugins?Object.keys(cap.Plugins).join(', '):'нет';
    const rows=[['Платформа',(cap&&cap.getPlatform?cap.getPlatform():'web')+(cap&&cap.isNativePlatform&&cap.isNativePlatform()?' (нативное)':'')],['Capacitor-плагины',plug],['User-Agent',navigator.userAgent],['Экран',screen.width+'×'+screen.height+', окно '+innerWidth+'×'+innerHeight+(window.visualViewport?', visual '+Math.round(visualViewport.width)+'×'+Math.round(visualViewport.height):'')],['DPR',devicePixelRatio+', DPRCAP '+(typeof DPRCAP!=='undefined'?DPRCAP:'—')],['Safe area (верх/право/низ/лево)',ins],['Режим',matchMedia('(display-mode: standalone)').matches?'standalone':'браузер'],['Цветовое пространство',matchMedia('(color-gamut: p3)').matches?'P3':'sRGB'],['HDR-дисплей',matchMedia('(dynamic-range: high)').matches?'да':'нет'],['Частота дисплея (измерено)','измеряю…'],['Частота кадров (оценка)',(document.getElementById('fpsbox')&&document.getElementById('fpsbox').textContent)||'включите счётчик FPS'],['GPU',gl],['Текстуры / float',ext],['Память',(()=>{
      // Safari/iOS скрывает объём памяти: даём оценку по размеру экрана iPhone/iPad (диапазон по моделям с таким экраном)
      if(navigator.deviceMemory)return navigator.deviceMemory+' ГБ'+(navigator.deviceMemory>=8?' и больше':'');
      const ua=navigator.userAgent,ios=/iPhone|iPad|iPod/.test(ua)||(/Macintosh/.test(ua)&&navigator.maxTouchPoints>1);
      if(!ios)return '—';
      const a=Math.min(screen.width,screen.height),b=Math.max(screen.width,screen.height),pad=a>=700;
      let r;
      if(pad)r=b>=1366?'8–16':b>=1180?'4–16':'3–8';
      else if(b<=568)r='1–2';
      else if(b<=667)r='2–4';
      else if(b<=736)r='2–3';
      else if(b<=812)r='3–4';
      else if(b<=844)r='4–6';
      else if(b<=852)r='6–8';
      else if(b<=874)r='8';
      else if(b<=896)r='3–4';
      else if(b<=926)r='4–6';
      else if(b<=932)r='6–8';
      else r='8';
      return '≈ '+r+' ГБ (оценка по экрану, точный объём Safari скрывает)';})()],['Ядра',navigator.hardwareConcurrency||'—'],['Касания',navigator.maxTouchPoints+' точек'],['Язык',navigator.language],['Потеряно GL-контекстов',String(window.GLOST||0)],['Журнал ошибок',(window.GERR&&GERR.length)?GERR.join(' | '):'пусто'],['Текстуры 8K в памяти',(typeof TEXHL!=='undefined'?TEXHL.join(','):'')||'нет'],['Память: текстуры (оценка)',(()=>{try{let b=0,n=0;const f=w=>w*(w/2)*4*1.33;for(const k in TEXSIZE){b+=f(TEXSIZE[k]);n++;}for(const k in TEXHS){if(TEXHS[k]&&TEXHS[k].loaded){b+=f(TEXHS[k].width);n++;}}return '≈ '+Math.round(b/1048576)+' МБ видеопамяти · карт: '+n;}catch(e){return '—';}})()],['Память: JS-куча',(()=>{const m=performance.memory;return m?Math.round(m.usedJSHeapSize/1048576)+' из '+Math.round(m.jsHeapSizeLimit/1048576)+' МБ':'браузер не сообщает (Safari)';})()]];
    let ov=document.getElementById('diagov');if(ov)ov.remove();
    ov=document.createElement('div');ov.id='diagov';ov.setAttribute('role','dialog');ov.setAttribute('aria-label','Диагностика');
    const lt=document.documentElement.dataset.theme==='light';ov.style.cssText='position:fixed;inset:0;z-index:9999;background:'+(lt?'#f5f5f7':'#0b0b0e')+';color:'+(lt?'#111':'#f2f2f5')+';overflow:auto;padding:max(16px,env(safe-area-inset-top)) 16px max(16px,env(safe-area-inset-bottom));font:13px/1.5 system-ui,sans-serif';
    const txt=()=>rows.map(r=>r[0]+': '+r[1]).join('\n');
    ov.innerHTML='<div style="max-width:640px;margin:0 auto"><h2 style="margin:0 0 6px;font-size:20px">Диагностика устройства</h2><p style="opacity:.65;margin:0 0 12px">Сделайте скриншот или скопируйте — по этим данным видно, как приложение работает именно на вашем устройстве.</p>'
     +rows.map(r=>'<div style="padding:8px 0;border-bottom:1px solid rgba(128,128,128,.25)"><div style="opacity:.65;font-size:12px">'+r[0]+'</div><div style="word-break:break-word">'+String(r[1]).replace(/</g,'&lt;')+'</div></div>').join('')
     +'<div style="display:flex;gap:8px;margin-top:16px"><button id="dgcp" style="flex:1;min-height:44px;border-radius:12px;border:1px solid rgba(128,128,128,.4);background:transparent;color:inherit;font:inherit">Копировать</button><button id="dgx" style="flex:1;min-height:44px;border-radius:12px;border:0;background:#2f81f7;color:#fff;font:inherit">Закрыть</button></div></div>';
    document.body.appendChild(ov);
    ov.querySelector('#dgx').onclick=()=>ov.remove();
    {let n=0,t0=0;const f=t=>{if(!document.getElementById('diagov'))return;if(!t0)t0=t;if(++n<90){requestAnimationFrame(f);return;}
      const hz=Math.round(1000/((t-t0)/(n-1)));const cells=[...ov.querySelectorAll('div div')].find(e=>e.textContent==='измеряю…');if(cells){cells.textContent='≈ '+hz+' Гц';rows.forEach(r=>{if(r[1]==='измеряю…')r[1]='≈ '+hz+' Гц';});}};requestAnimationFrame(f);}
    ov.querySelector('#dgcp').onclick=()=>{try{navigator.clipboard.writeText(txt()).then(()=>{ov.querySelector('#dgcp').textContent='Скопировано';});}catch(e){}};
  }
  // ---- настройки: порядок разделов, звук в «Музыке», диагностика кнопкой ----
  const setp=$('setp'),musp=$('musp');
  // диагностика — обычная кнопка, не переключатель
  const dg=document.createElement('div');
  dg.innerHTML='<div class="mh">Устройство</div><div class="grp"><button class="navrow" id="sDiag" style="justify-content:space-between"><span class="st"><b>Диагностика устройства</b><i>Безопасные зоны, видеокарта, платформа — для отчёта о работе</i></span></button></div>';
  setp.appendChild(dg);
  $('sDiag').onclick=diag;
  // порядок: Оформление, Графика, Качество, Карта, Вибрации, Универсальный доступ, Устройство
  const secs={};let cur=null;const lead=[];
  [...setp.childNodes].forEach(n=>{
    if(n.nodeType===1&&n.classList.contains('mh')){cur={t:n.textContent,n:[n]};secs[cur.t]=cur;}
    else if(n.nodeType===1&&n.querySelector&&n.querySelector('.mh')&&!n.classList.contains('grp')){const h=n.querySelector('.mh');secs[h.textContent]={t:h.textContent,n:[n]};cur=null;}
    else if(cur)cur.n.push(n);else lead.push(n);});
  ['Оформление','Графика','Качество','Карта','Вибрация интерфейса','Вибрация музыки','Универсальный доступ','Устройство'].forEach(k=>{if(secs[k])secs[k].n.forEach(n=>setp.appendChild(n));});
  Object.keys(secs).forEach(k=>{if(!['Оформление','Графика','Качество','Карта','Вибрация интерфейса','Вибрация музыки','Универсальный доступ','Устройство'].includes(k))secs[k].n.forEach(n=>setp.appendChild(n));});
})();
