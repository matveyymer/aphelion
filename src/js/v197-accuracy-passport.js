// ---- v197: per-body accuracy passport ----
// Classification follows placeAll(): spacecraft track or edge blend is the last
// position override, then local systems / main N-body, then catalogue models.
function apPassportOrbit(b,d,s){
  const id=b.id,track=s.tracks?.[id];
  const out=(kind,detail='',init='')=>({kind,detail,init});
  if(track&&Array.isArray(track.states)&&track.states.length>=2&&Number.isFinite(track.first)&&track.step>0){
    const last=track.first+track.step*(track.states.length-1);
    if(d>=track.first&&d<=last)return out('track',track.solution||'JPL Horizons');
    if(d>track.first-7&&d<last+7)return out('blend',track.solution||'JPL Horizons');
  }
  if(id==='sun'||b.fixed)return out('origin');
  if(s.binary&&(s.binary.A?.id===id||s.binary.B?.id===id))return out('binary');
  for(const q of s.subs||[]){
    const k=q.sats.findIndex(o=>o.id===id);
    if(k>=0){
      const gm=q.e?.gm?.[k+1],init=id==='moon'&&s.lunar?'DE440s':'';
      return out(gm>0?'satMass':gm===0?'satTest':'satUnknown',q.host?.name||'',init);
    }
  }
  const k=s.index?.[id],gm=k===undefined?undefined:s.engine?.gm?.[k];
  if(k!==undefined&&Number.isFinite(gm)){
    const init=s.ephemerisUsed&&s.ephemeris?.bodies?.[id]?(s.ephemeris.solutions?.[id]||s.ephemeris.source||'JPL'):'';
    const hosts=(s.subs||[]).some(q=>q.helio&&q.host?.id===id);
    if(b.mode==='lag')return out('lagNbody','',init);
    return out(gm>0?'mainMass':'mainTest',hosts?'centreCorrection':'',init);
  }
  if((s.starIds||[]).includes(id))return out('star');
  if(b.mode==='kep'||b.Lr!==undefined)return out('kepler');
  if(b.mode==='moon')return out('moonElements',b.parent?.name||'');
  if(b.mode==='lag')return out('lagApprox');
  if(b.mode==='bin')return out('binaryElements');
  if(b.mode==='fixed')return out('radial');
  if(b.mode==='static')return out('static');
  return out('unknown');
}
const AP_PASSPORT_MODE_TEXT={
  track:['JPL Horizons: интерполяция траектории','JPL Horizons: interpolated trajectory'],
  blend:['Переход от трека Horizons к расчётной модели','Blend between the Horizons track and the calculated model'],
  origin:['Начало гелиоцентрической системы координат','Origin of the heliocentric coordinate system'],
  binary:['Отдельная двухтельная подсистема Альфы Центавра','Separate Alpha Centauri two-body subsystem'],
  satMass:['Локальная N-body: массивное тело','Local N-body: massive body'],
  satTest:['Локальная N-body: пробное тело (GM = 0)','Local N-body: test body (GM = 0)'],
  satUnknown:['Локальная N-body: масса не определена','Local N-body: mass undetermined'],
  mainMass:['N-body Солнечной системы: массивное тело','Solar System N-body: massive body'],
  mainTest:['N-body Солнечной системы: пробное тело (GM = 0)','Solar System N-body: test body (GM = 0)'],
  lagNbody:['Пробное тело в N-body; модель коррекций у L1/L2','N-body test body; modelled station-keeping near L1/L2'],
  star:['Отдельная N-body модель окрестных звёзд','Separate nearby-star N-body model'],
  kepler:['Приближённая орбита по элементам','Approximate orbit from elements'],
  moonElements:['Аналитическая орбита относительно родителя','Analytic orbit relative to parent'],
  lagApprox:['Приближённая траектория у точки Лагранжа','Approximate path near a Lagrange point'],
  binaryElements:['Аналитическая орбита двойной звезды','Analytic binary orbit'],
  radial:['Радиальное приближение','Radial approximation'],
  static:['Неподвижная точка каталога в этой модели','Fixed catalogue point in this model'],
  unknown:['Источник не определён','Source not determined']
};
// Horizons jup365_merged; geometric, Jupiter center 500@599, ECLIPJ2000,
// ICRF; AU, 2026-Jan-01 and 02 00:00 TDB. Used only for validation,
// never as inputs to placeObj or the live solver.
const AP_JUPITER_DATES=[2461041.5,2461042.5];
const AP_JUPITER_CHECK={
  io:[[.002481204857655842,-.001345564381596492,-.00001316300073474396],[-.002797235129007528,.0002846570091410227,-.00002933154677459559]],
  europa:[[.0005518136355495705,-.004475513211863257,-.0001276109045920362],[.004208761435952551,.001430573569080878,.0001330005194254134]],
  ganymede:[[.006763975676560433,-.002298529012984709,.00001018737015835592],[.006086325259602214,.003749859381194295,.0002313746572098249]],
  callisto:[[.00006945938950932687,.01256119740932390,.0003940643301920179],[-.004568385020347098,.01174098292790093,.0003058874599665301]]
};
const AP_MOON_CHECK=[.0009647578994045626,.002201875129333777,.0002122555367574619];
function apPassportDelta(a,b){
  if(!a||!b||a.length<3||b.length<3||![...a.slice(0,3),...b.slice(0,3)].every(Number.isFinite))return null;
  return Math.hypot(a[0]-b[0],a[1]-b[1],a[2]-b[2])*149597870.7;
}
function apPassportAxis(b,tr){
  const id=b.id;
  if(b.isCraft)return tr('Измеренная ориентация аппарата в карте не моделируется.','Measured spacecraft attitude is not modelled in the map.');
  if(b.ns)return tr('Период взят из наблюдений; наклон и направление лучей иллюстративные.','Observed spin period; the tilt and beam geometry are illustrative.');
  if(id==='mercury'&&SPC.m)return tr('Ось приближена сглаженной нормалью его рассчитанной орбиты.','The axis is approximated by the smoothed normal of its calculated orbit.');
  if(id==='moon')return tr('Приближение состояния Кассини; синхронное вращение.','Cassini-state approximation; synchronous spin.');
  if(SPS.ax[id])return tr('Полюс J2000 и расчётная прецессия; не полная модель ориентации.','J2000 pole with modelled precession, not a full orientation solution.');
  if(PB[id]||['sun','venus','ceres'].includes(id))return tr('Направление полюса задано для J2000.','The pole direction is defined for J2000.');
  if(AXN[id]&&b.parent&&b.mode==='moon')return tr('Ось взята от родительского тела, а не измерена отдельно.','The parent body’s pole is used, not a separately measured pole.');
  if(AXN[id])return tr('Ось приближена нормалью орбиты.','The axis is approximated by the orbital normal.');
  return tr('В отрисовке используется условная ось.','Rendering uses an illustrative axis.');
}
function apPassportLighting(b,tr){
  if(b.cat==='star')return tr('Собственное свечение звезды.','Self-emitting star.');
  if(b.isCraft||!b.rkm)return tr('Показана модель или метка, а не проверенная карта света на поверхности.','Displays a model or marker, not a validated surface-light map.');
  const s=hostStar(b),host=s?TR(s.name):tr('Солнце','Sun');
  const notes=[];
  if(!GLOK)notes.push(tr('Без WebGL текстурный режим использует приближённую 2D-тень; однотонный круг не рассчитывает свет.','Without WebGL the textured renderer uses an approximate 2D shadow; a flat marker has no directional lighting.'));
  if(b.exo)notes.push(tr('Учитывается один источник, без полной модели освещения системы.','One light source is used, not a full multiple-star lighting model.'));
  return tr('Источник направленного света: ','Directional light source: ')+host+'. '+notes.join(' ');
}
let apReferenceTracks=null;
function apPackagedHorizons(){
  // Same-origin, bundled asset only, not a live request to Horizons.
  if(!apReferenceTracks)apReferenceTracks=fetch('ephem/horizons.json').then(r=>r.ok?r.json():null).then(j=>ephValid(j)&&j.source==='JPL Horizons'?j:null).catch(()=>null);
  return apReferenceTracks;
}
async function apPassportChecks(b,d,tr){
  const make=(title,detail,rows)=>({title,detail,rows});
  const id=b.id;
  const date=(jd)=>new Date((jd-2440587.5)*86400000).toISOString().slice(0,10);
  if(AP_JUPITER_CHECK[id]&&b.parent?.id==='jupiter'){
    const rows=AP_JUPITER_DATES.map((jd,i)=>{
      // Run the same analytic seed function on a detached body. The displayed
      // N-body state has a history that this snapshot does not reconstruct.
      const copy={...b,parent:{id:'jupiter',pos:[0,0],z:0}};
      placeObj(copy,jd-2451545);
      return [date(jd),apPassportDelta([...copy.pos,copy.z||0],AP_JUPITER_CHECK[id][i])];
    });
    return make(tr('Стартовая орбита ↔ JPL Horizons','Seed orbit vs JPL Horizons'),tr('JUP365, относительно центра Юпитера. Это расхождение начальной аналитической орбиты на двух датах, не ошибка текущего N-body кадра.','JUP365, relative to Jupiter’s centre. This is the analytic seed’s difference at two epochs, not an error for the current N-body frame.'),rows);
  }
  if(id==='moon'){
    // The separate DE440s file covers the same state and frame as this DE441 fixture.
    const p=lunarState(LUNAR,AP_JUPITER_DATES[0]-2451545)?.[0],km=apPassportDelta(p,AP_MOON_CHECK);
    if(km!==null)return make(tr('Положение в эфемеридах: DE440s ↔ Horizons DE441','Ephemeris position: DE440s vs Horizons DE441'),tr('Относительно центра Земли. Сравнение двух решений JPL, не ошибка текущего кадра.','Relative to Earth’s centre. A comparison of two JPL solutions, not a current-frame error.'),[[date(AP_JUPITER_DATES[0]),km]]);
  }
  if(b.Lr!==undefined&&!b.fixed){
    const data=await apPackagedHorizons(),ref=data?.bodies?.[id];
    if(ref){
      const target=Number.isFinite(d)?d:0;
      const indices=data.epochs.map((t,i)=>[Math.abs(t-target),i]).sort((a,b)=>a[0]-b[0]).slice(0,2).sort((a,b)=>a[1]-b[1]);
      const rows=indices.map((pair)=>{
        const i=pair[1],epoch=data.epochs[i],copy={...b};
        place(copy,epoch);
        return [date(epoch+2451545),apPassportDelta([...copy.pos,copy.z||0],ref[i])];
      });
      return make(tr('Элементы Стэндиша ↔ JPL Horizons','Standish elements vs JPL Horizons'),tr('Гелиоцентрические векторы, эклиптика J2000. Проверяется запасная стартовая модель относительно соответствующей точки JPL (для Земли — барицентр Земля–Луна), не текущий N-body кадр.','Heliocentric vectors, J2000 ecliptic. The fallback seed is compared to the matching JPL point (the Earth–Moon barycentre for Earth), not to the current N-body frame.'),rows);
    }
  }
  if(CRAFT_EPH?.[id])return make(tr('Независимого эталона нет','No independent reference'),tr('В пределах трека приложение использует сами данные Horizons; совпадение с ними не было бы независимой проверкой.','Within coverage the app uses Horizons data itself; matching those input points is not an independent check.'),[]);
  return make(tr('Эталонные векторы не включены','Reference vectors are not bundled'),tr('Для этого объекта нет контрольных дат с независимым эталоном. Число в километрах не выводится.','No independent reference epochs are bundled for this object. No kilometre error is reported.'),[]);
}
let apPassportDialog=null;
function openAccuracyPassport(body){
  if(!body||apPassportDialog?.isConnected)return;
  const tr=(ru,en)=>document.documentElement.lang==='en'?en:ru,lang=tr('ru','en');
  const prior=document.activeElement,d=typeof tsim==='number'?tsim:dayNow();
  if(!document.getElementById('apAccuracyPassportStyle')){
    const style=document.createElement('style');style.id='apAccuracyPassportStyle';
    style.textContent=`
#apAccuracyPassport{box-sizing:border-box;width:min(92vw,38rem);max-height:85vh;max-height:85dvh;padding:0;overflow:auto;color:#eef3ff;background:#111824;border:1px solid #637fa366;border-radius:1.15rem;box-shadow:0 18px 80px #0009;font:inherit}
#apAccuracyPassport::backdrop{background:#030711b8;backdrop-filter:blur(5px)}
#apAccuracyPassport header{display:flex;align-items:flex-start;justify-content:space-between;gap:.9rem;padding:1.06rem 1rem .3rem}
#apAccuracyPassport h2,#apAccuracyPassport h3,#apAccuracyPassport p{margin:0}
#apAccuracyPassport h2{font-size:1.08rem}
#apAccuracyPassport h3{font-size:.91rem}
#apAccuracyPassport .ap-ident{color:#91b9e8;margin-top:.22rem;font-size:.84rem}
#apAccuracyPassport .ap-close{flex:none;min-width:44px;min-height:44px;padding:.45rem .6rem;border:1px solid #91b9e850;background:#1c2940;color:#eef3ff;border-radius:.65rem;font:inherit;cursor:pointer}
#apAccuracyPassport .ap-list{display:grid;gap:.6rem;margin:0;padding:.55rem 1rem 1rem}
#apAccuracyPassport .ap-section{background:#1d2940;border-radius:.65rem;padding:.67rem .74rem;min-width:0;overflow-wrap:anywhere}
#apAccuracyPassport .ap-section p{font-size:.85rem;line-height:1.45;margin-top:.26rem;color:#d0dcf2}
#apAccuracyPassport table{width:100%;border-collapse:collapse;margin:.5rem 0 0;font-size:.84rem} #apAccuracyPassport td,#apAccuracyPassport th{text-align:left;padding:.35rem .25rem;border-top:1px solid #91b9e850} #apAccuracyPassport th{color:#a4c9f3} #apAccuracyPassport td:last-child{font-variant-numeric:tabular-nums}
#apAccuracyPassport a{color:#a4c9ff;display:inline-block;margin-top:.5rem} #apAccuracyPassport :focus-visible{outline:2px solid #a4c9ff;outline-offset:2px}
`;
    document.head.appendChild(style);
  }
  const node=(tag,text,cls)=>{const e=document.createElement(tag);if(text!==undefined)e.textContent=text;if(cls)e.className=cls;return e;};
  const modal=node('dialog');modal.id='apAccuracyPassport';modal.setAttribute('aria-labelledby','apAccuracyPassportTitle');apPassportDialog=modal;
  const header=node('header'),titles=node('div'),title=node('h2',tr('Паспорт точности','Accuracy passport'));
  title.id='apAccuracyPassportTitle';titles.append(title,node('p',TR(body.name),'ap-ident'));
  const close=node('button',tr('Закрыть','Close'),'ap-close');close.type='button';header.append(titles,close);
  const list=node('div',undefined,'ap-list');
  const section=(heading,copy)=>{const box=node('section',undefined,'ap-section');box.append(node('h3',heading));if(copy)box.append(node('p',copy));list.append(box);return box;};
  const orbit=apPassportOrbit(body,d,{tracks:CRAFT_EPH,binary:NBS.bin,subs:NBS.subs,index:NBS.idx,engine:NBS.eng,ephemerisUsed:NBS.eph,ephemeris:EPH,starIds:STD.e?STD.ids:[],lunar:Boolean(lunarState(LUNAR,d))});
  const label=tr(...AP_PASSPORT_MODE_TEXT[orbit.kind]);
  const txt=orbit.detail==='centreCorrection'?tr('Положение центра уточняется относительно барицентра подсистемы спутников.','The centre is corrected relative to its satellite subsystem barycentre.'):orbit.detail;
  let extra=orbit.init?' '+tr('Эфемериды задают начальное состояние: ','Ephemerides seed the initial state: ')+orbit.init+'.':'';
  if(!extra&&['mainMass','mainTest','satMass','satTest'].includes(orbit.kind))extra=' '+tr('Начальные условия взяты из орбитальной модели, а не из готового трека.','Initial conditions come from an orbital model, not a ready-made track.');
  section(tr('Движение сейчас','Current motion'),label+'.'+(txt?' '+txt:'')+extra);
  section(tr('Ось вращения','Spin axis'),apPassportAxis(body,tr));
  section(tr('Освещение','Lighting'),apPassportLighting(body,tr));
  const refs=section(tr('Контрольные даты','Reference epochs'),tr('Подготавливаю сравнение…','Preparing comparison…'));refs.setAttribute('aria-live','polite');
  modal.append(header,list);document.body.append(modal);
  const finish=()=>{window.removeEventListener('keydown',esc,true);if(apPassportDialog===modal)apPassportDialog=null;modal.remove();if(prior?.isConnected)prior.focus({preventScroll:true});};
  const dismiss=()=>{if(modal.open&&typeof modal.close==='function')modal.close();else finish();};
  const esc=e=>{if(e.key==='Escape'&&modal.isConnected){e.preventDefault();e.stopImmediatePropagation();dismiss();}};
  close.addEventListener('click',dismiss);modal.addEventListener('close',finish,{once:true});
  modal.addEventListener('cancel',e=>{e.preventDefault();dismiss();});window.addEventListener('keydown',esc,true);
  if(typeof modal.showModal==='function')modal.showModal();else{modal.setAttribute('open','');modal.setAttribute('role','dialog');modal.style.position='fixed';modal.style.zIndex='99999';modal.style.inset='0';}
  close.focus({preventScroll:true});
  apPassportChecks(body,d,tr).then(({title,detail,rows})=>{
    if(!modal.isConnected)return;
    refs.replaceChildren(node('h3',title),node('p',detail));
    const counted=rows.filter(([,km])=>Number.isFinite(km));
    if(!counted.length)return;
    const table=node('table'),head=node('thead'),h=node('tr'),bd=node('tbody');
    for(const text of [tr('Дата (TDB)','Date (TDB)'),tr('Расхождение','Difference')]){const th=node('th',text);th.scope='col';h.append(th);}
    head.append(h);table.append(head,bd);
    for(const [date,km] of counted){
      const row=node('tr'),display=km===0?'0':km<.001?'< 0.001':new Intl.NumberFormat(lang,{maximumFractionDigits:km<1?3:1}).format(km);
      row.append(node('td',date),node('td',display+' '+tr('км','km')));bd.append(row);
    }
    const a=node('a',tr('Источник: JPL Horizons','Source: JPL Horizons'));a.href='https://ssd.jpl.nasa.gov/horizons/';a.target='_blank';a.rel='noopener';
    refs.append(table,a);
  }).catch(()=>{if(modal.isConnected)refs.replaceChildren(node('h3',tr('Контрольные даты','Reference epochs')),node('p',tr('Эталон недоступен.','Reference unavailable.')));});
}
