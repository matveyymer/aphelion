// ===== Шейдер поверхности (WebGL2). Текстуры считаются на видеокарте, поэтому не размываются при любом приближении =====
const VS=`#version 300 es
in vec2 aP;uniform vec2 uC;uniform float uR;uniform vec2 uRes;uniform vec4 uAtm;uniform vec3 uEl;out vec2 vUV;
void main(){float e=uR*uEl.x*(1.0+uAtm.a)+2.0;vUV=aP*e/uR;vec2 px=uC+vec2(aP.x,-aP.y)*e;
 gl_Position=vec4(px.x/uRes.x*2.0-1.0,1.0-px.y/uRes.y*2.0,0.0,1.0);}`;
const FS=`#version 300 es
precision highp float;precision highp int;
in vec2 vUV;out vec4 oC;
uniform int uK,uSp,uOct;uniform vec3 uC1,uC2,uC3,uL,uAxis,uEl;uniform vec4 uP,uGlow,uAtm;
uniform float uSpin,uTime,uR,uTs,uZon;uniform vec3 uSeed;uniform int uZm;uniform sampler2D uMap;uniform sampler2D uTx,uTx2,uTx3;uniform int uTm;
float h31(vec3 p){p=fract(p*0.3183099+.1);p*=17.0;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float vn(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);
 return mix(mix(mix(h31(i),h31(i+vec3(1,0,0)),f.x),mix(h31(i+vec3(0,1,0)),h31(i+vec3(1,1,0)),f.x),f.y),
            mix(mix(h31(i+vec3(0,0,1)),h31(i+vec3(1,0,1)),f.x),mix(h31(i+vec3(0,1,1)),h31(i+vec3(1,1,1)),f.x),f.y),f.z);}
float fbm(vec3 p){float a=.5,s=0.,n=0.;for(int i=0;i<10;i++){if(i>=uOct)break;s+=a*vn(p);n+=a;a*=.5;p=p*2.03+vec3(1.7,9.2,3.1);}return s/n;}
vec3 txs(sampler2D s,vec2 uv){ // выборка без шва по долготе
 vec2 b=vec2(fract(uv.x+.5)-.5,uv.y);vec2 a=uv;
 vec2 dxa=dFdx(a),dya=dFdy(a),dxb=dFdx(b),dyb=dFdy(b);
 // при увеличении вместо «лесенки» билинейной выборки — плавная кривая между текселями (без ромбов и пикселей)
 vec2 sz=vec2(textureSize(s,0));float tpp=max(length(dxa*sz),length(dya*sz));float sm=clamp(1.-tpp,0.,1.);
 vec2 fa=a*sz-.5,fb=b*sz-.5;vec2 ia=floor(fa),ib=floor(fb);
 vec2 ra=fa-ia,rb=fb-ib;ra=mix(ra,ra*ra*ra*(ra*(ra*6.-15.)+10.),sm);rb=mix(rb,rb*rb*rb*(rb*(rb*6.-15.)+10.),sm);
 a=(ia+.5+ra)/sz;b=(ib+.5+rb)/sz;
 bool useB=(abs(dxb.x)+abs(dyb.x))<(abs(dxa.x)+abs(dya.x));
 return textureGrad(s,a,useB?dxb:dxa,useB?dyb:dya).rgb;}
float smoothFall(float lo,float hi,float x){return 1.-smoothstep(lo,hi,x);}
vec3 txp(sampler2D s,vec2 uv,float lat){vec3 t=txs(s,uv);float pw=smoothstep(.9,.995,abs(lat));if(pw>0.)t=mix(t,textureLod(s,vec2(.37,uv.y),6.).rgb,pw);return t;}
// ячейки Вороного: x — расстояние до ближайшей точки, y — случайное число ячейки, z — второе число
vec3 vor(vec3 p){vec3 i=floor(p),f=fract(p);float d1=9.,id=0.,id2=0.;
 for(int z=-1;z<=1;z++)for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){vec3 g=vec3(float(x),float(y),float(z));
  vec3 c=i+g;vec3 o=vec3(h31(c),h31(c+17.1),h31(c+41.7));vec3 r=g+o-f;float d=dot(r,r);
  if(d<d1){d1=d;id=h31(c+7.7);id2=h31(c+3.3);}}
 return vec3(sqrt(d1),id,id2);}
float craters(vec3 p,float s,float amt){
 // каждый кратер считается от своей ячейки независимо (края не обрезаются границами); радиус до .45 ячейки, поэтому хватает 8 ближайших ячеек
 vec3 q=p*s,i=floor(q),f=fract(q);float h=0.;vec3 sg=vec3(f.x<.5?-1.:1.,f.y<.5?-1.:1.,f.z<.5?-1.:1.);
 for(int z=0;z<2;z++)for(int y=0;y<2;y++)for(int x=0;x<2;x++){vec3 g=vec3(float(x),float(y),float(z))*sg;
  vec3 c=i+g;
  if(h31(c+3.3)<.3)continue;
  vec3 o=vec3(h31(c),h31(c+17.1),h31(c+41.7));
  vec3 r=g+o-f;float rr=.1+.22*h31(c+7.7);float t=length(r)/rr;
  if(t>1.45)continue;
  float bowl=smoothFall(.2,1.,t)*(1.-.35*smoothstep(.0,.4,.4-t));float rim=exp(-pow((t-1.03)*4.5,2.));
  h+=-bowl*.9*amt+rim*.4*amt;}
 return h;}
mat3 rotA(vec3 a,float ang){float c=cos(ang),s=sin(ang);float t=1.-c;
 return mat3(t*a.x*a.x+c,t*a.x*a.y+s*a.z,t*a.x*a.z-s*a.y, t*a.x*a.y-s*a.z,t*a.y*a.y+c,t*a.y*a.z+s*a.x, t*a.x*a.z+s*a.y,t*a.y*a.z-s*a.x,t*a.z*a.z+c);}
float surfaceDetail(vec3 p,float footprint){
 float detail=0.,scale=16.,amplitude=.5;
 for(int i=0;i<6;i++){
  if(i>=uOct)break;
  float visible=smoothFall(.15,.62,scale*footprint);
  if(visible<=0.)break;
  detail+=amplitude*visible*(vn(p*scale+float(i)*9.7)-.5);
  scale*=2.;amplitude*=.58;
 }
 return detail;
}
float rockH(vec3 p,float footprint,float detail){
 float continental=fbm(p*2.2);
 float strata=1.-abs(2.*vn(p*7.+continental*2.)-1.);
 float h=continental*.75+strata*.13+detail*.19;
 if(uP.x>0.&&uP.y>0.){
  h+=craters(p,uP.x*3.2,uP.y);
  float medium=smoothFall(.03,.20,footprint*uP.x*8.);
  float fine=smoothFall(.03,.20,footprint*uP.x*20.);
  if(medium>0.)h+=craters(p+4.,uP.x*8.,uP.y*.7)*.6*medium;
  if(fine>0.)h+=craters(p+9.,uP.x*20.,uP.y*.5)*.35*fine;
 }
 return h;
}
void main(){
 vec2 uv=vUV;
 if(uEl.x>1.001||uEl.z>0.){float ce=cos(uEl.y),se=sin(uEl.y);vec2 p=vec2(ce*vUV.x+se*vUV.y,-se*vUV.x+ce*vUV.y);
  if(uEl.z>0.)p.x/=uEl.z;else p=vec2(p.x/uEl.x,p.y*uEl.x);
  uv=vec2(ce*p.x-se*p.y,se*p.x+ce*p.y);}
 float r=length(uv);float edge=clamp((1.-r)*uR,0.,1.);
 if(r>1.&&uAtm.a>0.){
  float h=(r-1.)/uAtm.a;if(h>1.){oC=vec4(0.);return;}
  vec2 d=uv/r;vec3 Ln=normalize(uL);float sun=smoothstep(-.45,.85,dot(d,normalize(Ln.xy+vec2(1e-4)))*clamp(length(Ln.xy)*1.7,0.,1.));
  float I=pow(1.-h,1.7)*exp(-h*.9)*(.3+.7*sun)*1.6;
  oC=vec4(uAtm.rgb*I,I*.45*min(1.,max(uAtm.r,max(uAtm.g,uAtm.b))));return;}
 if(edge<=0.){oC=vec4(0.);return;}
 float z=sqrt(max(1.-r*r,0.));vec3 n=vec3(uv,z);
 vec3 p=rotA(uAxis,-uSpin)*n;
 float footprint=max(length(dFdx(p)),length(dFdy(p)));
 float detail=uTm==0?surfaceDetail(p+uSeed,footprint):0.;
 float lat=dot(p,uAxis);
 vec3 e1=normalize(cross(uAxis,vec3(0.,0.,1.)+vec3(.001)));vec3 e2=cross(uAxis,e1);
 float lon=atan(dot(p,e2),dot(p,e1));
 vec3 col=vec3(.5);vec3 nn=n;float spec=0.;float emit=0.;float rim=0.;float night=0.;vec3 nlc=vec3(0.);
 if(uK==0){ // звезда: поверхность не видна, только гладкий диск с потемнением к краю, у центра почти белый (как в телескопе)
  float mu=z;col=mix(uC1,uC2,pow(mu,.6));col=mix(col,vec3(1.),pow(mu,2.5)*.6);col*=1.-.65*(1.-mu);col*=1.2*(1.+detail*.19*mu);emit=1.;
 }else if(uTm==2){ // каменные тела с настоящей картой: рельеф берётся из яркости карты
  vec2 uv=vec2(fract(lon/6.2831853+.5),.5-asin(clamp(lat,-1.,1.))/3.1415927);vec3 tc=txp(uTx,uv,lat);
  // у полюсов равнопромежуточная карта сжимается в точку и даёт лучевые полосы: к полюсу переходим к усреднённому цвету широты с мелким шумом
  float pw=0.;
  if(pw>0.){vec3 av=textureLod(uTx,vec2(.37,uv.y),7.).rgb;tc=mix(tc,av*(.88+.24*vn(p*60.)),pw);}
  col=tc*1.12;float h=dot(tc,vec3(.33));
  float mg=6.2832/float(textureSize(uTx,0).x)*uR; // при увеличении производные карты ступенчатые (блоки 2×2) — рельеф ослабляем, мелочь добавляет шум
  nn=normalize(n-vec3(dFdx(h),dFdy(h),0.)*uR*.011*clamp(1.5/mg,.04,1.)*(1.-pw));rim=.6;
 }else if(uK==2&&uTm==3){ // газовые планеты с настоящей картой: процедурный шум не считается
  rim=1.;
 }else if(uK==2){ // газовые планеты и Венера
  // зональный ветер: пояса и зоны сдвигаются по долготе с разной скоростью, поэтому облака медленно растягиваются
  vec3 pz=p;
  if(uZm==1)pz=rotA(uAxis,-.45*sin(uTs*uZon*.02)*cos(lat*uP.x*3.14159))*p;
  else if(uZm==2)pz=rotA(uAxis,-mod(uZon*uTs,6.2831853))*p;
  vec3 q=vec3(dot(pz,e1),lat,dot(pz,e2));q.x+=uSeed.x;q.z+=uSeed.z;
  float tb=fbm(vec3(q.x*1.6,q.y*7.,q.z*1.6)+3.);
  float wp=fbm(vec3(q.x*2.5,q.y*3.,q.z*2.5)+11.);
  float band=sin(lat*uP.x*3.14159+tb*uP.y*3.2+(wp-.5)*uP.y*1.6+fbm(q*vec3(1.2,8.,1.2))*1.1);
  float t=smoothstep(.0,1.,band*.5+.5);col=mix(uC1,uC2,t);
  float f2=fbm(vec3(q.x*2.5,q.y*7.,q.z*2.5)+8.);col=mix(col,uC3,smoothstep(.4,.7,f2)*uP.w);
  col*=.96+.09*fbm(vec3(q.x*4.,q.y*16.,q.z*4.))+.18*detail;
  col=mix(col,uC3,smoothstep(.55,.7,fbm(vec3(q.x*5.+tb*2.,q.y*18.,q.z*5.)))*.12*uP.w);
  vec3 ov=vor(vec3(q.x*7.,q.y*14.,q.z*7.));col=mix(col,vec3(.95,.92,.86),smoothFall(.05,.22,ov.x)*step(.9,ov.y)*.55*step(.5,uP.w));
  if(uP.z>.5&&uP.z<1.5){ // Большое красное пятно
   vec2 q=vec2(atan(sin(lon-1.0),cos(lon-1.0))/.55,(lat+.36)/.13);float d=length(q);
   float s=smoothFall(.35,1.,d);vec3 rc=vec3(.74,.3,.16)*(.85+.3*fbm(p*30.));col=mix(col,rc,s);
   col=mix(col,vec3(.95,.9,.82),smoothFall(1.0,1.35,d)*smoothstep(.85,1.0,d)*.35);}
  if(uP.z>1.5){ // Большое тёмное пятно
   vec2 q=vec2(atan(sin(lon+.6),cos(lon+.6))/.5,(lat-.28)/.16);float d=length(q);
   col=mix(col,vec3(.02,.05,.28),smoothFall(.3,1.,d)*.9);col=mix(col,vec3(.9,.95,1.),smoothstep(.5,.9,fbm(p*vec3(6.,25.,6.)))*smoothFall(1.,1.4,d)*smoothstep(.7,1.,d)*.5);}
  rim=1.;
 }else if(uK==3){ // Земля
  float hgt=fbm(p*2.1+vec3(3.));
  float mk=texture(uMap,vec2(fract(lon/6.2831853+.5),.5-asin(clamp(lat,-1.,1.))/3.1415927)).r;
  float land=.535+(mk-.5)*.55+(hgt-.5)*.09;float cont=smoothstep(.0,.02,land-.535);
  float lt=abs(lat);
  vec3 ocean=mix(vec3(.01,.05,.22),vec3(.03,.24,.5),smoothstep(.35,.535,land));
  float dz=fbm(p*5.+2.);
  vec3 green=mix(vec3(.08,.28,.07),vec3(.2,.36,.1),fbm(p*9.));
  vec3 lc=mix(green,vec3(.5,.4,.24),smoothstep(.5,.72,dz));
  lc=mix(lc,vec3(.78,.65,.4),smoothstep(.55,.7,fbm(p*3.+7.))*smoothFall(.15,.55,lt)*smoothstep(.0,.35,lt));
  lc=mix(lc,vec3(.5,.45,.4),smoothstep(.6,.78,hgt+(mk-.5)*.2));
  lc=mix(lc,vec3(.95,.97,1.),smoothstep(.78,.9,lt+fbm(p*6.)*.1));
  col=mix(ocean,lc,cont);
  nn=normalize(n-vec3(dFdx(land),dFdy(land),0.)*uR*.012*cont);
  col=mix(col,vec3(.95,.98,1.),smoothstep(.86,.93,lt+fbm(p*7.)*.06)*(1.-cont)*.95);
  float ca=uTime*.004;vec3 cp=rotA(uAxis,-ca)*p;
  float cl=smoothstep(.5,.78,fbm(cp*3.4+vec3(5.))+.15*fbm(cp*12.));
  col=mix(col,vec3(1.),cl*.9);
  if(uTm==1){ // настоящие карты: поверхность NASA и облака
   vec2 uv=vec2(fract(lon/6.2831853+.5),.5-asin(clamp(lat,-1.,1.))/3.1415927);
   nn=n; // рельеф от процедурной маски суши не нужен: берём настоящую карту (иначе на побережьях видны ступенчатые тёмные линии)
   vec3 tc=txp(uTx,uv,lat);col=pow(tc,vec3(1.04))*1.08;
   float oc=smoothstep(.0,.12,tc.b-tc.r-.04);cont=1.-oc;
   vec2 cuv=vec2(fract(atan(dot(cp,e2),dot(cp,e1))/6.2831853+.5),.5-asin(clamp(dot(cp,uAxis),-1.,1.))/3.1415927);
   cl=smoothstep(.12,.8,txs(uTx2,cuv).r)*.92;
   col=mix(tc*1.08,vec3(.97,.98,1.),cl);
   {vec3 nc=txs(uTx3,uv);nlc=nc*smoothstep(.1,.34,max(nc.r,nc.g))*(1.-cl*.85);}
  }
  spec=(1.-cont)*(1.-cl)*.9;night=smoothstep(.5,.9,fbm(p*22.))*cont*(1.-cl)*.8;
 }else if(uK==4){ // Ио
  float f=fbm(p*3.);col=mix(uC1,uC2,f);col=mix(col,uC3,smoothstep(.55,.8,fbm(p*7.+4.))*.7);
  vec3 v=vor(p*6.);float sp=smoothFall(.04,.09,v.x)*step(.78,v.y);col=mix(col,vec3(.03,.02,.02),sp);
  float ring=smoothstep(.0,.18,v.x)*smoothFall(.18,.3,v.x)*step(.72,v.z);col=mix(col,vec3(.85,.28,.1),ring*.8);
  col=mix(col,vec3(1.,.98,.9),smoothstep(.7,.9,fbm(p*12.))*.35);col*=1.+.28*detail;
 }else if(uK==5){ // Титан
  float t=fbm(vec3(p.x*2.,lat*5.,p.z*2.));col=mix(uC1,uC2,t);col*=.92+.1*fbm(p*10.)+.13*detail;rim=1.;
 }else{ // каменные и ледяные тела
  p+=uSeed;
  float h=rockH(p,footprint,detail);
  float base=clamp(h*.75+.28+(fbm(p*5.+11.)-.5)*.35,0.,1.);
  col=mix(uC1,uC2,base)*(1.+detail*.48);
  if(uSp==7){ // лунные моря на реальных местах (селенографические долгота и широта)
   float cl=sqrt(max(1.-lat*lat,0.));float mar=0.;
   #define MARE(lo,la,rd,el) {float la_=radians(la),lo_=radians(lo);float dd=acos(clamp(lat*sin(la_)+cl*cos(la_)*cos(lon-lo_),-1.,1.))/radians(rd);mar=max(mar,smoothFall(.45,1.,dd*el+(fbm(p*5.+5.)-.5)*.6+(vn(p*18.)-.5)*.18));}
   MARE(-16.,35.,13.,1.) MARE(18.,28.,9.,1.) MARE(31.,8.,10.,1.) MARE(59.,17.,6.,1.) MARE(51.,-4.,8.,1.)
   MARE(34.,-15.,5.,1.) MARE(-17.,-21.,10.,1.) MARE(-39.,-24.,5.,1.) MARE(-58.,15.,18.,1.) MARE(3.,13.,5.,1.) MARE(0.,57.,5.,1.) MARE(-22.,-8.,4.,1.)
   col=mix(col*1.1,uC1*.6*(.8+.4*fbm(p*9.)),mar*.78);
   float ty=acos(clamp(lat*sin(radians(-43.))+cl*cos(radians(-43.))*cos(lon+.19),-1.,1.));
   col=mix(col,vec3(.95),smoothFall(.0,.05,ty)*.85+smoothFall(.05,.55,ty)*.18*vn(p*30.));
  }
  if(uSp==1){ // Марс: тёмные области, Фарсида, Долины Маринер, Эллада
   float cl=sqrt(max(1.-lat*lat,0.));float dk=0.;
   #define MDK(lo,la,rd) {float la_=radians(la),lo_=radians(lo);float dd=acos(clamp(lat*sin(la_)+cl*cos(la_)*cos(lon-lo_),-1.,1.))/radians(rd);dk=max(dk,smoothFall(.5,1.,dd+(fbm(p*5.+2.)-.5)*.4));}
   MDK(69.,9.,10.) MDK(-30.,50.,14.) MDK(-150.,-35.,13.) MDK(145.,-30.,12.) MDK(0.,-3.,8.) MDK(-175.,-28.,10.) MDK(25.,-35.,10.)
   col=mix(col,uC1*.5,dk*.8);
   float vm=smoothFall(.0,.07,abs(lat+.23))*smoothFall(.85,1.,abs(lon+1.0)/.55);col=mix(col,uC1*.3,vm*.9);
   float hl=acos(clamp(lat*sin(radians(-42.))+cl*cos(radians(-42.))*cos(lon-1.22),-1.,1.))/radians(16.);col=mix(col,vec3(.9,.72,.58),smoothFall(.5,1.,hl)*.75);
   col=mix(col,uC2*1.1,smoothFall(.0,.6,length(vec2((lon+1.9)*.9,lat-.25))/.4)*.5);
  }
  if(uSp==1){float cap=smoothstep(.86,.93,abs(lat)+fbm(p*6.)*.04);col=mix(col,vec3(.95,.95,.97),cap);col=mix(col,uC1*.6,smoothFall(.4,.5,fbm(p*2.2+3.))*.5);}
  if(uSp==2){float s=sin(lon);col=mix(uC1,uC2,smoothstep(-.35,.35,s)*.95+base*.06);}
  if(uSp==3){float hh=length(vec2(atan(sin(lon-.45),cos(lon-.45))/.6,(lat+.05)/.42));col=mix(col,vec3(.96,.9,.82),smoothFall(.5,1.,hh)*.9);col=mix(col,vec3(.18,.1,.08),smoothFall(.15,.5,length(vec2(atan(sin(lon-2.9),cos(lon-2.9))/.4,(lat-.05)/.3)))*.7);}
  if(uSp==4){col=mix(col,vec3(.55,.22,.12),smoothstep(.78,.97,lat+fbm(p*7.)*.06)*.9);}
  if(uSp==5||uSp==8){float cr=abs(vn(p*5.+vn(p*2.5)*3.)-.5)*2.;col=mix(col,vec3(.5,.28,.18),smoothFall(.0,.1,cr)*.85);}
  if(uSp==6){vec3 v=vor(p*18.);col=mix(col,vec3(.97),smoothFall(.0,.07,v.x)*step(.93,v.y)*.9);}
  if(uSp==9){col*=.8+.35*fbm(p*3.);}
  float hx=dFdx(h),hy=dFdy(h);
  nn=normalize(n-clamp(vec3(hx,hy,0.)*uR*.022,vec3(-.29),vec3(.29)));
  rim=.6;
 }
 vec3 L=normalize(uL);
 if(uTm==3){vec2 uv=vec2(fract(lon/6.2831853+.5),.5-asin(clamp(lat,-1.,1.))/3.1415927);col=txp(uTx,uv,lat)*(uTm==2?1.12:1.);}
 if(uTm==4){vec2 uv=vec2(fract(lon/6.2831853+.5),.5-asin(clamp(lat,-1.,1.))/3.1415927);float mu0=z;col=mix(col,txp(uTx,uv,lat)*1.05,.78);col=mix(col,vec3(1.,.93,.75)*max(col.r,.85),pow(mu0,3.)*.25);col*=1.-.5*(1.-mu0);}
 if(uTm>0){ // мелкая деталь при сильном приближении: карта растянута, поэтому добавляем мягкий шум масштаба 5–40 пикселей
  float tw=float(textureSize(uTx,0).x);float mag=6.2832/tw*uR;
  if(mag>1.){float k=smoothstep(1.,4.,mag),dn=0.,L=log2(uR/44.),fl=floor(L),fr=L-fl,f=exp2(fl);
   // октавы неподвижны относительно тела; при приближении тонкая плавно проявляется, грубая гаснет — картинка не «играет» от жеста
   for(int i=0;i<5;i++){float w=(i==0)?1.-fr:(i==4?fr:1.);dn+=w*pow(.55,float(i))*(vn(p*f*exp2(float(i)))-.5);}
   col*=1.+k*dn*(uK==3?.2:uTm==3?.2:.32);}
 }
 float dif=clamp(dot(nn,L)*.8+.3,0.,1.);dif=smoothstep(0.,.9,dif);
 float ndl=dot(n,L);
 float term=smoothstep(-.55,.4,ndl);
 vec3 lit=col*(dif*term+.09);
 if(uK==3){
  vec3 V=vec3(0.,0.,1.);vec3 R=reflect(-L,n);lit+=vec3(1.,.95,.85)*pow(max(dot(R,V),0.),48.)*spec*term*.7;
  lit+=vec3(1.,.8,.4)*night*smoothFall(-.2,.12,ndl)*.7*(uTm==1?0.:1.);
  lit+=nlc*smoothFall(-.25,.1,ndl)*2.4;
 }
 if(emit>.5)lit=col*1.15;
 float lim=pow(1.-z,2.6);
 if(uGlow.a>0.&&emit<.5)lit+=uGlow.rgb*uGlow.a*lim*(term*.9+.12)*(uK==3?1.4:1.);
 else if(uAtm.a>0.&&emit<.5)lit+=uAtm.rgb*lim*(term*.8+.1)*.7;
 oC=vec4(lit*edge,edge);
}`;
let GLP=null,GLU={},GLB=null,GLGEN=0;
