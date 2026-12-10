// ===== Оформление (светлая/тёмная тема) и универсальный доступ =====
const A11Y={theme:'auto',rm:false,big:false,hc:false,rt:false};
(function(){
  const q=(m)=>{try{return matchMedia(m).matches;}catch(e){return false;}};
  const get=(k,d)=>{const v=lsGet(k,null);return v===null||v===undefined?d:v;};
  A11Y.theme=get('ss_theme','auto');
  A11Y.rm=get('ss_rm',null)===null?q('(prefers-reduced-motion: reduce)'):get('ss_rm','0')==='1';
  A11Y.hc=get('ss_hc',null)===null?q('(prefers-contrast: more)'):get('ss_hc','0')==='1';
  A11Y.rt=get('ss_rt',null)===null?q('(prefers-reduced-transparency: reduce)'):get('ss_rt','0')==='1';
  A11Y.big=get('ss_big','0')==='1';
  const root=document.documentElement;
  A11Y.apply=function(){
    const light=false; // светлая тема убрана
    if(light)root.setAttribute('data-theme','light');else root.setAttribute('data-theme','dark');
    root.classList.toggle('rm',A11Y.rm);root.classList.toggle('hc',A11Y.hc);root.classList.toggle('rt',A11Y.rt);root.classList.toggle('big',A11Y.big);
    // оформление системных элементов: фон карты всегда тёмный, поэтому статус-бар остаётся со светлым текстом
    try{window.dispatchEvent(new Event('resize'));}catch(e){}
  };
  try{matchMedia('(prefers-color-scheme: light)').addEventListener('change',()=>{if(A11Y.theme==='auto')A11Y.apply();});}catch(e){}
  A11Y.apply();
  // ---- блок настроек ----
  const setp=$('setp');
  const blk=document.createElement('div');
  blk.innerHTML='<div class="mh">Оформление</div><div class="grp"><div class="seg" id="sTheme" role="radiogroup" aria-label="Тема"><button data-v="auto" role="radio">Как в системе</button><button data-v="dark" role="radio">Тёмная</button><button data-v="light" role="radio">Светлая</button></div></div>'
   +'<div class="mh">Универсальный доступ</div><div class="grp">'
   +'<button class="tg" id="sRm"><span class="st"><b>Уменьшить движение</b><i>Мгновенные перелёты камеры, без автоповорота и плавных переходов</i></span></button>'
   +'<button class="tg" id="sBig"><span class="st"><b>Крупный текст</b><i>Увеличивает панели, подписи и списки</i></span></button>'
   +'<button class="tg" id="sHc"><span class="st"><b>Повышенная контрастность</b><i>Непрозрачные панели с чёткими границами</i></span></button>'
   +'<button class="tg" id="sRt"><span class="st"><b>Меньше прозрачности</b><i>Отключает размытие за панелями</i></span></button></div>'
   +'<div class="note">Все кнопки и переключатели имеют описания для VoiceOver и TalkBack, выбранный объект озвучивается. Настройки системы (тёмная тема, уменьшение движения, контрастность и прозрачности) подхватываются автоматически, пока вы не измените их здесь.</div>';
  const mh=[...setp.querySelectorAll('.mh')].find(e=>e.textContent==='Карта');
  while(blk.firstChild)setp.insertBefore(blk.firstChild,mh||null);
  const sync=()=>{
    $('sTheme').querySelectorAll('button').forEach(b=>{const on=b.dataset.v===A11Y.theme;b.classList.toggle('on',on);b.setAttribute('aria-checked',on);});
    for(const [id,k] of [['sRm','rm'],['sBig','big'],['sHc','hc'],['sRt','rt']])$(id).classList.toggle('on',A11Y[k]);
  };
  $('sTheme').onclick=e=>{const b=e.target.closest('button');if(!b)return;A11Y.theme=b.dataset.v;lsSet('ss_theme',A11Y.theme);A11Y.apply();sync();};
  for(const [id,k] of [['sRm','rm'],['sBig','big'],['sHc','hc'],['sRt','rt']])$(id).onclick=()=>{A11Y[k]=!A11Y[k];lsSet('ss_'+k,A11Y[k]?'1':'0');A11Y.apply();sync();};
  sync();
  // ---- подписи для программ чтения с экрана ----
  const lab={dsys:'Вся система',dsea:'Поиск',dmus:'Музыка',dsim:'Симуляции',dset:'Настройки',topsea:'Поиск',menubtn:'Меню',sbtog:'Боковая панель',pp:'Пауза или воспроизведение',auto:'Автоматический режим',now:'Текущее время'};
  for(const id in lab){const e=$(id);if(e&&!e.getAttribute('aria-label'))e.setAttribute('aria-label',lab[id]);}
  document.querySelectorAll('#zoom button').forEach((b,i)=>{if(!b.getAttribute('aria-label'))b.setAttribute('aria-label',b.title||b.textContent.trim()||['Приблизить','Отдалить','Вся система'][i]||'Масштаб');});
  document.querySelectorAll('button:not([aria-label])').forEach(b=>{if(!b.textContent.trim()&&b.title)b.setAttribute('aria-label',b.title);});
  for(const id of ['cap','simcap'])if($(id)){$(id).setAttribute('role','status');$(id).setAttribute('aria-live','polite');}
  document.querySelectorAll('#setp .tg').forEach(b=>b.setAttribute('role','switch'));
  const aria=()=>document.querySelectorAll('#setp .tg').forEach(b=>b.setAttribute('aria-checked',b.classList.contains('on')));
  new MutationObserver(aria).observe(setp,{subtree:true,attributes:true,attributeFilter:['class']});aria();
  // активный раздел дока

  // озвучивание выбранного объекта
  const live=document.createElement('div');live.className='sr';live.setAttribute('aria-live','polite');live.id='srlive';document.body.appendChild(live);
  let lastF=null;
  setInterval(()=>{const f=(typeof follow!=='undefined')?follow:null;if(f===lastF)return;lastF=f;
    live.textContent=f?('Выбрано: '+f.name+'. '+(f.type||'')+(f.P3?'. Расстояние от Солнца '+Math.hypot(f.P3[0],f.P3[1],f.P3[2]).toFixed(2)+' астрономической единицы':'')):'Выбор снят';},400);
})();
// ===== Графика: счётчик FPS, разрешение, лимит кадров, широкий цвет и HDR, свечение =====
const GFX={fps:false,res:0,lim:0,hdr:false,bloom:true,hdrReal:false,simQ:0,tex:0,bg:true,orb:true,lab:true,simScale:1,se:16,sl:0,cool:0,lt:0,acc:0,n:0,ms:16,shown:0};
(function(){
  const g=(k,d)=>{const v=lsGet(k,null);return v===null||v===undefined?d:v;};
  GFX.fps=g('ss_fps','0')==='1';GFX.res=+g('ss_res','0')||0;if(GFX.res>2)GFX.res=2;GFX.lim=+g('ss_lim','0')||0;GFX.hdr=g('ss_hdr','0')==='1';GFX.simQ=+g('ss_sq','0')||0;GFX.tex=+g('ss_tex','0')||0;if(GFX.tex===2)GFX.tex=3;GFX.bg=g('ss_bg','1')!=='0';GFX.orb=g('ss_orb','1')!=='0';GFX.lab=g('ss_lab','1')!=='0';GFX.bloom=g('ss_bloom','1')!=='0';
  const mq=m=>{try{return matchMedia(m).matches;}catch(e){return false;}};
  GFX.hdrDisp=mq('(dynamic-range: high)');GFX.p3=mq('(color-gamut: p3)')||mq('(color-gamut: rec2020)');
  // ---- счётчик ----
  const el=document.createElement('div');el.id='fpsbox';el.hidden=!GFX.fps;el.setAttribute('aria-hidden','true');document.body.appendChild(el);
  const st=document.createElement('style');st.textContent='#fpsbox{position:fixed;z-index:60;right:max(16px,var(--sar));bottom:calc(var(--sab) + 104px);padding:5px 10px;border-radius:12px;background:rgba(0,0,0,.62);color:#7CFFB0;font:600 12px/1.2 ui-monospace,Menlo,monospace;pointer-events:none;font-variant-numeric:tabular-nums;letter-spacing:.02em;border:1px solid rgba(255,255,255,.12)}#fpsbox[hidden]{display:none}#fpsbox.mid{color:#ffd66b}#fpsbox.low{color:#ff7b72}';
  document.head.appendChild(st);
  // тик вызывается в каждом кадре; возвращает true, если кадр нужно пропустить (лимит)
  GFX.skip=function(now){
    if(GFX.lim&&now-GFX.lt<1000/GFX.lim-3)return true;
    const dt=now-GFX.lt;GFX.lt=now;
    if(GFX.fps&&dt>0&&dt<1000){GFX.acc+=dt;GFX.n++;if(GFX.acc>=500){const f=GFX.n*1000/GFX.acc;GFX.ms=GFX.acc/GFX.n;el.textContent=Math.round(f)+' FPS · '+GFX.ms.toFixed(1)+' мс';el.className=f<24?'low':f<45?'mid':'';GFX.acc=0;GFX.n=0;}}
    return false;
  };
  // ---- разрешение ----
  GFX.applyRes=function(){
    DPRCAP=QSAVE?1:(GFX.res||2);slowN=0;ftEma=16;lastW=0;try{resize();}catch(_){}try{if(gl&&simRun)glSize();}catch(_){}
  };
  // ---- широкий цвет P3 и HDR ----
  GFX.hdrCfg=function(cn,c){
    GFX.hdrReal=false;if(!GFX.hdr||!c)return;
    try{c.drawingBufferColorSpace='display-p3';}catch(e){}
    if(GFX.hdrDisp){try{if(cn.configureHighDynamicRange){cn.configureHighDynamicRange({mode:'extended'});if(c.drawingBufferStorage){c.drawingBufferStorage(c.RGBA16F,cn.width,cn.height);GFX.hdrReal=true;}}}catch(e){GFX.hdrReal=false;}}
  };
  GFX.applyHdr=function(){
    try{if(GL){try{GL.drawingBufferColorSpace=GFX.hdr?'display-p3':'srgb';}catch(e){}}}catch(e){}
    document.documentElement.classList.toggle('hdr',GFX.hdr&&GFX.hdrDisp);
    try{if(typeof gl!=='undefined'&&gl){try{gl.drawingBufferColorSpace=GFX.hdr?'display-p3':'srgb';}catch(e){}if(simRun)glSize();}}catch(e){}
  };
  GFX.applyRes();GFX.applyHdr();
  // ---- блок настроек ----
  const setp=$('setp'),blk=document.createElement('div');
  blk.innerHTML='<div class="mh">Графика</div><div class="grp">'
   +'<div class="lbl">Базовые</div><div class="seg" id="sSq"><button data-v="-1">Свои</button><button data-v="1">Быстро</button><button data-v="2">Красиво</button></div>'
   +'<p class="note" id="preNote" style="margin:4px 2px 8px;font-size:12px;opacity:.65"></p>'
   +'<button class="advb" id="sAdvB" aria-controls="gAdv" aria-expanded="false">Тонкая настройка</button>'
   +'<div id="gAdv" hidden>'
   +'<div class="lbl">Разрешение отрисовки</div><div class="seg" id="sRes"><button data-v="0">Авто</button><button data-v="1">1×</button><button data-v="1.5">1.5×</button><button data-v="2">2×</button></div>'
   +'<div class="lbl">Лимит кадров</div><div class="seg" id="sLim"><button data-v="0">Без лимита</button><button data-v="60">60</button><button data-v="30">30</button></div>'
   +'<div class="lbl">Текстуры карты</div><div class="seg" id="sTex"><button data-v="1">Комплект</button><button data-v="4">до 4K</button><button data-v="3">до 16K</button></div><p class="note" id="texNote" style="margin:4px 2px 8px;font-size:12px;opacity:.65"></p>'
   +'<button class="tg" id="sBg"><span class="st"><b>Звёзды, пояса и облако Оорта</b><i>Фон из частиц на карте. Выключите для скорости</i></span></button>'
   +'<button class="tg" id="sOrb"><span class="st"><b>Линии орбит</b><i>Траектории планет и малых тел</i></span></button>'
   +'<button class="tg" id="sLab"><span class="st"><b>Подписи объектов</b><i>Названия рядом с телами</i></span></button>'
   +'<button class="tg" id="sBloom"><span class="st"><b>Свечение</b><i>Мягкое сияние звёзд и дисков в симуляциях</i></span></button>'
   +'<button class="tg" id="sHdr"><span class="st"><b>Широкий цвет и HDR</b><i id="hdrNote"></i></span></button>'
   +'<button class="tg" id="sFps"><span class="st"><b>Счётчик FPS</b><i>Кадры в секунду и время кадра поверх экрана</i></span></button>'
   +'</div></div>';
  const mh=[...setp.querySelectorAll('.mh')].find(e=>e.textContent==='Карта');
  while(blk.firstChild)setp.insertBefore(blk.firstChild,mh||null);
  const st2=document.createElement('style');st2.textContent='#setp .lbl{font:500 13px var(--f-body);color:var(--dim);padding:10px 16px 4px}';document.head.appendChild(st2);
  st2.textContent+='#gAdv>.grp{margin-top:10px}#nasaOpen[hidden]{display:none!important}#setp .advb{display:block;width:100%;text-align:left;background:none;border:0;color:var(--dim);font:500 13px var(--f-body);padding:12px 16px;cursor:pointer}';
  function showAdvanced(open){
    $('gAdv').hidden=!open;
    $('sAdvB').setAttribute('aria-expanded',String(open));
  }
  $('sAdvB').onclick=()=>showAdvanced($('gAdv').hidden);
  $('hdrNote').textContent=GFX.hdrDisp?'Дисплей поддерживает HDR: яркие блики выходят за пределы белого':(GFX.p3?'Дисплей с широким цветом P3: насыщеннее цвета. HDR-яркости на этом экране нет':'Широкий цвет не поддерживается этим экраном');
  GFX.models=false;
  const sync=()=>{
    $('sBg').classList.toggle('on',GFX.bg);$('sOrb').classList.toggle('on',GFX.orb);$('sLab').classList.toggle('on',GFX.lab);
    $('sSq').querySelectorAll('button').forEach(b=>b.classList.toggle('on',+b.dataset.v===GFX.preset));
    $('preNote').textContent={1:'Быстро: карты из комплекта, без свечения и фона из частиц, разрешение 1×. Меньше нагрузка, дольше батарея.',0:'Авто: параметры подбираются под устройство.',2:'Красиво: свечение, широкий цвет и самые детальные текстуры и разрешение, которые тянет устройство.','-1':'Установлены пользовательские параметры графики.'}[GFX.preset]||'';
    for(const id of ['sBg','sOrb','sLab']){$(id).setAttribute('role','switch');$(id).setAttribute('aria-checked',$(id).classList.contains('on'));}
    $('sFps').classList.toggle('on',GFX.fps);$('sBloom').classList.toggle('on',GFX.bloom);$('sHdr').classList.toggle('on',GFX.hdr);
    $('sRes').querySelectorAll('button').forEach(b=>b.classList.toggle('on',+b.dataset.v===GFX.res));
    $('sTex').querySelectorAll('button').forEach(b=>b.classList.toggle('on',+b.dataset.v===GFX.tex));
    $('texNote').textContent=GFX.tex===3?'До 8K при приближении на совместимых устройствах. Для Земли на мощном компьютере — до 16K.':GFX.tex===4?'При приближении — детальные карты до 4K.':GFX.tex===1?'Базовые карты с меньшей нагрузкой на устройство.':'На телефоне — базовые карты. На совместимом компьютере — детальные карты при приближении.';
    $('sLim').querySelectorAll('button').forEach(b=>b.classList.toggle('on',+b.dataset.v===GFX.lim));
    $('sHdr').setAttribute('role','switch');$('sFps').setAttribute('role','switch');$('sBloom').setAttribute('role','switch');
    for(const id of ['sFps','sBloom','sHdr'])$(id).setAttribute('aria-checked',$(id).classList.contains('on'));
  };
  $('sFps').onclick=()=>{GFX.fps=!GFX.fps;lsSet('ss_fps',GFX.fps?'1':'0');el.hidden=!GFX.fps;GFX.acc=0;GFX.n=0;el.textContent='… FPS';sync();};
  $('sTex').onclick=e=>{const b=e.target.closest('button');if(!b)return;custom();GFX.tex=+b.dataset.v;lsSet('ss_tex',String(GFX.tex));if(window.texApply)texApply();sync();};
  $('sRes').onclick=e=>{const b=e.target.closest('button');if(!b)return;custom();GFX.res=+b.dataset.v;lsSet('ss_res',String(GFX.res));GFX.simScale=1;GFX.applyRes();sync();};
  $('sLim').onclick=e=>{const b=e.target.closest('button');if(!b)return;custom();GFX.lim=+b.dataset.v;lsSet('ss_lim',String(GFX.lim));sync();};
  GFX.sync=sync;
  const savedPreset=+g('ss_pre','-1');
  GFX.preset=savedPreset===1||savedPreset===2?savedPreset:-1;
  if(GFX.tex===0){
    GFX.tex=GL&&matchMedia('(pointer:fine)').matches&&innerWidth>=900&&GL.getParameter(GL.MAX_TEXTURE_SIZE)>=8192?4:1;
    lsSet('ss_tex',String(GFX.tex));
  }
  GFX.setPreset=function(v){
    GFX.preset=v===0?-1:v;lsSet('ss_pre',String(GFX.preset));
    const P={0:{res:0,lim:0,bloom:true,bg:true,orb:true,lab:true,hdr:false,simQ:0,tex:1},
             1:{res:1,lim:0,bloom:false,bg:false,orb:true,lab:true,hdr:false,simQ:1,tex:1},
             2:{res:2,lim:0,bloom:true,bg:true,orb:true,lab:true,hdr:GFX.hdrDisp||GFX.p3,simQ:2,tex:3}}[v];
    Object.assign(GFX,P);GFX.simScale=1;
    lsSet('ss_res',String(GFX.res));lsSet('ss_lim','0');lsSet('ss_bloom',GFX.bloom?'1':'0');lsSet('ss_bg',GFX.bg?'1':'0');lsSet('ss_orb','1');lsSet('ss_lab','1');lsSet('ss_hdr',GFX.hdr?'1':'0');lsSet('ss_sq',String(GFX.simQ));lsSet('ss_tex',String(GFX.tex));
    if(window.texApply)texApply();GFX.applyRes();GFX.applyHdr();
  };
  const custom=()=>{GFX.preset=-1;lsSet('ss_pre','-1');};
  $('sSq').onclick=e=>{const b=e.target.closest('button');if(!b)return;const v=+b.dataset.v;if(v<0){custom();showAdvanced(true);}else GFX.setPreset(v);sync();};
  $('sBg').onclick=()=>{custom();GFX.bg=!GFX.bg;lsSet('ss_bg',GFX.bg?'1':'0');sync();};
  $('sOrb').onclick=()=>{custom();GFX.orb=!GFX.orb;lsSet('ss_orb',GFX.orb?'1':'0');sync();};
  $('sLab').onclick=()=>{custom();GFX.lab=!GFX.lab;lsSet('ss_lab',GFX.lab?'1':'0');sync();};
  $('sBloom').onclick=()=>{custom();GFX.bloom=!GFX.bloom;lsSet('ss_bloom',GFX.bloom?'1':'0');sync();};
  $('sHdr').onclick=()=>{custom();GFX.hdr=!GFX.hdr;lsSet('ss_hdr',GFX.hdr?'1':'0');GFX.applyHdr();sync();};
  sync();
})();
