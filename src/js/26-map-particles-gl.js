// ===== Частицы карты на видеокарте: облако Оорта, пояса астероидов и Койпера =====
// Положения передаются в мировых координатах (а.е.), проекция и наклон камеры считаются в вершинном шейдере.
const PTS={ok:false,fail:false};
function ptsRng(s){return()=>{s|=0;s=s+0x6D2B79F5|0;let t=Math.imul(s^s>>>15,1|s);t=t+Math.imul(t^t>>>7,61|t)^t;return((t^t>>>14)>>>0)/4294967296;};}
function ptsInit(){
  if(PTS.ok||PTS.fail||!GL||GL.isContextLost())return PTS.ok;
  try{
    const sh=(t,s)=>{const o=GL.createShader(t);GL.shaderSource(o,s);GL.compileShader(o);if(!GL.getShaderParameter(o,GL.COMPILE_STATUS))throw new Error(GL.getShaderInfoLog(o));return o;};
    const p=GL.createProgram();
    GL.attachShader(p,sh(GL.VERTEX_SHADER,`#version 300 es
in vec3 aP;in vec3 aV;in vec2 aS;uniform vec2 uCam,uRes;uniform float uPpa,uTC,uTS,uDpr,uAl,uSz;out vec3 vC;out float vA;out float vH;
void main(){float sy=aP.y*uTC+aP.z*uTS;vec2 px=vec2((aP.x-uCam.x)*uPpa+uRes.x*.5,uRes.y*.5-(sy-uCam.y)*uPpa);
 gl_Position=vec4(px.x/uRes.x*2.-1.,1.-px.y/uRes.y*2.,0.,1.);gl_PointSize=max(1.,aS.x*uSz*uDpr);vC=aV;vA=aS.y*uAl;vH=aS.x;}`));
    GL.attachShader(p,sh(GL.FRAGMENT_SHADER,`#version 300 es
precision mediump float;in vec3 vC;in float vA;in float vH;out vec4 o;
void main(){vec2 d=gl_PointCoord*2.-1.;float r2=dot(d,d);if(r2>1.)discard;
 float core=exp(-r2*6.),halo=exp(-r2*1.7)*(vH>12.?1.:.22);float g=core+halo*(vH>12.?1.:.55);
 float a=vA*g;o=vec4(vC*a,a);}`));
    GL.linkProgram(p);if(!GL.getProgramParameter(p,GL.LINK_STATUS))throw new Error(GL.getProgramInfoLog(p));
    PTS.p=p;PTS.u={};for(const n of ['uCam','uRes','uPpa','uTC','uTS','uDpr','uAl','uSz'])PTS.u[n]=GL.getUniformLocation(p,n);
    PTS.loc={P:GL.getAttribLocation(p,'aP'),V:GL.getAttribLocation(p,'aV'),S:GL.getAttribLocation(p,'aS')};
    // ---- облако Оорта: внутреннее (диск Хиллса) + внешнее (шар) + дымка + редкие яркие ядра комет ----
    const R=ptsRng(20260229),P=[],A=[];
    const pal=[[.62,.78,1],[.85,.92,1],[.7,.95,.95],[.78,.7,1],[1,.86,.78],[.55,.7,1]];
    const add=(x,y,z,c,s,a)=>{P.push(x,y,z);A.push(c[0],c[1],c[2],s,a);};
    const sg=()=>{let u=0;for(let i=0;i<4;i++)u+=R();return(u-2)*1.2;};
    // Физическая модель: число комет на единицу объёма n(r) ∝ r^-3,5 снаружи (динамика Оорта), облако Хиллса — уплощённое (≈ ±17°), плотность ∝ r^-3.
    // Размер точки одинаков у всех тел (ядра комет по 1–2 км не светятся сами): видна только плотность, без «дымки» и ярких ядер.
    const powR=(r1,r2,k)=>{const u=R(),e=3-k;return Math.abs(e)<1e-6?r1*Math.pow(r2/r1,u):Math.pow(r1**e+u*(r2**e-r1**e),1/e);}; // n∝r^-k в сферическом слое: CDF ∝ r^(3-k)
    for(let i=0;i<7000;i++){
      const r=powR(OORT_IN,20000,3),cz=sg()*.16,th=R()*6.2832,k=Math.sqrt(Math.max(0,1-cz*cz)),c=pal[(R()*3)|0];
      add(r*k*Math.cos(th),r*k*Math.sin(th),r*cz,c,1.5+R()*.9,.22+.3*R());
    }
    for(let i=0;i<15000;i++){
      const r=powR(20000,OORT_OUT,3.5),cz=R()*2-1,k=Math.sqrt(1-cz*cz),th=R()*6.2832,c=pal[(R()*3)|0];
      add(r*k*Math.cos(th),r*k*Math.sin(th),r*cz,c,1.4+R()*.8,.2+.3*R());
    }
    const mk=(pos,att)=>{const b1=GL.createBuffer();GL.bindBuffer(GL.ARRAY_BUFFER,b1);GL.bufferData(GL.ARRAY_BUFFER,pos,GL.STATIC_DRAW);const b2=GL.createBuffer();GL.bindBuffer(GL.ARRAY_BUFFER,b2);GL.bufferData(GL.ARRAY_BUFFER,att,GL.STATIC_DRAW);return[b1,b2];};
    PTS.oort={n:P.length/3,b:mk(new Float32Array(P),new Float32Array(A))};
    PTS.oort.vao=ptsVao(PTS.oort.b);
    // ---- пояса: положения обновляются каждый кадр ----
    const nb=asteroids.length+kuiper.length,BA=[];
    for(let i=0;i<nb;i++){const ast=i<asteroids.length,r=R();
      if(ast)BA.push(.66+.2*r,.62+.15*r,.56+.1*r,1.5+R()*1.7,.45+.5*R());else BA.push(.6+.1*r,.68+.12*r,.85+.15*r,1.5+R()*1.5,.4+.5*R());}
    const bp=GL.createBuffer();GL.bindBuffer(GL.ARRAY_BUFFER,bp);GL.bufferData(GL.ARRAY_BUFFER,nb*12,GL.DYNAMIC_DRAW);
    const ba=GL.createBuffer();GL.bindBuffer(GL.ARRAY_BUFFER,ba);GL.bufferData(GL.ARRAY_BUFFER,new Float32Array(BA),GL.STATIC_DRAW);
    PTS.belt={n:nb,na:asteroids.length,pos:new Float32Array(nb*3),b:[bp,ba]};PTS.belt.vao=ptsVao(PTS.belt.b);
    GL.bindVertexArray(null);GL.bindBuffer(GL.ARRAY_BUFFER,null);
    // ---- плоский слой: фоновые звёзды (точки) и следы объектов (полосы) в экранных пикселях ----
    const q=GL.createProgram();
    GL.attachShader(q,sh(GL.VERTEX_SHADER,`#version 300 es
in vec2 aP;in vec4 aC;in float aS;uniform vec2 uRes,uMul;uniform float uDpr;out vec4 vC;out float vS;
void main(){vec2 px=aP*uMul;gl_Position=vec4(px.x/uRes.x*2.-1.,1.-px.y/uRes.y*2.,0.,1.);gl_PointSize=max(1.,aS*uDpr);vC=aC;vS=aS;}`));
    GL.attachShader(q,sh(GL.FRAGMENT_SHADER,`#version 300 es
precision mediump float;in vec4 vC;in float vS;uniform float uPt;out vec4 o;
void main(){float g=1.;if(uPt>.5){vec2 d=gl_PointCoord*2.-1.;float r2=dot(d,d);if(r2>1.)discard;g=exp(-r2*9.)+.18*exp(-r2*2.);if(vS>3.){float sp=exp(-abs(d.x)*16.)*exp(-abs(d.y)*2.4)+exp(-abs(d.y)*16.)*exp(-abs(d.x)*2.4);g+=.55*sp;}}float a=vC.a*g;o=vec4(vC.rgb*a,a);}`));
    GL.linkProgram(q);if(!GL.getProgramParameter(q,GL.LINK_STATUS))throw new Error(GL.getProgramInfoLog(q));
    PTS.q=q;PTS.qu={};for(const n of ['uRes','uMul','uDpr','uPt'])PTS.qu[n]=GL.getUniformLocation(q,n);
    const ql={P:GL.getAttribLocation(q,'aP'),C:GL.getAttribLocation(q,'aC'),S:GL.getAttribLocation(q,'aS')};
    const flatVao=(buf)=>{const v=GL.createVertexArray();GL.bindVertexArray(v);GL.bindBuffer(GL.ARRAY_BUFFER,buf);
      GL.enableVertexAttribArray(ql.P);GL.vertexAttribPointer(ql.P,2,GL.FLOAT,false,28,0);
      GL.enableVertexAttribArray(ql.C);GL.vertexAttribPointer(ql.C,4,GL.FLOAT,false,28,8);
      GL.enableVertexAttribArray(ql.S);GL.vertexAttribPointer(ql.S,1,GL.FLOAT,false,28,24);GL.bindVertexArray(null);return v;};
    // звёзды: координаты 0..1, умножаются на размер окна
    const SD=new Float32Array(stars.length*7),SC=[[.72,.82,1],[1,1,1],[1,.96,.86],[1,.82,.66],[.8,.88,1]];stars.forEach((s,i)=>{const c=SC[(i*7+3)%5],big=s.s>1.5;SD.set([s.x,s.y,c[0],c[1],c[2],big?Math.min(1,s.a+.3):s.a*.9,big?6.5:Math.max(1.4,s.s*1.5)],i*7);});
    const sb=GL.createBuffer();GL.bindBuffer(GL.ARRAY_BUFFER,sb);GL.bufferData(GL.ARRAY_BUFFER,SD,GL.STATIC_DRAW);
    PTS.st={n:stars.length,vao:flatVao(sb)};
    // следы: до 40000 вершин за кадр, каждый кадр заполняются заново
    const tb=GL.createBuffer();GL.bindBuffer(GL.ARRAY_BUFFER,tb);GL.bufferData(GL.ARRAY_BUFFER,40000*28,GL.DYNAMIC_DRAW);
    PTS.tr={buf:tb,vao:flatVao(tb),data:new Float32Array(40000*7),n:0};
    const lb=GL.createBuffer();GL.bindBuffer(GL.ARRAY_BUFFER,lb);GL.bufferData(GL.ARRAY_BUFFER,200000*28,GL.DYNAMIC_DRAW);
    PTS.ln={buf:lb,vao:flatVao(lb),data:new Float32Array(200000*7),n:0};
    GL.bindBuffer(GL.ARRAY_BUFFER,null);
    PTS.ok=true;
  }catch(e){console.warn('pts',e);PTS.fail=true;PTS.ok=false;}
  return PTS.ok;
}
function ptsVao(b){
  const v=GL.createVertexArray();GL.bindVertexArray(v);const L=PTS.loc;
  GL.bindBuffer(GL.ARRAY_BUFFER,b[0]);GL.enableVertexAttribArray(L.P);GL.vertexAttribPointer(L.P,3,GL.FLOAT,false,12,0);
  GL.bindBuffer(GL.ARRAY_BUFFER,b[1]);GL.enableVertexAttribArray(L.V);GL.vertexAttribPointer(L.V,3,GL.FLOAT,false,20,0);
  GL.enableVertexAttribArray(L.S);GL.vertexAttribPointer(L.S,2,GL.FLOAT,false,20,12);
  GL.bindVertexArray(null);return v;
}
// прозрачность облака Оорта в зависимости от масштаба (как раньше), для беловатого общего свечения
function oortAlpha(){return Math.max(.2,Math.min(1,1.05-Math.log10(cam.ppa/.003)*.2));}
function ptsDraw(){
  if(!ptsInit())return;
  const BG=GFX.bg;
  const ppa=cam.ppa,wantO=ppa<3,wantA=ppa>1.5,wantK=ppa>.08&&ppa<60,dpr=glc.width/W;
  // фоновые звёзды
  GL.useProgram(PTS.q);const qu=PTS.qu;GL.uniform2f(qu.uRes,W,H);GL.uniform2f(qu.uMul,W,H);GL.uniform1f(qu.uDpr,dpr);GL.uniform1f(qu.uPt,1);
  if(BG){GL.bindVertexArray(PTS.st.vao);GL.drawArrays(GL.POINTS,0,PTS.st.n);}
  GL.useProgram(PTS.p);const u=PTS.u;
  GL.uniform2f(u.uCam,cam.x,cam.y);GL.uniform2f(u.uRes,W,H);GL.uniform1f(u.uPpa,ppa);GL.uniform1f(u.uTC,TC);GL.uniform1f(u.uTS,TS);GL.uniform1f(u.uDpr,glc.width/W);
  if(BG&&wantO){GL.uniform1f(u.uAl,oortAlpha());GL.uniform1f(u.uSz,1);GL.bindVertexArray(PTS.oort.vao);GL.drawArrays(GL.POINTS,0,PTS.oort.n);}
  if(BG&&(wantA||wantK)){
    const B=NBS.belt,Bt=PTS.belt;
    if(B){const X=B.x,o=Bt.pos;for(let i=0;i<Bt.n*3;i++)o[i]=X[i];}
    else{for(let i=0;i<asteroids.length;i++){const p=asteroids[i],th=p.th+p.w*tsim;Bt.pos[i*3]=p.a*Math.cos(th);Bt.pos[i*3+1]=p.a*Math.sin(th);Bt.pos[i*3+2]=p.z;}
      for(let i=0;i<kuiper.length;i++){const p=kuiper[i],th=p.th+p.w*tsim,j=(asteroids.length+i)*3;Bt.pos[j]=p.a*Math.cos(th);Bt.pos[j+1]=p.a*Math.sin(th);Bt.pos[j+2]=p.z;}}
    GL.bindBuffer(GL.ARRAY_BUFFER,Bt.b[0]);GL.bufferSubData(GL.ARRAY_BUFFER,0,Bt.pos);
    GL.bindVertexArray(Bt.vao);GL.uniform1f(u.uSz,1);
    if(wantA){GL.uniform1f(u.uAl,.85);GL.drawArrays(GL.POINTS,0,Bt.na);}
    if(wantK){GL.uniform1f(u.uAl,.7);GL.drawArrays(GL.POINTS,Bt.na,Bt.n-Bt.na);}
  }
  // следы объектов
  const T=PTS.tr,Ln=PTS.ln;
  if(T.n>0||Ln.n>0){GL.useProgram(PTS.q);GL.uniform2f(qu.uMul,1,1);GL.uniform1f(qu.uPt,0);
    if(Ln.n>0){GL.bindBuffer(GL.ARRAY_BUFFER,Ln.buf);GL.bufferSubData(GL.ARRAY_BUFFER,0,Ln.data,0,Ln.n*7);GL.bindVertexArray(Ln.vao);GL.drawArrays(GL.LINES,0,Ln.n);Ln.n=0;}
    if(T.n>0){GL.bindBuffer(GL.ARRAY_BUFFER,T.buf);GL.bufferSubData(GL.ARRAY_BUFFER,0,T.data,0,T.n*7);
    GL.bindVertexArray(T.vao);GL.drawArrays(GL.TRIANGLES,0,T.n);T.n=0;}}
  GL.bindVertexArray(null);GL.useProgram(GLP);
}
// полоса толщиной w между двумя точками (в пикселях экрана); a — прозрачность
// тонкая линия в 1 пиксель устройства (для орбит)
function ptsLine(x0,y0,x1,y1,r,g,b,a){
  const T=PTS.ln;if(T.n+2>200000)return;const d=T.data;let o=T.n*7;
  d[o]=x0;d[o+1]=y0;d[o+2]=r;d[o+3]=g;d[o+4]=b;d[o+5]=a;d[o+6]=1;o+=7;
  d[o]=x1;d[o+1]=y1;d[o+2]=r;d[o+3]=g;d[o+4]=b;d[o+5]=a;d[o+6]=1;T.n+=2;
}
function ptsSeg(x0,y0,x1,y1,w,r,g,b,a){
  const T=PTS.tr;if(T.n+6>40000)return;
  let dx=x1-x0,dy=y1-y0;const L=Math.hypot(dx,dy);if(L<1e-3)return;dx=dx/L*w;dy=dy/L*w;const nx=-dy,ny=dx;
  const d=T.data;let o=T.n*7;
  const v=(x,y)=>{d[o]=x;d[o+1]=y;d[o+2]=r;d[o+3]=g;d[o+4]=b;d[o+5]=a;d[o+6]=1;o+=7;};
  // небольшое продление концов закрывает стыки между сегментами
  const ax=x0-dx*.5,ay=y0-dy*.5,bx=x1+dx*.5,by=y1+dy*.5;
  v(ax+nx,ay+ny);v(ax-nx,ay-ny);v(bx+nx,by+ny);v(ax-nx,ay-ny);v(bx-nx,by-ny);v(bx+nx,by+ny);
  T.n+=6;
}
