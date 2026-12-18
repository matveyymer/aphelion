#include <metal_stdlib>
using namespace metal;

// Layout shared with SceneParticle on the CPU and the galaxy compute integrator below.
struct CosmicParticle { float3 position; float3 color; float alpha; float size; };
struct CosmicCamera { float4 eye,right,up,forward,viewport; };
struct CosmicBillboard {
    float4 position [[position]];
    float2 offsetPx;
    float radiusPx;
    float4 color;
};

// Explicit instanced geometry instead of hardware points. It lets subpixel stars
// keep their energy and puts both Gaussian halos and tight stellar cores on the
// same native pixel grid, without forcing a 2.6 px minimum sprite.
vertex CosmicBillboard aphCosmicVertex(uint v [[vertex_id]], uint id [[instance_id]],
                         device const CosmicParticle* p [[buffer(0)]],
                         constant CosmicCamera& c [[buffer(1)]]) {
    const float2 corners[6]={float2(-1,-1),float2(1,-1),float2(-1,1),
                             float2(-1,1),float2(1,-1),float2(1,1)};
    float3 delta=p[id].position-c.eye.xyz;
    const float z=dot(delta,c.forward.xyz);
    if(z<=0.035f) return {float4(3,3,0,1),float2(0),1,float4(0)};
    const float focal=c.viewport.z;
    const float radius=clamp(p[id].size*focal/z,0.08f,112.0f);
    const float2 px=corners[v]*(radius+1.25f);
    const float2 centre=float2(dot(delta,c.right.xyz),dot(delta,c.up.xyz))*focal;
    const float2 clip=(centre+px*z)*(2.0f/c.viewport.xy);
    return {float4(clip,0,z),px,radius,float4(max(float3(0),p[id].color),max(0.0f,p[id].alpha))};
}

fragment half4 aphCosmicFragment(CosmicBillboard in [[stage_in]]) {
    const float r=in.radiusPx;
    const float r2=dot(in.offsetPx,in.offsetPx);
    const float sigma2=r*r*0.16f;
    const float filtered=sigma2+0.20f;
    // Approximate the pixel box by a Gaussian; preserve integrated brightness
    // instead of promoting every faint subpixel particle into a bright square.
    const float coverage=(sigma2/filtered)*exp(-0.5f*r2/filtered);
    const float edge=1.0f-smoothstep(max(0.18f,r*0.82f),r+1.05f,sqrt(r2));
    return half4(half3(in.color.xyz*(coverage*edge*in.color.w)),0.0h);
}

struct CosmicDisplayVertex { float4 position [[position]]; };
vertex CosmicDisplayVertex aphCosmicDisplayVertex(uint v [[vertex_id]]) {
    const float2 tri[3]={float2(-1,-1),float2(3,-1),float2(-1,3)};
    return {float4(tri[v],0,1)};
}

// Post-process parameters shared by every cosmic scene (mirrored by CosmicPost in Swift).
struct CosmicPost {
    float4 right,up,forward; // camera basis in xyz
    float4 view;             // width px, height px, focal px, exposure
    float4 style;            // background star amount, bloom, reserved, reserved
};

float cosmicHash(float3 p) {
    p=fract(p*0.3183099f+float3(.1f,.2f,.3f));
    p*=17.f;
    return fract(p.x*p.y*p.z*(p.x+p.y+p.z));
}
float cosmicHash2(float2 p) { return fract(sin(dot(p,float2(12.9898f,78.233f)))*43758.5453f); }

// Fixed celestial sphere: stars are hashed on the view direction, so they rotate with the
// camera instead of sliding on the screen.
float3 cosmicStars(float3 d,float amount) {
    float3 c=float3(0.f);
    if(amount<=0.f) return c;
    for(int L=0;L<3;L++){
        float3 q=d*(70.f+85.f*float(L));
        float3 id=floor(q);
        float3 f=fract(q)-.5f;
        float h=cosmicHash(id+float(L)*11.f);
        if(h>.985f){
            float3 off=float3(cosmicHash(id+1.3f),cosmicHash(id+2.7f),cosmicHash(id+4.1f))-.5f;
            float m=length(f-off*.6f);
            float s=(1.f-smoothstep(0.f,.16f,m))*(.25f+.75f*cosmicHash(id+9.f));
            float3 tn=mix(float3(1.f,.76f,.58f),float3(.66f,.80f,1.f),cosmicHash(id+5.5f));
            c+=s*tn*(1.f+2.5f*step(.997f,h));
        }
    }
    return c*amount*.55f;
}

fragment half4 aphCosmicDisplay(CosmicDisplayVertex in [[stage_in]],
                               texture2d<float,access::sample> radiance [[texture(0)]],
                               constant CosmicPost& u [[buffer(0)]]) {
    constexpr sampler smp(coord::normalized,address::clamp_to_edge,filter::linear);
    const float2 wh=max(u.view.xy,float2(1.f));
    const float2 px=in.position.xy;
    const float2 uv=px/wh;
    float3 col=radiance.sample(smp,uv).rgb;
    const float2 sp=float2(px.x-.5f*wh.x,.5f*wh.y-px.y)/u.view.z;
    const float3 dir=normalize(u.forward.xyz+sp.x*u.right.xyz+sp.y*u.up.xyz);
    const float lum0=dot(col,float3(.2126f,.7152f,.0722f));
    col+=cosmicStars(dir,u.style.x)/(1.f+5.f*lum0);
    // Cheap two-ring bloom on bright energy only.
    const float bloomK=u.style.y;
    if(bloomK>0.f) {
        const float2 texel=1.f/wh;
        const float2 dirs[8]={float2(1,0),float2(.7071f,.7071f),float2(0,1),float2(-.7071f,.7071f),
                              float2(-1,0),float2(-.7071f,-.7071f),float2(0,-1),float2(.7071f,-.7071f)};
        float3 near3=float3(0.f),far3=float3(0.f);
        for(int i=0;i<8;i++){
            near3+=max(radiance.sample(smp,uv+dirs[i]*texel*5.f).rgb-.30f,float3(0.f));
            far3+=max(radiance.sample(smp,uv+dirs[i]*texel*16.f).rgb-.30f,float3(0.f));
        }
        col+=bloomK*(near3*.5f+far3*.5f)*.125f*.55f;
    }
    const float3 linear=col*u.view.w;
    const float peak=max(linear.r,max(linear.g,linear.b));
    // Roll bright overlaps off together to preserve colour and avoid flat clipped patches.
    float3 compressed=linear/(1.f+peak);
    const float l=dot(compressed,float3(.2126f,.7152f,.0722f));
    compressed=max(float3(0.f),mix(float3(l),compressed,1.12f));
    float3 display=select(12.92f*compressed,1.055f*pow(compressed,float3(1.0f/2.4f))-0.055f,
                          compressed>0.0031308f);
    const float2 v=(px/wh-.5f)*1.5f;
    display*=1.f-.26f*dot(v,v);
    display+=(cosmicHash2(px)-.5f)/255.f;
    return half4(half3(clamp(display,float3(0.f),float3(1.f))),1.0h);
}

// Original v205 GAL_VS transform-feedback equations, translated to Metal Compute.
// Positions and velocities are per-star independent (test bodies).
struct GalaxyStep { float h; uint count; uint steps; uint unused; };
float3 aphGalaxyForce(float3 p,constant float4* c) {
    float3 a=float3(0);
    for(uint j=0;j<2;j++){
        float3 d=p-c[j].xyz;
        float s2=dot(d,d),q=s2+0.1225f,m=c[j].w;
        float k=m/(q*sqrt(q))+0.34f*m/((s2+2.56f)*(1.0f+s2/49.0f));
        a-=d*k;
    }
    return a;
}
kernel void aphGalaxyStep(device CosmicParticle* particles [[buffer(0)]],
                          device float4* velocities [[buffer(1)]],
                          constant float4* cores [[buffer(2)]],
                          constant GalaxyStep& u [[buffer(3)]],
                          uint id [[thread_position_in_grid]]) {
    if(id>=u.count) return;
    const float w1=1.3512071919596578f,w0=-1.7024143839193153f;
    float3 p=particles[id].position,v=velocities[id].xyz;
    float h=u.h;
    for(uint s=0;s<u.steps;s++){
        uint b=s*6;
        p+=v*(w1*0.5f*h); v+=aphGalaxyForce(p,cores+b)*(w1*h);
        p+=v*((w0+w1)*0.5f*h); v+=aphGalaxyForce(p,cores+b+2)*(w0*h);
        p+=v*((w0+w1)*0.5f*h); v+=aphGalaxyForce(p,cores+b+4)*(w1*h);
        p+=v*(w1*0.5f*h);
    }
    particles[id].position=p;
    velocities[id]=float4(v,0);
}
