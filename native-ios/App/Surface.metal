#include <metal_stdlib>
using namespace metal;

struct SurfaceUniforms {
    float4 axis;
    float4 light;
    float4 color;
    float4 options;
    float4 viewport;
    float4 atmosphere,shape,source,occluder0,occluder1,occluder2,occluder3,procedural,traits,sourceTint;
    float4 extraLight0,extraTint0,extraLight1,extraTint1,planetshine;
    float4 display,signature;
};
// UNorm textures and targets: add the reflected irradiance in linear light,
// then return to the legacy display encoding without boosting the flux.
static float3 aphDecodeDisplay(float3 c) {
    c=max(c,float3(0.0f));
    return select(c/12.92f,pow((c+0.055f)/1.055f,float3(2.4f)),c>0.04045f);
}
static float3 aphEncodeDisplay(float3 c) {
    c=max(c,float3(0.0f));
    return select(c*12.92f,1.055f*pow(c,float3(1.0f/2.4f))-0.055f,c>0.0031308f);
}
struct SurfaceVertex { float4 position [[position]]; };
vertex SurfaceVertex aphSurfaceVertex(uint vid [[vertex_id]]) {
    const float2 p[3] = {float2(-1,-1),float2(3,-1),float2(-1,3)};
    return {float4(p[vid],0,1)};
}
// Display-space glare, not emission beams or physical ray tracing.
// Kept separate from the planet pipeline so foreground bodies occult it.
struct StellarGlare {
    float4 geometry; // center pixels, disk radius, outer cutoff
    float4 spectral; // tint, effect strength
    float4 optics;   // diffraction brightness, reserved
};
static float4 aphStellarGlareColor(SurfaceVertex in,constant StellarGlare& u) {
    float2 pos=in.position.xy-u.geometry.xy;
    float d=length(pos), radius=u.geometry.z, edge=u.geometry.w;
    if(d<radius || d>=edge) discard_fragment();
    float reach=max(1.0f,edge-radius);
    float t=clamp((d-radius)/reach,0.0f,1.0f);
    float feather=1.0f-smoothstep(.58f,1.0f,t);
    float core=0.18f*exp(-8.0f*t)+0.065f*exp(-2.8f*t);
    // Broad, antialiased optical spikes, with shorter diagonals.
    float2 p=abs(pos);
    float a=min(p.x,p.y);
    float diag=abs(p.x-p.y)*0.70710678f;
    float width=0.9f+min(2.5f,radius*.025f);
    float spikes=exp(-a*a/(width*width))*0.082f*exp(-2.6f*t);
    spikes+=exp(-diag*diag/(width*width))*0.031f*exp(-5.0f*t);
    float exterior=smoothstep(radius,radius+min(1.25f,reach*.24f),d);
    float radiance=clamp((core+spikes*u.optics.x)*feather*exterior*u.spectral.w,0.0f,.45f);
    return float4(max(u.spectral.xyz,float3(0))*radiance,0);
}
fragment float4 aphStellarGlare(SurfaceVertex in [[stage_in]],
                              constant StellarGlare& u [[buffer(0)]]) {
    return aphStellarGlareColor(in,u);
}
fragment float4 aphStellarGlareEDR(SurfaceVertex in [[stage_in]],
                                 constant StellarGlare& u [[buffer(0)]]) {
    float4 color=aphStellarGlareColor(in,u);
    return float4(aphDecodeDisplay(color.rgb),color.a);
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
// Crater field: negative bowls with raised rims on a jittered 3D grid.
float aphCrater(float3 p) {
    float3 i=floor(p),f=fract(p);float h=0;
    for(int x=-1;x<=1;x++) for(int y=-1;y<=1;y++) for(int z=-1;z<=1;z++) {
        float3 g=float3(x,y,z);
        float3 c=g+float3(aphHash(i+g),aphHash(i+g+7.3f),aphHash(i+g+13.7f))-f;
        float rad=.16f+.30f*aphHash(i+g+3.1f);
        float k=length(c)/rad;
        if(aphHash(i+g+21.0f)<.35f) continue;
        h-=(k<1.0f?(1.0f-k*k)*.9f:0.0f)*rad*3.0f;
        h+=smoothstep(.82f,1.0f,k)*(1.0f-smoothstep(1.0f,1.28f,k))*.35f;
    }
    return h;
}
// Procedural albedo in body-fixed coordinates, so it rotates with the planet.
float3 aphProcedural(float3 p,float lat,float3 base,float4 pr) {
    float kind=pr.x;float3 s=p+float3(pr.y*7.1f,pr.y*3.3f,pr.y*5.9f);
    if(kind==2.0f) {
        float warp=aphFBM(s*3.0f)*2.4f;
        float band=sin(lat*15.0f+warp*2.6f)*.5f+.5f;
        float belts=sin(lat*34.0f+aphFBM(s*6.0f)*3.0f)*.5f+.5f;
        float fine=aphFBM(float3(s.x*11.0f,s.y*11.0f,s.z*3.2f));
        float3 warm=base*float3(1.08f,.98f,.86f),cool=base*float3(.82f,.88f,1.0f);
        float3 a=mix(cool,warm,band)*(.74f+.30f*belts)*(.86f+.26f*fine);
        // Oval storms scale with the seed.
        float2 q=float2(atan2(p.y,p.x)-pr.y*6.0f,lat+(pr.y-.5f)*.9f);
        q.x=fract(q.x/6.28318f+.5f)-.5f;
        float storm=exp(-(q.x*q.x*180.0f+q.y*q.y*900.0f))*step(.45f,pr.y);
        return mix(a,base*float3(1.15f,.82f,.65f),storm*.7f);
    }
    float cont=aphFBM(s*2.6f),detail=aphFBM(s*26.0f),mid=aphFBM(s*9.0f);
    float crater=aphCrater(s*5.0f)+.6f*aphCrater(s*13.0f);
    if(kind>.5f) {
        float crack=1.0f-smoothstep(0.0f,.03f,abs(aphFBM(s*7.0f)-.5f));
        float3 a=base*(.84f+.24f*detail)*(.92f+.16f*cont);
        a*=1.0f-.2f*crack;
        a*=1.0f+crater*.30f;
        return mix(a,a*float3(.9f,.95f,1.04f),smoothstep(.4f,.7f,mid));
    }
    float3 dark=base*float3(.50f,.48f,.47f),light=base*float3(1.16f,1.12f,1.06f);
    float3 a=mix(dark,light,smoothstep(.32f,.68f,cont))*(.84f+.30f*detail)*(.9f+.2f*mid);
    return a*(1.0f+crater*.42f);
}
inline float aphSq(float x) { return x*x; }

constant float aphExoRockKind = 4.0f;
constant float aphExoGiantKind = 5.0f;
constant float aphExoNeptuneKind = 9.0f;

// Seamless object-space noise with a pixel-footprint cutoff. Appearance data is
// illustrative, not a reconstruction of an unresolved photosphere or surface.
float aphResolvedNoise(float3 p,float rate,float footprint) {
    float sum=0.5f,amp=.28f;
    for (int i=0;i<4;i++) {
        float visible=1.0f-smoothstep(.28f,.88f,rate*footprint);
        if (visible<=0) break;
        sum+=amp*visible*(aphNoise(p*rate)-.5f);
        rate*=2.03f; amp*=.51f; p+=float3(.17f,.96f,.32f);
    }
    return sum;
}
#include "CometMaterial.h"
#include "SurfaceSignature.h"

constant float aphMaterialFrost=2.0f,aphMaterialBaked=3.0f,aphMaterialLava=4.0f;
constant float aphMaterialSubNeptune=5.0f,aphMaterialIrradiated=8.0f,aphMaterialYoungGiant=9.0f,aphMaterialRubble=10.0f;
constant float aphMaterialIceHighlands=11.0f,aphMaterialIceFractures=12.0f,aphMaterialIceBasin=13.0f;
constant float aphMaterialImpacts=14.0f,aphMaterialEscarpments=15.0f,aphMaterialTerrestrialScenario=16.0f;
#include "SolidTerrain.h"

float3 aphPhotosphere(float3 p,float f,float nZ,float4 pr,float4 tr,float4 sig,float3 spectral) {
    float3 s=p+pr.y*float3(6.17f,13.89f,8.63f);
    if(pr.x>5.5f && pr.x<6.5f) {
        // White dwarfs: blue-white degenerate star model, no solar-type spots.
        return spectral*(.75f+.25f*pow(nZ,.53f));
    }
    if(pr.x==7.0f) {
        // Patchy substellar weather is not ordinary stellar granulation, nor
        // evidence of a Jupiter-like global belt layout for this object.
        float clouds=aphResolvedNoise(s,4.9f*sig.y,f);
        float gaps=aphResolvedNoise(s+(clouds-.5f)*float3(.81f,-.61f,1.2f),12.0f*sig.y,f);
        float patch=smoothstep(.39f,.61f,.67f*clouds+.33f*gaps)-.5f;
        float resolved=1.0f-smoothstep(.04f,.12f,f);
        return spectral*(.62f+.25f*nZ)*(.98f+sig.w*patch*.37f*resolved);
    }
    float structure=aphPhotosphericContrast(p,f,pr.y,sig,tr.y);
    float bright=(.72f+.26f*nZ)*(1.0f+structure);
    float3 limb=mix(float3(1.0f,.92f,.82f),float3(1.0f),smoothstep(0.05f,.78f,nZ));
    return spectral*bright*limb;
}

float aphResolvedBand(float phase,float frequency,float footprint) {
    return sin(phase)*(1.0f-smoothstep(.24f,.78f,frequency*footprint));
}

float3 aphRubble(float3 p,float f,float4 pr,float3 color) {
    float3 q=p+pr.y*float3(5.73f,13.26f,21.31f);
    float decks=aphResolvedNoise(q,3.5f,f);
    float scars=aphResolvedNoise(q+decks*.25f,15.0f,f);
    float dust=aphResolvedNoise(q,36.0f,f);
    float exposed=smoothstep(.39f,.61f,decks+.14f*(scars-.5f));
    float shelf=smoothstep(.015f,.085f,abs(scars-.50f));
    float crater=0.0f;
    if(f<.017f) crater=aphCrater(q*5.4f)*(1.0f-smoothstep(.008f,.017f,f));
    return color*(.50f+.36f*exposed+.24f*shelf+.34f*(dust-.5f)+.23f*crater);
}

float3 aphExoworld(float3 p,float f,float4 pr,float4 tr,float3 color,float style,float incidence) {
    if(f>=.5f) return color;
    float3 s=p+pr.y*float3(9.13f,5.75f,17.36f);
    float coarse=aphResolvedNoise(s,4.4f*tr.x,f);
    float mid=aphResolvedNoise(s+coarse*.36f,12.0f*tr.x,f);
    float t=pr.w;
    float bands=clamp(tr.z,.65f,1.55f);
    if(pr.x==aphExoNeptuneKind) {
        // The smaller-envelope illustration favours pearl-like high haze
        // and wispy sheets over the sharper equatorial jets of Neptune-like models.
        bool sub=style==aphMaterialSubNeptune;
        float temperate=t>0.0f?smoothstep(140.0f,1100.0f,t):.24f;
        float flowScale=4.0f*tr.x;
        float3 advected=float3(s.x+(mid-.5f)*.38f,s.y-(coarse-.5f)*.48f,s.z*(sub?2.4f:3.3f));
        float ribbons=aphResolvedNoise(advected,flowScale,f);
        float lat=p.z+(.34f*coarse-.17f)+(.22f*ribbons-.11f);
        float frequency=(sub ? 6.2f:13.0f)*bands;
        float belt=aphResolvedBand(frequency*lat+.45f+pr.y*3.3f,frequency,f);
        float fine=aphResolvedNoise(advected+mid*.21f,sub?16.0f:25.0f,f);
        float polar=smoothstep(.63f,.98f,abs(p.z));
        float wisp=smoothstep(.48f,.59f,ribbons+.30f*(fine-.5f)+.05f*belt);
        float3 cool=mix(float3(.30f,.53f,.72f),float3(.53f,.70f,.79f),pr.y);
        float3 warm=mix(float3(.55f,.49f,.43f),float3(.78f,.62f,.51f),pr.y);
        float3 veil=mix(cool,warm,temperate);
        float3 base=mix(color,veil,sub?.74f:.48f)*(.74f+(sub?.09f:.18f)*belt+.08f*polar);
        float3 highCloud=mix(veil,float3(.88f,.91f,.96f),sub?.77f:.47f);
        return max(float3(0),base+highCloud*wisp*(sub?.22f:.13f));
    }
    float fine=aphResolvedNoise(s,35.0f*tr.x,f);
    if(pr.x==aphExoGiantKind) {
        bool irradiated=style==aphMaterialIrradiated, young=style==aphMaterialYoungGiant;
        float az=pr.y*6.2831853f;
        float3 stormDir=normalize(float3(cos(az),sin(az),.86f*(pr.y-.5f)));
        float3 side=normalize(cross(float3(0,0,1),stormDir));
        float3 up=cross(stormDir,side);
        float aspect=1.6f+.65f*pr.y;
        float2 q=float2(dot(p,side),dot(p,up)*aspect);
        float r2=dot(q,q);
        float front=smoothstep(.75f,.98f,dot(p,stormDir));
        float storms=irradiated?.22f:young?.55f:.92f;
        float vortex=front*(1.0f-smoothstep(.018f,.25f,r2))*storms;
        // Advect the horizontal cloud bands and texture through a local
        // elliptical swirl, instead of drawing a spiral over undeformed bands.
        float turn=(1.20f+1.25f*pr.y)*vortex;
        float2 spun=float2(cos(turn)*q.x-sin(turn)*q.y,sin(turn)*q.x+cos(turn)*q.y);
        float3 parcel=p+side*(spun.x-q.x)+up*((spun.y-q.y)/aspect);
        float drift=(mid-.5f)*.19f+(coarse-.5f)*.27f;
        float lat=clamp(parcel.z,-1.05f,1.05f)+drift;
        float freq=(irradiated?13.0f:young?31.0f:23.5f)*bands;
        float phase=freq*lat+1.25f*sin(lat*12.0f)+pr.y*5.0f;
        float belt=aphResolvedBand(phase,freq,f);
        float filament=aphResolvedBand(phase*2.4f+5.7f*fine,freq*2.4f,f);
        float3 cloudPoint=s+(parcel-p);
        float cloud=aphResolvedNoise(float3(cloudPoint.xy,cloudPoint.z*2.8f)+belt*.10f,8.0f*tr.x,f);
        float arm=aphResolvedBand(phase*1.7f+4.0f*mid,freq*1.7f,f)*vortex;
        float temperate=t>0.0f?smoothstep(105.0f,820.0f,t):.26f;
        float3 cool=mix(color,float3(.54f,.67f,.78f),.32f);
        float3 warm=mix(color,float3(.86f,.60f,.40f),.34f);
        float3 base=mix(cool,warm,temperate);
        float cloudDeck=smoothstep(.40f,.59f,cloud+.12f*belt);
        if(irradiated) {
            // Dark, smeared haze asymmetric with respect to irradiation,
            // not the visible glow of a blackbody and not a circulation solver.
            float day=smoothstep(-.25f,.81f,incidence);
            float3 ash=mix(color,float3(.19f,.12f,.11f),.42f);
            float3 aerosol=mix(float3(.28f,.17f,.14f),float3(.66f,.37f,.25f),day);
            return ash*(.73f+.16f*belt+.16f*cloud)+aerosol*(.12f+.27f*cloudDeck+.06f*filament);
        }
        if(young) {
            float patch=smoothstep(.43f,.59f,coarse+.16f*(cloud-.5f));
            return max(float3(0),mix(base*.46f,base*1.04f,patch)
                       *(.88f+.20f*belt+.10f*filament)+arm*.09f*float3(.74f,.65f,.58f));
        }
        return max(float3(0),base*(.69f+.22f*belt+.08f*filament+.28f*cloudDeck)
                   +arm*.14f*mix(base,float3(1.0f,.64f,.44f),.48f));
    }
    return color;
}

// A thin high cloud deck drawn above the lower bands. Zonal stretch makes
// filaments rather than rigid latitudinal stripes. The optical depth is artistic;
// neither cloud composition nor local weather is recovered from catalog data.
float4 aphHighCloud(float3 p,float f,float seed,float opacity,float thermal,bool sub) {
    if(opacity<=0.0f || f>=.065f) return float4(0);
    float a=.52f+1.8f*seed;
    float3 q=float3(cos(a)*p.x-sin(a)*p.y,sin(a)*p.x+cos(a)*p.y,p.z)+seed*float3(8,13,5);
    float broad=aphResolvedNoise(q*float3(1,1,1.85f),4.2f,f*1.85f);
    float3 wind=float3(q.xy+float2(.62f,-.37f)*(broad-.5f),q.z*2.15f+.55f*(broad-.5f));
    float stream=aphResolvedNoise(wind,10.0f,f*2.15f);
    float sheet=.63f*broad+.37f*stream;
    float cover=smoothstep(.50f,.64f,sheet)*opacity*(1.0f-smoothstep(.022f,.065f,f));
    float warm=thermal>0.0f?smoothstep(230.0f,1050.0f,thermal):.26f;
    float3 tint=mix(float3(.78f,.87f,.97f),float3(.95f,.84f,.71f),warm);
    return float4(tint*(.91f+.13f*stream)*(sub?1.0f:.96f),cover);
}

float3 aphExoEmission(float3 p,float footprint,float4 pr,float4 tr,float incidence) {
    if(tr.z<.5f || pr.w<1400.0f) return float3(0);
    float3 s=p+pr.y*float3(9.13f,5.75f,17.36f);
    float pattern=aphResolvedNoise(s,8.0f*tr.x,footprint);
    float fissure=1.0f-smoothstep(.012f,.048f,abs(pattern-.49f));
    float resolved=1.0f-smoothstep(.025f,.070f,footprint);
    float heat=smoothstep(1400.0f,2500.0f,pr.w);
    // Artistic visible emission for a possible lava world, not calibrated radiance.
    float heatedSide=smoothstep(-.13f,.66f,incidence);
    return float3(1.0f,.12f+.22f*heat,.012f)*fissure*resolved*heatedSide*(.08f+.50f*heat);
}

float4 aphNeutronStar(float2 q,float b,float radius,float3 magnetic,constant SurfaceUniforms& u) {
    bool radio = u.options.y>.5f;
    float compactness=u.procedural.w>0.0f ? clamp(u.procedural.w,.15f,.55f) : (radio?.36f:.34f);
    float apparent=rsqrt(1.0f-compactness), pixel=1.1f/max(radius,1.0f);
    float disc=1.0f-smoothstep(apparent-pixel,apparent+pixel,b);
    float ca=sqrt(max(0.0f,1.0f-aphSq(min(b/apparent,1.0f))));
    // Beloborodov light-bending approximation.
    float cp=clamp(1.0f-(1.0f-ca)/(1.0f-compactness),-1.0f,1.0f);
    float sp=sqrt(max(0.0f,1.0f-cp*cp));
    float3 n=float3(b>1e-5f?sp*q/b:float2(0),cp);
    float t=clamp(dot(n,magnetic),-1.0f,1.0f);
    float extent=radio?.028f:.38f,hot=(radio?.68f:.042f)*(exp((t-1.0f)/extent)+.78f*exp((-t-1.0f)/extent));
    float limb=.50f+.50f*pow(ca,radio?.57f:.61f);
    float3 color=radio?float3(.43f,.65f,1.0f):float3(.72f,.82f,.97f);
    float3 thermal=radio?float3(.75f,.91f,1.0f):float3(.92f,.79f,.65f);
    float3 rgb=disc*(color+thermal*hot)*limb;
    // RX J1856: weak thermal spots only. A soft optical-display halo is not a beam.
    rgb+=.11f*color*exp(-3.1f*max(0.0f,b-apparent))*(1.0f-smoothstep(1.65f,2.15f,b));
    if(!radio || b>=6.4f) return float4(1.0f-exp(-rgb*1.33f),disc);

    float fade=1.0f-smoothstep(4.2f,6.4f,b);
    // J0108's illustrative cone keeps a nonvanishing screen projection.
    // Score both lobes continuously, without switching front/back at a sign.
    float dl=length(magnetic.xy);
    float2 md=magnetic.xy/max(dl,1e-4f);
    float along=dot(q,md),side=dot(q,float2(-md.y,md.x));
    float axial=abs(along);
    float foot=apparent*dl*.84f;
    float travel=max(0.0f,axial-foot);
    float projectedLength=.57f+.43f*dl;
    float width=.044f+pixel+travel*(.084f+.24f*u.traits.w);
    float taper=exp(-.48f*travel/projectedLength)
        *smoothstep(foot-.13f,foot+.36f,axial);
    float sheath=exp(-aphSq(side/width))*taper;
    float spine=exp(-aphSq(side/(.41f*width+pixel)))*taper;
    // Keep the far lobe slightly fainter and hide its root behind the star.
    float nearSide=smoothstep(-.18f,.18f,along*magnetic.z);
    float exposed=1.0f-disc+.18f*disc*nearSide;
    rgb+=fade*exposed*(.74f+.26f*nearSide)
        *(sheath*float3(.11f,.29f,.71f)+spine*float3(.24f,.51f,1.0f));

    if(radius>=18.0f) {
        // The ring plane is fixed. Only fine detail drifts, and its noise
        // samples follow a closed path driven by the same cos/sin as the beams.
        // This is decorative, not a measured accretion disk or plasma geometry.
        float3 spin=normalize(u.traits.xyz);
        float2 sd=normalize(spin.xy+float2(1e-5f));
        float2 dp=float2(dot(q,float2(-sd.y,sd.x)),dot(q,sd));
        float2 ellipse=dp/float2(1.0f,max(.26f,abs(spin.z)*.68f));
        float er=length(ellipse);
        float2 phase=float2(u.axis.w,u.sourceTint.w);
        float3 n3=float3(ellipse*.77f,0)+float3(phase*.09f,phase.y*.14f);
        float dust=aphResolvedNoise(n3+float3(3.3f,4.1f,9.2f),3.8f,pixel);
        float flow=aphNoise(float3(ellipse*5.0f,0)+float3(phase*.28f,.7f));
        float haze=exp(-aphSq((er-2.19f+.46f*(dust-.5f))/.53f));
        float arcs=.42f+.84f*dust+.28f*flow;
        rgb+=float3(.045f,.16f,.36f)*haze*arcs*fade*(1.0f-disc);
    }
    return float4(1.0f-exp(-rgb*1.33f),disc);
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
#include "SaturnRings.h"

// Uniform stellar disk projected onto the local tangent plane. Integrate
// the positive cosine across its circular footprint in the small-angle
// approximation. w also carries a bounded projected-pixel filter at tiny LOD.
static float aphDiskDiffuse(float mu,float w) {
    if(mu>=w) return mu;
    if(mu<=-w) return 0.0f;
    float x=clamp(mu/w,-1.0f,1.0f);
    float y=sqrt(max(0.0f,1.0f-x*x));
    return w*.31830988618f*(x*(acos(-x)+x*y)+.66666667f*y*y*y);
}

// Shared exterior/in-disk limb color. This is an optical display approximation,
// not a fit to pressure or a recovered spectrum. The shadow of the body makes
// the far side faint except in forward scatter near the back-lit limb.
static float aphHazeLighting(float incidence,float viewLight,float width) {
    float forward=pow(max(0.0f,-viewLight),4.0f);
    float day=smoothstep(-width,.53f,incidence);
    float back=forward*smoothstep(-width-.14f,.06f,incidence);
    return .018f+.68f*day+.34f*back;
}

// Equirectangular atlases repeat at a meridian, but their pixel footprint
// must be differentiated on the sphere, not across the discontinuous U value.
static float2 aphAtlasDerivative(float3 n,float2 screenStep,float3 axis,float3 east,float3 meridian,
                                 float2 equatorial,float axial) {
    const float3 dn=float3(screenStep,-dot(n.xy,screenStep)/max(n.z,1e-4f));
    const float2 de=float2(dot(dn,meridian),dot(dn,east));
    const float du=(equatorial.x*de.y-equatorial.y*de.x)
                / max(dot(equatorial,equatorial),1e-8f);
    const float dv=-dot(dn,axis)*rsqrt(max(1.0f-axial*axial,1e-8f));
    return float2(du*0.15915494309f,dv*0.31830988618f);
}

// Bounded illustrative volumetric emission and extinction. The four models
// use distinct morphologies, not a deprojection of the linked observatory images.
// Noise is seamless in cloud-fixed 3D coordinates and fine detail fades out at LOD.
static float2 aphNebulaFields(float3 p,float detail) {
    float broad=aphNoise(p*3.1f+float3(2.7f,11.1f,4.3f));
    float3 warped=p+(broad-.5f)*float3(.35f,-.31f,.41f);
    float fine=.5f;
    if(detail>.001f) fine=mix(.5f,aphNoise(warped*8.4f+float3(6.1f,2.3f,17.0f)),detail);
    return float2(broad,fine);
}
static float3 aphNebulaCoords(float3 p,float3 east,float3 north,float3 normal) {
    return float3(dot(p,east),dot(p,north),dot(p,normal));
}
static float4 aphNebula(float2 q,float2 pixel,float radius,constant SurfaceUniforms& u,bool mapMode,bool transparentPreview) {
    bool perspective=mapMode && u.occluder0.w>.5f;
    float3 rayOrigin=float3(0),rayDirection=float3(0,0,-1);
    float start=0.0f,end=0.0f;
    if(perspective) {
        rayOrigin=u.occluder0.xyz;
        float2 p=(pixel-u.occluder1.xy)/max(u.occluder1.zw,float2(1));
        rayDirection=normalize(float3(p.x,-p.y,-1));
        float b=dot(rayOrigin,rayDirection);
        float disc=b*b-dot(rayOrigin,rayOrigin)+1.0f;
        if(disc<=0.0f) discard_fragment();
        float span=sqrt(max(disc,0.0f));
        start=max(0.0f,-b-span);
        end=-b+span;
        if(end<=start) discard_fragment();
    } else {
        float r2=dot(q,q);
        if(r2>=1.0f) {
            if(mapMode || transparentPreview) discard_fragment();
            return float4(0,0,0,1);
        }
        float shell=sqrt(max(0.0f,1.0f-r2));
        rayOrigin=float3(q,shell);
        end=2.0f*shell;
    }
    float3 normal=normalize(u.axis.xyz);
    float3 reference=abs(normal.z)>.99f ? float3(0,1,0):float3(0,0,1);
    // Same prime-meridian basis as the surface pipeline.
    float3 ex=normalize(cross(normal,reference));
    float3 ey=cross(ex,normal);
    float3 east=cos(u.axis.w)*ey+sin(u.axis.w)*ex;
    float3 north=cross(normal,east);
    int kind=int(u.display.w+.5f);
    // Keep the old maximum ray count. The combined density/emission step
    // integral below is stable when choosing a coarser map LOD.
    int count=radius<45.0f ? 6:(radius<160.0f ? 10:14);
    // Full-screen volumes remain at native pixel resolution. Trade the ray
    // sample count for spatial clarity; segment absorption remains analytic.
    if(mapMode && u.occluder3.w>0.5f) count=min(count,int(u.occluder3.w+.5f));
    float detail=smoothstep(32.0f,115.0f,radius);
    float step=(end-start)/float(count);
    float3 light=float3(0);
    float transmit=1.0f;

    // Central stars are documented objects, represented at illustrative
    // positions (not astrometry). Project once; attenuate only the material
    // IN FRONT of each embedded star rather than the whole cloud.
    int stars=kind==1 ? 4:1;
    float3 points[4]={float3(-.075f,.035f,.042f),float3(.039f,.052f,-.038f),
                      float3(.069f,-.043f,.014f),float3(-.021f,-.056f,-.058f)};
    float3 starView[4];
    float4 starDepth=float4(0),starTau=float4(0);
    for(int k=0;k<4;++k) {
        float3 p=kind==1 ? points[k]:float3(kind==2 ? -.13f:.0f,kind==2 ? .041f:0.0f,.034f);
        starView[k]=east*p.x+north*p.y+normal*p.z;
        starDepth[k]=dot(starView[k]-rayOrigin,rayDirection);
    }

    for(int i=0;i<count;++i) {
        float t=start+(float(i)+.5f)*step;
        float3 p=aphNebulaCoords(rayOrigin+rayDirection*t,east,north,normal);
        float2 ns=aphNebulaFields(p+float(kind)*.15f,detail);
        float n=ns.x-.5f,fine=ns.y-.5f;
        float l=length(p);
        float edge=1.0f-smoothstep(.67f,1.0f,l);
        float gas=0.0f,dust=0.0f;
        float3 color=float3(0);
        if(kind==4) {
            // M57: inclined, irregular ionized barrel plus faint polar lobes.
            // Blue-green inner emission, warm outer boundary; displayed hues
            // illustrate multiple emitting regions, not measured spectral ratios.
            float rho=length(float2(p.x*1.0f,p.y*1.22f));
            float angle=atan2(p.y,p.x+1e-6f);
            float ringR=.59f+.13f*n+.035f*sin(3.0f*angle)+.022f*sin(7.0f*angle+.7f);
            float filament=1.0f-smoothstep(.035f,.20f,abs(ns.y-.5f+n*.25f));
            float ring=exp(-aphSq((rho-ringR)*7.6f)-p.z*p.z*3.4f);
            float poles=exp(-rho*rho*13.0f)*exp(-aphSq((abs(p.z)-.56f)*3.3f));
            gas=ring*(.41f+.61f*ns.x+.39f*filament*detail)+.18f*poles+.055f*exp(-l*l*6.0f);
            color=mix(float3(.10f,.46f,.86f),float3(.68f,.18f,.035f),
                      smoothstep(.39f,.75f,rho+.08f*n));
            dust=.12f*ring*filament*detail;
        } else if(kind==3) {
            // M1: a diffuse blue synchrotron core amid tangled warm ejecta.
            // Volume contours, rather than periodic sine stripes, define the
            // knotted narrow strands. This is an artistic remnant.
            float ellipsoid=length(p*float3(1.18f,1.00f,1.40f));
            float tube=exp(-aphSq((ellipsoid-.66f+.12f*n)*4.9f));
            float filament=1.0f-smoothstep(.026f,.16f,abs(n+.84f*fine));
            float ejecta=tube*(.16f+filament*(.80f+.20f*ns.y));
            float core=.44f*exp(-dot(p*float3(1.6f,1.25f,1.8f),p*float3(1.6f,1.25f,1.8f))*2.7f);
            gas=ejecta+core;
            color=mix(float3(.13f,.25f,.65f),float3(.85f,.26f,.06f),
                      ejecta/max(.015f,gas));
            dust=.16f*tube*smoothstep(.53f,.79f,ns.x);
        } else if(kind==2) {
            // M8: elongated emission cloud bisected by a dusty lane;
            // an off-centre bright Hourglass-inspired region.
            float sheet=p.z*1.55f+.35f*n+.16f*sin(p.x*4.1f);
            float2 west=(p.xy-float2(-.22f,.10f))*float2(1.16f,1.86f);
            float2 eastLobe=(p.xy-float2(.34f,-.16f))*float2(1.48f,2.05f);
            float cloud=max(exp(-dot(west,west)*2.35f),
                            .73f*exp(-dot(eastLobe,eastLobe)*2.15f))*exp(-sheet*sheet*3.0f);
            float3 hotP=p-float3(-.13f,.041f,.034f);
            float hourglass=exp(-dot(hotP*float3(2.8f,4.4f,3.5f),hotP*float3(2.8f,4.4f,3.5f)));
            float front=smoothstep(.31f,.72f,ns.x+.52f*fine);
            float lane=p.y-.19f*sin(p.x*3.8f+.6f)+.24f*n+.04f;
            gas=cloud*(.055f+1.15f*front)+.68f*hourglass;
            dust=cloud*(.10f+2.45f*exp(-lane*lane*78.0f))*(.42f+.95f*ns.y);
            color=mix(float3(.70f,.13f,.20f),float3(.63f,.48f,.39f),saturate(hourglass*.78f+.12f*front));
        } else {
            // M42: an illuminated cavity bordered by irregular curved
            // fronts. The cool inner region differs from the reddish veil.
            float3 cp=p-float3(.035f,-.06f,.09f);
            float cavity=length(cp*float3(1.12f,1.55f,1.82f))+.19f*n;
            float rim=exp(-aphSq((cavity-.37f)*5.8f));
            // Lopsided fan-like clouds behind the bright ionized front.
            float2 armA=float2((p.x+.20f)*1.37f,(p.y+.16f+.38f*p.x)*1.82f);
            float2 armB=float2((p.x-.24f)*1.40f,(p.y-.13f-.45f*p.x)*2.14f);
            float broad=max(exp(-dot(armA,armA)*2.15f),
                            .66f*exp(-dot(armB,armB)*2.35f))*exp(-aphSq((p.z+.26f*n)*1.68f)*2.10f);
            float front=smoothstep(.32f,.74f,ns.x+.52f*fine);
            float ion=exp(-dot(cp,cp)*12.0f);
            float notch=p.y+.26f*sin(4.6f*p.x)+.22f*n-.12f;
            gas=broad*(.075f+1.06f*front)+rim*(.12f+.79f*front)+.22f*ion;
            dust=broad*(.12f+1.80f*exp(-notch*notch*64.0f))*(.85f-.68f*ns.x);
            color=mix(float3(.64f,.15f,.19f),float3(.20f,.68f,.90f),saturate(ion*.88f+rim*.15f));
        }
        gas=max(0.0f,gas)*edge;
        dust=max(0.0f,dust)*edge;
        float extinction=gas*1.15f+dust*2.25f;
        float tau=extinction*step;
        float absorption=exp(-tau);
        // Exact homogeneous-segment integral avoids changing exposure when
        // step count changes; bounded emission is separate from transmission.
        float integral=extinction>1e-4f ? (1.0f-absorption)/extinction:step;
        light+=transmit*color*gas*integral*1.73f;
        transmit*=absorption;
        float4 depthFraction=clamp((starDepth-float4(t-.5f*step))/max(step,1e-5f),0.0f,1.0f);
        starTau+=tau*depthFraction;
    }
    float st=0.0f;
    for(int k=0;k<stars;++k) {
        if(perspective && starDepth[k]<=0.0f) continue;
        float3 delta=rayOrigin+rayDirection*starDepth[k]-starView[k];
        // A star is an unresolved optical point here, not a giant diffuse
        // blob when a camera approaches its illustrative position.
        float pixelWorld=perspective ? max(starDepth[k],.00001f)/max(u.occluder1.z,u.occluder1.w):1.0f/max(radius,1.0f);
        float minBlur=max(1.0e-7f,pixelWorld*.92f);
        float blur=mapMode ? clamp(.0065f,minBlur,max(minBlur,2.4f*pixelWorld)):max(minBlur,.0065f);
        float d2=dot(delta,delta);
        float floorWidth=mapMode ? 1.0e-14f:.000003f;
        float intensity=exp(-d2/max(floorWidth,blur*blur))*1.32f
                        +exp(-d2/max(floorWidth,blur*blur*11.0f))*.11f;
        float visible=exp(-starTau[k])*.91f+.09f;
        st+=intensity*visible;
    }
    light+=float3(.76f,.88f,1.0f)*st;
    // Soft HDR rolloff then display encoding; straight-alpha blending on
    // the map and premultiplied color for transparent close-ups.
    float3 displayed=aphEncodeDisplay(1.0f-exp(-max(float3(0.0f),light)*1.22f));
    float opacity=clamp(max(1.0f-transmit,max(displayed.r,max(displayed.g,displayed.b))),0.0f,1.0f);
    if(mapMode) return float4(clamp(displayed/max(.0001f,opacity),0.0f,1.0f),opacity);
    return float4(displayed,transparentPreview ? opacity:1.0f);
}

// Body-fixed procedural weather, enabled solely for Earth (family 13).
// The real NASA cloud-free ground atlas and its night layer remain intact.
// Cloud fields and altitude are illustrative, not a forecast or weather map.
static float aphEarthWeatherNoise(float3 p,float rate,float f) {
    // Two bounded octaves, not the expensive terrain stack. Keep map
    // rendering responsive while retaining cloud texture in close-ups.
    float visible=1.0f-smoothstep(.28f,.88f,rate*f);
    if(visible<=0.0f) return .5f;
    float base=aphNoise(p*rate);
    float micro=1.0f-smoothstep(.28f,.88f,2.03f*rate*f);
    if(micro>.001f) base+=.38f*micro*(aphNoise(p*rate*2.03f+float3(1.8f,6.6f,3.9f))-.5f);
    return .5f+.73f*visible*(base-.5f);
}
static float aphEarthCloudCoverage(float3 p,float f) {
    if(f>=.045f) return 0.0f;
    float macro=aphEarthWeatherNoise(p+float3(4.8f,1.7f,9.1f),3.1f,f);
    float angle=(macro-.5f)*1.35f+.32f*sin(p.z*5.2f);
    float cs=cos(angle),sn=sin(angle);
    float3 advect=float3(cs*p.x-sn*p.y,sn*p.x+cs*p.y,p.z*1.32f);
    float fronts=aphEarthWeatherNoise(advect+float3(9.5f,5.6f,1.3f),8.2f,f*1.32f);
    float wisps=aphEarthWeatherNoise(advect+(fronts-.5f)*float3(.43f,-.55f,.29f),20.0f,f*1.32f);
    float latitude=abs(p.z);
    float midlatitude=exp(-aphSq((latitude-.56f)*2.7f));
    float density=.54f*macro+.31f*fronts+.15f*wisps+.06f*midlatitude;
    return smoothstep(.48f,.64f,density)*.89f*(1.0f-smoothstep(.023f,.045f,f));
}

// Illustrative temperate-world recipe; no terrain, atmosphere or oceans
// have been measured by this rendering. Three-dimensional coordinates keep
// continents continuous at the poles and at the longitude seam.
static float3 aphTerrestrialScenario(float3 p,float footprint,float4 pr,float4 traits,
                                     thread float &water) {
    float3 seed=float3(23.7f,53.1f,81.3f)*(pr.y+.19f);
    float3 q=p+seed;
    float scale=clamp(traits.x,.65f,1.65f);
    float macro=aphNoise(q*(2.1f*scale));
    float mids=aphResolvedNoise(q+float3(4.5f,9.3f,1.2f),6.2f*scale,footprint);
    float coast=aphResolvedNoise(q+float3(8.7f,3.8f,5.1f),23.0f*scale,footprint);
    float field=.71f*macro+.20f*mids+.09f*coast;
    float seaLevel=.47f+(clamp(traits.z,.42f,.79f)-.42f)*.60f;
    float shore=max(.012f,footprint*.63f);
    float land=smoothstep(seaLevel-shore,seaLevel+shore,field);
    float relief=clamp((field-seaLevel)*2.9f+.5f*(mids-.5f),0.0f,1.0f);
    float shallows=1.0f-smoothstep(.02f,.15f,seaLevel-field);
    float3 deep=float3(.035f,.14f,.29f),shelf=float3(.11f,.36f,.42f);
    float3 ocean=mix(deep,shelf,shallows*.84f);
    float lat=abs(p.z);
    float moisture=saturate(.58f+.85f*(mids-.5f)-.44f*lat
                            -.20f*exp(-aphSq((lat-.38f)*5.0f)));
    float3 dry=float3(.51f,.40f,.25f),moist=float3(.14f,.30f,.17f);
    float3 terrain=mix(dry,moist,smoothstep(.25f,.75f,moisture));
    terrain*=.88f+clamp(traits.y,.64f,1.12f)*(.38f*(coast-.5f)+.23f*relief);
    terrain=mix(terrain,float3(.53f,.52f,.45f),smoothstep(.42f,.78f,relief)*.75f);
    // Cold equilibrium alternatives show more luminous ice, but this remains
    // art direction, not a climate model or proof of a surface temperature.
    float cold=pr.w>0.0f ? 1.0f-smoothstep(190.0f,300.0f,pr.w):.45f;
    float cap=mix(.92f,.65f,cold);
    float ice=smoothstep(cap-.07f,cap+.07f,lat+.13f*(mids-.5f))
        +land*smoothstep(.54f,.80f,relief)*(.16f+.28f*cold);
    ice=saturate(ice);
    water=(1.0f-land)*(1.0f-ice);
    return mix(mix(ocean,terrain,land),float3(.88f,.94f,.96f),ice);
}

static float4 aphSurfaceColor(SurfaceVertex in,constant SurfaceUniforms& u,
                              texture2d<float> map,texture2d<float> cloudMap,texture2d<float> nightMap) {
    constexpr sampler tex(coord::normalized,s_address::repeat,t_address::clamp_to_edge,filter::linear,mip_filter::linear);
    const float pi = 3.14159265359f;
    bool mapMode = u.options.z > 0.0f;
    // Detail and AR previews use premultiplied color over the background;
    // the solid globe remains opaque.
    bool transparentPreview = u.display.z > .5f;
    bool isPulsar=u.options.x>.5f, radio=u.options.y>.5f;
    float radius=mapMode?u.options.z:min(u.viewport.x,u.viewport.y)*(isPulsar ? (radio?.155f:.305f):(u.options.w>.5f?.203f:.31f))*clamp(u.display.y,1.0f,1.42f);
    float2 center=mapMode?u.viewport.zw:u.viewport.xy*.5f;
    // Unresolved bodies retain their projected disk area. Do not inflate
    // their diameter to a minimum pixel: distribute the subpixel energy
    // across adjacent pixel centres and use the coarsest available atlas mip.
    if(mapMode && radius<.5f && u.display.w<=.5f) {
        float2 d=abs(in.position.xy-center);
        float weight=max(0.0f,1.0f-d.x)*max(0.0f,1.0f-d.y);
        float coverage=pi*radius*radius*weight;
        if(coverage<=0.0f) discard_fragment();
        float3 rgb=u.color.rgb;
        if(u.color.w>.5f) {
            rgb=map.sample(tex,float2(.5f,.5f),level(float(map.get_num_mip_levels()-1))).rgb;
        }
        return float4(rgb,coverage);
    }
    float2 q=(in.position.xy-center)/max(radius,u.display.w>.5f ? 1.0f:1.0e-7f);
    q.y=-q.y;
    if(u.display.w>.5f) {
        if(mapMode && u.occluder2.w>.5f)
            q=float2(in.position.x,-in.position.y)/max(radius,1.0f)+u.occluder2.xy;
        return aphNebula(q,in.position.xy,radius,u,mapMode,transparentPreview);
    }
    float b=length(q);
    float3 axis=normalize(u.axis.xyz);
    if(isPulsar) {
        if(b>(radio?6.4f:2.15f)) {
            if(mapMode || transparentPreview) discard_fragment();
            return float4(0,0,0,1);
        }
        float4 neutron=aphNeutronStar(q,b,radius,axis,u);
        float3 rgb=neutron.rgb;
        if(mapMode) {
            // The thermal disk occludes the background; the illustrative
            // glow/beams outside it carry only their displayed radiance.
            float alpha=clamp(max(neutron.a,max(rgb.r,max(rgb.g,rgb.b))),0.0f,1.0f);
            if(alpha<.001f) discard_fragment();
            return float4(rgb/alpha,alpha);
        }
        if(transparentPreview) {
            float3 premultiplied=clamp(rgb,0.0f,1.0f);
            // Use the actual apparent disk coverage after light bending, not
            // b>=1: its visible thermal disk extends beyond the catalog radius.
            float alpha=clamp(max(neutron.a,max(premultiplied.r,max(premultiplied.g,premultiplied.b))),0.0f,1.0f);
            return float4(premultiplied,alpha);
        }
        return float4(rgb,1);
    }
    if (u.procedural.x==aphCometKind && u.color.w<.5f) {
        float4 nucleus=aphCometSurface(q,radius,axis,u.axis.w,normalize(u.light.xyz),u.procedural,u.traits,u.signature,u.display.x);
        if(mapMode) {
            if(nucleus.a<.001f) discard_fragment();
            return nucleus;
        }
        if(transparentPreview && nucleus.a<.001f) discard_fragment();
        return float4(nucleus.rgb*nucleus.a,transparentPreview ? nucleus.a:1.0f);
    }
    const bool stellarMaterial=u.procedural.x==3.0f || u.procedural.x==6.0f || u.procedural.x==7.0f;
    // Material identity, not a lighting flag: a missed emission flag must
    // never route a red star into the fallback gas giant shader.
    bool photosphere=stellarMaterial;
    // Displayed close-up optics; the sky map and substellar / compact
    // body illustrations keep their existing rendering.
    const bool luminousCloseUp=photosphere && !mapMode &&
                               (u.procedural.x==3.0f || u.procedural.x==6.0f);
    float3 starSpectrum=clamp(u.color.xyz,0.0f,1.0f);
    if(luminousCloseUp) {
        const float peak=max(starSpectrum.r,max(starSpectrum.g,starSpectrum.b));
        starSpectrum=peak>.001f ? starSpectrum/peak : float3(1.0f);
    }
    bool neptuneEnvelope = u.procedural.x==aphExoNeptuneKind;
    bool envelope = neptuneEnvelope || u.procedural.x==aphExoGiantKind;
    bool exoworld = envelope || u.procedural.x==aphExoRockKind;
    float4 atmosphere = u.atmosphere;
    float2 originalQ=q;
    float ce=cos(u.shape.y),se=sin(u.shape.y);
    if(u.shape.x>1.001f || u.shape.z>0){
        float2 p=float2(ce*q.x+se*q.y,-se*q.x+ce*q.y);
        if(u.shape.z>0) p.x/=u.shape.z;
        else p=float2(p.x/u.shape.x,p.y*u.shape.x);
        q=float2(ce*p.x-se*p.y,se*p.x+ce*p.y);
        b=length(q);
    }
    // Get derivatives of the continuous projected disk before any per-pixel return.
    const float2 qdx=dfdx(q),qdy=dfdy(q);
    bool saturn=u.options.w>0.5f;
    float3 saturnPoint=saturn && b<1.0f ? aphSaturnFrontPoint(originalQ,axis) : float3(0);
    float4 ringOverDisk=float4(0);
    if(saturn) {
        float az=axis.z;
        if(abs(az)>1.0e-5f) {
            float z=-dot(axis.xy,originalQ)/az;
            float3 ringPoint=float3(originalQ,z);
            float r=length(ringPoint);
            if(r>=aphSaturnRingInner-.10f && r<=aphSaturnRingOuter+.10f &&
               (b>=1.0f || z>saturnPoint.z)) {
                float pixel=1.0f/max(radius,1.0f);
                float2 radialGradient=(originalQ-z*axis.xy/az)/r;
                float footprint=clamp(.55f*pixel*length(radialGradient),.000055f,.13f);
                float depth=aphRingOpticalDepth(r,footprint);
                float opacity=aphRingBlocked(depth,az)*
                              smoothstep(.00002f,max(.00009f,pixel*.72f),abs(az));
                if(opacity>.001f) {
                    float3 ringSample=ringPoint*aphSaturnDisplayToCatalogRadius;
                    float3 star=u.source.xyz-ringSample;
                    float d=length(star);
                    bool hasSource=u.source.w>0.0f && d>u.source.w;
                    float3 light=hasSource ? star/d:normalize(u.light.xyz);
                    float angular=hasSource ? min(.35f,u.source.w/d):0.0f;
                    float shade=aphSaturnLightAtRing(ringPoint,axis,light,angular,pixel)*
                                aphShadow(ringSample,u);
                    float cleanIce=smoothstep(.06f,1.10f,depth);
                    float3 color=mix(float3(.48f,.40f,.30f),float3(.89f,.80f,.65f),cleanIce);
                    // Keep the computed oblate-body shadow. At map-thumbnail
                    // scale, a faint display lift shows that the shadowed rings
                    // are present rather than a missing/black cutout.
                    float small=mapMode ? (1.0f-smoothstep(22.0f,66.0f,radius)):0.0f;
                    float shadowFloor=mix(.085f,.25f,small);
                    float3 rgb=color*(shadowFloor+(1.0f-shadowFloor)*shade);
                    if(b>=1.0f) {
                        if(mapMode) return float4(rgb,opacity);
                        return float4(rgb*opacity,transparentPreview ? opacity:1.0f);
                    }
                    ringOverDisk=float4(rgb,opacity);
                }
            }
        }
    }
    if(b>=1.0f) {
        if(atmosphere.w>0.0f && b<1.0f+atmosphere.w) {
            float h=(b-1.0f)/atmosphere.w;
            float3 l=normalize(u.light.xyz);
            float incidence=dot(q/b,l.xy);
            float phase=aphHazeLighting(incidence,l.z,max(.018f,u.shape.w));
            float thinner=u.procedural.x==1.0f ? .63f:1.0f;
            float I=pow(1.0f-h,1.7f)*exp(-h*.9f)*phase*thinner;
            if(u.procedural.x==1.0f) {
                // Thin icy-body haze. The few softly separated layers are a
                // visual cue, not recovered density versus altitude.
                float layers=.12f*exp(-aphSq((h-.21f)/.082f))+.07f*exp(-aphSq((h-.51f)/.105f));
                I+=layers*phase;
            }
            float3 hazeTint=atmosphere.xyz;
            if(u.shape.w>.36f) {
                // Titan's high haze is cooler than its lower orange deck,
                // most noticeable on the thin, back-lit outer limb.
                float cool=smoothstep(.37f,.84f,h)*(.37f+.44f*pow(max(0.0f,-l.z),3.0f));
                hazeTint=mix(hazeTint,float3(.35f,.47f,.73f),cool);
            }
            float haze=I*aphShadow(float3(originalQ,0),u);
            float3 tint=hazeTint*u.sourceTint.xyz;
            float alpha=clamp(haze,0.0f,1.0f);
            if(mapMode) return float4(clamp(tint,0.0f,1.0f),alpha);
            if(transparentPreview) return float4(clamp(tint,0.0f,1.0f)*alpha,alpha);
            return float4(tint*haze,1);
        }
        float halo=u.light.w>0.5f?.12f*exp(-12.0f*(b-1.0f)):0.0f;
        if(photosphere) {
            float corona=(u.procedural.x<3.5f ?.30f:.16f);
            halo=corona*exp(-(b-1.0f)*10.5f)*(1.0f-smoothstep(1.16f,1.48f,b));
        }
        if(luminousCloseUp) {
            const float h=b-1.0f;
            // A tight chromatic rim and broader optical bloom, not surface clouds.
            halo=(.55f*exp(-19.0f*h)+.19f*exp(-6.2f*h))*(1.0f-smoothstep(1.23f,1.53f,b));
        }
        if(mapMode) {
            if(!photosphere || halo<.001f) discard_fragment();
            return float4(starSpectrum,clamp(halo,0.0f,1.0f));
        }
        if(transparentPreview) {
            // The close-up surface fills most of its square viewport. Fade the
            // off-disk halo to zero before it can hit a straight canvas edge.
            const float limit=.5f*min(u.viewport.x,u.viewport.y);
            const float fadeEnd=max(radius,limit-3.0f);
            const float fadeStart=mix(radius,fadeEnd,.26f);
            const float r=length(in.position.xy-center);
            halo*=fadeEnd>fadeStart ? 1.0f-smoothstep(fadeStart,fadeEnd,r):0.0f;
            if(halo<.001f) discard_fragment();
            float alpha=clamp(halo,0.0f,1.0f);
            return float4(starSpectrum*alpha,alpha);
        }
        return float4((luminousCloseUp ? starSpectrum:u.color.xyz)*halo,1);
    }
    float3 n=float3(q,sqrt(max(0.0f,1.0f-b*b)));
    float3 reference=abs(axis.z)>.99f?float3(0,1,0):float3(0,0,1);
    float3 east=normalize(cross(axis,reference)),meridian=cross(east,axis);
    const float2 equatorial=float2(dot(n,meridian),dot(n,east));
    const float axial=clamp(dot(n,axis),-1.0f,1.0f);
    float longitude=atan2(equatorial.y,equatorial.x)-u.axis.w;
    float latitude=asin(axial);
    // Leave U unwrapped; sampler repeat handles both sides including bilinear taps.
    float2 uv=float2(longitude/(2.0f*pi)+.5f,.5f-latitude/pi);
    float3 albedo=u.color.xyz;
    float lonB=longitude;
    float3 fixedPos=float3(cos(latitude)*cos(lonB),cos(latitude)*sin(lonB),sin(latitude));
    float footprint=min(.5f,1.25f/(max(radius,1.0f)*max(.26f,n.z)));
    if(luminousCloseUp) {
        const float limb=pow(clamp(n.z,0.0f,1.0f),.62f);
        const bool cool=u.signature.x==35.0f || (u.signature.x==31.0f && starSpectrum.b<.60f);
        const float3 luminousCore=mix(starSpectrum,float3(1.0f),cool?.13f+.28f*limb:.27f+.50f*limb);
        const float granulation=aphPhotosphericContrast(fixedPos,footprint,u.procedural.y,u.signature,u.traits.y);
        return float4(clamp(luminousCore*(.81f+.17f*limb)*(1.0f+granulation*limb),0.0f,1.0f),1.0f);
    }
    if(photosphere) {
        float3 stellar=aphPhotosphere(fixedPos,footprint,n.z,u.procedural,u.traits,u.signature,u.color.xyz);
        if(mapMode && u.procedural.x==3.0f) {
            // At a handful of pixels, photospheric fine structure aliases into
            // granular white noise. Blend to a warm limb-darkened disk, then
            // recover the authored photosphere continuously as it resolves.
            float detail=smoothstep(20.0f,75.0f,radius);
            float3 disk=starSpectrum*(.73f+.25f*pow(n.z,.55f));
            stellar=mix(disk,stellar,detail);
        }
        return float4(stellar,1);
    }
    float2 dx=float2(0),dy=float2(0);
    if(u.color.w>.5f) {
        dx=aphAtlasDerivative(n,qdx,axis,east,meridian,equatorial,axial);
        dy=aphAtlasDerivative(n,qdy,axis,east,meridian,equatorial,axial);
    }
    float3 samplePoint=saturn ? saturnPoint*aphSaturnDisplayToCatalogRadius:float3(originalQ,n.z);
    float3 toSource=u.source.xyz-samplePoint;
    float sourceDistance=length(toSource);
    bool resolvedSource=u.source.w>0.0f && sourceDistance>u.source.w;
    float3 L=resolvedSource ? toSource/sourceDistance : normalize(u.light.xyz);
    float ndl=dot(n,L);
    const float materialStyle=u.sourceTint.w; // non-pulsar lane; pulsars keep their phase
    bool terrestrial=exoworld && !envelope && materialStyle==aphMaterialTerrestrialScenario;
    bool ice = u.procedural.x==1.0f || (exoworld && aphFrozenStyle(materialStyle));
    bool hasAtlas=u.color.w>.5f, hasAtlasRelief=u.color.w>1.5f;
    float3 atlasSurface=float3(0.0f);
    float3 relief=float3(128.0f/255.0f,128.0f/255.0f,1.0f);
    if(hasAtlas) atlasSurface=map.sample(tex,uv,gradient2d(dx,dy)).rgb;
    if(hasAtlasRelief) relief=cloudMap.sample(tex,uv,gradient2d(dx,dy)).rgb;
    float fill=1.0f-clamp(relief.b,0.0f,1.0f);
    bool solidTerrain = !terrestrial && !envelope && (!hasAtlas || (hasAtlasRelief && fill>.006f)) &&
                        materialStyle!=aphMaterialRubble &&
                        (exoworld || ice || (u.signature.x>.5f && u.signature.x<11.5f));
    float cs=cos(u.axis.w),ss=sin(u.axis.w);
    float3 surfaceNormal=n;
    float scenarioWater=0.0f;
    if(terrestrial && radius>7.0f) {
        albedo=aphTerrestrialScenario(fixedPos,footprint,u.procedural,u.traits,scenarioWater);
    } else if(envelope) {
        albedo=aphExoworld(fixedPos,footprint,u.procedural,u.traits,u.color.xyz,materialStyle,ndl);
        albedo=aphSignatureAir(fixedPos,footprint,u.procedural.y,u.signature,albedo,ndl);
        if(u.procedural.z>0.0f && footprint<.065f) {
            // Sampling an elevated spherical layer gives parallax when the planet is orbited.
            float2 cq=q/(neptuneEnvelope?1.024f:1.015f);
            float3 cn=float3(cq,sqrt(max(0.0f,1.0f-dot(cq,cq))));
            float2 ceq=float2(dot(cn,meridian),dot(cn,east));
            float3 cloudPos=float3(ceq.x*cs+ceq.y*ss,ceq.y*cs-ceq.x*ss,dot(cn,axis));
            float4 upper=aphHighCloud(cloudPos,footprint,u.procedural.y,u.procedural.z,u.procedural.w,
                                     materialStyle==aphMaterialSubNeptune);
            // Visible clouds tint the daylight; do not paint bright patches on the night side.
            albedo=mix(albedo,upper.rgb,upper.a*smoothstep(-.035f,.20f,dot(cn,L)));
        }
    } else if(solidTerrain && radius>7.0f) {
        AphTerrain material=aphTerrain(fixedPos,footprint,u.procedural,u.traits,materialStyle,ice);
        albedo=aphTerrainAlbedo(material,u.color.xyz,u.procedural,materialStyle,ice);
        float3 local=aphTerrainNormal(fixedPos,footprint,u.procedural,u.traits,materialStyle,material.height);
        float3 terrainNormal=meridian*(local.x*cs-local.y*ss)+east*(local.x*ss+local.y*cs)+axis*local.z;
        surfaceNormal=normalize(mix(n,terrainNormal,.75f+.45f*u.signature.z));
    } else if(!hasAtlas && radius>7.0f && materialStyle==aphMaterialRubble) {
        albedo=aphRubble(fixedPos,footprint,u.procedural,u.color.xyz);
    } else if(!hasAtlas && radius>7.0f) {
        albedo=aphProcedural(fixedPos,latitude,u.color.xyz,u.procedural);
    }
    if(radius>7.0f && !terrestrial && !envelope && (!hasAtlas || (hasAtlasRelief && fill>.006f))) {
        if(u.signature.x>=19.5f) albedo=aphSignatureAir(fixedPos,footprint,u.procedural.y,u.signature,albedo,ndl);
        else albedo=aphSignatureSolid(fixedPos,footprint,u.procedural.y,u.signature,albedo);
    }
    if(hasAtlas) {
        albedo=hasAtlasRelief ? mix(atlasSurface,albedo,fill):atlasSurface;
        if(hasAtlasRelief) {
            // R/G encode measured stereo slopes; missing relief decodes to zero.
            float3 azimuth=cross(axis,n);
            float longWeight=smoothstep(.035f,.12f,length(azimuth));
            float3 t=azimuth/max(length(azimuth),1e-4f);
            float3 north=cross(n,t);
            float2 slope=(relief.rg*255.0f-128.0f)*(.55f/124.95f);
            slope*=longWeight*(1.0f-smoothstep(.011f,.035f,footprint))*.72f;
            float3 measured=normalize(n-slope.x*t-slope.y*north);
            surfaceNormal=normalize(mix(measured,surfaceNormal,fill));
        }
    }
    // The map may briefly have no atlas while the decoder is busy.
    if(mapMode && !hasAtlas && u.display.y>0.5f) {
        if(u.display.y<1.5f) {
            float land=smoothstep(0.05f,0.19f,sin(fixedPos.x*6.0f+fixedPos.z*3.0f)*cos(fixedPos.y*8.0f));
            albedo=mix(float3(.07f,.28f,.62f),float3(.34f,.49f,.29f),land);
            albedo=mix(albedo,float3(.92f),smoothstep(.82f,.98f,abs(fixedPos.z)));
        } else {
            float belt=sin(latitude*29.0f+0.2f*sin(fixedPos.x*7.0f));
            albedo=mix(float3(.64f,.39f,.25f),float3(.96f,.84f,.68f),.5f+.45f*belt);
        }
    }
    float skyWidth=u.shape.w;
    // Pixel anti-aliasing is bounded and affects only the geometric boundary.
    // It is not night-side light and never replaces a real atmosphere profile.
    float diskWidth=resolvedSource ? min(.35f,u.source.w/sourceDistance) : 0.0f;
    float w=max(diskWidth,clamp(.53f*footprint,.0001f,.025f));
    float terrainGate=smoothstep(-w,max(w,.026f),ndl);
    float terrainSlope=dot(surfaceNormal-n,L)*terrainGate;
    float illumination=u.light.w>0.5f?1.0f:clamp(aphDiskDiffuse(ndl,w)+terrainSlope,0.0f,1.0f);
    float shadow=aphShadow(samplePoint,u);
    if(saturn && illumination>0.0f) {
        shadow*=aphRingLightAtSaturn(saturnPoint,axis,L,diskWidth,
                                    1.0f/(max(radius,1.0f)*max(.28f,n.z)));
    }
    float cloud=0.0f;
    float earthLayers=hasAtlas && !hasAtlasRelief ? u.procedural.z:0.0f; // 1: clouds, 2: lights, 3: both
    bool earthClouds=(earthLayers>.5f && earthLayers<1.5f) || earthLayers>2.5f;
    bool earthLights=earthLayers>1.5f;
    bool earthWeather=u.signature.x==13.0f && hasAtlas;
    float3 base=albedo;
    if(earthClouds) {
        float2 cuv=float2(uv.x-u.axis.w*.012f,uv.y);
        cloud=cloudMap.sample(tex,cuv,gradient2d(dx,dy)).r;
        albedo=mix(albedo,float3(.97f),clamp(cloud*.88f,0.0f,1.0f));
    } else if((earthWeather || terrestrial) && footprint<.045f) {
        // Slightly elevated weather deck, seamless through longitude wrap.
        float2 cq=q/1.006f;
        float3 cn=float3(cq,sqrt(max(0.0f,1.0f-dot(cq,cq))));
        float2 ceq=float2(dot(cn,meridian),dot(cn,east));
        float3 cloudPos=float3(ceq.x*cs+ceq.y*ss,ceq.y*cs-ceq.x*ss,dot(cn,axis));
        float3 cloudOffset=terrestrial ? float3(11.9f,23.1f,37.7f)*(u.procedural.y+.17f):float3(0.0f);
        cloudPos+=cloudOffset;
        float cloudWeight=terrestrial ? clamp(u.procedural.z*1.35f,.2f,1.0f):1.0f;
        cloud=aphEarthCloudCoverage(cloudPos,footprint)*cloudWeight;
        if(footprint<.014f && ndl>.04f) {
            float2 lightEq=float2(dot(L,meridian),dot(L,east));
            float3 fixedLight=float3(lightEq.x*cs+lightEq.y*ss,lightEq.y*cs-lightEq.x*ss,dot(L,axis));
            float3 tangent=fixedLight-fixedPos*dot(fixedLight,fixedPos);
            float3 displaced=normalize(fixedPos+tangent*(.006f/max(.20f,ndl)));
            float under=aphEarthCloudCoverage(displaced+cloudOffset,max(.010f,footprint))*cloudWeight;
            albedo*=1.0f-under*.23f*smoothstep(.04f,.33f,ndl);
        }
        float3 tint=mix(float3(.80f,.86f,.91f),float3(.96f,.97f,.99f),smoothstep(.1f,.85f,cloud));
        albedo=mix(albedo,tint,cloud);
    }
    float sourceScale=resolvedSource ? .94f:1.0f;
    // A tiny display floor preserves orientation on the unlit side. A
    // truly airless object's night remains decisively darker than haze.
    // Display lift retains a faint atlas signal without changing the shadow geometry.
    float nightFloor=max(skyWidth>0.0f?.013f:.004f,u.display.x);
    float3 rgb=albedo*(u.light.w>0.5f?(.55f+.45f*n.z):(nightFloor+(1.0f-nightFloor)*illumination*shadow));
    // Observed maps store display-encoded colour, not linear irradiance:
    // preserve exact lit-side albedo and the prior night floor, but shade
    // midtones in linear light. Fade in on resolved bodies only.
    float resolvedTone=mapMode ? max(.62f,smoothstep(20.0f,60.0f,radius)):smoothstep(20.0f,60.0f,radius);
    if(u.light.w<.5f && resolvedTone>.001f) {
        float3 dark=aphDecodeDisplay(albedo*nightFloor);
        float3 daylight=aphDecodeDisplay(albedo);
        rgb=mix(rgb,aphEncodeDisplay(mix(dark,daylight,illumination*shadow)),resolvedTone);
    }
    if(exoworld) {
        rgb*=mix(float3(1),u.sourceTint.xyz,sourceScale);
        // Possible lava worlds have a separate self-emission term, not reflected host light.
        if(!envelope && !terrestrial) rgb+=aphExoEmission(fixedPos,footprint,u.procedural,u.traits,ndl);
        // No night lights or fabricated evidence of civilization.
        if(terrestrial && scenarioWater>0.0f && ndl>0.0f) {
            float3 reflected=normalize(L+float3(0.0f,0.0f,1.0001f));
            float glint=pow(max(0.0f,dot(n,reflected)),78.0f);
            rgb+=float3(.64f,.78f,.94f)*glint*scenarioWater*(1.0f-cloud)*illumination*shadow*.20f;
        }
    }
    if(ice && solidTerrain) {
        // Diffuse snow/ice sheen on selected bright terrain; never an ocean reflection.
        float3 halfway=normalize(L+float3(0,0,1.0001f));
        float sheen=pow(max(0.0f,dot(surfaceNormal,halfway)),22.0f);
        rgb+=float3(.76f,.88f,1.0f)*sheen*illumination*shadow*.065f*smoothstep(.37f,.73f,albedo.g)*(hasAtlas?fill:1.0f);
    }
    // Relative bolometric contributions from identified companions. The main
    // source retains its pixel eclipse model; secondary ratios already include centre-of-target eclipses.
    if(u.light.w<.5f) {
        if(u.extraLight0.w>0.0f)
            rgb+=albedo*u.extraTint0.xyz*max(0.0f,dot(n,u.extraLight0.xyz))*u.extraLight0.w;
        if(u.extraLight1.w>0.0f)
            rgb+=albedo*u.extraTint1.xyz*max(0.0f,dot(n,u.extraLight1.xyz))*u.extraLight1.w;
    }
    if((earthLayers>.5f || earthWeather) && u.light.w<.5f) {
        if(earthLights) {
            float3 city=nightMap.sample(tex,uv,gradient2d(dx,dy)).rgb;
            float dark=1.0f-smoothstep(-.06f,.14f,ndl);
            rgb+=city*dark*(1.0f-cloud*.8f)*1.15f;
        }
        float ocean=clamp((base.b-max(base.r,base.g)*.9f)*5.0f,0.0f,1.0f)*(1.0f-cloud);
        float3 hv=normalize(L+float3(0,0,1));
        rgb+=float3(1.0f,.95f,.85f)*pow(max(dot(n,hv),0.0f),80.0f)*ocean*illumination*shadow*.55f;
    }
    if(atmosphere.w>0.0f && u.light.w<.5f) {
        float width=max(.018f,skyWidth);
        float rim=pow(1.0f-n.z,2.1f);
        float3 scatter=atmosphere.xyz*u.sourceTint.xyz;
        float phase=aphHazeLighting(ndl,L.z,width);
        float thinner=u.procedural.x==1.0f ? .63f:1.0f;
        rgb+=scatter*rim*phase*shadow*thinner;
        // Diffuse sky carries light past the sharp direct-light boundary.
        // Warm Titan haze is broad even near disk center; thin Pluto and
        // Triton hazes mostly stay at the limb. Tint belongs to the body.
        float thickness=smoothstep(.018f,.39f,width);
        float twilight=smoothstep(-width,.58f*width,ndl)*
                        (1.0f-smoothstep(.26f*width,2.35f*width,ndl));
        float interior=mix(.06f,.66f,thickness);
        float3 scatteredSky=scatter*(.42f+.58f*albedo);
        rgb+=scatteredSky*twilight*mix(interior,1.0f,rim)*
             mix(.070f,.235f,thickness)*shadow;
    }
    if(u.light.w<.5f && u.planetshine.w>0.0f) {
        const float bounce=max(0.0f,dot(n,u.planetshine.xyz))*u.planetshine.w;
        if(bounce>0.0f) rgb=aphEncodeDisplay(aphDecodeDisplay(rgb)+aphDecodeDisplay(albedo)*bounce);
    }
    {
        // Analytic subpixel limb coverage for both body preview and map.
        // Blend the disk with the surrounding haze/corona in premultiplied
        // form, then convert to straight alpha for map compositing.
        float pixel=max(length(qdx),length(qdy));
        float coverage=smoothstep(0.0f,max(pixel,1e-5f),1.0f-b);
        float backgroundAlpha=0.0f;
        float3 background=float3(0);
        if(atmosphere.w>0.0f && coverage<1.0f) {
            float3 direction=normalize(u.light.xyz);
            float incidence=dot(q/max(b,1e-5f),direction.xy);
            float phase=aphHazeLighting(incidence,direction.z,max(.018f,skyWidth));
            backgroundAlpha=clamp(phase*(u.procedural.x==1.0f?.63f:1.0f)*shadow,0.0f,1.0f);
            background=atmosphere.xyz*u.sourceTint.xyz*backgroundAlpha;
        } else if(mapMode && photosphere && coverage<1.0f) {
            // Match the exterior stellar corona at b=1 rather than leaving
            // a dark one-pixel seam between the photosphere and the glow.
            backgroundAlpha=u.procedural.x<3.5f ? .30f:.16f;
            background=starSpectrum*backgroundAlpha;
        }
        rgb=mix(background,rgb,coverage);
        float alpha=mix(backgroundAlpha,1.0f,coverage);
        if(saturn) {
            rgb=mix(rgb,ringOverDisk.rgb,ringOverDisk.a);
            alpha=mix(alpha,1.0f,ringOverDisk.a);
        }
        if(mapMode) {
            if(alpha<.001f) discard_fragment();
            return float4(rgb/alpha,alpha);
        }
        if(transparentPreview) {
            // The drawable is composited by Core Animation as premultiplied
            // BGRA. Partial-coverage pixels must not have RGB greater than alpha.
            return float4(clamp(rgb,float3(0.0f),float3(alpha)),alpha);
        }
        return float4(rgb,1.0f);
    }
}

// The map's cloud-only raster is premultiplied over a transparent target.
// Upsample only diffuse light; labels, planets and orbit lines are never
// scaled with it. The compositor uses One/OneMinusSourceAlpha.
fragment float4 aphCloudComposite(SurfaceVertex in [[stage_in]],
                                  constant float2& viewport [[buffer(0)]],
                                  texture2d<float> cloud [[texture(0)]]) {
    constexpr sampler linear(coord::normalized,address::clamp_to_edge,filter::linear);
    return cloud.sample(linear,in.position.xy/max(viewport,float2(1.0f)));
}

fragment float4 aphSurfaceFragment(SurfaceVertex in [[stage_in]],
                                  constant SurfaceUniforms& u [[buffer(0)]],
                                  texture2d<float> map [[texture(0)]],
                                  texture2d<float> cloudMap [[texture(1)]],
                                  texture2d<float> nightMap [[texture(2)]]) {
    return aphSurfaceColor(in,u,map,cloudMap,nightMap);
}
fragment float4 aphSurfaceFragmentEDR(SurfaceVertex in [[stage_in]],
                                     constant SurfaceUniforms& u [[buffer(0)]],
                                     constant float& headroom [[buffer(1)]],
                                     texture2d<float> map [[texture(0)]],
                                     texture2d<float> cloudMap [[texture(1)]],
                                     texture2d<float> nightMap [[texture(2)]]) {
    float4 color=aphSurfaceColor(in,u,map,cloudMap,nightMap);
    if(u.options.z>0.0f && (u.display.w>.5f || color.a<1.0f)) {
        // Map fragments use straight alpha in either color format. Preserve
        // their SDR-on-black radiance in the linear EDR target while retaining
        // their coverage for compositing translucent edges and halos.
        float alpha=clamp(color.a,0.0f,1.0f);
        return float4(aphDecodeDisplay(clamp(color.rgb*alpha,0.0f,1.0f))/max(.0001f,alpha),alpha);
    }
    float3 linear=aphDecodeDisplay(clamp(color.rgb,0.0f,1.0f));
    // Put resolved stellar highlights over SDR white. Preserve spectral ratios
    // and cap the peak to the display's actual EDR headroom each frame.
    bool star=u.light.w>.5f && u.options.x<.5f && (u.procedural.x==3.f || u.procedural.x==6.f);
    float peak=max(linear.r,max(linear.g,linear.b));
    if(star && peak>0.12f && headroom>1.0f) {
        float highlight=smoothstep(.12f,.82f,peak);
        float weight=mix(.60f,1.0f,smoothstep(5.0f,20.0f,u.options.z));
        float target=min(headroom,peak+(headroom-1.0f)*highlight*weight);
        linear*=target/peak;
    }
    return float4(linear,color.a);
}
