// Скачивает из JPL Horizons (DE440/DE441) гелиоцентрические положения и скорости планет на 1 января каждого года 2000–2070
// и пишет www/ephem/de.json. Приложение берёт ближайшую эпоху как начальные условия N-body и интегрирует до текущего момента.
// Запуск: node tools/fetch-ephemeris.mjs  (нужен интернет, Node 18+). Без файла приложение использует элементы Стэндиша.
// Три способа запроса (если Horizons не принял один формат — пробуется следующий): список эпох, шаг «1 y», отдельные запросы.
import {mkdirSync,writeFileSync} from 'node:fs';
const URL_=process.env.HORIZONS_URL||'https://ssd.jpl.nasa.gov/api/horizons.api';
const IDS={mercury:199,venus:299,earth:399,mars:499,jupiter:599,saturn:699,uranus:799,neptune:899,pluto:999};
const Y0=+process.env.EPH_Y0||2000,Y1=+process.env.EPH_Y1||2070,jd=y=>2451544.5+Math.round((Date.UTC(y,0,1)-Date.UTC(2000,0,1))/864e5);
const want=[];for(let y=Y0;y<=Y1;y++)want.push(jd(y));
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const base={format:'text',OBJ_DATA:"'NO'",MAKE_EPHEM:"'YES'",EPHEM_TYPE:"'VECTORS'",CENTER:"'500@10'",REF_PLANE:"'ECLIPTIC'",REF_SYSTEM:"'ICRF'",OUT_UNITS:"'AU-D'",VEC_TABLE:"'2'",CSV_FORMAT:"'YES'",TIME_TYPE:"'TDB'"};
async function ask(cmd,extra){
  const p=new URLSearchParams({...base,COMMAND:`'${cmd}'`,...extra});
  let last='';
  for(let k=0;k<4;k++){
    try{
      const r=await fetch(URL_+'?'+p.toString(),{headers:{'User-Agent':'aphelion-build/1.0'}});
      const t=await r.text();
      const a=t.indexOf('$$SOE'),b=t.indexOf('$$EOE');
      if(r.ok&&a>=0&&b>a)return t.slice(a+5,b).trim().split('\n').filter(l=>l.trim()).map(l=>l.split(',').map(s=>s.trim()));
      last='HTTP '+r.status+': '+t.slice(0,300).replace(/\s+/g,' ');
    }catch(e){last=String(e&&e.message||e);}
    await sleep(1500*(k+1));
  }
  throw new Error(last);
}
const rowOK=c=>c.length>=8&&c.slice(2,8).every(x=>Number.isFinite(+x));
const modes=[
  ['список эпох',cmd=>ask(cmd,{TLIST:`'${want.join(' ')}'`})],
  ['шаг 1 y',cmd=>ask(cmd,{START_TIME:`'${Y0}-01-01'`,STOP_TIME:`'${Y1}-01-02'`,STEP_SIZE:"'1 y'"})],
  ['по одной эпохе',async cmd=>{const o=[];for(const j of want){o.push((await ask(cmd,{TLIST:`'${j}'`}))[0]);await sleep(120);}return o;}],
];
let result=null;
for(const [name,fn] of modes){
  try{
    const bodies={};let ep=null;
    for(const [id,cmd] of Object.entries(IDS)){
      const rows=await fn(cmd);
      if(rows.length<want.length||!rows.every(rowOK))throw new Error(id+': получено '+rows.length+' строк вместо '+want.length);
      const e=rows.slice(0,want.length).map(c=>+c[0]-2451545);
      if(!ep)ep=e;else if(e.some((v,i)=>Math.abs(v-ep[i])>1e-6))throw new Error(id+': эпохи не совпали');
      bodies[id]=rows.slice(0,want.length).map(c=>c.slice(2,8).map(Number));
      console.log('ok',id,'('+name+')');
    }
    result={source:'JPL Horizons (DE440/DE441), центр — Солнце, эклиптика и равноденствие J2000, а.е. и а.е./сут',generated:new Date().toISOString(),epochs:ep,bodies};break;
  }catch(e){console.log('::warning::Эфемериды, способ «'+name+'» не сработал: '+e.message);}
}
if(!result){console.log('::error::Не удалось получить эфемериды JPL ни одним способом; приложение будет использовать элементы Стэндиша');process.exit(1);}
mkdirSync(new URL('../www/ephem/',import.meta.url),{recursive:true});
writeFileSync(new URL('../www/ephem/de.json',import.meta.url),JSON.stringify(result));
console.log('www/ephem/de.json записан, эпох:',result.epochs.length);
