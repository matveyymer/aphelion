// Galaxy overview, not a dynamics model. ESA Hipparcos Vol. 1 §1.5.3 gives
// the J2000 equatorial → Galactic rotation. Invert the app's obliquity first.
// https://www.cosmos.esa.int/documents/532822/552851/vol1_all.pdf#page=136
const MW197_ROT=[
  [-.0548755604,-.8734370902,-.4838350155],
  [ .4941094279,-.4448296300, .7469822445],
  [-.8676661490,-.1980763734, .4559837762]
];
const MW197_RADIUS=50e3,MW197_SUN=26e3;
// Rounded orientation distances: NASA (the apparent disk edge is not sharp).
// https://science.nasa.gov/asset/hubble/milky-way-compared-to-galaxy-leda-1313424-artists-concept/
// https://science.nasa.gov/asset/hubble/compassscale-annotated-image-of-the-center-of-the-milky-way/
// https://science.nasa.gov/asset/webb/milky-way-center-meerkat-and-webb-labeled/
function galaxy197EclToGal(position,obliquity=OBL){
  const [x,y,z]=position,c=Math.cos(obliquity),s=Math.sin(obliquity);
  const j=y*c-z*s,k=y*s+z*c;
  return MW197_ROT.map(r=>r[0]*x+r[1]*j+r[2]*k);
}
function galaxy197Catalogue(objects){
  return objects.filter(o=>o.cat==='star'&&['static','bin'].includes(o.mode)&&!o.parent&&!o.isCraft)
    .map(o=>{
      const p=Array.isArray(o.P3)&&o.P3.length===3&&o.P3.every(Number.isFinite)&&Math.hypot(...o.P3)>0?o.P3:o.p3;
      if(!Array.isArray(p)||p.length!==3||!p.every(Number.isFinite)||Math.hypot(...p)===0)return null;
      const [x,y,z]=galaxy197EclToGal(p.map(n=>n/LY_AU));
      return {o,x,y,z,d:Math.hypot(x,y,z)};
    }).filter(Boolean).sort((a,b)=>a.d-b.d);
}
function openGalaxyMap(){
  if(document.getElementById('mw197'))return;
  const tr=(ru,en)=>typeof mediaText==='function'?mediaText(ru,en):ru;
  const lang=document.documentElement.lang==='en'?'en':'ru';
  const fmt=(n,m=0)=>Number(n).toLocaleString(lang==='en'?'en-US':'ru-RU',{maximumFractionDigits:m});
  const ly=tr('св. лет','ly'), signed=n=>(n>0?'+':'')+fmt(n,2);
  const catalogue=galaxy197Catalogue(OBJS),previous=document.activeElement;
  const d=document.createElement('dialog');
  d.id='mw197';d.setAttribute('aria-labelledby','mw197title');d.setAttribute('aria-describedby','mw197desc');
  d.style.cssText='width:min(94vw,760px);max-width:94vw;max-height:92dvh;box-sizing:border-box;margin:auto;padding:0;border:1px solid #344b69;border-radius:18px;background:#0c1421;color:#eef5ff;overflow:auto;color-scheme:dark;';
  d.innerHTML='<style>#mw197::backdrop{background:rgba(2,5,11,.82)}#mw197 .mw-pad{padding:clamp(12px,3vw,20px)}#mw197 .mw-title,#mw197 .mw-controls,#mw197 .mw-row{display:flex;align-items:center;gap:8px;flex-wrap:wrap}#mw197 .mw-title{justify-content:space-between}#mw197 h2{font-size:clamp(20px,4vw,25px);margin:0}#mw197 p{margin:8px 0;line-height:1.35;color:#bdcce1;font-size:13px}#mw197 button,#mw197 select{min-height:38px;max-width:100%;color:#e6f0ff;background:#172638;border:1px solid #405a7a;border-radius:9px;padding:5px 9px;font:inherit;font-size:13px}#mw197 button[aria-pressed=true]{background:#213f65;border-color:#8cbbff}#mw197 button:focus-visible,#mw197 select:focus-visible{outline:2px solid #9fe2ff;outline-offset:2px}#mw197 button:disabled{opacity:.45}#mw197 .mw-controls{margin:9px 0}#mw197 canvas{display:block;width:100%;height:clamp(220px,49dvh,475px);border-radius:12px;background:#050a13;box-shadow:0 0 0 1px #273951}#mw197 .mw-row{margin-top:10px}#mw197 .mw-row select{min-width:0;flex:1 1 180px}#mw197 .mw-info{min-height:1.35em}#mw197 [hidden]{display:none!important}#mw197 a{color:#9dccff}</style><div class="mw-pad"><div class="mw-title"><h2 id="mw197title"></h2><button type="button" data-mw="close" autofocus></button></div><p id="mw197desc"></p><div class="mw-controls" role="group" data-mw="layers"><button type="button" data-mw="solar"></button><button type="button" data-mw="near" aria-pressed="true"></button><button type="button" data-mw="galaxy" aria-pressed="false"></button><select data-mw="range"></select></div><canvas role="img"></canvas><div class="mw-row" data-mw="starrow"><select data-mw="star"></select><button type="button" data-mw="goto" disabled></button></div><p class="mw-info" data-mw="info" aria-live="polite"></p><p data-mw="legend"></p><p data-mw="source" hidden><a href="https://science.nasa.gov/svs/milky-way-anatomy/" target="_blank" rel="noopener noreferrer">NASA</a> · <a href="https://science.nasa.gov/asset/hubble/compassscale-annotated-image-of-the-center-of-the-milky-way/" target="_blank" rel="noopener noreferrer">Hubble</a></p></div>';
  const el=k=>d.querySelector('[data-mw="'+k+'"]');
  d.querySelector('h2').textContent=tr('Карта Млечного Пути','Milky Way map');
  el('close').textContent=tr('Закрыть','Close');
  el('solar').textContent=tr('Солнечная система','Solar System');
  el('near').textContent=tr('Соседние звёзды','Nearby stars');
  el('galaxy').textContent=tr('Галактика','Galaxy');
  el('goto').textContent=tr('К звезде на карте','Show star on map');
  el('layers').setAttribute('aria-label',tr('Слой карты','Map layer'));
  el('range').setAttribute('aria-label',tr('Расстояние от Солнца','Distance from the Sun'));
  el('star').setAttribute('aria-label',tr('Выбрать звезду на слое','Select a star in this layer'));
  const option=(sel,value,label)=>{const o=document.createElement('option');o.value=value;o.textContent=label;sel.append(o);};
  for(const n of [15,50,150,500])option(el('range'),n,fmt(n)+' '+ly);
  const canvas=d.querySelector('canvas'),cx=canvas.getContext('2d');
  let layer='near',radius=15,selected='',shown=[],size=null,markers=[],obs;
  const name=s=>typeof TR==='function'?TR(s):s;
  const starInfo=s=>name(s.o.name)+' · ≈ '+fmt(s.d,2)+' '+ly+' · '+tr('Δz от Солнца','Δz from Sun')+' '+signed(s.z)+' '+ly;
  function select(id,drawNow=true){
    selected=shown.some(s=>s.o.id===id)?id:'';
    el('star').value=selected;
    el('goto').disabled=!selected;
    el('info').textContent=selected?starInfo(shown.find(s=>s.o.id===selected)):
      tr('Выбери звезду на карте или в списке.','Pick a star on the map or from the list.');
    if(drawNow)draw();
  }
  function update(){
    const local=layer==='near';
    el('near').setAttribute('aria-pressed',String(local));el('galaxy').setAttribute('aria-pressed',String(!local));
    el('range').hidden=el('starrow').hidden=!local;el('source').hidden=local;
    d.querySelector('#mw197desc').textContent=local
      ?tr('Соседи Солнца в проекции на плоскость Галактики.','The Sun’s neighbors projected onto the Galactic plane.')
      :tr('Схема Галактики сверху: от нашего Солнца до её центра ≈ 26 000 световых лет.','Face-on galaxy sketch: about 26,000 light-years from our Sun to the center.');
    canvas.setAttribute('aria-label',local
      ?tr('Карта звёзд из каталога приложения в пределах '+fmt(radius)+' световых лет. Список под картой содержит все доступные точки.','App catalog stars within '+fmt(radius)+' light-years. The list below contains all points.')
      :tr('Схематичный диск Млечного Пути с отметками Солнца и Стрельца A*.','Schematic Milky Way disk with markers for the Sun and Sagittarius A*.'));
    el('legend').textContent=local
      ?tr('Точки: звёзды из каталога Aphelion. Координаты приблизительные, это не полный каталог. Смещение по вертикали от Солнца указано отдельно; масштаб линейный.','Dots: stars from the Aphelion catalog. Approximate positions; this is not a complete census. Vertical offset from the Sun is listed separately; scale is linear.')
      :tr('Диск, перемычка и рукава нарисованы условно. Отметка Стрелец A* указывает на центр, не запускает перелёт и не добавляет чёрную дыру в расчёт орбит.','Disk, bar and arms are illustrative. The Sagittarius A* marker locates the center; it does not launch a flight or add a black hole to the orbit solver.');
    if(local){
      shown=catalogue.filter(s=>s.d<=radius);
      el('star').replaceChildren();option(el('star'),'',tr('Звезда · расстояние от Солнца','Star · distance from the Sun'));
      for(const s of shown)option(el('star'),s.o.id,name(s.o.name)+' · '+fmt(s.d,2)+' '+ly);
      select(selected,false);
    }else el('info').textContent=tr('Диаметр условного диска ≈ 100 000 св. лет.','Illustrative disk diameter ≈ 100,000 light-years.');
    draw();
  }
  function draw(){
    if(!cx||!d.open)return;
    const rect=canvas.getBoundingClientRect(),w=rect.width,h=rect.height;
    if(w<4||h<4)return;
    const dpr=Math.min(window.devicePixelRatio||1,2),dw=Math.round(w*dpr),dh=Math.round(h*dpr);
    if(canvas.width!==dw||canvas.height!==dh){canvas.width=dw;canvas.height=dh;}
    cx.setTransform(dw/w,0,0,dh/h,0,0);cx.clearRect(0,0,w,h);
    const ox=w/2,oy=h/2,rr=Math.min(w,h)*.39,local=layer==='near',k=rr/(local?radius:MW197_RADIUS);
    size={w,h};markers=[];
    const point=(x,y,r,c)=>{cx.fillStyle=c;cx.beginPath();cx.arc(x,y,r,0,2*Math.PI);cx.fill();};
    const line=(x,y,ex,ey,color)=>{cx.strokeStyle=color;cx.beginPath();cx.moveTo(x,y);cx.lineTo(ex,ey);cx.stroke();};
    const label=(str,x,y,color='#c3d6ee',left=true)=>{
      cx.font='11px system-ui,sans-serif';cx.textAlign=left?'left':'right';
      cx.lineWidth=3;cx.strokeStyle='#050a13';cx.strokeText(str,x,y);
      cx.fillStyle=color;cx.fillText(str,x,y);
    };
    cx.lineWidth=1;
    if(local){
      cx.lineWidth=1;cx.setLineDash([3,5]);
      for(const f of [.25,.5,.75,1]){
        cx.strokeStyle='#253952';cx.beginPath();cx.arc(ox,oy,rr*f,0,2*Math.PI);cx.stroke();
      }
      cx.setLineDash([]);
      line(ox-rr,oy,ox+rr,oy,'#344a67');line(ox,oy-rr,ox,oy+rr,'#344a67');
      label('ℓ = 0°',ox+rr-2,oy-6,'#98adc8',false);
      label('ℓ = 90°',ox+7,oy-rr+10,'#98adc8');
      for(const s of shown){
        const x=ox+s.x*k,y=oy-s.y*k,active=s.o.id===selected;
        markers.push({id:s.o.id,x,y});
        const color=typeof s.o.color==='string'?s.o.color:'#9cc8fc';
        if(active)point(x,y,7,'rgba(108,188,255,.30)');
        point(x,y,active?4.2:2.9,color);
      }
      point(ox,oy,4,'#ffde90');label(tr('Солнце','Sun'),ox+7,oy+12,'#ffe6a9');
      const active=shown.find(s=>s.o.id===selected);
      if(active){
        const x=ox+active.x*k,y=oy-active.y*k,raw=name(active.o.name);
        const short=raw.length>23?raw.slice(0,22)+'…':raw;
        label(short,x+(x>ox?-7:7),Math.max(15,y-8),'#d6efff',x<=ox);
      }
    }else{
      const disk=cx.createRadialGradient(ox,oy,0,ox,oy,rr*1.05);
      for(const [f,c] of [[0,'#dcc8a2'],[.08,'#6d5770'],[.19,'#2c3157'],[.54,'#172a4c'],[.80,'#101b33'],[1,'#050a13']])disk.addColorStop(f,c);
      cx.fillStyle=disk;cx.fillRect(ox-rr*1.05,oy-rr*1.05,rr*2.1,rr*2.1);
      // Deterministic sampled density for an illustrative barred disk, never catalog points.
      let seed=87143;const rnd=()=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296;};
      for(let i=0;i<2200;i++){
        const a=rnd()*2*Math.PI,f=Math.sqrt(rnd()),b=f*f;
        const angle=i%3?a:a*.12+(i%2)*Math.PI+1.38+Math.log(.18+b)*3.25;
        const distance=rr*(i%3?f:.11+.86*b);
        const alpha=(i%3?.13:.27)*(1-f*.66);
        point(ox+Math.cos(angle)*distance,oy+Math.sin(angle)*distance,.35+rnd()*.68,'rgba(143,177,245,'+alpha+')');
      }
      cx.save();cx.translate(ox,oy);cx.rotate(-.42);
      cx.fillStyle='rgba(255,218,172,.25)';cx.beginPath();cx.ellipse(0,0,rr*.18,rr*.045,0,0,2*Math.PI);cx.fill();cx.restore();
      const sx=ox-MW197_SUN*k;
      cx.setLineDash([3,4]);line(sx,oy,ox,oy,'rgba(199,190,164,.67)');cx.setLineDash([]);
      point(sx,oy,4,'#ffda82');point(ox,oy,4,'#fff0da');
      label(tr('Солнце','Sun'),Math.max(3,sx-8),oy-12,'#ffe6a9',sx<64);
      label(tr('Стрелец A*','Sagittarius A*'),ox+7,oy+15,'#fff0da');
    }
    const scale=local?({15:5,50:10,150:50,500:100})[radius]:1e4;
    const x0=13,y0=h-15,x1=x0+scale*k;
    cx.lineWidth=1;line(x0,y0,x1,y0,'#c4d3e7');line(x0,y0-3,x0,y0+3,'#c4d3e7');line(x1,y0-3,x1,y0+3,'#c4d3e7');
    label(fmt(scale)+' '+ly,x0,y0-6);
  }
  el('close').onclick=()=>d.close();
  el('solar').onclick=()=>{d.close();if(typeof showDock==='function')showDock(null);goSystem(true);};
  el('near').onclick=()=>{layer='near';update();};el('galaxy').onclick=()=>{layer='galaxy';update();};
  el('range').onchange=()=>{radius=Number(el('range').value);update();};
  el('star').onchange=()=>select(el('star').value);
  el('goto').onclick=()=>{const s=shown.find(p=>p.o.id===selected);if(s){d.close();if(typeof showDock==='function')showDock(null);focusBody(s.o);}};
  canvas.addEventListener('click',e=>{
    if(layer!=='near'||!size)return;
    const r=canvas.getBoundingClientRect(),x=e.clientX-r.left,y=e.clientY-r.top;
    let best=null,min=13;
    for(const p of markers){const dist=Math.hypot(p.x-x,p.y-y);if(dist<min){min=dist;best=p;}}
    if(best)select(best.id);
  });
  // Keep the underlying map shortcuts from reacting to dialog controls.
  d.addEventListener('keydown',e=>{e.stopPropagation();if(e.key==='Escape'){e.preventDefault();d.close();}});
  d.addEventListener('close',()=>{if(obs)obs.disconnect();else window.removeEventListener('resize',draw);d.remove();if(previous?.isConnected)previous.focus();},{once:true});
  document.body.append(d);d.showModal();
  if(typeof ResizeObserver==='function'){obs=new ResizeObserver(draw);obs.observe(canvas);}else window.addEventListener('resize',draw);
  update();
}
