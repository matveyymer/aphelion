#ifndef APHELION_SATURN_RINGS
#define APHELION_SATURN_RINGS

#include "SaturnRingProfile.h"

// Main C/B/A ring radii in Saturn equatorial radii. The radial optical-depth
// profile is from NASA PDS occultations; colour and scattering are illustrative.
constant float aphSaturnRingInner=74491.0f/60268.0f, aphSaturnRingOuter=136770.0f/60268.0f;
constant float aphSaturnBInner=91975.0f/60268.0f, aphSaturnAInner=122050.0f/60268.0f;
constant float aphSaturnPolarRatio=.90204f;
constant float aphSaturnDisplayToCatalogRadius=60268.0f/58232.0f;

// Average the measured radial profile over the projected pixel footprint,
// without a hard blur radius or periodic synthetic stripes. Keep the unclipped
// footprint in the denominator so the sharp outer edge is still antialiased.
static float aphRingOpticalDepth(float r,float w) {
    float scale=float(aphRingProfileCount)/(aphSaturnRingOuter-aphSaturnRingInner);
    float span=w*scale;
    float center=(r-aphSaturnRingInner)*scale;
    float lo=clamp(center-span,0.0f,float(aphRingProfileCount));
    float hi=clamp(center+span,0.0f,float(aphRingProfileCount));
    if(hi<=lo) return 0.0f;
    uint a=min(uint(lo),aphRingProfileCount-1u),b=min(uint(hi),aphRingProfileCount-1u);
    float integral=float(aphRingTauIntegral[b]-aphRingTauIntegral[a])
                  +(hi-float(b))*float(aphRingTauIntegral[b+1u]-aphRingTauIntegral[b])
                  -(lo-float(a))*float(aphRingTauIntegral[a+1u]-aphRingTauIntegral[a]);
    return max(0.0f,integral/(aphRingProfileQuant*max(2.0f*span,1.0e-4f)));
}

static float aphRingBlocked(float depth,float mu) {
    return clamp(1.0f-exp(-depth/max(.025f,abs(mu))),0.0f,1.0f);
}
static float aphRingOpacity(float r,float w,float mu) {
    return aphRingBlocked(aphRingOpticalDepth(r,w),mu);
}

// True front intersection in equatorial radii. The disk's elliptical
// projection is already used for texture UVs; this additionally accounts for
// the front intersection's depth offset at inclined views.
static float3 aphSaturnFrontPoint(float2 p,float3 pole) {
    const float k=1.0f/(aphSaturnPolarRatio*aphSaturnPolarRatio)-1.0f;
    float h=dot(p,pole.xy);
    float a=1.0f+k*pole.z*pole.z,b=k*h*pole.z;
    float c=dot(p,p)+k*h*h-1.0f;
    return float3(p,(-b+sqrt(max(0.0f,b*b-a*c)))/a);
}

static float3 aphSaturnToSphere(float3 p,float3 pole) {
    return p+(1.0f/aphSaturnPolarRatio-1.0f)*dot(p,pole)*pole;
}

// Saturn's oblate silhouette clips the beam from each ring point toward the
// Sun. Smooth its edge by the Sun's small angular radius plus raster coverage.
static float aphSaturnLightAtRing(float3 point,float3 pole,float3 light,
                                  float angular,float pixel) {
    float3 p=aphSaturnToSphere(point,pole), v=aphSaturnToSphere(light,pole);
    float t=-dot(p,v)/dot(v,v);
    if(t<=0.0f) return 1.0f;
    float d=length(p+t*v);
    float w=clamp(pixel+1.11f*angular*t,.001f,.08f);
    return smoothstep(1.0f-w,1.0f+w,d);
}

static float aphRingLightRay(float3 point,float height,float3 pole,float3 light,float pixel) {
    float mu=dot(pole,light);
    if(abs(mu)<1.0e-7f || height*mu>=0.0f) return 1.0f;
    float t=-height/mu;
    // A front surface point is inside the unit-radius sphere. No forward ray
    // longer than this bound can hit the main rings.
    if(t>1.0f+aphSaturnRingOuter+.12f) return 1.0f;
    float r=length(point+t*light);
    float w=clamp(.72f*pixel/max(.045f,abs(mu)),.0008f,.055f);
    return 1.0f-aphRingOpacity(r,w,mu);
}

static float aphRingLightAtSaturn(float3 point,float3 pole,float3 light,float angular,float pixel) {
    float height=dot(point,pole),mu=dot(light,pole);
    // Fast path for all points on the same side of the plane as the full
    // solar disk, and for rays that cannot reach the outer edge.
    if((height>=0.0f ? mu : -mu)>=angular+1.0e-7f) return 1.0f;
    if(abs(height)>(abs(mu)+angular)*(1.0f+aphSaturnRingOuter+.12f)) return 1.0f;
    if(angular<.00005f) return aphRingLightRay(point,height,pole,light,pixel);
    float3 towardPole=pole-light*mu;
    float len=length(towardPole);
    if(len<.001f) return aphRingLightRay(point,height,pole,light,pixel);
    // Sparse symmetric sampling in the apparent solar disk resolves both
    // hemispheres at grazing incidence without dividing by a near-zero ray.
    float3 u=towardPole/len, v=cross(light,u);
    float r=angular*.77f;
    float sum=aphRingLightRay(point,height,pole,light,pixel);
    sum+=aphRingLightRay(point,height,pole,normalize(light+r*u),pixel);
    sum+=aphRingLightRay(point,height,pole,normalize(light-r*u),pixel);
    sum+=aphRingLightRay(point,height,pole,normalize(light+r*v),pixel);
    sum+=aphRingLightRay(point,height,pole,normalize(light-r*v),pixel);
    return sum*.2f;
}
#endif
