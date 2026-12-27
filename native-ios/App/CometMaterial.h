#ifndef APHELION_COMET_MATERIAL
#define APHELION_COMET_MATERIAL
constant float aphCometKind=20.0f;

// A solid orthographic ellipsoid, seen in body-fixed coordinates. The front
// root is used because z grows toward the viewer. Each lobe remains inside
// the 1.50-radius scissor in every orientation.
static float aphCometFront(float3 o,float3 ray,float3 c,float3 size) {
    float3 x=(o-c)/size,v=ray/size;
    float a=dot(v,v),b=dot(x,v),d=b*b-a*(dot(x,x)-1.0f);
    return d<0.0f?-10.0f:(-b+sqrt(d))/a;
}

static float3 aphCometDust(float3 dir,float footprint,float seed,float deposits,
                            float3 normal,float3 light,float4 sig,float nightFloor) {
    float3 s=dir+seed*float3(6.21f,11.63f,8.79f);
    float coarse=aphResolvedNoise(s,5.4f,footprint);
    float3 layers=s+float3(.8f*coarse,.37f*coarse,-.46f*coarse);
    float middle=aphResolvedNoise(layers,14.0f,footprint);
    float fine=aphResolvedNoise(s,39.0f,footprint);
    // Terraces and eroded dark hollows, with a small, discontinuous set of
    // brighter exposed patches. Coordinates are 3D and never wrap at a seam.
    float terraceReach=1.0f-smoothstep(.28f,.88f,18.0f*footprint);
    float terrace=sin(18.0f*dir.z+19.0f*coarse+9.0f*middle)*terraceReach;
    float crack=(1.0f-smoothstep(.011f,.044f,abs(middle-.483f)))*terraceReach;
    float exposed=smoothstep(.57f,.662f,.60f*middle+.40f*coarse);
    float basin=smoothstep(.54f,.67f,coarse+.21f*middle);
    float scarp=terraceReach*smoothstep(.035f,.093f,abs(middle-.495f));
    float3 charcoal=float3(.115f,.102f,.091f);
    float3 dusty=float3(.248f,.210f,.174f);
    float3 albedo=mix(charcoal,dusty,smoothstep(.35f,.65f,coarse));
    albedo*=(.80f+.48f*(fine-.5f)+.17f*terrace-.19f*crack+.21f*scarp-.20f*basin);
    albedo=mix(albedo,float3(.51f,.53f,.52f),deposits*exposed);
    if(sig.x==40.0f) {
        float layered=sin((15.0f+10.0f*sig.y)*dir.z+9.0f*coarse)*terraceReach;
        albedo*=.91f+.22f*layered*sig.z;
    } else if(sig.x==41.0f) {
        float cavities=smoothstep(.50f,.64f,middle+.42f*(coarse-.5f));
        albedo=mix(albedo,albedo*.41f,cavities*sig.w);
        albedo+=albedo*.22f*scarp*sig.z;
    } else if(sig.x==42.0f) {
        float ice=smoothstep(.51f,.63f,.60f*coarse+.34f*middle+.06f*fine);
        albedo=mix(albedo,float3(.43f,.47f,.49f),ice*(.17f+.20f*sig.z));
    }
    float illumination=max(0.0f,dot(normal,light));
    float headlight=.55f+.45f*illumination;
    float lightLevel=illumination*headlight;
    // Readable charcoal on screen without inventing sunlight on the night side.
    float3 darkTint=sqrt(max(albedo,float3(0.0f)))*max(.12f,nightFloor)*.84f;
    return mix(darkTint,albedo,lightLevel);
}

// Returns straight color and opacity; the solid nucleus is opaque while
// the illustrative coma fades into the surrounding sky.
// Optical colors are display choices, not measured photometry.
static float4 aphCometSurface(float2 q,float radius,float3 pole,float spin,
                               float3 sunlight,float4 pr,float4 tr,float4 sig,float nightFloor) {
    float b=length(q);
    if(b>1.5f) return float4(0.0f);
    float3 ref=abs(pole.z)>.99f?float3(0,1,0):float3(0,0,1);
    float3 east=normalize(cross(pole,ref)),meridian=cross(east,pole);
    float cs=cos(spin),sn=sin(spin);
    float3 first=cs*meridian+sn*east,second=-sn*meridian+cs*east;
    float3 screenPoint=float3(q,0);
    float3 o=float3(dot(screenPoint,first),dot(screenPoint,second),dot(screenPoint,pole));
    float3 ray=float3(first.z,second.z,pole.z);
    float3 l=float3(dot(sunlight,first),dot(sunlight,second),dot(sunlight,pole));

    float3 centre=float3(0.0f),size=float3(1.0f,tr.x,tr.y);
    bool bilobed=tr.w>.5f;
    if(bilobed) {
        centre=float3(-.27f,-.025f,0.0f);size=float3(.70f,.55f,.53f);
    }
    float near=aphCometFront(o,ray,centre,size);
    if(bilobed) {
        float3 c2=float3(.47f,.055f,.055f),s2=float3(.43f,.415f,.34f);
        float front=aphCometFront(o,ray,c2,s2);
        if(front>near) {near=front;centre=c2;size=s2;}
    }
    if(near>-5.0f) {
        float3 local=o+near*ray-centre;
        float3 n=normalize(local/(size*size));
        if(radius<6.0f) {
            // Do not spend on octave detail that a dot cannot represent.
            float phase=.20f+.22f*max(0.0f,dot(n,l))+.08f*pr.w;
            return float4(float3(.88f,.80f,.73f)*phase,1.0f);
        }
        return float4(aphCometDust(normalize(local/size),min(.5f,1.25f/radius),
                                  pr.y,tr.z,n,l,sig,nightFloor),1.0f);
    }
    // Compact inner coma, subtly biased away from the Sun. Do not present
    // this as a model of a particular observed dust or ion tail.
    if(pr.w>.002f) {
        float2 shifted=q+.13f*pr.w*sunlight.xy;
        float glow=pr.w*exp(-4.0f*dot(shifted,shifted))*
                   (1.0f-smoothstep(.93f,1.39f,length(shifted)));
        if(glow>.0015f) return float4(float3(.41f,.38f,.34f),clamp(glow,0.0f,1.0f));
    }
    return float4(0.0f);
}
#endif
