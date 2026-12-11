#include <metal_stdlib>
using namespace metal;
struct CosmicParticle { float3 position; float3 color; float alpha; float size; };
struct CosmicCamera { float4 eye,right,up,forward,viewport; };
struct CosmicVertex { float4 position [[position]]; float size [[point_size]]; float4 color; };
vertex CosmicVertex aphCosmicVertex(uint id [[vertex_id]],constant CosmicParticle* p [[buffer(0)]],constant CosmicCamera& c [[buffer(1)]]) {
    float3 delta=p[id].position-c.eye.xyz;
    float z=dot(delta,c.forward.xyz), x=dot(delta,c.right.xyz), y=dot(delta,c.up.xyz);
    float focal=c.viewport.z;
    float4 pos=float4(x*focal/c.viewport.x*2,y*focal/c.viewport.y*2,0,max(z,.001f));
    if(z<=.01f) pos=float4(4,4,0,1);
    float size=clamp(p[id].size*focal/max(z,.01f)*2,1.0f,128.0f);
    return {pos,size,float4(p[id].color,p[id].alpha)};
}
fragment float4 aphCosmicFragment(CosmicVertex in [[stage_in]],float2 uv [[point_coord]]) {
    float2 d=uv*2-1;float r=dot(d,d);
    if(r>=1) discard_fragment();
    float a=exp(-3.5f*r)*(1-smoothstep(.5f,1.0f,r))*max(0.0f,in.color.w);
    return float4(in.color.xyz*a,a);
}
