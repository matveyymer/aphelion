#include <metal_stdlib>
using namespace metal;

struct AphAccretionUniforms {
    float4 viewport, right, up, view, aim, primary, donor, disk;
};
static float3 aphAccBase(float2 pixel, constant AphAccretionUniforms& u) {
    float2 q=(pixel-u.viewport.xy*.5f)/u.viewport.z;
    return u.aim.xyz+q.x*u.right.xyz-q.y*u.up.xyz;
}
static float aphAccSphereFront(float3 ray, float3 direction, float4 star) {
    float3 d=star.xyz-ray;
    float t=dot(d,direction);
    float3 limb=d-t*direction;
    float discriminant=star.w*star.w-dot(limb,limb);
    return discriminant>0.f ? t+sqrt(discriminant):-10.f;
}
static float aphAccBlock(float3 ray, constant AphAccretionUniforms& u) {
    return max(aphAccSphereFront(ray,u.view.xyz,u.primary),
               aphAccSphereFront(ray,u.view.xyz,u.donor));
}

// Orthographic rays through a warm, rotating gas slab. Rendered only in the
// V3101 card; the map never binds this pipeline.
struct AphAccDiskVertex {float4 position [[position]];};

vertex AphAccDiskVertex aphAccretionDiskVertex(uint id [[vertex_id]]) {
    const float2 p[3]={float2(-1,-1),float2(3,-1),float2(-1,3)};
    return {float4(p[id],0,1)};
}

fragment float4 aphAccretionDisk(AphAccDiskVertex in [[stage_in]],
                                constant AphAccretionUniforms& u [[buffer(0)]]) {
    float3 ray=aphAccBase(in.position.xy,u);
    float3 v=u.view.xyz;
    float h=u.disk.z;
    float far=(-h-ray.z)/v.z;
    float near=(h-ray.z)/v.z;
    far=max(far,aphAccBlock(ray,u));
    if (near<=far) discard_fragment();
    float step=(near-far)/16.f;
    float3 radiance=0;
    float opacity=0;
    for (uint i=0; i<16; ++i) {
        float3 q=ray+v*(far+(float(i)+.5f)*step)-u.primary.xyz;
        float rr=length(q.xy);
        float edge=smoothstep(u.disk.x,u.disk.x+.024f,rr)
                  *(1.f-smoothstep(.92f*u.disk.y,u.disk.y+.015f,rr));
        if (edge<=0.f) continue;
        float x=clamp(rr/u.disk.y,0.f,1.f);
        float phi=atan2(q.y,q.x);
        float shear=u.viewport.w*(.72f+.45f/pow(x+.25f,1.3f));
        float lane=sin(9.f*phi-62.f*x+shear+.65f*sin(12.f*phi+55.f*x-shear));
        float filaments=.68f+.20f*lane+.12f*sin(106.f*x+7.f*phi-.66f*shear);
        float vertical=q.z/(.009f+.039f*x);
        float density=edge*exp(-vertical*vertical)*filaments;
        float impact=exp(-15.f*(1.f-cos(phi-u.disk.w+1.2f*(.97f-x))))
                    *exp(-14.f*abs(x-.95f));
        float heat=pow(1.f-x,.65f);
        float3 blue=float3(.13f,.49f,1.00f);
        float3 core=float3(.87f,.94f,1.00f);
        float3 shock=float3(1.00f,.56f,.22f);
        float3 tint=mix(blue,core,heat)*(.48f+.48f*heat)+.65f*impact*shock;
        float a=1.f-exp(-density*step*(19.f+16.f*heat));
        radiance=tint*a+radiance*(1.f-a);
        opacity=a+opacity*(1.f-a);
    }
    return float4(clamp(radiance,0.f,1.f),opacity);
}

static float aphAccHash(float x) { return fract(sin(x*71.13f+81.39f)*43758.54f); }

struct AphAccParticleVertex {
    float4 position [[position]];
    float2 uv;
    float4 light;
    float depth;
};

vertex AphAccParticleVertex aphAccretionParticle(uint vertexID [[vertex_id]],uint id [[instance_id]],
                                                 constant AphAccretionUniforms& u [[buffer(0)]],
                                                 constant float4* track [[buffer(1)]]) {
    const float2 quad[6]={float2(-1,-1),float2(1,-1),float2(-1,1),float2(-1,1),float2(1,-1),float2(1,1)};
    float s=float(id);
    float t=fract(aphAccHash(s)+u.viewport.w*(.37f+.15f*aphAccHash(s+16.f)));
    float x=t*63.f;
    uint i=min(62u,uint(x));
    float3 p=mix(track[i].xyz,track[i+1].xyz,x-float(i));
    float theta=6.2831853f*aphAccHash(s+42.f)+4.f*t;
    float spread=(.014f+.013f*t)*sqrt(aphAccHash(s+32.f));
    p+=float3(0,cos(theta)*spread,sin(theta)*spread*.70f);
    float3 delta=p-u.aim.xyz;
    float2 worldOnScreen=float2(dot(delta,u.right.xyz),-dot(delta,u.up.xyz));
    float radius=max(1.4f,(.006f+.016f*aphAccHash(s+18.f))*u.viewport.z);
    float2 xy=u.viewport.xy*.5f+worldOnScreen*u.viewport.z+radius*quad[vertexID];
    float2 ndc=xy/u.viewport.xy*float2(2,-2)+float2(-1,1);
    float fade=smoothstep(0.f,.09f,t)*(1.f-smoothstep(.92f,1.f,t));
    float3 tint=mix(float3(1.f,.47f,.2f),float3(.45f,.73f,1.f),smoothstep(.2f,.9f,t));
    AphAccParticleVertex out;
    out.position=float4(ndc,0,1);out.uv=quad[vertexID];
    out.light=float4(tint,(.018f+.07f*aphAccHash(s+91.f))*fade);
    out.depth=dot(delta,u.view.xyz);
    return out;
}

fragment float4 aphAccretionParticleLight(AphAccParticleVertex in [[stage_in]],
                                          constant AphAccretionUniforms& u [[buffer(0)]]) {
    if (in.depth<aphAccBlock(aphAccBase(in.position.xy,u),u)) discard_fragment();
    float q=dot(in.uv,in.uv);
    if (q>1.f) discard_fragment();
    return float4(in.light.xyz*(exp(-4.f*q)*(1.f-q))*in.light.w,0);
}
