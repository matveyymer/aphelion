// ---- страница «Настройки» ----
const setp=$('setp');
setp.innerHTML='<div class="mtitle">Настройки</div><div class="msub">Оформление, графика и данные приложения</div>'
+'<div class="mh">Вибрация интерфейса</div><div class="grp" id="gHap"><button class="tg" id="sHap"><span class="st"><b>Вибрация</b><i>Отклик при нажатиях и жестах</i></span></button>'
+'<div class="seg" id="sHapI"><button data-v="1">Слабая</button><button data-v="2">Средняя</button><button data-v="3">Сильная</button></div></div>'
+'<div class="mh">Вибрация музыки</div><div class="grp" id="gMhap"><button class="tg" id="sMhap"><span class="st"><b>В такт музыке</b><i>Кики, клэпы и басы отдаются в руку</i></span></button>'
+'<div class="seg" id="sMhi"><button data-v="1">Слабая</button><button data-v="2">Средняя</button><button data-v="3">Сильная</button></div></div>'
+'<div class="note">Вибрацию музыки можно выключить отдельно, не отключая отклик интерфейса. На iPhone в браузере сила имитируется числом тиков, в приложении Aphelion отклик настоящий.</div>'
+'<div class="mh">Карта</div><div class="grp" id="sMap"></div>';
$('sMap').appendChild($('trbtn'));$('trbtn').classList.add('tg');$('trbtn').innerHTML='<span class="st"><b>Следы планет</b><i>Хвосты за движущимися телами</i></span>';
function setUI(){
  $('sHap').classList.toggle('on',HAP);$('gHap').classList.toggle('dis',!HAP);
  $('sMhap').classList.toggle('on',MHAP);$('gMhap').classList.toggle('dis',!MHAP);
  $('sHapI').querySelectorAll('button').forEach(b=>b.classList.toggle('on',+b.dataset.v===HAPI));
  $('sMhi').querySelectorAll('button').forEach(b=>b.classList.toggle('on',+b.dataset.v===MHI));
}
function musSample(){hapFire(MHI+1);setTimeout(()=>hapFire(MHI),170);setTimeout(()=>hapFire(MHI+1),340);setTimeout(()=>hapFire(MHI),510);}
$('sHap').onclick=()=>{HAP=!HAP;lsSet('ss_hap',HAP?'1':'0');setUI();if(HAP)hapFire(HAPI+1);};
$('sMhap').onclick=()=>{MHAP=!MHAP;lsSet('ss_mhap',MHAP?'1':'0');setUI();if(MHAP)musSample();};
$('sHapI').onclick=e=>{const b=e.target.closest('button');if(!b)return;HAPI=+b.dataset.v;lsSet('ss_hapi',HAPI);setUI();hapFire(HAPI);};
$('sMhi').onclick=e=>{const b=e.target.closest('button');if(!b)return;MHI=+b.dataset.v;lsSet('ss_mhi',MHI);setUI();musSample();};
setUI();

// компьютер: клик вне выпадающего поиска закрывает его
document.addEventListener('pointerdown',e=>{});

// ---- экранная клавиатура: страница не уезжает, поиск поднимается над клавиатурой ----
(function(){
  try{const m=document.querySelector('meta[name=viewport]');if(m&&!/interactive-widget/.test(m.content))m.content+=',interactive-widget=overlays-content';}catch(_){}
  const vv=window.visualViewport;if(!vv)return;
  const root=document.documentElement;
  const upd=()=>{
    const k=Math.max(0,Math.round(innerHeight-vv.height)),on=k>80;
    // iOS сдвигает видимую область вверх (offsetTop): возвращаем страницу на место обратным сдвигом
    root.style.setProperty('--kb',(on?k:0)+'px');root.style.setProperty('--vt',(on?Math.max(0,Math.round(vv.offsetTop)):0)+'px');
    document.body.classList.toggle('kb',on);
    if(on&&(scrollY||document.scrollingElement.scrollTop))scrollTo(0,0);
  };
  vv.addEventListener('resize',upd);vv.addEventListener('scroll',upd);
  addEventListener('scroll',()=>{if(document.body.classList.contains('kb'))scrollTo(0,0);},{passive:true});
  document.addEventListener('focusout',()=>setTimeout(upd,120));upd();
})();

// ---- Нативная оболочка (Capacitor): контент под статус-баром и «островом», безопасные зоны для iOS и Android ----
(function(){
  const C=window.Capacitor;if(!C||!C.isNativePlatform||!C.isNativePlatform())return;
  const P=C.Plugins||{},plat=C.getPlatform&&C.getPlatform();
  const call=(pl,m,a)=>{try{const p=P[pl];if(p&&p[m])return p[m](a);}catch(e){}};
  call('StatusBar','show',{});call('StatusBar','setOverlaysWebView',{overlay:true});call('StatusBar','setStyle',{style:'DARK'});call('StatusBar','setBackgroundColor',{color:'#00000000'});
  call('SystemBars','setStyle',{style:'DARK'});
  if(plat==='android'){
    // если WebView не отдал отступы, измеряем и подставляем запасные значения (статус-бар ≈ 28 dp, жестовая панель ≈ 16 dp)
    setTimeout(()=>{
      const pr=document.createElement('div');pr.style.cssText='position:fixed;left:0;top:0;width:1px;height:var(--sat);visibility:hidden;pointer-events:none';document.body.appendChild(pr);
      const pb=document.createElement('div');pb.style.cssText='position:fixed;left:0;bottom:0;width:1px;height:var(--sab);visibility:hidden;pointer-events:none';document.body.appendChild(pb);
      if(pr.offsetHeight<1)document.documentElement.style.setProperty('--safe-area-inset-top','28px');
      if(pb.offsetHeight<1)document.documentElement.style.setProperty('--safe-area-inset-bottom','16px');
      pr.remove();pb.remove();
    },600);
  }
})();

// ---- ощущение нативного приложения: без масштабирования щипком и двойным касанием, без меню долгого нажатия ----
(function(){
  const stop=e=>e.preventDefault();
  for(const n of ['gesturestart','gesturechange','gestureend'])document.addEventListener(n,stop,{passive:false});
  document.addEventListener('contextmenu',e=>{if(!/^(INPUT|TEXTAREA)$/.test(e.target.tagName))e.preventDefault();});
  {let lt=0;document.addEventListener('touchend',e=>{const t=Date.now();if(t-lt<350&&!/^(INPUT|TEXTAREA|SELECT)$/.test(e.target.tagName))e.preventDefault();lt=t;},{passive:false});}
  document.addEventListener('dblclick',e=>{if(!/^(INPUT|TEXTAREA)$/.test(e.target.tagName))e.preventDefault();});
  document.addEventListener('selectstart',e=>{if(!/^(INPUT|TEXTAREA)$/.test(e.target.tagName))e.preventDefault();});
})();
