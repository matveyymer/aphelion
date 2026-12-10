// ---- нижняя док-панель и меню «⋯» ----
function showDock(m){
  if(dockMode==='model'&&m!=='model')leaveNasaModel();
  if(m!==null&&mapModel)clearMapModel();
  $('nasaPage').hidden=m!=='model';
  document.body.classList.toggle('model-view',m==='model');
  $('evOpen').hidden=m!==null;
  dockMode=m;rail.hidden=m!=='sea';$('musp').hidden=m!=='mus';{const sp0=$('setp'),was=sp0.hidden;sp0.hidden=m!=='set';if(m==='set'&&was)sp0.scrollTop=0;}document.body.classList.toggle('mus',m==='mus'||m==='sim'||m==='set');
  {const sp=$('simp');if(sp){sp.hidden=m!=='sim';if(m==='sim')simStart();else simStop();}}
  $('dsim').classList.toggle('on',m==='sim');$('dset').classList.toggle('on',m==='set');
  $('dsea').classList.toggle('on',m==='sea');$('dmus').classList.toggle('on',m==='mus');
  tabsEl.hidden=true;qEl.hidden=m!=='sea';$('topsea').classList.toggle('on',m==='sea');
  if(m==='sea'){qEl.value='';buildList();qEl.focus();
    }
  const active=dockActive();
  for(const button of $('dock').querySelectorAll('button'))button.setAttribute('aria-current',button===active?'page':'false');
  try{dockInd(true);}catch(_){}
}
// «Вся система» — это вкладка дока: если открыта другая вкладка (музыка, поиск), нажатие только возвращает на карту, камера не двигается;
// нажатие, когда уже открыта карта, запускает перелёт ко всей системе
$('dsys').onclick=()=>{
  tourStop();
  if(dockMode!==null){showDock(null);return;}
  goSystem();
}
$('dsea').onclick=()=>{if(dockMode!=='sea')showDock('sea');};
document.addEventListener('pointerdown',e=>{if(dockMode==='sea'&&!e.target.closest('#rail,#topsea'))showDock(null);});
$('topsea').onclick=()=>showDock(dockMode==='sea'?null:'sea');
$('sbtog').onclick=()=>document.body.classList.toggle('sbc');
$('dsim').onclick=()=>{if(dockMode!=='sim')showDock('sim');};
$('dset').onclick=()=>{if(dockMode!=='set')showDock('set');};
tabsEl.hidden=true;qEl.hidden=true;
const toolsEl=$('tools'),menuBtn=$('menubtn');
function setMenu(o){vis(toolsEl,o);menuBtn.setAttribute('aria-expanded',o?'true':'false');menuBtn.classList.toggle('on',o);}
menuBtn.onclick=()=>setMenu(toolsEl.hidden);
document.addEventListener('pointerdown',e=>{if(!toolsEl.hidden&&!e.target.closest('#tools,#menubtn'))setMenu(false);});
for(const id of ['tourbtn','sidebtn','hidebtn'])$(id).addEventListener('click',()=>setMenu(false));
$('galaxyMapBtn').onclick=()=>{setMenu(false);menuBtn.focus({preventScroll:true});openGalaxyMap();};

// Горячие клавиши (компьютер): / или Ctrl+K — поиск, M — музыка, Home — вся система, Esc — закрыть, T — экскурсия, S — вид сбоку
addEventListener('keydown',e=>{
  const typing=document.activeElement&&(document.activeElement.tagName==='INPUT'||document.activeElement.tagName==='TEXTAREA');
  if(e.key==='Escape'&&dockMode==='model'){$('nasaBack').click();return;}
  if(e.key==='Escape'){vis(cmpEl,false);if(typing)document.activeElement.blur();tourStop();showDock(null);setMenu(false);return;}
  if(typing||e.altKey||e.metaKey&&e.key!=='k')return;
  if(e.key==='/'||(e.key.toLowerCase()==='k'&&(e.ctrlKey||e.metaKey))){e.preventDefault();tourStop();showDock('sea');return;}
  if(e.ctrlKey)return;
  const k=e.key.toLowerCase();
  if(k==='m'||k==='ь'){showDock(dockMode==='mus'?null:'mus');}
  else if(e.key==='Home'){tourStop();showDock(null);goSystem();}
  else if(k==='t'||k==='е'){$('tourbtn').click();}
  else if(k==='s'||k==='ы'){$('sidebtn').click();}
});

// На компьютере поиск живёт отдельным кружком справа, на телефоне остаётся в общем доке
{const mq=matchMedia('(min-width:701px)'),dockEl=$('dock'),sea=$('dsea');
 const place=()=>{if(mq.matches){dockEl.insertBefore(sea,$('dmus'));sea.classList.remove('panel');}else{dockEl.insertBefore(sea,$('dmus'));sea.classList.remove('panel');}try{dockInd(false);}catch(_){}};
 place();(mq.addEventListener?mq.addEventListener('change',place):mq.addListener(place));}

info.addEventListener('click',ev=>{const t=ev.target.closest('#bmbtn');if(!t)return;const id=t.dataset.bm;
  if(isBM(id))BM=BM.filter(x=>x!==id);else BM.push(id);saveBM();t.classList.toggle('on',isBM(id));t.textContent=isBM(id)?'★ В закладках':'☆ В закладки';buildList();});
// ---- сравнение размеров ----
const cmpEl=$('cmp');let cmpA='earth',cmpB='jupiter';
function cmpDraw(){
  const A=byId[cmpA],B=byId[cmpB];if(!A||!B)return;
  const cv2=cmpEl.querySelector('canvas'),dpr=Math.min(2,devicePixelRatio||1),w=cv2.clientWidth,h=cv2.clientHeight;
  cv2.width=w*dpr;cv2.height=h*dpr;const c=cv2.getContext('2d');c.scale(dpr,dpr);c.clearRect(0,0,w,h);
  const rA=A.rkm,rB=B.rkm,tot=2*rA+2*rB,k=Math.min((w-60)/tot,(h-50)/(2*Math.max(rA,rB)));
  const cy=h/2-8;let x=w/2-(tot*k)/2;
  for(const [o,r] of [[A,rA],[B,rB]]){
    const pr=Math.max(r*k,1.2);const cx=x+(r*k);
    const g=c.createRadialGradient(cx-pr*.35,cy-pr*.35,pr*.1,cx,cy,pr);const col=o.color||'#9ab';
    g.addColorStop(0,'#fff');g.addColorStop(.25,col);g.addColorStop(1,'#000');
    c.fillStyle=g;c.beginPath();c.arc(cx,cy,pr,0,7);c.fill();
    c.fillStyle='#e8ecf5';c.font='13px system-ui';c.textAlign='center';c.fillText(o.name,cx,h-8);
    x+=2*r*k+0;
  }
  const big=rA>=rB?A:B,sm=rA>=rB?B:A,ratio=big.rkm/sm.rkm;
  const vol=Math.pow(ratio,3);
  cmpEl.querySelector('.res').innerHTML='<b>'+big.name+'</b> шире в '+ratio.toLocaleString('ru-RU',{maximumFractionDigits:ratio<10?2:0})+' раз(а), чем <b>'+sm.name+'</b>. По объёму — примерно в '+(vol<10?vol.toLocaleString('ru-RU',{maximumFractionDigits:1}):Math.round(vol).toLocaleString('ru-RU'))+' р. Диаметры: '+Math.round(rA*2).toLocaleString('ru-RU')+' км и '+Math.round(rB*2).toLocaleString('ru-RU')+' км.';
}
function cmpOpen(){
  const list=OBJS.filter(o=>!o.isCraft&&o.rkm&&o.cat!=='meteor'&&o.cat!=='exo'&&o.cat!=='scope');
  const opts=s=>list.map(o=>'<option value="'+o.id+'"'+(o.id===s?' selected':'')+'>'+o.name+'</option>').join('');
  cmpEl.innerHTML=XBTN+'<h2>Сравнение размеров</h2><div class="sels"><select id="cA">'+opts(cmpA)+'</select><select id="cB">'+opts(cmpB)+'</select></div><canvas></canvas><div class="res"></div>';
  vis(cmpEl,true);cmpDraw();
  $('cA').onchange=e=>{cmpA=e.target.value;cmpDraw();};$('cB').onchange=e=>{cmpB=e.target.value;cmpDraw();};
}
cmpEl.addEventListener('click',e=>{if(e.target.closest('.x'))vis(cmpEl,false);});
$('cmpbtn').addEventListener('click',()=>{setMenu(false);cmpOpen();});
addEventListener('resize',()=>{if(!cmpEl.hidden)cmpDraw();});

// ---- «жидкое стекло» в доке: плавающая капсула выбора, которая перетекает между кнопками ----
const dockEl2=$('dock'),dind=document.createElement('span');dind.id='dind';dockEl2.prepend(dind);
let dpress=false,dtarget=null,dstretch=0;
function dockActive(){
  if(dockMode==='mus')return $('dmus');
  if(dockMode==='sim')return $('dsim');
  if(dockMode==='set')return $('dset');
  if(dockMode==='sea')return null;
  return $('dsys');
}
function dockInd(anim,el){
  const t=el||dockActive();
  if(!t){dind.style.opacity='0';return;}
  const first=dind.dataset.ready!=='1';
  if(first||!anim)dind.classList.add('nt');else dind.classList.remove('nt');
  dind.style.opacity='1';
  const moved=dind.dataset.at!==t.id;dind.dataset.at=t.id;
  dind.style.setProperty('--tx',t.offsetLeft+'px');dind.style.setProperty('--ty',t.offsetTop+'px');dind.style.width=t.offsetWidth+'px';dind.style.height=t.offsetHeight+'px';
  dind.dataset.ready='1';
  if(anim&&moved){dind.classList.add('stretch');clearTimeout(dstretch);dstretch=setTimeout(()=>dind.classList.remove('stretch'),170);}
  for(const b of dockEl2.querySelectorAll('button'))b.classList.toggle('cur',b===t);
}
dockEl2.addEventListener('pointerdown',e=>{
  const b=e.target.closest('button');if(!b)return;
  dpress=true;dtarget=b;dind.classList.add('press');dockEl2.classList.add('pressed');dockInd(true,b);
  try{dockEl2.setPointerCapture(e.pointerId);}catch(_){}
});
dockEl2.addEventListener('pointermove',e=>{
  if(!dpress)return;
  const el=document.elementFromPoint(e.clientX,e.clientY),b=el&&el.closest&&el.closest('#dock button');
  if(b&&b!==dtarget){dtarget=b;dockInd(true,b);}
});
const dockUp=e=>{
  if(!dpress)return;dpress=false;dind.classList.remove('press');dockEl2.classList.remove('pressed');
  const el=document.elementFromPoint(e.clientX,e.clientY),b=el&&el.closest&&el.closest('#dock button');
  // если палец увели на другую кнопку, сработает она; если вне дока, капсула вернётся
  if(b&&b!==e.target.closest('button'))b.click();
  setTimeout(()=>dockInd(true),0);
};
dockEl2.addEventListener('pointerup',dockUp);
dockEl2.addEventListener('pointercancel',()=>{dpress=false;dind.classList.remove('press');dockEl2.classList.remove('pressed');dockInd(true);});
addEventListener('resize',()=>dockInd(false));
if(document.fonts&&document.fonts.ready)document.fonts.ready.then(()=>dockInd(false));
dockInd(false);

