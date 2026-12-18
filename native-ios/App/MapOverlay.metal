#include <metal_stdlib>
using namespace metal;

// Pixel coordinates from the same immutable projection as the drawn surfaces.
struct MapOverlayInstance {
    float4 ends;    // ax, ay, bx, by
    float4 color;
    float4 style;   // kind (0: segment, 1: disc, 2: ring, 3: glow), radius, stroke half width / glow spread, reserved
};
struct MapOverlayVarying {
    float4 position [[position]];
    float4 ends [[flat]];
    float4 color [[flat]];
    float4 style [[flat]];
};
constant float2 mapCorners[6] = {
    float2(0,0),float2(1,0),float2(0,1),float2(0,1),float2(1,0),float2(1,1)
};
vertex MapOverlayVarying aphMapGuideVertex(
    uint vid [[vertex_id]], uint iid [[instance_id]],
    const device MapOverlayInstance *items [[buffer(0)]],
    constant float2 &viewport [[buffer(1)]]) {
    MapOverlayInstance item=items[iid];
    float2 coord=mapCorners[vid],pixel;
    if(item.style.x<.5f) {
        float2 along=item.ends.zw-item.ends.xy;
        along*=rsqrt(max(dot(along,along),1e-10f));
        float2 normal=float2(-along.y,along.x);
        // The edges of the strip meet at the segment endpoints.
        pixel=mix(item.ends.xy,item.ends.zw,coord.x)+normal*(2*coord.y-1)*(item.style.z+1);
    } else {
        pixel=item.ends.xy+(2*coord-1)*(item.style.y+item.style.z+1);
    }
    float2 clip=pixel/viewport*float2(2,-2)+float2(-1,1);
    return {float4(clip,0,1),item.ends,item.color,item.style};
}
static float4 aphMapGuideColor(MapOverlayVarying in) {
    float2 d=in.position.xy-in.ends.xy;
    if(in.style.x>2.5f) {
        float distance=length(d);
        float radius=max(in.style.y,1.0f),spread=max(in.style.z,1.0f);
        float inside=1.0f-0.68f*smoothstep(0.0f,radius,distance);
        float outside=1.0f-smoothstep(radius,radius+spread,distance);
        return float4(in.color.rgb,in.color.a*inside*outside);
    }
    float distanceToEdge;
    if(in.style.x<.5f) {
        float2 line=in.ends.zw-in.ends.xy;
        line*=rsqrt(max(dot(line,line),1e-10f));
        distanceToEdge=abs(dot(d,float2(-line.y,line.x)))-in.style.z;
    } else if(in.style.x<1.5f) {
        distanceToEdge=length(d)-in.style.y;
    } else {
        distanceToEdge=abs(length(d)-in.style.y)-in.style.z;
    }
    return float4(in.color.rgb,in.color.a*(1-smoothstep(-.65f,.65f,distanceToEdge)));
}

fragment float4 aphMapGuideFragment(MapOverlayVarying in [[stage_in]]) {
    return aphMapGuideColor(in);
}
fragment float4 aphMapGuideFragmentEDR(MapOverlayVarying in [[stage_in]]) {
    float4 color=aphMapGuideColor(in);
    float3 c=clamp(color.rgb,0.0f,1.0f);
    color.rgb=select(c/12.92f,pow((c+.055f)/1.055f,float3(2.4f)),c>.04045f);
    return color;
}

struct MapCaptionVarying {
    float4 position [[position]];
    float2 uv;
};
vertex MapCaptionVarying aphMapCaptionVertex(uint vid [[vertex_id]],
                                             constant float4 &rect [[buffer(0)]],
                                             constant float2 &viewport [[buffer(1)]]) {
    float2 uv=mapCorners[vid];
    float2 clip=(rect.xy+rect.zw*uv)/viewport*float2(2,-2)+float2(-1,1);
    return {float4(clip,0,1),uv};
}
fragment float4 aphMapCaptionFragment(MapCaptionVarying in [[stage_in]],
                                      texture2d<float> glyph [[texture(0)]],
                                      constant float &opacity [[buffer(0)]]) {
    constexpr sampler s(coord::normalized,address::clamp_to_edge,filter::linear);
    return float4(1,1,1,glyph.sample(s,in.uv).r*opacity);
}
