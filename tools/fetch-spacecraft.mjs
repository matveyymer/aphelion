// Fetch geometric heliocentric positions and velocities from NASA/JPL Horizons.
import {mkdirSync,writeFileSync} from 'node:fs';
import {fetchVectors} from './fetch-ephemeris.mjs';

const tracks={
  voyager1:[-31,'2025-01-01','2031-01-01',28],
  voyager2:[-32,'2025-01-01','2031-01-01',28],
  pioneer10:[-23,'2025-01-01','2031-01-01',28],
  pioneer11:[-24,'2025-01-01','2031-01-01',28],
  newhorizons:[-98,'2025-01-01','2031-01-01',28],
  jwst:[-170,'2025-01-01','2027-07-01',2],
  soho:[-21,'2026-01-01','2026-12-14',1]
};
const toJD=date=>2440587.5+Date.parse(date)/864e5;
const result={schema:1,source:'JPL Horizons',frame:'ECLIPJ2000',center:10,time:'TDB',units:'AU-D',tracks:{}};
for (const [name,[id,start,stop,step]] of Object.entries(tracks)) {
  const first=toJD(start),last=toJD(stop);
  const dates=Array.from({length:1+Math.floor((last-first)/step)},(_,i)=>first+i*step);
  let solution;
  const states=[];
  for (let i=0;i<dates.length;i+=75) {
    const batch=await fetchVectors(id,dates.slice(i,i+75));
    if (solution && batch.solution!==solution) throw new Error('Horizons source changed during download for '+name);
    solution=batch.solution;
    states.push(...batch.vectors);
  }
  result.tracks[name]={id,solution,first:first-2451545,step,states};
  console.log(name,solution,states.length);
}
mkdirSync(new URL('../ephemerides/',import.meta.url),{recursive:true});
writeFileSync(new URL('../ephemerides/spacecraft.json',import.meta.url),JSON.stringify(result)+'\n');
