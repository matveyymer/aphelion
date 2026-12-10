import assert from 'node:assert/strict';
import {mkdirSync,mkdtempSync,readFileSync,rmSync,writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {test} from 'node:test';
import {runInNewContext, Script} from 'node:vm';
import {spawnSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';

const html=readFileSync(new URL('../www/index.html',import.meta.url),'utf8').replace(/\r\n/g,'\n');
const ephem=JSON.parse(readFileSync(new URL('../www/ephem/de.json',import.meta.url),'utf8'));
const section=(from,to)=>{
  const start=html.indexOf(from), end=html.indexOf(to,start);
  assert.ok(start>=0&&end>start);
  return html.slice(start,end);
};
const {NBody,NB_GMSUN,NB_C}=runInNewContext(
  section('const NB_GM_SCALE=', "if(typeof module!=='undefined')module.exports={NBody")+
  '\n({NBody,NB_GMSUN,NB_C})');
const tsScales=runInNewContext(section('const TS_J2000_MS=', 'let DT_TDB=')+'\ntsScales');
const ephValid=runInNewContext(section('const EPH_IDS=', 'const nbGM=')+
  section('function ephValid(', 'function ephUse(')+'\nephValid');

const otaBootstrap=section('window.__V=', '</script>');
const otaBundled=Number(otaBootstrap.match(/window\.__V=(\d+)/)[1]);

function runOtaBootstrap(storage,{version=otaBundled,used=false}={}){
  const window=used?{__OTA_USED:1}:{},written=[],pending=[];
  let parsed;
  runInNewContext(otaBootstrap.replace(/window\.__V=\d+;/,'window.__V='+version+';'),{
    window,setTimeout:fn=>pending.push(fn),
    localStorage:{
      getItem:k=>storage.get(k)??null,setItem:(k,v)=>storage.set(k,v),removeItem:k=>storage.delete(k)
    },
    document:{
      addEventListener:(name,fn)=>{assert.equal(name,'DOMContentLoaded');parsed=fn;},
      open:()=>written.push('open'),write:value=>written.push(value),close:()=>written.push('close')
    }
  });
  return {window,written,parsed:()=>parsed?.(),flush:()=>pending.shift()?.()};
}

function cachedOta(){
  const update={v:otaBundled+1,html:'<!doctype html><html></html>'};
  return {update,storage:new Map([['aph_ota',JSON.stringify(update)]])};
}

test('OTA retries an interrupted launch and real rollback still occurs after two failed attempts',()=>{
  const manifest=JSON.parse(readFileSync(new URL('../www/version.json',import.meta.url),'utf8'));
  assert.equal(otaBundled,manifest.v);
  const {update,storage}=cachedOta();
  const first=runOtaBootstrap(storage);
  assert.equal(first.window.__OTA_PENDING,true);
  assert.deepEqual(first.written,[]);
  assert.equal(storage.has('aph_boot_trial'),false);
  first.parsed();
  assert.deepEqual(first.written,[]);
  assert.equal(storage.has('aph_boot_trial'),false);
  first.flush();
  assert.equal(first.window.__OTA_USED,1);
  assert.equal(first.window.__OTA_PENDING,false);
  assert.deepEqual(first.written,['open',update.html,'close']);
  assert.deepEqual(JSON.parse(storage.get('aph_boot_trial')),{v:update.v,attempts:1});
  const retry=runOtaBootstrap(storage);
  assert.equal(storage.has('aph_ota'),true);
  retry.parsed();
  retry.flush();
  assert.deepEqual(retry.written,first.written);
  assert.deepEqual(JSON.parse(storage.get('aph_boot_trial')),{v:update.v,attempts:2});
  const rollback=runOtaBootstrap(storage);
  assert.deepEqual(rollback.written,[]);
  assert.equal(rollback.window.__OTA_PENDING,undefined);
  assert.equal(storage.has('aph_ota'),false);
  assert.equal(storage.has('aph_boot_trial'),false);
});

test('OTA confirmation preserves the version across short sessions and clears older shell markers',()=>{
  const {update,storage}=cachedOta();
  const first=runOtaBootstrap(storage);
  first.parsed();
  first.flush();
  storage.set('aph_boot',String(update.v));
  const loaded=runOtaBootstrap(storage,{version:update.v,used:true});
  assert.equal(storage.has('aph_ota_ok'),false);
  assert.ok(section('function loop(now){','// ---- вид сбоку').includes('window.__OTA_CONFIRM?.();'));
  loaded.window.__OTA_CONFIRM();
  assert.equal(storage.get('aph_ota_ok'),String(update.v));
  assert.equal(storage.has('aph_boot'),false);
  assert.equal(storage.has('aph_boot_trial'),false);
  for(let i=0;i<4;i++){
    const restart=runOtaBootstrap(storage);
    restart.parsed();
    restart.flush();
    assert.deepEqual(restart.written,first.written);
    assert.equal(storage.has('aph_boot_trial'),false);
  }
});

test('OTA crash counters are isolated between versions and confirmation cannot clear a newer trial',()=>{
  const {update,storage}=cachedOta();
  storage.set('aph_boot_trial',JSON.stringify({v:update.v-1,attempts:2}));
  const next=runOtaBootstrap(storage);
  next.parsed();
  next.flush();
  assert.deepEqual(JSON.parse(storage.get('aph_boot_trial')),{v:update.v,attempts:1});
  const loaded=runOtaBootstrap(storage,{version:update.v,used:true});
  const newer={...update,v:update.v+1};
  storage.set('aph_ota',JSON.stringify(newer));
  storage.set('aph_boot_trial',JSON.stringify({v:newer.v,attempts:1}));
  loaded.window.__OTA_CONFIRM();
  assert.equal(storage.has('aph_ota_ok'),false);
  assert.deepEqual(JSON.parse(storage.get('aph_boot_trial')),{v:newer.v,attempts:1});
});

test('iOS OTA bypasses a recursive fetch wrapper and accepts GitHub text responses',async()=>{
  let fetchCalls=0;
  const request=runInNewContext(section('async function requestOta(', 'const OTA=')+'\nrequestOta',{
    fetch(){fetchCalls++;throw new RangeError('Maximum call stack size exceeded');}
  });
  const url='https://raw.githubusercontent.com/matveyymer/aphelion/main/www/version.json';
  const calls=[];
  const ios={get:async options=>{
    calls.push(options);
    return {status:200,data:'{"v":127}'};
  }};
  assert.equal((await request(url,true,ios)).v,127);
  assert.equal(await request(url,false,ios),'{"v":127}');
  assert.equal((await request(url,true,{get:async()=>({status:200,data:{v:127}})})).v,127);
  await assert.rejects(request(url,false,{get:async()=>({status:403})}),/HTTP 403/);
  assert.equal(fetchCalls,0);
  assert.equal(calls.length,2);
  assert.equal(calls[0].url,url);
  assert.equal(calls[0].responseType,'text');
});

test('neutron-star catalogue distinguishes the radio pulsar from RX J1856',()=>{
  const byId={};
  runInNewContext('const NEAR=[\n'+section("['rxj1856'",'byId.proxima.dly'),{
    byId,SC:{N:{}},LY_AU:1,eclFromEq:()=>[0,0,0],STARGP:()=>null,
    add:o=>{byId[o.id]=o;}
  });
  const radio=byId.psrj0108,quiet=byId.rxj1856;
  assert.equal(radio.psrP,.808);assert.equal(radio.psrRadio,true);
  assert.equal(quiet.psrP,7.055);assert.equal(quiet.psrRadio,false);
  assert.match(quiet.text,/Рентгеновский сигнал/);
  assert.match(radio.text,/условно.*радиоизлучения/);
});

test('neutron-star visuals use measured periods without assigning radio cones to RX J1856',()=>{
  const {pulsarVisual,pulsarRadius,pulsarZoom}=runInNewContext(
    section('const PSR_VIS=','const PSR_2D=')+'\n({pulsarVisual,pulsarRadius,pulsarZoom})');
  const radio={psrRadio:true,psrP:.808},quiet={psrRadio:false,psrP:7.055};
  for(const star of [radio,quiet]){
    const a=pulsarVisual(star,.14),b=pulsarVisual(star,.14+star.psrP),q=pulsarVisual(star,.14+star.psrP/4);
    const d=(x,y)=>Math.hypot(...x.map((v,i)=>v-y[i]));
    assert.ok(Math.abs(Math.hypot(...a.axis)-1)<1e-12);
    assert.ok(d(a.axis,b.axis)<1e-12);
    assert.ok(d(a.axis,q.axis)>.2);
    assert.ok(Math.abs(pulsarRadius(star,100)-100/Math.sqrt(1-a.p.u))<1e-12);
    assert.ok(a.p.u>0&&a.p.u<.5);
  }
  assert.ok(pulsarVisual(radio,0).p.beam>0);
  assert.equal(pulsarVisual(quiet,0).p.beam,0);
  assert.ok(pulsarVisual(radio,0).p.hot>pulsarVisual(quiet,0).p.hot);
  assert.equal(pulsarZoom(3.5),0);assert.equal(pulsarZoom(16),1);
  assert.ok(pulsarZoom(7)<pulsarZoom(12));
});

test('the default lighthouse and optional plasma cloud keep independent motion',()=>{
  const storage=new Map();
  const {pulsarDisplayMode,setPulsarDisplayMode,pulsarArtFrame}=runInNewContext(
    section("let PSR_DISPLAY=", "let PSR_CLOUD_TILE;")+'\n({pulsarDisplayMode,setPulsarDisplayMode,pulsarArtFrame})',
    {localStorage:{getItem:k=>storage.get(k)??null,setItem:(k,v)=>storage.set(k,v)}}
  );
  const star={psrRadio:true},quiet={psrRadio:false},p=.808;
  assert.equal(pulsarDisplayMode(star),'radio');
  assert.equal(pulsarDisplayMode(quiet),'radio');
  const a=pulsarArtFrame(0,p),b=pulsarArtFrame(p/3,p),c=pulsarArtFrame(p,p),d=pulsarArtFrame(p*5,p);
  assert.equal(a.tilt,b.tilt);assert.equal(a.tilt,c.tilt);
  assert.notEqual(a.turn,b.turn);assert.equal(a.turn,c.turn);
  assert.notEqual(c.flow,a.flow);
  assert.deepEqual(d,a);
  setPulsarDisplayMode('radio');
  assert.equal(pulsarDisplayMode(star),'radio');
  assert.equal(storage.get('aph_psr_display'),'radio');
  setPulsarDisplayMode('art');
  assert.equal(pulsarDisplayMode(star),'art');
  assert.equal(pulsarDisplayMode(quiet),'radio');
});

test('the artistic cloud does not replace the lighthouse or appear on RX J1856',()=>{
  const calls=[];
  const draw=runInNewContext(section('function drawPulsar(o,x,y,R,t=performance.now()/1000){','function drawPulsarRadio(')+'\ndrawPulsar',{
    pulsarDisplayMode:o=>o.psrRadio?'art':'radio',
    drawPulsarCloud:(_o,_x,_y,_r,_t,front)=>calls.push(front?'front cloud':'back cloud'),
    drawPulsarRadio:()=>calls.push('radio')
  });
  draw({psrRadio:true},6,7,30,.12);
  assert.deepEqual(calls,['back cloud','radio','front cloud']);
  calls.length=0;
  draw({psrRadio:false},6,7,30,.12);
  assert.deepEqual(calls,['radio']);
});

test('3D orbit camera is orthonormal through the poles and hits only its visible sphere',()=>{
  const {orbit3dBasis,orbit3dNearHit,canOrbit3D}=runInNewContext(
    section('function canOrbit3D(', 'let orbit3dDialog=')+'\n({orbit3dBasis,orbit3dNearHit,canOrbit3D})');
  const dot=(a,b)=>a.reduce((z,x,i)=>z+x*b[i],0);
  for(const [yaw,pitch] of [[0,0],[.6,Math.PI/2],[1.4,1.7],[-.8,-Math.PI/2]]){
    const {view,right,up}=orbit3dBasis(yaw,pitch);
    for(const a of [view,right,up])assert.ok(Math.abs(Math.hypot(...a)-1)<1e-12);
    assert.ok(Math.max(Math.abs(dot(right,view)),Math.abs(dot(up,view)),Math.abs(dot(right,up)))<1e-12);
  }
  assert.deepEqual(Array.from(orbit3dNearHit(0,0,3)),[0,0,1]);
  assert.equal(orbit3dNearHit(2,0,3),null);
  assert.equal(canOrbit3D({cat:'moon',rkm:1500}),true);
  assert.equal(canOrbit3D({cat:'star',rkm:12,ns:true}),false);
  assert.equal(canOrbit3D({cat:'craft',isCraft:true,rkm:1}),false);
});

test('the nearby galaxy layer separates catalogue stars from non-stars and preserves distance',()=>{
  const {galaxy197EclToGal,galaxy197Catalogue}=runInNewContext(
    section('const MW197_ROT=', 'function openGalaxyMap(')+'\n({galaxy197EclToGal,galaxy197Catalogue})',
    {OBL:23.439291*Math.PI/180,LY_AU:63241.077});
  const p=[.5,-3.5,2.25],v=galaxy197EclToGal(p);
  assert.ok(Math.abs(Math.hypot(...p)-Math.hypot(...v))<1e-8);
  const list=galaxy197Catalogue([
    {cat:'star',mode:'static',P3:[0,0,4*63241.077],id:'star-a'},
    {cat:'star',mode:'static',P3:[NaN,0,0],id:'missing'},
    {cat:'moon',mode:'static',P3:[0,0,1],id:'moon'},
    {cat:'star',mode:'static',P3:[0,0,0],id:'origin'},
  ]);
  assert.equal(list.length,1);
  assert.equal(list[0].o.id,'star-a');
  assert.ok(Math.abs(list[0].d-4)<1e-8);
});

test('Canvas shadow direction for a textured exoplanet follows its host, not the Sun',()=>{
  const src=section('function canvasSphereLight(', 'function drawSphere(')
    +section('function hostStar(', '// Поддержание гало-орбиты')
    +'\n({canvasSphereLight,hostStar})';
  const {canvasSphereLight,hostStar}=runInNewContext(src);
  const star={cat:'star',pos:[10,6],z:0};
  const planet={cat:'planet',parent:star,pos:[10,7],z:0};
  const moon={cat:'moon',parent:planet,pos:[10,8],z:0};
  assert.equal(hostStar(planet),star);
  assert.equal(hostStar(moon),star);
  assert.ok(Math.abs(canvasSphereLight(planet).dx)<1e-12);
  assert.equal(canvasSphereLight(planet).dy,1);
  assert.equal(canvasSphereLight({pos:[10,7],z:0}).dx<0,true);
});

test('accuracy passport follows active overrides and distinguishes massive and test bodies',()=>{
  const orbit=runInNewContext(section('function apPassportOrbit(', 'const AP_PASSPORT_MODE_TEXT=')+'\napPassportOrbit');
  const delta=runInNewContext(section('function apPassportDelta(', 'function apPassportAxis(')+'\napPassportDelta');
  const body={id:'voyager1',mode:'craft'}, engine={gm:[0,1e-12]},index={voyager1:0,earth:1};
  const tracks={voyager1:{first:20,step:1,states:[[],[]],solution:'Horizons'}};
  assert.equal(orbit(body,20,{tracks,index,engine}).kind,'track');
  assert.equal(orbit(body,25,{tracks,index,engine}).kind,'blend');
  assert.equal(orbit(body,40,{tracks,index,engine}).kind,'mainTest');
  assert.equal(orbit({id:'earth'},20,{index,engine,ephemerisUsed:true,ephemeris:{source:'DE440',bodies:{earth:[1]}}}).init,'DE440');
  const subs=[{sats:[{id:'europa'},{id:'proxb'}],e:{gm:[1,2e-12,0]},host:{name:'Jupiter'}}];
  assert.equal(orbit({id:'europa'},20,{subs}).kind,'satMass');
  assert.equal(orbit({id:'proxb'},20,{subs}).kind,'satTest');
  assert.equal(orbit({id:'rxj1856',mode:'static'},20,{}).kind,'static');
  assert.equal(delta([0,0,0],[1,0,0]),149597870.7);
  assert.equal(delta([0,0,0],[NaN,0,0]),null);
});

test('OTA uses a full-screen semantic dialog with the app accessibility switches',()=>{
  const ui=section('  let promptRetry=', '  o.apply=()=>');
  assert.ok(ui.includes("document.createElement('dialog')")&&ui.includes('d.showModal()'));
  assert.match(ui,/role="status" aria-live="polite"/);
  assert.match(ui,/aria-labelledby/);
  assert.ok(ui.includes("e.key==='Tab'")&&ui.includes("e.key==='Escape'"));
  assert.ok(ui.includes("if(o.installing||o.pending)return"));
  assert.doesNotMatch(ui,/ud-card/);
  const css=section('/* Full-screen update page;','#modelChip{');
  for(const p of ['background:#000','height:100dvh','max-height:none','html.big #updDlg','html.hc #updDlg','html.rm #updDlg','html.rt #updDlg','forced-colors:active','var(--sat,0px)','var(--sab,0px)'])assert.ok(css.includes(p),p);
});

test('iOS app icon preparation adds both native alternates without touching the default icon',()=>{
  const dir=mkdtempSync(join(tmpdir(),'aphelion-icons-'));
  try{
    const storyboard=join(dir,'Base.lproj','Main.storyboard'),delegate=join(dir,'AppDelegate.swift');
    const assets=join(dir,'Assets.xcassets'),original=join(assets,'AppIcon.appiconset','Contents.json');
    const swift='import UIKit\nimport Capacitor\n';
    mkdirSync(join(dir,'Base.lproj'));
    mkdirSync(join(assets,'AppIcon.appiconset'),{recursive:true});
    writeFileSync(delegate,swift);
    writeFileSync(storyboard,'<viewController id="bridge" customClass="CAPBridgeViewController" customModule="Capacitor" sceneMemberID="viewController"/>');
    writeFileSync(original,'{}');
    for(let repeat=0;repeat<2;repeat++){
      const run=spawnSync(process.execPath,[fileURLToPath(new URL('prepare-ios-icons.mjs',import.meta.url)),dir],{encoding:'utf8'});
      assert.equal(run.status,0,run.stderr);
    }
    assert.match(readFileSync(storyboard,'utf8'),/customClass="AphelionBridgeViewController" customModule="App" customModuleProvider="target"/);
    assert.equal(readFileSync(delegate,'utf8').split('// APHELION_ALTERNATE_ICONS').length,2);
    assert.equal(readFileSync(original,'utf8'),'{}');
    for(const name of ['AphelionLight','AphelionSaturn']){
      const folder=join(assets,name+'.appiconset');
      assert.deepEqual(JSON.parse(readFileSync(join(folder,'Contents.json'),'utf8')).images,[{
        filename:name+'.png',idiom:'universal',platform:'ios',size:'1024x1024'
      }]);
      const image=readFileSync(join(folder,name+'.png'));
      assert.equal(image.readUInt32BE(16),1024);assert.equal(image.readUInt32BE(20),1024);
      assert.equal(image[25],2);
    }
  }finally{rmSync(dir,{recursive:true,force:true});}
});

test('inline scripts parse',()=>{
  for(const [i,part] of [...html.matchAll(/<script\b[^>]*>([\s\S]*?)<\/script>/g)].entries()) {
    new Script(part[1],{filename:'index.html inline script '+i});
  }
});

function orbit(gr=0){
  const model=new NBody();
  model.add(NB_GMSUN,[0,0,0],[0,0,0]);
  model.add(0,[.3075,0,0],[0,Math.sqrt(NB_GMSUN*(1+.2056)/.3075),0]);
  model.gr=gr;
  return model;
}

test('integrates both directions from an ephemeris epoch',()=>{
  const model=orbit();
  const initial=[...model.x[1],...model.v[1]];
  model.t=100;
  model.advanceTo(80,.1);
  assert.ok(Math.abs(model.t-80)<1e-10);
  assert.ok(Math.hypot(...model.x[1].map((x,i)=>x-initial[i]))>.2);
  model.advanceTo(100,.1);
  assert.ok(Math.hypot(...[...model.x[1],...model.v[1]].map((x,i)=>x-initial[i]))<1e-10);
  assert.throws(()=>model.advanceTo(102,0),/interval/);
});

test('velocity-dependent force is integrated at fourth order',()=>{
  // Exaggerate the 1PN term to separate its integration error from round-off.
  const propagate=h=>{
    const model=orbit(NB_C/50);
    model.advanceTo(30,h);
    return model.x[1];
  };
  const exact=propagate(.003125);
  const error=h=>Math.hypot(...propagate(h).map((x,i)=>x-exact[i]));
  assert.ok(error(1)/error(.5)>13);
  assert.ok(error(.5)/error(.25)>13);
});

test('Newtonian mutual gravity preserves barycentric momentum',()=>{
  const model=new NBody();
  model.add(NB_GMSUN,[0,0,0],[0,0,0]);
  model.add(NB_GMSUN/1047,[5.2,0,0],[0,Math.sqrt(NB_GMSUN/5.2),0]);
  model.barycentre();
  const baseline=model.diag();
  model.advanceTo(3652.5,1);
  const result=model.diag(baseline);
  assert.ok(Math.abs(result.dE)<1e-10);
  assert.ok(result.dL<1e-11);
  assert.ok(result.Pn<1e-13);
});

test('coincident massless test particles remain independent',()=>{
  const model=orbit();
  model.add(0,model.x[1],model.v[1]);
  model.step(.1);
  assert.ok(model.x[1].every(Number.isFinite));
  assert.deepEqual(model.x[1],model.x[2]);
  assert.ok(Number.isFinite(model.energy()));
  const cloned=model.clone();
  cloned.add(0,[1,0,0],[0,0,0]);
  assert.equal(model.gm.length,model.n);
  model.add(0,[1,0,0],[0,0,0]);
  model.step(.1);
  assert.ok(model.x[3].every(Number.isFinite));
});

test('UTC to TT/TDB handles the 2016 leap second boundary',()=>{
  const before=tsScales(Date.UTC(2016,11,31,23,59,59));
  const after=tsScales(Date.UTC(2017,0,1));
  assert.equal(before.taiUtc,36);
  assert.equal(after.taiUtc,37);
  assert.ok(Math.abs((after.dTDB-before.dTDB)*86400-2)<1e-5);
  assert.ok(Math.abs(after.tdbTt)<.002);
});

test('rejects old geocentric/planetocentric data and malformed vectors',()=>{
  assert.ok(ephValid(ephem));
  assert.equal(ephem.source,'JPL NAIF DE440s');
  assert.equal(ephem.epochs.length,71);
  assert.equal(ephem.epochs[0],-.5);
  assert.equal(ephem.epochs.at(-1),25567.5);
  const old={...ephem,schema:1};
  const bad={...ephem,bodies:{...ephem.bodies,earth:[['0',0,0,0,0,0],...ephem.bodies.earth.slice(1)]}};
  assert.equal(ephValid(old),false);
  assert.equal(ephValid(bad),false);
  assert.equal(ephValid({...ephem,center:0}),false);
});

test('DE440 Earth–Moon barycenter agrees with independent Horizons DE441 samples',()=>{
  // Horizons target 3, geometric, center 500@10, J2000 ecliptic, AU/day, TDB.
  const references=[
    [2461041.5,-.1742697585483051,.9677856743241913,-.0000568660813624551,-.0172115951930511,-.003113653580027250,.0000002763727760594844],
    [2461406.5,-.1698585326582894,.9685539962344365,-.00005972870584947812,-.01722563848029144,-.003037029677205347,.0000002815746744822256]
  ];
  for(const [jd,...expected] of references){
    const state=ephem.bodies.earth[ephem.epochs.indexOf(jd-2451545)];
    assert.ok(Math.hypot(...state.slice(0,3).map((x,i)=>x-expected[i]))*149597870.7<.00001);
    assert.ok(Math.hypot(...state.slice(3).map((x,i)=>x-expected[i+3]))*149597870.7/86400<1e-9);
  }
});

test('DE440 lunar polynomial matches Horizons Moon relative to Earth',()=>{
  const lunar=readFileSync(new URL('../www/ephem/moon.bin',import.meta.url));
  const data=new DataView(lunar.buffer,lunar.byteOffset,lunar.byteLength);
  const l=runInNewContext(section('function lunarState(', 'const NBS=')+'\nlunarState',{
    KM_AU:149597870.7,
    eq2ecl:([x,y,z])=>{
      const ob=84381.448*Math.PI/648000;
      return [x,Math.cos(ob)*y+Math.sin(ob)*z,-Math.sin(ob)*y+Math.cos(ob)*z];
    }
  });
  const expected=[.0009647578994045626,.002201875129333777,.0002122555367574619,-.0005800399503606030,.0002430699973629355,.000003225729443022998];
  const state=l(data,2461041.5-2451545).flat();
  // Two different JPL solutions can differ at the meter level for the Moon.
  assert.ok(Math.hypot(...state.slice(0,3).map((x,i)=>x-expected[i]))*149597870.7<.005);
  assert.ok(Math.hypot(...state.slice(3).map((x,i)=>x-expected[i+3]))*149597870.7/86400<1.5e-8);
  assert.equal(l(data,0),null);
});

test('spacecraft track reproduces JPL knots and stays inside coverage',()=>{
  const data=JSON.parse(readFileSync(new URL('../www/ephem/spacecraft.json',import.meta.url),'utf8'));
  const validate=runInNewContext(section('const CRAFT_IDS=', '(async function(){\n  try{\n    const response=await fetch(\'ephem/spacecraft.json\');')+'\ncraftEphemerisValid');
  const sample=runInNewContext(section('function craftPosition(', '// The relative Moon')+'\ncraftPosition');
  assert.ok(validate(data));
  assert.equal(Object.keys(data.tracks).length,7);
  for(const track of Object.values(data.tracks)){
    assert.equal(sample(track,track.first-.01),null);
    const last=track.first+(track.states.length-1)*track.step;
    assert.equal(sample(track,last+.01),null);
    for(const i of [0,1,track.states.length-1]){
      const p=sample(track,track.first+i*track.step);
      assert.deepEqual([...p],track.states[i].slice(0,3));
    }
  }
});

test('osculating orbit contains the integrated state in its three-dimensional plane',()=>{
  const sampler=runInNewContext(section('const cross3=', 'const PB=')+
    section('function osculatingOrbit(', 'function orbitSampler0(')+'\nosculatingOrbit');
  const r=[1,.4,.1],v=[-.008,.012,.006],origin=[3,2,1];
  const o=sampler(r,v,NB_GMSUN,origin);
  assert.ok(o);
  assert.ok(Math.hypot(...o.fn(o.E0).map((x,i)=>x-origin[i]-r[i]))<1e-12);
  assert.equal(sampler(r,[20,1,0],NB_GMSUN,origin),null);
});

test('orbit lines use the live sampler and include the body position',()=>{
  const points=[];
  const at=angle=>[Math.cos(angle),Math.sin(angle)];
  const stroke=runInNewContext(section('function strokeOrbit(', '// Следы:')+'\nstrokeOrbit',{
    orbitSampler:()=>({a:1,e:0,E0:.65,fn:at}),
    tsim:0,cam:{ppa:20},PTS:{ok:false},follow:null,toX:x=>x,toY:y=>y,
    ctx:{beginPath(){},moveTo:(...p)=>points.push(p),lineTo:(...p)=>points.push(p),stroke(){}}
  });
  stroke({orbit:[[10,10],[20,20]]},'#fff');
  const expected=at(.65);
  assert.ok(points.length>2);
  assert.ok(points.every(p=>Math.hypot(...p)<1.00001));
  assert.ok(points.some(p=>Math.hypot(p[0]-expected[0],p[1]-expected[1])<1e-12));
});

test('a pinch keeps the map camera locked until all fingers are lifted',()=>{
  const handlers=new Map(), target={}, cam={x:0,y:0,ppa:1};
  let picks=0;
  const context={
    cv:{addEventListener:(name,fn)=>handlers.set(name,fn),setPointerCapture(){},classList:{add(){},remove(){}}},
    follow:target,cam,flight:null,zoomAt(){},setActive(){},pick(){picks++;}
  };
  runInNewContext(section('cv.addEventListener(\'pointerdown\',e=>{\n  if(!ptrs.size)',"cv.addEventListener('wheel'").replace(/^/,'const ptrs=new Map();let moved=0,pinch0=0,thr=4,pinchGesture=false;\n'),context);
  const send=(type,id,x)=>handlers.get(type)({type,pointerId:id,pointerType:'touch',clientX:x,clientY:0});
  send('pointerdown',1,20);
  send('pointerdown',2,70);
  send('pointermove',2,120);
  send('pointerup',2,120);
  send('pointermove',1,70);
  send('pointerup',1,70);
  assert.equal(context.follow,target);
  assert.equal(cam.x,0);
  assert.equal(picks,0);
  send('pointerdown',3,20);
  send('pointermove',3,70);
  send('pointerup',3,70);
  assert.equal(context.follow,null);
  const voyager={id:'voyager1'};
  context.follow=voyager;
  const cameraX=cam.x;
  send('pointerdown',4,20);
  send('pointermove',4,70);
  send('pointerup',4,70);
  assert.equal(context.follow,voyager);
  assert.equal(cam.x,cameraX);
});

test('simulation zoom stays outside the scene and reverses smoothly',()=>{
  const CAM={dist:26,minD:22,maxD:120,fov:.8,auto:true};
  const zoom=runInNewContext(section('const SIM_FOV=', '\n{\n const pointers=')+'\nzoomSimulation',{CAM});
  zoom(.001);
  assert.equal(CAM.dist,22);
  assert.ok(Math.abs(CAM.fov-.46)<1e-12);
  zoom(1.1);
  assert.equal(CAM.dist,22);
  assert.ok(CAM.fov>.46&&CAM.fov<.8);
  zoom(1000);
  assert.equal(CAM.dist,120);
  assert.ok(Math.abs(CAM.fov-.8)<1e-12);
});

test('SOHO blends continuously from the last Horizons vector to the orbital fallback',()=>{
  const track=JSON.parse(readFileSync(new URL('../www/ephem/spacecraft.json',import.meta.url),'utf8')).tracks.soho;
  const blend=runInNewContext(section('function blendCraftBoundary(', '// The relative Moon')+'\nblendCraftBoundary');
  const end=track.first+track.step*(track.states.length-1);
  const state=track.states.at(-1),fallback=[-.9,.5,.01],dt=1/86400;
  const actual=Array.from(blend(track,end+dt,fallback));
  const expected=state.slice(0,3).map((x,i)=>x+dt*state[i+3]);
  assert.ok(Math.hypot(...actual.map((x,i)=>x-expected[i]))<1e-10);
  assert.equal(blend(track,end+7,fallback),fallback);
});

test('the eclipse calendar includes all NASA solar and lunar events for 2027',()=>{
  const end=html.indexOf('</script>',html.indexOf('G.AphEvents='));
  const start=html.lastIndexOf('<script>',html.indexOf('G.AphEvents='))+8;
  const window={};
  runInNewContext(html.slice(start,end),{window});
  const events=window.AphEvents.list(Date.UTC(2027,0,1),Date.UTC(2028,0,1),['eclipse']);
  assert.deepEqual(Array.from(events,e=>[new Date(e.t).toISOString(),e.title.en]),[
    ['2027-02-06T15:59:32.000Z','Annular solar eclipse'],
    ['2027-02-20T23:12:50.000Z','Penumbral lunar eclipse'],
    ['2027-07-18T16:02:53.000Z','Penumbral lunar eclipse'],
    ['2027-08-02T10:06:34.000Z','Total solar eclipse'],
    ['2027-08-17T07:13:43.000Z','Penumbral lunar eclipse']
  ]);
});

test('a steady 30 FPS limit does not trigger a resolution downgrade',()=>{
  const GFX={lim:30,sl:0,se:16,simScale:1,cool:0,res:0,simQ:0,skip:()=>false};
  let changes=0;
  const frame=runInNewContext(section('let simFrame=0;', 'function simStart()')+'\nsimLoop',{
    GFX,GLX:{},simRun:true,simLast:0,CAM:{auto:false},simId:'bang',
    SIMF:{bang:[()=>{},()=>{},()=>{}]},glSize:()=>changes++,requestAnimationFrame:()=>0
  });
  for(let i=1;i<=90;i++)frame(i*1000/30);
  assert.equal(changes,0);
  assert.equal(GFX.simScale,1);
  for(let i=1;i<=30;i++)frame(3000+i*55);
  assert.ok(changes>0);
  assert.ok(GFX.simScale<1);
});

test('www/index.html собран из src/',()=>{
  const r=spawnSync(process.execPath,[fileURLToPath(new URL('./build.mjs',import.meta.url)),'--check'],{encoding:'utf8'});
  assert.equal(r.status,0,r.stderr||r.stdout);
});
