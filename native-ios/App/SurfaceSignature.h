#ifndef APHELION_SURFACE_SIGNATURE
#define APHELION_SURFACE_SIGNATURE

// IDs match SurfaceSignature.Family. Geometry, exposure, and atlas coverage are separate.
// Seam-free object-space patterns, with pixel-footprint filtering at distant scale.
static float3 aphSignatureSolid(float3 p,float f,float seed,float4 sig,float3 base) {
    if(sig.x<.5f || sig.x>12.5f || f>.16f) return base;
    float3 q=p+seed*float3(9.9f,14.2f,19.7f);
    float a=aphResolvedNoise(q,3.0f*sig.y,f);
    float flow=aphResolvedNoise(q+float3(.73f,-.32f,1.18f)*a,9.0f*sig.y,f);
    float grit=aphResolvedNoise(q,34.0f*sig.y,f);
    float transition=1.0f-smoothstep(.065f,.16f,f);
    float seams=1.0f-smoothstep(.014f,.064f,abs(flow-.51f));
    float regional=smoothstep(.43f,.60f,a+.27f*(flow-.5f));
    float grain=.88f+.24f*grit;
    float3 t=base;
    if(sig.x<1.5f) { // Dark lava plains and discontinuous bright escarpments.
        float ridge=(1.0f-smoothstep(.020f,.12f,abs(flow-.456f)))*smoothstep(.41f,.65f,a);
        t=mix(base*.53f,base*float3(1.20f,1.05f,.94f),regional)+ridge*base*.37f;
    } else if(sig.x<2.5f) {
        float freq=18.0f+19.0f*sig.y;
        float layers=sin(freq*(p.z+.62f*(a-.5f))+6.0f*flow)*
                     (1.0f-smoothstep(.3f,.85f,freq*f));
        float valley=smoothstep(.45f,.61f,a+.28f*layers);
        t=mix(base*float3(.61f,.56f,.53f),base*float3(1.37f,1.22f,1.05f),valley)*
          (.96f+.18f*layers);
    } else if(sig.x<3.5f) { // Broad basin floors punctuated by brighter rims.
        float floor=1.0f-smoothstep(.39f,.55f,a);
        float rim=1.0f-smoothstep(.01f,.053f,abs(a-.48f));
        t=base*(.83f-.29f*floor+.37f*rim+.16f*regional);
    } else if(sig.x<4.5f) {
        float ridge=smoothstep(.43f,.53f,flow+.44f*(a-.5f));
        t=mix(base*.58f,base*float3(1.31f,1.18f,1.05f),ridge)-base*.25f*seams;
    } else if(sig.x<5.5f) {
        float windCoord=dot(p,normalize(float3(.74f,.35f,.90f)));
        float freq=26.0f+21.0f*sig.y;
        float dunes=sin(freq*windCoord+9.5f*flow+2.2f*a)*
                    (1.0f-smoothstep(.28f,.85f,freq*f));
        t=mix(base*.64f,base*float3(1.34f,1.15f,.90f),regional)*(.96f+.18f*dunes);
    } else if(sig.x<6.5f) {
        float fields=smoothstep(.49f,.60f,a+.32f*(flow-.5f));
        float ejecta=smoothstep(.57f,.68f,flow+.21f*(a-.5f));
        t=mix(base*float3(.78f,.62f,.42f),float3(.82f,.71f,.30f),fields*.77f);
        t=mix(t,float3(.42f,.17f,.10f),ejecta*.63f);
    } else if(sig.x<7.5f) {
        t=mix(base*float3(.59f,.61f,.64f),max(base,float3(.76f,.79f,.83f)),regional*.88f);
        t*=1.0f-.28f*seams*(1.0f-regional);
    } else if(sig.x<8.5f) {
        float crossRift=1.0f-smoothstep(.015f,.06f,abs(a+.35f*(flow-.5f)-.46f));
        t=mix(base,float3(.39f,.28f,.24f),(.58f*seams+.26f*crossRift)*sig.z);
        t+=base*.14f*regional;
    } else if(sig.x<9.5f) {
        float broken=smoothstep(.44f,.60f,a+.39f*abs(flow-.5f));
        t=mix(base*.54f,min(float3(.97f),base*1.29f+float3(.09f)),broken);
    } else if(sig.x<10.5f) {
        float frost=smoothstep(.47f,.60f,a+.15f*abs(p.z)+.14f*(flow-.5f));
        t=mix(base*.69f,float3(.86f,.89f,.92f),.76f*frost);
    } else if(sig.x<11.5f) {
        float deposits=smoothstep(.47f,.57f,a);
        t=base*(.67f+.34f*regional+.24f*deposits);
    } else {
        float boulders=smoothstep(.44f,.57f,flow+.57f*(grit-.5f));
        t=mix(base*.52f,base*1.22f,boulders);
    }
    return clamp(mix(base,t*grain,transition*sig.w),0.0f,1.0f);
}

static float3 aphSignatureAir(float3 p,float f,float seed,float4 sig,float3 base,float incidence) {
    if(sig.x<19.5f || sig.x>26.5f || f>.15f) return base;
    float3 d=p+seed*float3(11.1f,7.5f,23.8f);
    float broad=aphResolvedNoise(d,3.6f*sig.y,f);
    bool quiet=sig.x==21.0f, haze=sig.x==22.0f, storms=sig.x==23.0f;
    bool filaments=sig.x==24.0f, shear=sig.x==25.0f, convective=sig.x==26.0f;
    float stretch=quiet?3.1f:haze?1.2f:filaments?4.7f:2.3f;
    float3 stream=float3(d.xy+(broad-.5f)*float2(1.57f,-.85f),p.z*stretch+seed*3.0f);
    float fronts=aphResolvedNoise(stream,6.0f*sig.y,f*stretch);
    float freq=(quiet?12.0f:haze?5.0f:storms?18.0f:filaments?24.0f:14.5f)*sig.y;
    float phase=freq*(p.z+.62f*(broad-.5f))+5.0f*(fronts-.5f);
    float band=sin(phase)*(1.0f-smoothstep(.28f,.82f,freq*f));
    float coverage=smoothstep(.43f,.62f,.74f*fronts+.26f*broad+.10f*band);
    float contrast=quiet?.18f:haze?.15f:filaments?.43f:.35f;
    float3 cool=base*float3(.66f,.83f,1.17f), warm=base*float3(1.21f,1.06f,.86f);
    float3 v=mix(cool,warm,.48f+.32f*band)*(.86f+contrast*coverage);
    if(haze) {
        v=mix(base*.65f,mix(base,float3(.76f,.82f,.87f),.44f),coverage*.79f)*
          (.98f+.07f*band);
    } else if(storms) {
        float az=6.2831853f*seed;
        float3 storm=normalize(float3(cos(az),sin(az),(broad-.5f)*.82f));
        float2 x=float2(dot(p,float3(-sin(az),cos(az),0)),p.z-storm.z);
        float vortex=exp(-6.8f*dot(x*float2(1,2.1f),x*float2(1,2.1f)))*
                     smoothstep(.25f,.90f,dot(p,storm));
        float spiral=sin(36.0f*dot(x,x)+2.2f*atan2(x.y,x.x+1e-4f))*
                     (1.0f-smoothstep(.28f,.83f,36.0f*f));
        v=mix(v,base*float3(1.37f,.79f,.60f)*(.88f+.18f*spiral),vortex*.64f);
    } else if(shear) {
        float day=smoothstep(-.20f,.79f,incidence);
        v=mix(base*.60f,base*float3(1.38f,.99f,.74f),day*(.52f+.31f*coverage))*(.93f+.14f*band);
    } else if(convective) {
        float cells=1.0f-smoothstep(.017f,.115f,abs(fronts-.51f));
        v=mix(base*.59f,base*1.34f,coverage)*(.88f+.33f*cells);
    }
    return clamp(mix(base,v,sig.w*(1.0f-smoothstep(.055f,.15f,f))),0.0f,1.0f);
}

static float3 aphSignaturePhotosphere(float3 p,float f,float seed,float4 sig,float3 base) {
    // Compact objects and white dwarfs do not inherit solar-type structures.
    if(sig.x<29.5f || sig.x==33.0f || sig.x>34.5f || f>.10f) return base;
    float3 q=p+seed*float3(13.8f,7.7f,21.6f);
    float broad=aphResolvedNoise(q,(sig.x==31.0f?3.0f:6.0f)*sig.y,f);
    float cell=aphResolvedNoise(q+.42f*broad,(sig.x==31.0f?16.0f:36.0f)*sig.y,f);
    float net=(1.0f-smoothstep(.016f,.10f,abs(cell-.50f)));
    float prominence=sig.x==31.0f?.31f:.14f;
    float3 tinted=base*(.96f+prominence*(broad-.5f)+.19f*net+.27f*(cell-.5f));
    if(sig.x==32.0f || sig.x==30.0f) {
        float groups=smoothstep(.54f,.67f,broad)*smoothstep(.47f,.65f,cell)*
                     (1.0f-smoothstep(.68f,.94f,abs(p.z)));
        tinted*=1.0f-groups*(sig.x==32.0f?.48f:.23f);
    }
    if(sig.x==34.0f) {
        float band=sin(24.0f*p.z+9.0f*broad)*(1.0f-smoothstep(.26f,.80f,24.0f*f));
        tinted*=.88f+.32f*cell+.12f*band;
    }
    return mix(base,tinted,sig.w*(1.0f-smoothstep(.025f,.10f,f)));
}
#endif
