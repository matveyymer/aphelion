// ===== Фоновая музыка: 6 генеративных космических треков (Web Audio), запускается кнопкой =====
const MUS={ctx:null,master:null,fx:null,cur:null,idx:0,on:false,paused:false,auto:null};
const mtof=m=>440*Math.pow(2,(m-69)/12);
const mrnd=(a,b)=>a+Math.random()*(b-a), mpick=a=>a[(Math.random()*a.length)|0];
// Тон с плавной огибающей: type, частота, начало, длительность, громкость, атака (доля длительности), фильтр
function tone(T,f,t0,dur,vol,o){
  o=o||{};const c=MUS.ctx,g=c.createGain(),lp=c.createBiquadFilter();lp.type='lowpass';lp.frequency.value=o.lp||1200;lp.Q.value=.4;
  const a=Math.max(.01,dur*(o.att==null?.4:o.att));
  g.gain.setValueAtTime(0,t0);g.gain.linearRampToValueAtTime(vol,t0+a);
  if(o.exp)g.gain.exponentialRampToValueAtTime(.0001,t0+dur);else g.gain.linearRampToValueAtTime(0,t0+dur);
  for(const dt of (o.det||[-5,5])){const s=c.createOscillator();s.type=o.type||'triangle';s.frequency.value=f;s.detune.value=dt;s.connect(lp);s.start(t0);s.stop(t0+dur+.1);}
  lp.connect(g);g.connect(T.out);if(o.send)g.connect(MUS.fx);if(o.rev&&MUS.rev)g.connect(MUS.rev);
}
const every=(T,fn,a,b)=>{const run=()=>{if(T.dead)return;fn();T.tm.push(setTimeout(run,mrnd(a,b)));};fn();T.tm.push(setTimeout(run,mrnd(a,b)));};
function noiseBuf(c){const b=c.createBuffer(1,c.sampleRate*3,c.sampleRate),d=b.getChannelData(0);for(let i=0;i<d.length;i++)d[i]=Math.random()*2-1;return b;}
// Ритмичные треки: у каждого свои темп, тональность, ударные, бас, тембр и мелодия. Мелодии свои
function beat(name,cf){return{n:name,d:cf.d,vol:cf.vol||.55,run(T){
  const c=MUS.ctx;if(!MUS.nb)MUS.nb=noiseBuf(c);
  const s16=60/cf.bpm/4,ROOT=cf.root,CH=cf.ch,AR=cf.ar||[0,1,2,3,2,1,3,2];
  let step=0,next=c.currentTime+.15;
  const P=(arr,bar,s)=>{if(!arr)return null;const ch=arr[bar%arr.length][s];return ch&&ch!=='.'?ch:null;};
  const noise=(t,dur,type,f,vol,q)=>{const s=c.createBufferSource();s.buffer=MUS.nb;const fl=c.createBiquadFilter();fl.type=type;fl.frequency.value=f;if(q)fl.Q.value=q;const g=c.createGain();
    g.gain.setValueAtTime(vol,t);g.gain.exponentialRampToValueAtTime(.0001,t+dur);s.connect(fl);fl.connect(g);g.connect(T.out);s.start(t,Math.random()*2,dur+.05);};
  const kick=(t,v)=>{musBeat('k',t);const o=c.createOscillator(),g=c.createGain();o.frequency.setValueAtTime(cf.kf||140,t);o.frequency.exponentialRampToValueAtTime(42,t+.2);g.gain.setValueAtTime(.5*v,t);g.gain.exponentialRampToValueAtTime(.0001,t+.38);o.connect(g);g.connect(T.out);o.start(t);o.stop(t+.45);};
  const snare=t=>{musBeat('c',t);noise(t,.22,'bandpass',1900,.3);noise(t,.1,'highpass',5000,.1);const o=c.createOscillator(),g=c.createGain();o.type='triangle';o.frequency.setValueAtTime(220,t);o.frequency.exponentialRampToValueAtTime(140,t+.1);g.gain.setValueAtTime(.18,t);g.gain.exponentialRampToValueAtTime(.0001,t+.14);o.connect(g);g.connect(T.out);o.start(t);o.stop(t+.2);};
  const clap=t=>{musBeat('c',t);for(let i=0;i<3;i++)noise(t+i*.011,.07,'bandpass',1500,.16,1.2);noise(t+.033,.2,'bandpass',1500,.14,1.2);};
  const b808=(t,m,d)=>{const o=c.createOscillator(),g=c.createGain(),f=mtof(m);o.frequency.setValueAtTime(f*1.4,t);o.frequency.exponentialRampToValueAtTime(f,t+.07);
    g.gain.setValueAtTime(0,t);g.gain.linearRampToValueAtTime(.42,t+.012);g.gain.exponentialRampToValueAtTime(.0001,t+d);o.connect(g);g.connect(T.out);o.start(t);o.stop(t+d+.05);};
  const reese=(t,m,d)=>{const f=mtof(m);tone(T,f,t,d,.16,{type:'sawtooth',att:.02,lp:380,det:[-14,14]});tone(T,f/2,t,d,.18,{type:'sine',att:.02,lp:200,det:[0]});};
  const sub=(t,m,d)=>tone(T,mtof(m),t,d,.3,{type:'sine',att:.02,exp:1,lp:300,det:[0]});
  const pbass=(t,m,d)=>tone(T,mtof(m),t,d,.2,{type:'sawtooth',att:.006,exp:1,lp:700,det:[0]});
  const bassF={slide:b808,reese,sub,pluck:pbass}[cf.bass||'slide'];
  const voice=(t,m,v)=>{
    switch(cf.voice){
      case 'bell':tone(T,mtof(m),t,3,v,{type:'sine',att:.004,exp:1,lp:7000,send:1,det:[0]});tone(T,mtof(m)*2.76,t,1.2,v*.25,{type:'sine',att:.003,exp:1,lp:8000,send:1,det:[0]});break;
      case 'piano':tone(T,mtof(m),t,4.5,v*1.6,{type:'triangle',att:.005,exp:1,lp:2600,rev:1,send:1,det:[0]});tone(T,mtof(m)*2,t,2.2,v*.45,{type:'sine',att:.004,exp:1,lp:5000,rev:1,det:[0]});noise(t,.03,'bandpass',2500,.02);break;
      case 'harp':tone(T,mtof(m),t,1.4,v*1.4,{type:'triangle',att:.004,exp:1,lp:3500,send:1,det:[0]});break;
      case 'sq':tone(T,mtof(m),t,s16*1.6,v*.8,{type:'square',att:.01,exp:1,lp:1700,send:1,det:[-4,4]});break;
      default:tone(T,mtof(m),t,1.1,v,{type:'sawtooth',att:.004,exp:1,lp:2400,send:1,det:[-7,7]});
    }};
  const tick=()=>{
    if(T.dead)return;
    while(next<c.currentTime+.35){
      const bar=Math.floor(step/16)%4,s=step%16,t=next;
      const k=P(cf.k,bar,s);if(k)kick(t,k==='X'?1.25:1);
      const sn=P(cf.s,bar,s);if(sn)(cf.clap?clap:snare)(t);
      const h=P(cf.h,bar,s);if(h)noise(t,h==='o'?.2:.035,'highpass',7500,h==='o'?.06:(s%4===2?.06:.04));
      if(cf.roll&&s>=12&&!h&&Math.random()<cf.roll)noise(t,.03,'highpass',8000,.045);
      if(P(cf.sh,bar,s))noise(t,.05,'bandpass',6200,.07,1.5);
      const b=P(cf.b,bar,s);if(b)musBeat('b',t),bassF(t,ROOT[bar]-12+(b==='5'?7:0),s16*(cf.bd||5));
      if(cf.mel){const n=cf.mel[bar%cf.mel.length][s];if(n)voice(t,n,.06);}
      else if(cf.arp!==false&&s%(cf.arpStep||2)===0)voice(t,CH[bar][AR[(s/(cf.arpStep||2))%AR.length]%4],.05);
      if(cf.lh&&P(cf.lh,bar,s)){voice(t,CH[bar][0]-12,.05);voice(t+.01,CH[bar][2]-12,.04);}
      if(cf.stab&&P(cf.stab,bar,s))CH[bar].forEach(m2=>tone(T,mtof(m2),t,s16*2.2,.035,{type:'sawtooth',att:.005,exp:1,lp:1900,send:1,det:[-8,8]}));
      if(cf.pad&&s===0&&bar%2===0)CH[bar].forEach((m2,i)=>tone(T,mtof(m2-12),t+i*.2,s16*30,.03,{lp:900}));
      next+=s16;step++;
    }
    T.tm[0]=setTimeout(tick,50);
  };
  tick();}};}
const TRACKS=[
 {n:'Тихая бездна',run(T){
   const CH=[[50,57,60,64,65],[46,53,57,62,65],[43,50,58,62,65],[45,52,55,60,64]];let i=0;
   every(T,()=>{const t=MUS.ctx.currentTime+.05,ch=CH[i++%4];ch.forEach((m,k)=>tone(T,mtof(m),t+k*.35,13,k?.05:.1));tone(T,mtof(ch[0]-12),t,13,.12);},10000,10000);
   every(T,()=>tone(T,mtof(mpick([74,77,79,81,84,86])),MUS.ctx.currentTime+.02,5,.05,{type:'sine',att:.004,exp:1,lp:6000,send:1,det:[0]}),3000,8000);}},
 {n:'Рассвет у Солнца',run(T){
   const CH=[[50,57,61,66],[43,50,59,62],[47,54,59,64],[45,52,57,61]];let i=0;
   every(T,()=>{const t=MUS.ctx.currentTime+.05,ch=CH[i++%4];ch.forEach((m,k)=>tone(T,mtof(m),t+k*.5,12,.055,{lp:1400}));tone(T,mtof(ch[0]-12),t,12,.1);},9000,9000);
   const sc=[62,64,66,67,69,71,73,74,76,78];
   every(T,()=>tone(T,mtof(mpick(sc)),MUS.ctx.currentTime+.02,3.2,.06,{type:'sine',att:.01,exp:1,lp:5000,send:1,det:[0]}),700,2200);}},
 {n:'Кольца Сатурна',run(T){
   const c=MUS.ctx,t=c.currentTime;
   [[38,.1],[45,.07],[50,.05]].forEach(([m,v])=>tone(T,mtof(m),t,1e3,v,{att:.005,lp:500,det:[-3,3]}));
   const hi=[74,81,86,88,93,98];
   every(T,()=>{const t=MUS.ctx.currentTime,f=mtof(mpick(hi)),d=mrnd(7,11);
     const o=MUS.ctx.createOscillator(),g=MUS.ctx.createGain(),l=MUS.ctx.createOscillator(),lg=MUS.ctx.createGain();
     o.type='sine';o.frequency.value=f;l.frequency.value=mrnd(.15,.6);lg.gain.value=.012;l.connect(lg);lg.connect(g.gain);
     g.gain.setValueAtTime(0,t);g.gain.linearRampToValueAtTime(.025,t+d*.45);g.gain.linearRampToValueAtTime(0,t+d);
     o.connect(g);g.connect(T.out);g.connect(MUS.fx);o.start(t);l.start(t);o.stop(t+d+.1);l.stop(t+d+.1);},1800,3500);}},
 {n:'Глубокий космос',run(T){
   const c=MUS.ctx,t=c.currentTime;
   tone(T,55,t,1e3,.14,{att:.003,lp:300,det:[0]});tone(T,82.4,t,1e3,.06,{att:.003,lp:300,det:[0]});
   const n=c.createBufferSource();n.buffer=noiseBuf(c);n.loop=true;const bp=c.createBiquadFilter();bp.type='bandpass';bp.frequency.value=420;bp.Q.value=.8;
   const lf=c.createOscillator(),lg=c.createGain();lf.frequency.value=.05;lg.gain.value=260;lf.connect(lg);lg.connect(bp.frequency);
   const g=c.createGain();g.gain.value=.05;n.connect(bp);bp.connect(g);g.connect(T.out);n.start();lf.start();T.stop.push(()=>{try{n.stop();lf.stop();}catch(e){}});
   every(T,()=>{const t=MUS.ctx.currentTime+.05,m=mpick([33,36,38,40,43]);tone(T,mtof(m),t,14,.12,{lp:400,send:1});tone(T,mtof(m+12),t+1,12,.04,{lp:700});},9000,15000);}},
 {n:'Туманность',run(T){
   const CH=[[45,52,57,60],[41,48,53,57],[48,55,60,64],[43,50,55,59]];let i=0;
   every(T,()=>{const t=MUS.ctx.currentTime+.05,ch=CH[i++%4];ch.forEach((m,k)=>tone(T,mtof(m),t+k*.4,15,.04,{lp:900}));},12000,12000);
   const sc=[57,60,62,64,67,69,72,74,76,79];let last=5;
   every(T,()=>{last=Math.max(0,Math.min(sc.length-1,last+mpick([-2,-1,-1,0,1,1,2])));
     const t=MUS.ctx.currentTime+.02,f=mtof(sc[last]);tone(T,f,t,6,.06,{type:'sine',att:.006,exp:1,lp:4000,send:1,det:[0]});tone(T,f*2,t,3,.015,{type:'sine',att:.006,exp:1,lp:5000,det:[0]});},1800,4200);}},
 {n:'Пульсар',run(T){
   const c=MUS.ctx;
   every(T,()=>{const t=MUS.ctx.currentTime+.02,o=c.createOscillator(),g=c.createGain();o.type='sine';o.frequency.setValueAtTime(70,t);o.frequency.exponentialRampToValueAtTime(38,t+.35);
     g.gain.setValueAtTime(.16,t);g.gain.exponentialRampToValueAtTime(.0001,t+.6);o.connect(g);g.connect(T.out);o.start(t);o.stop(t+.7);},1250,1250);
   const sc=[64,67,71,74,76,79,83];
   every(T,()=>{if(Math.random()<.55)tone(T,mtof(mpick(sc)),MUS.ctx.currentTime+.02,1.6,.04,{type:'sine',att:.01,exp:1,lp:4500,send:1,det:[0]});},310,310);
   every(T,()=>{const t=MUS.ctx.currentTime+.05;[40,47,52,55,59].forEach((m,k)=>tone(T,mtof(m),t+k*.3,14,.04,{lp:800}));},12000,12000);}}
 ,beat('Орбитальный дрейф',{d:'Трэп-бит, 808 и гитарные арпеджио',bpm:140,vol:.55,voice:'pluck',bass:'slide',roll:.6,
   root:[45,41,48,43],ch:[[57,60,64,69],[53,57,60,65],[60,64,67,72],[55,59,62,67]],ar:[0,2,1,3,2,1,3,2],
   k:['x.........x.....','x......x..x.....','x.........x.....','x......x..x...x.'],s:['........x.......'],h:['x.x.x.x.x.x.x.x.'],b:['x.........x.....']})
 ,beat('Красное смещение',{d:'Неспешный бит, колокольчики и густой бас',bpm:92,vol:.6,voice:'bell',bass:'reese',bd:9,pad:true,
   root:[38,46,41,48],ch:[[50,53,57,62],[58,62,65,70],[53,57,60,65],[60,64,67,72]],
   mel:[[74,0,0,0,77,0,0,0,76,0,74,0,0,0,0,0],[0,0,74,0,0,0,70,0,72,0,0,0,74,0,0,0],[77,0,0,0,0,0,81,0,79,0,0,0,77,0,0,0],[76,0,0,74,0,0,72,0,0,0,69,0,0,0,0,0]],
   k:['x.....x...x.....','x.......x.x.....'],s:['........x.......'],h:['x.x.x.x.x.x.x.x.'],sh:['..x...x...x...x.'],b:['x.......x.......']})
 ,beat('Ночная сторона',{d:'Быстрый брейкбит и рубленый бас',bpm:172,vol:.5,voice:'sq',bass:'pluck',bd:2,arpStep:1,
   root:[40,36,43,38],ch:[[52,55,59,64],[48,52,55,60],[55,59,62,67],[50,54,57,62]],ar:[3,2,0,1,3,1,2,0,2,3,1,0,3,0,1,2],
   k:['x.........x.....','x.....x...x.....'],s:['....x.......x...'],h:['xxxxxxxxxxxxxxxx'],b:['x..x..x...x.x...','x..x....x.x..x..']})
 ,beat('Сверхновая',{d:'Танцевальный пульс: бочка в каждую долю и аккорды',bpm:124,vol:.55,voice:'pluck',bass:'sub',bd:2,clap:true,arp:false,pad:true,
   root:[43,40,47,45],ch:[[55,58,62,67],[52,55,59,64],[59,63,66,71],[57,60,64,69]],
   stab:['x..x..x...x.....','x..x..x...x..x..'],
   k:['x...x...x...x...'],s:['....x.......x...'],h:['..o...o...o...o.'],b:['..x...x...x...x.']})
 ,beat('Горизонт событий',{d:'Медленный тяжёлый 808 без бочки и редкая мелодия',bpm:70,vol:.55,voice:'harp',bass:'slide',bd:14,pad:true,
   root:[41,37,44,39],ch:[[53,56,60,65],[49,53,56,61],[56,60,63,68],[51,55,58,63]],
   mel:[[0,0,0,0,0,0,0,0,72,0,0,0,68,0,0,0],[0,0,0,0,65,0,0,0,0,0,0,0,68,0,70,0],[0,0,0,0,0,0,75,0,0,0,72,0,0,0,0,0],[70,0,0,0,0,0,68,0,0,0,65,0,0,0,0,0]],
   s:['........x.......'],h:['x...x...x...x...'],b:['x.......x.x.....','x.....x.....x...']})
 ,beat('Тихий сигнал',{d:'Грустное фортепиано в длинной реверберации',bpm:66,vol:.7,voice:'piano',arp:false,
   root:[45,41,48,40],ch:[[57,60,64,67],[53,57,60,64],[60,64,67,71],[52,56,59,64]],
   mel:[[76,0,0,0,72,0,74,0,76,0,0,0,79,0,76,0],[77,0,0,0,72,0,74,0,77,0,0,0,76,0,74,0],[76,0,0,0,72,0,67,0,72,0,0,0,74,0,76,0],[75,0,0,0,76,0,71,0,68,0,0,0,71,0,0,0]],
   lh:['x.......x.......']})
 ,beat('Лунная пыль',{d:'Медленное печальное фортепиано',bpm:60,vol:.7,voice:'piano',arp:false,
   root:[38,34,43,33],ch:[[50,53,57,62],[46,50,53,58],[55,58,62,67],[45,49,52,57]],
   mel:[[81,0,0,0,0,0,77,0,79,0,0,0,81,0,84,0],[82,0,0,0,0,0,77,0,79,0,0,0,82,0,0,0],[79,0,0,0,74,0,0,0,77,0,0,0,79,0,82,0],[81,0,0,0,76,0,73,0,69,0,0,0,0,0,0,0]],
   lh:['x.......x.......']})
 ,beat('Последний свет',{d:'Одинокая мелодия в тёмной реверберации',bpm:72,vol:.7,voice:'piano',arp:false,
   root:[47,43,50,45],ch:[[59,62,66,71],[55,59,62,67],[62,66,69,74],[57,61,64,69]],
   mel:[[78,0,0,0,0,0,74,0,76,0,0,0,78,0,81,0],[79,0,0,0,0,0,76,0,74,0,0,0,71,0,0,0],[78,0,0,76,0,0,74,0,78,0,0,0,81,0,0,0],[80,0,0,0,76,0,73,0,76,0,0,0,0,0,0,0]],
   lh:['x...............','....x.......x...']})
 ,beat('Дрейф',{d:'Редкие ноты, много тишины',bpm:58,vol:.7,voice:'piano',arp:false,
   root:[43,39,46,41],ch:[[55,58,62,67],[51,55,58,63],[58,62,65,70],[53,57,60,65]],
   mel:[[74,0,0,0,70,0,0,0,72,0,74,0,77,0,0,0],[75,0,0,0,70,0,0,0,72,0,75,0,74,0,0,0],[74,0,0,0,77,0,0,0,76,0,74,0,70,0,0,0],[72,0,0,0,69,0,0,0,72,0,0,0,0,0,0,0]],
   lh:['x.......x.......']})
 ,beat('Зимняя орбита',{d:'Высокий хрустальный рояль',bpm:76,vol:.65,voice:'piano',arp:false,
   root:[42,38,45,40],ch:[[54,57,61,66],[50,54,57,62],[57,61,64,69],[52,56,59,64]],
   mel:[[85,0,81,0,78,0,0,0,81,0,85,0,88,0,0,0],[86,0,0,0,81,0,78,0,74,0,0,0,78,0,81,0],[85,0,0,0,88,0,85,0,81,0,0,0,76,0,0,0],[83,0,80,0,76,0,0,0,80,0,83,0,0,0,0,0]],
   lh:['x.......x.......','x.....x.........']})
];
const TDESC=['Низкие аккорды и далёкие колокола','Светлые аккорды и мягкие щипки','Мерцающий дрон высоких тонов','Гул и ветер пустоты','Неспешная мелодия на пентатонике','Пульс и арпеджио'];
TRACKS.forEach((t,i)=>{t.g=i<6?'Эмбиент':i<11?'Ритм':'Фортепиано';if(i<6)t.d=TDESC[i];});
function trackStart(k){
  if(typeof bldStop==='function')bldStop();
  const c=MUS.ctx;MUS.idx=(k+TRACKS.length)%TRACKS.length;
  const old=MUS.cur;
  if(old){old.dead=true;old.tm.forEach(clearTimeout);const t=c.currentTime;old.out.gain.cancelScheduledValues(t);old.out.gain.setValueAtTime(old.out.gain.value,t);old.out.gain.linearRampToValueAtTime(0,t+3);
    setTimeout(()=>{old.stop.forEach(f=>f());try{old.out.disconnect();}catch(e){}},3300);}
  const T={out:c.createGain(),tm:[],stop:[],dead:false};T.out.gain.value=0;T.out.connect(MUS.master);
  T.out.gain.linearRampToValueAtTime(TRACKS[MUS.idx].vol||1,c.currentTime+3);
  MUS.cur=T;TRACKS[MUS.idx].run(T);
  musUI();
  clearTimeout(MUS.auto); // встроенные треки бесконечные: автопереключения нет
}
function musInitCtx(){
  const AC=window.AudioContext||window.webkitAudioContext;if(!AC)return false;
  if(!MUS.ctx){
    const c=MUS.ctx=new AC();
    MUS.master=c.createGain();MUS.master.gain.value=0;
    const comp=c.createDynamicsCompressor();
    // эхо с затуханием: даёт ощущение большого пространства
    const dl=c.createDelay(2);dl.delayTime.value=.62;const fb=c.createGain();fb.gain.value=.5;
    const lp=c.createBiquadFilter();lp.type='lowpass';lp.frequency.value=1600;
    MUS.fx=c.createGain();MUS.fx.gain.value=.7;
    MUS.fx.connect(dl);dl.connect(lp);lp.connect(fb);fb.connect(dl);lp.connect(MUS.master);
    // длинная реверберация (сгенерированный импульс): даёт «залитый» звук рояля
    const ir=c.createBuffer(2,c.sampleRate*3.4|0,c.sampleRate);for(let ch=0;ch<2;ch++){const d=ir.getChannelData(ch);for(let i=0;i<d.length;i++)d[i]=(Math.random()*2-1)*Math.pow(1-i/d.length,2.6);}
    MUS.rev=c.createConvolver();MUS.rev.buffer=ir;const rg=c.createGain();rg.gain.value=.9;MUS.rev.connect(rg);rg.connect(MUS.master);
    MUS.master.connect(comp);comp.connect(c.destination);
  }
  return true;
}
function trackHalt(){
  clearTimeout(MUS.auto);MUS.on=false;MUS.paused=false;
  if(MUS.cur&&MUS.ctx){const s=MUS.cur;s.dead=true;s.tm.forEach(clearTimeout);const t=MUS.ctx.currentTime;s.out.gain.cancelScheduledValues(t);s.out.gain.setTargetAtTime(0,t,.25);setTimeout(()=>{s.stop.forEach(f=>f());try{s.out.disconnect();}catch(e){}},1500);MUS.cur=null;}
  musUI();
}
function musicStart(){
  if(typeof bldStop==='function')bldStop();
  if(!musInitCtx())return false;
  MUS.on=true;MUS.paused=false;MUS.ctx.resume();
  MUS.master.gain.cancelScheduledValues(MUS.ctx.currentTime);MUS.master.gain.linearRampToValueAtTime(.8,MUS.ctx.currentTime+3);
  trackStart(MUS.idx);
  return true;
}
function musicStop(){
  MUS.on=false;MUS.paused=false;clearTimeout(MUS.auto);
  if(MUS.cur){MUS.cur.dead=true;MUS.cur.tm.forEach(clearTimeout);const s=MUS.cur;setTimeout(()=>s.stop.forEach(f=>f()),1800);MUS.cur=null;}
  musUI();
  if(!MUS.ctx)return;
  const t=MUS.ctx.currentTime;MUS.master.gain.cancelScheduledValues(t);MUS.master.gain.setValueAtTime(MUS.master.gain.value,t);MUS.master.gain.linearRampToValueAtTime(0,t+1.5);
  setTimeout(()=>{if(!MUS.on&&MUS.ctx)MUS.ctx.suspend();},1700);
}
// на iPhone Web Audio молчит при включённом беззвучном режиме, пока не играет обычный аудиоэлемент: запускаем бесшумный
let silentEl=null;
function silentUnlock(){
  try{if(navigator.audioSession)navigator.audioSession.type='playback';}catch(e){}
  try{
    if(!silentEl){
      const n=800,b=new Uint8Array(44+n),w=(o,s)=>{for(let i=0;i<s.length;i++)b[o+i]=s.charCodeAt(i);},u32=(o,v)=>{b[o]=v&255;b[o+1]=v>>8&255;b[o+2]=v>>16&255;b[o+3]=v>>24&255;},u16=(o,v)=>{b[o]=v&255;b[o+1]=v>>8&255;};
      w(0,'RIFF');u32(4,36+n);w(8,'WAVEfmt ');u32(16,16);u16(20,1);u16(22,1);u32(24,8000);u32(28,8000);u16(32,1);u16(34,8);w(36,'data');u32(40,n);for(let i=0;i<n;i++)b[44+i]=128;
      let s='';for(const x of b)s+=String.fromCharCode(x);
      silentEl=new Audio('data:audio/wav;base64,'+btoa(s));silentEl.loop=true;silentEl.volume=.01;
    }
    const pr=silentEl.play();if(pr&&pr.catch)pr.catch(()=>{});
  }catch(e){}
}
$('musp').addEventListener('click',e=>{
  const b=e.target.closest('button[data-t]');if(!b)return;
  const i=+b.dataset.t;
  if(!MUS.on){silentUnlock();MUS.idx=i;if(!musicStart())return;}
  else if(i===MUS.idx){ // нажатие на играющий трек: пауза / продолжить
    if(MUS.paused){MUS.paused=false;MUS.ctx.resume();silentUnlock();}
    else{MUS.paused=true;MUS.ctx.suspend();if(silentEl)silentEl.pause();}
    musUI();
  }
  else{if(MUS.paused){MUS.paused=false;MUS.ctx.resume();silentUnlock();}trackStart(i);}
});
$('dmus').onclick=()=>{tourStop();showDock(dockMode==='mus'?null:'mus');};
musUI();
document.addEventListener('visibilitychange',()=>{if(!MUS.ctx||!MUS.on||MUS.paused)return;if(!document.hidden&&MUS.ctx.state==='suspended')MUS.ctx.resume();});
