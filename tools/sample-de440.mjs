// Extract geometric planetary-barycenter seeds from the official NAIF DE440s SPK.
// Usage: node tools/sample-de440.mjs /path/to/de440s.bsp
import {createHash} from 'node:crypto';
import {mkdirSync, readFileSync, writeFileSync} from 'node:fs';

const hash = 'c1c7feeab882263fc493a9d5a5b2ddd71b54826cdf65d8d17a76126b260a49f2';
if (!process.argv[2]) throw new Error('Pass the path to the official NAIF de440s.bsp');
const spk = readFileSync(process.argv[2]);
if (createHash('sha256').update(spk).digest('hex') !== hash) {
  throw new Error('Expected the official NAIF LTL-IEEE DE440s kernel');
}
const f64 = offset => spk.readDoubleLE(offset);
const word = address => f64((address-1)*8);
const segments = new Map();
let rec = spk.readInt32LE(76);
while (rec) {
  const offset = (rec-1)*1024;
  const count = f64(offset+16);
  for (let j=0; j<count; j++) {
    const p = offset+24+40*j;
    const id = spk.readInt32LE(p+16);
    const center = spk.readInt32LE(p+20);
    const frame = spk.readInt32LE(p+24);
    const type = spk.readInt32LE(p+28);
    if ((center===0 || center===3 && (id===301 || id===399)) && frame===1 && type===2) {
      segments.set(id,{start:f64(p),end:f64(p+8),first:spk.readInt32LE(p+32),last:spk.readInt32LE(p+36)});
    }
  }
  rec = f64(offset);
}

// Recurrence for T_k and dT_k/dx. Type 2 stores positions and derives velocities.
function evaluate(base,count,x,half) {
  let prev=1, curr=x, dPrev=0, dCurr=1;
  let distance=word(base)+word(base+1)*x, dx=word(base+1);
  for (let k=2; k<count; k++) {
    const next=2*x*curr-prev, dNext=2*curr+2*x*dCurr-dPrev;
    distance+=word(base+k)*next;
    dx+=word(base+k)*dNext;
    [prev,curr,dPrev,dCurr]=[curr,next,dCurr,dNext];
  }
  return [distance,dx/half];
}

function state(id,et) {
  const {start,end,first,last}=segments.get(id);
  if(et<start||et>end)throw new RangeError('Epoch outside DE440s coverage');
  const init=word(last-3), interval=word(last-2), size=word(last-1), n=word(last);
  const index=Math.min(n-1,Math.floor((et-init)/interval));
  const record=first+size*index, half=word(record+1), x=(et-word(record))/half;
  const count=(size-2)/3;
  const values=Array.from({length:3},(_,axis)=>evaluate(record+2+axis*count,count,x,half));
  return [...values.map(pair=>pair[0]),...values.map(pair=>pair[1])];
}

// NAIF ECLIPJ2000: fixed J2000 obliquity of 84381.448 arcseconds.
const obliquity=84381.448*Math.PI/648000, c=Math.cos(obliquity), s=Math.sin(obliquity);
const au=149597870.7, day=86400;
const names=['mercury','venus','earth','mars','jupiter','saturn','uranus','neptune','pluto'];
const first=Number(process.env.EPH_Y0??2000), last=Number(process.env.EPH_Y1??2070);
if (!Number.isInteger(first)||!Number.isInteger(last)||first<1850||last>2149||first>last) {
  throw new RangeError('Expected an ordered year range within 1850–2149');
}
const epochs=Array.from({length:last-first+1},(_,i)=>(Date.UTC(first+i,0,1)-Date.UTC(2000,0,1,12))/864e5);
const heliocentric=(id,d)=>{
  const sun=state(10,d*day), v=state(id,d*day).map((x,i)=>x-sun[i]);
  return [v[0]/au,(c*v[1]+s*v[2])/au,(-s*v[1]+c*v[2])/au,
    v[3]*day/au,(c*v[4]+s*v[5])*day/au,(-s*v[4]+c*v[5])*day/au];
};
const result={
  schema:2, frame:'ECLIPJ2000', center:10, time:'TDB', units:'AU-D',
  source:'JPL NAIF DE440s', kernelSha256:hash, epochs,
  bodies:Object.fromEntries(names.map((name,i)=>[name,epochs.map(d=>heliocentric(i+1,d))])),
  solutions:Object.fromEntries(names.map(name=>[name,'DE440']))
};
mkdirSync(new URL('../ephemerides/',import.meta.url),{recursive:true});
writeFileSync(new URL('../ephemerides/de.json',import.meta.url),JSON.stringify(result)+'\n');

// Preserve exact DE440 polynomial coefficients around the current operating era.
// Store the relative Moon–Earth series using the common source record grid.
const moon=segments.get(301), earth=segments.get(399);
const metadata=segment=>[word(segment.last-3),word(segment.last-2),word(segment.last-1)];
const [init,interval,size]=metadata(moon);
if (metadata(earth).some((x,i)=>x!==metadata(moon)[i]))throw new Error("Lunar record grid differs from Earth");
const dayET=year=>(Date.UTC(year,0,1)-Date.UTC(2000,0,1,12))/1000;
const lo=Math.floor((dayET(2025)-init)/interval), hi=Math.ceil((dayET(2031)-init)/interval);
const coeffs=size-2;
const output=Buffer.alloc(20+(hi-lo)*coeffs*8);
output.writeDoubleLE(init+lo*interval,0);
output.writeDoubleLE(interval,8);
output.writeUInt32LE(coeffs/3,16);
for (let r=lo; r<hi; r++) {
  for (let k=0;k<coeffs;k++) {
    const i=r*size+2+k;
    output.writeDoubleLE(word(moon.first+i)-word(earth.first+i),20+((r-lo)*coeffs+k)*8);
  }
}
writeFileSync(new URL('../ephemerides/moon.bin',import.meta.url),output);
