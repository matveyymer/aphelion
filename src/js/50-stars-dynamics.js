// ---- Звёзды и экзопланеты в общей динамике ----
// 1) Ближайшие звёзды: масса, положение (J2000), собственное движение (μα*, μδ, мас/год) и лучевая скорость (км/с) → вектор скорости
//    относительно Солнца; все они вместе с Солнцем идут в одну N-body систему (метод Йошиды-4 с адаптивным шагом) и притягивают друг друга.
//    Данные: Hipparcos/Gaia DR3 (округлены до 3–4 значащих цифр), массы — по литературным оценкам. Звёзд без надёжных данных здесь нет — они остаются неподвижными.
const STAR_DYN={ // id: [μα* мас/год, μδ мас/год, RV км/с, масса M☉]
  proxima:[-3781.7,769.5,-22.2,.1221],barnard:[-802.8,10362.5,-110.5,.144],wolf359:[-3866.4,-2699.2,19.5,.11],lalande:[-580.1,-4776.6,-84.7,.39],
  sirius:[-546.0,-1223.1,-5.5,2.063],luyten:[3385,532,29,.102],ross154:[637,-191,-10.7,.17],ross248:[111,-1595.7,-77.7,.136],epseri:[-975.2,19.5,15.5,.82],
  lacaille:[6767.2,1326.7,9.7,.49],ross128:[606,-1223,-31.1,.168],procyon:[-714.6,-1036.8,-3.2,1.5],cyg61:[4164.2,3249.9,-65.7,.7],
  groom34:[2891.9,411.8,11.6,.38],epsind:[3966.2,-2536.2,-40.4,.76],tauceti:[-1721.1,854.2,-16.6,.78],trappist1:[930.9,-478.5,-54,.0898],
  teegarden:[3429.1,-3805.5,68.3,.097],struve2398:[-1311.7,1792.3,-1.3,.33],gl876:[957.7,-673.6,-2.1,.346],gl1061:[745.7,-373.3,1.5,.125],
  yzceti:[1205.1,637.5,28.1,.13],wolf1061:[-94.2,-1183.9,-21.8,.304],gl832:[-45.9,-816.9,12.7,.449],
  acbar:[-3649.6,624.3,-22.3,1.988], // центр масс α Центавра A+B (A 1,079 + B 0,909 M☉); собственное движение — по массам компонентов
  luhman:[-2762,354,23.1,.034],cnc55:[-485.4,-234.3,27.6,.94],peg51:[207.3,60.2,-33.1,1.11]
};
const STD={e:null,ids:[],count:0};
const STD_X={acbar:{p3:BAR,dly:4.37}}; // служебные тела звёздной системы без собственного объекта
function stdInit(d){
  const e=new NBody();e.add(NB_GMSUN*(1+Object.keys(NB_RATIO).slice(0,9).reduce((u,i)=>u+1/NB_RATIO[i],0)),[0,0,0],[0,0,0]);STD.ids=[]; // Солнце вместе с планетами
  for(const id in STAR_DYN){
    const o=byId[id]||STD_X[id];if(!o||!o.p3||!o.dly&&!o.dist)continue;
    const [ma,md,rv,m]=STAR_DYN[id],P=o.p3,r=Math.hypot(P[0],P[1],P[2]),pc=r/206264.806; // а.е. → пк
    const k=4.74047*pc/1000; // мас/год → км/с
    // единичные векторы экваториальной системы по положению звезды (переводим эклиптические координаты обратно)
    const ce=Math.cos(OBL),se=Math.sin(OBL),X=P[0]/r,Y=(P[1]*ce-P[2]*se)/r,Z=(P[1]*se+P[2]*ce)/r;
    const ra=Math.atan2(Y,X),de=Math.asin(Z);
    const ea=[-Math.sin(ra),Math.cos(ra),0],en=[-Math.cos(ra)*Math.sin(de),-Math.sin(ra)*Math.sin(de),Math.cos(de)];
    const va=ma*k,vd=md*k,v=[0,1,2].map(i=>rv*[X,Y,Z][i]+va*ea[i]+vd*en[i]);
    const ve=[v[0],v[1]*ce+v[2]*se,-v[1]*se+v[2]*ce].map(c=>c*86400/KM_AU); // км/с → а.е./сут (эклиптика)
    e.add(NB_GMSUN*m,P.slice(),ve);STD.ids.push(id);
  }
  e.t=0;e.adapt=true;e.eta=.002;e.etaMax=.02;e.hmax=365;e.hmin=1;e.tol=1e-6;e.ctl=8;
  STD.base=e.diag();STD.e=e;STD.count=STD.ids.length;STD.x0=e.x.map(a=>a.slice());
  e.advanceTo(d,365);
}
function stdStep(d){
  if(!STD.e){stdInit(d);}
  const e=STD.e;
  if(d-e.t>=.5)e.advanceTo(d,365); // крупнее шаги — иначе потеря точности: звёзды на ~10⁶ а.е., а сдвиг за кадр ~10⁻⁹ а.е.
  const dt=d-e.t,s=e.x[0],sv=e.v[0];
  STD.ids.forEach((id,i)=>{const o=byId[id]||STD_X[id],k=i+1,p=o.p3;
    p[0]=e.x[k][0]+e.v[k][0]*dt-(s[0]+sv[0]*dt);p[1]=e.x[k][1]+e.v[k][1]*dt-(s[1]+sv[1]*dt);p[2]=e.x[k][2]+e.v[k][2]*dt-(s[2]+sv[2]*dt);});
}
{const _pa2=placeAll;placeAll=function(d){stdStep(d);_pa2(d);};}
// 2) Динамика экзопланет: оценённые массы дают возмущения, нижние пределы не используются как точные массы.
{
  const GE=398600.4418,GJ=126686534;
  for(const o of OBJS){
    if(!o.exo||!o.massTxt||/^\s*от\s/i.test(o.massTxt))continue;
    const m=/(\d+(?:[.,]\d+)?)\s+масс\S*\s+(Земли|Юпитера)/.exec(o.massTxt);if(!m)continue;
    MOON_GM[o.id]=parseFloat(m[1].replace(',','.'))*(m[2]==='Земли'?GE:GJ);
  }
  NBS.eng=null;
}

// Звёзды притягивают Солнечную систему: их приливное влияние входит в главный N-body (список ext использует живые массивы положений p3)
function stdCouple(){
  const e=NBS.eng;if(!e||e.__stars===STD.e)return;
  e.ext=STD.ids.map((id,i)=>({gm:NB_GMSUN*STAR_DYN[id][3],R:(byId[id]||STD_X[id]).p3}));e.__stars=STD.e;
}
{const _pa4=placeAll;placeAll=function(d){stdCouple();_pa4(d);};}
Object.assign(I18N.en,{
'Время':'Time','Константы и математика':'Constants and math','Законы сохранения':'Conservation laws','Релятивность':'Relativity','Эфемериды':'Ephemerides','Вращение тел':'Body rotation','Звёзды':'Stars','Ресурсы':'Resources',
'Эпоха J2000.0 (TT − UTC)':'Epoch J2000.0 (TT − UTC)','Часы показывают UTC, а эфемериды заданы в TDB. На 1 января 2000 года разница обязана быть 64,184 с (32 с високосных + 32,184 с).':'Clocks show UTC while ephemerides use TDB. On 1 January 2000 the offset must be 64.184 s (32 leap seconds + 32.184 s).',
'Високосные секунды сейчас':'Leap seconds today','TAI − UTC на конец 2026 года должно быть ровно 37 с (после 2017 года високосных секунд не добавляли).':'TAI − UTC at the end of 2026 must be exactly 37 s (no leap seconds were added after 2017).',
'TT − TAI = 32,184 с':'TT − TAI = 32.184 s','Эта разность по определению постоянна. Если она «плывёт», время считается неправильно.':'This difference is constant by definition. If it drifts, time is computed wrongly.',
'TDB − TT: амплитуда 1,657 мс':'TDB − TT: amplitude 1.657 ms','Из-за движения Земли по эллипсу барицентрическое время отличается от земного на ±1,657 мс в течение года.':'Because Earth moves on an ellipse, barycentric time differs from terrestrial time by ±1.657 ms over a year.',
'Юлианская дата эпохи J2000.0':'Julian date of epoch J2000.0','Момент 2000-01-01 12:00 TT обязан давать JD = 2 451 545,000000 (с точностью около 2 мс).':'The moment 2000-01-01 12:00 TT must give JD = 2 451 545.000000 (accurate to about 2 ms).',
'Постоянная тяготения Солнца':'Solar gravitational constant','GM☉ = k² = 0,01720209895², постоянная Гаусса — основа всех орбит (а.е.³/сут²).':'GM☉ = k² = 0.01720209895², the Gaussian constant — the basis of all orbits (AU³/day²).',
'Скорость света в а.е./сут':'Speed of light in AU/day','299 792,458 км/с, пересчитанные в а.е. за сутки. Нужна для поправок общей теории относительности.':'299,792.458 km/s converted to AU per day. Needed for general-relativity corrections.',
'Уравнение Кеплера':"Kepler's equation",'Для эксцентриситетов 0,1…0,99 и 4000 случайных аномалий остаток уравнения E − e·sinE − M не должен превышать 1e-10.':'For eccentricities 0.1…0.99 and 4000 random anomalies the residual E − e·sinE − M must not exceed 1e-10.',
'Геометрия орбиты':'Orbit geometry','Расстояние от Солнца по формуле r = a(1 − e·cosE) должно совпадать с длиной вектора положения (поворот осей орбиты его не меняет).':'The Sun distance r = a(1 − e·cosE) must equal the length of the position vector (rotating orbit axes does not change it).',
'Энергия (200 лет)':'Energy (200 years)','Солнце + 4 планеты считаются 200 лет с шагом 0,5 сут. В замкнутой системе полная энергия не должна меняться; допустимо 1e-8.':'The Sun + 4 planets are integrated for 200 years with a 0.5-day step. In a closed system total energy must not change; 1e-8 is allowed.',
'Момент импульса (200 лет)':'Angular momentum (200 years)','Закон вращения: суммарный момент импульса остаётся неизменным (допуск 1e-10).':'Law of rotation: total angular momentum stays constant (tolerance 1e-10).',
'Импульс системы (200 лет)':'System momentum (200 years)','Центр масс не должен «уплывать»: |P| / Σmv < 1e-12.':'The centre of mass must not drift: |P| / Σmv < 1e-12.',
'Рабочая модель приложения':"The app's live model",'Тот же контроль для настоящей модели (все планеты, Луна, пояса), с момента её запуска. Допуск 1e-6 — часть сил внешние (звёзды).':'The same check for the real model (all planets, Moon, belts) since it started. Tolerance 1e-6 — some forces are external (stars).',
'Прецессия перигелия Меркурия (ОТО)':"Mercury's perihelion precession (GR)",'Знаменитая проверка Эйнштейна: орбита Меркурия из-за кривизны пространства поворачивается на 42,98″ за век. Считаем две модели — с ОТО и без — и вычитаем.':"Einstein's famous test: Mercury's orbit rotates by 42.98″ per century because of spacetime curvature. We run two models, with and without GR, and subtract.",
'Сплюснутость планеты (J2)':'Planet oblateness (J2)','Спутник на орбите вокруг сплюснутой планеты медленно поворачивает плоскость орбиты. Сравниваем с формулой теории (допуск 3 %).':"A satellite around an oblate planet slowly rotates its orbital plane. Compared with the theory formula (3 % tolerance).",
'Адаптивный шаг точнее фиксированного':'Adaptive step beats fixed step','Комета на вытянутой орбите (e = 0,97): с переменным шагом энергия сохраняется лучше, чем с постоянным.':'A comet on an elongated orbit (e = 0.97): with a variable step energy is conserved better than with a constant one.',
'Внутренние планеты: 20 лет полёта N-body':'Inner planets: 20 years of N-body','Численная модель стартует из элементов Стэндиша 20 лет назад, летит до сегодня и сравнивается с их же аналитической теорией. Расхождение — суммарная ошибка интегратора и самих элементов.':"The numerical model starts from Standish elements 20 years ago, runs to today and is compared with the same analytic theory. The difference is the combined error of the integrator and the elements.",
'Внешние планеты: 20 лет полёта N-body':'Outer planets: 20 years of N-body','У Юпитера…Нептуна элементы Стэндиша точны хуже, а великое неравенство Юпитера и Сатурна даёт колебания до сотых а.е. — допуск шире.':"Standish elements are less accurate for Jupiter…Neptune and the Jupiter–Saturn great inequality adds oscillations of hundredths of an AU — hence a wider tolerance.",
'Источник начальных условий':'Source of initial conditions','Чем точнее стартовые данные, тем точнее вся модель. Лучший вариант — таблицы JPL DE440/441.':'The more accurate the starting data, the more accurate the whole model. Best: JPL DE440/441 tables.',
'Прецессия оси Земли':"Earth's axial precession",'Ось Земли описывает конус за ≈ 26 000 лет: 50,3″ в год. Её тянут Солнце и Луна за экваториальное вздутие.':"Earth's axis traces a cone in ≈ 26,000 years: 50.3″ per year. The Sun and Moon pull on the equatorial bulge.",
'Прецессия оси Венеры':"Venus's axial precession",'Венера вращается назад, и её ось прецессирует в обратную сторону (≈ −44,7″ в год).':'Venus rotates backwards and its axis precesses the opposite way (≈ −44.7″ per year).',
'Прецессия оси Марса':"Mars's axial precession",'У Марса ось «шатается» медленнее всего: ≈ 7,6″ в год (по данным космических аппаратов).':"Mars's axis wobbles slowest: ≈ 7.6″ per year (from spacecraft data).",
'Наклон оси Земли к эклиптике':"Earth's axial tilt",'Сегодня около 23,436°, медленно уменьшается (≈ −47″ за век).':'About 23.436° today, slowly decreasing (≈ −47″ per century).',
'Звёздные сутки Земли':"Earth's sidereal day",'23 ч 56 мин 4,09 с = 0,99726958 суток — период вращения относительно звёзд.':'23 h 56 min 4.09 s = 0.99726958 days — the rotation period relative to the stars.',
'Расстояние до Луны':'Distance to the Moon','Орбита Луны эллиптическая: расстояние между Землёй и Луной всегда 356–407 тыс. км.':"The Moon's orbit is elliptical: the Earth–Moon distance is always 356–407 thousand km.",
'Звёзд в общей динамике':'Stars in the common dynamics','Каждая звезда имеет массу, положение и скорость (Hipparcos/Gaia) и участвует в расчёте приливов.':'Each star has mass, position and velocity (Hipparcos/Gaia) and takes part in the tidal calculation.',
'Собственное движение звезды Барнарда':"Barnard's Star proper motion",'Самая быстрая звезда неба смещается на 10,394″ в год (Gaia DR3). Проверяем таблицу данных.':'The fastest star in the sky moves 10.394″ per year (Gaia DR3). Checks the data table.',
'Текстуры планет загружены':'Planet textures loaded','Фотографические карты поверхностей. Без них планеты рисуются однотонными. Проверяется, что каждый файл найден и передан в видеокарту.':'Photographic surface maps. Without them planets are drawn flat. Checks that every file is found and uploaded to the GPU.',
'Текстуры 8K доступны':'8K textures available','Файлы tex/hi/* нужны режиму «Макс. 8K». Проверяется, что они лежат рядом с приложением.':'Files tex/hi/* are needed for the “Max 8K” mode. Checks that they sit next to the app.',
'Видеокарта и WebGL':'GPU and WebGL','Максимальный размер текстуры определяет, какие карты можно показать: 8192 пикселей нужно для 8K.':'Maximum texture size decides which maps can be shown: 8192 pixels are needed for 8K.',
'Музыка из папки приложения':"Music from the app folder",'Треки лежат в папке music и перечислены в playlist.json (его создаёт сборка).':'Tracks live in the music folder and are listed in playlist.json (created by the build).',
'Память приложения':'App storage','Настройки, обновления и эфемериды хранятся в localStorage. Проверяем запись и чтение.':'Settings, updates and ephemerides are kept in localStorage. Checks writing and reading.',
'Версия приложения':'App version','Номер сборки внутри приложения и источник — встроенная или загруженная из GitHub.':'Build number inside the app and its source — built-in or downloaded from GitHub.',
'Математическая точность':'Mathematical accuracy','Проверка':'Check','Система':'System','Обновления':'Updates','Назад':'Back',
'Самопроверка физики, времени и эфемерид · модель физики':'Self-check of physics, time and ephemerides · physics model',
'Проверка не запускалась':'Check has not run','Приложение проверяет само себя: время, константы, законы сохранения, релятивность, эфемериды, вращение тел и звёзды.':'The app checks itself: time, constants, conservation laws, relativity, ephemerides, body rotation and stars.',
'Проверить заново':'Run again','Проверить ресурсы и текстуры':'Check resources and textures','Загрузить эфемериды JPL':'Load JPL ephemerides','Идёт проверка…':'Checking…','Проверяю…':'Checking…',
'Модель физики':'Physics model','Сейчас в приложении':'Live in the app','Вращение тел ':'Body rotation',
'Общая теория относительности':'General relativity','Поправка 1PN к притяжению Солнца: прецессия перигелия Меркурия 43″ за век':'1PN correction to the Sun’s pull: Mercury’s perihelion precession 43″ per century',
'Сплюснутость планет (J2)':'Planet oblateness (J2)','Прецессия орбит спутников из-за экваториального вздутия планеты':"Precession of satellite orbits due to the planet's equatorial bulge",
'Адаптивный шаг интегратора':'Adaptive integrator step','Шаг сам уменьшается при сближениях; ошибка оценивается удвоением шага (Йошида-4)':'The step shrinks by itself during close approaches; error is estimated by step doubling (Yoshida-4)',
'Допуски выбраны честно: они равны точности самих эталонных теорий, а не подогнаны под результат. «Жёлтый» пункт — не ошибка, а предупреждение или недоступная проверка; в итог он не входит.':'Tolerances are honest: they equal the accuracy of the reference theories themselves and are not tuned to the result. A “yellow” item is not an error but a warning or an unavailable check; it is not counted in the total.',
'Автоматически с GitHub':'Automatically from GitHub','Веб-часть приложения скачивается сама и применяется при запуске':'The app’s web part downloads itself and is applied on launch',
'Версия':'Version','Последняя проверка':'Last check','Проверить сейчас':'Check now','Перезапустить и применить':'Restart and apply','Откроется новая версия':'The new version will open',
'Скачает новую веб-часть из репозитория GitHub':'Downloads the new web part from the GitHub repository','В браузере обновляется сама страница; автозагрузка работает в приложении iOS/Windows':'In a browser the page itself updates; auto-download works in the iOS/Windows app',
'О симуляции':'About the simulation','Пресет графики':'Graphics preset','Карта':'Map'
});

