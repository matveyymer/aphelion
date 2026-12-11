// ---------- Чёрная дыра: трассировка лучей в метрике Шварцшильда (rs = 1) ----------
const BH_ART_GLSL=`float h1(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float h3(vec3 p){return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453);}
float vn(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h1(i),h1(i+vec2(1,0)),f.x),mix(h1(i+vec2(0,1)),h1(i+vec2(1,1)),f.x),f.y);}
float fbm(vec2 p){float s=0.,a=.5;for(int i=0;i<5;i++){s+=a*vn(p);p=p*2.03+vec2(17.3,9.1);a*=.5;}return s;}
vec3 bb(float t){t=clamp(t,0.,3.);vec3 c=mix(vec3(1.,.22,.04),vec3(1.,.8,.52),smoothstep(0.,1.,t));return mix(c,vec3(.72,.86,1.),smoothstep(1.,2.4,t));}
vec3 stars(vec3 d){
  vec3 c=vec3(0.);
  for(int L=0;L<3;L++){
    float sc=45.+55.*float(L);vec3 q=d*sc;vec3 id=floor(q);vec3 f=fract(q)-.5;
    float h=h3(id+float(L)*7.);
    if(h>.972){vec3 off=vec3(h3(id+1.3),h3(id+2.7),h3(id+4.1))-.5;float m=length(f-off*.7);float s=(1.-smoothstep(.0,.2,m))*(.35+.9*h3(id+9.));vec3 tn=mix(vec3(1.,.72,.55),vec3(.65,.8,1.),h3(id+5.5));c+=s*tn*(1.+3.*step(.995,h));}
  }
  float band=exp(-pow(d.y*2.2+.25*sin(d.x*2.),2.)*4.);
  c+=vec3(.5,.55,.8)*band*.05*(.4+fbm(d.xz*5.+d.y*3.));
  return c;
}
`;
const BH_FS=`#version 300 es
precision highp float;
uniform vec2 uRes;uniform vec3 uE,uR,uU,uF;uniform float uT,uTan,uSp;out vec4 o;
${BH_ART_GLSL}
void main(){
  vec2 uv=(gl_FragCoord.xy-.5*uRes)/uRes.y;
  vec3 p=uE,v=normalize(uF+uTan*2.*(uv.x*uR+uv.y*uU));
  vec3 cr=cross(p,v);float h2=dot(cr,cr);
  vec3 col=vec3(0.),ring=vec3(0.);float tr=1.;bool cap=false;
  for(int i=0;i<230;i++){
    float r=length(p);
    if(r<1.){cap=true;break;}
    float dt=clamp(.105*(r-.85),.024,.7);
    vec3 a=-1.5*h2*p/(r*r*r*r*r);
    vec3 vn2=normalize(v+a*dt);vec3 pn=p+vn2*dt;
    // фотонное кольцо
    ring+=tr*vec3(1.,.86,.62)*.5*exp(-pow((r-1.5)/.12,2.))*dt*.9;
    if(p.y*pn.y<0.){
      float f=p.y/(p.y-pn.y);vec3 hp=mix(p,pn,f);float rr=length(hp.xz);
      if(rr>2.95&&rr<15.){
        float om=.7071*pow(rr,-1.5);
        float ca=cos(om*uT),sa=sin(om*uT);
        vec2 q=vec2(hp.x*ca+hp.z*sa,-hp.x*sa+hp.z*ca);
        float n=fbm(q*1.7)*.75+fbm(q*5.+3.)*.45;
        float streak=fbm(vec2(atan(q.y,q.x)*3.,rr*1.8));
        float inten=pow(3./rr,2.7)*(.25+1.05*n)*(.6+.8*streak);
        inten*=smoothstep(2.95,3.7,rr)*(1.-smoothstep(9.,15.,rr));
        float vk=sqrt(.5/rr);vec3 tv=normalize(vec3(-hp.z,0.,hp.x));
        float cth=dot(tv,-vn2);float gam=1./sqrt(1.-vk*vk);
        float g=1./(gam*(1.-vk*cth));g*=sqrt(max(.01,1.-1./rr));
        float T=pow(3./rr,.75)*1.1*g;
        col+=tr*bb(T)*inten*pow(g,3.2)*2.6;
        tr*=.42;
      }
    }
    p=pn;v=vn2;
    if(r>46.&&dot(p,v)>0.)break;
  }
  if(length(p)<6.)cap=true;
  if(!cap)col+=ring;
  if(!cap&&tr>0.&&length(p)>10.)col+=tr*stars(normalize(v))*1.1;
  o=vec4(min(col,vec3(30.)),1.);
}`;
const BH_KERR_FS=`#version 300 es
precision highp float;
uniform vec2 uRes;
uniform vec3 uE,uR,uU,uF;
uniform float uT,uTan,uA,uHorizon,uISCO;
out vec4 o;
${BH_ART_GLSL}
${BH_KERR_GEODESICS}
vec3 toKS(vec3 v){return vec3(v.x,-v.z,v.y);}
vec3 fromKS(vec3 v){return vec3(v.x,v.z,-v.y);}
vec3 kdisk(vec3 x,vec3 p,float r,float fobs){
  float omega=1./(pow(r,1.5)+uA);
  // Frequency ratio k·u_obs / k·u_disk for circular prograde emitters.
  float gtt=-1.+2./r,gtphi=-2.*uA/r;
  float gpp=r*r+uA*uA*(1.+2./r);
  float ut=inversesqrt(max(.0001,-(gtt+2.*omega*gtphi+omega*omega*gpp)));
  float lp=x.x*p.y-x.y*p.x;
  float g=1./(sqrt(1.-fobs)*ut*max(.0001,1.+omega*lp));
  float angle=atan(x.y,x.x)-omega*2.*uT;
  vec2 tex=vec2(cos(angle),sin(angle))*r;
  float n=.34+.75*fbm(tex*.9)+.27*fbm(vec2(angle*3.,r*1.4));
  float edge=smoothstep(uISCO,uISCO+.65,r)*(1.-smoothstep(21.,30.,r));
  float heat=1.38*pow(6./r,.72);
  float brightness=1.7*pow(6./r,2.45)*edge*n;
  return bb(heat*g)*brightness*pow(g,4.);
}
void main(){
  vec2 uv=(gl_FragCoord.xy-.5*uRes)/uRes.y;
  vec3 eye=2.*toKS(uE);
  vec3 dir=normalize(toKS(uF+2.*uTan*(uv.x*uR+uv.y*uU)));
  KR s=kray(eye,dir,uA);
  float fobs=kmetric(eye,uA).f,limit=max(98.,length(eye)+30.);
  vec3 color=vec3(0.);
  for(int i=0;i<200;i++){
    float r=kradius(s.x,uA);
    if(r<=uHorizon+.01)break;
    KR n=kstep(s,uA,kstepSize(r,uHorizon));
    if((s.x.z>0.)!=(n.x.z>0.)){
      float w=s.x.z/(s.x.z-n.x.z);
      vec3 hit=mix(s.x,n.x,w);
      float rr=kradius(hit,uA);
      if(rr>uISCO&&rr<30.){
        color=kdisk(hit,mix(s.p,n.p,w),rr,fobs);
        break;
      }
    }
    s=n;
    if(r>limit&&dot(s.x,s.p)>0.){
      color=1.1*stars(normalize(fromKS(s.p)));
      break;
    }
  }
  o=vec4(min(color,vec3(30.)),1.);
}`;
function simBhInit(){
  Object.assign(CAM,{yaw:.9,pitch:.2,dist:26,minD:18,maxD:70,fov:.8,auto:false});SIMV.t=0;
  ctl('<button id="sp" class="panel">Пауза</button><label class="sl">Движение диска<input id="sd" type="range" min="0.1" max="3" step="0.05" value="1"></label><button id="rs" class="panel">Заново</button>');
  $('sd').oninput=e=>{simSpeed=+e.target.value;};
}
function simBhStep(dt){if(!simPaused)SIMV.t+=dt*simSpeed*2.2;}
function simBhDraw(){
  sceneBegin();const B=camBasis();
  const wantsKerr=BH_PREF.model==='kerr';
  if(wantsKerr&&!GLX.bhKerr&&!GLX.bhKerrUnavailable){
    const candidate=mkProg(VSQ,BH_KERR_FS);
    if(gl.getProgramParameter(candidate.p,gl.LINK_STATUS))GLX.bhKerr=candidate;
    else{gl.deleteProgram(candidate.p);GLX.bhKerrUnavailable=true;}
  }
  const kerr=wantsKerr&&!!GLX.bhKerr,program=kerr?GLX.bhKerr:GLX.bh,u=program.u;
  gl.useProgram(program.p);gl.bindVertexArray(GLX.empty);
  gl.uniform2f(u.uRes,GW,GH);gl.uniform3fv(u.uE,B.e);gl.uniform3fv(u.uR,B.r);gl.uniform3fv(u.uU,B.u);gl.uniform3fv(u.uF,B.f);
  gl.uniform1f(u.uT,SIMV.t);gl.uniform1f(u.uTan,Math.tan(CAM.fov/2));
  if(kerr){
    const k=bhKerrParameters(BH_PREF.spin);
    gl.uniform1f(u.uA,k.a);gl.uniform1f(u.uHorizon,k.horizon);gl.uniform1f(u.uISCO,k.isco);
  }
  gl.drawArrays(GL_TRI,0,3);
  sceneEnd(.012,2.1);
  const en=document.documentElement.lang==='en';
  if(kerr)setCap(en
    ?'<span class="cn">Kerr metric</span><b>Rotating black hole</b>Numerical photon paths · illustrative thin disk. Model and spin are chosen in the simulation list at the top.'
    :'<span class="cn">Метрика Керра</span><b>Вращающаяся чёрная дыра</b>Численный расчёт лучей · условный тонкий диск. Модель и спин выбираются в списке симуляций вверху.');
  else if(wantsKerr)setCap(en
    ?'<span class="cn">Schwarzschild</span><b>Kerr is unavailable on this device</b>The original renderer is shown.'
    :'<span class="cn">Шварцшильд</span><b>Керр недоступен на этом устройстве</b>Показана прежняя модель.');
  else setCap(en
    ?'<span class="cn">Schwarzschild</span><b>Black hole with an accretion disk</b>Approximate light bending and an illustrative disk.'
    :'<span class="cn">Шварцшильд</span><b>Чёрная дыра с аккреционным диском</b>Приближённый изгиб лучей и художественный диск.');
}
const EPOCHS=[
 {t:'10⁻⁴³ с',n:'Эпоха Планка',d:'Всё пространство, время и энергия сжаты в точку. Физика ещё неизвестна. Температура около 10³² К.'},
 {t:'10⁻³² с',n:'Инфляция',d:'Во время инфляции масштаб пространства быстро растёт, растягивая квантовые флуктуации. Из них позже вырастут галактики.'},
 {t:'10⁻⁶ с',n:'Кварк-глюонная плазма',d:'Горячий суп из кварков и глюонов. Температура свыше триллиона градусов.'},
 {t:'3 минуты',n:'Первичный нуклеосинтез',d:'Протоны и нейтроны слипаются в ядра: 75% водорода и 25% гелия по массе, как в звёздах и сегодня.'},
 {t:'380 000 лет',n:'Реликтовое излучение',d:'Температура падает до 3000 К, электроны соединяются с ядрами в атомы, и свет впервые свободно разлетается. Эхо этого момента мы видим как реликтовое излучение.'},
 {t:'100 млн лет',n:'Первые звёзды',d:'Тёмные века заканчиваются: под действием гравитации облака водорода собираются в первые массивные звёзды.'},
 {t:'1 млрд лет',n:'Первые галактики',d:'Звёзды объединяются в протогалактики, скопления формируют космическую паутину.'},
 {t:'9 млрд лет',n:'Рождение Солнечной системы',d:'Облако газа и пыли в нашей галактике сжимается и рождает Солнце и планеты.'},
 {t:'13,8 млрд лет',n:'Сегодня',d:'Наблюдаемая Вселенная имеет радиус около 46 млрд световых лет и продолжает расширяться с ускорением.'}
];
