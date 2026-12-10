// ---------- Музыка: плеер с обложкой, очередь, mp3 из папки music/ с чтением тегов ----------
var MP=null;
function mpS(){return MP||(MP={kind:'gen',fi:-1,files:[],audio:null,q:'',openQ:false,openB:false,scan:0,cur:0});}
const mpEsc=s=>String(s==null?'':s).replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));
function mpHash(s){let h=2166136261;for(let i=0;i<s.length;i++){h^=s.charCodeAt(i);h=Math.imul(h,16777619);}return h>>>0;}
function mpRnd(seed){let a=seed||1;return()=>{a|=0;a=a+0x6D2B79F5|0;let t=Math.imul(a^a>>>15,1|a);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296;};}
// обложка, которая рисуется по названию трека: 8 разных стилей и палитр
function mpCover(cv,title,img,sz){
  const W=cv.width=cv.height=sz||640,c=cv.getContext('2d');
  if(img){const r=Math.max(W/img.width,W/img.height),w=img.width*r,h=img.height*r;c.drawImage(img,(W-w)/2,(W-h)/2,w,h);return;}
  const H=mpHash(title||'a'),R=mpRnd(H),st=({'Тишина космоса':8,'Пульсары и орбиты':9,'Лунное фортепиано':10,'Sound background':11,'Звуковой фон':11})[title]||H%8,h0=R()*360,h1=(h0+50+R()*130)%360,h2=(h1+40+R()*90)%360;
  const hs=(h,s,l,a)=>'hsla('+h+','+s+'%,'+l+'%,'+(a==null?1:a)+')';
  const lin=(x0,y0,x1,y1,st2)=>{const g=c.createLinearGradient(x0,y0,x1,y1);st2.forEach((q,i)=>g.addColorStop(i/(st2.length-1),q));return g;};
  const glow=(x,y,r,col,a)=>{const g=c.createRadialGradient(x,y,0,x,y,r);g.addColorStop(0,col.replace('A',a));g.addColorStop(1,col.replace('A',0));c.fillStyle=g;c.beginPath();c.arc(x,y,r,0,6.3);c.fill();};
  const stars=n=>{for(let i=0;i<n;i++){c.fillStyle='rgba(255,255,255,'+(.2+R()*.7)+')';c.beginPath();c.arc(R()*W,R()*W,(.5+R()*1.6)*W/640,0,6.3);c.fill();}};
  if(st===0){ // аврора
    c.fillStyle=lin(0,0,W,W,[hs(h0,70,12),hs(h1,75,30)]);c.fillRect(0,0,W,W);c.globalCompositeOperation='lighter';
    for(let i=0;i<5;i++)glow(W*(.15+R()*.7),W*(.15+R()*.7),W*(.15+R()*.3),'hsla('+((h0+R()*200)%360|0)+',90%,60%,A)',.55);
    c.globalCompositeOperation='source-over';c.lineWidth=2*W/640;for(let i=0;i<6;i++){c.strokeStyle='rgba(255,255,255,'+(.05+.1*R())+')';c.beginPath();c.moveTo(0,W*(.2+i*.12));c.bezierCurveTo(W*.3,W*R(),W*.6,W*R(),W,W*(.2+i*.1));c.stroke();}stars(50);
  }else if(st===1){ // планета с кольцом
    c.fillStyle=lin(0,0,0,W,[hs(h0,60,6),hs(h1,60,16)]);c.fillRect(0,0,W,W);stars(90);
    const x=W*(.4+R()*.2),y=W*(.4+R()*.2),r=W*(.2+R()*.1);glow(x,y,r*2.2,hs(h2,80,60,'A'),.3);
    const tilt=-.5+R();c.save();c.translate(x,y);c.rotate(tilt);c.lineWidth=W*.02;c.strokeStyle=hs(h2,60,75,.55);c.beginPath();c.ellipse(0,0,r*1.8,r*.5,0,Math.PI,6.283);c.stroke();c.restore();
    const g=c.createRadialGradient(x-r*.4,y-r*.4,r*.1,x,y,r);g.addColorStop(0,hs(h1,80,70));g.addColorStop(1,hs(h0,70,18));c.fillStyle=g;c.beginPath();c.arc(x,y,r,0,6.3);c.fill();
    c.save();c.translate(x,y);c.rotate(tilt);c.lineWidth=W*.02;c.strokeStyle=hs(h2,60,75,.8);c.beginPath();c.ellipse(0,0,r*1.8,r*.5,0,0,Math.PI);c.stroke();c.restore();
  }else if(st===2){ // рассвет над дюнами
    c.fillStyle=lin(0,0,0,W,[hs(h0,70,14),hs(h1,80,45),hs(h2,90,70)]);c.fillRect(0,0,W,W);stars(30);
    const sx=W*(.3+R()*.4),sy=W*.58;glow(sx,sy,W*.5,'rgba(255,230,180,A)',.6);c.fillStyle='rgba(255,240,210,.95)';c.beginPath();c.arc(sx,sy,W*.11,0,6.3);c.fill();
    for(let k=0;k<4;k++){const y0=W*(.58+k*.1),amp=W*(.03+R()*.04),ph=R()*6;c.fillStyle=hs(h0,50,10-k*1.5,1);c.beginPath();c.moveTo(0,W);for(let x=0;x<=W;x+=8)c.lineTo(x,y0+Math.sin(x/W*(3+k)+ph)*amp);c.lineTo(W,W);c.fill();}
  }else if(st===3){ // орбиты
    c.fillStyle=lin(0,0,W,W,[hs(h0,60,8),hs(h1,60,22)]);c.fillRect(0,0,W,W);stars(70);glow(W/2,W/2,W*.35,hs(h2,90,60,'A'),.5);
    c.lineWidth=2*W/640;for(let i=0;i<7;i++){c.strokeStyle='rgba(255,255,255,'+(.12+.12*R())+')';c.beginPath();c.ellipse(W/2,W/2,W*(.1+i*.07),W*(.05+i*.045),R()*3,0,6.3);c.stroke();}
    for(let i=0;i<5;i++){const a=R()*6.3,rr=W*(.12+R()*.3);c.fillStyle=hs(h2,90,75);c.beginPath();c.arc(W/2+Math.cos(a)*rr,W/2+Math.sin(a)*rr*.7,W*.015,0,6.3);c.fill();}
  }else if(st===4){ // туманность
    c.fillStyle=hs(h0,50,5);c.fillRect(0,0,W,W);c.globalCompositeOperation='lighter';
    for(let i=0;i<26;i++)glow(W*(.2+R()*.6)+Math.sin(i)*W*.1,W*(.2+R()*.6),W*(.08+R()*.2),'hsla('+((h0+R()*140)%360|0)+',85%,55%,A)',.22);
    c.globalCompositeOperation='source-over';stars(120);
  }else if(st===5){ // кольца
    c.fillStyle=lin(0,W,W,0,[hs(h0,70,10),hs(h1,70,28)]);c.fillRect(0,0,W,W);c.globalCompositeOperation='screen';
    for(let i=0;i<4;i++){const x=W*(.25+R()*.5),y=W*(.25+R()*.5),r=W*(.15+R()*.25);c.lineWidth=W*(.02+R()*.05);c.strokeStyle=hs((h0+i*50)%360,85,55,.55);c.beginPath();c.arc(x,y,r,0,6.3);c.stroke();}
    c.globalCompositeOperation='source-over';stars(40);
  }else if(st===6){ // затмение
    c.fillStyle=lin(0,0,0,W,[hs(h0,60,10),hs(h1,70,26)]);c.fillRect(0,0,W,W);stars(60);const x=W/2,y=W*(.42+R()*.1),r=W*.24;
    glow(x,y,r*2.1,hs(h2,95,62,'A'),.6);c.lineWidth=W*.012;c.strokeStyle=hs(h2,95,85,.9);c.beginPath();c.arc(x,y,r*1.02,0,6.3);c.stroke();c.fillStyle='#000';c.beginPath();c.arc(x,y,r,0,6.3);c.fill();
  }else if(st===8){ // галактика
    c.fillStyle=lin(0,0,W,W,['#05060f','#0b0a1c']);c.fillRect(0,0,W,W);stars(160);c.globalCompositeOperation='lighter';
    glow(W/2,W/2,W*.42,'rgba(120,110,255,A)',.28);glow(W/2,W/2,W*.12,'rgba(255,225,190,A)',.9);
    for(let arm=0;arm<3;arm++)for(let i=0;i<900;i++){const t=i/900,a=t*5.2+arm*2.094+R()*.35,r=W*(.04+t*.4)*(1+R()*.12),x=W/2+Math.cos(a)*r,y=W/2+Math.sin(a)*r*.55;
      const rot=-.5,xx=W/2+(x-W/2)*Math.cos(rot)-(y-W/2)*Math.sin(rot),yy=W/2+(x-W/2)*Math.sin(rot)+(y-W/2)*Math.cos(rot);
      c.fillStyle='hsla('+(215+t*90|0)+',90%,'+(78-t*28|0)+'%,'+(.5*(1-t*.6))+')';c.beginPath();c.arc(xx,yy,(.7+R()*1.5)*W/640,0,6.3);c.fill();}
    c.globalCompositeOperation='source-over';
  }else if(st===9){ // пульсар
    c.fillStyle=lin(0,0,0,W,['#04060f','#0a1530']);c.fillRect(0,0,W,W);stars(110);
    c.save();c.translate(W/2,W/2);c.rotate(-.55);c.globalCompositeOperation='lighter';
    for(const s of[-1,1]){const g=c.createLinearGradient(0,0,0,s*W*.62);g.addColorStop(0,'rgba(140,200,255,.65)');g.addColorStop(1,'rgba(140,200,255,0)');c.fillStyle=g;c.beginPath();c.moveTo(-W*.012,0);c.lineTo(W*.07*s,s*W*.62);c.lineTo(-W*.07*s,s*W*.62);c.lineTo(W*.012,0);c.closePath();c.fill();}
    c.restore();c.globalCompositeOperation='lighter';c.lineWidth=2*W/640;
    for(let i=1;i<=6;i++){c.strokeStyle='rgba(150,190,255,'+(.28-i*.035)+')';c.beginPath();c.ellipse(W/2,W/2,W*i*.075,W*i*.04,-.55,0,6.3);c.stroke();}
    glow(W/2,W/2,W*.2,'rgba(190,225,255,A)',.9);c.fillStyle='#fff';c.beginPath();c.arc(W/2,W/2,W*.022,0,6.3);c.fill();c.globalCompositeOperation='source-over';
  }else if(st===10){ // лунный горизонт и Земля
    c.fillStyle=lin(0,0,0,W,['#010208','#0a1226']);c.fillRect(0,0,W,W);stars(140);
    const ex=W*.68,ey=W*.3,er=W*.12;glow(ex,ey,er*2.4,'rgba(110,170,255,A)',.35);
    let g=c.createRadialGradient(ex-er*.4,ey-er*.4,er*.1,ex,ey,er);g.addColorStop(0,'#9fd0ff');g.addColorStop(.55,'#2f6bd1');g.addColorStop(1,'#07163a');c.fillStyle=g;c.beginPath();c.arc(ex,ey,er,0,6.3);c.fill();
    c.fillStyle='rgba(255,255,255,.35)';for(let i=0;i<5;i++){c.beginPath();c.ellipse(ex+(R()-.5)*er,ey+(R()-.5)*er*1.2,er*(.2+R()*.3),er*.07,R(),0,6.3);c.fill();}
    g=c.createLinearGradient(0,W*.62,0,W);g.addColorStop(0,'#cfd3dc');g.addColorStop(1,'#2b2e38');c.fillStyle=g;c.beginPath();c.ellipse(W*.4,W*1.55,W*1.3,W*.95,0,0,6.3);c.fill();
    for(let i=0;i<14;i++){const x=W*(.05+R()*.9),y=W*(.7+R()*.28),r=W*(.015+R()*.05);c.fillStyle='rgba(40,44,56,.35)';c.beginPath();c.ellipse(x,y,r*1.6,r*.5,0,0,6.3);c.fill();c.strokeStyle='rgba(255,255,255,.25)';c.lineWidth=W/320;c.beginPath();c.ellipse(x,y-r*.1,r*1.6,r*.5,0,Math.PI,6.3);c.stroke();}
  }else if(st===11){ // звуковое кольцо
    c.fillStyle=lin(0,0,W,W,['#150a2e','#062a3a']);c.fillRect(0,0,W,W);stars(60);c.globalCompositeOperation='lighter';glow(W/2,W/2,W*.45,'rgba(150,90,255,A)',.35);
    const N=96;for(let i=0;i<N;i++){const a=i/N*6.2832,l=W*(.05+.17*Math.abs(Math.sin(i*.37)*Math.cos(i*.11+1))+.03*R()),r0=W*.22;
      c.strokeStyle='hsla('+(180+i/N*140|0)+',95%,65%,.9)';c.lineWidth=W*.012;c.lineCap='round';c.beginPath();c.moveTo(W/2+Math.cos(a)*r0,W/2+Math.sin(a)*r0);c.lineTo(W/2+Math.cos(a)*(r0+l),W/2+Math.sin(a)*(r0+l));c.stroke();}
    c.globalCompositeOperation='source-over';c.strokeStyle='rgba(255,255,255,.35)';c.lineWidth=W/320;c.beginPath();c.arc(W/2,W/2,W*.2,0,6.3);c.stroke();
  }else{ // волны
    c.fillStyle=lin(0,0,0,W,[hs(h0,70,12),hs(h1,75,30)]);c.fillRect(0,0,W,W);
    for(let k=0;k<7;k++){const y0=W*(.2+k*.11),amp=W*(.03+R()*.05),ph=R()*6;c.fillStyle=hs((h0+k*18)%360,70,18+k*6,.75);c.beginPath();c.moveTo(0,W);for(let x=0;x<=W;x+=8)c.lineTo(x,y0+Math.sin(x/W*(2.5+k*.5)+ph)*amp);c.lineTo(W,W);c.fill();}
  }
  // виньетка и зерно
  {const v=c.createRadialGradient(W/2,W/2,W*.35,W/2,W/2,W*.78);v.addColorStop(0,'rgba(0,0,0,0)');v.addColorStop(1,'rgba(0,0,0,.38)');c.fillStyle=v;c.fillRect(0,0,W,W);
   const n=Math.round(W*W/90);for(let i=0;i<n;i++){c.fillStyle='rgba('+(R()<.5?'255,255,255':'0,0,0')+','+(.03+R()*.05)+')';c.fillRect(R()*W,R()*W,W/420+.6,W/420+.6);}}
  // мягкий блик сверху
  c.fillStyle=lin(0,0,0,W,['rgba(255,255,255,.08)','rgba(255,255,255,0)']);c.fillRect(0,0,W,W*.5);
}
// ---- ID3 ----
function mpDec(b,enc){
  try{
    if(enc===1||enc===2){let le=enc===1?true:false,o=0;if(enc===1&&b.length>=2){if(b[0]===0xFF&&b[1]===0xFE){le=true;o=2;}else if(b[0]===0xFE&&b[1]===0xFF){le=false;o=2;}}
      const s=new TextDecoder(le?'utf-16le':'utf-16be').decode(b.subarray(o)).replace(/\0+$/,'');
      const cjk=(s.match(/[\u2E80-\u9FFF\uAC00-\uD7AF\uF900-\uFAFF]/g)||[]).length;
      if(s.length>1&&cjk>s.length*.5){ // байты однобайтовой кодировки, ошибочно прочитанные как UTF-16
        const t=new TextDecoder('windows-1251').decode(b.subarray(o)).replace(/\0/g,'').trim();if(t)return t;}
      return s;}
    if(enc===3)return new TextDecoder('utf-8').decode(b).replace(/\0+$/,'');
    let hi=false;for(let i=0;i<b.length;i++)if(b[i]>127){hi=true;break;}
    return new TextDecoder(hi?'windows-1251':'latin1').decode(b).replace(/\0+$/,'');
  }catch(e){return '';}
}
function mpNul(b,o,enc){ // конец строки с нулевым терминатором
  if(enc===1||enc===2){for(let i=o;i+1<b.length;i+=2)if(b[i]===0&&b[i+1]===0)return[i,i+2];return[b.length,b.length];}
  for(let i=o;i<b.length;i++)if(b[i]===0)return[i,i+1];return[b.length,b.length];
}
function mpId3(b){
  const r={};if(b.length<10||b[0]!==73||b[1]!==68||b[2]!==51)return r;
  const v=b[3],ss=(x,o)=>(x[o]&127)<<21|(x[o+1]&127)<<14|(x[o+2]&127)<<7|(x[o+3]&127);
  const total=Math.min(ss(b,6)+10,b.length);let p=10;
  if(b[5]&64){const ex=v===4?ss(b,10):(b[10]<<24|b[11]<<16|b[12]<<8|b[13])+4;p+=ex;}
  const idl=v===2?3:4;
  while(p+idl+3<total){
    const id=String.fromCharCode.apply(null,b.subarray(p,p+idl));if(!/^[A-Z0-9]+$/.test(id))break;
    let sz,hl;
    if(v===2){sz=b[p+3]<<16|b[p+4]<<8|b[p+5];hl=6;}
    else{sz=v===4?ss(b,p+4):(b[p+4]*16777216+(b[p+5]<<16)+(b[p+6]<<8)+b[p+7]);hl=10;}
    if(sz<=0||p+hl+sz>b.length)break;
    const d=b.subarray(p+hl,p+hl+sz),enc=d[0];
    if(id==='TIT2'||id==='TT2')r.title=mpDec(d.subarray(1),enc);
    else if(id==='TPE1'||id==='TP1')r.artist=mpDec(d.subarray(1),enc);
    else if(id==='TALB'||id==='TAL')r.album=mpDec(d.subarray(1),enc);
    else if((id==='APIC'||id==='PIC')&&!r.pic){
      let o=1,mime;
      if(id==='PIC'){mime=String.fromCharCode(d[1],d[2],d[3]).toLowerCase();o=4;}
      else{const e=mpNul(d,1,0);mime=String.fromCharCode.apply(null,d.subarray(1,e[0])).toLowerCase();o=e[1];}
      o++; // тип картинки
      const e2=mpNul(d,o,enc);o=e2[1];
      const data=d.subarray(o);
      if(data.length>100){let t=mime.indexOf('png')>=0||mime==='png'?'image/png':'image/jpeg';
        if(data[0]===0x89&&data[1]===0x50)t='image/png';else if(data[0]===0xFF&&data[1]===0xD8)t='image/jpeg';
        r.pic=new Blob([data.slice()],{type:t});}
    }
    p+=hl+sz;
  }
  return r;
}
async function mpHead(src,max){
  // читаем только начало файла: этого достаточно для тегов
  if(src instanceof Blob)return new Uint8Array(await src.slice(0,max).arrayBuffer());
  const r=await fetch(src,{headers:{Range:'bytes=0-'+(max-1)}});if(!r.ok&&r.status!==206)throw 0;
  if(!r.body){const a=new Uint8Array(await r.arrayBuffer());return a.subarray(0,max);}
  const rd=r.body.getReader(),out=new Uint8Array(max);let n=0;
  while(n<max){const x=await rd.read();if(x.done)break;const k=Math.min(x.value.length,max-n);out.set(x.value.subarray(0,k),n);n+=k;}
  try{rd.cancel();}catch(e){}
  return out.subarray(0,n);
}
async function mpTags(f){
  const base=f.name.replace(/\.[^.]+$/,'');let t={title:base,artist:''};
  const m=base.match(/^(.+?)\s+[-–—]\s+(.+)$/);if(m){t.artist=m[1];t.title=m[2];}
  try{
    const h=await mpHead(f.file||f.src,10);
    if(h[0]===73&&h[1]===68&&h[2]===51){
      const sz=((h[6]&127)<<21|(h[7]&127)<<14|(h[8]&127)<<7|(h[9]&127))+10;
      const b=await mpHead(f.file||f.src,Math.min(sz,12*1024*1024));const r=mpId3(b);
      if(r.title)t.title=r.title;if(r.artist)t.artist=r.artist;if(r.album)t.album=r.album;
      if(r.pic)t.pic=URL.createObjectURL(r.pic);
    }
  }catch(e){}
  return t;
}
function mpAddFile(name,src){
  const S=mpS();if(S.files.some(f=>f.name===name&&(f.src===src||f.file===src)))return;
  const isB=src instanceof Blob,f={name,src:isB?URL.createObjectURL(src):src,file:isB?src:null,title:name.replace(/\.[^.]+$/,''),artist:'',pic:null};S.files.push(f);
  mpTags(f).then(t=>{Object.assign(f,t);musUI();});
}
async function mpScan(){
  const S=mpS();
  try{
    let list=null;
    try{const r=await fetch('music/playlist.json',{cache:'no-cache'});if(r.ok)list=await r.json();}catch(e){}
    if(!Array.isArray(list)||!list.length){
      const r=await fetch('music/',{cache:'no-cache'});const tx=await r.text();list=[];
      tx.replace(/href="([^"?#]+\.(?:mp3|m4a|aac|ogg|wav|flac))"/gi,(m,h)=>{list.push(decodeURIComponent(h.split('/').pop()));});
    }
    list.forEach(n=>{n=typeof n==='string'?n:(n&&n.f);if(n)mpAddFile(n,'music/'+encodeURIComponent(n).replace(/%2F/g,'/'));});
  }catch(e){}
  musUI();
}
// ---- проигрывание ----
function mpAudio(){
  const S=mpS();if(S.audio)return S.audio;
  const a=S.audio=new Audio();a.preload='metadata';
  a.addEventListener('ended',()=>mpNext(1));
  a.addEventListener('timeupdate',mpProg);a.addEventListener('loadedmetadata',mpProg);
  a.addEventListener('error',()=>{const e=$('mar');if(e)e.textContent='Не удалось воспроизвести файл';});
  a.addEventListener('play',()=>musUI());a.addEventListener('pause',()=>musUI());
  return a;
}
function mpFmt(t){if(!isFinite(t))return'0:00';t=Math.max(0,t|0);return(t/60|0)+':'+('0'+t%60).slice(-2);}
function mpProg(){
  const S=mpS(),a=S.audio;if(S.kind!=='file'||!a)return;
  const r=$('mpr'),c=$('mpc'),d=$('mpd');if(!r)return;
  if(!S.drag&&isFinite(a.duration)&&a.duration>0)r.value=Math.round(a.currentTime/a.duration*1000);
  r.style.setProperty('--p',(r.value/10)+'%');if(c)c.textContent=mpFmt(a.currentTime);if(d)d.textContent=mpFmt(a.duration);
}
function mpPauseFile(){const S=mpS();if(S.audio&&!S.audio.paused)S.audio.pause();}
function mpPlayGen(i){
  const S=mpS();mpPauseFile();S.kind='gen';
  if(!MUS.on){silentUnlock();MUS.idx=(i+TRACKS.length)%TRACKS.length;if(!musicStart())return;}
  else{if(MUS.paused){MUS.paused=false;MUS.ctx.resume();silentUnlock();}trackStart(i);}
  mpMeta();
}
function mpPlayFile(i){
  const S=mpS();if(!S.files.length)return;i=(i+S.files.length)%S.files.length;
  if(MUS.on||(typeof BLD!=='undefined'&&BLD.on)){if(typeof bldStop==='function')bldStop();if(MUS.on)musicStop();}
  S.kind='file';S.fi=i;const a=mpAudio(),f=S.files[i];a.src=f.src;
  if(typeof MHAP!=='undefined'&&MHAP)mpTap();if(S.tap&&S.tap.x.state==='suspended')S.tap.x.resume();
  const pr=a.play();if(pr&&pr.catch)pr.catch(()=>{});
  musUI();mpMeta();
}
function mpNext(d){
  const S=mpS();
  if(S.kind==='file'){const n=S.fi+d;if(n<0||n>=S.files.length){mpPlayGen(d>0?0:TRACKS.length-1);}else mpPlayFile(n);}
  else{const n=MUS.idx+d;if(n>=TRACKS.length&&S.files.length)mpPlayFile(0);else if(n<0&&S.files.length)mpPlayFile(S.files.length-1);else mpPlayGen(n);}
}
function mpToggle(){
  const S=mpS();
  if(S.kind==='file'){const a=S.audio;if(!a||!a.src){mpPlayFile(S.fi<0?0:S.fi);return;}a.paused?a.play():a.pause();return;}
  if(!MUS.on){mpPlayGen(MUS.idx);return;}
  if(MUS.paused){MUS.paused=false;MUS.ctx.resume();silentUnlock();}else{MUS.paused=true;MUS.ctx.suspend();if(silentEl)silentEl.pause();}
  musUI();
}
function mpIsPlaying(){const S=mpS();return S.kind==='file'?!!(S.audio&&!S.audio.paused):(MUS.on&&!MUS.paused);}
function mpMeta(){
  try{
    if(!('mediaSession' in navigator))return;const S=mpS(),m=mpNow();
    navigator.mediaSession.metadata=new MediaMetadata({title:m.title,artist:m.artist||'Aphelion',artwork:m.pic?[{src:m.pic}]:[]});
    navigator.mediaSession.setActionHandler('previoustrack',()=>mpNext(-1));navigator.mediaSession.setActionHandler('nexttrack',()=>mpNext(1));
    navigator.mediaSession.setActionHandler('play',mpToggle);navigator.mediaSession.setActionHandler('pause',mpToggle);
  }catch(e){}
}
function mpNow(){
  const S=mpS();
  if(S.kind==='file'&&S.files[S.fi]){const f=S.files[S.fi];return{title:f.title,artist:f.artist,pic:f.pic,file:true};}
  const t=TRACKS[MUS.idx]||TRACKS[0];return{title:t.n,artist:'Aphelion',pic:null,file:false,desc:t.d};
}
// ---- интерфейс ----
function mpRow(title,sub,on,pl,attr){
  return '<button class="qi'+(on?' on':'')+'" '+attr+'><span class="qm">'+(on?(pl?'❚❚':'▶'):'')+'</span><span class="mt"><b>'+mpEsc(title)+'</b><i>'+mpEsc(sub)+'</i></span></button>';
}
var MPAL=[['Тишина космоса','Ambient · без конца',['Тихая бездна','Рассвет у Солнца','Кольца Сатурна','Глубокий космос','Туманность']],
 ['Пульсары и орбиты','Биты · без конца',['Пульсар','Орбитальный дрейф','Красное смещение','Ночная сторона','Сверхновая','Горизонт событий']],
 ['Лунное фортепиано','Фортепиано · без конца',['Тихий сигнал','Лунная пыль','Последний свет','Дрейф','Зимняя орбита']]];
function mpAlbums(){
  const S=mpS(),out=[],used={};
  MPAL.forEach((a,k)=>{const it=[];a[2].forEach(n=>{const i=TRACKS.findIndex(t=>t.n===n);if(i>=0){it.push({k:'g',i});used[i]=1;}});if(it.length)out.push({id:'g'+k,title:a[0],artist:'Aphelion',sub:a[1],items:it,pic:null});});
  const rest=[];TRACKS.forEach((t,i)=>{if(!used[i])rest.push({k:'g',i});});if(rest.length)out.push({id:'g9',title:'Другое',artist:'Aphelion',sub:'без конца',items:rest,pic:null});
  const m={};
  S.files.forEach((f,i)=>{
    const key=f.album?'a:'+f.album:'s:'+i;
    const g=m[key]||(m[key]={id:'f'+Object.keys(m).length,title:f.album||f.title,artist:f.artist||'',artists:{},single:!f.album,sub:'',items:[],pic:null});
    g.items.push({k:'f',i});if(f.artist)g.artists[f.artist]=1;if(!g.pic&&f.pic)g.pic=f.pic;
  });
  Object.keys(m).forEach(k=>{const g=m[k],na=Object.keys(g.artists).length;if(na>1)g.artist='Разные исполнители';g.sub=g.single?'Сингл':g.items.length+' '+(g.items.length<5&&g.items.length>1?'трека':'треков');out.push(g);});
  return out;
}
function mpItem(it,pl){
  const S=mpS();
  if(it.k==='g'){const t=TRACKS[it.i];return mpRow(t.n,t.d||'Aphelion',S.kind==='gen'&&MUS.on&&it.i===MUS.idx,pl&&S.kind==='gen','data-g="'+it.i+'"');}
  const x=S.files[it.i];return mpRow(x.title,x.artist||'Неизвестный исполнитель',S.kind==='file'&&it.i===S.fi,pl&&S.kind==='file','data-f="'+it.i+'"');
}
function mpQueue(){
  const S=mpS(),q=S.q.trim().toLowerCase(),pl=mpIsPlaying(),AL=mpAlbums();
  const t=$('mqt'),sw=$('sndw'),sr=$('mqin');t.style.display=(S.lv&&S.lv!=='root'&&!q)?'none':'';
  let h='';
  if(S.lv&&S.lv!=='root'&&!q){
    const al=AL.find(a=>a.id===S.lv);
    if(al){
      $('mqback').style.display='';t.textContent='';sr.style.display='none';$('mqsb').style.visibility='hidden';if(sw)sw.style.display=al.id==='snd'?'':'none';
      h+='<div class="alh"><canvas class="alc" data-ct="'+mpEsc(al.title)+'"'+(al.pic?' data-pic="'+mpEsc(al.pic)+'"':'')+'></canvas><b>'+mpEsc(al.title)+'</b><span>'+mpEsc((al.artist?al.artist+' · ':'')+al.sub)+'</span>'+(al.items.length?'<button class="alp" data-play="'+al.id+'">▶ Слушать</button>':'')+'</div>';
      al.items.forEach(it=>{h+=mpItem(it,pl);});
      return h;
    }
    S.lv='root';
  }
  $('mqback').style.display='none';t.textContent='Библиотека';$('mqsb').style.visibility='';sr.style.display=(S.sopen||q)?'':'none';if(sw)sw.style.display='none';
  if(q){
    let f='';TRACKS.forEach((tr,i)=>{if((tr.n+' '+(tr.d||'')).toLowerCase().indexOf(q)>=0)f+=mpItem({k:'g',i},pl);});
    S.files.forEach((x,i)=>{if((x.title+' '+x.artist+' '+(x.album||'')).toLowerCase().indexOf(q)>=0)f+=mpItem({k:'f',i},pl);});
    return f||'<div class="mempty">Ничего не найдено</div>';
  }
  h+='<div class="mh">Альбомы</div><div class="algrid">';
  AL.forEach(a=>{h+='<button class="alt" data-al="'+a.id+'"><canvas data-ct="'+mpEsc(a.title)+'"'+(a.pic?' data-pic="'+mpEsc(a.pic)+'"':'')+'></canvas><b>'+mpEsc(a.title)+'</b><i>'+mpEsc(a.artist||a.sub)+'</i></button>';});
  h+='</div>';
  if(!S.files.length)h+='<div class="mempty">Здесь появятся mp3 из папки <b>music</b> проекта. Или добавьте файлы кнопкой ниже.</div>';
  h+='<label class="madd">+ Добавить mp3 с устройства<input id="mfile" type="file" accept="audio/mpeg,.mp3,.m4a,.aac,.wav,.flac,.ogg,audio/*" multiple hidden></label>';
  return h;
}
function mpRender(fresh){
  const l=$('mql');l.innerHTML=mpQueue();if(fresh){l.classList.add('fresh');clearTimeout(l._ft);l._ft=setTimeout(()=>l.classList.remove('fresh'),1000);}
  l.querySelectorAll('canvas[data-ct]').forEach(cv=>{
    const big=cv.classList.contains('alc'),sz=big?480:320,p=cv.dataset.pic;
    if(p){const im=new Image();im.onload=()=>mpCover(cv,cv.dataset.ct,im,sz);im.onerror=()=>mpCover(cv,cv.dataset.ct,null,sz);im.src=p;}else mpCover(cv,cv.dataset.ct,null,sz);
  });
}
var mpBgN=0;
function mpBg(){
  if(!mpIsPlaying())return;
  try{
    const cv=$('mcv'),t=document.createElement('canvas');t.width=t.height=12;const x=t.getContext('2d');x.drawImage(cv,0,0,12,12);
    const d=x.getImageData(0,0,12,12).data,A=[0,0,0,0],B=[0,0,0,0];
    for(let i=0;i<144;i++){const T=i<72?A:B,o=i*4,mx=Math.max(d[o],d[o+1],d[o+2]),mn=Math.min(d[o],d[o+1],d[o+2]),w=1+(mx-mn)/40;
      T[0]+=d[o]*w;T[1]+=d[o+1]*w;T[2]+=d[o+2]*w;T[3]+=w;}
    const f=T=>{let r=T[0]/T[3],g=T[1]/T[3],b=T[2]/T[3];const m=Math.max(r,g,b,1),k=Math.min(1.15,150/m);return[r*k*.62|0,g*k*.62|0,b*k*.62|0];};
    const a=f(A),b=f(B),n=mpBgN++%2,L=$('mbg'+n),O=$('mbg'+(1-n));
    L.style.background='linear-gradient(180deg,rgba(var(--mbc),.15),rgba(var(--mbc),.8) 92%),linear-gradient(160deg,rgb('+a+'),rgb('+b+'))';
    L.style.opacity=1;O.style.opacity=0;
  }catch(e){}
}
function musUI(){
  const el=$('musp'),S=mpS();if(!el)return;
  if(!el._i){
    el._i=1;const sw0=$('sndw');
    el.innerHTML='<div id="mbg0" class="mbg"></div><div id="mbg1" class="mbg"></div><div class="mp"><div class="mtop"><button id="mbb" class="mic" hidden style="display:none"  aria-label="Конструктор">'+
      '<svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M4 7h10M18 7h2M4 17h2M10 17h10M14 4v6M6 14v6"/></svg></button>'+
      '<button id="mqb" class="mic" aria-label="Библиотека"><svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M15 5l-7 7 7 7"/></svg></button></div>'+
      '<div class="mcw"><canvas id="mcv" width="640" height="640"></canvas></div>'+
      '<div class="mnm"><b id="mti"></b><span id="mar"></span></div>'+
      '<div class="mpg" id="mpg"><input id="mpr" type="range" min="0" max="1000" value="0"><div class="mtm"><span id="mpc">0:00</span><span id="mpd">0:00</span></div></div>'+
      '<div class="minf" id="minf">∞ Играет без конца</div>'+
      '<div class="mct"><button id="mpv" class="mc" aria-label="Назад"><svg viewBox="0 0 24 24" width="30" height="30" fill="currentColor"><path d="M6 5h2v14H6zM20 5v14L9 12z"/></svg></button>'+
      '<button id="mpp" class="mc big" aria-label="Играть"></button>'+
      '<button id="mpn" class="mc" aria-label="Вперёд"><svg viewBox="0 0 24 24" width="30" height="30" fill="currentColor"><path d="M16 5h2v14h-2zM4 5v14l11-7z"/></svg></button></div></div>'+
      '<div id="mqs" class="msheet" hidden><div class="mshd"><button class="mx mback" id="mqback" aria-label="Назад" style="display:none"><svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M15 5l-7 7 7 7"/></svg></button><div class="mttl" id="mqt">Библиотека</div><button class="mx mback" id="mqsb" aria-label="Поиск"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><circle cx="11" cy="11" r="6.5"/><path d="M16 16l5 5"/></svg></button><button class="mx mback" id="mqnp" aria-label="Сейчас играет"><svg viewBox="0 0 24 24" width="22" height="22" fill="currentColor"><path d="M5 10h2v4H5zM9 6h2v12H9zM13 9h2v6h-2zM17 4h2v16h-2z"/></svg></button></div><input id="mqin" class="msearch" type="search" placeholder="Поиск по трекам и исполнителям"><div id="mql"></div></div>'+
      '<div id="mbs" class="msheet" hidden><div class="mshd"><b>Конструктор</b><button class="mx" data-x="mbs">Готово</button></div><div id="bldw"></div></div>';
    if(sw0)$('mqs').appendChild(sw0);
  }
  const m=mpNow(),pl=mpIsPlaying();
  if(el._ct!==m.title+'|'+(m.pic||'')){
    el._ct=m.title+'|'+(m.pic||'');
    if(m.pic){const im=new Image();im.onload=()=>{mpCover($('mcv'),m.title,im);mpBg();};im.onerror=()=>{mpCover($('mcv'),m.title);mpBg();};im.src=m.pic;}else mpCover($('mcv'),m.title);
  }
  if(pl&&el._bgKey!==el._ct){el._bgKey=el._ct;mpBg();}
  if(!pl){el._bgKey=null;$('mbg0').style.opacity=0;$('mbg1').style.opacity=0;}
  $('mti').textContent=m.title;$('mar').textContent=m.artist||(m.file?'Неизвестный исполнитель':'');
  $('mpg').style.display=m.file?'':'none';$('minf').style.display=m.file?'none':'';
  $('mpp').innerHTML=pl?'<svg viewBox="0 0 24 24" width="34" height="34" fill="currentColor"><path d="M6 5h4v14H6zM14 5h4v14h-4z"/></svg>':'<svg viewBox="0 0 24 24" width="34" height="34" fill="currentColor"><path d="M7 4v16l13-8z"/></svg>';
  $('mcv').parentNode.classList.toggle('pl',pl);
  if(!$('mqs').hidden)mpRender();
  $('dmus').classList.toggle('playing',pl);
  mpProg();
}
$('musp').addEventListener('click',e=>{
  const t=e.target,S=mpS();
  if(t.closest('#mpp')){silentUnlock();mpToggle();return;}
  if(t.closest('#mpn')){silentUnlock();mpNext(1);return;}
  if(t.closest('#mpv')){silentUnlock();mpNext(-1);return;}
  if(t.closest('#mqb')){S.lv='root';S.sopen=false;S.q='';$('mqin').value='';$('mqs').hidden=false;mpRender(true);$('mqs').scrollTop=0;return;}
  if(t.closest('#mqsb')){S.sopen=!S.sopen;mpRender();if(S.sopen)setTimeout(()=>$('mqin').focus(),50);return;}
  if(t.closest('#mqback')){S.lv='root';mpRender(true);$('mqs').scrollTop=0;return;}
  if(t.closest('#mqnp')){$('mqs').hidden=true;const me=$('musp');me.classList.remove('np');void me.offsetWidth;me.classList.add('np');return;}
  const al=t.closest('[data-al]');if(al){S.lv=al.dataset.al;mpRender(true);$('mqs').scrollTop=0;return;}
  const pb=t.closest('[data-play]');if(pb){const a=mpAlbums().find(x=>x.id===pb.dataset.play);if(a&&a.items.length){const it=a.items[0];it.k==='g'?mpPlayGen(it.i):mpPlayFile(it.i);}return;}
  if(t.closest('#mbb')){$('mbs').hidden=false;if(typeof bldBuild==='function'&&!$('bldw').firstChild)bldBuild();return;}
  const x=t.closest('.mx');if(x){$(x.dataset.x).hidden=true;return;}
  const g=t.closest('[data-g]');if(g){const i=+g.dataset.g;if(S.kind==='gen'&&MUS.on&&i===MUS.idx)mpToggle();else mpPlayGen(i);return;}
  const f=t.closest('[data-f]');if(f){const i=+f.dataset.f;if(S.kind==='file'&&i===S.fi)mpToggle();else mpPlayFile(i);return;}
});
$('musp').addEventListener('input',e=>{
  const S=mpS();
  if(e.target.id==='mqin'){S.q=e.target.value;mpRender();}
  if(e.target.id==='mpr'){S.drag=true;const a=S.audio;if(a&&isFinite(a.duration))$('mpc').textContent=mpFmt(a.duration*e.target.value/1000);e.target.style.setProperty('--p',(e.target.value/10)+'%');}
});
$('musp').addEventListener('change',e=>{
  const S=mpS();
  if(e.target.id==='mpr'){const a=S.audio;if(a&&isFinite(a.duration))a.currentTime=a.duration*e.target.value/1000;S.drag=false;}
  if(e.target.id==='mfile'){[...e.target.files].forEach(f=>mpAddFile(f.name,f));e.target.value='';}
});
// конструктор и файл не играют одновременно
(function(){const o=bldStart;bldStart=function(){mpPauseFile();const S=mpS();S.kind='gen';return o.apply(this,arguments);};})();
musUI();mpScan();
$('mqs').hidden=false;mpRender(true);
$('dmus').addEventListener('click',()=>{setTimeout(()=>{if(!$('musp').hidden&&!$('mqs').hidden)mpRender(true);},0);});

// ---- вибрация в такт: для встроенных треков и для файлов ----
function mpTap(){
  const S=mpS();if(S.tap||!S.audio)return;
  try{const C=window.AudioContext||window.webkitAudioContext,x=new C(),src=x.createMediaElementSource(S.audio),an=x.createAnalyser();
    an.fftSize=1024;an.smoothingTimeConstant=0;src.connect(an);an.connect(x.destination);S.tap={x,an};}catch(e){}
}
function mpBeatTick(){
  if(typeof MHAP==='undefined'||!MHAP)return;
  const S=mpS();let an=null,now=performance.now();
  if(S.kind==='file'){if(S.audio&&!S.audio.paused&&S.tap){an=S.tap.an;if(S.tap.x.state==='suspended')S.tap.x.resume();}}
  else if(MUS.on&&!MUS.paused&&MUS.master&&MUS.ctx){
    if(now-_mbT<1500)return; // у ударных встроенных треков точные метки есть, анализатор нужен остальным
    if(!MUS._an||MUS._anc!==MUS.ctx){try{const a=MUS.ctx.createAnalyser();a.fftSize=1024;a.smoothingTimeConstant=0;MUS.master.connect(a);MUS._an=a;MUS._anc=MUS.ctx;}catch(e){return;}}
    an=MUS._an;
  }
  if(!an)return;
  const d=S.bd||(S.bd=new Uint8Array(an.frequencyBinCount));an.getByteFrequencyData(d);
  let lo=0;for(let i=1;i<=6;i++)lo+=d[i];lo/=6;
  const h=S.bh||(S.bh=[]);h.push(lo);if(h.length>40)h.shift();
  let m=0;for(let i=0;i<h.length;i++)m+=h[i];m/=h.length;
  const prev=S.bp||0;S.bp=lo;
  if(h.length>10&&lo>m*1.22+6&&lo-prev>5&&now-(S.bl||0)>190){S.bl=now;hapFire(lo>m*1.6+10?MHI+1:MHI);}
}
setInterval(mpBeatTick,25);
