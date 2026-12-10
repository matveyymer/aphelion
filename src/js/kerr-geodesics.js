/* Kerr black hole, G=c=M=1, a≥0. Outgoing Cartesian Kerr–Schild chart.
 * Coordinates: the scene's up (+y) is mapped to the metric's spin axis (+z).
 * Ray propagation is numerical; the thin disk's emissivity is illustrative.
 * Metric: https://arxiv.org/abs/1706.07062 (GRay2, Cartesian Kerr–Schild).
 * Equatorial ISCO: https://doi.org/10.1086/151796 (Bardeen, Press & Teukolsky).
 */
function bhKerrParameters(spin){
  const a=Number.isFinite(spin)?Math.min(.95,Math.max(0,spin)):.8;
  const z1=1+Math.cbrt(1-a*a)*(Math.cbrt(1+a)+Math.cbrt(1-a));
  const z2=Math.sqrt(3*a*a+z1*z1);
  return {a,horizon:1+Math.sqrt(1-a*a),isco:3+z2-Math.sqrt(Math.max(0,(3-z1)*(3+z1+2*z2)))};
}
const BH_PREF={model:'schwarzschild',spin:.8};
try{
  const cfg=JSON.parse(localStorage.getItem('aph_bh_model')||'{}');
  if(cfg&&cfg.model==='kerr')BH_PREF.model='kerr';
  if(cfg&&typeof cfg.spin==='number')BH_PREF.spin=bhKerrParameters(cfg.spin).a;
}catch(_){}
function bhSaveModel(){
  try{localStorage.setItem('aph_bh_model',JSON.stringify(BH_PREF));}catch(_){}
}

const BH_KERR_GEODESICS=`
struct KR {vec3 x;vec3 p;};
struct KM {float r;float f;vec3 ell;};
float kradius(vec3 x,float a){
  float A=.5*(dot(x,x)-a*a);
  return sqrt(max(.0001,A+sqrt(A*A+a*a*x.z*x.z)));
}
KM kmetric(vec3 x,float a){
  float r=kradius(x,a),r2=r*r,den=r2+a*a;
  // g_ab=eta_ab+f*l_a*l_b; l_a=(-1,ell). For a>0 the spin is +z.
  vec3 ell=vec3((r*x.x-a*x.y)/den,(r*x.y+a*x.x)/den,x.z/r);
  return KM(r,2.*r*r2/(r2*r2+a*a*x.z*x.z),ell);
}
KR kray(vec3 x,vec3 dir,float a){
  KM m=kmetric(x,a);
  float s=sqrt(1.-m.f), z=dot(m.ell,dir);
  // Static observer's local orthonormal frame; past-directed, p_t=+1.
  vec3 w=dir+(s-1.)*z*m.ell;
  return KR(x,(w+m.f*(1.+z)*m.ell/s)/s);
}
float khamilton(KR s,float a){
  KM m=kmetric(s.x,a);float q=1.+dot(m.ell,s.p);
  return .5*(dot(s.p,s.p)-1.-m.f*q*q);
}
KR kderiv(KR s,float a){
  KM m=kmetric(s.x,a);
  float r=m.r,r2=r*r,a2=a*a,den=r2+a2;
  float D=r2*r2+a2*s.x.z*s.x.z;
  vec3 ez=vec3(0.,0.,1.);
  vec3 gr=(r*r2*s.x+a2*r*s.x.z*ez)/D;
  vec3 gf=m.f*((3./r)*gr-(4.*r*r2*gr+2.*a2*s.x.z*ez)/D);
  // Gradient of ell·p at fixed p, with the remaining r dependence via gr.
  vec3 gp=vec3((r*s.p.x+a*s.p.y)/den,(r*s.p.y-a*s.p.x)/den,s.p.z/r);
  float pr=(dot(s.p.xy,s.x.xy)-2.*r*dot(s.p.xy,m.ell.xy))/den-s.p.z*m.ell.z/r;
  gp+=pr*gr;
  float q=1.+dot(m.ell,s.p);
  return KR(s.p-m.f*q*m.ell,.5*q*q*gf+m.f*q*gp);
}
KR kplus(KR s,KR d,float h){return KR(s.x+h*d.x,s.p+h*d.p);}
KR kstep(KR s,float a,float h){
  KR k1=kderiv(s,a),k2=kderiv(kplus(s,k1,.5*h),a);
  KR k3=kderiv(kplus(s,k2,.5*h),a),k4=kderiv(kplus(s,k3,h),a);
  return KR(s.x+(h/6.)*(k1.x+2.*(k2.x+k3.x)+k4.x),
            s.p+(h/6.)*(k1.p+2.*(k2.p+k3.p)+k4.p));
}
float kstepSize(float r,float horizon){
  return clamp(.10*(r-.72*horizon),.018,6.);
}
`;
