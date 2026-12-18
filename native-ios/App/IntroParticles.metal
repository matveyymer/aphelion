#include <metal_stdlib>
using namespace metal;

// Keep in sync with IntroParticle and IntroFrame in IntroView.swift. Units are view points.
struct IntroParticle {
    float4 geometry; // target x/y and origin x/y (motes: x/y and speed)
    float4 motion;   // start delay, phase, radius and isMote
};
struct IntroFrame {
    float4 surface; // width, height, wordmark width and elapsed seconds
    float4 motion;  // gather duration, dissolve, sweep x and particle radius scale
};
struct IntroVertex {
    float4 position [[position]];
    float2 local; // unit-radius disc centered on this point
    float4 colorMotion [[flat]]; // base alpha, sweep weight, isMote, halo flag
};

vertex IntroVertex aphelionIntroVertex(uint vertexID [[vertex_id]], uint instanceID [[instance_id]],
                                      const device IntroParticle *points [[buffer(0)]],
                                      constant IntroFrame &frame [[buffer(1)]]) {
    constexpr float2 corners[] = {float2(-1, -1), float2(1, -1), float2(-1, 1), float2(1, 1)};
    const IntroParticle p = points[instanceID];
    const float2 viewSize = frame.surface.xy;
    const float wordWidth = frame.surface.z;
    const float t = frame.surface.w;
    const float dissolve = frame.motion.y;
    const float radius = p.motion.z * frame.motion.w * (p.motion.w > 0.5 ? 0.9 : 0.85);

    float2 center;
    float alpha;
    float sweep = 0.0;
    if (p.motion.w > 0.5) {
        center = float2(p.geometry.x, fract(p.geometry.y - p.geometry.z * t * 0.32)) * viewSize;
        alpha = 0.28 * (1.0 - dissolve);
    } else {
        const float x = clamp((t - p.motion.x) / frame.motion.x, 0.0, 1.0);
        const float gather = x*x*x*(x*(x*6.0-15.0)+10.0);
        const float2 wordSize = float2(wordWidth, wordWidth * 0.25);
        const float2 target = (viewSize - wordSize) * 0.5 + p.geometry.xy * wordSize;
        center = mix(p.geometry.zw * viewSize, target, gather);
        const float remaining = 1.0 - gather;
        center.x += sin(remaining * 6.0 + p.motion.y * 6.28) * remaining * 16.0 * frame.motion.w;
        center.y -= dissolve * viewSize.y * (0.3 + p.motion.y * 0.5);
        alpha = (0.12 + 0.88 * min(1.0, gather * 1.25)) * (1.0 - dissolve);
        const float distanceToSweep = abs(p.geometry.x - frame.motion.z);
        sweep = (1.0 - smoothstep(0.0, 0.15, distanceToSweep)) * smoothstep(0.9, 1.0, gather);
    }

    const float extent = sweep > 0.0 ? (p.motion.y > 0.7 ? 4.2 : 1.9) : 1.0;
    const float2 local = corners[vertexID] * (extent + 0.45 / radius);
    const float2 position = (center + local * radius) / viewSize * 2.0 - 1.0;
    IntroVertex out;
    out.position = float4(position.x, -position.y, 0, 1);
    out.local = local;
    out.colorMotion = float4(alpha, sweep, p.motion.w, p.motion.y > 0.7 ? 1 : 0);
    return out;
}

fragment half4 aphelionIntroFragment(IntroVertex in [[stage_in]]) {
    const float d = length(in.local);
    const float antialias = min(0.42, max(fwidth(d) * 0.66, 0.04));
    const float disc = 1.0 - smoothstep(1.0 - antialias, 1.0 + antialias, d);
    const float base = disc * in.colorMotion.x;
    const float3 white = in.colorMotion.z > 0.5 ? float3(1) : float3(0.94, 0.98, 1);

    const float light = in.colorMotion.y;
    const float lifetime = min(1.0, in.colorMotion.x / 0.99);
    const float shine = (1.0 - smoothstep(0.8, 1.9, d)) * light * lifetime * 0.49;
    const float halo = (1.0 - smoothstep(0.8, 4.2, d)) * light * lifetime * 0.15 * in.colorMotion.w;
    // Premultiplied color: blend halo, core and sweep in one fragment.
    const float alpha = base + (1.0 - base) * (shine + halo * (1.0 - shine));
    const float3 color = white * base
        + (1.0 - base) * (float3(0.75, 0.90, 1) * shine + float3(0.55, 0.78, 1) * halo * (1.0 - shine));
    return half4(half3(color), half(alpha));
}
