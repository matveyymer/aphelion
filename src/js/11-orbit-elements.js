// Положение в эклиптической системе J2000 по элементам орбиты: a, e, наклон I, долгота восходящего узла N, аргумент перигелия w (радианы), эксцентрическая аномалия E
function orbXYZ(a,e,I,N,w,E){
  const x=a*(Math.cos(E)-e), y=a*Math.sqrt(1-e*e)*Math.sin(E);
  const cw=Math.cos(w),sw=Math.sin(w),cN=Math.cos(N),sN=Math.sin(N),ci=Math.cos(I),si=Math.sin(I);
  return [x*(cw*cN-sw*sN*ci)-y*(sw*cN+cw*sN*ci), x*(cw*sN+sw*cN*ci)-y*(sw*sN-cw*cN*ci), (x*sw+y*cw)*si];
}
// Элементы планет: JPL «Keplerian Elements for Approximate Positions of the Major Planets» (Standish), 1800–2050.
// I — наклон, N — долгота узла, Lr/wr/nr — вековые скорости средней долготы, долготы перигелия и узла (градусы за столетие)
const ELEM={
 mercury:{I:7.00497902,N:48.33076593,Lr:149472.67411175,wr:.16047689,nr:-.12534081},
 venus:{I:3.39467605,N:76.67984255,Lr:58517.81538729,wr:.00268329,nr:-.27769418},
 earth:{I:-.00001531,N:0,Lr:35999.37244981,wr:.32327364,nr:0},
 mars:{I:1.84969142,N:49.55953891,Lr:19140.30268499,wr:.44441088,nr:-.29257343},
 jupiter:{I:1.30439695,N:100.47390909,Lr:3034.74612775,wr:.21252668,nr:.20469106},
 saturn:{I:2.48599187,N:113.66242448,Lr:1222.49362201,wr:-.41897216,nr:-.28867794},
 uranus:{I:.77263783,N:74.01692503,Lr:428.48202785,wr:.40805281,nr:.04240589},
 neptune:{I:1.77004347,N:131.78422574,Lr:218.45945325,wr:-.32241464,nr:-.00508664},
 pluto:{a:39.48211675,e:.24882730,L:238.92903833,I:17.14001206,N:110.30393684,Lr:145.20780515,wr:-.04062942,nr:-.01183482}
};
BODIES.forEach(b=>{if(ELEM[b.id]){Object.assign(b,ELEM[b.id]);b.incDeg=ELEM[b.id].I;}});
function place(b,d){
  if(b.fixed){b.pos=[0,0];b.z=0;return;}
  const T=d/36525, vp=b.w+b.wr*T, N=b.N+b.nr*T, L=b.L+b.Lr*T;
  const M=((((L-vp)*D2R)%(2*Math.PI))+2*Math.PI)%(2*Math.PI);
  const p=orbXYZ(b.a,b.e,b.I*D2R,N*D2R,(vp-N)*D2R,kepler(M,b.e));
  b.pos=[p[0],p[1]];b.z=p[2];
}
function orbitPts(b,d,n=360){
  const T=d/36525, vp=b.w+b.wr*T, N=b.N+b.nr*T,out=[];
  for(let i=0;i<=n;i++)out.push(orbXYZ(b.a,b.e,b.I*D2R,N*D2R,(vp-N)*D2R,i/n*2*Math.PI));
  return out;
}
BODIES.forEach(b=>{b.z=0;if(!b.fixed)b.orbit=orbitPts(b,dayNow());});

// Диапазоны облака Оорта и отметки дальнего космоса (в а.е.)
const OORT_IN = 2000, OORT_OUT = 100000;
const MARKS = [
 {n:'Солнце',au:0.0047},{n:'Меркурий',au:0.387},{n:'Земля',au:1},{n:'Юпитер',au:5.2},{n:'Нептун',au:30},
 {n:'Гелиопауза',au:120},{n:'Вояджер-1',au:173},{n:'Облако Оорта',au:OORT_IN,big:1},{n:'Внешний край',au:OORT_OUT,big:1},{n:'α Центавра',au:276300,big:1}
];
