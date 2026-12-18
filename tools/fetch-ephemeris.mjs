// Fetch geometric heliocentric vectors for planetary system barycenters.
import {mkdirSync, writeFileSync} from 'node:fs';
import {pathToFileURL} from 'node:url';

const endpoint = process.env.HORIZONS_URL || 'https://ssd.jpl.nasa.gov/api/horizons.api';
const ids = {mercury:199, venus:299, earth:3, mars:4, jupiter:5, saturn:6, uranus:7, neptune:8, pluto:9};
export async function fetchVectors(id, dates) {
  const params = new URLSearchParams({
    format:'text', COMMAND:String(id), OBJ_DATA:'NO', EPHEM_TYPE:'VECTORS',
    CENTER:'500@10', REF_PLANE:'ECLIPTIC', REF_SYSTEM:'ICRF', OUT_UNITS:'AU-D',
    VEC_TABLE:'2', VEC_CORR:'NONE', CSV_FORMAT:'YES', TIME_TYPE:'TDB', TLIST:dates.join(' ')
  });
  const response = await fetch(endpoint+'?'+params, {
    signal:AbortSignal.timeout(45000),
    headers:{'User-Agent':'Aphelion ephemeris builder/1.0 (+https://github.com/matveyymer/aphelion/issues)'}
  });
  if (!response.ok) throw new Error('Horizons returned HTTP '+response.status);
  const text = await response.text();
  if (!/^API VERSION: 1\.[23]\r?$/m.test(text)) throw new Error('Unexpected Horizons API version');
  const table = text.match(/\$\$SOE\s*([\s\S]*?)\s*\$\$EOE/);
  const target = text.match(/^Target body name:.*\((-?\d+)\)\s+\{source:\s*([^}]+)\}/m);
  if (!table || Number(target?.[1]) !== id ||
      !/^Center body name: Sun \(10\)/m.test(text) ||
      !/^Reference frame\s*:\s*Ecliptic of J2000\.0/m.test(text) ||
      !/^Output units\s*:\s*AU-D/m.test(text) ||
      !/^Output type\s*:\s*GEOMETRIC cartesian states/m.test(text)) {
    throw new Error('Unexpected Horizons metadata for target '+id);
  }
  const rows = table[1].split(/\r?\n/);
  if (rows.length !== dates.length) throw new Error('Unexpected row count for target '+id);
  const vectors = rows.map((line, i) => {
    const fields = line.split(',').map(field => field.trim());
    const state = fields.slice(2,8);
    if (Number(fields[0]) !== dates[i] || state.length !== 6 || state.some(value => !value || !Number.isFinite(Number(value)))) {
      throw new Error('Invalid state for target '+id+' at JD '+dates[i]);
    }
    return state.map(Number);
  });
  return {solution:target[2].trim(), vectors};
}


if (process.argv[1] && import.meta.url===pathToFileURL(process.argv[1]).href) {
  const first = Number(process.env.EPH_Y0 ?? 2000);
  const last = Number(process.env.EPH_Y1 ?? 2070);
  if (!Number.isInteger(first) || !Number.isInteger(last) || first < 1900 || last > 2100 || last < first) {
    throw new RangeError('Expected an ordered year range within 1900–2100');
  }
  const dates = Array.from({length:last-first+1}, (_,i) => 2440587.5 + Date.UTC(first+i,0,1)/864e5);

  const result = {
    schema:2, frame:'ECLIPJ2000', center:10, time:'TDB', units:'AU-D',
    source:'JPL Horizons', generated:new Date().toISOString(),
    epochs:dates.map(jd => jd-2451545), bodies:{}, solutions:{}
  };
  for (const [name,id] of Object.entries(ids)) {
    const {vectors,solution} = await fetchVectors(id,dates);
    result.bodies[name] = vectors;
    result.solutions[name] = solution;
    console.log(name, solution, vectors.length);
  }
  mkdirSync(new URL('../ephemerides/',import.meta.url), {recursive:true});
  writeFileSync(new URL('../ephemerides/horizons.json',import.meta.url), JSON.stringify(result)+'\n');
}
