#include <metal_stdlib>
using namespace metal;

struct BangScreenPoint { float4 position [[position]]; };
struct BangScreenUniforms {
    float4 layers; // flash, radius, hot plasma, false-color microwave background
    float4 viewport; // width, height, yaw, pitch
    float4 timeline; // epoch
};

vertex BangScreenPoint aphBangScreenVertex(uint id [[vertex_id]]) {
    float2 xy = id == 0 ? float2(-1,-1) : (id == 1 ? float2(3,-1) : float2(-1,3));
    return {float4(xy,0,1)};
}

// Lightweight value noise on the unit sky. Rotation samples the same field
// from another direction; it does not slide a 2D texture across the screen.
static float aphBangSkyHash(float3 p) {
    p=fract(p*float3(0.1031f,0.11369f,0.13787f));
    p+=dot(p,p.yzx+19.19f);
    return fract((p.x+p.y)*p.z);
}
static float aphBangSkyNoise(float3 p) {
    float3 i=floor(p), w=fract(p);
    w=w*w*(3.0f-2.0f*w);
    float x00=mix(aphBangSkyHash(i),aphBangSkyHash(i+float3(1,0,0)),w.x);
    float x10=mix(aphBangSkyHash(i+float3(0,1,0)),aphBangSkyHash(i+float3(1,1,0)),w.x);
    float x01=mix(aphBangSkyHash(i+float3(0,0,1)),aphBangSkyHash(i+float3(1,0,1)),w.x);
    float x11=mix(aphBangSkyHash(i+float3(0,1,1)),aphBangSkyHash(i+float3(1,1,1)),w.x);
    return mix(mix(x00,x10,w.y),mix(x01,x11,w.y),w.z);
}
static float3 aphBangSkyDirection(float2 p,float yaw,float pitch) {
    float3 ray=normalize(float3(1.20f*p.x,-1.20f*p.y,1));
    float cp=cos(pitch),sp=sin(pitch),cy=cos(yaw),sy=sin(yaw);
    float y=ray.y*cp-ray.z*sp,z=ray.y*sp+ray.z*cp;
    return float3(ray.x*cy+z*sy,y,-ray.x*sy+z*cy);
}

fragment float4 aphBangScreenFragment(BangScreenPoint in [[stage_in]],
                                      constant BangScreenUniforms& u [[buffer(0)]]) {
    float2 wh=max(u.viewport.xy,float2(1));
    float2 p=(in.position.xy-wh*0.5f)/min(wh.x,wh.y);
    float t=u.timeline.x;
    // Backgrounds are centred glows, not full-screen wallpapers that swap behind the structure.
    float vig=exp(-3.2f*dot(p,p));
    float3 rgb=float3(0);
    if(u.layers.x>0.0f) {
        // Circular in physical pixels, independent of the camera and aspect ratio.
        // This purely theatrical light never creates a body, shell or scattering rings.
        float q=dot(p,p)/max(0.00003f,u.layers.y*u.layers.y);
        float envelope=0.77f*exp(-4.7f*q)+0.23f*exp(-1.35f*q);
        rgb+=u.layers.x*envelope*float3(1.0f,0.91f,0.82f);
    }
    if(u.layers.z>0.0f) {
        // A continuous patch of luminous plasma, with no finite supporting volume.
        // A little angular drift reinforces increasing separation without a center.
        float stretch=0.84f+0.40f*smoothstep(1.3f,2.1f,t);
        float2 q=(p+float2(0.065f*u.viewport.z,0.06f*u.viewport.w))/stretch;
        float swirl=sin(dot(q,float2(10.3f,6.4f))+0.78f*t);
        float folds=sin(dot(q,float2(-16.7f,21.2f))+0.82f*swirl-1.15f*t);
        float grain=cos(dot(q,float2(42.2f,38.1f))+1.3f*folds-2.5f*t);
        float value=0.52f+0.25f*swirl+0.13f*folds+0.05f*grain;
        float cool=smoothstep(1.55f,3.78f,t);
        float3 color=mix(float3(0.56f,0.38f,0.87f),float3(0.95f,0.26f,0.11f),cool);
        rgb+=0.55f*vig*u.layers.z*(0.036f+0.35f*value*value)*color;
    }
    if(u.layers.w>0.0f) {
        // A false-colour temperature map, not a Planck/WMAP capture. The field
        // is static during the brief transition; no light pulse or shell is implied.
        float3 sky=aphBangSkyDirection(p,u.viewport.z,u.viewport.w);
        float broad=aphBangSkyNoise(8.2f*sky+float3(3.4f,9.1f,15.6f));
        float medium=aphBangSkyNoise(19.7f*sky+float3(11.3f,4.2f,7.8f));
        float grains=aphBangSkyNoise(44.1f*sky+float3(1.7f,8.2f,21.3f));
        float f=clamp(0.5f+(0.59f*broad+0.32f*medium+0.09f*grains-0.5f)*1.40f,0.0f,1.0f);
        float3 cool=float3(0.050f,0.17f,0.58f), warm=float3(0.80f,0.27f,0.053f);
        float3 neutral=float3(0.22f,0.22f,0.24f);
        float3 color=f<0.5f ? mix(cool,neutral,2.0f*f) : mix(neutral,warm,2.0f*f-1.0f);
        rgb+=u.layers.w*(0.30f+0.40f*abs(f-0.5f))*color;
    }
    return float4(max(rgb,float3(0)),0);
}
