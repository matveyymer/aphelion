#ifndef APHELION_SOLID_TERRAIN
#define APHELION_SOLID_TERRAIN

static bool aphFrozenStyle(float style) {
    return style==aphMaterialFrost || style==aphMaterialIceHighlands ||
           style==aphMaterialIceFractures || style==aphMaterialIceBasin;
}

struct AphLandform { float elevation, crest, basin, rift; };

static AphLandform aphLandform(float3 p,float footprint,float4 pr,float4 tr,float style) {
    float3 q=p+pr.y*float3(9.13f,5.75f,17.36f);
    float scale=max(tr.x,.55f);
    float broad=aphResolvedNoise(q,2.7f*scale,footprint);
    float fold=aphResolvedNoise(q+float3(1.17f,.39f,-1.4f)*broad,7.6f*scale,footprint);
    float crest=1.0f-smoothstep(.025f,.19f,abs(fold-.50f));
    float basin=1.0f-smoothstep(.38f,.51f,broad+.24f*(fold-.50f));
    float upland=smoothstep(.49f,.66f,broad+.22f*(fold-.50f));
    float rift=(1.0f-smoothstep(.011f,.058f,abs(fold-.518f)))*
               (1.0f-smoothstep(.20f,.75f,footprint*13.0f*scale));
    float h=.46f*broad+.41f*fold;
    if(style==aphMaterialIceHighlands) {
        h=.31f*broad+.54f*upland*(.28f+.72f*crest*crest)+.13f*fold;
    } else if(style==aphMaterialIceFractures) {
        h=.39f*broad+.22f*fold+.14f*crest-.21f*rift;
    } else if(style==aphMaterialIceBasin) {
        h=mix(.15f+.09f*fold,.26f+.46f*upland+.15f*crest,1.0f-basin);
    } else if(style==aphMaterialFrost) {
        h=.30f*broad+.17f*fold+.14f*upland*crest;
    } else if(style==aphMaterialEscarpments || style==aphMaterialBaked) {
        h=.26f*broad+.25f*smoothstep(.47f,.55f,broad)+.21f*fold-.13f*rift;
    } else if(style==aphMaterialImpacts) {
        h=.32f*broad+.22f*fold;
    }
    return {h,crest,basin,rift};
}

struct AphTerrain { float height, contrast, frost, rift, crater, crest; };

static AphTerrain aphTerrain(float3 p,float f,float4 pr,float4 tr,float style,bool ice) {
    AphLandform form=aphLandform(p,f,pr,tr,style);
    float3 q=p+pr.y*float3(4.16f,16.57f,8.25f);
    float grain=aphResolvedNoise(q,31.0f*max(tr.x,.55f),f);
    float dust=aphResolvedNoise(q+grain*.18f,12.0f,f);
    // One resolved crater octave, reserved for materials where impacts matter.
    float crater=0.0f;
    if(f<.020f && (style==aphMaterialImpacts || !ice)) {
        crater=aphCrater(q*(style==aphMaterialImpacts ? 4.3f+2.1f*pr.y : 6.7f))*
               (1.0f-smoothstep(.009f,.020f,f));
        if(style!=aphMaterialImpacts) crater*=.47f;
    }
    float pole=smoothstep(.62f,.94f,abs(p.z)+.5f*(dust-.5f));
    float cold=pr.w>0.0f?1.0f-smoothstep(155.0f,245.0f,pr.w):.55f;
    float frostCoverage=style==aphMaterialFrost ? .59f+.16f*cold : .21f+.18f*cold;
    float frost=smoothstep(.29f,.69f,frostCoverage+.46f*(dust-.5f)+.23f*pole+
                           (style==aphMaterialIceBasin?.42f*form.basin:.39f*form.elevation));
    return {form.elevation, .57f*dust+.43f*grain, frost, form.rift, crater, form.crest};
}

static float3 aphTerrainAlbedo(AphTerrain m,float3 color,float4 pr,float style,bool ice) {
    if(ice) {
        bool fromCatalog=pr.x==1.0f;
        float3 base=mix(color,float3(.40f,.49f,.56f),fromCatalog?.15f:.62f);
        float3 pale=mix(color,float3(.83f,.89f,.95f),fromCatalog?.27f:.77f);
        float rifts=(style==aphMaterialIceFractures?.30f:.12f)*m.rift;
        float terraces=(style==aphMaterialIceHighlands?.27f:.11f)*m.crest;
        return clamp(mix(base*.67f,pale,m.frost)*
               (.85f+.39f*(m.contrast-.43f)+terraces-rifts+.27f*m.crater),0.0f,1.0f);
    }
    bool hot=style==aphMaterialBaked || style==aphMaterialLava;
    float3 dark=mix(color,hot?float3(.20f,.13f,.105f):float3(.26f,.245f,.225f),.60f);
    float3 light=mix(color,hot?float3(.60f,.32f,.19f):float3(.69f,.61f,.49f),.51f);
    float shelf=smoothstep(.17f,.49f,m.height+.14f*(m.contrast-.5f));
    float tint=mix(shelf,smoothstep(.39f,.62f,m.contrast),style==aphMaterialEscarpments?.24f:.56f);
    float impact=style==aphMaterialImpacts ? .74f:.30f;
    return clamp(mix(dark,light,tint)*(.86f+.38f*(m.contrast-.4f)+m.crater*impact-.16f*m.rift),0.0f,1.0f);
}

static float3 aphTerrainNormal(float3 p,float f,float4 pr,float4 tr,float style,float height) {
    // Shader slopes, not elevation geometry. Keep relief energy bounded and
    // fade it away smoothly before terrain starts to alias at map scale.
    float fade=1.0f-smoothstep(.010f,.022f,f);
    if(fade<=0.0f) return p;
    float3 t=normalize(cross(abs(p.z)<.86f?float3(0,0,1):float3(0,1,0),p));
    float3 b=cross(p,t);
    float e=clamp(1.65f*f,.0035f,.030f);
    float du=(aphLandform(normalize(p+t*e),f,pr,tr,style).elevation-height)/e;
    float dv=(aphLandform(normalize(p+b*e),f,pr,tr,style).elevation-height)/e;
    float strength=(style==aphMaterialIceHighlands ? .064f:style==aphMaterialFrost ? .033f:.047f)*
                   fade/sqrt(max(.28f,tr.w));
    return normalize(p-clamp(strength*(du*t+dv*b),-.64f,.64f));
}
#endif
