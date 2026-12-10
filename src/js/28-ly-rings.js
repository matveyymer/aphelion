// Круги расстояния в световых годах от Солнца: видны, когда на экране помещаются звёзды
function drawLyRings(){
  if(cam.ppa>.02)return;
  const ly=LY_AU*cam.ppa;if(ly<.06)return;
  const steps=[1,2,4,8,16,32,64,128,256,512],M=Math.max(W,H);
  const sm=x=>{x=Math.max(0,Math.min(1,x));return x*x*(3-2*x);};
  // уровни колец вложены друг в друга: при отдалении мелкие плавно гаснут, крупные проявляются
  for(let i=0;i<steps.length;i++){
    const st=steps[i],w=sm((st*ly-26)/44);if(w<=0)continue;
    const big=steps[i+1];
    for(let n=st;n<=512;n+=st){
      if(big&&n%big===0)continue;
      const px=n*ly;if(px<26)continue;if(px>M*1.6)break;
      const out=sm((M*1.6-px)/(M*.5));
      ring(n*LY_AU,'rgba(143,184,255,.28)',[2,9],'',1,w*out);
    }
  }
}
function drawGlowSun(x,y,R,rgb){rgb=rgb||'255,190,80';
  const rad=Math.max(R,3),gr=Math.min(rad*3+22,6000),s0=rad/gr;
  const g=ctx.createRadialGradient(x,y,0,x,y,gr);
  g.addColorStop(0,'rgba(255,250,240,.6)');g.addColorStop(Math.min(s0*.9,.3),'rgba('+rgb+',.3)');g.addColorStop(Math.min(s0*1.7,.55),'rgba('+rgb+',.09)');
  g.addColorStop(Math.min(s0*2.6,.85),'rgba('+rgb+',.025)');g.addColorStop(1,'rgba('+rgb+',0)');
  ctx.fillStyle=g;ctx.beginPath();ctx.arc(x,y,gr,0,6.2832);ctx.fill();
  if(R<25){ // слабые лучи дифракции у далёких звёзд
    const L=Math.min(gr*.7,90)*(R<5?1:.6);ctx.save();ctx.translate(x,y);ctx.lineWidth=1;
    for(const a of [0,Math.PI/2]){const lg=ctx.createLinearGradient(-L,0,L,0);lg.addColorStop(0,'rgba('+rgb+',0)');lg.addColorStop(.5,'rgba('+rgb+',.18)');lg.addColorStop(1,'rgba('+rgb+',0)');
      ctx.save();ctx.rotate(a+.6);ctx.strokeStyle=lg;ctx.beginPath();ctx.moveTo(-L,0);ctx.lineTo(L,0);ctx.stroke();ctx.restore();}
    ctx.restore();}
  if(R>25){ // лучи короны медленно меняются
    const t=performance.now()/1000;ctx.save();ctx.translate(x,y);ctx.lineCap='round';ctx.lineWidth=Math.max(1.5,R*.018);
    for(let i=0;i<40;i++){const a=i*.157+t*.012,k=Math.abs(Math.sin(i*7.31+t*.25));
      ctx.strokeStyle='rgba('+rgb+','+(.03+.06*k).toFixed(3)+')';ctx.beginPath();ctx.moveTo(Math.cos(a)*R*1.03,Math.sin(a)*R*1.03);ctx.lineTo(Math.cos(a)*R*(1.12+.6*k),Math.sin(a)*R*(1.12+.6*k));ctx.stroke();}
    ctx.restore();}
  if(R<5){ctx.fillStyle='rgba(255,250,240,.85)';ctx.beginPath();ctx.arc(x,y,1.8,0,6.2832);ctx.fill();}
}
let voyagerPreview=null,voyagerRequested=false,voyagerPreviewDetailed=false;
function drawVoyager(x,y,scale){
  if(!voyagerRequested){
    voyagerRequested=true;
    mediaImage('models/voyager1-close.png').then(im=>{
      voyagerPreview=im;voyagerPreviewDetailed=true;
    }).catch(()=>mediaImage('models/voyager1.png').then(im=>voyagerPreview=im).catch(()=>{}));
  }
  if(!voyagerPreview){drawMarker(byId.voyager1,x,y,true);return;}
  // Orthographic render of the packaged NASA GLB, 32 metres across.
  const size=32*scale;
  fctx.save();
  fctx.imageSmoothingQuality='high';
  if(voyagerPreviewDetailed){
    const width=size*960/2048,height=size*900/2048;
    fctx.drawImage(voyagerPreview,x-width/2,y-height/2,width,height);
  }else{
    fctx.drawImage(voyagerPreview,x-size*398.5/1024,y-size*377.5/1024,size,size);
  }
  fctx.restore();
  drawVoyagerRuler(x,y,scale);
}
function drawVoyagerRuler(x,y,scale){
  if(scale<4)return;
  const bx=x-2*scale,by=Math.min(H-90,y+7.2*scale+12);
  fctx.save();fctx.strokeStyle=fctx.fillStyle='#d6dce1';fctx.lineWidth=1;
  fctx.beginPath();fctx.moveTo(bx,by-4);fctx.lineTo(bx,by);fctx.lineTo(bx+scale,by);fctx.lineTo(bx+scale,by-4);fctx.stroke();
  fctx.textAlign='left';fctx.font='12px system-ui';fctx.fillText(mediaText('1 м','1 m'),bx,by+15);fctx.restore();
}
function drawMarker(o,x,y,sel){
  const c=o.cat==='planet'||o.cat==='moon'?o.color:CATCOL[o.cat]||o.color;
  fctx.fillStyle=c;fctx.strokeStyle=c;
  if(o.isCraft){
    fctx.save();fctx.translate(x,y);fctx.rotate(Math.PI/4);
    fctx.fillRect(-3,-3,6,6);fctx.restore();
  }else if(o.cat==='comet'){
    fctx.beginPath();fctx.arc(x,y,3,0,6.2832);fctx.fill();
  }else{
    fctx.beginPath();fctx.arc(x,y,o.cat==='planet'||o.fixed?3.5:2.6,0,6.2832);fctx.fill();
  }
}
const tailSprite=(()=>{const cache={};return(r,g,b)=>{
  const k=r+','+g+','+b;if(cache[k])return cache[k];
  const s=document.createElement('canvas');s.width=s.height=64;
  const q=s.getContext('2d'),gr=q.createRadialGradient(32,32,0,32,32,32);
  for(const [o,al] of [[0,1],[.12,.82],[.25,.55],[.42,.26],[.6,.1],[.78,.03],[1,0]])gr.addColorStop(o,'rgba('+r+','+g+','+b+','+al+')');
  q.fillStyle=gr;q.fillRect(0,0,64,64);return cache[k]=s;};})();
function drawTail(o,x,y){
  // Хвост имеет реальную длину в а.е. и направлен от Солнца: при приближении он остаётся хвостом, а не плашкой фиксированного размера
  const P=o.P3;if(!P)return;const r=Math.hypot(P[0],P[1],P[2]);if(r>5.5||r<.02)return;
  const act=Math.min(1,(5.5-r)/2.2),Lw=.3*Math.pow(Math.max(r,.3),-1.25)*act;   // а.е.
  const ux=P[0]/r,uy=P[1]/r,uz=P[2]/r;
  const sp=(a)=>[toX(P[0]+ux*Lw*a),toY(tY(P[1]+uy*Lw*a,P[2]+uz*Lw*a))];
  let [ex,ey]=sp(1);
  let dx=ex-x,dy=ey-y,Lpx=Math.hypot(dx,dy);if(Lpx<.5)return;
  const MAXL=Math.max(W,H)*2.5;let fade=1,clampK=1;
  if(Lpx>MAXL){fade=0.35;clampK=MAXL/Lpx;dx*=clampK;dy*=clampK;ex=x+dx;ey=y+dy;Lpx=MAXL;}
  const nx=-dy/Lpx,ny=dx/Lpx;
  // отставание пылевого хвоста: против скорости
  let bx=0,by=0;const k=NBS.idx&&NBS.idx[o.id];
  if(k!==undefined&&NBS.eng){const v=NBS.eng.v[k],m=Math.hypot(v[0],v[1],v[2])||1;const q=[toX(P[0]-v[0]/m*Lw*.22+ux*Lw*.5),toY(tY(P[1]-v[1]/m*Lw*.22+uy*Lw*.5,P[2]-v[2]/m*Lw*.22+uz*Lw*.5))];// смещение считается в тех же пикселях, что и сжатая длина хвоста, и ограничено долей длины
    bx=(q[0]-(x+dx*.5/clampK))*clampK;by=(q[1]-(y+dy*.5/clampK))*clampK;const bl=Math.hypot(bx,by),bm=Lpx*.35;if(!(bl<=bm)){const kk=isFinite(bl)&&bl>0?bm/bl:0;bx*=kk;by*=kk;}}
  const comaR=Math.max(3.5,Math.min(40,Lpx*.05,.04*Lw*cam.ppa+3));
  const wHead=Math.max(1.2,comaR*.5),wEnd=Math.max(wHead*2,Lpx*.06);
  const c=fctx;c.save();c.globalCompositeOperation='lighter';
  // хвосты рисуются цепочкой мягких спрайтов вдоль кривой: профиль плавный, без полос и жёстких краёв
  const chain=(spr,pt,rad,dens)=>{
    const rMin=Math.max(1.5,rad(0));
    const n=Math.max(18,Math.min(900,Math.ceil(Lpx/(rMin*.3))));
    const step=Lpx/n;
    for(let i=0;i<=n;i++){
      const t=i/n,r=rad(t),a=Math.min(.9,dens(t)*step/(r*1.1));
      if(a<.003)continue;
      const p=pt(t);if(p[0]<-r||p[0]>W+r||p[1]<-r||p[1]>H+r)continue;c.globalAlpha=a;c.drawImage(spr,p[0]-r,p[1]-r,r*2,r*2);
    }
  };
  // пылевой хвост: широкий, изогнутый, тёплый
  const cx=x+dx*.55+bx*1.6,cy=y+dy*.55+by*1.6,tx=ex+bx*2,ty=ey+by*2;
  chain(tailSprite(255,228,192),
    t=>{const u=1-t;return [u*u*x+2*u*t*cx+t*t*tx,u*u*y+2*u*t*cy+t*t*ty];},
    t=>wHead*1.3+wEnd*1.25*Math.pow(t,.85),
    t=>1.5*fade*Math.pow(1-t,1.5)+.2*fade*(1-t));
  // ионный хвост: узкий, прямой, голубой
  chain(tailSprite(130,200,255),
    t=>[x+dx*t,y+dy*t],
    t=>wHead*.9+wEnd*.3*t,
    t=>1.1*fade*Math.pow(1-t,1.1));
  c.globalAlpha=1;c.globalCompositeOperation='source-over';
  // кома
  g=c.createRadialGradient(x,y,0,x,y,comaR*2.2);g.addColorStop(0,'rgba(235,248,255,.9)');g.addColorStop(.25,'rgba(190,230,255,.35)');g.addColorStop(.6,'rgba(170,220,255,.08)');g.addColorStop(1,'rgba(160,215,255,0)');
  c.fillStyle=g;c.beginPath();c.arc(x,y,comaR*2.2,0,6.2832);c.fill();
  c.restore();
}
