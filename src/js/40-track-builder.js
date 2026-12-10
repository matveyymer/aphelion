// ===== Конструктор трека: свайпаемые паттерны (клэпы, хэты, кики, басы, мелодии, пады) =====
const BKEYS=[['Am',45],['Cm',48],['Dm',50],['Fm',41],['Gm',43]];
const BROOT=[0,-4,3,-2];                              // i – VI – III – VII
const BCH=[[0,3,7,10],[-4,0,3,7],[3,7,10,14],[-2,2,5,10]];
const BSC=[0,3,5,7,10,12,15,17,19,22];                // минорная пентатоника + расширение
const BCATS=[
 {id:'kit',t:'Драмкит',items:[
  {n:'808',d:'Глубокая бочка, цифровой хлопок',v:{kf0:150,kf1:42,kd:.34,sf:185,sd:.18,hf:7500,hd:1,cf:1500,sv:1}},
  {n:'Акустика',d:'Живая установка',v:{kf0:120,kf1:55,kd:.22,sf:220,sd:.24,hf:6500,hd:1.5,cf:1900,sv:1.1,ac:1}},
  {n:'Лоу-фай',d:'Тёмные, пыльные удары',v:{kf0:95,kf1:50,kd:.28,sf:170,sd:.15,hf:4200,hd:1.3,cf:1100,sv:.9,lp:3800}},
  {n:'Трэп',d:'Длинная бочка, острые хэты',v:{kf0:180,kf1:34,kd:.65,sf:200,sd:.12,hf:9500,hd:.75,cf:1700,sv:1}},
  {n:'Хаус',d:'Плотный клубный',v:{kf0:140,kf1:48,kd:.3,sf:200,sd:.16,hf:8500,hd:1.1,cf:2000,sv:1}},
  {n:'Рок',d:'Тяжёлый снейр и тарелки',v:{kf0:130,kf1:60,kd:.2,sf:240,sd:.32,hf:6000,hd:1.7,cf:2200,sv:1.35,ac:1}},
  {n:'Электро',d:'Сухие короткие удары',v:{kf0:200,kf1:50,kd:.15,sf:260,sd:.1,hf:10000,hd:.7,cf:2500,sv:.9}},
  {n:'909',d:'Классика танцпола',v:{kf0:165,kf1:46,kd:.4,sf:210,sd:.2,hf:9000,hd:1.2,cf:2100,sv:1.1}}]},
 {id:'kick',t:'Кик',items:[
  {n:'Четыре на пол',d:'Бочка в каждую долю',p:['x...x...x...x...']},
  {n:'Трэп',d:'Редкая бочка и синкопа',p:['x.........x.....','x......x..x..x..']},
  {n:'Джерк',d:'Подпрыгивающий',p:['x..x......x.x...']},
  {n:'Бумбап',d:'Классика 90-х',p:['x.....x...x.....']},
  {n:'Синкопа',d:'Танцевальная',p:['x..x..x...x..x..']}]},
 {id:'snare',t:'Снейр',items:[
  {n:'Обычный',d:'На 2 и 4 долю',p:['....x.......x...']},
  {n:'Полтемпа',d:'Одна опора',p:['........x.......']},
  {n:'Призрачный',d:'С тихими ударами',p:['....x..g....x..g','....x.g.....x.g.']},
  {n:'Ролл',d:'Дробь в конце такта',p:['....x.......x.xx','....x.......xxxx']},
  {n:'Рок',d:'Тяжёлый на 2 и 4',p:['....X.......X...']}]},
 {id:'crash',t:'Краш',items:[
  {n:'Начало такта',d:'Тарелка на первую долю',p:['x...............','x...............']},
  {n:'Раз в два такта',d:'Редкий акцент',p:['x...............','................']},
  {n:'Перед переходом',d:'Удар на последней доле',p:['............x...','x...........x...']}]},
 {id:'clap',t:'Клэпы',items:[
  {n:'Обычный',d:'Хлопок на 2 и 4 долю',p:['....x.......x...']},
  {n:'Джерк',d:'Сдвинутый хлопок',p:['....x.....x.....','....x......x.x..']},
  {n:'Трэп',d:'Полтемпа, одна опора',p:['........x.......','........x.....x.']},
  {n:'Двойной',d:'Рубленый двойной удар',p:['....x.x.....x...','....x.......x.x.']},
  {n:'Шаффл',d:'С призрачными хлопками',p:['....x..g....x...','....x.....g.x..g']}]},
 {id:'hat',t:'Хай-хэты',items:[
  {n:'Ровные',d:'Восьмые',p:['x.x.x.x.x.x.x.x.']},
  {n:'Шестнадцатые',d:'С акцентами',p:['XxxxXxxxXxxxXxxx']},
  {n:'Трэп-роллы',d:'Быстрые дроби в конце',p:['x.x.x.x.x.x.xxxx','x.x.x.x.x.xxxxxx']},
  {n:'Открытый офбит',d:'Открытый хэт между ударами',p:['x.o.x.o.x.o.x.o.'.slice(0,16)]},
  {n:'Свинг',d:'Прыгающий ритм',p:['x..xx..xx..xx..x']}]},
 {id:'bass',t:'Басы',items:[
  {n:'Рис-бас',d:'Тягучий гудящий',p:['x.......x.......','x.......x.....x.'],v:'reese'},
  {n:'808',d:'Мягкий с глайдом',p:['x.....x...x.....'],v:'b808'},
  {n:'808 дисторшн',d:'Грязный и тяжёлый',p:['x..x....x.x.....','x..x....x...x.x.'],v:'dist'},
  {n:'Саб',d:'Чистый синус',p:['x.......x.x.....'],v:'sub'},
  {n:'Щипок',d:'Пилообразный, рубленый',p:['x.x...x.x.x...x.','x.x...x.x...x.x.'],v:'pluck'}]},
 {id:'mel',t:'Мелодия',items:[
  {n:'Пианино',d:'Мягкие ноты',v:'piano',p:['5...3...2...3...','5...3...7...5...','8...5...3...2...','3...2...0...2...']},
  {n:'Синт-плак',d:'Короткий щипок',v:'pluck',p:['5.3.5.7.5.3.2.3.','5.3.5.8.7.5.3.2.','8.7.5.7.8.7.5.3.','5.3.2.3.5.3.2.0.']},
  {n:'Колокольчики',d:'Звонкие и высокие',v:'bell',p:['....8.......7...','5...........3...','....9.......8...','7...5...........']},
  {n:'Арфа',d:'Бегущие арпеджио',v:'harp',p:['0.2.3.5.3.2.0.2.','2.3.5.7.5.3.2.3.','3.5.7.8.7.5.3.5.','2.3.2.0.2.3.5.3.']},
  {n:'Квадрат',d:'8-бит лид',v:'sq',p:['5.5.7.5.3.3.2.3.','5.5.8.7.5.3.2.0.','7.7.8.7.5.5.3.5.','3.5.3.2.0.0.2.3.']},
  {n:'Рояль',d:'Полный, с долгим звуком',v:'grand',p:['5...3...2...0...','5...7...8...5...','8...7...5...3...','3...5...3...2...']},
  {n:'Лоу-фай пианино',d:'Тёплое, чуть расстроенное',v:'lofi',p:['3...5...7.5.3...','5...3...2...3.2.','7...8...7.5.3...','2...3...5.3.2...']},
  {n:'Электропиано',d:'Мягкий звон, как Rhodes',v:'epiano',p:['5..3..2.0..2..3.','7..5..3.5..7..8.','3..5..7.8..7..5.','2..0..2.3..5..3.']},
  {n:'Шкатулка',d:'Хрупкие высокие ноты',v:'musicbox',p:['8.7.5.7.8.7.5.3.','5.7.8.9.8.7.5.7.','9.8.7.8.5.7.8.5.','7.5.3.5.7.5.3.2.']},
  {n:'Маримба',d:'Деревянные удары',v:'marimba',p:['5.3.5.3.2.3.5.7.','3.5.7.5.3.2.0.2.','7.5.7.8.7.5.3.5.','2.3.5.3.2.0.2.3.']},
  {n:'Вибрафон',d:'Металлические, с отзвуком',v:'vibes',p:['5...7...8...7...','3...5...7...5...','8...9...8...7...','5...3...5...2...']},
  {n:'Калимба',d:'Африканское пианино',v:'kalimba',p:['5.7.8.7.5.3.5.7.','3.5.3.2.3.5.7.5.','8.7.5.7.8.9.8.7.','2.3.5.3.2.0.2.3.']},
  {n:'Флейта',d:'Дыхание и плавные ноты',v:'flute',p:['5.......7.......','8...7...5.......','3...5...7...8...','7.......5...3...']}]},
 {id:'pad',t:'Пады',items:[
  {n:'Тёплый',d:'Мягкий аналоговый',v:'warm'},
  {n:'Стеклянный',d:'Холодный и воздушный',v:'glass'},
  {n:'Вокал «Аа»',d:'Женский хор на гласной',v:'aa'},
  {n:'Хор «Оо»',d:'Глубокий мужской хор',v:'oo'},
  {n:'Тёмный дрон',d:'Низкий с шумом',v:'dark'},
  {n:'Струнные',d:'Живой оркестровый ансамбль',v:'str'},
  {n:'Орган',d:'Церковный, плавный',v:'org'},
  {n:'Свип',d:'Открывающийся фильтр',v:'swp'},
  {n:'Мерцающий',d:'Высокие, как звёздный блеск',v:'shm'},
  {n:'Воздушный',d:'С лёгким дыханием',v:'air'}]}
];
const BLD={on:false,bpm:136,key:0,sel:{kit:-1,kick:-1,snare:-1,crash:-1,clap:-1,hat:-1,bass:-1,mel:-1,pad:-1},T:null,tm:0,step:0,next:0,grid:{},bar:0,nb:1};
// Сетка секвенсора: 32 шага (2 такта). Значения: строка-символ шаблона ('x','X','o','g') или цифра ступени для мелодии
const KP0={kf0:150,kf1:42,kd:.34,sf:185,sd:.18,hf:7500,hd:1,cf:1500,sv:1};
const KP=()=>BLD.sel.kit>=0?BCATS[0].items[BLD.sel.kit].v:KP0;
const BC=id=>BCATS.find(x=>x.id===id);
function bldLoad(cat){
  const C=BC(cat);if(!C||cat==='pad'||cat==='kit')return;const it=C.items[BLD.sel[cat]];
  const emp=()=>Array(64).fill(null);
  if(!it||!it.p){BLD.grid[cat]=emp();if(cat==='hat')BLD.grid.ohat=emp();return;}
  const g=[],og=[];if(it.p.length>BLD.nb)BLD.nb=Math.min(4,it.p.length);
  for(let b=0;b<4;b++){const p=it.p[b%it.p.length];for(let i=0;i<16;i++){const ch=p[i];
    if(cat==='hat'&&ch==='o'){g.push(null);og.push('x');}else{g.push(ch&&ch!=='.'?ch:null);og.push(null);}}}
  BLD.grid[cat]=g;if(cat==='hat')BLD.grid.ohat=og;
}
function bldInitCtx(){return typeof musInitCtx==='function'&&musInitCtx();}
const distC=(()=>{const n=1024,c=new Float32Array(n);for(let i=0;i<n;i++){const x=i*2/n-1;c[i]=Math.tanh(x*5)*.8;}return c;})();
// --- голоса ---
function bNoise(T,t,dur,type,f,vol,q){const c=MUS.ctx;if(!MUS.nb)MUS.nb=noiseBuf(c);const s=c.createBufferSource();s.buffer=MUS.nb;const fl=c.createBiquadFilter();fl.type=type;fl.frequency.value=f;if(q)fl.Q.value=q;const g=c.createGain();
  g.gain.setValueAtTime(vol,t);g.gain.exponentialRampToValueAtTime(.0001,t+dur);s.connect(fl);fl.connect(g);g.connect(T.out);s.start(t,Math.random()*2,dur+.05);}
function bKick(T,t,v){musBeat('k',t);const P=KP(),c=MUS.ctx,o=c.createOscillator(),g=c.createGain();o.frequency.setValueAtTime(P.kf0,t);o.frequency.exponentialRampToValueAtTime(P.kf1,t+.18);g.gain.setValueAtTime(.55*v,t);g.gain.exponentialRampToValueAtTime(.0001,t+P.kd);o.connect(g);g.connect(T.out);o.start(t);o.stop(t+P.kd+.06);
  if(P.ac)bNoise(T,t,.02,'bandpass',3500,.12*v,1);}
function bSnare(T,t,v){musBeat('c',t);const P=KP(),c=MUS.ctx,o=c.createOscillator(),g=c.createGain();o.type='triangle';o.frequency.setValueAtTime(P.sf*1.5,t);o.frequency.exponentialRampToValueAtTime(P.sf,t+.05);g.gain.setValueAtTime(.3*v*P.sv,t);g.gain.exponentialRampToValueAtTime(.0001,t+.13);o.connect(g);g.connect(T.out);o.start(t);o.stop(t+.18);
  bNoise(T,t,P.sd,'highpass',1800,.22*v*P.sv,.7);}
function bOHat(T,t,v){const P=KP();bNoise(T,t,.22*P.hd+.05,'highpass',P.hf,.07*v);}
function bCrash(T,t,v){bNoise(T,t,1.6,'highpass',5200,.1*v,.6);bNoise(T,t,.5,'bandpass',8200,.05*v,1.4);}
function bTom(T,t,v){const c=MUS.ctx,o=c.createOscillator(),g=c.createGain();o.frequency.setValueAtTime(190,t);o.frequency.exponentialRampToValueAtTime(95,t+.2);g.gain.setValueAtTime(.4*v,t);g.gain.exponentialRampToValueAtTime(.0001,t+.3);o.connect(g);g.connect(T.out);o.start(t);o.stop(t+.35);}
function bClap(T,t,v){musBeat('c',t);const f=KP().cf;for(let i=0;i<3;i++)bNoise(T,t+i*.011,.07,'bandpass',f,.17*v,1.2);bNoise(T,t+.033,.2,'bandpass',f,.15*v,1.2);}
function bHat(T,t,ch,s){const P=KP();bNoise(T,t,.035*P.hd,'highpass',P.hf,ch==='X'?.075:.045);}
function bBass(T,t,m,d,kind){musBeat('b',t);const c=MUS.ctx,f=mtof(m);
  if(kind==='reese'){tone(T,f,t,d,.17,{type:'sawtooth',att:.02,lp:380,det:[-14,14]});tone(T,f/2,t,d,.18,{type:'sine',att:.02,lp:200,det:[0]});return;}
  if(kind==='sub'){tone(T,f,t,d,.32,{type:'sine',att:.02,exp:1,lp:300,det:[0]});return;}
  if(kind==='pluck'){tone(T,f,t,d,.2,{type:'sawtooth',att:.006,exp:1,lp:750,det:[0]});return;}
  const o=c.createOscillator(),g=c.createGain();o.frequency.setValueAtTime(f*1.5,t);o.frequency.exponentialRampToValueAtTime(f,t+.07);
  g.gain.setValueAtTime(0,t);g.gain.linearRampToValueAtTime(kind==='dist'?.3:.42,t+.012);g.gain.exponentialRampToValueAtTime(.0001,t+Math.max(.25,d));
  if(kind==='dist'){const ws=c.createWaveShaper();ws.curve=distC;ws.oversample='2x';const lp=c.createBiquadFilter();lp.type='lowpass';lp.frequency.value=900;o.type='sawtooth';o.connect(ws);ws.connect(lp);lp.connect(g);}else o.connect(g);
  g.connect(T.out);o.start(t);o.stop(t+Math.max(.25,d)+.05);}
function bMel(T,t,m,kind,s16){const f=mtof(m);
  switch(kind){
   case 'bell':tone(T,f,t,3,.07,{type:'sine',att:.004,exp:1,lp:7000,send:1,det:[0]});tone(T,f*2.76,t,1.2,.018,{type:'sine',att:.003,exp:1,lp:8000,send:1,det:[0]});break;
   case 'piano':tone(T,f,t,4.5,.1,{type:'triangle',att:.005,exp:1,lp:2600,rev:1,send:1,det:[0]});tone(T,f*2,t,2.2,.03,{type:'sine',att:.004,exp:1,lp:5000,rev:1,det:[0]});break;
   case 'harp':tone(T,f,t,1.5,.085,{type:'triangle',att:.004,exp:1,lp:3500,send:1,det:[0]});break;
   case 'sq':tone(T,f,t,s16*1.6,.05,{type:'square',att:.01,exp:1,lp:1700,send:1,det:[-4,4]});break;
   case 'grand':tone(T,f,t,6,.1,{type:'triangle',att:.004,exp:1,lp:3400,rev:1,send:1,det:[0,3]});tone(T,f*2,t,3,.04,{type:'sine',att:.003,exp:1,lp:6000,rev:1,det:[0]});tone(T,f*3,t,1.6,.016,{type:'sine',att:.003,exp:1,lp:7000,det:[0]});tone(T,f/2,t,4,.03,{type:'sine',att:.01,exp:1,lp:900,det:[0]});bNoise(T,t,.04,'bandpass',3000,.03,1);break;
   case 'lofi':tone(T,f,t,3.4,.09,{type:'triangle',att:.006,exp:1,lp:1100,rev:1,det:[-14,9]});tone(T,f*2,t,1.2,.02,{type:'sine',att:.005,exp:1,lp:1500,det:[0]});break;
   case 'epiano':tone(T,f,t,3,.09,{type:'sine',att:.003,exp:1,lp:5000,rev:1,send:1,det:[0,2]});tone(T,f*2,t,.9,.05,{type:'sine',att:.002,exp:1,lp:7000,det:[0]});tone(T,f*7,t,.12,.015,{type:'sine',att:.002,exp:1,lp:9000,det:[0]});break;
   case 'musicbox':tone(T,f*2,t,1.8,.06,{type:'sine',att:.002,exp:1,lp:9000,send:1,rev:1,det:[0]});tone(T,f*5.07,t,.3,.012,{type:'sine',att:.002,exp:1,lp:9000,det:[0]});break;
   case 'marimba':tone(T,f,t,.7,.14,{type:'sine',att:.002,exp:1,lp:3200,rev:1,det:[0]});tone(T,f*3.97,t,.12,.05,{type:'sine',att:.002,exp:1,lp:6000,det:[0]});break;
   case 'vibes':tone(T,f,t,3.4,.075,{type:'sine',att:.004,exp:1,lp:6000,send:1,rev:1,det:[-3,3]});tone(T,f*4,t,1,.02,{type:'sine',att:.003,exp:1,lp:8000,det:[0]});break;
   case 'kalimba':tone(T,f,t,1,.11,{type:'triangle',att:.003,exp:1,lp:4200,send:1,det:[0]});tone(T,f*5.4,t,.08,.02,{type:'sine',att:.002,exp:1,lp:9000,det:[0]});break;
   case 'flute':tone(T,f,t,1.3,.075,{type:'sine',att:.18,lp:3600,rev:1,send:1,det:[0,4]});bNoise(T,t,1.1,'bandpass',f*2,.012,6);break;
   default:tone(T,f,t,1.1,.06,{type:'sawtooth',att:.004,exp:1,lp:2400,send:1,det:[-7,7]});}}
const FORM={aa:[[800,1],[1150,.5],[2900,.25]],oo:[[450,1],[800,.4],[2830,.12]]};
function bPad(T,t,notes,dur,kind){const c=MUS.ctx;
  if(kind==='aa'||kind==='oo'){ // вокальный пад: пила через формантные фильтры + вибрато
    const g=c.createGain();g.gain.setValueAtTime(0,t);g.gain.linearRampToValueAtTime(.06,t+dur*.3);g.gain.linearRampToValueAtTime(.045,t+dur*.8);g.gain.linearRampToValueAtTime(0,t+dur);
    const lf=c.createOscillator(),lg=c.createGain();lf.frequency.value=5.2;lg.gain.value=7;lf.connect(lg);lf.start(t);lf.stop(t+dur+.1);
    for(const [fr,gn] of FORM[kind]){const bp=c.createBiquadFilter();bp.type='bandpass';bp.frequency.value=fr;bp.Q.value=kind==='aa'?7:6;const fg=c.createGain();fg.gain.value=gn;bp.connect(fg);fg.connect(g);
      notes.forEach(m=>{for(const dt of [-9,9]){const o=c.createOscillator();o.type='sawtooth';o.frequency.value=mtof(m);o.detune.value=dt;lg.connect(o.detune);o.connect(bp);o.start(t);o.stop(t+dur+.1);}});}
    g.connect(T.out);if(MUS.rev)g.connect(MUS.rev);return;}
  notes.forEach((m,i)=>{
    if(kind==='str'){tone(T,mtof(m),t+i*.04,dur,.03,{type:'sawtooth',att:.45,lp:1500,det:[-13,-4,5,13],rev:1});}
    else if(kind==='org'){tone(T,mtof(m),t,dur,.035,{type:'sine',att:.12,lp:3000,det:[0],rev:1});tone(T,mtof(m)*2,t,dur,.022,{type:'sine',att:.12,lp:3500,det:[0]});tone(T,mtof(m)*3,t,dur,.01,{type:'triangle',att:.12,lp:3500,det:[0]});}
    else if(kind==='swp'){const o=c.createOscillator(),bq=c.createBiquadFilter(),g=c.createGain();o.type='sawtooth';o.frequency.value=mtof(m);o.detune.value=(i%2?7:-7);bq.type='lowpass';bq.Q.value=4;bq.frequency.setValueAtTime(260,t);bq.frequency.exponentialRampToValueAtTime(2400,t+dur*.5);bq.frequency.exponentialRampToValueAtTime(320,t+dur);
      g.gain.setValueAtTime(0,t);g.gain.linearRampToValueAtTime(.032,t+dur*.3);g.gain.linearRampToValueAtTime(0,t+dur);o.connect(bq);bq.connect(g);g.connect(T.out);if(MUS.rev)g.connect(MUS.rev);o.start(t);o.stop(t+dur+.1);}
    else if(kind==='shm'){tone(T,mtof(m+24),t+i*.12,dur,.014,{type:'sine',att:.5,lp:9000,rev:1,det:[0,6]});tone(T,mtof(m+19),t+i*.12+.3,dur,.01,{type:'sine',att:.5,lp:9000,rev:1,det:[0]});}
    else if(kind==='air'){tone(T,mtof(m+12),t,dur,.03,{type:'sine',att:.6,lp:4000,rev:1,det:[0,3]});}
    else if(kind==='glass'){tone(T,mtof(m+12),t+i*.08,dur,.03,{type:'sine',att:.5,lp:5000,rev:1,det:[0,3]});tone(T,mtof(m+24),t+i*.08,dur,.012,{type:'triangle',att:.5,lp:6000,rev:1,det:[0]});}
    else if(kind==='dark'){tone(T,mtof(m-12),t,dur,.045,{type:'sawtooth',att:.5,lp:420,det:[-6,6]});}
    else tone(T,mtof(m),t+i*.05,dur,.04,{type:'sawtooth',att:.35,lp:900,det:[-8,8],rev:1});});
  if(kind==='dark')bNoise(T,t,dur,'bandpass',500,.012,.8);
  if(kind==='air')for(const m of notes.slice(0,2))bNoise(T,t,dur*.9,'bandpass',mtof(m+12),.012,14);}
// --- планировщик ---
const bpat=(cat,bar,s)=>{const g=BLD.grid[cat];if(!g)return null;return g[(bar%4)*16+s]||null;};
function bldTick(){
  const T=BLD.T;if(!T||T.dead)return;const c=MUS.ctx,s16=60/BLD.bpm/4,K=BKEYS[BLD.key][1];
  while(BLD.next<c.currentTime+.35){
    const bar=Math.floor(BLD.step/16)%BLD.nb,s=BLD.step%16,t=BLD.next;
    const k=bpat('kick',bar,s);if(k)bKick(T,t,k==='X'?1.2:1);
    const sn=bpat('snare',bar,s);if(sn)bSnare(T,t,sn==='g'?.35:sn==='X'?1.2:1);
    const cl=bpat('clap',bar,s);if(cl)bClap(T,t,cl==='g'?.35:1);
    const h=bpat('hat',bar,s);if(h)bHat(T,t,h,s);
    if(bpat('ohat',bar,s))bOHat(T,t,1);
    if(bpat('crash',bar,s))bCrash(T,t,1);
    if(bpat('tom',bar,s))bTom(T,t,1);
    const b=bpat('bass',bar,s);
    if(b){const bi=BC('bass').items[BLD.sel.bass>=0?BLD.sel.bass:1];let n=1;while(n<8&&s+n<16&&!bpat('bass',bar,s+n))n++;bBass(T,t,K+BROOT[bar]-12,n*s16*.95,bi.v);}
    const mch=bpat('mel',bar,s),mi=BC('mel').items[BLD.sel.mel>=0?BLD.sel.mel:0];
    if(mch){const dg=parseInt(mch,10);if(!isNaN(dg))bMel(T,t,K+24+BSC[Math.min(9,dg)],mi.v,s16);}
    const pi=BLD.sel.pad>=0?BC('pad').items[BLD.sel.pad]:null;
    if(pi&&s===0)bPad(T,t,BCH[bar].map(o=>K+12+o),s16*16*1.05,pi.v);
    const st=BLD.step%(BLD.nb*16),dl=Math.max(0,(t-c.currentTime)*1000);setTimeout(()=>bldDots(st),dl);
    BLD.next+=s16;BLD.step++;
  }
  BLD.tm=setTimeout(bldTick,50);
}
function bldStart(){
  if(!bldInitCtx())return;
  if(typeof silentUnlock==='function')silentUnlock();
  if(MUS.on&&typeof trackHalt==='function')trackHalt();
  const c=MUS.ctx;c.resume();
  MUS.master.gain.cancelScheduledValues(c.currentTime);MUS.master.gain.setValueAtTime(MUS.master.gain.value,c.currentTime);MUS.master.gain.linearRampToValueAtTime(.8,c.currentTime+.4);
  const T={out:c.createGain(),tm:[],stop:[],dead:false};T.out.gain.value=.9;T.out.connect(MUS.master);BLD.T=T;
  BLD.on=true;BLD.step=0;BLD.next=c.currentTime+.12;bldTick();bldUI();
}
function bldStop(){
  if(!BLD.on)return;BLD.on=false;clearTimeout(BLD.tm);const T=BLD.T;BLD.T=null;
  if(T){T.dead=true;const t=MUS.ctx.currentTime;T.out.gain.setTargetAtTime(0,t,.25);setTimeout(()=>{try{T.out.disconnect();}catch(e){}},1500);}
  bldUI();
}
function bldDots(s){
  const w=$('rack');if(!w)return;w.querySelectorAll('.cur').forEach(e=>e.classList.remove('cur'));
  if(BLD.on&&((s/16)|0)===BLD.bar)w.querySelectorAll('[data-s="'+(s%16)+'"]').forEach(e=>e.classList.add('cur'));
}
// --- интерфейс: стойка каналов (секвенсор) ---
const RROWS=[['kick','Кик'],['snare','Снейр'],['clap','Клэп'],['hat','Хэт'],['ohat','Откр. хэт'],['crash','Краш'],['tom','Том'],['bass','808 бас']];
function rackCells(cat,deg){
  const g=BLD.grid[cat]||[];let h='';
  for(let i=0;i<16;i++){const v=g[BLD.bar*16+i];
    const on=deg==null?!!v:(v!=null&&parseInt(v,10)===deg);
    h+='<b data-r="'+cat+'" data-s="'+i+'"'+(deg==null?'':' data-d="'+deg+'"')+' class="'+(on?'on':'')+(v==='o'&&deg==null?' op':'')+(v==='g'&&deg==null?' gh':'')+'"></b>';}
  return h;
}
function rackBar(){let h='';for(let i=0;i<BLD.nb;i++)h+='<button data-bar="'+i+'" class="'+(BLD.bar===i?'on':'')+'">Такт '+(i+1)+'</button>';
  if(BLD.nb<4)h+='<button data-add="1" class="padd" aria-label="Добавить такт">+</button>';return h;}
function bldRack(){
  let h='<div id="rack"><div class="rhd"><b>Секвенсор</b><span class="rbar">'+rackBar()+'</span><button id="rclr">Очистить</button></div>';
  for(const [id,t] of RROWS)h+='<div class="rr" data-r="'+id+'"><span class="rl">'+t+'</span><div class="rc">'+rackCells(id)+'</div></div>';
  h+='<p class="rhint">Нажимайте на ячейки и ведите пальцем или мышью, чтобы рисовать ударные. Кнопка «+» добавляет такт (до четырёх). Ниже листайте басы, мелодии и пады.</p></div>';
  return h;
}
function rackRefresh(){const w=$('rack');if(!w)return;
  for(const [id] of RROWS){const c=w.querySelector('.rr[data-r="'+id+'"] .rc');if(c)c.innerHTML=rackCells(id);}
  {const rb=w.querySelector('.rbar');if(rb)rb.innerHTML=rackBar();}
}
function rackPrev(cat,d){ // короткое прослушивание поставленной ноты
  try{if(!bldInitCtx())return;const c=MUS.ctx;c.resume();
    if(!BLD.PT||BLD.PT.ctx!==c){const o=c.createGain();o.gain.value=.9;o.connect(MUS.master);BLD.PT={out:o,ctx:c};}
    if(!BLD.on&&MUS.master.gain.value<.5){MUS.master.gain.cancelScheduledValues(c.currentTime);MUS.master.gain.setValueAtTime(.8,c.currentTime);}
    const T=BLD.PT,t=c.currentTime+.01,K=BKEYS[BLD.key][1],s16=60/BLD.bpm/4;
    if(cat==='kick')bKick(T,t,1);else if(cat==='snare')bSnare(T,t,1);else if(cat==='clap')bClap(T,t,1);else if(cat==='hat')bHat(T,t,'x',0);
    else if(cat==='ohat')bOHat(T,t,1);else if(cat==='crash')bCrash(T,t,1);else if(cat==='tom')bTom(T,t,1);
    else if(cat==='bass')bBass(T,t,K-12,s16*3,BC('bass').items[BLD.sel.bass>=0?BLD.sel.bass:1].v);
  }catch(e){}
}
(function(){
  let paint=null; // {cat,mode,last}
  const setCell=(cat,s,d,mode)=>{
    const g=BLD.grid[cat]||(BLD.grid[cat]=Array(64).fill(null)),i=BLD.bar*16+s,cur=g[i];
    if(mode==='del'){if(cur==null)return false;g[i]=null;return true;}
    if(cur!=null&&mode==='add')return false;g[i]=cat==='hat'?'x':'x';return true;
  };
  const hit=(x,y)=>{const e=document.elementFromPoint(x,y);return e&&e.closest&&e.closest('#rack b[data-s]');};
  document.addEventListener('pointerdown',e=>{
    const b=e.target.closest&&e.target.closest('#rack b[data-s]');if(!b)return;
    const cat=b.dataset.r,s=+b.dataset.s,d=b.dataset.d!=null?+b.dataset.d:null,g=BLD.grid[cat]||[],cur=g[BLD.bar*16+s];
    let mode;
    mode=cur!=null?'del':'add';
    paint={cat,mode,d,last:cat+s+d};setCell(cat,s,d,mode);rackRefresh();
    if(mode!=='del')rackPrev(cat,d);
    if(typeof haptic==='function')haptic(8);
    if(!BLD.on&&mode!=='del'&&false)bldStart();
    e.preventDefault();
  });
  document.addEventListener('pointermove',e=>{
    if(!paint)return;const b=hit(e.clientX,e.clientY);if(!b||b.dataset.r!==paint.cat)return;
    const s=+b.dataset.s,d=b.dataset.d!=null?+b.dataset.d:null,key=paint.cat+s+d;if(key===paint.last)return;paint.last=key;
    if(setCell(paint.cat,s,d,paint.mode)){rackRefresh();if(paint.mode==='add')rackPrev(paint.cat,d);}
  });
  const end=()=>{paint=null;};document.addEventListener('pointerup',end);document.addEventListener('pointercancel',end);
})();
// --- интерфейс ---
let BLDEL=null;
function bldCard(c,it,i){
  let g='';const pat=it.p?it.p[0]:null;
  if(pat&&c.id==='mel'){for(let s=0;s<16;s++){const ch=pat[s];g+='<u'+(ch&&ch!=='.'?' class="h" style="height:'+(24+parseInt(ch,10)*8)+'%"':'')+'></u>';}}
  else if(pat){for(let s=0;s<16;s++)g+='<u'+(pat[s]&&pat[s]!=='.'?' class="h"':'')+'></u>';}
  else g='<u class="h w"></u><u class="h w"></u><u class="h w"></u><u class="h w"></u>';
  return '<button class="bc'+(BLD.sel[c.id]===i?' on':'')+'" data-c="'+c.id+'" data-i="'+i+'"><div class="bt"><b>'+it.n+'</b><span>'+it.d+'</span></div><div class="bg'+(c.id==='mel'?' m':'')+'">'+g+'</div></button>';
}
function bldBuild(){
  const w=$('bldw');if(!w)return;
  let h='<div class="bq">Конструктор трека</div><div class="bctl"><button id="bplay" class="bp"></button><label>Темп <input id="bbpm" type="range" min="70" max="170" value="'+BLD.bpm+'"><b id="bbpmv">'+BLD.bpm+'</b></label><button id="brnd" class="bs">Случайно</button></div>';
  h+='<div class="bkeys" id="bkeys">'+BKEYS.map((k,i)=>'<button class="bk'+(BLD.key===i?' on':'')+'" data-k="'+i+'">'+k[0]+'</button>').join('')+'</div>'+bldRack();
  h+='<div class="bq" style="font-size:16px;padding-top:14px">Бас, мелодия и пады <span style="font-weight:400;opacity:.6;font-size:13px">листайте пальцем или мышью</span></div>';
for(const c of BCATS)if(c.id==='bass'||c.id==='mel'||c.id==='pad')h+='<div class="bh">'+c.t+'<span class="dts" data-c="'+c.id+'">'+c.items.map((_,i)=>'<i'+(BLD.sel[c.id]===i?' class="on"':'')+'></i>').join('')+'</span></div><div class="brow" data-c="'+c.id+'">'+c.items.map((it,i)=>bldCard(c,it,i)).join('')+'</div>';
  w.innerHTML=h;bldUI();
  w.querySelectorAll('.brow').forEach(r=>{
    const id=r.dataset.c,step=()=>{const a=r.children[0],b=r.children[1];return b?b.offsetLeft-a.offsetLeft:r.clientWidth;};
    const place=()=>{if(r.clientWidth>0&&BLD.sel[id]>0){r.style.scrollBehavior='auto';r.scrollLeft=BLD.sel[id]*step();return true;}return r.clientWidth>0;};
    if(!place()&&window.ResizeObserver){const ro=new ResizeObserver(()=>{if(r.clientWidth>0){place();ro.disconnect();}});ro.observe(r);}
    { // свайп мышью: перетаскивание ряда карточек; после отпускания — доводка к ближайшей
      let dx0=null,sl0=0,moved=false;
      r.addEventListener('pointerdown',e=>{if(e.pointerType!=='mouse'||e.button!==0)return;dx0=e.clientX;sl0=r.scrollLeft;moved=false;});
      window.addEventListener('pointermove',e=>{if(dx0==null)return;const dx=e.clientX-dx0;if(!moved&&Math.abs(dx)>5){moved=true;r.style.scrollSnapType='none';r.style.scrollBehavior='auto';r.style.cursor='grabbing';}
        if(moved)r.scrollLeft=sl0-dx;});
      window.addEventListener('pointerup',()=>{if(dx0==null)return;dx0=null;if(!moved)return;
        const st=step(),i=Math.max(0,Math.min(r.children.length-1,Math.round(r.scrollLeft/st)));
        r.style.scrollSnapType='';r.style.cursor='';r.style.scrollBehavior='smooth';r.scrollLeft=i*st;
        setTimeout(()=>{r.style.scrollBehavior='';},500);});
      r.addEventListener('click',e=>{if(moved){e.stopPropagation();e.preventDefault();moved=false;}},true);
      r.addEventListener('dragstart',e=>e.preventDefault());
    }
    let tm=0;
    r.addEventListener('scroll',()=>{clearTimeout(tm);tm=setTimeout(()=>{
      const st=step();if(!st)return;const i=Math.max(0,Math.min(BCATS.find(x=>x.id===id).items.length-1,Math.round(r.scrollLeft/st)));
      bldDots2(id,i);
      if(BLD.sel[id]===i)return;
      BLD.sel[id]=i;bldLoad(id);rackRefresh();if(id==='kit')rackPrev('kick');
      w.querySelectorAll('.bc[data-c="'+id+'"]').forEach(x=>x.classList.toggle('on',+x.dataset.i===i));
      if(!BLD.on&&id!=='pad'&&id!=='kit')bldStart();
      if(typeof haptic==='function')haptic(16);
    },90);},{passive:true});
  });
}
function bldDots2(id,i){document.querySelectorAll('.dts[data-c="'+id+'"] i').forEach((d,k)=>d.classList.toggle('on',k===i));}
function bldUI(){const b=$('bplay');if(b){b.textContent=BLD.on?'❚❚ Стоп':'▶ Играть';b.classList.toggle('on',BLD.on);}}
document.addEventListener('click',e=>{
  const w=e.target.closest('#bldw');if(!w)return;
  const card=e.target.closest('.bc'),k=e.target.closest('.bk');
  if(card){const c=card.dataset.c,i=+card.dataset.i;BLD.sel[c]=BLD.sel[c]===i?-1:i;if(BLD.sel[c]>=0){bldLoad(c);rackRefresh();if(c==='kit')rackPrev('kick');}
    w.querySelectorAll('.bc[data-c="'+c+'"]').forEach(x=>x.classList.toggle('on',BLD.sel[c]===+x.dataset.i));bldDots2(c,BLD.sel[c]);
    if(!BLD.on&&c!=='pad'&&c!=='kit'&&BLD.sel[c]>=0)bldStart();return;}
  const rb=e.target.closest('#rack .rbar button');if(rb){if(rb.dataset.add){BLD.nb=Math.min(4,BLD.nb+1);BLD.bar=BLD.nb-1;}else BLD.bar=+rb.dataset.bar;rackRefresh();return;}
  if(e.target.closest('#rclr')){for(const [id] of RROWS)BLD.grid[id]=Array(64).fill(null);BLD.nb=1;BLD.bar=0;rackRefresh();return;}
  if(k){BLD.key=+k.dataset.k;w.querySelectorAll('.bk').forEach(x=>x.classList.toggle('on',+x.dataset.k===BLD.key));return;}
  if(e.target.closest('#bplay')){BLD.on?bldStop():bldStart();return;}
  if(e.target.closest('#brnd')){for(const c of BCATS)BLD.sel[c.id]=(Math.random()<.12&&c.id!=='kick'&&c.id!=='kit')?-1:(Math.random()*c.items.length)|0;BLD.key=(Math.random()*BKEYS.length)|0;BLD.bpm=80+((Math.random()*80)|0);for(const c of BCATS)bldLoad(c.id);bldBuild();if(!BLD.on)bldStart();return;}
});
document.addEventListener('input',e=>{if(e.target.id==='bbpm'){BLD.bpm=+e.target.value;$('bbpmv').textContent=BLD.bpm;}});
for(const c of BCATS)bldLoad(c.id);
bldBuild();
