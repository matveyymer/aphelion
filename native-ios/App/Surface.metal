#include <metal_stdlib>
using namespace metal;

struct SurfaceUniforms {
    float4 axis;
    float4 light;
    float4 color;
    float4 options;
    float4 viewport;
    float4 atmosphere,shape,source,occluder0,occluder1,occluder2,occluder3;
};
struct SurfaceVertex { float4 position [[position]]; };
vertex SurfaceVertex aphSurfaceVertex(uint vid [[vertex_id]]) {
    const float2 p[3] = {float2(-1,-1),float2(3,-1),float2(-1,3)};
    return {float4(p[vid],0,1)};
}
float aphHash(float3 p) {
    p = fract(p*0.3183099f+0.1f)*17.0f;
    return fract(p.x*p.y*p.z*(p.x+p.y+p.z));
}
float aphNoise(float3 p) {
    float3 i=floor(p),f=fract(p); f=f*f*(3.0f-2.0f*f);
    return mix(mix(mix(aphHash(i),aphHash(i+float3(1,0,0)),f.x),mix(aphHash(i+float3(0,1,0)),aphHash(i+float3(1,1,0)),f.x),f.y),
               mix(mix(aphHash(i+float3(0,0,1)),aphHash(i+float3(1,0,1)),f.x),mix(aphHash(i+float3(0,1,1)),aphHash(i+float3(1,1,1)),f.x),f.y),f.z);
}
float aphFBM(float3 p) {
    float s=0,amp=.5f,total=0;
    for(int i=0;i<6;i++){s+=amp*aphNoise(p);total+=amp;amp*=.5f;p=p*2.03f+float3(1.7,9.2,3.1);}
    return s/total;
}
float aphBlocked(float a,float b,float d) {
    if(a<=0 || b<=0 || d>=a+b) return 0;
    if(d<=abs(a-b)) return min(1.0f,b*b/(a*a));
    // Scale by the stellar angular radius to retain precision for distant stars.
    b/=a;d/=a;a=1.0f;
    float bb=b*b,dd=d*d;
    float x=acos(clamp((dd+1.0f-bb)/(2.0f*d),-1.0f,1.0f));
    float y=acos(clamp((dd+bb-1.0f)/(2.0f*d*b),-1.0f,1.0f));
    return clamp((x+bb*y-0.5f*sqrt(max(0.0f,(-d+1.0f+b)*(d+1.0f-b)*(d-1.0f+b)*(d+1.0f+b))))/3.14159265359f,0.0f,1.0f);
}
float aphShadow(float3 point,constant SurfaceUniforms& u) {
    if(u.source.w<=0) return 1.0f;
    float3 star=u.source.xyz-point;
    float sd=length(star);
    if(sd<=u.source.w) return 1.0f;
    float3 l=star/sd;
    float sa=asin(clamp(u.source.w/sd,0.0f,1.0f)),light=1.0f;
    float4 blockers[4]={u.occluder0,u.occluder1,u.occluder2,u.occluder3};
    for(int i=0;i<4;i++){
        if(blockers[i].w<=0) continue;
        float3 v=blockers[i].xyz-point;float d=length(v);
        if(d>=sd || d<=blockers[i].w || dot(v,l)<=0) continue;
        float3 n=v/d;
        float sep=atan2(length(cross(n,l)),dot(n,l));
        float ba=asin(clamp(blockers[i].w/d,0.0f,1.0f));
        light*=1.0f-aphBlocked(sa,ba,sep);
    }
    return light;
}
fragment float4 aphSurfaceFragment(SurfaceVertex in [[stage_in]],constant SurfaceUniforms& u [[buffer(0)]],texture2d<float> map [[texture(0)]]) {
    constexpr sampler tex(coord::normalized,s_address::repeat,t_address::clamp_to_edge,filter::linear,mip_filter::linear);
    const float pi = 3.14159265359f;
    bool mapMode = u.options.z > 0.0f;
    float radius=mapMode?u.options.z:min(u.viewport.x,u.viewport.y)*0.31f;
    float2 center=mapMode?u.viewport.zw:u.viewport.xy*.5f;
    float2 q=(in.position.xy-center)/max(radius,1.0f);
    q.y=-q.y;
    float b=length(q);
    float3 axis=normalize(u.axis.xyz);
    if(u.options.x>0.5f) {
        // Beloborodov light-bending approximation and illustrative radio cones.
        bool radio=u.options.y>0.5f;
        float compactness=radio?.36f:.34f, apparent=rsqrt(1.0f-compactness);
        float disc=1.0f-smoothstep(apparent-.008f,apparent+.008f,b);
        float ca=sqrt(max(0.0f,1.0f-pow(min(b/apparent,1.0f),2.0f)));
        float cp=clamp(1.0f-(1.0f-ca)/(1.0f-compactness),-1.0f,1.0f);
        float sp=sqrt(max(0.0f,1.0f-cp*cp));
        float3 n=float3(b>1e-5f?sp*q/b:float2(0),cp);
        float m=clamp(dot(n,axis),-1.0f,1.0f),spot=radio?.10f:.40f;
        float hot=(radio?.74f:.17f)*(exp((m-1.0f)/(spot*spot))+.68f*exp((-m-1.0f)/(spot*spot)));
        float limb=.42f+.58f*pow(ca,radio?.54f:.62f);
        float3 surface=((radio?float3(.72,.84,1.04):float3(.69,.77,.91))+hot*(radio?float3(.94,.98,1):float3(1,.83,.62)))*limb;
        float3 rgb=disc*surface/(1.0f+.17f*surface);
        if(radio && b<7.0f) {
            float halfZ=sqrt(max(0.0f,49.0f-b*b));
            for(int i=0;i<36;i++){
                float t=-1.0f+(float(i)+.5f)/18.0f;
                float z=halfZ*t*(.24f+.76f*abs(t)),dz=halfZ/18.0f*(.24f+1.52f*abs(t));
                float3 p=float3(q,z);float r=length(p);if(r<1.01f)continue;
                float d=clamp(dot(p/r,axis),-1.0f,1.0f);
                float a=sqrt(max(0.0f,1.0f-d*d));
                float fade=smoothstep(1.015f,1.5f,r)*(1.0f-smoothstep(3.78f,7.0f,r));
                float g=exp(-.5f*pow(a/.059f,2.0f));
                rgb+=float3(.31,.51,.82)*g*fade*dz/(.46f+.42f*r*r)*(z<0?1.0f-disc:1.0f);
            }
        }
        if(mapMode && b>apparent && max(rgb.r,max(rgb.g,rgb.b))<.002f) discard_fragment();
        return float4(clamp(rgb,0.0f,1.0f),1);
    }
    float2 originalQ=q;
    float ce=cos(u.shape.y),se=sin(u.shape.y);
    if(u.shape.x>1.001f || u.shape.z>0){
        float2 p=float2(ce*q.x+se*q.y,-se*q.x+ce*q.y);
        if(u.shape.z>0) p.x/=u.shape.z;
        else p=float2(p.x/u.shape.x,p.y*u.shape.x);
        q=float2(ce*p.x-se*p.y,se*p.x+ce*p.y);
        b=length(q);
    }
    if(u.options.w>0.5f) {
        // A planar ring viewed at the actual projected axial orientation.
        float az=axis.z;
        if(abs(az)>.015f){
            float z=-dot(axis.xy,originalQ)/az;
            float r=length(float3(originalQ,z));
            if(r>1.18f && r<2.15f && (b>=1.0f || z>sqrt(max(0.0f,1.0f-b*b)))) {
                float stripe=.45f+.35f*sin(r*83.0f)+.12f*sin(r*211.0f);
                float gap=1.0f-.95f*exp(-pow((r-1.78f)/.025f,2.0f));
                float3 ringPoint=float3(originalQ,z);
                float3 l=normalize(u.light.xyz);
                float along=dot(-ringPoint,l);
                float3 offset=ringPoint+along*l;
                float shade=(along>0 && dot(offset,offset)<1.0f)?0.12f:1.0f;
                return float4(float3(.78,.68,.48)*max(0.0f,stripe)*gap*shade,1);
            }
        }
    }
    if(b>=1.0f) {
        if(u.atmosphere.w>0.0f && b<1.0f+u.atmosphere.w) {
            float h=(b-1.0f)/u.atmosphere.w;
            float3 l=normalize(u.light.xyz);
            float2 d=q/b,dir=normalize(l.xy+float2(1e-4f));
            float sun=smoothstep(-.45f,.85f,dot(d,dir)*clamp(length(l.xy)*1.7f,0.0f,1.0f));
            float I=pow(1.0f-h,1.7f)*exp(-h*.9f)*(.3f+.7f*sun)*1.6f;
            return float4(u.atmosphere.xyz*I*aphShadow(float3(originalQ,0),u),1);
        }
        float halo=u.light.w>0.5f?.12f*exp(-12.0f*(b-1.0f)):0.0f;
        if(mapMode) discard_fragment();
        return float4(u.color.xyz*halo,1);
    }
    float3 n=float3(q,sqrt(max(0.0f,1.0f-b*b)));
    float3 reference=abs(axis.z)>.99f?float3(0,1,0):float3(0,0,1);
    float3 east=normalize(cross(axis,reference)),meridian=cross(east,axis);
    float longitude=atan2(dot(n,east),dot(n,meridian))-u.axis.w;
    float latitude=asin(clamp(dot(n,axis),-1.0f,1.0f));
    float2 uv=float2(fract(longitude/(2.0f*pi)+.5f),.5f-latitude/pi);
    float3 albedo=u.color.xyz;
    if(u.color.w>.5f) albedo=map.sample(tex,uv).rgb;
    else albedo*=.60f+.65f*aphFBM(n*18.0f);
    float illumination=u.light.w>0.5f?1.0f:max(0.0f,dot(n,normalize(u.light.xyz)));
    float shadow=aphShadow(float3(originalQ,n.z),u);
    float3 rgb=albedo*(u.light.w>0.5f?(.55f+.45f*n.z):(.025f+.975f*illumination*shadow));
    if(u.atmosphere.w>0.0f) rgb+=u.atmosphere.xyz*pow(1.0f-n.z,3.0f)*illumination*shadow*.24f;
    return float4(rgb,1);
}
