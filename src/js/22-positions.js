// ===== Положение всех объектов =====
function kepPos(o,d){
  const T=2*Math.PI;
  const M=(((T*(d-o.tp)/o.P)%T)+T)%T;
  const q=orbXYZ(o.a,o.e,o.I,o.N,o.w,kepler(M,o.e));
  o.z=q[2];return [q[0],q[1]];
}
function placeObj(o,d){
  if(o.mode==='moon'){
    let th=o.lonFn?o.lonFn(d):o.th0+2*Math.PI*d/o.P,c,s;const b=o.basis;
    if(o.ecc&&!o.lonFn){ // эллиптическая орбита: уравнение Кеплера, перицентр повёрнут на o.ecw
      const T2=2*Math.PI,e=o.ecc,E=kepler(((th%T2)+T2)%T2,e),X=o.aAU*(Math.cos(E)-e),Y=o.aAU*Math.sqrt(1-e*e)*Math.sin(E),cw=Math.cos(o.ecw),sw=Math.sin(o.ecw);
      o.Me=E;c=X*cw-Y*sw;s=X*sw+Y*cw;th=Math.atan2(s,c);o.th=th;
    }else{o.th=th;const ra=o.distFn?o.distFn(d):o.aAU;c=ra*Math.cos(th);s=ra*Math.sin(th);}
    if(b){o.pos=[o.parent.pos[0]+c*b.u[0]+s*b.v[0],o.parent.pos[1]+c*b.u[1]+s*b.v[1]];o.z=(o.parent.z||0)+c*b.u[2]+s*b.v[2];}
    else{o.pos=[o.parent.pos[0]+c,o.parent.pos[1]+s];o.z=o.parent.z||0;}
  }else if(o.mode==='kep'){
    o.pos=kepPos(o,d);
  }else if(o.mode==='fixed'){
    const r=o.r3+o.rate*(d-D_REF);
    o.pos=[o.u3[0]*r,o.u3[1]*r];o.z=o.u3[2]*r;
  }else if(o.mode==='static'){
    o.pos=[o.p3[0],o.p3[1]];o.z=o.p3[2];
  }else if(o.mode==='bin'){
    placeBinary(o,d);
  }else if(o.mode==='lag'){
    const e=o.parent.pos,L=Math.hypot(e[0],e[1]),ux=e[0]/L,uy=e[1]/L;
    // гало-орбита вокруг точки Лагранжа: эллипс, большая полуось поперёк линии Солнце — Земля, период около 6 месяцев
    const a=2*Math.PI*d/180+(o.phase||0),hr=.0022,tx=-uy,ty=ux;
    const lc=[e[0]+ux*o.sign*o.off,e[1]+uy*o.sign*o.off];
    o.lc=lc;o.hr=hr;o.lrot=Math.atan2(-ux,-uy);
    o.pos=[lc[0]+tx*hr*Math.cos(a)+ux*hr*.6*Math.sin(a),lc[1]+ty*hr*Math.cos(a)+uy*hr*.6*Math.sin(a)];o.z=o.parent.z||0;
  }
}
function placeAll(d){
  for(const b of BODIES)place(b,d);
  nbApply(d);
  for(let i=BODIES.length;i<OBJS.length;i++){if(NBS.has[OBJS[i].id])continue;placeObj(OBJS[i],d);}
  if(CRAFT_EPH)for(const [id,track] of Object.entries(CRAFT_EPH)){
    const o=byId[id],p=craftPosition(track,d)||blendCraftBoundary(track,d,[...o.pos,o.z||0]);
    o.pos=p.slice(0,2);o.z=p[2];
  }
  // истинные 3D-координаты; в виде сбоку на экран идут (x, z), а y становится глубиной
  for(const o of OBJS){o.P3=[o.pos[0],o.pos[1],o.z||0];if(TILT>1e-4){o.pos=[o.P3[0],tY(o.P3[1],o.P3[2])];o.z=-o.P3[1]*TS+o.P3[2]*TC;}}
}
// Расстояние от Солнца: для далёких зондов учитываем высоту над эклиптикой
function sunDist(o){return Math.hypot(o.pos[0],o.pos[1],o.z||0);}

