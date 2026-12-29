#include <metal_stdlib>
using namespace metal;
struct BHUniforms { float4 viewport,eye,right,up,forward,options,extra; };
// The optical camera is unchanged. This invertible, odd mapping only redistributes
// the finite ray grid toward its central subject when the observer is far away.
float2 bhRayToScreen(float2 ray,float focus) {
    return ray/(1.f+focus*(1.f-abs(ray)));
}
float2 bhScreenToRay(float2 screen,float focus) {
    return (1.f+focus)*screen/(1.f+focus*abs(screen));
}
float bhRayFootprintScale(float2 ray,float focus,float horizontalAspect) {
    float2 d=1.f+focus*(1.f-abs(ray));
    float2 jac=(1.f+focus)/(d*d);
    return max(jac.x*horizontalAspect,jac.y);
}
struct BHVertex { float4 position [[position]]; };
vertex BHVertex aphBHVertex(uint vid [[vertex_id]]) {
    const float2 p[3] = {float2(-1,-1),float2(3,-1),float2(-1,3)};
    return {float4(p[vid],0,1)};
}
// Emissivity and optical response are illustrative. The existing ray integrators are unchanged.
float h1(float2 p){return fract(sin(dot(p,float2(127.1f,311.7f)))*43758.5453f);}
float h3(float3 p){return fract(sin(dot(p,float3(127.1f,311.7f,74.7f)))*43758.5453f);}
float vn(float2 p){float2 i=floor(p),f=fract(p);f=f*f*(3.f-2.f*f);return mix(mix(h1(i),h1(i+float2(1,0)),f.x),mix(h1(i+float2(0,1)),h1(i+float2(1,1)),f.x),f.y);}
float fbm(float2 p){float s=0.f,a=.5f;for(int i=0;i<5;i++){s+=a*vn(p);p=p*2.03f+float2(17.3f,9.1f);a*=.5f;}return s;}
float3 bhTemperature(float t) {
    t=clamp(t,0.f,3.f);
    float3 warm=mix(float3(1.f,.16f,.025f),float3(1.f,.68f,.34f),smoothstep(0.f,1.f,t));
    return mix(warm,float3(.70f,.85f,1.f),smoothstep(1.f,2.55f,t));
}
// Normalized Newtonian, zero-torque thin-disk profile (not a GR fluid model).
// Its peak is at R = 49/36 Rin; the overall exposure is illustrative.
float bhThinDiskFlux(float radius,float inner) {
    float q=clamp(inner/radius,0.f,1.f);
    return 17.65f*q*q*q*(1.f-sqrt(q));
}
// Procedural emissivity only: pressure fronts, sheared filaments and transient hot knots.
// Radius and footprint use the same units in both appearances.
struct BHDiskPattern { float density,heat; };
float bhFrequencyFade(float footprint,float waveNumber) {
    return 1.f-smoothstep(.48f,2.6f,footprint*waveNumber);
}
float bhPulse(float theta) {
    float w=smoothstep(.43f,.98f,cos(theta));
    return w*w;
}
BHDiskPattern bhDiskPattern(float radius,float angle,float footprint,float time) {
    float logR=log(max(.3f,radius)*.1666667f);
    // Spiral ridges follow differential orbital phase (angle is already co-rotating).
    float phase=angle+.82f*logR;
    float2 uv=float2(cos(phase),sin(phase))*radius;
    float2 drift=float2(sin(time*.081f),cos(time*.069f));
    float broad=vn(uv*.68f+float2(7.2f,3.6f)+drift*.65f);
    float compression=cos(phase*2.f+logR*4.2f+2.7f*broad);
    // Broken, advected filaments in the orbiting plasma. Vary the ridges
    // with a non-periodic, sheared field so the disk is not a stack of
    // perfectly circular stripes. This changes emitted light only.
    float2 flow=float2(uv.x*.74f+uv.y*1.15f,uv.y*.27f-uv.x*.19f);
    float midFade=bhFrequencyFade(footprint,6.0f);
    float eddy=.5f;
    if(midFade>.001f) {
        eddy=mix(.5f,vn(flow*1.7f+float2(2.1f,-3.8f)+drift*.43f),midFade);
    }
    // Modulate pitch with the advected eddies: neighboring streamlines break
    // into winding ribbons instead of repeating uniformly spaced bright rings.
    float filament=cos(radius*6.8f-4.f*phase+5.6f*broad+3.8f*eddy+1.9f*compression*midFade);
    float filamentFade=bhFrequencyFade(footprint,11.6f);
    float lane=smoothstep(-.50f,.92f,filament);
    // Thin dark gaps flank the bright strands and dissolve as they shear.
    // The unresolved appearance converges to a mean, with no shimmer.
    float lanes=mix(.42f,lane*(.45f+.55f*smoothstep(.21f,.81f,eddy)),filamentFade);
    float fine=.5f;
    float fineFade=bhFrequencyFade(footprint,19.f);
    if(fineFade>.001f) {
        fine=mix(.5f,vn(flow*5.1f+drift*.26f+eddy*.60f),fineFade);
    }
    // High-resolution views resolve transient micro-filaments. The added frequency
    // is explicitly footprint-filtered so distant rays retain the same mean.
    float micro=.5f;
    float microFade=bhFrequencyFade(footprint,34.f);
    if(microFade>.001f) {
        float2 sheared=float2(flow.x*.55f+flow.y*.81f,flow.y*.61f-flow.x*.72f);
        float turbulent=vn(sheared*8.6f+float2(11.3f,2.9f)+drift*.51f+fine*.86f);
        micro=mix(.5f,smoothstep(.20f,.83f,turbulent),microFade);
    }
    // A rotating hot patch grows then dissolves instead of blinking or riding a fixed ring.
    float phaseLife=fract((time+5.5f)*.043f);
    float life=smoothstep(0.f,.24f,phaseLife)*(1.f-smoothstep(.58f,1.f,phaseLife));
    float event=floor((time+5.5f)*.043f);
    float knotRadius=7.1f+4.8f*h1(float2(event,91.1f));
    float knotAngle=h1(float2(event,34.7f))*6.2831853f;
    float offset=(radius-knotRadius)/1.4f;
    float knot=life*exp(-offset*offset)*bhPulse(angle-knotAngle+.36f*offset)*bhFrequencyFade(footprint,3.4f);
    float density=.33f+.29f*broad+.13f*compression+.30f*lanes+.23f*fine+.14f*eddy+.40f*knot+.12f*micro;
    float heat=.755f+.33f*broad+.13f*lanes+.10f*eddy+.30f*knot+.05f*micro;
    return {max(.18f,density),heat};
}
float bhFootprint(float distance,float vertical,float cone) {
    // Limit the estimate near grazing rays: it is a texture filter, not a ray step.
    return clamp(distance*cone*(1.f+.38f/(.19f+abs(vertical))),.003f,3.f);
}
float3 stars(float3 d){
  float3 c=float3(0.f);
  for(int L=0;L<3;L++){
    float sc=45.f+55.f*float(L);float3 q=d*sc;float3 id=floor(q);float3 f=fract(q)-.5f;
    float h=h3(id+float(L)*7.f);
    if(h>.972f){float3 off=float3(h3(id+1.3f),h3(id+2.7f),h3(id+4.1f))-.5f;float m=length(f-off*.7f);float s=(1.f-smoothstep(.0f,.2f,m))*(.35f+.9f*h3(id+9.f));float3 tn=mix(float3(1.f,.72f,.55f),float3(.65f,.8f,1.f),h3(id+5.5f));c+=s*tn*(1.f+3.f*step(.995f,h));}
  }
  float band=exp(-pow(d.y*2.2f+.25f*sin(d.x*2.f),2.f)*4.f);
  c+=float3(.25f,.38f,.62f)*band*.017f*(.4f+fbm(d.xz*5.f+d.y*3.f));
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
float bhKerrShift(float3 x,float3 p,float r,float fobs,float uA){
  float omega=1.f/(pow(r,1.5f)+uA);
  // Frequency ratio k·u_obs / k·u_disk for circular prograde emitters.
  float gtt=-1.f+2.f/r,gtphi=-2.f*uA/r;
  float gpp=r*r+uA*uA*(1.f+2.f/r);
  float ut=rsqrt(max(.0001f,-(gtt+2.f*omega*gtphi+omega*omega*gpp)));
  float lp=x.x*p.y-x.y*p.x;
  return 1.f/(sqrt(1.f-fobs)*ut*max(.0001f,1.f+omega*lp));
}
float3 bhKerrEmission(float r,float azimuth,float footprint,float g,float mu,float uA,float uT,float uISCO) {
  float omega=1.f/(pow(r,1.5f)+uA);
  float angle=azimuth-omega*2.f*uT;
  BHDiskPattern plasma=bhDiskPattern(r,angle,footprint,uT);
  float edge=smoothstep(uISCO,uISCO+max(.50f,footprint),r)*(1.f-smoothstep(20.f,30.f,r));
  float flux=bhThinDiskFlux(r,uISCO);
  float heat=1.43f*sqrt(sqrt(flux))*plasma.heat;
  float angular=.80f+.20f*smoothstep(.0f,.74f,mu);
  float brightness=1.35f*flux*edge*plasma.density*angular;
  return bhTemperature(heat*g)*brightness*pow(g,4.f);
}

// With a fixed camera, the paths and hit coordinates do not depend on emission time.
struct BHKerrHit {
    half4 sky [[color(0)]]; // RGB escaping light; A the disk emission direction cosine
    float4 disk [[color(1)]]; // radius, azimuth, ray footprint, frequency shift (or zero for no hit)
};
fragment BHKerrHit aphKerrTrace(BHVertex in [[stage_in]],constant BHUniforms& u [[buffer(0)]]) {
float2 uRes=u.viewport.xy;
float3 uE=u.eye.xyz,uR=u.right.xyz,uU=u.up.xyz,uF=u.forward.xyz;
float uTan=u.options.y,uA=u.options.z,uHorizon=u.options.w,uISCO=u.extra.x;
float2 pixel=float2(in.position.x,uRes.y-in.position.y);

  float2 sampleCoord=2.f*pixel/uRes-1.f;
  float2 uv=bhRayToScreen(sampleCoord,u.viewport.z)*float2(u.viewport.w,1.f)*.5f;
  float cone=2.f*uTan/uRes.y*bhRayFootprintScale(sampleCoord,u.viewport.z,u.viewport.w*uRes.y/uRes.x);
  float3 eye=2.f*toKS(uE);
  float3 dir=normalize(toKS(uF+2.f*uTan*(uv.x*uR+uv.y*uU)));
  KR s=kray(eye,dir,uA);
  float fobs=kmetric(eye,uA).f,limit=max(98.f,length(eye)+30.f);
  float3 color=float3(0.f); bool escaped=false;
  for(int i=0;i<200;i++){
    float r=kradius(s.x,uA);
    if(r<=uHorizon+.01f)break;
    KR n=kstep(s,uA,kstepSize(r,uHorizon));
    if((s.x.z>0.f)!=(n.x.z>0.f)){
      float w=s.x.z/(s.x.z-n.x.z);
      float3 hit=mix(s.x,n.x,w);
      float rr=kradius(hit,uA);
      if(rr>uISCO&&rr<30.f){
        float3 momentum=mix(s.p,n.p,w);
        float footprint=bhFootprint(length(hit-eye),normalize(momentum).z,cone);
        const float mu=abs(momentum.z)*rsqrt(max(.0001f,dot(momentum,momentum)));
        return {half4(half(0.f),half(0.f),half(0.f),half(mu)),
                float4(rr,atan2(hit.y,hit.x),footprint,bhKerrShift(hit,momentum,rr,fobs,uA))};
      }
    }
    s=n;
    if(r>limit&&dot(s.x,s.p)>0.f){
      escaped=true;
      color=1.1f*stars(normalize(fromKS(s.p)));
      break;
    }
  }
  return {half4(half3(min(color,float3(30.f))),half(escaped ? 1.f : 0.f)),float4(0.f)};
}
fragment float4 aphKerrShade(BHVertex in [[stage_in]],constant BHUniforms& u [[buffer(0)]],
                            texture2d<half,access::read> sky [[texture(0)]],
                            texture2d<float,access::read> disk [[texture(1)]]) {
    uint2 pixel=uint2(in.position.xy);
    float4 hit=disk.read(pixel);
    half4 escape=sky.read(pixel);
    if(hit.x<=0.f) return float4(float3(escape.xyz),float(escape.w)*.5f);
    float3 color=bhKerrEmission(hit.x,hit.y,hit.z,hit.w,float(escape.w),
                               u.options.z,u.options.x,u.extra.x);
    return float4(min(color,float3(30.f)),1.f);
}
// Schwarzschild path: like the Kerr path, geometry is traced once per camera and cached.
// The first two disk crossings (the primary image and the lensed secondary image) are stored;
// emission, which depends on time, is shaded every frame from the cached hits.
struct BHSchwarzHit {
    half4 sky [[color(0)]];   // only escaping stars, attenuated by disk crossings
    float4 hit1 [[color(1)]]; // radius, azimuth, packed(angular,footprint), frequency shift
    float4 hit2 [[color(2)]];
};
float bhPackHit(float angular,float footprint) {
    return floor(clamp(angular,0.f,1.f)*1023.f)+clamp(footprint/3.01f,0.f,.999f);
}
fragment BHSchwarzHit aphSchwarzTrace(BHVertex in [[stage_in]],constant BHUniforms& u [[buffer(0)]]) {
float2 uRes=u.viewport.xy;
float3 uE=u.eye.xyz,uR=u.right.xyz,uU=u.up.xyz,uF=u.forward.xyz;
float uTan=u.options.y;
float2 pixel=float2(in.position.x,uRes.y-in.position.y);

  float2 sampleCoord=2.f*pixel/uRes-1.f;
  float2 uv=bhRayToScreen(sampleCoord,u.viewport.z)*float2(u.viewport.w,1.f)*.5f;
  float cone=2.f*uTan/uRes.y*bhRayFootprintScale(sampleCoord,u.viewport.z,u.viewport.w*uRes.y/uRes.x);
  float3 p=uE,v=normalize(uF+uTan*2.f*(uv.x*uR+uv.y*uU));
  float3 cr=cross(p,v);float h2=dot(cr,cr);
  float tr=1.f;bool escaped=false;
  float4 h1=float4(0.f),h2out=float4(0.f);
  int hits=0;
  for(int i=0;i<230;i++){
    float r=length(p);
    if(r<1.f)break;
    float dt=clamp(.105f*(r-.85f),.024f,.7f);
    float3 a=-1.5f*h2*p/(r*r*r*r*r);
    float3 vn2=normalize(v+a*dt);float3 pn=p+vn2*dt;
    if(p.y*pn.y<0.f){
      float f=p.y/(p.y-pn.y);float3 hp=mix(p,pn,f);float rr=length(hp.xz);
      if(rr>2.95f&&rr<15.f){
        float footprint=bhFootprint(length(hp-uE),vn2.y,cone);
        float vk=sqrt(.5f/rr);float3 tv=normalize(float3(-hp.z,0.f,hp.x));
        float cth=dot(tv,-vn2);float gam=1.f/sqrt(1.f-vk*vk);
        float g=1.f/(gam*(1.f-vk*cth));g*=sqrt(max(.01f,1.f-1.f/rr));
        float4 packed=float4(rr,atan2(hp.z,hp.x),bhPackHit(abs(vn2.y),footprint),g);
        if(hits==0)h1=packed;else if(hits==1)h2out=packed;
        hits++;
        tr*=.42f;
      }
    }
    p=pn;v=vn2;
    if(r>46.f&&dot(p,v)>0.f){escaped=true;break;}
  }
  // No sky is added to captured or unresolved rays, and no synthetic ring
  // is painted over the shadow. Disk intersections still contribute.
  float3 sky=escaped ? tr*stars(normalize(v))*1.1f : float3(0.f);
  return {half4(half3(min(sky,float3(30.f))),half(escaped ? 1.f : 0.f)),h1,h2out};
}
float3 bhSchwarzEmission(float4 h,float uT) {
    float rr=h.x;
    float angular=floor(h.z)/1023.f;
    float footprint=fract(h.z)*3.01f;
    float om=.7071f*pow(rr,-1.5f);
    BHDiskPattern plasma=bhDiskPattern(2.f*rr,h.y-om*uT,2.f*footprint,uT);
    float flux=bhThinDiskFlux(rr,3.f);
    float inten=flux*plasma.density*(.80f+.20f*smoothstep(.0f,.74f,angular));
    inten*=smoothstep(2.95f,2.95f+max(.55f,footprint),rr)*(1.f-smoothstep(9.f,15.f,rr));
    float T=1.43f*sqrt(sqrt(flux))*h.w*plasma.heat;
    return bhTemperature(T)*inten*pow(h.w,3.2f)*3.2f;
}
fragment float4 aphSchwarzShade(BHVertex in [[stage_in]],constant BHUniforms& u [[buffer(0)]],
                               texture2d<half,access::read> sky [[texture(0)]],
                               texture2d<float,access::read> disk1 [[texture(1)]],
                               texture2d<float,access::read> disk2 [[texture(2)]]) {
    uint2 pixel=uint2(in.position.xy);
    half4 background=sky.read(pixel);
    float3 color=float3(background.xyz);
    float4 a=disk1.read(pixel);
    if(a.x>0.f) {
        color+=bhSchwarzEmission(a,u.options.x);
        float4 b=disk2.read(pixel);
        if(b.x>0.f) color+=.42f*bhSchwarzEmission(b,u.options.x);
    }
    return float4(min(color,float3(30.f)),a.x>0.f ? 1.f : float(background.w)*.5f);
}

struct BHCompositeUniforms { float4 viewport; };
float bhLuminance(float3 c) { return dot(c,float3(.2126f,.7152f,.0722f)); }
fragment float4 aphBHComposite(BHVertex in [[stage_in]],
                                texture2d<float,access::sample> rays [[texture(0)]],
                                constant BHCompositeUniforms& u [[buffer(0)]]) {
    constexpr sampler linearSampler(coord::normalized,address::clamp_to_edge,filter::linear);
    float2 screen=2.f*in.position.xy/u.viewport.xy-1.f;
    float2 uv=.5f+.5f*bhScreenToRay(screen,u.viewport.z);
    float2 texel=1.f/float2(rays.get_width(),rays.get_height());
    float4 c0=rays.sample(linearSampler,uv);
    float4 left=rays.sample(linearSampler,uv+float2(-texel.x,0.f)*.8f);
    float4 right=rays.sample(linearSampler,uv+float2(texel.x,0.f)*.8f);
    float4 up=rays.sample(linearSampler,uv+float2(0.f,-texel.y)*.8f);
    float4 down=rays.sample(linearSampler,uv+float2(0.f,texel.y)*.8f);
    float4 lo=min(c0,min(min(left,right),min(up,down)));
    float4 hi=max(c0,max(max(left,right),max(up,down)));
    float3 c=c0.rgb;
    // Alpha identifies captured, escaping and disk-hit rays; use that
    // class to reconstruct the boundary tangent, not to light the shadow.
    // The extra taps run only where the finite ray grid resolves an edge.
    float classRange=hi.a-lo.a;
    bool classEdge=classRange>.085f;
    // A very bright folded image can have strong contrast while both sides
    // are disk hits. Reconstruct that edge too, but not isolated sky stars.
    bool diskEdge=false;
    if(!classEdge && c0.a>.80f) {
        float fluxRange=log2(1.f+max(0.f,bhLuminance(hi.rgb)))-log2(1.f+max(0.f,bhLuminance(lo.rgb)));
        diskEdge=fluxRange>.26f;
    }
    if(classEdge || diskEdge) {
        float2 gradient=float2(right.a-left.a,down.a-up.a);
        if(diskEdge) {
            gradient=float2(log2(1.f+max(0.f,bhLuminance(right.rgb)))-log2(1.f+max(0.f,bhLuminance(left.rgb))),
                            log2(1.f+max(0.f,bhLuminance(down.rgb)))-log2(1.f+max(0.f,bhLuminance(up.rgb))));
        }
        float strength=length(gradient);
        if(strength>.035f) {
            float2 tangent=float2(-gradient.y,gradient.x)*texel/strength;
            float diagonal=2.f*abs(gradient.x*gradient.y)/max(dot(gradient,gradient),.00001f);
            if(diagonal>.08f || diskEdge) {
                float3 innerA=rays.sample(linearSampler,uv-.46f*tangent).rgb;
                float3 innerB=rays.sample(linearSampler,uv+.46f*tangent).rgb;
                float3 outerA=rays.sample(linearSampler,uv-1.08f*tangent).rgb;
                float3 outerB=rays.sample(linearSampler,uv+1.08f*tangent).rgb;
                // Narrow, symmetric edge-directed kernel; never invent
                // highlights outside the local traced colour envelope.
                float3 along=clamp((innerA+innerB)*.34f+(outerA+outerB)*.16f,lo.rgb,hi.rgb);
                float weight=classEdge ? .22f+.48f*smoothstep(.08f,.82f,diagonal):.22f;
                c=mix(c,along,weight);
            }
        }
    } else if(c0.a>.80f) {
        float3 local=(left.rgb+right.rgb+up.rgb+down.rgb)*.25f;
        // A small within-disk microcontrast boost; never sharpen sky/shadow.
        c=clamp(c+.12f*(c-local),lo.rgb,hi.rgb);
    }
    float y=bhLuminance(c);
    // Compress peaks in linear light while retaining more of the original
    // orange/white Doppler contrast. This is display tonemapping only.
    float displayed=1.18f*y/(1.f+1.18f*y);
    c*=displayed/max(.00001f,y);
    float peak=max(c.x,max(c.y,c.z));
    float3 huePreserved=c/max(1.f,peak);
    c=mix(huePreserved,float3(displayed),smoothstep(.86f,1.8f,peak)*.25f);
    // The MTKView drawable is UNorm, not an sRGB attachment.
    c=pow(max(c,float3(0.f)),float3(1.f/2.16f));
    return float4(clamp(c,float3(0.f),float3(1.f)),1.f);
}
