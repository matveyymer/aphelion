// ===== Математическая точность: страница самопроверки + переключатели физики; обновления приложения =====
const ACC=(function(){
  const AUKM=149597870.7;
  const fmt=(x,d=3)=>{if(x===0)return'0';const a=Math.abs(x);if(a<1e-3||a>=1e9)return x.toExponential(2).replace('e+','e').replace('.',',');return x.toFixed(d).replace('.',',').replace(/(\d)(?=(\d{3})+,)/g,'$1\u202f');};
  const T=[]; // {g,n,why,run}
  const add=(g,n,why,run)=>T.push({g,n,why,run});
  // ---------- время ----------
  add('Время','Эпоха J2000.0 (TT − UTC)','Часы показывают UTC, а эфемериды заданы в TDB. На 1 января 2000 года разница обязана быть 64,184 с (32 с високосных + 32,184 с).',()=>({m:tsScales(Date.UTC(2000,0,1,12)).ttUtc,e:64.184,tol:1e-6,u:' с'}));
  add('Время','Високосные секунды сейчас','TAI − UTC на конец 2026 года должно быть ровно 37 с (после 2017 года високосных секунд не добавляли).',()=>({m:tsScales(Date.UTC(2026,11,2)).taiUtc,e:37,tol:0,u:' с'}));
  add('Время','TT − TAI = 32,184 с','Эта разность по определению постоянна. Если она «плывёт», время считается неправильно.',()=>{const s=tsScales(Date.UTC(2026,5,1));return{m:s.ttUtc-s.taiUtc,e:32.184,tol:1e-9,u:' с'};});
  add('Время','TDB − TT: амплитуда 1,657 мс','Из-за движения Земли по эллипсу барицентрическое время отличается от земного на ±1,657 мс в течение года.',()=>{let mx=0;for(let i=0;i<366;i++)mx=Math.max(mx,Math.abs(tsTdbTt((i/365.25+.26)/100)));return{m:mx*1e3,e:1.657,tol:.03,u:' мс'};});
  add('Время','Юлианская дата эпохи J2000.0','Момент 2000-01-01 12:00 TT обязан давать JD = 2 451 545,000000 (с точностью около 2 мс).',()=>({m:tsScales(Date.UTC(2000,0,1,12)-64184).jdTDB,e:2451545,tol:3e-8,d:6}));
  // ---------- константы и математика ----------
  add('Константы и математика','Постоянная тяготения Солнца','GM☉ = k² = 0,01720209895², постоянная Гаусса — основа всех орбит (а.е.³/сут²).',()=>({m:NB_GMSUN,e:.01720209895*.01720209895,tol:1e-12,d:15}));
  add('Константы и математика','Скорость света в а.е./сут','299 792,458 км/с, пересчитанные в а.е. за сутки. Нужна для поправок общей теории относительности.',()=>({m:NB_C,e:299792.458*86400/AUKM,tol:1e-6,d:6}));
  add('Константы и математика','Уравнение Кеплера','Для эксцентриситетов 0,1…0,99 и 4000 случайных аномалий остаток уравнения E − e·sinE − M не должен превышать 1e-10.',()=>{let mx=0,s=12345;const rnd=()=>{s=(s*1664525+1013904223)>>>0;return s/4294967296;};for(const e of [.1,.5,.9,.99])for(let i=0;i<1000;i++){const M=rnd()*6.2831853,E=kepler(M,e);mx=Math.max(mx,Math.abs(E-e*Math.sin(E)-M));}return{m:mx,e:0,tol:1e-10,d:3};});
  add('Константы и математика','Геометрия орбиты','Расстояние от Солнца по формуле r = a(1 − e·cosE) должно совпадать с длиной вектора положения (поворот осей орбиты его не меняет).',()=>{let mx=0;for(let i=0;i<500;i++){const a=.4+i*.07,e=(i%97)/100,E=i*.37,p=orbXYZ(a,e,(i%30)*.01,i*.1,i*.2,E);mx=Math.max(mx,Math.abs(Math.hypot(p[0],p[1],p[2])-a*(1-e*Math.cos(E))));}return{m:mx,e:0,tol:1e-12,d:3};});
  // ---------- законы сохранения ----------
  const R=()=>NB_GMSUN;
  function sys(){const s=new NBody(),G=R();s.add(G,[0,0,0],[0,0,0]);
    [[.387,.206,6023600],[1,.0167,328900],[5.2,.048,1047.3486],[9.58,.056,3497.898]].forEach(([a,e,rt],i)=>{const q=a*(1-e),v=Math.sqrt(G*(1+e)/q);s.add(G/rt,[q*Math.cos(i),q*Math.sin(i),.05*q*Math.sin(i*2)],[-v*Math.sin(i),v*Math.cos(i),.01*v]);});
    s.barycentre();return s;}
  let cons=null;
  const getCons=()=>{if(!cons){const s=sys(),b=s.diag();s.advanceTo(73050,.5);cons=s.diag(b);}return cons;};
  add('Законы сохранения','Энергия (200 лет)','Солнце + 4 планеты считаются 200 лет с шагом 0,5 сут. В замкнутой системе полная энергия не должна меняться; допустимо 1e-8.',()=>({m:Math.abs(getCons().dE),e:0,tol:1e-8,d:3,heavy:1}));
  add('Законы сохранения','Момент импульса (200 лет)','Закон вращения: суммарный момент импульса остаётся неизменным (допуск 1e-10).',()=>({m:getCons().dL,e:0,tol:1e-10,d:3}));
  add('Законы сохранения','Импульс системы (200 лет)','Центр масс не должен «уплывать»: |P| / Σmv < 1e-12.',()=>({m:getCons().Pn,e:0,tol:1e-12,d:3}));
  add('Законы сохранения','Рабочая модель приложения','Тот же контроль для настоящей модели (все планеты, Луна, пояса), с момента её запуска. Допуск 1e-6 — часть сил внешние (звёзды).',()=>{const e=NBS.eng;if(!e||!NBS.base)return{skip:'модель ещё не запущена'};const d=e.diag(NBS.base);return{m:Math.abs(d.dE),e:0,tol:1e-6,d:3};});
  // ---------- релятивность и сплюснутость ----------
  function peri(a,e){const s=new NBody(),G=R();s.add(G,[0,0,0],[0,0,0]);const q=a*(1-e),v=Math.sqrt(G*(1+e)/q);s.add(G/6023600,[q,0,0],[0,v,0]);s.barycentre();return s;}
  const lon=s=>{const rx=s.x[1][0]-s.x[0][0],ry=s.x[1][1]-s.x[0][1],ux=s.v[1][0]-s.v[0][0],uy=s.v[1][1]-s.v[0][1],mu=R()+s.gm[1],h=rx*uy-ry*ux,r=Math.hypot(rx,ry);return Math.atan2(-ux*h/mu-ry/r,uy*h/mu-rx/r);};
  add('Релятивность','Прецессия перигелия Меркурия (ОТО)','Знаменитая проверка Эйнштейна: орбита Меркурия из-за кривизны пространства поворачивается на 42,98″ за век. Считаем две модели — с ОТО и без — и вычитаем.',()=>{const A=peri(.38709893,.20563069),B=peri(.38709893,.20563069);B.gr=NB_C;A.advanceTo(36525,1/32);B.advanceTo(36525,1/32);let d=lon(B)-lon(A);d=Math.atan2(Math.sin(d),Math.cos(d))*206264.806;return{m:d,e:42.98,tol:.9,u:'″/век',d:2,heavy:1};});
  add('Релятивность','Сплюснутость планеты (J2)','Спутник на орбите вокруг сплюснутой планеты медленно поворачивает плоскость орбиты. Сравниваем с формулой теории (допуск 3 %).',()=>{const GM=3.986004418e5*864e2*864e2/Math.pow(AUKM,3),Re=6378.137/AUKM,J2=1.08263e-3,a=7000/AUKM,inc=60*Math.PI/180;
    const s=new NBody();s.add(GM,[0,0,0],[0,0,0]);const v=Math.sqrt(GM/a);s.add(0,[a,0,0],[0,v*Math.cos(inc),v*Math.sin(inc)]);s.j2={c:GM*J2*Re*Re,k:[0,0,1]};
    const node=()=>{const x=s.x[1],w=s.v[1],hx=x[1]*w[2]-x[2]*w[1],hy=x[2]*w[0]-x[0]*w[2];return Math.atan2(hx,-hy);};
    const n0=node(),P=2*Math.PI*Math.sqrt(a*a*a/GM),days=30;s.advanceTo(days,P/400);let d=node()-n0;d=Math.atan2(Math.sin(d),Math.cos(d));
    const n=Math.sqrt(GM/(a*a*a)),th=-1.5*n*J2*Math.pow(Re/a,2)*Math.cos(inc)*days;return{m:d*180/Math.PI,e:th*180/Math.PI,tol:Math.abs(th*180/Math.PI)*.03,u:'°',d:3,heavy:1};});
  add('Релятивность','Адаптивный шаг точнее фиксированного','Комета на вытянутой орбите (e = 0,97): с переменным шагом энергия сохраняется лучше, чем с постоянным.',()=>{
    const mk=()=>{const s=new NBody(),G=R();s.add(G,[0,0,0],[0,0,0]);const a=3,e=.97,q=a*(1-e),v=Math.sqrt(G*(1+e)/q);s.add(G*1e-10,[q,0,0],[0,v,0]);return s;};
    const run=(s,dt)=>{const b=s.diag();s.advanceTo(3650,dt);return Math.abs(s.diag(b).dE);};
    const F=mk(),A=mk();A.adapt=1;A.eta=.003;A.hmax=2;A.hmin=1e-6;A.tol=1e-10;const f=run(F,.5),a=run(A,2);
    return{ok:a<f,txt:'адаптивный ΔE/E = '+fmt(a,2)+' против '+fmt(f,2)+' у фиксированного',heavy:1};});
  // ---------- эфемериды ----------
  // независимая проверка: свежий N-body стартует из элементов Стэндиша 20 лет назад, а затем сравнивается с теми же элементами на сегодня
  let eph20=null;
  function ephCheck(){
    if(eph20)return eph20;
    const d1=dayNow(),d0=d1-7305,G=R(),s=new NBody(),ids=['mercury','venus','earth','mars','jupiter','saturn','uranus','neptune'];
    const kp=(b,d)=>{const T=d/36525,vp=b.w+b.wr*T,N=b.N+b.nr*T,L=b.L+b.Lr*T,M=((((L-vp)*D2R)%(2*Math.PI))+2*Math.PI)%(2*Math.PI);return orbXYZ(b.a,b.e,b.I*D2R,N*D2R,(vp-N)*D2R,kepler(M,b.e));};
    s.t=d0;s.add(G,[0,0,0],[0,0,0]);const k={};
    for(const id of ids){const b=byId[id],h=.05,p=kp(b,d0),a=kp(b,d0-h),c=kp(b,d0+h);k[id]=s.add(G/NB_RATIO[id],p,[(c[0]-a[0])/(2*h),(c[1]-a[1])/(2*h),(c[2]-a[2])/(2*h)]);}
    s.barycentre();s.advanceTo(d1,.25);
    const r={};for(const id of ids){const p=kp(byId[id],d1),x=s.x[k[id]],o=s.x[0];r[id]=Math.hypot(x[0]-o[0]-p[0],x[1]-o[1]-p[1],x[2]-o[2]-p[2]);}
    return eph20=r;}
  const worst=(ids)=>{const r=ephCheck();let mx=0,w='';for(const id of ids)if(r[id]>mx){mx=r[id];w=byId[id].name;}return{mx,w};};
  add('Эфемериды','Внутренние планеты: 20 лет полёта N-body','Численная модель стартует из элементов Стэндиша 20 лет назад, летит до сегодня и сравнивается с их же аналитической теорией. Расхождение — суммарная ошибка интегратора и самих элементов.',()=>{const r=worst(['mercury','venus','earth','mars']);return{m:r.mx*AUKM/1e6,e:0,tol:.02*AUKM/1e6,u:' млн км',d:2,extra:'наибольшее у планеты: '+r.w,heavy:1};});
  add('Эфемериды','Внешние планеты: 20 лет полёта N-body','У Юпитера…Нептуна элементы Стэндиша точны хуже, а великое неравенство Юпитера и Сатурна даёт колебания до сотых а.е. — допуск шире.',()=>{const r=worst(['jupiter','saturn','uranus','neptune']);return{m:r.mx*AUKM/1e6,e:0,tol:.15*AUKM/1e6,u:' млн км',d:1,extra:'наибольшее у планеты: '+r.w};});
  add('Эфемериды','Источник начальных условий','Чем точнее стартовые данные, тем точнее вся модель. Лучший вариант — таблицы JPL DE440/441.',()=>{const s=EPHST.src;return !EPH?{info:'элементы Стэндиша (точность ≈ тысячи км). Файл JPL не найден — нажмите «Загрузить эфемериды JPL» ниже'}:{ok:true,txt:EPH.source+' · '+[...new Set(Object.values(EPH.solutions))].join(', ')+' · '+({file:'файл приложения',cache:'сохранено в памяти',jpl:'загружено из репозитория'}[s])+(NBS.eng&&!NBS.eph?' · для текущей даты используются элементы Стэндиша':'')};});
  // ---------- вращение ----------
  const sp=id=>spinTable().find(r=>r.id===id);
  add('Вращение тел','Прецессия оси Земли','Ось Земли описывает конус за ≈ 26 000 лет: 50,3″ в год. Её тянут Солнце и Луна за экваториальное вздутие.',()=>{const r=sp('earth');return{m:r.psi,e:50.29,tol:50.29*.06,u:'″/год',d:1};});
  add('Вращение тел','Прецессия оси Венеры','Венера вращается назад, и её ось прецессирует в обратную сторону (≈ −44,7″ в год).',()=>{const r=sp('venus');return{m:r.psi,e:-44.7,tol:44.7*.06,u:'″/год',d:1};});
  add('Вращение тел','Прецессия оси Марса','У Марса ось «шатается» медленнее всего: ≈ 7,6″ в год (по данным космических аппаратов).',()=>{const r=sp('mars');return{m:r.psi,e:7.576,tol:7.576*.08,u:'″/год',d:2};});
  add('Вращение тел','Наклон оси Земли к эклиптике','Сегодня около 23,436°, медленно уменьшается (≈ −47″ за век).',()=>{const r=sp('earth');return{m:r.eps,e:23.436,tol:.01,u:'°',d:3};});
  add('Вращение тел','Звёздные сутки Земли','23 ч 56 мин 4,09 с = 0,99726958 суток — период вращения относительно звёзд.',()=>({m:Math.abs(byId.earth.rot),e:.99726958,tol:2e-7,u:' сут',d:8}));
  add('Вращение тел','Расстояние до Луны','Орбита Луны эллиптическая: расстояние между Землёй и Луной всегда 356–407 тыс. км.',()=>{const a=byId.moon,b=byId.earth;if(!a||!b||!a.P3||!b.P3)return{skip:'нет данных'};const d=Math.hypot(a.P3[0]-b.P3[0],a.P3[1]-b.P3[1],a.P3[2]-b.P3[2])*AUKM/1e3;return{m:d,e:381.5,tol:26,u:' тыс. км',d:1};});
  // ---------- звёзды ----------
  add('Звёзды','Звёзд в общей динамике','Каждая звезда имеет массу, положение и скорость (Hipparcos/Gaia) и участвует в расчёте приливов.',()=>({m:STD.count,e:27,tol:0,d:0,minOk:27}));
  add('Звёзды','Собственное движение звезды Барнарда','Самая быстрая звезда неба смещается на 10,394″ в год (Gaia DR3). Проверяем таблицу данных.',()=>{const k=Object.keys(STAR_DYN).find(x=>/barn/i.test(x));if(!k)return{skip:'нет звезды в таблице'};const d=STAR_DYN[k];return{m:Math.hypot(d[0],d[1])/1000,e:10.394,tol:.005,u:'″/год',d:3};});
  // ---------- ресурсы ----------
  const head=async u=>{try{const r=await fetch(u,{method:'HEAD',cache:'no-store'});return r.ok;}catch(e){return false;}};
  const addR=(n,why,run)=>{add('Ресурсы',n,why,run);T[T.length-1].res=1;};
  addR('Текстуры планет загружены','Фотографические карты поверхностей. Без них планеты рисуются однотонными. Проверяется, что каждый файл найден и передан в видеокарту.',()=>{
    const miss=TEXFILES.filter(k=>!TEXS[k]);return{ok:miss.length===0,txt:(TEXFILES.length-miss.length)+' из '+TEXFILES.length+(miss.length?' · нет: '+miss.join(', ')+' — загрузите папку tex в репозиторий':'')};});
  addR('Детальные текстуры','При приближении используются карты Solar System Scope и NASA Blue Marble.',()=>{
    const count=Object.keys(HIG).length;
    return {info:count+' карт по запросу · до 16K для Земли'};
  });
  addR('Видеокарта и WebGL','Максимальный размер текстуры определяет, какие карты можно показать: 8192 пикселей нужно для 8K.',()=>{
    const m=GL.getParameter(GL.MAX_TEXTURE_SIZE);return{ok:m>=4096,txt:'WebGL '+(GL.getParameter(GL.VERSION)||'').slice(0,28)+' · текстура до '+m+' px'+(m<8192?' (8K не поместится)':'')};});
  addR('Музыка из папки приложения','Треки лежат в папке music и перечислены в playlist.json (его создаёт сборка).',async()=>{
    try{const r=await fetch('music/playlist.json',{cache:'no-store'});if(!r.ok)return{info:'playlist.json не найден — встроенные альбомы работают, файлов проекта нет'};
      const L=await r.json(),bad=[];for(const f of L)if(!(await head('music/'+encodeURIComponent(f))))bad.push(f);
      return{ok:!bad.length,txt:(L.length-bad.length)+' из '+L.length+' треков доступны'+(bad.length?' · не найдены: '+bad.join(', '):'')};}catch(e){return{info:'не удалось прочитать playlist.json'};}});
  addR('Память приложения','Настройки, обновления и эфемериды хранятся в localStorage. Проверяем запись и чтение.',()=>{
    try{localStorage.setItem('aph_t','1');const ok=localStorage.getItem('aph_t')==='1';localStorage.removeItem('aph_t');return{ok,txt:ok?'запись и чтение работают':'хранилище недоступно'};}catch(e){return{ok:false,txt:'хранилище заблокировано'};}});
  addR('Версия приложения','Номер сборки внутри приложения и источник — встроенная или загруженная из GitHub.',()=>({info:'v'+OTA.ver+' · '+OTA.src+(OTA.native?'':' · автообновление работает только в приложении iOS/Windows')}));
  // ---------- запуск ----------
  const UN={' с':' s',' мс':' ms','″/век':'″/cy','″/год':'″/yr',' сут':' d',' млн км':' M km',' тыс. км':' k km'};
  const out={res:[],ts:0,running:false};
  async function runAll(onStep,only){
    if(out.running)return;out.running=true;
    const list=T.filter(t=>only==='res'?t.res:only==='math'?!t.res:true);out.res=out.res.filter(x=>!list.includes(x.t));
    for(let i=0;i<list.length;i++){
      const t=list[i];let r;
      await new Promise(rs=>setTimeout(rs,0));
      try{r=await t.run();}catch(e){r={err:String(e&&e.message||e)};}
      let st='pass',line='';
      if(r.err){st='fail';line='ошибка проверки: '+r.err;}
      else if(r.skip){st='info';line=TR(r.skip);}
      else if(r.info){st='info';line=TR(r.info);}
      else if(r.txt!==undefined){st=r.ok?'pass':'fail';line=r.txt;}
      else{const ok=r.minOk!==undefined?r.m>=r.minOk:Math.abs(r.m-r.e)<=r.tol;st=ok?'pass':'fail';const en=LANG!=='ru',U=(r.u||'');const u=en?(UN[U]||U):U,dd=r.d===undefined?3:r.d;
        line=(en?'measured ':'измерено ')+fmt(r.m,dd)+u+(r.minOk!==undefined?(en?' · need at least ':' · нужно не меньше ')+r.minOk:(en?' · expected ':' · ожидается ')+fmt(r.e,dd)+u+(r.tol?(en?' · tolerance ±':' · допуск ±')+fmt(r.tol,dd):''));if(r.extra)line+=' · '+(en?r.extra.replace('наибольшее у планеты:','largest at planet:'):r.extra);}
      if(LANG!=='ru')line=[[/ из /g,' of '],[/нет: /g,'missing: '],[/ треков доступны/g,' tracks available'],[/не найдены: /g,'not found: '],[/ текстура до /g,' texture up to '],[/ \(8K не поместится\)/g,' (8K will not fit)'],[/запись и чтение работают/g,'read and write work'],[/хранилище недоступно|хранилище заблокировано/g,'storage unavailable'],[/встроенная/g,'built-in'],[/ · автообновление работает только в приложении iOS\/Windows/g,' · auto-update works only in the iOS/Windows app'],[/модель ещё не запущена/g,'model not started yet'],[/ — загрузите папку tex в репозиторий/g,' — upload the tex folder to the repository'],[/ · адаптивный/g,' · adaptive'],[/адаптивный ΔE\/E = (.*) против (.*) у фиксированного/g,'adaptive ΔE/E = $1 versus $2 for fixed'],[/JPL DE440\/441 \(файл приложения\)/g,'JPL DE440/441 (app file)'],[/JPL DE440\/441 \(сохранено в памяти\)/g,'JPL DE440/441 (stored in memory)'],[/JPL DE440\/441 \(загружено из JPL\)/g,'JPL DE440/441 (loaded from JPL)'],[/элементы Стэндиша \(точность ≈ тысячи км\)\. Файл JPL не найден — нажмите «Загрузить эфемериды JPL» ниже/g,'Standish elements (accuracy ≈ thousands of km). JPL file not found — press “Load JPL ephemerides” below'],[/файлов 8K нет \(папка tex\/hi не загружена\) — режим «Макс\. 8K» будет использовать обычные текстуры/g,'no 8K files (tex/hi folder not uploaded) — “Max 8K” will use regular textures'],[/playlist\.json не найден — встроенные альбомы работают, файлов проекта нет/g,'playlist.json not found — built-in albums work, no project files'],[/не удалось прочитать playlist\.json/g,'could not read playlist.json']].reduce((s,[re,rp])=>s.replace(re,rp),line);
      out.res.push({t,st,line});
      if(onStep)onStep(i+1,list.length,out.res[out.res.length-1]);
    }
    out.ts=Date.now();out.running=false;
  }
  return{T,out,runAll,fmt};
})();

(function(){
  const setp=$('setp');if(!setp)return;
  // ---------- стили ----------
  const st=document.createElement('style');
  st.textContent=`
#accp{position:fixed;inset:0;z-index:40;overflow-y:auto;overflow-x:hidden;background:#000;color:var(--fg);scrollbar-width:none;padding:0 max(14px,var(--sal)) calc(var(--sab) + 40px) max(14px,var(--sar));box-sizing:border-box;--ok:#5ee7a8;--wa:#ffc857;--bad:#ff6b6b;transition:transform .45s cubic-bezier(.2,.9,.25,1),opacity .3s}
#accp::-webkit-scrollbar{display:none}
html[data-theme=light] #accp{background:#e9edf5;--ok:#0f9d63;--wa:#b27800;--bad:#d03a3a}
#accp[hidden]{display:none}
#accp>*{width:min(640px,100%);margin-inline:auto;box-sizing:border-box}
#accp .ah{position:sticky;top:0;z-index:3;background:inherit;display:flex;flex-direction:column;align-items:flex-start;gap:6px;padding:calc(var(--sat) + 8px) 0 8px}
#accp .ah h2{margin:0;padding:0 6px;font:700 26px/1.15 var(--f-body);letter-spacing:-.02em}
#accp .back{flex:none;width:44px;height:44px;border-radius:50%;border:0;background:var(--fill2);color:var(--fg);cursor:pointer;display:grid;place-items:center;padding:0}
html.rt #accp .back{background:#050506;border:1px solid rgba(255,255,255,.16)}
html.rt[data-theme=light] #accp .back{background:#fff;border-color:rgba(0,0,0,.14)}
#accp .hero{border-radius:28px;background:var(--fill2);padding:20px 22px;display:grid;grid-template-columns:auto 1fr;gap:6px 20px;align-items:center;margin-bottom:6px}
#accp .big{font:700 52px/1 var(--f-body);letter-spacing:-.03em;grid-row:span 2}
#accp .big small{font-size:20px;font-weight:600;opacity:.55}
#accp .vd{font:600 17px var(--f-body)}#accp .vs{font:400 13px/1.4 var(--f-body);color:var(--dim)}
#accp .bar{grid-column:1/-1;height:8px;border-radius:4px;background:rgba(127,127,127,.22);overflow:hidden;margin-top:10px}
#accp .bar i{display:block;height:100%;width:0;background:var(--ok);border-radius:4px;transition:width .3s}
#accp .acts{display:grid;grid-template-columns:1fr;gap:8px;margin:10px 0 2px}
#accp .acts button{border:0;border-radius:999px;background:var(--fill2);color:var(--fg);font:600 16px var(--f-body);min-height:52px;padding:0 20px;cursor:pointer;width:100%}
#accp .acts button.pri{background:var(--tint);color:#000}
#accp .acts button:disabled{opacity:.5}
#accp .gh{padding:20px 6px 6px;font:600 13px var(--f-body);color:var(--dim);letter-spacing:.04em;text-transform:uppercase}
#accp .row{display:grid;grid-template-columns:22px 1fr;gap:2px 12px;padding:14px 16px;border-radius:22px;background:var(--fill2);margin-bottom:6px}
#accp .dot{width:12px;height:12px;border-radius:50%;margin-top:6px;background:var(--dim)}
#accp .row.pass .dot{background:var(--ok)}#accp .row.fail .dot{background:var(--bad)}#accp .row.info .dot{background:var(--wa)}#accp .row.run .dot{background:var(--dim);animation:accp 1s infinite}
@keyframes accp{50%{opacity:.25}}
#accp .row b{font:600 16px var(--f-body);display:block}
#accp .row .ln{font:500 13px/1.45 var(--f-body);margin-top:2px;overflow-wrap:anywhere}
#accp .row.pass .ln{color:var(--ok)}#accp .row.fail .ln{color:var(--bad)}#accp .row.info .ln{color:var(--wa)}
#accp .row p{margin:4px 0 0;font:400 13px/1.45 var(--f-body);color:var(--dim)}
#accp .row>div{min-width:0}
#accp .kv{display:grid;grid-template-columns:1fr auto;gap:8px 16px;padding:14px 18px;border-radius:22px;background:var(--fill2);font:400 14px/1.35 var(--f-body)}
#accp .kv span{color:var(--dim)}#accp .kv b{font-weight:600;text-align:right;font-variant-numeric:tabular-nums;min-width:0;overflow-wrap:anywhere}
#accp .tg{display:flex;width:100%;align-items:center;gap:12px;text-align:left;min-height:56px;padding:8px 18px 8px 22px;background:var(--fill2);color:var(--fg);border:0;border-radius:999px;font:400 17px var(--f-body);margin-bottom:6px;cursor:pointer}
#accp .tg .st{display:flex;flex-direction:column;min-width:0;flex:1}#accp .tg b{font-weight:600;font-size:16px}#accp .tg i{font-style:normal;font-size:12.5px;opacity:.6;line-height:1.3}
#accp .tg::after{content:"";flex:none;width:50px;height:30px;border-radius:15px;background:rgba(127,127,127,.35) radial-gradient(circle at 15px 50%,#fff 12px,transparent 12.5px) no-repeat 0 50%;background-size:100% 100%;transition:background-color .2s}
#accp .tg.on::after{background:var(--tint) radial-gradient(circle at 35px 50%,#fff 12px,transparent 12.5px) no-repeat 0 50%}
#accp .nt{font:400 12.5px/1.45 var(--f-body);color:var(--dim);padding:8px 8px 0}
#setp .navrow{display:flex;align-items:center;gap:12px;width:100%;min-height:56px;padding:8px 18px 8px 22px;background:var(--fill2);color:var(--fg);border:0;border-radius:999px;font:400 17px var(--f-body);text-align:left;cursor:pointer}
#setp .navrow .st{display:flex;flex-direction:column;min-width:0;flex:1}#setp .navrow b{font-weight:600}#setp .navrow i{font-style:normal;font-size:13px;opacity:.6}
#setp .navrow::after{content:"›";font:300 28px var(--f-body);opacity:.5}
#setp .upd .kv2{display:flex;justify-content:space-between;gap:12px;padding:6px 22px;font:400 14px var(--f-body);color:var(--dim)}#setp .upd .kv2 b{color:var(--fg);font-weight:600}
html.rt #accp{transition:none}
@media(prefers-reduced-motion:reduce){#accp{transition:none}}`;
  document.head.appendChild(st);
  // ---------- страница ----------
  const pg=document.createElement('div');pg.id='accp';pg.hidden=true;pg.setAttribute('role','dialog');pg.setAttribute('aria-label','Математическая точность');
  pg.innerHTML='<div class="ah"><button class="back" aria-label="Назад"><svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M15 5l-7 7 7 7"/></svg></button><h2>Математическая точность</h2></div>'
   +'<div class="hero"><div class="big" id="acScore">–</div><div class="vd" id="acVerdict">Проверка не запускалась</div><div class="vs" id="acSub">Приложение проверяет само себя: время, константы, законы сохранения, релятивность, эфемериды, вращение тел и звёзды.</div><div class="bar"><i id="acBar"></i></div></div>'
   +'<div class="acts"><button class="pri" id="acRun">Проверить заново</button></div><div class="acts card"><button id="acRes">Проверить ресурсы и текстуры</button><button id="acJpl">Загрузить эфемериды JPL</button></div>'
   +'<div class="nt" id="acJplMsg"></div>'
   +'<div class="gh">Материалы NASA и текстуры</div><div class="acts card"><button id="assetUpdate">Проверить и скачать файлы</button><button id="assetReload" hidden>Перезапустить приложение</button></div>'
   +'<p id="assetStatus" class="nt" role="status">Карты и модель «Вояджера-1» доступны офлайн после загрузки. Сеть нужна для восстановления или обновления файлов.</p>'
   +'<div id="acList"></div>'
   +'<div class="gh">Модель физики</div><div class="tgc">'
   +'<button class="tg" id="sGR"><span class="st"><b>Общая теория относительности</b><i>Поправка 1PN к притяжению Солнца: прецессия перигелия Меркурия 43″ за век</i></span></button>'
   +'<button class="tg" id="sJ2"><span class="st"><b>Сплюснутость планет (J2)</b><i>Прецессия орбит спутников из-за экваториального вздутия планеты</i></span></button>'
   +'<button class="tg" id="sAd"><span class="st"><b>Адаптивный шаг интегратора</b><i>Шаг сам уменьшается при сближениях; ошибка оценивается удвоением шага (Йошида-4)</i></span></button></div>'
   +'<div class="gh">Сейчас в приложении</div><div class="kv" id="acLive"></div>'
   +'<div class="gh">Вращение тел</div><div class="kv" id="acSpin"></div>'
   +'<div class="nt">Допуски выбраны честно: они равны точности самих эталонных теорий, а не подогнаны под результат. «Жёлтый» пункт — не ошибка, а предупреждение или недоступная проверка; в итог он не входит.</div>';
  pg.insertAdjacentHTML('beforeend',`<section id="acBHModel" aria-labelledby="acBHTitle">
    <h3 class="gh" id="acBHTitle"></h3>
    <div class="tgc ac-bh-fields">
      <label for="acBHSelect" id="acBHLabel"></label>
      <select id="acBHSelect" aria-describedby="acBHNote"><option value="schwarzschild"></option><option value="kerr"></option></select>
      <div id="acBHSpinRow" hidden>
        <label for="acBHSpin"><span id="acBHSpinLabel"></span> <output id="acBHSpinVal" for="acBHSpin"></output></label>
        <input id="acBHSpin" type="range" min="0" max="0.95" step="0.01">
      </div>
      <p id="acBHNote" class="ac-bh-note"></p>
    </div>
  </section>`);
  const bhSel=pg.querySelector('#acBHSelect'),bhSpin=pg.querySelector('#acBHSpin');
  const bhSetting=id=>pg.querySelector('#'+id);
  function bhSyncSetting(){
    const kerr=BH_PREF.model==='kerr';
    bhSetting('acBHTitle').textContent=mediaText('Модель чёрной дыры','Black hole model');
    bhSetting('acBHLabel').textContent=mediaText('Модель в разделе «Симуляция»','Model used in Simulations');
    bhSel.options[0].textContent=mediaText('Шварцшильд (прежняя)','Schwarzschild (original)');
    bhSel.options[1].textContent=mediaText('Керр','Kerr');
    bhSel.value=BH_PREF.model;
    bhSetting('acBHSpinRow').hidden=!kerr;
    bhSpin.disabled=!kerr;
    bhSpin.value=String(BH_PREF.spin);
    bhSetting('acBHSpinLabel').textContent=mediaText('Спин чёрной дыры a*','Black hole spin a*');
    bhSetting('acBHSpinVal').value=BH_PREF.spin.toFixed(2);
    bhSetting('acBHNote').textContent=kerr
      ?mediaText('Спин меняет изгиб света и положение внутреннего края тонкого диска. Свечение диска условное.','Spin affects light bending and the thin disk’s inner edge. Disk emission is illustrative.')
      :mediaText('Приближённый изгиб света вокруг невращающейся чёрной дыры.','Approximate light bending around a non-rotating black hole.');
  }
  bhSel.onchange=()=>{BH_PREF.model=bhSel.value==='kerr'?'kerr':'schwarzschild';bhSaveModel();bhSyncSetting();};
  bhSpin.oninput=()=>{BH_PREF.spin=bhKerrParameters(bhSpin.valueAsNumber).a;bhSyncSetting();};
  bhSpin.onchange=bhSaveModel;
  new MutationObserver(bhSyncSetting).observe(document.documentElement,{attributes:true,attributeFilter:['lang']});
  bhSyncSetting();
  document.body.appendChild(pg);
  const $a=id=>pg.querySelector('#'+id);
  $a('assetUpdate').onclick=updateMedia;
  $a('assetReload').onclick=()=>location.reload();
  // ---------- переключатели ----------
  const tgs=()=>{$a('sGR').classList.toggle('on',!!PHYS.gr);$a('sJ2').classList.toggle('on',!!PHYS.j2);$a('sAd').classList.toggle('on',!!PHYS.adapt);};
  for(const [id,k] of [['sGR','gr'],['sJ2','j2'],['sAd','adapt']])$a(id).onclick=()=>{PHYS[k]=PHYS[k]?0:1;physSave();physApply();tgs();};
  tgs();
  // ---------- вывод результатов ----------
  const G_ORDER=['Ресурсы'];ACC.T.forEach(t=>{if(!G_ORDER.includes(t.g))G_ORDER.push(t.g);});
  const esc=s=>String(s).replace(/[&<>]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;'}[c]));
  const OPEN=new Set(),XP=new Set();
  function renderList(){
    let h='';
    for(const g of G_ORDER){const ts=ACC.T.filter(x=>x.g===g);
      let p=0,f=0,rows='';
      for(const t of ts){
        const r=ACC.out.res.find(x=>x.t===t);if(r){if(r.st==='pass')p++;else if(r.st==='fail')f++;}
        rows+='<div class="row '+(r?r.st:'run')+(XP.has(t.n)?' xp':'')+'" data-k="'+esc(t.n)+'"><span class="dot"></span><div><b>'+esc(t.n)+'</b>'+(r?'<div class="ln">'+(r.st==='pass'?'✓ ':r.st==='fail'?'✕ ':'• ')+esc(r.line)+'</div>':'<div class="ln" style="color:var(--dim)">'+(t.res?'нажмите «Проверить ресурсы и текстуры»':'ожидание…')+'</div>')+'<p>'+esc(t.why)+'</p></div></div>';}
      const n=p+f;
      h+='<details class="cg" data-g="'+esc(g)+'"'+(OPEN.has(g)||f?' open':'')+'><summary><span class="gt">'+esc(TR(g))+'</span><span class="gs'+(f?' bad':'')+'">'+(n?p+' / '+ts.length:'–')+'</span></summary><div class="cb">'+rows+'</div></details>';}
    $a('acList').innerHTML=h;
  }
  $a('acList').addEventListener('toggle',e=>{const d=e.target;if(d.tagName==='DETAILS'){const g=d.dataset.g;d.open?OPEN.add(g):OPEN.delete(g);}},true);
  $a('acList').addEventListener('click',e=>{const r=e.target.closest('.row');if(!r)return;const k=r.dataset.k;r.classList.toggle('xp');r.classList.contains('xp')?XP.add(k):XP.delete(k);});
  function summary(done,total){total=total||ACC.T.filter(t=>!t.res).length;
    const R=ACC.out.res.filter(r=>!r.t.res),p=R.filter(r=>r.st==='pass').length,f=R.filter(r=>r.st==='fail').length,n=p+f;
    $a('acScore').innerHTML=n?p+'<small>/'+n+'</small>':'–';
    $a('acBar').style.width=(total?done/total*100:0)+'%';$a('acBar').style.background=f?'var(--wa)':'var(--ok)';
    const en=LANG!=='ru';if(!done){$a('acVerdict').textContent=TR('Проверка не запускалась');return;}
    if(done<total){$a('acVerdict').textContent=(en?'Checking… ':'Проверяю… ')+done+(en?' of ':' из ')+total;return;}
    const v=f===0?'Всё сходится':(f<=2?'Есть расхождения':'Нужно внимание');
    $a('acVerdict').textContent=en?(f===0?'All consistent':f<=2?'Some discrepancies':'Needs attention'):v;
    $a('acSub').textContent=f===0?(en?'All '+n+' independent checks passed: physics, time and data agree with the reference values. Run at ':'Все '+n+' независимых проверок пройдены: физика, время и данные согласуются с эталонными значениями. Проверка выполнена ')+new Date(ACC.out.ts).toLocaleTimeString('ru-RU')+'.':(en?'Failed: ':'Не прошло: ')+R.filter(r=>r.st==='fail').map(r=>TR(r.t.n)).join('; ')+'.';
  }
  async function run(){
    const b=$a('acRun');b.disabled=true;b.textContent='Идёт проверка…';ACC.out.res=ACC.out.res.filter(r=>r.t.res);renderList();summary(0,1);
    await ACC.runAll((i,n)=>{renderList();summary(i,n);},'math');
    b.disabled=false;b.textContent='Проверить заново';
  }
  async function runRes(){const b=$a('acRes');b.disabled=true;b.textContent='Проверяю…';await ACC.runAll(()=>renderList(),'res');b.disabled=false;b.textContent='Проверить ресурсы и текстуры';renderList();}
  $a('acRun').onclick=run;$a('acRes').onclick=runRes;
  // ---------- живые показатели ----------
  const f=(x,n=2)=>Math.abs(x)<1e-99?'0':x.toExponential(n).replace('e+','e').replace('.',',');
  const kv=(a,b)=>'<span>'+a+'</span><b>'+b+'</b>';
  function live(){
    if(pg.hidden)return;
    const s=tsScales(Date.now()),e=NBS.eng,o=[];
    o.push(kv('UTC → TAI','+'+s.taiUtc+' с'),kv('TAI → TT','+32,184 с'),kv('TT → TDB',(s.tdbTt*1e3>=0?'+':'')+(s.tdbTt*1e3).toFixed(3).replace('.',',')+' мс'));
    o.push(kv('JD (TDB)',s.jdTDB.toFixed(6).replace('.',',')),kv('T от J2000.0',(s.dTDB/36525).toFixed(8).replace('.',',')+' вв.'));
    o.push(kv('Звёзд в динамике',String(STD.count)));
    const ephSource=NBS.eph&&EPH?EPH.source+' ('+[...new Set(Object.values(EPH.solutions))].join(', ')+')':'Элементы Стэндиша';
    o.push(kv('Начальные условия',ephSource));
    if(e&&NBS.base){const d=e.diag(NBS.base);o.push(kv('Тел в N-body',String(e.n)),kv('Шаг интегратора',((e.hLast||0)*86400).toFixed(e.hLast*86400<10?3:1).replace('.',',')+' с'),kv('ΔE/E',f(d.dE)),kv('ΔL/L',f(d.dL)),kv('|P| / Σmv',f(d.Pn)));}
    const L=(NBS.lag||[]).filter(l=>l.n>0);if(L.length)o.push(kv('Коррекции у L1/L2',L.map(l=>l.o.name+' '+(l.dv/((l.t-l.t0)/365.25)).toFixed(0)+' м/с в год').join(', ')));
    $a('acLive').innerHTML=o.join('');
    $a('acSpin').innerHTML=spinTable().map(r=>kv(r.name,'наклон '+r.eps.toFixed(2).replace('.',',')+'° · прец. '+r.psi.toFixed(1).replace('.',',')+'″/год')).join('');
  }
  setInterval(live,700);
  // ---------- JPL ----------
  $a('acJpl').onclick=async()=>{
    const b=$a('acJpl'),m=$a('acJplMsg');b.disabled=true;m.textContent='Запрашиваю JPL Horizons…';
    try{
      await ephFetchJPL();
      m.textContent='Готово. Планетные эфемериды JPL сохранены, лунная таблица DE440 подключена.';
      if(!ACC.out.running)run();
    }catch(e){m.textContent='Не удалось завершить загрузку и сохранение: '+(e.message||e)+'. Можно повторить попытку.';}
    b.disabled=false;
  };
  // ---------- открытие / закрытие ----------
  let lastFocus=null;
  function open(){lastFocus=document.activeElement;pg.hidden=false;pg.scrollTop=0;pg.style.opacity=0;pg.style.transform='translateY(24px)';requestAnimationFrame(()=>{pg.style.opacity=1;pg.style.transform='none';});renderList();summary(ACC.out.ts?1:0,1);tgs();live();
    if(!ACC.out.ts&&!ACC.out.running)setTimeout(async()=>{await runRes();run();},350);}
  function close(){pg.hidden=true;if(lastFocus&&lastFocus.focus)try{lastFocus.focus();}catch(e){}}
  pg.querySelector('.back').onclick=close;
  addEventListener('keydown',e=>{if(e.key==='Escape'&&!pg.hidden){e.stopPropagation();close();}},true);
  window.accOpen=open;
  // ---------- строка в настройках ----------
  const mh=[...setp.querySelectorAll('.mh')].find(e=>e.textContent==='Карта');
  const wrap=document.createElement('div');
  wrap.innerHTML='<div class="mh">Система</div><div class="grp"><button class="navrow" id="sAcc"><span class="st"><b>Математическая точность</b><i>Самопроверка физики, времени и эфемерид · модель физики</i></span></button></div>';
  while(wrap.firstChild)setp.appendChild(wrap.firstChild);
  setp.querySelector('#sAcc').onclick=open;
})();

