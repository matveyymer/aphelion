// Скачивает из JPL Horizons (эфемериды DE440/DE441) гелиоцентрические положения и скорости планет
// на начало каждого года 2000–2070 и пишет www/ephem/de.json. Приложение берёт ближайшую эпоху как начальные условия
// N-body и интегрирует до текущего момента. Запуск: node tools/fetch-ephemeris.mjs  (нужен интернет, Node 18+).
// Без файла приложение использует элементы Стэндиша — оно работает, но менее точно.
import {mkdirSync,writeFileSync} from 'node:fs';
const IDS={mercury:199,venus:299,earth:399,mars:499,jupiter:599,saturn:699,uranus:799,neptune:899,pluto:999};
const Y0=2000,Y1=2070,jd=y=>2451544.5+Math.round((Date.UTC(y,0,1)-Date.UTC(2000,0,1))/864e5); // 1 января 00:00 (TDB-сутки как номер JD)
const epochsJD=[];for(let y=Y0;y<=Y1;y++)epochsJD.push(jd(y));
const out={source:'JPL Horizons (DE440/DE441), центр — Солнце, эклиптика и равноденствие J2000, а.е. и а.е./сут',generated:new Date().toISOString(),epochs:epochsJD.map(j=>j-2451545),bodies:{}};
for(const [id,cmd] of Object.entries(IDS)){
  const p=new URLSearchParams({format:'text',COMMAND:`'${cmd}'`,OBJ_DATA:"'NO'",MAKE_EPHEM:"'YES'",EPHEM_TYPE:"'VECTORS'",CENTER:"'500@10'",REF_PLANE:"'ECLIPTIC'",REF_SYSTEM:"'ICRF'",OUT_UNITS:"'AU-D'",VEC_TABLE:"'2'",CSV_FORMAT:"'YES'",TIME_TYPE:"'TDB'",TLIST:epochsJD.map(j=>`'${j}'`).join(' ')});
  const r=await fetch('https://ssd.jpl.nasa.gov/api/horizons.api?'+p.toString());
  const t=await r.text(),a=t.indexOf('$$SOE'),b=t.indexOf('$$EOE');
  if(a<0||b<0)throw new Error(id+': неожиданный ответ Horizons\n'+t.slice(0,400));
  const rows=t.slice(a+5,b).trim().split('\n').map(l=>l.split(',').map(s=>s.trim()));
  if(rows.length!==epochsJD.length)throw new Error(id+': получено '+rows.length+' эпох вместо '+epochsJD.length);
  out.bodies[id]=rows.map((c,i)=>{if(Math.abs(+c[0]-epochsJD[i])>1e-6)throw new Error(id+': эпоха не совпала '+c[0]);return c.slice(2,8).map(Number);});
  console.log('ok',id);
}
mkdirSync(new URL('../www/ephem/',import.meta.url),{recursive:true});
writeFileSync(new URL('../www/ephem/de.json',import.meta.url),JSON.stringify(out));
console.log('www/ephem/de.json записан, эпох:',out.epochs.length);
