// ===== Языки: русский, English, Қазақша; приветственный экран =====
const I18N={en:{"Свои": "Custom", "Солнечная система": "Solar System", "Система": "System", "Поиск": "Search", "Меню": "Menu", "Экскурсия": "Tour", "Наклон": "Tilt", "Вид сбоку": "Side view", "Вид сверху": "Top view", "Следы": "Trails", "Сравнение размеров": "Size comparison", "Скрыть интерфейс": "Hide interface", "Показать интерфейс": "Show interface", "Вся система": "Whole system", "Вся система (Home)": "Whole system (Home)", "Поиск ( / )": "Search ( / )", "Музыка (M)": "Music (M)", "Симуляция (B)": "Simulation (B)", "Музыка": "Music", "Симуляция": "Simulation", "Настройки": "Settings", "Боковая панель": "Sidebar", "К облаку Оорта": "To the Oort cloud", "К α Центавра": "To α Centauri", "Читать в Википедии": "Read on Wikipedia", "Закрыть": "Close", "О звезде": "About the star", "О планете": "About the planet", "ⓘ О планете": "ⓘ About the planet", "О карликовой планете": "About the dwarf planet", "О спутнике": "About the moon", "Об экзопланете": "About the exoplanet", "О комете": "About the comet", "О зонде": "About the probe", "Об аппарате": "About the spacecraft", "О телескопе": "About the telescope", "О теле": "About the body", "Вокруг": "Orbits", "Расстояние от центра": "Distance from center", "Период обращения": "Orbital period", "Масса": "Mass", "Температура (расчёт)": "Temperature (calculated)", "Положение": "Position", "От Земли": "From Earth", "От Солнца": "From the Sun", "Свет идёт": "Light travels", "Сигнал до Земли": "Signal to Earth", "Модель": "Model", "Наклон орбиты": "Orbital inclination", "Ближе всего": "Closest", "Дальше всего": "Farthest", "Период": "Period", "Диаметр": "Diameter", "Сутки": "Day length", "Спутники": "Moons", "★ В закладках": "★ Bookmarked", "☆ В закладки": "☆ Bookmark", "Поиск по телам": "Search bodies", "Ничего не найдено": "Nothing found", "Закладки": "Bookmarks", "Звёзды": "Stars", "Оформление, графика, звук и карта": "Appearance, graphics, sound and map", "Вибрация интерфейса": "Interface haptics", "Вибрация": "Haptics", "Отклик при нажатиях и жестах": "Feedback on taps and gestures", "Слабая": "Light", "Средняя": "Medium", "Сильная": "Strong", "Вибрация музыки": "Music haptics", "В такт музыке": "In time with music", "Кики, клэпы и басы отдаются в руку": "Kicks, claps and bass are felt in your hand", "Карта": "Map", "Следы планет": "Planet trails", "Хвосты за движущимися телами": "Tails behind moving bodies", "Оформление": "Appearance", "Тема": "Theme", "Как в системе": "System", "Тёмная": "Dark", "Светлая": "Light", "Универсальный доступ": "Accessibility", "Уменьшить движение": "Reduce motion", "Мгновенные перелёты камеры, без автоповорота и плавных переходов": "Instant camera moves, no auto-rotation or smooth transitions", "Крупный текст": "Large text", "Увеличивает панели, подписи и списки": "Enlarges panels, labels and lists", "Повышенная контрастность": "High contrast", "Непрозрачные панели с чёткими границами": "Opaque panels with clear borders", "Меньше прозрачности": "Reduce transparency", "Отключает размытие за панелями": "Turns off blur behind panels", "Графика": "Graphics", "Пресет графики": "Graphics preset", "Авто": "Auto", "Быстро": "Fast", "Красиво": "Beautiful", "Счётчик FPS": "FPS counter", "Кадры в секунду и время кадра поверх экрана": "Frames per second and frame time over the screen", "Текстуры планет": "Planet textures", "Стандарт": "Standard", "Максимум (8K)": "Maximum (8K)", "Разрешение отрисовки": "Render resolution", "Макс.": "Max", "Лимит кадров": "Frame limit", "Без лимита": "Unlimited", "Звёзды, пояса и облако Оорта": "Stars, belts and the Oort cloud", "Фон из частиц на карте. Выключите для скорости": "Particle background on the map. Turn off for speed", "Линии орбит": "Orbit lines", "Траектории планет и малых тел": "Paths of planets and small bodies", "Подписи объектов": "Object labels", "Названия рядом с телами": "Names next to bodies", "Свечение": "Glow", "Мягкое сияние звёзд и дисков в симуляциях": "Soft glow of stars and discs in simulations", "Широкий цвет и HDR": "Wide color and HDR", "Качество": "Quality", "Устройство": "Device", "Диагностика": "Diagnostics", "Диагностика устройства": "Device diagnostics", "Безопасные зоны, видеокарта, платформа — для отчёта о работе": "Safe areas, GPU, platform: for a bug report", "Копировать": "Copy", "Скопировано": "Copied", "Космический фон": "Cosmic ambience", "Тихий неспешный звук": "Quiet, slow sound", "Звуковой фон": "Sound background", "Язык": "Language", "Заново": "Restart", "Пауза": "Pause", "Играть": "Play", "Стоп": "Stop", "Скорость": "Speed", "Вращение": "Rotation", "Большой взрыв": "Big Bang", "Столкновение галактик": "Galaxy collision", "Рождение системы": "Birth of the system", "Чёрная дыра": "Black hole", "Млечный Путь": "Milky Way", "Конструктор трека": "Track builder", "Темп": "Tempo", "Случайно": "Random", "Секвенсор": "Sequencer", "Такт 1": "Bar 1", "Такт 2": "Bar 2", "Очистить": "Clear", "Заготовки": "Presets", "Драмкит": "Drum kit", "Кик": "Kick", "Снейр": "Snare", "Клэп": "Clap", "Хэт": "Hat", "Откр. хэт": "Open hat", "Краш": "Crash", "Том": "Tom", "808 бас": "808 bass", "Клэпы": "Claps", "Хай-хэты": "Hi-hats", "Басы": "Basses", "Мелодия": "Melody", "Пады": "Pads", "▶ Играть": "▶ Play", "❚❚ Стоп": "❚❚ Stop", "Акустика": "Acoustic", "Лоу-фай": "Lo-fi", "Трэп": "Trap", "Хаус": "House", "Рок": "Rock", "Электро": "Electro", "Фоновая музыка для просмотра системы": "Background music for exploring the system", "Сейчас играет:": "Now playing:", "На паузе:": "Paused:", "Эмбиент": "Ambient", "Ритм": "Rhythm", "Фортепиано": "Piano", "Солнце": "Sun", "Меркурий": "Mercury", "Венера": "Venus", "Земля": "Earth", "Земля и Луна": "Earth and Moon", "Луна": "Moon", "Марс": "Mars", "Юпитер": "Jupiter", "Сатурн": "Saturn", "Уран": "Uranus", "Нептун": "Neptune", "Плутон": "Pluto", "Церера": "Ceres", "Эрида": "Eris", "Макемаке": "Makemake", "Хаумеа": "Haumea", "Фобос": "Phobos", "Деймос": "Deimos", "Ио": "Io", "Европа": "Europa", "Ганимед": "Ganymede", "Каллисто": "Callisto", "Титан": "Titan", "Энцелад": "Enceladus", "Тритон": "Triton", "Харон": "Charon", "Вояджер-1": "Voyager 1", "Вояджер-2": "Voyager 2", "Альфа Центавра": "Alpha Centauri", "Проксима Центавра": "Proxima Centauri", "Облако Оорта": "Oort cloud", "Приветствие": "Welcome", "Добро пожаловать": "Welcome", "Живая модель Солнечной системы, чужих звёзд и Галактики": "A living model of the Solar System, other stars and the Galaxy", "Выберите язык": "Choose your language", "Выберите, как приложению рисовать космос. Это можно изменить в настройках": "Choose how the app draws space. You can change this later in Settings", "Подберёт качество под устройство": "Matches quality to your device", "Плавно и экономно, без свечения и фона": "Smooth and light, no glow or background", "Максимум деталей, 8K-текстуры, свечение": "Maximum detail, 8K textures, glow", "Звук и отклик": "Sound and haptics", "Включите то, что хотите. Всё меняется позже в настройках": "Turn on what you like. Everything can be changed later in Settings", "Далее": "Next", "Назад": "Back", "Пропустить": "Skip", "Начать": "Start", "Готово": "Done", "Всё готово": "All set", "Колесо или щипок — масштаб, перетаскивание — сдвиг. Нажмите на планету, чтобы узнать о ней больше": "Scroll or pinch to zoom, drag to pan. Tap a planet to learn more", "Космический фон: тихий звук": "Cosmic ambience: quiet sound"}};
Object.assign(I18N.en,{'Качество':'Quality','Тонкая настройка':'Fine tuning','Комплект':'Bundled','до 4K':'Up to 4K','до 16K':'Up to 16K','Текстуры планет':'Planet textures','Разрешение отрисовки':'Render resolution','Лимит кадров':'Frame limit',
'Быстро: карты из комплекта, без свечения и фона из частиц, разрешение 1×. Меньше нагрузка, дольше батарея.':'Fast: bundled maps, no glow or particle background, 1× resolution. Lighter load, longer battery.',
'Авто: параметры подбираются под устройство.':'Auto: settings are matched to your device.',
'Красиво: свечение, широкий цвет и самые детальные текстуры и разрешение, которые тянет устройство.':'Beautiful: glow, wide color and the most detailed textures and resolution your device can handle.',
'Установлены пользовательские параметры графики.':'Custom graphics settings are active.',
'До 8K при приближении на совместимых устройствах. Для Земли на мощном компьютере — до 16K.':'Up to 8K when zoomed in on supported devices. Earth can reach 16K on a high-end computer.',
'При приближении — детальные карты до 4K.':'Detailed maps up to 4K when zoomed in.',
'Базовые карты с меньшей нагрузкой на устройство.':'Base maps with lower graphics load.',
'На телефоне — базовые карты. На совместимом компьютере — детальные карты при приближении.':'Base maps on phones. Detailed maps when zoomed in on supported computers.'});
Object.assign(I18N.en,{'Быстро':'Fast','Красиво':'Beautiful','Макс. 8K':'Max 8K','Бас, мелодия и пады':'Bass, melody and pads','Такт 3':'Bar 3','Такт 4':'Bar 4','Добавить такт':'Add bar'});
let LANG='ru';try{LANG=localStorage.getItem('ss_lang')||'';}catch(_){}
if(!I18N[LANG]&&LANG!=='ru'){const nl=(navigator.language||'ru').slice(0,2);LANG=(nl==='ru'||nl==='uk'||nl==='be'||nl==='kk')?'ru':'en';}
const LOCS={ru:'ru-RU',en:'en-US'};
const UNITR={en:[[/([0-9]+),([0-9]+) массы Земли/g,'$1.$2 Earth masses'],[/(\d) ч (?=\d)/g,'$1 h '],[/(\d) мин (?=\d)/g,'$1 min '],[/(\d) с(?= |$)/g,'$1 s'],[/(\d) мс(?= |$)/g,'$1 ms'],[/ млрд км/g,' bn km'],[/ млн км/g,' M km'],[/ а\.е\./g,' AU'],[/ св\. года/g,' ly'],[/ св\. лет/g,' ly'],[/ млн лет/g,' Myr'],[/(\d) км/g,'$1 km'],[/ сут$/g,' d'],[/(\d) ч$/g,'$1 h'],[/(\d) мин$/g,'$1 min'],[/ лет$/g,' yr'],[/ д\/с$/g,' d/s'],[/ ч\/с$/g,' h/s'],[/ мин\/с$/g,' min/s'],[/ л\/с$/g,' yr/s'],[/ звёзд/g,' stars'],[/ шт\./g,' pcs']],
};
function TR(s){
  if(LANG==='ru'||typeof s!=='string'||!s)return s;
  const d=I18N[LANG];if(!d)return s;
  const t=s.trim();if(!t)return s;
  if(d[t]!==undefined)return s.replace(t,d[t]);
  let o=s;const u=UNITR[LANG];if(u)for(const [re,rp] of u)o=o.replace(re,rp);
  return o;
}
// даты и числа идут в выбранной локали
(function(){
  const nf=Number.prototype.toLocaleString,df=Date.prototype.toLocaleDateString,tf=Date.prototype.toLocaleTimeString;
  const fix=l=>(l==='ru-RU'&&LANG!=='ru')?LOCS[LANG]:l;
  Number.prototype.toLocaleString=function(l,o){return nf.call(this,fix(l),o);};
  Date.prototype.toLocaleDateString=function(l,o){return df.call(this,fix(l),o);};
  Date.prototype.toLocaleTimeString=function(l,o){return tf.call(this,fix(l),o);};
})();
(function(){
  const attrs=['title','aria-label','placeholder'];
  const walkNode=n=>{
    if(n.nodeType===3){const v=n.nodeValue;if(n.__tr===v)return;const o=TR(v);n.__ru=v;if(o!==v){n.__tr=o;n.nodeValue=o;}else n.__tr=undefined;}
    else if(n.nodeType===1){
      const tg=n.tagName;if(tg==='SCRIPT'||tg==='STYLE'||tg==='CANVAS')return;
      for(const a of attrs){if(n.hasAttribute&&n.hasAttribute(a)){const v=n.getAttribute(a),k='__ru_'+a;if(n[k]===undefined||n['__tr_'+a]!==v){n[k]=v;}const o=TR(n[k]);if(o!==v){n['__tr_'+a]=o;n.setAttribute(a,o);}}}
      for(let c=n.firstChild;c;c=c.nextSibling)walkNode(c);
    }
  };
  const restore=n=>{
    if(n.nodeType===3){if(n.__ru!==undefined&&n.__tr!==undefined&&n.nodeValue===n.__tr){n.nodeValue=n.__ru;n.__tr=undefined;}}
    else if(n.nodeType===1){for(const a of attrs){const k='__ru_'+a;if(n[k]!==undefined&&n.getAttribute&&n.getAttribute(a)===n['__tr_'+a])n.setAttribute(a,n[k]);}for(let c=n.firstChild;c;c=c.nextSibling)restore(c);}
  };
  let busy=false,pend=false;
  const run=()=>{pend=false;if(LANG==='ru')return;busy=true;try{walkNode(document.body);}finally{busy=false;}};
  const mo=new MutationObserver(ms=>{if(LANG==='ru')return;
    for(const m of ms){
      if(m.type==='characterData'){walkNode(m.target);}
      else if(m.type==='childList'){m.addedNodes.forEach(walkNode);}
      else if(m.type==='attributes'){walkNode(m.target);}
    }});
  window.setLang=function(l){
    LANG=I18N[l]?l:'ru';try{localStorage.setItem('ss_lang',LANG);}catch(_){}
    document.documentElement.lang=LANG==='ru'?'ru':LANG;
    mo.disconnect();
    if(LANG==='ru')restore(document.body);else walkNode(document.body);
    mo.observe(document.body,{childList:true,subtree:true,characterData:true});
    
    try{if(typeof setUI==='function')setUI();}catch(_){}
    document.querySelectorAll('#sLang button').forEach(b=>b.classList.toggle('on',b.dataset.v===LANG));
    document.querySelectorAll('#wlang button').forEach(b=>b.classList.toggle('on',b.dataset.v===LANG));
  };
  addEventListener('DOMContentLoaded',()=>{});
  setTimeout(()=>window.setLang(LANG),0);
})();
// ---- выбор языка в настройках ----
(function(){
  const setp=$('setp');if(!setp)return;
  const w=document.createElement('div');w.id='langw';
  w.innerHTML='<div class="mh">Язык</div><div class="grp"><div class="seg" id="sLang"><button data-v="ru">Русский</button><button data-v="en">English</button></div></div>';
  const put=()=>{if(setp.firstElementChild!==w){const sub=setp.querySelector('.msub');if(sub&&sub.nextSibling!==w)sub.after(w);}};
  new MutationObserver(put).observe(setp,{childList:true});put();
  w.addEventListener('click',e=>{const b=e.target.closest('#sLang button');if(b)window.setLang(b.dataset.v);});
  document.querySelectorAll('#sLang button').forEach(b=>b.classList.toggle('on',b.dataset.v===LANG));
})();
// ---- приветственный экран: язык, графика, звук и вибрация, подсказки (только при первом запуске) ----
Object.assign(I18N.en,{
 'Живая модель Солнечной системы, чужих звёзд и Галактики':'A living model of the Solar System, other stars and the Galaxy',
 'Выберите язык':'Choose your language','Язык можно сменить позже в настройках':'You can change the language later in Settings',
 'Графика':'Graphics','Выберите, как приложению рисовать космос':'Choose how the app should draw space','Это можно изменить в настройках':'You can change this in Settings',
 'Подберёт качество под устройство':'Matches quality to your device','Плавно и экономно, без свечения и фона':'Smooth and light, no glow or background','Максимум деталей и свечение, на компьютере 8K-текстуры':'Maximum detail and glow, 8K textures on desktop',
 'Звук и отклик':'Sound and feedback','Включите то, что хотите. Всё меняется позже в настройках':'Turn on what you like. Everything can be changed later in Settings',
 'Вибрация интерфейса':'Interface vibration','Отклик при нажатиях и жестах':'Feedback on taps and gestures','Вибрация музыки':'Music vibration','Кики, клэпы и басы отдаются в руку':'Kicks, claps and bass you can feel in your hand',
 'Всё готово':'All set','Вот что можно делать':'Here is what you can do',
 'Масштаб и сдвиг':'Zoom and pan','Щипок или колесо — масштаб, перетаскивание — сдвиг':'Pinch or wheel to zoom, drag to pan',
 'Нажмите на объект':'Tap an object','Планета, спутник, звезда или аппарат — карточка с данными и снимками':'A planet, moon, star or spacecraft opens a card with data and images',
 'От Солнца до пульсара':'From the Sun to a pulsar','Карта доходит до ближайших звёзд и пульсара, а ещё есть симуляции и музыка':'The map reaches the nearest stars and a pulsar, plus simulations and music',
 'Шаг':'Step','из':'of'});
(function(){
  let seen='0';try{seen=localStorage.getItem('ss_welcome')||'0';}catch(_){}
  const css=document.createElement('style');css.textContent=`
#welcome{position:fixed;inset:0;z-index:2000;background:#000;color:#f2f4f8;display:flex;flex-direction:column;box-sizing:border-box;overflow:hidden;
 padding:calc(var(--sat,0px) + 18px) max(22px,env(safe-area-inset-right,0px)) calc(var(--sab,0px) + 22px) max(22px,env(safe-area-inset-left,0px));font-family:var(--f-body,system-ui,sans-serif)}
@keyframes wup{from{opacity:0;transform:translateY(14px)}to{opacity:1;transform:none}}
@keyframes wspin{to{transform:rotate(360deg)}}
#welcome .wtop{width:min(520px,100%);margin:0 auto;display:flex;align-items:center;gap:12px;min-height:44px}
#welcome .wback{flex:none;width:44px;height:44px;border-radius:50%!important;border:0;background:var(--fill2,rgba(255,255,255,.1));color:inherit;display:grid;place-items:center;padding:0}
#welcome .wback.off{visibility:hidden;pointer-events:none}
#welcome .wprog{flex:1;display:flex;gap:6px}
#welcome .wprog i{flex:1;height:4px;border-radius:2px;background:rgba(255,255,255,.14);overflow:hidden;position:relative}
#welcome .wprog i::after{content:"";position:absolute;inset:0;background:var(--tint,#64d2ff);transform:scaleX(0);transform-origin:left;transition:transform .45s cubic-bezier(.2,.8,.2,1)}
#welcome .wprog i.on::after,#welcome .wprog i.done::after{transform:none}
#welcome .wskip{flex:none;width:96px;text-align:right;border:0;background:transparent;color:#9aa3b2;font:500 15px var(--f-body,system-ui);padding:0}
#welcome .wbody{flex:1;min-height:0;overflow-y:auto;scrollbar-width:none;width:min(520px,100%);margin:0 auto;display:flex;flex-direction:column;justify-content:center;gap:14px;padding:12px 0}
#welcome .wbody::-webkit-scrollbar{display:none}
#welcome .wbody>*{animation:wup .5s cubic-bezier(.2,.8,.2,1) both}
#welcome .wbody>*:nth-child(2){animation-delay:.05s}#welcome .wbody>*:nth-child(3){animation-delay:.1s}#welcome .wbody>*:nth-child(4){animation-delay:.15s}
#welcome h1{font:700 34px/1.1 var(--f-body,system-ui);letter-spacing:-.02em;margin:0}
#welcome p{margin:0;color:#aab2c0;font:400 16px/1.45 var(--f-body,system-ui)}
#welcome .whero{position:relative;width:132px;height:132px;margin:0 auto 6px;display:grid;place-items:center}
#welcome .whero .o{position:absolute;inset:0;border-radius:50%;border:1px solid rgba(255,255,255,.16);animation:wspin 24s linear infinite}
#welcome .whero .o.b{inset:16px;animation-duration:15s;animation-direction:reverse}
#welcome .whero .o::after{content:"";position:absolute;top:-4px;left:50%;width:8px;height:8px;margin-left:-4px;border-radius:50%;background:var(--tint,#64d2ff);box-shadow:0 0 12px var(--tint,#64d2ff)}
#welcome .whero .o.b::after{background:#ffd9a0;box-shadow:0 0 10px #ffd9a0;width:6px;height:6px;margin-left:-3px;top:-3px}
#welcome .wlogo{width:64px;height:64px;border-radius:22%;background:url(data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAMAAAADACAIAAADdvvtQAAAQAElEQVR4AexdCXwUxfLuBoIi96EERECEgIooR0QQeCAQQH2AJBxyC2K4VO5TLpHDhxwKMYSoDzAoN1GCCAQQ5JbDBHhA/Am+h8Q/oCCHXAL5f9W1mUyW7OxustldSM+vU6mt6emu/uab6uqeJeR6+OFyZcqU56J1jYO7HMglpRSph5RaJyyk1Di4ikOulJQU1NVSI5A5BCgC4UopJUshUgydLSy1XePACLA0+EARyMwYIWxM4nqG1HZGSeNgh0MuAS6lIOoIcEXrUmocCAHXcSACSZq/hFSJo9S6xsEdDhCBUmMPAhCxD79SKLG21nEWFSGpqq6fYzGkHIiIYPshNrDKiLCOWS5VsTEm9aOuz0jkXBxoFWbihwrfChPMZdoOJDQOAAHFEQ4cgWjlhUocdUxS2zniahwc4mCLQOAXeAOJqAOpdY2DixxIi0DMG2HaB9K6xsQpB2yrMKn3PxBzUvR+GK0GVOzhOYukNTeIQKqGsQ+Ea7JV1+0LHPcM5kSgFKId3VcMTOsaAbcQAIEUfYRZcgQyW1jXdo0DI8CS+AACYe8HnyERgCChczRiHVLbgYnGAQhkgEPaKgw0QfYk1CpMqIxSaF3j4IwD2AcSQEnldFiDEMugs4UlWCWltiMqa3yAgD0OiEAgEHZaMZ9BIkahhs0iiH3aLoTGQSGQIQ7IgcAYG7MEYk4KGEMWpfuVnbxCKEREVL5pP1P8AQcikLordD/gkNaBgMYBK3kXcSACoTYg01IjkAkEQCCKhJi7FOO0TrM20MATBakxcYoDCEQrLEFZEthj6EIIQ9d2QkDlXgYmQmh8iDMCq7A70YGFMlZglB41bQcCxlrV0A1WwZLjcEvbB0LEFnTYYjhHb5ZkFtpO/ABKjIlZ5mR8EIFo+Cp7wrN1T+p6XIiLuLPZggNFILAHz5Oaragn1pUUStKTZ9RRFm2neGxggptj6DkNH4pAasyECIAwdDMi2o6nC8hoHO7EAaswijpCZdQCMzyFm2yJdWCkbl/ccziDQEQZMEc9YVrnSKxxcBUHEEiAPYKeDKCWbkWq7YjYgg5CRukaH8xOhIbBDSaQvVUIICVEBqzSdgMrITQ+QjKBXI1XincCUhKRwMR7W6fR4UePFwg4woFWYTinMlw8W1B1Tq1xcIMD6faBEFfAJCUpJmkdeY9CQyipMckAB0QgxkVLjUBmEEAOxBHbTiK/sbNgdoNF2zUOjADLFBAInMAHYp8pV0KSrO3AROPA3HCIAwhENYRtRSoUhzjSaF3j4JwDTCBGCizDBZCIPZCkI4sUwqYztwQdur4NEwf45CB8mECI1eAFeGMvsfpQvNF2ewTwGchofLAKIyiwYscv9TzxHoCdJG6l1kFF46y2Mxo5F4e0fSAgIdP9fVdiiVShWmq7xoH+gpSQd+CACETzV2rs0TrHEo2DqzggB7JlfIpDWtcIuIcACASuITDhmSMpBEkpSWpdSo0DISAlyQz5AAIJrCboh5NkQXxS0Yhs9KPthAkyQiBDeIh0e2aetQt1LzgGsO7v7TOBwC+4ywU6kILER5ZQUKBru8YBCHCx8YEJBGawFZJ1s4QRxWxhHUYU1s0SRhSzhXUYUVg3SxhRzBbWYURh3SxhRDFbWIcRhXWzhBHFbGEdRhTWzRJGFLOFdRhRWDdLGFHMFtZhRGHdLGFEMVtYhxGFdbOEEcVsYR1GFNbNEkYUs4V1GFFYN0sYUcwW1mFEYd0sYUSxWWgVRp/UR565eMrSusbBFQ5gHwgzrqAkSUBqXeCQ6fa9NCaAxCE3KAJJ2iOiEATGaR1oaRyAgIs4cAQCe/Cc0UpeXal1QkCo1ZakaKTxccgNikBACqtHRgrS0LUdaPATZWACi6H7Ez42xhu+ec3PtFWYQsq268A6vBH4UckkW1jCpu1AQOMAPjCBFBo2gfW9TUv/S9sZD41DOhzuJBDme65hJ7WdAdE4pMOBcyDMXGRFRMIvNWXBQkhp3V1MHnroweefr/vKK61ff73n8OHDpk17/7PPPomNXblt25YjRw6dOfMbys8/JyUk7Idl7do1MTELpk6d0q9f39atWz355BN3Hf62VZhUgVmqFYfUujs4VK1atV27tuPHj1269MukpCOHDiWuWrUiKipy8uT3Bg8e2K1b15dffqlu3TpBQUHFixcHP1AKFixYqlQpWGrWrBESEtKjR/dx48bMmzd38+aNx479Jzp6bufOnUBEcNf/7wVFIKnwwsCUx5zPUwTS9gwxKVq0aJcunT/6aNbmzfEIJ5s2bYiImN23b59GjRoWKVIEl2SloHGEohkzPjh8+OAXX8QgkqE1f74vtggk0u15mNlDfMqISTnOHhgY+MYbvTAZHTlyaPr0aR06tEfsEdl5NG3aBJHs4MEfe/R4LXfu3OjKxCRP4Z/VdmwRCCtSZgkkHIVkX7X90UfLDxjwdnz8t4mJByZNmojJKFeuO1cewCy7SsmSJd9/f8revbtDQpr64X0hLMAVjF5LMwLIZ5ECb926effunaNHj3z66acBkQ/Lww8/HBOzELk2fDD76XOdCASfdGEE8ufP37Nnj++//27z5o1DhgyqUqUK2/1BIvwg146MjODpzB9cgg+aQACByuOPV0Fmg9R16tTJfsUbcs70ExYWOnv2hyaDj1XKgZQLvOtDEnkPLBwb73k9b9687dqFYT9m69bvunbtkj//Axi7n5e2bcPgKpz0h3uUtgqDQwiSyifaCLrn9dKlS7/77niscSIi5tSqVRPDv4sK0vmyZcv6wz2iCJTqh3n1fi/rgYElscuHvWBs3hQrViy7eZOcnLx377716zfExCyaPn3GtGnTIyI+nj9/wZIly9as+Wbz5u+OHDnqrg/3338/lmZ42n1372j9D7cRgZgrOUIWLlx4woRxe/fu6dXrdQze4yUhIXHx4iVjx44PDW37/PMNgoKqlChR8umnqzdv/mKnTp0HDBg0der777//r/HjJwwZMqx///7dur3Wrl37+vX/gTqwxMWtuXTpkoteNWnSuGnTxopDvrx3iEBC0jcSIcEpSHgDea/pBQsWwLI8IeEAVsJ4fF28SdbVLl++vHbttzNmzAIP6tatB640aRLSv/9bkZGRW7ZsTUpKOnfuvIvYnjqVvGDBwu7de1SoUHHcuAkXLlyw7prPdu3a1cX28U5T0vsG3FkP319ahaF1OAQuKwmBPiibvjfsoAtIc+DAviFDBnskR7527dq6devbt3+1fPnHunTpNnnyFMxESUk/ATiPYIgJrkaN4OjoT9CgdWnRonmhQoVRxyP9Zq4dIhCu5NUWFEkJNH4bhZiED3ejHSus8PBe+/f/gGmrSJEiGIVHChjZrFnIxx/PGTVqRIECtlWbZ/FBBBo5cvSkSVOcOhwW1iZ9HW/fL4NANuJw1DH5dLfan3uu9u7dOyZNeu/BBx80DcdjavHixQcNGrh//77evcMDAgKyA7eZM2d98cWX1h7XqVMnfQVv3y/kQMxZkhwJORrdvTqiwsyZ0+Pivn7kkUfSg+v5T1jEvffeu1u2bKpUqVJ24PbOO2OsnS5Xrmx29Ot6m1iFgbNgD0lJeVaarlq5y+xYm+zatatLl87WuHv2bFBQ0MaN6zt06ADEgCGkEJ7B7eLFS7/++qtwfGA3SKT25cF+jTZVHLGNJcP2OQJhzUW8QW2MHxLX28k0OwVrf6xfrFjxTz6Zt3jxF9jmEV4/HnjggTlzPoqKmpsvXz6hvhvDMuu4JSYmCscH+rW7U0L1nvV+XWwHEYjWXJJW8il3r+zY8VVkPK1btxI+PUJD22zY8G2BAvk9iqTVkP766y+P9uU2BxCBhPIAEnEFEnyCvGv0++67f9GihXi/WLRoUSukvXUOL2JjYhZKiSfTMxhWr/6Mhe9Xr17FlCAp9xCSogCkZ/qVrrVJqzB4ABdVJCT23EU60uTNm+ObN28On/2n1KtXD69KPIJniRIl8M7OYmgnT1KG5JG+0Esm2gGBkP3QtfhBkUiYhNnCOniNk6ybpS/tDRrUxyt0JLDwzN8KXpV07twJXmURz6efroZGLEpCQoLKbVHFN/cFBCLKCMGSIxDrZul39mHDhq5cuRwvKISnj2PHjs2c+WGrVq8EB9cuW/ZRFCj4COOxY0mu9/bhhzNLly6lorsZSdZdxbNDh/bWPf74IwjEbZqlq+2LLN935EBpzOUIxoz2Wx0p6ooVy0AgKRky4anjyJEjLVq8VLdu/YkT39u2bfvx48eRouKF1/HjJ7Zt2/bee5Pq1Hn+lVdCjx519eX5iBHDlW+EcCbwRDrVps0rqoWMBdr87rstvr1fyPXgHEaIm0EZuPIme3ThgfYrVQrCtNWw4T/gtGfL8OEj6tVrsGfPD0BAMTNjTLZu3YrX7E7399i3Tp06BgVVFPSUZ2bsEydOEJYHXtn+/vtZkdn2MdKsX4sIJITaOVBSCD/Wq1evHh+/rly5csLlA4sUp3VPnjzZoEGj6OhPhctjj4yMatSoifUWn1DH6NGjEScEtSwESeIlz2vW9lq1gl94oZGwPJYvXyHcadOVft2tQxEII8Ez5+eyRo1nYmNXFihQQLh23L59e+HCz9W2ntUF2Opt0yb00KFD7iKQmJiA6czp13defvmlEiWKu4st3tdGRs6x8luIv//+++uvv3a3ZY/XpwiksBPppXkvgTKy1LO+sdeoUT02dpXr7ElKSmrSJCSBVihWd+HWrVudOnX6+ecTMt2eh6vjPX78eKdOXcBUqz6EwC6Du+1HRMyuUKGCdbMxMYsuX+ZdRNw739wXjAurMMILvqrYRbqk/ShEWtL9wV7DzdizalVs/foNsTwJCQmB/xZl/vwF27fvzMp4t23bvnBhjEUXOBUS0hTPPRQDYdYd9dutW9fWzrbUr127NnXqv6zbcdS+Z+0gkJHfkT/cOiQyLJawsg4U2MLSO3bFHldjz82bN0eOHNWz5+s3b/4dEJCnUaOGysmMxY0bN6ZN+wBjyeK4pk+fgaYy7kNZ4Ubu3K7iXLly0JQpk9R1ViIqat7Zs0if6d5l0X/VTebbwcAQ/RBvaOUlKCMTgiRZ4Bl0sAdSPT22ml6zI2t2feY6d+5cy5ato6KilbcplStXyZs3r3B8rFu3/syZs1kf16lTv27YEO+4H5E/f/6KFR8Tqaha4Jkv3wOLFn2OBEhYHsnJv33wwQyLdgT1JQTJbL+PyIGoj1RvoAuTbrDKB/bg4Ge/+krFHnjkrCALbtCg4c6du1RFeCtLlnxI6Q4FCKSeBFSg+krP5HjXr9+AVixKYCB2FKkXE7aoThajX7zU+/LLRU5TH1zWt2+/v/66LGz8EKY2M+m/8iGT7dAqjD2ARDyHFIL88K1erlz5ZcsWu5g1r14d16RJs+TkZLPPpUoFCstj//595vpZ0Q8cOGDZlQgMDLRuPyAg75IlX+LljHU7OIulO/aihB/cI/YBEUgIG5cxQwnhUjQ/iQAAEABJREFUB/r99+dbunRxoUKFhAvHggULu3V77fr164I8F4IkPdklS5YUlscvv/wv/fyF2kCArnXX/r//ncTFFiUwsKRFm2APZi5X2HP+/PmhQ4eL1DFatOm1OhSBEMHwfPiPjI6OqlSponDhWLJk6cCBgzL03DoC/fnnn9hj9NSoL168cOXKFQt/S5akCJShn3nzBoA9TZo0trjcONWrV/iFC39m2I6nxuJuO4hAnIEL05W+1AcMePull140ILNQVq5chWwgFU17n2/dum1xLXaAPDterKstusuTJ3eGfsK+aFGMi+yJiPh406ZNGbbj2bGo1uzxdNRvLkHxkGsL4Wv9ySerjh49SrhwrFnzzRtvhN++bZtxeMzC5L9a5QpHR7FixVLjvwfGnjt3HjToqC/YT58+LUy+sQ72LFy4wEX27N9/YPz4CR70mX24Ezd37SBQimqFJDJoH+q5cuXC5JU7N/0tN2F5YNXTvftrHEUc+XzmzBmLNqSUyEscXeuuPTDQyYpPOUMI83OM9osWLRIXt7pFC5e+CnfhwoUuXbpgl0tieaPeSRvtwOJbHQQyMkd+mn0mhw4dUqVKZYu7zqe++25L585dgaagZ9qht2fP/i6E1VGzZg1h2YLrZ2vWrCUsj9QIZPP2qaeqbdv2fe3az1peZDuJ7Co0tG1y8m/CQ956th0QiEaFZ8Jol3WzBMdx1mxh3YP2UqVKDRo0UDg7Tpw40bFjZ7Xzi4cxzfM7/VEPvVVzrVu39pT//LdULTo7fZp2jYUgn8PCQuPj15UuXUq4cDB79u7dJ9S1dtJT/melHRBIKPRJIh4aOj4buhfsY8aMDggIUJ06FECzfftXr1694oo/hw8fVjxz2FqrVi0ffhh3ESxEnXTSlfZxDeNTqlRJ66wfbhw9egT1AwLyzJo1Mzp6nvUWOWpyQWIeGhq2a9cut/yBV96sj1UYvMUsBslvT32gV6jwWPv2Tr67Cf/Cw/sk2f6GAT458fPKlauY7FDPUQkICBg1Cgm7k3aMvBXtZKiPHz8eTeGsoxIfvxFUePDBh+Lj1+NFqaNqdnbQrl27Djt37oY9w379xE77QMxZeMnMhfSyPnHiBGTQQMSifPrpZ3FxcW75tmbNGosGcapjx1dDQpq41aYdVog97dq1RVMWBQvGDh067N69o1o1J9+QNxoBezp27PT9999nxTfvXIsIRNGbGaPmQopDqm8v2cuVK/viiy0M7DJUDh/+z/DhI3DKLT/j4tbwiHBhhkVK+emnn1SsWEmavsHiuv7441U++WRehi0bRjjQuXOnyMiIokVd/WdrWB+APYhbaMSt8fqkPnIgxHBeYcIB6EIhyLo37AgD6My6hIf3vnnzFm6GyTfnfv7xxx+rVsVat4zXbcuXL3n00QpCrXFcb/+xxyouXbrE6Tceb9++XafOc8Ll49atW126dIuP3yTc9MdX9UEgsAS8gRSp8dnQvWF3+i9XYmO/QkasfHPbn/HjJ+CWYGAWpVy5chs3rg8Orinpe4lq7PZ7Lfb91qlTG5eUKVPGolk+5cq2FteExKuuli1br127VmK5Rj7Y9+uHdhCIvBSK796XlSoF4f4Jxwee4EmTpiD2iEx5iNec//73fOHswPzyzTdrJk+eVKRIUeu+ChcuNG3av1av/rpIkSLOWnXvfGJiYt269bZv3y4yNVJfXQUCIdcB4X0ja9XCbp6wOPDC66efkoTIvIeTJ0+9evWqcHZgJdWnT+8ff9w3b15U795vBAcH58t3v1D9PvBAfmz69enTBxvlCQkJvXq9nidPHuHRY9my5Y0bh/z2G+0WItYK1e9dIUEgoTz2jaxVy8kebuqf6AK/M+nhuXN/vPXW27jYlYK4glXV1KlTNmxY99tvp7B02rt3T3LyyXXr1k6ZMqlt2zBEIFfacb0OFlwDBgzq1euNv/++oa7K/Eh9ch+xCiO3ke3jl/dlzZpO/sL3nj17su7V0qXL58yJwADdLZUrV65Y0aUvlrjbMtdPTk5u3Ljp/Pnzsz5GX7XA+0AC2Rk8gMTAIL2mP/KIVR565MiRy5cve8SfMWPGbtmyBaPzn7J79546deodPHgQLnlkjD5pBxGIYiYyRzUG1plPrNOqBGfhHLMqVfeMPVcuq3fvgNhT/cLtzp27JSUhnUKTPi5XrlwZPfqdkJDmF9S3w+AN3PMJ/lnvFzkQrcIkrWAxENZpL1GotUB22wMCnGSjqSMUIsv+XLp0sWnTZtu2YZkjsutwod1NmzbVrPksplRJu5e4gDGHNHTv4S+zfN9BIMQSeA+JAUB6VT937jx6dVSefTZYjRBeoQpkVn27cOHCP//ZctGiRWjO++Xs2bM9evRs0yYsOfmUZ8clsUi13zfKKlYutgkCge+22Uqop1wgm8d0lU6SN9lhP3bsGJp1VJ544gnsFOMs4lB6mXl/sLHUt2//QYMG37x5E216rXz+eUyNGrVWrFipxpJ5/+GwaoHvmu/bIQIJQQSWEpKYJISQEroQgqSUkNll/+kn+h8ChONjzJjROCklfKDf9EN6Vv3Bq9nnnqv71Vdfo8HsLidO/NKixYv9+7958SL9RypSYixZ9R8+S+kX7TCBaDzMa3iGkqpnu11tvKJDhyU8PDwsLCw7/AF3u3btVr9+A+t/V+rQMxdOnD59eujQYcHBz+7YsVNVz3Y80UsqVlA5SkHJxn6xCkMH6Mk3csOGjU63iaOiIseNGxsQQP9OWU2tnvQ2MfFgaGjb0NCwb79dd/HiRULBEz/nzp0bO3bcU089M29e9I0bf6NJj3vuJ22m7QPBIQqKQnhTXr9+bb2zfxeM9waDBg384Yfd9evX85RvRYsWbtq0yYgRw5YuXXz8+E8rVixv3ryZi/+UUVgeYOGUKVOrVq324YcfYXSo6ymf/bMdRKC0+MbRz8tyyZKlQNlpefTR8nFxq2NjVw0ZMrhBgwb58+d3y8/77ruvdu3a/fr1XbDg3wkJP/73v78sX75s1KiRzZo1K1GihNPeXalw7do1kOapp6pNnfo+9j9xiRseqgB1N9ZHDkSZvKT9AGOdDAuGD2m2sO55e1xc3K5d/EcR0LiT0qhRwzFj3lm9+qvk5F937Ni2cuWKmJjP586NnDlzxsSJ74IQI0eOwNvyqKi5S5YsXrNm9a5dOw4fPnjq1MkzZ/5v/fpv8b69devW5cu78UfynDiUenru3Kgnn3xqzJhx589fAA98iGf63uFf9t5HEIiZYSfRsZ2F/cgW+8CBg9Guu6Vq1aqNG7/QsuU/X321Q8+ePd56680RI4ajhIe/0aFD+xYtmterVw8bAWXKlClYsKC7jbtY//z5Pz/6aHaVKk8MHz4C2zwSC6O0/RhGjCXa8x6eJg5le78gEHJSH89ihw8ffvfdiRjrXVT27t3Xu3efSpWC3nlnDN6J4p7B+RwoiUAYOYqU9PhAQZHS2/oHH0zHJhu69vOCNSO2BOvVa/DCC42/+OLLGzduSOltrBgiKf2i3zQC8dPDzvlEDw/vnZBg9V8bsW++kj//fHzUqNFBQVX69eufaPovmHyCFUDwk35tBGJv1FLANqPBRRRv2q9fv/7SSy87XdXDK28W8GbWrFkNG75QvXqN2bMj8DaNMWEfWPctbuyDr/yxEUhKiodKCClJZ4ekJF0Jb9ixiRIW1nb06He8/KKKB2uWSMuwnVOnzvPgzdix4/fv34+zXsMBfXGR0hn+whv3RaQeUtr74/t9IPjGz5AhZ8+eU7Nm8KpVsWxBBa+Vffv2gS7Vqj0D6kyePAU0Yh+0dIQARSCck/b7QLZ1ma/sJ06cwIuqunXrRUdHY9bIbgJt375jxIiRWI03atR45syZv/zyi4EJujZ0MxrazmgQgVizkwDIzsI4etN+6NChwYOHlilTtlu37suWLcNGC3rPesFKCpFm/vz5gwYNCQlp9tBDgS1avBgR8TGvxu1Gje7sLN7HgXtk6W/+EIHgGdzyZ7ly5aoePV6vUKHic8/VHTZs+KeffoZc++jRo/zGAM6by6VLl0CFo0eP/fDD3k2bNsXGfoWFd2TkXExJ3bv3qFUrGIxBUvzmm28jvO3cuQt88uex+7lvRCBGH88ZK5B+qyMpmTs3asCAgXh/Hhxcu3Rp7DIXLliQSqFCRViBEZNRcPCz2Kpp1eoVTIV9+/YD7ZAUr1y50vhP4/x2jP6M/52+pRGImY4aKFoHCCgaB4CAYoEDCJRiqqF1QkAIkqmo3aO6h8YIAvHKnqQQJFVsB2qGLoS2S0JD4yClPQ6O9oHoHbLAk5gCJtn2ptUTqe2MhsbBhgN9IxHMkLZ9ILJCB3Mk/asl4xsI2k6MMTDR+DBngAMikJA29gAjmy7o3/fYdHXWpmu7QgNROQ0rZcm5+CAHougiwCX72UrbNQLOESACgT0oktIjPFtQ8TyR5B9t1zgoDjAMzI00nqQRSAUgIhEqKh2/qShd2/EsAg2Ng0gh8qThAAKRATMY4NFSI+AuAiAQ2AQOaakRyAwCWIURe7AqE7Ty0rpGwD0EjH0ggdiFXAlMkpKYCKF0bUf2g/0wjUPGOCACIa+mXQ1CKIX1FEHRiHWBA3m0VHtFQts1Dog0KcyNFPABORAxS9isho5zho7ahq7tZgRYz9H4gECEAggk1bsLKCjQwSgoKNAxl0FBga7tGgczH0AgZDzABDEG0krHacxlQug6Gqs0DoBAHIG01AhkBgEQCGzClVpqBDKDAFZhxB41q2EtpnWNgHsIZLgPJJApI18GqyC1rnGw4AAikABLVHZMuaGkfQ4QiHWS+ICz2q5xkLROBwzECpnKE45AhhXnEMEg7VgFi7YzJhqHdDggAvE+vc0qkUgJD+u6TSCQOg/ea9jSKgxjE5jl6NHiPBrxBgataxyccwAEAnEQdiBBGkitaxzc4AAIxLXN0oygtpsRYF3jk4YD5UCC3rFT7FFzGc4Jkd6i7YwAS0EHx/Z0ksw5DzdehXEeTVJhBChsOrI/ZEeQ2q5xAAfABDscEIF4XQDSUM6IGtj1wQdIrWscnHKAIxCASmMPX8MSJwwmsYWld+zcl1nqfhkN/8EBEYhmKyMuKf/IYhevtN0OAY0PI0CrMGiCsj8hSHI2LYTWCQEhSGpMhHCAAwhE6CACCTq0DgQABCRWo5Bad4IDCMQYaakRyAwCyIFwGRfsarACqXWAgKJxAAgoDnFIW4VhFkOeiLqqcB6tVEE6a1wH6zL1UdsVDDkbH4pA4I3Ko2klD0iYH5B3r51Hof33Ag62CCTV94Ok+sZQekmxK72FeCZ1fRtWOR0fRCCaiRCBJCGidY2AewhgFYZnCOtVLTUCmUEABALjeK1vL6W0twhBFilJsm6WUmo7ISAlSTMyrEt5D9pBIOQ0iEACKyz8mCXmNTsLn9V2jQMjAIkcSJGEBCIY/VI/Wlcw0P49K5AaE4CAkg4H2yoMZrCJQqzSWMdKXn3CHObvQx4AAAEiSURBVKd+kyD9HrbTEHP2vg444Nb9RQRiTtAsxlfyDAWp2tJ2jQ9zIGMcEIEoIsl0+zpmC+vIk0RqHbaw1PacjkNaBJJ6H0gj4D4CxioMT5ItUgnKHLUOBDQmmGGc4EAEktLYn6B5Chk0OCSE1gk7ITQOVjgQgZAvCzpQjxmHD1onBNSzpDGx4gNyIJy2FV6FqQ+I3uq3EtquYACT+DekPT4wqZLj7FiFqYErQVOZUvDkmXTEcJtV21OBoDVtqp6j8UEEoljNs5iWGgF3EUAEQtTF82RIPE+Gru1mBFjX+KTDgSKQpF1EtkJipoe8k0PazphoHNLhYFuFMYcwqSOCaV3j4DoHiEBcGxLAQTKHtK5xcIUDRCAghapa+gSBux35/wcAAP//pIn0SgAAAAZJREFUAwDPGuvF33mvgAAAAABJRU5ErkJggg==) center/cover;}
#welcome .wtitle{text-align:center;display:flex;flex-direction:column;gap:8px;align-items:center}
#welcome .wtitle p{max-width:30ch}
#welcome .wlist{display:flex;flex-direction:column;border-radius:22px;background:#111214;box-shadow:inset 0 0 0 1px rgba(255,255,255,.07);overflow:hidden}
#welcome .wopt{display:flex;align-items:center;gap:14px;width:100%;box-sizing:border-box;text-align:left;min-height:62px;padding:10px 18px;border:0;border-radius:0!important;background:transparent;color:inherit;font:600 17px var(--f-body,system-ui);position:relative;transition:background-color .2s}
#welcome .wopt+.wopt::before{content:"";position:absolute;top:0;left:18px;right:18px;height:1px;background:rgba(255,255,255,.08)}
#welcome .wopt .st{display:flex;flex-direction:column;gap:2px;flex:1;min-width:0}
#welcome .wopt .st b{font-weight:600}
#welcome .wopt .st i{font:400 13px/1.3 var(--f-body,system-ui);font-style:normal;color:#9aa3b2}
#welcome .wopt.pick::after{content:"";flex:none;width:24px;height:24px;border-radius:50%;box-shadow:inset 0 0 0 2px rgba(255,255,255,.25);transition:box-shadow .2s,background .2s}
#welcome .wopt.pick.on::after{background:var(--tint,#64d2ff) url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24' fill='none' stroke='%2304202b' stroke-width='3.2' stroke-linecap='round' stroke-linejoin='round'%3E%3Cpath d='M6 12.5l4 4 8-9'/%3E%3C/svg%3E") center/16px no-repeat;box-shadow:none}
#welcome .wopt.pick.on{background:rgba(255,255,255,.05)}
#welcome .wopt.tg::after{content:"";flex:none;width:54px;height:32px;border-radius:16px;background:radial-gradient(circle,#fff 12.5px,transparent 13.5px) no-repeat 3px 50%/28px 28px,rgba(255,255,255,.2);transition:background-position .2s,background-color .2s}
#welcome .wopt.tg.on::after{background-position:23px 50%;background-color:var(--tint,#64d2ff)}
#welcome .whint{display:flex;gap:14px;align-items:flex-start;padding:14px 16px}
#welcome .whint+.whint{border-top:1px solid rgba(255,255,255,.08)}
#welcome .whint .ic{flex:none;width:40px;height:40px;border-radius:50%;background:var(--fill2,rgba(255,255,255,.1));color:var(--tint,#64d2ff);display:grid;place-items:center}
#welcome .whint .ic svg{width:22px;height:22px}
#welcome .whint b{display:block;font:600 16px var(--f-body,system-ui);margin-bottom:2px}
#welcome .whint span{display:block;color:#9aa3b2;font:400 14px/1.35 var(--f-body,system-ui)}
#welcome .wopt:active{transform:none!important;scale:1!important;opacity:.6}
#welcome .wnav{width:min(520px,100%);margin:10px auto 0}
#welcome .wnav button{width:100%;min-height:54px;border-radius:999px!important;font:600 17px var(--f-body,system-ui);border:0;background:var(--tint,#64d2ff);color:#04202b;transition:transform .2s cubic-bezier(.34,1.56,.64,1)}
#welcome .wnav button:active{transform:scale(.97)}
html[data-theme=light] #welcome{background:#e9edf5;color:#14161a}
html[data-theme=light] #welcome p,html[data-theme=light] #welcome .wopt .st i,html[data-theme=light] #welcome .whint span{color:#5b6372}
html[data-theme=light] #welcome .wlist{background:rgba(255,255,255,.8);box-shadow:inset 0 0 0 1px rgba(0,0,0,.08)}
html[data-theme=light] #welcome .wopt+.wopt::before,html[data-theme=light] #welcome .whint+.whint{border-color:rgba(0,0,0,.09)}
html[data-theme=light] #welcome .wback{background:rgba(0,0,0,.07)}
html[data-theme=light] #welcome .wprog i{background:rgba(0,0,0,.12)}
html[data-theme=light] #welcome .whero .o{border-color:rgba(0,0,0,.18)}
@media(max-height:560px){#welcome .whero{display:none}#welcome h1{font-size:28px}#welcome .wopt,#welcome .wopt.tg{min-height:52px}}
@media(prefers-reduced-motion:reduce){#welcome .whero .o{animation:none}#welcome .wbody>*{animation:none}}
html.rm #welcome .whero .o,html.rm #welcome .wbody>*{animation:none}
`;
  document.head.appendChild(css);
  const lsS=(k,v)=>{try{localStorage.setItem(k,v);}catch(_){}};
  const ov=document.createElement('div');ov.id='welcome';ov.hidden=true;ov.style.overflow='hidden';ov.setAttribute('role','dialog');ov.setAttribute('aria-modal','true');document.body.appendChild(ov);
  let step=0;const N=4;
  const press=sel=>{const e=document.querySelector(sel);if(e)e.click();};
  const ICON={
    zoom:'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M14 4h6v6M10 20H4v-6M20 4l-7 7M4 20l7-7"/></svg>',
    tap:'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="3"/><circle cx="12" cy="12" r="8" stroke-dasharray="2 3.2"/></svg>',
    far:'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="2.2"/><ellipse cx="12" cy="12" rx="9.5" ry="4.5" transform="rotate(-28 12 12)"/><path d="M19.5 5.2l.4.9.9.4-.9.4-.4.9-.4-.9-.9-.4.9-.4z"/></svg>'};
  const hero='<div class="whero"><i class="o"></i><i class="o b"></i><div class="wlogo"></div></div>';
  function pageHtml(){
    if(step===0)return hero+'<div class="wtitle"><h1>Aphelion</h1><p>Живая модель Солнечной системы, чужих звёзд и Галактики</p></div>'
      +'<div class="wlist" id="wlang"><button class="wopt pick'+(LANG==='ru'?' on':'')+'" data-v="ru"><span class="st"><b>Русский</b></span></button><button class="wopt pick'+(LANG==='en'?' on':'')+'" data-v="en"><span class="st"><b>English</b></span></button></div>';
    if(step===1){const pr=(typeof GFX!=='undefined'&&GFX.preset>=0)?GFX.preset:0;
      return '<div class="wtitle" style="align-items:flex-start;text-align:left"><h1>Графика</h1><p>Выберите, как приложению рисовать космос</p></div><div class="wlist" id="wpre">'
      +[['Авто','Подберёт качество под устройство'],['Быстро','Плавно и экономно, без свечения и фона'],['Красиво','Максимум деталей и свечение, на компьютере 8K-текстуры']].map((a,i)=>'<button class="wopt pick'+(pr===i?' on':'')+'" data-v="'+i+'"><span class="st"><b>'+a[0]+'</b><i>'+a[1]+'</i></span></button>').join('')+'</div><p style="font-size:14px">Это можно изменить в настройках</p>';}
    if(step===2){
      const on=(typeof HAP!=='undefined'&&HAP),mo=(typeof MHAP!=='undefined'&&MHAP);
      return '<div class="wtitle" style="align-items:flex-start;text-align:left"><h1>Звук и отклик</h1><p>Включите то, что хотите. Всё меняется позже в настройках</p></div><div class="wlist">'
      +'<button class="wopt tg'+(on?' on':'')+'" data-t="hap"><span class="st"><b>Вибрация интерфейса</b><i>Отклик при нажатиях и жестах</i></span></button>'
      +'<button class="wopt tg'+(mo?' on':'')+'" data-t="mhap"><span class="st"><b>Вибрация музыки</b><i>Кики, клэпы и басы отдаются в руку</i></span></button>'
      +'</div>';}
    return hero+'<div class="wtitle"><h1>Всё готово</h1><p>Вот что можно делать</p></div><div class="wlist">'
      +'<div class="whint"><div class="ic">'+ICON.zoom+'</div><div><b>Масштаб и сдвиг</b><span>Щипок или колесо — масштаб, перетаскивание — сдвиг</span></div></div>'
      +'<div class="whint"><div class="ic">'+ICON.tap+'</div><div><b>Нажмите на объект</b><span>Планета, спутник, звезда или аппарат — карточка с данными и снимками</span></div></div>'
      +'<div class="whint"><div class="ic">'+ICON.far+'</div><div><b>От Солнца до пульсара</b><span>Карта доходит до ближайших звёзд и пульсара, а ещё есть симуляции и музыка</span></div></div></div>';
  }
  function render(){
    const bars=Array.from({length:N},(_,i)=>'<i class="'+(i<step?'done':i===step?'on':'')+'"></i>').join('');
    ov.innerHTML='<div class="wtop"><button class="wback'+(step>0?'':' off')+'" data-a="back" aria-label="Назад"'+(step>0?'':' tabindex="-1" aria-hidden="true"')+'><svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M15 5l-7 7 7 7"/></svg></button><div class="wprog" role="progressbar" aria-valuemin="1" aria-valuemax="'+N+'" aria-valuenow="'+(step+1)+'">'+bars+'</div>'
      +(step>0&&step<N-1?'<button class="wskip" data-a="skip">Пропустить</button>':'<span class="wskip" aria-hidden="true"></span>')+'</div>'
      +'<div class="wbody">'+pageHtml()+'</div>'
      +'<div class="wnav"><button data-a="next">'+(step===N-1?'Начать':'Далее')+'</button></div>';
  }
  function finish(){try{if(typeof setUI==='function')setUI();if(GFX.sync)GFX.sync();}catch(_){}lsS('ss_welcome','1');ov.hidden=true;ov.innerHTML='';}
  ov.addEventListener('click',e=>{
    const lb=e.target.closest('#wlang button');if(lb){window.setLang(lb.dataset.v);render();return;}
    const pb=e.target.closest('#wpre button');if(pb){const v=+pb.dataset.v;try{GFX.setPreset(v);if(GFX.sync)GFX.sync();}catch(_){}render();return;}
    const tb=e.target.closest('button[data-t]');if(tb){const t=tb.dataset.t;
      if(t==='hap'){press('#sHap');}else if(t==='mhap'){press('#sMhap');}
      setTimeout(()=>{try{if(typeof setUI==='function')setUI();if(GFX.sync)GFX.sync();}catch(_){}render();},40);return;}
    const a=e.target.closest('button[data-a]');if(!a)return;
    if(a.dataset.a==='next'){if(step>=N-1)finish();else{step++;render();}}
    else if(a.dataset.a==='back'){step=Math.max(0,step-1);render();}
    else finish();
  });
  window.showWelcome=()=>{step=0;ov.hidden=false;render();};
  if(seen!=='1')setTimeout(()=>window.showWelcome(),350);
})();

Object.assign(I18N.en,{'Млечный Путь':'Milky Way','Паспорт точности':'Accuracy passport','3D-облёт':'Orbit in 3D'});
