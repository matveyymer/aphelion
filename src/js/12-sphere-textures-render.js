// WebGL2-слой для сфер: если недоступен, рисуем запасные текстуры на 2D-канвасе
const glc=document.createElement('canvas');glc.id='gl';
let GL=null;try{GL=glc.getContext('webgl2',{premultipliedAlpha:true,alpha:true,antialias:true});}catch(e){GL=null;}
const fgc=document.createElement('canvas');fgc.id='fg';
const fctx=fgc.getContext('2d');
// ---- Дополнительные данные: статья в Википедии, скорость вращения (декоративная), свечение атмосферы ----
const EXTRA={
 sun:{wiki:'Солнце',spin:.012},
 mercury:{wiki:'Меркурий_(планета)',spin:.006},
 venus:{wiki:'Венера',spin:-.005,glow:'255,215,140'},
 earth:{wiki:'Земля',spin:.035,glow:'110,170,255'},
 mars:{wiki:'Марс',spin:.034,glow:'255,160,110'},
 jupiter:{wiki:'Юпитер',spin:.07},
 saturn:{wiki:'Сатурн',spin:.062},
 uranus:{wiki:'Уран_(планета)',spin:-.04,glow:'150,235,240'},
 neptune:{wiki:'Нептун_(планета)',spin:.045,glow:'110,140,255'},
 pluto:{wiki:'Плутон',spin:.01}
};
BODIES.forEach(b=>Object.assign(b,EXTRA[b.id]));

// ---- Процедурные текстуры (равнопромежуточная развёртка, по долготе бесшовная) ----
function hsh(ix,iy,s){let n=Math.imul(ix,374761393)^Math.imul(iy,668265263)^Math.imul(s,982451653);n=Math.imul(n^(n>>>13),1274126177);n^=n>>>16;return(n>>>0)/4294967295;}
function vn(u,v,cx,cy,s){
  const x=u*cx,y=v*cy,x0=Math.floor(x),y0=Math.floor(y),fx=x-x0,fy=y-y0;
  const sx=fx*fx*(3-2*fx),sy=fy*fy*(3-2*fy),i0=((x0%cx)+cx)%cx,i1=(i0+1)%cx;
  const a=hsh(i0,y0,s),b=hsh(i1,y0,s),c=hsh(i0,y0+1,s),d=hsh(i1,y0+1,s);
  return a+(b-a)*sx+(c-a)*sy+(a-b-c+d)*sx*sy;
}
function fbm(u,v,base,oct,s){
  let a=.5,sum=0,norm=0;
  for(let o=0;o<oct;o++){const cx=base*(1<<o);sum+=a*vn(u,v,cx,Math.max(2,cx>>1),s+o*17);norm+=a;a*=.5;}
  return sum/norm;
}
const mix=(c1,c2,t)=>{t=t<0?0:t>1?1:t;return[c1[0]+(c2[0]-c1[0])*t,c1[1]+(c2[1]-c1[1])*t,c1[2]+(c2[2]-c1[2])*t];};
const sat=v=>v<0?0:v>1?1:v;
const blob=(u,v,cu,cv,ru,rv)=>{let du=u-cu;if(du>.5)du-=1;if(du<-.5)du+=1;const e=(du/ru)**2+((v-cv)/rv)**2;return e<1?1-e:0;};

const TEX={
 sun:(u,v)=>{const n=fbm(u,v,10,4,10),m=fbm(u,v,5,3,11);let c=mix([255,110,15],[255,235,130],n*1.35-.1);if(m>.7)c=mix(c,[170,60,10],(m-.7)*5);return c;},
 mercury:(u,v)=>{const n=fbm(u,v,8,5,2),k=fbm(u,v,24,2,7),g=90+n*95;let c=[g,g*.97,g*.92];if(k>.78)c=mix(c,[55,52,50],(k-.78)*5);else if(k<.18)c=mix(c,[190,185,175],(.18-k)*3);return c;},
 venus:(u,v)=>{const w=fbm(u,v,3,4,4),b=Math.sin(v*22+w*7)*.5+.5;return mix([214,172,105],[247,228,176],b*.6+w*.4);},
 earth:(u,v)=>{
   const n=fbm(u,v,4,5,1),lat=Math.abs(v-.5)*2;let c;
   if(n>.5){const d=fbm(u,v,3,4,21);c=mix([52,118,52],[150,132,88],sat((n-.5)*4+lat*.4));if(d>.58&&lat<.55)c=mix(c,[205,180,112],sat((d-.58)*5));if(n>.66)c=mix(c,[118,98,70],sat((n-.66)*6));}
   else c=mix([6,34,104],[28,108,190],sat((n-.2)*3.4));
   if(lat>.86+fbm(u,v,8,2,3)*.06)c=mix(c,[240,245,250],.95);
   const cl=fbm(u,v,6,4,9);return mix(c,[255,255,255],sat((cl-.5)*3.2)*.85);},
 mars:(u,v)=>{const n=fbm(u,v,5,5,3),m=fbm(u,v,3,4,5),lat=Math.abs(v-.5)*2;let c=mix([150,68,38],[208,128,82],n);if(m<.42)c=mix(c,[88,48,36],sat((.42-m)*5));if(lat>.92)c=mix(c,[245,240,235],.85);return c;},
 jupiter:(u,v)=>{
   const w=fbm(u,v,4,4,6),t=Math.sin(v*Math.PI*17+w*3.2)*.5+.5;let c=mix([158,104,72],[238,218,188],t);
   if(Math.sin(v*Math.PI*9+w)>.55)c=mix(c,[186,118,78],.55);
   const g=blob(u,v,.3,.64,.09,.045);if(g>0)c=mix(c,[192,78,48],sat(g*2.4));return c;},
 saturn:(u,v)=>{const w=fbm(u,v,4,3,12),t=Math.sin(v*Math.PI*15+w*2.4)*.5+.5;return mix([186,160,108],[236,218,166],t*.8+.1);},
 uranus:(u,v)=>{const w=fbm(u,v,3,3,13),t=Math.sin(v*Math.PI*9+w*1.5)*.5+.5;return mix([112,200,212],[156,228,232],t*.5+(1-Math.abs(v-.5)*2)*.1);},
 neptune:(u,v)=>{
   const w=fbm(u,v,4,4,14),t=Math.sin(v*Math.PI*11+w*2.5)*.5+.5;let c=mix([26,56,176],[66,108,236],t);
   const s=blob(u,v,.6,.4,.1,.06);if(s>0)c=mix(c,[10,24,100],sat(s*2.5));
   const k=fbm(u,v,10,3,15);if(k>.68&&Math.abs(v-.4)<.18)c=mix(c,[225,235,255],sat((k-.68)*4));return c;},
 pluto:(u,v)=>{
   const n=fbm(u,v,6,5,8);let c=mix([128,96,76],[214,194,168],n);
   const h=blob(u,v,.4,.46,.13,.14);if(h>0)c=mix(c,[240,226,206],sat(h*2));
   const d=blob(u,v,.08,.55,.14,.12);if(d>0)c=mix(c,[74,46,38],sat(d*2));return c;}
};
const TW=512,TH=256;
function buildTex(b){
  const f=TEX[b.id];if(!f)return;
  const c=document.createElement('canvas');c.width=TW;c.height=TH;
  const g=c.getContext('2d'),im=g.createImageData(TW,TH),d=im.data;
  for(let y=0;y<TH;y++){const v=(y+.5)/TH;for(let x=0;x<TW;x++){const p=f(x/TW,v),i=(y*TW+x)*4;d[i]=p[0];d[i+1]=p[1];d[i+2]=p[2];d[i+3]=255;}}
  g.putImageData(im,0,0);b.tex=c;
}
// генерируем по одной текстуре за такт, чтобы страница не зависала при открытии
(function next(i){if(GL||i>=BODIES.length)return;buildTex(BODIES[i]);setTimeout(()=>next(i+1),0);})(0);

// ---- Рисование сферы с вращением, затенением и атмосферой ----
function canvasSphereLight(b){
  const v=lightView(b),plane=Math.hypot(v[0],v[1]);
  return plane>1e-7?{dx:v[0]/plane,dy:-v[1]/plane,front:v[2]}:{dx:0,dy:0,front:v[2]};
}
function drawSphere(b,x,y,R){
  const tex=b.tex;
  if(b.glow&&R>8){
    const g=ctx.createRadialGradient(x,y,R*.92,x,y,R*1.28);
    g.addColorStop(0,'rgba('+b.glow+',.45)');g.addColorStop(1,'rgba('+b.glow+',0)');
    ctx.fillStyle=g;ctx.beginPath();ctx.arc(x,y,R*1.28,0,6.2832);ctx.fill();
  }
  ctx.save();ctx.beginPath();ctx.arc(x,y,R,0,6.2832);ctx.clip();
  const sw=TW/2,off=(((performance.now()/1000)*(b.spin||0))%1+1)%1*TW,s1=Math.min(sw,TW-off);
  ctx.drawImage(tex,off,0,s1,TH,x-R,y-R,2*R*s1/sw,2*R);
  if(s1<sw)ctx.drawImage(tex,0,0,sw-s1,TH,x-R+2*R*s1/sw,y-R,2*R*(sw-s1)/sw,2*R);
  // затемнение к краю диска
  const lg=ctx.createRadialGradient(x,y,R*.5,x,y,R);
  lg.addColorStop(0,'rgba(0,0,0,0)');lg.addColorStop(1,b.fixed?'rgba(120,30,0,.35)':'rgba(0,0,0,.5)');
  ctx.fillStyle=lg;ctx.fillRect(x-R,y-R,2*R,2*R);
  if(!b.fixed&&b.cat!=='star'){
    // Canvas approximation: projected star direction matches the WebGL renderer.
    const l=canvasSphereLight(b);
    if(l.dx||l.dy){
      const sg=ctx.createLinearGradient(x+l.dx*R,y+l.dy*R,x-l.dx*R,y-l.dy*R);
      sg.addColorStop(0,'rgba(0,0,0,0)');sg.addColorStop(.45,'rgba(0,0,0,0)');sg.addColorStop(.72,'rgba(0,0,0,.55)');sg.addColorStop(1,'rgba(0,0,0,.93)');
      ctx.fillStyle=sg;ctx.fillRect(x-R,y-R,2*R,2*R);
    }else if(l.front<-.5){
      ctx.fillStyle='rgba(0,0,0,.86)';ctx.fillRect(x-R,y-R,2*R,2*R);
    }
  }
  ctx.restore();
}
