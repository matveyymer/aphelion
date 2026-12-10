// звёзды фона
const stars=Array.from({length:0},()=>({x:R(),y:R(),a:.25+R()*.6,s:R()<.1?1.6:1}));
// облако Оорта: внутреннее уплощённое, внешнее шарообразное
const oort=[];
for(let i=0;i<6500;i++){
  const inner=i<2600, r1=inner?OORT_IN:20000, r2=inner?20000:OORT_OUT;
  const r=Math.cbrt(R()*(r2**3-r1**3)+r1**3), th=R()*Math.PI*2;
  const cz=inner?(R()*2-1)*.35:(R()*2-1), k=Math.sqrt(1-cz*cz);
  oort.push([r*k*Math.cos(th),r*k*Math.sin(th),r*cz,R(),R()]); // [x,y,z, яркость/размер, оттенок]
}
// пояс астероидов и пояс Койпера (частицы вращаются по закону Кеплера)
function belt(n,a1,a2,zs){return Array.from({length:n},()=>{const a=a1+R()*(a2-a1);return{a,th:R()*6.283,w:6.283/365.256/Math.pow(a,1.5),z:(R()+R()+R()-1.5)*a*zs};});}
const asteroids=belt(1600,2.1,3.3,.1);
// Пояс Койпера: классический (42–48 а.е., малые наклоны), плутино в резонансе 2:3 с Нептуном (≈39,4 а.е.), рассеянный диск (до 100 а.е.)
const kuiper=[].concat(belt(1500,42,48,.09),belt(500,39,39.9,.22),belt(450,48,100,.3));
// Вояджер-1: направление по эклиптике, расстояние на 18 ноября 2026 ≈ 173 а.е. (1 световые сутки)
const V1=[-31.9,-138.0];

let SIDE=false,TRAILS=true,TILT=0,TILT_T=0,TC=1,TS=0;const tY=(y,z)=>y*TC+z*TS;
const toX=x=>W/2+(x-cam.x)*cam.ppa, toY=y=>H/2-(y-cam.y)*cam.ppa;
const fromX=sx=>cam.x+(sx-W/2)/cam.ppa, fromY=sy=>cam.y-(sy-H/2)/cam.ppa;
const clamp=(v,a,b)=>Math.min(b,Math.max(a,v));

function fmtLen(au){
  const km=au*KM_AU;
  if(km<=0)return '0 км';
  if(km<1) return Math.round(km*1000).toLocaleString('ru-RU')+(document.documentElement.lang==='en'?' m':' м');
  if(au<0.02) return (km<100?km.toLocaleString('ru-RU',{maximumFractionDigits:1}):Math.round(km).toLocaleString('ru-RU'))+' км';
  if(au<1000) return au.toLocaleString('ru-RU',{maximumFractionDigits:au<10?2:1})+' а.е. ('+(km/1e6<1000?(km/1e6).toLocaleString('ru-RU',{maximumFractionDigits:0})+' млн км':(km/1e9).toLocaleString('ru-RU',{maximumFractionDigits:1})+' млрд км')+')';
  if(au<20000) return Math.round(au).toLocaleString('ru-RU')+' а.е.';
  return Math.round(au).toLocaleString('ru-RU')+' а.е. ('+(au/AU_LY).toLocaleString('ru-RU',{maximumFractionDigits:2})+' св. лет)';
}
function fmtLight(au){
  const s=au*LS_AU;
  if(s<=0)return '0 с';
  if(s<.01) return (s*1000).toLocaleString('ru-RU',{maximumFractionDigits:2})+' мс';
  if(s<1) return s.toFixed(2).replace('.',',')+' с';
  if(s<90) return s.toFixed(1).replace('.',',')+' с';
  if(s<5400) return Math.floor(s/60)+' мин '+Math.round(s%60)+' с';
  if(s<172800) return (s/3600).toLocaleString('ru-RU',{maximumFractionDigits:1})+' ч';
  if(s<31557600*2) return (s/86400).toLocaleString('ru-RU',{maximumFractionDigits:1})+' сут';
  return (s/31557600).toLocaleString('ru-RU',{maximumFractionDigits:1})+' лет';
}


function drawBackground(){
  ctx.fillStyle='#000';ctx.fillRect(0,0,W,H);
  if(!PTS.ok)for(const s of stars){ctx.globalAlpha=s.a;ctx.fillStyle='#fff';ctx.fillRect(s.x*W,s.y*H,s.s,s.s);}
  ctx.globalAlpha=1;
}
function ring(r,color,dash,label,lw=1,fadeK=1){
  const px=r*cam.ppa; if(px<6||px>1e5)return;
  fadeK*=Math.min(1,(px-6)/40);
  const cx=Math.round(toX(0))+.5,cy=Math.round(toY(0))+.5;
  const m=color.match(/rgba\(([\d.]+),\s*([\d.]+),\s*([\d.]+),\s*([\d.]+)\)/),al=(m?Math.min(1,+m[4]*1.35):.7)*fadeK,rgb=m?m[1]+','+m[2]+','+m[3]:'180,200,255';
  ctx.strokeStyle='rgba('+rgb+','+al+')';ctx.lineWidth=1;ctx.setLineDash(dash);
  ctx.beginPath();ctx.arc(cx,cy,px,0,6.2832);ctx.stroke();ctx.setLineDash([]);
  if(label){
    const lx=Math.round(cx), ly=Math.round(cy-px); // метка на верхней точке кольца, если она на экране
    if(ly>20&&ly<H-90&&lx>0&&lx<W){ctx.font='600 12px IBM Plex Mono,monospace';ctx.textAlign='center';ctx.lineJoin='round';ctx.lineWidth=3.5;ctx.strokeStyle='rgba(4,6,12,.85)';ctx.strokeText(label,lx,ly-7);ctx.fillStyle='rgb('+rgb+')';ctx.fillText(label,lx,ly-7);}
  }
}
// мягкие круглые «ледяные» частицы: спрайты трёх оттенков, рисуются в родном разрешении холста
const OORT_SP=[];
function oortSprites(){
  const d=Math.max(1,Math.round(DPR*2))/1,S=Math.round(16*d);
  if(OORT_SP.key===S)return;OORT_SP.length=0;OORT_SP.key=S;
  for(const [c0,c1] of [['255,255,255','150,195,255'],['235,242,255','120,160,255'],['255,225,235','190,150,255']]){
    const c=document.createElement('canvas');c.width=c.height=S;const g=c.getContext('2d');
    const gr=g.createRadialGradient(S/2,S/2,0,S/2,S/2,S/2);
    gr.addColorStop(0,'rgba('+c0+',1)');gr.addColorStop(.22,'rgba('+c0+',.85)');gr.addColorStop(.5,'rgba('+c1+',.28)');gr.addColorStop(1,'rgba('+c1+',0)');
    g.fillStyle=gr;g.fillRect(0,0,S,S);OORT_SP.push(c);
  }
}
function drawOort(){
  if(cam.ppa<3&&!PTS.ok){
    oortSprites();
    const al=clamp(0.95-Math.log10(cam.ppa/0.003)*.18,0.2,.95);
    const sz=clamp(3.2+Math.log10(1/Math.max(cam.ppa,1e-4))*.35,3,5.2);
    for(const p of oort){
      const x=toX(p[0]),y=toY(tY(p[1],p[2]));
      if(x<-8||y<-8||x>W+8||y>H+8)continue;
      const s=sz*(.55+.9*p[3]);
      ctx.globalAlpha=al*(.35+.65*p[3]);
      ctx.drawImage(OORT_SP[p[4]<.6?0:p[4]<.85?1:2],x-s/2,y-s/2,s,s);
    }
    ctx.globalAlpha=1;
  }
  ring(OORT_IN,'rgba(127,178,255,.55)',[3,6],'Внутренний край ≈ 2 000 а.е.');
  ring(OORT_OUT,'rgba(127,178,255,.45)',[2,8],'Внешний край ≈ 100 000 а.е. (1,6 св. года)');
  ring(120,'rgba(100,210,255,.4)',[4,5],cam.ppa>0.3&&cam.ppa<20?'Гелиопауза ≈ 120 а.е.':'');
}
function drawBelts(){
  const B=NBS.belt,na=asteroids.length;
  const draw=(arr,i0,col,al)=>{
    ctx.fillStyle=col;ctx.globalAlpha=al;
    if(B){const X=B.x;for(let k=0;k<arr.length;k++){const j=(i0+k)*3,x=toX(X[j]),y=toY(tY(X[j+1],X[j+2]));if(x>=0&&y>=0&&x<W&&y<H)ctx.fillRect(x,y,1.3,1.3);}}
    else for(const p of arr){const th=p.th+p.w*tsim,x=toX(p.a*Math.cos(th)),y=toY(tY(p.a*Math.sin(th),p.z));if(x>=0&&y>=0&&x<W&&y<H)ctx.fillRect(x,y,1.3,1.3);}
    ctx.globalAlpha=1;
  };
  if(PTS.ok)return;
  if(cam.ppa>1.5)draw(asteroids,0,'#a79d90',.7);
  if(cam.ppa>.08&&cam.ppa<60)draw(kuiper,na,'#9aa4b8',.55);
}
