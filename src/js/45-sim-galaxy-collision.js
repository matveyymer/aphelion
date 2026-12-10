// ---------- 2. Столкновение галактик: частицы считаются на видеокарте (transform feedback), ядра — на процессоре ----------
// Звёзды — пробные частицы в поле двух ядер (на ядра и друг на друга не действуют), поэтому каждая интегрируется независимо
// и параллельно. Ядра (2 тела, симплектический Yoshida-4 + динамическое трение) считаются на CPU; их положения на каждой
// стадии подшага передаются в шейдер массивом uC.
const GAL={M:1,eps:.35,vh2:.34,rc:1.6,rt:7,kf:.05,sf:3.4};
const GAL_MAXSTEPS=12;
const GAL_VS=`#version 300 es
precision highp float;
in vec3 aX;in vec3 aV;
uniform int uSteps;uniform float uH;uniform vec4 uC[${GAL_MAXSTEPS*6}];uniform vec4 uG;
out vec3 vX;out vec3 vV;
const float W1=1.3512071919596578,W0=-1.7024143839193153;
vec3 acc(vec3 p,int b){vec3 a=vec3(0.);for(int j=0;j<2;j++){vec4 c=uC[b+j];vec3 d=p-c.xyz;float s2=dot(d,d);float q=s2+uG.x;
  float k=c.w/(q*sqrt(q))+uG.y*c.w/((s2+uG.z)*(1.+s2/uG.w));a-=d*k;}return a;}
void main(){
  vec3 x=aX,v=aV;float h=uH;
  for(int s=0;s<${GAL_MAXSTEPS};s++){
    if(s>=uSteps)break;
    int b=s*6;
    x+=v*(W1*.5*h);v+=acc(x,b)*(W1*h);
    x+=v*((W0+W1)*.5*h);v+=acc(x,b+2)*(W0*h);
    x+=v*((W0+W1)*.5*h);v+=acc(x,b+4)*(W1*h);
    x+=v*(W1*.5*h);
  }
  vX=x;vV=v;gl_Position=vec4(0.);
}`;
function mkProgTF(vs,fs,vary){
  const sh=(t,s)=>{const o=gl.createShader(t);gl.shaderSource(o,s);gl.compileShader(o);if(!gl.getShaderParameter(o,gl.COMPILE_STATUS))console.error(gl.getShaderInfoLog(o));return o;};
  const p=gl.createProgram();gl.attachShader(p,sh(gl.VERTEX_SHADER,vs));gl.attachShader(p,sh(gl.FRAGMENT_SHADER,fs));
  gl.transformFeedbackVaryings(p,vary,gl.INTERLEAVED_ATTRIBS);gl.linkProgram(p);
  if(!gl.getProgramParameter(p,gl.LINK_STATUS))console.error(gl.getProgramInfoLog(p));
  const u={};const n=gl.getProgramParameter(p,gl.ACTIVE_UNIFORMS);for(let i=0;i<n;i++){const a=gl.getActiveUniform(p,i);u[a.name]=gl.getUniformLocation(p,a.name);}
  return {p,u};
}
function simGalInit(){
  const per=matchMedia('(pointer:coarse)').matches?36000:56000,N=per*2;
  const x=new Float32Array(N*3),v=new Float32Array(N*3),col=new Float32Array(N*5);
  const cores=[
    {p:[-9,0,3],v:[.2,0,-.17],m:GAL.M,inc:1.05,om:.4},
    {p:[9,0,-3],v:[-.2,0,.17],m:GAL.M,inc:.35,om:2.2}];
  const alphaK=Math.pow(28000/N,.8);
  let n=0;
  for(let i=0;i<per;i++)for(let gi=0;gi<2;gi++){ // галактики чередуются: любой префикс буфера — равномерная выборка обеих
    const c=cores[gi];
    const ci=Math.cos(c.inc),si=Math.sin(c.inc),co=Math.cos(c.om),so=Math.sin(c.om);
    const rot=(X,Y,Z)=>{let y1=Y*ci-Z*si,z1=Y*si+Z*ci;return [X*co+z1*so,y1,-X*so+z1*co];};
    let r,th,bulge=srnd()<.2,arm=0,X,Y,Z,armN=0;
    if(bulge){r=Math.abs(sgauss())*.45+.05;const ph=srnd()*6.2832,ct=srnd()*2-1,s=Math.sqrt(1-ct*ct);X=r*s*Math.cos(ph);Z=r*s*Math.sin(ph);Y=r*ct*.8;}
    else{
      r=.35-1.15*Math.log(1-srnd()*.985);if(r>6)r=6*srnd()+.2;
      arm=srnd()<.5?0:Math.PI;
      {const sg=.18+.55/(1+r),dv=sgauss();th=Math.log(r/.3)/.31+arm+dv*sg;armN=Math.exp(-.5*dv*dv);} // armN: 1 на гребне рукава, к краю падает
      X=r*Math.cos(th);Z=r*Math.sin(th);Y=sgauss()*.05*(1+r*.12);
    }
    const rr=Math.max(.05,Math.hypot(X,Z)),vc=Math.sqrt(rr*rr*(c.m/Math.pow(rr*rr+GAL.eps*GAL.eps,1.5)+GAL.vh2/((rr*rr+GAL.rc*GAL.rc)*(1+rr*rr/(GAL.rt*GAL.rt)))));
    const VX=vc*Z/rr+sgauss()*.03,VZ=-vc*X/rr+sgauss()*.03,VY=sgauss()*.02;
    const P=rot(X,Y,Z),Vv=rot(VX,VY,VZ);
    x[n*3]=P[0]+c.p[0];x[n*3+1]=P[1]+c.p[1];x[n*3+2]=P[2]+c.p[2];
    v[n*3]=Vv[0]+c.v[0];v[n*3+1]=Vv[1]+c.v[1];v[n*3+2]=Vv[2]+c.v[2];
    let cr,cg,cb,ca,cs;
    const warm=gi?1:0; // у второй галактики чуть золотистее и старше, у первой голубее
    if(bulge){const w=Math.exp(-Math.hypot(X,Y,Z)/.35);cr=1;cg=.80+.12*w-.04*warm;cb=.50+.30*w-.06*warm;ca=.5+.2*w;cs=.07;}
    else{
      const u=srnd(),young=armN*Math.min(1,.35+r/2.2),bl=Math.min(1,r/4.5);
      if(u<.028*armN*(r>.7?1:.2)){cr=1;cg=.42+.1*srnd();cb=.58+.15*srnd();ca=1;cs=.13;}                   // розовые области HII
      else if(u<.04+.55*young){cr=.66+.14*srnd();cg=.80+.1*srnd();cb=1;ca=.55+.45*srnd();cs=.06;}                // молодые голубые звёзды рукавов
      else if(u<.07+.55*young&&r>.9){cr=.9;cg=.95;cb=1;ca=.9;cs=.075;}                                         // редкие яркие бело-голубые
      else{cr=1;cg=.86+.06*srnd()-.05*warm;cb=.66+.14*srnd()-.08*warm;ca=.36+.12*srnd();cs=.055;}                // старый жёлто-оранжевый диск
      const inner=Math.exp(-r/1.4);cr=cr*(1-.15*inner)+.15*inner;cg=cg*(1-.1*inner)+.1*inner*.9;cb*=1-.35*inner;
      cb=cb*(1-.25*bl)+.25*bl;cr*=1-.12*bl;                                                                   // края диска голубее
    }
    col[n*5]=cr;col[n*5+1]=cg;col[n*5+2]=cb;col[n*5+3]=ca*alphaK;col[n*5+4]=cs;n++;
  }
  const V=SIMV;
  // --- ресурсы видеокарты ---
  if(!GLX.gp){
    GLX.gp=mkProgTF(GAL_VS,'#version 300 es\nprecision highp float;out vec4 o;void main(){o=vec4(0.);}',['vX','vV']);
    GLX.tf=gl.createTransformFeedback();GLX.gU=new Float32Array(GAL_MAXSTEPS*6*4);
  }
  if(V.gbuf)for(const b of V.gbuf)gl.deleteBuffer(b);
  if(V.gcol)gl.deleteBuffer(V.gcol);
  for(const vao of [...(V.gvp||[]),...(V.gvd||[])])gl.deleteVertexArray(vao);
  V.gbuf=[0,1].map(()=>{const b=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,b);gl.bufferData(gl.ARRAY_BUFFER,N*24,gl.DYNAMIC_COPY);return b;});
  const inter=new Float32Array(N*6);for(let i=0;i<N;i++){inter.set(x.subarray(i*3,i*3+3),i*6);inter.set(v.subarray(i*3,i*3+3),i*6+3);}
  gl.bindBuffer(gl.ARRAY_BUFFER,V.gbuf[0]);gl.bufferSubData(gl.ARRAY_BUFFER,0,inter);
  V.gcol=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,V.gcol);gl.bufferData(gl.ARRAY_BUFFER,col,gl.STATIC_DRAW);
  const aloc=(p,n)=>gl.getAttribLocation(p,n);
  V.gvp=[0,1].map(i=>{const a=gl.createVertexArray();gl.bindVertexArray(a);gl.bindBuffer(gl.ARRAY_BUFFER,V.gbuf[i]);
    const lx=aloc(GLX.gp.p,'aX'),lv=aloc(GLX.gp.p,'aV');gl.enableVertexAttribArray(lx);gl.vertexAttribPointer(lx,3,gl.FLOAT,false,24,0);gl.enableVertexAttribArray(lv);gl.vertexAttribPointer(lv,3,gl.FLOAT,false,24,12);return a;});
  V.gvd=[0,1].map(i=>{const a=gl.createVertexArray();gl.bindVertexArray(a);gl.bindBuffer(gl.ARRAY_BUFFER,V.gbuf[i]);
    const lp=aloc(GLX.pt.p,'aP');gl.enableVertexAttribArray(lp);gl.vertexAttribPointer(lp,3,gl.FLOAT,false,24,0);
    gl.bindBuffer(gl.ARRAY_BUFFER,V.gcol);const lc=aloc(GLX.pt.p,'aC'),ls=aloc(GLX.pt.p,'aS');
    gl.enableVertexAttribArray(lc);gl.vertexAttribPointer(lc,4,gl.FLOAT,false,20,0);gl.enableVertexAttribArray(ls);gl.vertexAttribPointer(ls,1,gl.FLOAT,false,20,16);return a;});
  gl.bindVertexArray(null);
  Object.assign(V,{N,nd:N,cur:0,cores,t:0,merged:false,ca:[0,0,0,0,0,0],fe:.016,slow:0});
  Object.assign(CAM,{yaw:.5,pitch:.55,dist:26,minD:22,maxD:120,fov:.8,auto:true});
  ctl('<button id="sp" class="panel">Пауза</button><label class="sl">Скорость<input id="sd" type="range" min="0.2" max="12" step="0.1" value="3"></label><button id="rs" class="panel">Заново</button>');
  simSpeed=3;
  $('sd').oninput=e=>{simSpeed=+e.target.value;};
}
function galField(px,py,pz,c,out,i){ // ускорение в поле ядра c (ядро+ослабленное гало)
  const dx=px-c.p[0],dy=py-c.p[1],dz=pz-c.p[2],s2=dx*dx+dy*dy+dz*dz;
  const k=c.m/Math.pow(s2+GAL.eps*GAL.eps,1.5)+GAL.vh2*c.m/((s2+GAL.rc*GAL.rc)*(1+s2/(GAL.rt*GAL.rt)));
  out[i]-=dx*k;out[i+1]-=dy*k;out[i+2]-=dz*k;
}
function galCoreAcc(){
  const V=SIMV,C=V.cores;V.ca.fill(0);
  C.forEach((c,j)=>{const d=C[1-j];if(V.merged&&j===1)return;galField(c.p[0],c.p[1],c.p[2],d,V.ca,j*3);});
}
// один подшаг ядер; запись их положений на трёх стадиях толчка в U (для шейдера)
function galCoreSub(h,U,s){
  const V=SIMV,C=V.cores;
  const w1=1/(2-Math.cbrt(2)),w0=-Math.cbrt(2)*w1,cc=[w1/2,(w0+w1)/2,(w0+w1)/2,w1/2],dd=[w1,w0,w1];
  for(let st=0;st<4;st++){
    for(const c of C){c.p[0]+=c.v[0]*cc[st]*h;c.p[1]+=c.v[1]*cc[st]*h;c.p[2]+=c.v[2]*cc[st]*h;}
    if(st<3){
      for(let j=0;j<2;j++){const o=((s*3+st)*2+j)*4,c=C[j];U[o]=c.p[0];U[o+1]=c.p[1];U[o+2]=c.p[2];U[o+3]=c.m;}
      galCoreAcc();
      C.forEach((c,j)=>{c.v[0]+=V.ca[j*3]*dd[st]*h;c.v[1]+=V.ca[j*3+1]*dd[st]*h;c.v[2]+=V.ca[j*3+2]*dd[st]*h;});
    }
  }
  // динамическое трение ядер в гало друг друга → слияние
  const A=C[0],B=C[1];
  if(!V.merged){
    const d=[A.p[0]-B.p[0],A.p[1]-B.p[1],A.p[2]-B.p[2]],d2=d[0]*d[0]+d[1]*d[1]+d[2]*d[2],f=GAL.kf*Math.exp(-d2/(2*GAL.sf*GAL.sf))*h;
    const vr=[A.v[0]-B.v[0],A.v[1]-B.v[1],A.v[2]-B.v[2]];
    for(let k=0;k<3;k++){A.v[k]-=vr[k]*f;B.v[k]+=vr[k]*f;}
    if(d2<.3*.3&&Math.hypot(...vr)<.35){V.merged=true;const m=[0,0,0].map((_,k)=>(A.p[k]+B.p[k])/2),w=[0,0,0].map((_,k)=>(A.v[k]+B.v[k])/2);
      A.p=m.slice();B.p=m.slice();A.v=w.slice();B.v=w.slice();A.m=2*GAL.M;B.m=0;}
  }
  V.t+=h;
}
function galGpuStep(steps,h){
  const V=SIMV,U=GLX.gU;
  for(let s=0;s<steps;s++)galCoreSub(h,U,s);
  gl.useProgram(GLX.gp.p);const u=GLX.gp.u;
  gl.uniform1i(u.uSteps,steps);gl.uniform1f(u.uH,h);gl.uniform4fv(u['uC[0]'],U);
  gl.uniform4f(u.uG,GAL.eps*GAL.eps,GAL.vh2,GAL.rc*GAL.rc,GAL.rt*GAL.rt);
  gl.bindVertexArray(V.gvp[V.cur]);
  gl.bindTransformFeedback(gl.TRANSFORM_FEEDBACK,GLX.tf);
  gl.bindBufferBase(gl.TRANSFORM_FEEDBACK_BUFFER,0,V.gbuf[1-V.cur]);
  gl.enable(gl.RASTERIZER_DISCARD);
  gl.beginTransformFeedback(gl.POINTS);gl.drawArrays(gl.POINTS,0,V.nd);gl.endTransformFeedback();
  gl.disable(gl.RASTERIZER_DISCARD);
  gl.bindBufferBase(gl.TRANSFORM_FEEDBACK_BUFFER,0,null);gl.bindTransformFeedback(gl.TRANSFORM_FEEDBACK,null);
  gl.bindVertexArray(null);
  V.cur=1-V.cur;
}
function simGalStep(dt){
  const V=SIMV;
  // авто-качество: если кадры долгие, прореживаем частицы (буфер чередует галактики, поэтому префикс — честная выборка)
  V.fe+=(dt-V.fe)*.06;
  if(V.fe>.034&&V.nd>16000){if(++V.slow>45){V.nd=(V.nd*.8)&~1;V.slow=0;V.fe=.016;}}else V.slow=0;
  if(simPaused)return;
  // постоянная скорость хода: dT = реальное время × скорость; шаг h подстраивается под нагрузку (не больше .09 для точности)
  {const dT=Math.min(.05,dt)*simSpeed*11,n=Math.min(3*GAL_MAXSTEPS,Math.max(1,Math.ceil(dT/.06))),h=Math.min(dT/n,.09);let r=n;
  for(let k=0;k<3&&r>0;k++){const m=Math.min(GAL_MAXSTEPS,r);galGpuStep(m,h);r-=m;}}
}
function simGalDraw(){
  const V=SIMV;
  sceneBegin();
  ptSetup();gl.bindVertexArray(V.gvd[V.cur]);
  gl.enable(gl.BLEND);gl.blendFunc(gl.ONE,gl.ONE);gl.drawArrays(gl.POINTS,0,V.nd);gl.disable(gl.BLEND);
  let n=0;for(const c of V.cores){if(c.m>0)putP(n++,c.p[0],c.p[1],c.p[2],1,.85,.55,2.4,c.m>GAL.M*1.5?.9:.6);}
  drawPts(n);sceneEnd(.9,1.3);
  const d=Math.hypot(V.cores[0].p[0]-V.cores[1].p[0],V.cores[0].p[1]-V.cores[1].p[1],V.cores[0].p[2]-V.cores[1].p[2]);
  const st=V.merged?'Ядра слились в одно, остаток — эллиптическая галактика':d<5?'Сближение: приливные силы вытягивают хвосты':'Галактики сближаются';
  setCap('<span class="cn">N-body · Yoshida-4 · на видеокарте · '+V.nd.toLocaleString('ru-RU')+' звёзд · '+(V.t*.9|0)+' млн лет</span><b>Слияние двух спиральных галактик</b>'+st+'. Динамическое трение тормозит ядра в гало друг друга, орбита сжимается, и они сливаются. Это один из возможных сценариев для Млечного Пути и Андромеды. Исход пока неизвестен.');
}
