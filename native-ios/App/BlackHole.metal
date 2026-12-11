#include <metal_stdlib>
using namespace metal;
struct BHUniforms { float4 viewport,eye,right,up,forward,options,extra; };
struct BHVertex { float4 position [[position]]; };
vertex BHVertex aphBHVertex(uint vid [[vertex_id]]) {
    const float2 p[3] = {float2(-1,-1),float2(3,-1),float2(-1,3)};
    return {float4(p[vid],0,1)};
}
// Original v205 numerical Kerr and approximate Schwarzschild shaders.
float h1(float2 p){return fract(sin(dot(p,float2(127.1f,311.7f)))*43758.5453f);}
float h3(float3 p){return fract(sin(dot(p,float3(127.1f,311.7f,74.7f)))*43758.5453f);}
float vn(float2 p){float2 i=floor(p),f=fract(p);f=f*f*(3.f-2.f*f);return mix(mix(h1(i),h1(i+float2(1,0)),f.x),mix(h1(i+float2(0,1)),h1(i+float2(1,1)),f.x),f.y);}
float fbm(float2 p){float s=0.f,a=.5f;for(int i=0;i<5;i++){s+=a*vn(p);p=p*2.03f+float2(17.3f,9.1f);a*=.5f;}return s;}
float3 bb(float t){t=clamp(t,0.f,3.f);float3 c=mix(float3(1.f,.22f,.04f),float3(1.f,.8f,.52f),smoothstep(0.f,1.f,t));return mix(c,float3(.72f,.86f,1.f),smoothstep(1.f,2.4f,t));}
float3 stars(float3 d){
  float3 c=float3(0.f);
  for(int L=0;L<3;L++){
    float sc=45.f+55.f*float(L);float3 q=d*sc;float3 id=floor(q);float3 f=fract(q)-.5f;
    float h=h3(id+float(L)*7.f);
    if(h>.972f){float3 off=float3(h3(id+1.3f),h3(id+2.7f),h3(id+4.1f))-.5f;float m=length(f-off*.7f);float s=(1.f-smoothstep(.0f,.2f,m))*(.35f+.9f*h3(id+9.f));float3 tn=mix(float3(1.f,.72f,.55f),float3(.65f,.8f,1.f),h3(id+5.5f));c+=s*tn*(1.f+3.f*step(.995f,h));}
  }
  float band=exp(-pow(d.y*2.2f+.25f*sin(d.x*2.f),2.f)*4.f);
  c+=float3(.5f,.55f,.8f)*band*.05f*(.4f+fbm(d.xz*5.f+d.y*3.f));
  return c;
}


struct KR {float3 x;float3 p;};
struct KM {float r;float f;float3 ell;};
float kradius(float3 x,float a){
  float A=.5f*(dot(x,x)-a*a);
  return sqrt(max(.0001f,A+sqrt(A*A+a*a*x.z*x.z)));
}
KM kmetric(float3 x,float a){
  float r=kradius(x,a),r2=r*r,den=r2+a*a;
  // g_ab=eta_ab+f*l_a*l_b; l_a=(-1,ell). For a>0 the spin is +z.
  float3 ell=float3((r*x.x-a*x.y)/den,(r*x.y+a*x.x)/den,x.z/r);
  return KM{r,2.f*r*r2/(r2*r2+a*a*x.z*x.z),ell};
}
KR kray(float3 x,float3 dir,float a){
  KM m=kmetric(x,a);
  float s=sqrt(1.f-m.f), z=dot(m.ell,dir);
  // Static observer's local orthonormal frame; past-directed, p_t=+1.f
  float3 w=dir+(s-1.f)*z*m.ell;
  return KR{x,(w+m.f*(1.f+z)*m.ell/s)/s};
}
float khamilton(KR s,float a){
  KM m=kmetric(s.x,a);float q=1.f+dot(m.ell,s.p);
  return .5f*(dot(s.p,s.p)-1.f-m.f*q*q);
}
KR kderiv(KR s,float a){
  KM m=kmetric(s.x,a);
  float r=m.r,r2=r*r,a2=a*a,den=r2+a2;
  float D=r2*r2+a2*s.x.z*s.x.z;
  float3 ez=float3(0.f,0.f,1.f);
  float3 gr=(r*r2*s.x+a2*r*s.x.z*ez)/D;
  float3 gf=m.f*((3.f/r)*gr-(4.f*r*r2*gr+2.f*a2*s.x.z*ez)/D);
  // Gradient of ell·p at fixed p, with the remaining r dependence via gr.
  float3 gp=float3((r*s.p.x+a*s.p.y)/den,(r*s.p.y-a*s.p.x)/den,s.p.z/r);
  float pr=(dot(s.p.xy,s.x.xy)-2.f*r*dot(s.p.xy,m.ell.xy))/den-s.p.z*m.ell.z/r;
  gp+=pr*gr;
  float q=1.f+dot(m.ell,s.p);
  return KR{s.p-m.f*q*m.ell,.5f*q*q*gf+m.f*q*gp};
}
KR kplus(KR s,KR d,float h){return KR{s.x+h*d.x,s.p+h*d.p};}
KR kstep(KR s,float a,float h){
  KR k1=kderiv(s,a),k2=kderiv(kplus(s,k1,.5f*h),a);
  KR k3=kderiv(kplus(s,k2,.5f*h),a),k4=kderiv(kplus(s,k3,h),a);
  return KR{s.x+(h/6.f)*(k1.x+2.f*(k2.x+k3.x)+k4.x),
            s.p+(h/6.f)*(k1.p+2.f*(k2.p+k3.p)+k4.p)};
}
float kstepSize(float r,float horizon){
  return clamp(.10f*(r-.72f*horizon),.018f,6.f);
}

float3 toKS(float3 v){return float3(v.x,-v.z,v.y);}
float3 fromKS(float3 v){return float3(v.x,v.z,-v.y);}
float3 kdisk(float3 x,float3 p,float r,float fobs,float uA,float uT,float uISCO){
  float omega=1.f/(pow(r,1.5f)+uA);
  // Frequency ratio k·u_obs / k·u_disk for circular prograde emitters.
  float gtt=-1.f+2.f/r,gtphi=-2.f*uA/r;
  float gpp=r*r+uA*uA*(1.f+2.f/r);
  float ut=rsqrt(max(.0001f,-(gtt+2.f*omega*gtphi+omega*omega*gpp)));
  float lp=x.x*p.y-x.y*p.x;
  float g=1.f/(sqrt(1.f-fobs)*ut*max(.0001f,1.f+omega*lp));
  float angle=atan2(x.y,x.x)-omega*2.f*uT;
  float2 tex=float2(cos(angle),sin(angle))*r;
  float n=.34f+.75f*fbm(tex*.9f)+.27f*fbm(float2(angle*3.f,r*1.4f));
  float edge=smoothstep(uISCO,uISCO+.65f,r)*(1.f-smoothstep(21.f,30.f,r));
  float heat=1.38f*pow(6.f/r,.72f);
  float brightness=1.7f*pow(6.f/r,2.45f)*edge*n;
  return bb(heat*g)*brightness*pow(g,4.f);
}

fragment float4 aphKerrFragment(BHVertex in [[stage_in]],constant BHUniforms& u [[buffer(0)]]) {
float2 uRes=u.viewport.xy;
float3 uE=u.eye.xyz,uR=u.right.xyz,uU=u.up.xyz,uF=u.forward.xyz;
float uT=u.options.x,uTan=u.options.y,uA=u.options.z,uHorizon=u.options.w,uISCO=u.extra.x;
float2 pixel=float2(in.position.x,uRes.y-in.position.y);

  float2 uv=(pixel-.5f*uRes)/uRes.y;
  float3 eye=2.f*toKS(uE);
  float3 dir=normalize(toKS(uF+2.f*uTan*(uv.x*uR+uv.y*uU)));
  KR s=kray(eye,dir,uA);
  float fobs=kmetric(eye,uA).f,limit=max(98.f,length(eye)+30.f);
  float3 color=float3(0.f);
  for(int i=0;i<200;i++){
    float r=kradius(s.x,uA);
    if(r<=uHorizon+.01f)break;
    KR n=kstep(s,uA,kstepSize(r,uHorizon));
    if((s.x.z>0.f)!=(n.x.z>0.f)){
      float w=s.x.z/(s.x.z-n.x.z);
      float3 hit=mix(s.x,n.x,w);
      float rr=kradius(hit,uA);
      if(rr>uISCO&&rr<30.f){
        color=kdisk(hit,mix(s.p,n.p,w),rr,fobs,uA,uT,uISCO);
        break;
      }
    }
    s=n;
    if(r>limit&&dot(s.x,s.p)>0.f){
      color=1.1f*stars(normalize(fromKS(s.p)));
      break;
    }
  }
  return float4(min(color,float3(30.f)),1.f);

}
fragment float4 aphSchwarzschildFragment(BHVertex in [[stage_in]],constant BHUniforms& u [[buffer(0)]]) {
float2 uRes=u.viewport.xy;
float3 uE=u.eye.xyz,uR=u.right.xyz,uU=u.up.xyz,uF=u.forward.xyz;
float uT=u.options.x,uTan=u.options.y,uA=u.options.z,uHorizon=u.options.w,uISCO=u.extra.x;
float2 pixel=float2(in.position.x,uRes.y-in.position.y);

  float2 uv=(pixel-.5f*uRes)/uRes.y;
  float3 p=uE,v=normalize(uF+uTan*2.f*(uv.x*uR+uv.y*uU));
  float3 cr=cross(p,v);float h2=dot(cr,cr);
  float3 col=float3(0.f),ring=float3(0.f);float tr=1.f;bool cap=false;
  for(int i=0;i<230;i++){
    float r=length(p);
    if(r<1.f){cap=true;break;}
    float dt=clamp(.105f*(r-.85f),.024f,.7f);
    float3 a=-1.5f*h2*p/(r*r*r*r*r);
    float3 vn2=normalize(v+a*dt);float3 pn=p+vn2*dt;
    // фотонное кольцо
    ring+=tr*float3(1.f,.86f,.62f)*.5f*exp(-pow((r-1.5f)/.12f,2.f))*dt*.9f;
    if(p.y*pn.y<0.f){
      float f=p.y/(p.y-pn.y);float3 hp=mix(p,pn,f);float rr=length(hp.xz);
      if(rr>2.95f&&rr<15.f){
        float om=.7071f*pow(rr,-1.5f);
        float ca=cos(om*uT),sa=sin(om*uT);
        float2 q=float2(hp.x*ca+hp.z*sa,-hp.x*sa+hp.z*ca);
        float n=fbm(q*1.7f)*.75f+fbm(q*5.f+3.f)*.45f;
        float streak=fbm(float2(atan2(q.y,q.x)*3.f,rr*1.8f));
        float inten=pow(3.f/rr,2.7f)*(.25f+1.05f*n)*(.6f+.8f*streak);
        inten*=smoothstep(2.95f,3.7f,rr)*(1.f-smoothstep(9.f,15.f,rr));
        float vk=sqrt(.5f/rr);float3 tv=normalize(float3(-hp.z,0.f,hp.x));
        float cth=dot(tv,-vn2);float gam=1.f/sqrt(1.f-vk*vk);
        float g=1.f/(gam*(1.f-vk*cth));g*=sqrt(max(.01f,1.f-1.f/rr));
        float T=pow(3.f/rr,.75f)*1.1f*g;
        col+=tr*bb(T)*inten*pow(g,3.2f)*2.6f;
        tr*=.42f;
      }
    }
    p=pn;v=vn2;
    if(r>46.f&&dot(p,v)>0.f)break;
  }
  if(length(p)<6.f)cap=true;
  if(!cap)col+=ring;
  if(!cap&&tr>0.f&&length(p)>10.f)col+=tr*stars(normalize(v))*1.1f;
  return float4(min(col,float3(30.f)),1.f);

}
