#include <metal_stdlib>
using namespace metal;
struct CosmicParticle { float3 position; float3 color; float alpha; float size; };
struct CosmicCamera { float4 eye,right,up,forward,viewport; };
struct CosmicVertex { float4 position [[position]]; float size [[point_size]]; float4 color; };
vertex CosmicVertex aphCosmicVertex(uint id [[vertex_id]],device const CosmicParticle* p [[buffer(0)]],constant CosmicCamera& c [[buffer(1)]]) {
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
