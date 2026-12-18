// Compare DE440s seeds to fresh Horizons geometric barycentric vectors.
import {readFileSync,writeFileSync} from 'node:fs';
import {fetchVectors} from './fetch-ephemeris.mjs';

const de=JSON.parse(readFileSync(new URL('../ephemerides/de.json',import.meta.url)));
const saved=JSON.parse(readFileSync(new URL('../ephemerides/horizons.json',import.meta.url)));
const au=149597870.7;
const ids={mercury:199,venus:299,earth:3,mars:4,jupiter:5,saturn:6,uranus:7,neptune:8,pluto:9};
function validate(data) {
  if (data.schema!==2||data.frame!=='ECLIPJ2000'||data.center!==10||
      data.time!=='TDB'||data.units!=='AU-D'||!data.epochs?.length) throw Error('Reference metadata mismatch');
  if (!data.epochs.every((x,i)=>Number.isFinite(x)&&(i===0||x>data.epochs[i-1]))) throw Error('Invalid epoch grid');
  for (const name of Object.keys(ids)) {
    const states=data.bodies[name];
    if (states?.length!==data.epochs.length||!states.every(v=>v.length===6&&v.every(Number.isFinite))) throw Error('Invalid states: '+name);
  }
}
validate(de);validate(saved);
function compare(a,b) {
  const d=a.map((x,i)=>x-b[i]);
  return {positionKm:Math.hypot(...d.slice(0,3))*au,velocityKmS:Math.hypot(...d.slice(3))*au/86400};
}
const cached=[];
for (const name of Object.keys(ids)) {
  for (let i=0;i<de.epochs.length;i++) {
    const j=saved.epochs.indexOf(de.epochs[i]);
    if(j<0)continue;
    cached.push({body:name,jd:de.epochs[i]+2451545,...compare(de.bodies[name][i],saved.bodies[name][j])});
  }
}
if (!cached.length) throw Error('No common saved epochs');
const report={timestamp:new Date().toISOString(),cached:{source:saved.source,generated:saved.generated,solutions:saved.solutions,rows:cached},fresh:[],errors:[]};
// Sample the first, the closest annual seed to now, and last epoch.
const now=Date.now()/864e5+2440587.5-2451545;
const nearest=de.epochs.reduce((best,x,i)=>Math.abs(x-now)<Math.abs(de.epochs[best]-now)?i:best,0);
const indices=[...new Set([0,nearest,de.epochs.length-1])].sort((a,b)=>a-b);
const dates=indices.map(i=>de.epochs[i]+2451545);
for (const [name,id] of Object.entries(ids)) {
  if(process.argv.includes('--cached-only'))break;
  try {
    const {vectors,solution}=await fetchVectors(id,dates);
    for(let j=0;j<dates.length;j++){
      const delta=compare(de.bodies[name][indices[j]],vectors[j]);
      report.fresh.push({body:name,jd:dates[j],solution,...delta});
    }
  } catch(err) {report.errors.push({body:name,error:String(err)});}
}
const summary=rows=>({count:rows.length,maxPositionKm:rows.length?Math.max(...rows.map(r=>r.positionKm)):null,maxVelocityKmS:rows.length?Math.max(...rows.map(r=>r.velocityKmS)):null});
report.cached.summary=summary(cached);report.freshSummary=summary(report.fresh);
// Diagnostic thresholds are deliberately broad across DE versions; not a
// claimed ephemeris uncertainty or guarantee of propagated trajectories.
report.thresholds={positionKm:100,velocityKmS:0.001};
report.freshComplete=report.fresh.length===dates.length*Object.keys(ids).length;
report.freshWithinThresholds=report.freshComplete&&report.fresh.every(r=>r.positionKm<=report.thresholds.positionKm&&r.velocityKmS<=report.thresholds.velocityKmS);
writeFileSync('horizons-verification.json',JSON.stringify(report,null,2)+'\n');
console.log(JSON.stringify({cached:report.cached.summary,fresh:report.freshSummary,complete:report.freshComplete,withinThresholds:report.freshWithinThresholds,errors:report.errors},null,2));
if(!process.argv.includes('--cached-only')&&!report.freshWithinThresholds) process.exitCode=1;
