// ---- вибрация (тактильный отклик) ----
// Android/Chrome: navigator.vibrate. iPhone (Safari 18+): API вибрации нет, поэтому используется системный переключатель, который даёт лёгкий отклик.
let HAP=true,HAPI=2,MHAP=true,MHI=2,QSAVE=false;
const lsGet=(k,d)=>{try{const v=localStorage.getItem(k);return v===null?d:v;}catch(_){return d;}},lsSet=(k,v)=>{try{localStorage.setItem(k,v);}catch(_){}};
HAP=lsGet('ss_hap','1')!=='0';HAPI=Math.max(1,Math.min(3,+lsGet('ss_hapi','2')||2));MHAP=lsGet('ss_mhap','1')!=='0';MHI=Math.max(1,Math.min(3,+lsGet('ss_mhi','2')||2));QSAVE=lsGet('ss_q','0')==='1';
if(QSAVE)DPRCAP=1;
const hapSw=document.createElement('label');hapSw.setAttribute('aria-hidden','true');
hapSw.style.cssText='position:fixed;left:-99px;top:-99px;opacity:0;pointer-events:none;width:1px;height:1px;overflow:hidden';
hapSw.innerHTML='<input type="checkbox" switch tabindex="-1">';document.body.appendChild(hapSw);
function hapFire(l){ // l: 1 лёгкий, 2 средний, 3 сильный, 4 максимальный
  l=Math.max(1,Math.min(4,l|0));
  try{const H=window.Capacitor&&Capacitor.Plugins&&Capacitor.Plugins.Haptics;if(H){H.impact({style:l>2?'HEAVY':l>1?'MEDIUM':'LIGHT'});if(l>3)setTimeout(()=>{try{H.impact({style:'HEAVY'});}catch(_){}},45);return;}}catch(_){}
  try{if(navigator.vibrate&&navigator.vibrate([12,22,34,48][l-1]))return;}catch(_){}
  try{for(let i=0;i<l;i++)setTimeout(()=>{try{hapSw.click();}catch(_){}},i*34);}catch(_){}
}
// вибрация интерфейса: уровень задаёт пользователь (слабая/средняя/сильная), крупные события (≥24) на ступень сильнее, мелкие (≤8) на ступень слабее
function haptic(ms){if(!HAP)return;ms=ms||9;hapFire(HAPI+(ms>=24?1:0)-(ms<=8?1:0));}
// музыкальная тактильность: отклик в такт кикам, клэпам и басам; включается и настраивается отдельно от вибрации интерфейса
let _mbT=0;
function musBeat(kind,t){
  if(!MHAP)return;
  const c=window.MUS&&MUS.ctx;const d=c?Math.max(0,(t-c.currentTime)*1000):0;
  setTimeout(()=>{if(!MHAP)return;const n=performance.now();if(n-_mbT<45)return;_mbT=n;hapFire(kind==='k'?MHI+1:MHI);},d);
}
document.addEventListener('click',e=>{if(e.target.closest('#setp .seg button,#sHap,#sMhap'))return;if(e.target.closest('button,.tick'))haptic(16);},true);

