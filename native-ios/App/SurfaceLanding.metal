#include <metal_stdlib>
using namespace metal;

// Isolated on-demand local scene. All values are in km; topography and
// atmospheric optical depths are illustrative priors, not NASA elevation data.
struct LandingUniforms {
    float4 viewport;  // width, height, unused, unused
    float4 camera;    // east, north, altitude above ground (km), yaw
    float4 scene;     // pitch, sun elevation, planet radius, relief
    float4 low;       // lowland colour, material
    float4 high;      // highland colour, seed
    float4 air;       // optical depths RGB, Mie optical depth
    float4 lighting;  // Rayleigh scale height, sun angular radius, unused, unused
};

struct LandingVertex { float4 pos [[position]]; };
vertex LandingVertex aphLandingVertex(uint id [[vertex_id]]) {
    const float2 p[3]={float2(-1,-1),float2(3,-1),float2(-1,3)};
    return {float4(p[id],0,1)};
}

static float landingHash(float2 p) {
    float3 q=fract(float3(p.x,p.y,p.x)*0.1031f);
    q+=dot(q,q.yzx+33.33f);
    return fract((q.x+q.y)*q.z);
}
static float landingNoise(float2 p) {
    float2 i=floor(p), f=fract(p);
    f=f*f*(3.0f-2.0f*f);
    return mix(mix(landingHash(i),landingHash(i+float2(1,0)),f.x),
               mix(landingHash(i+float2(0,1)),landingHash(i+float2(1,1)),f.x),f.y);
}
static float landingFBM(float2 p) {
    float v=0.56f*landingNoise(p);
    p=float2(1.62f*p.x-1.18f*p.y,1.18f*p.x+1.62f*p.y);
    v+=0.28f*landingNoise(p);
    p=float2(1.62f*p.x-1.18f*p.y,1.18f*p.x+1.62f*p.y);
    v+=0.16f*landingNoise(p);
    return v;
}
// Stable local bowl and uplifted rim, faded at cell boundaries.
static float landingCrater(float2 p) {
    float2 i=floor(p),f=fract(p);
    float2 center=float2(0.38f+0.24f*landingHash(i+17.0f),
                         0.38f+0.24f*landingHash(i+51.0f));
    float size=0.18f+0.11f*landingHash(i+96.0f);
    float r=length(f-center)/size;
    float bowl=-0.64f*max(0.0f,1.0f-r*r);
    float rim=0.24f*exp(-pow((r-1.0f)*9.0f,2.0f))*(1.0f-smoothstep(1.1f,1.3f,r));
    return bowl+rim;
}
static float landingTerrain(float2 p,constant LandingUniforms& u) {
    float2 q=p+float2(u.high.w*1.97f,u.high.w*3.21f);
    float broad=landingFBM(q*0.39f);
    float ridged=1.0f-abs(2.0f*landingNoise(q*0.66f)-1.0f);
    float mid=landingNoise(q*2.0f);
    float fine=landingNoise(q*13.0f);
    int kind=int(u.low.w+0.5f);
    float h=(broad*0.74f+ridged*ridged*0.18f+mid*0.06f+fine*0.02f-0.36f)*u.scene.w;
    if(kind==0 || kind==2 || kind==4) {
        h+=u.scene.w*(0.17f*landingCrater(q*0.55f)+0.022f*landingCrater(q*3.1f));
    } else if(kind==3) {
        // Ice fissures: narrow dark troughs; not a map of actual cracks.
        float line=abs(landingNoise(q*2.6f)-0.5f);
        h-=0.045f*u.scene.w*(1.0f-smoothstep(0.01f,0.075f,line));
    } else if(kind==5) {
        float ripples=sin(q.x*38.0f+q.y*8.0f+6.0f*landingNoise(q*0.63f));
        h+=0.025f*u.scene.w*ripples;
    }
    // Spherical drop across a short tangent patch; bounded UI travel and finite
    // visibility keep this approximation local rather than inventing a globe mesh.
    float radius=max(u.scene.z,1.0f);
    return h-dot(p,p)/(2.0f*radius);
}
static float landingGap(float3 p,constant LandingUniforms& u) {
    return p.y-landingTerrain(p.xz,u);
}
static float landingHit(float3 ro,float3 rd,constant LandingUniforms& u) {
    // Conservative adaptive heightfield steps, fixed workload, short local range.
    if(rd.y>0.42f && ro.y>u.scene.w*0.9f) return -1.0f;
    float previous=0.0f,t=0.003f;
    for(int i=0;i<64;i++) {
        float gap=landingGap(ro+rd*t,u);
        if(gap<=0.0f) {
            float lo=previous,hi=t;
            for(int j=0;j<6;j++) {
                float m=(lo+hi)*0.5f;
                if(landingGap(ro+rd*m,u)>0.0f) lo=m; else hi=m;
            }
            return (lo+hi)*0.5f;
        }
        previous=t;
        t+=clamp(gap/(0.85f+abs(rd.y)),0.006f,2.5f);
        if(t>72.0f) break;
    }
    return -1.0f;
}
static float3 landingGroundNormal(float2 p,constant LandingUniforms& u) {
    const float e=0.0035f;
    float dx=landingTerrain(p+float2(e,0),u)-landingTerrain(p-float2(e,0),u);
    float dz=landingTerrain(p+float2(0,e),u)-landingTerrain(p-float2(0,e),u);
    return normalize(float3(-dx,2.0f*e,-dz));
}
static float3 landingAlbedo(float2 p,float3 n,constant LandingUniforms& u) {
    float2 q=p+u.high.w*1.71f;
    float patch=landingFBM(q*1.7f);
    float grit=landingNoise(q*180.0f);
    float gravel=landingNoise(q*850.0f);
    float steep=1.0f-n.y;
    float mixValue=smoothstep(0.22f,0.77f,patch+0.2f*steep);
    int kind=int(u.low.w+0.5f);
    if(kind==3) {
        float line=abs(landingNoise(q*2.6f)-0.5f);
        mixValue=0.25f*mixValue+0.75f*smoothstep(0.012f,0.065f,line);
    }
    float3 albedo=mix(u.low.xyz,u.high.xyz,mixValue)*(0.80f+0.29f*grit+0.10f*gravel);
    if(kind==1) {
        float rock=smoothstep(0.16f,0.48f,steep)*0.75f;
        albedo=mix(albedo,float3(0.33f,0.31f,0.28f),rock);
    }
    return albedo;
}
// Surface-normal optical depth approximation for slant solar paths.
static float3 landingSolarT(float height,float mu,constant LandingUniforms& u) {
    float h=u.lighting.x;
    if(h<=0.0f) return float3(mu>0.0f?1.0f:0.0f);
    float radius=max(u.scene.z,1.0f);
    float horizonDip=sqrt(max(0.0f,2.0f*height/radius));
    if(mu < -horizonDip) return float3(0);
    float airmass=1.0f/max(0.035f,sqrt(max(0.0f,mu)*max(0.0f,mu)+2.0f*h/radius));
    float rDensity=exp(-max(0.0f,height)/h);
    float mDensity=exp(-max(0.0f,height)/(0.35f*h));
    return exp(-airmass*(u.air.xyz*rDensity+u.air.www*mDensity));
}
static float landingShellExit(float3 planetOrigin,float3 ray,float outerRadius) {
    float r=length(planetOrigin);
    float b=dot(planetOrigin,ray);
    float difference=max(0.001f,(outerRadius-r)*(outerRadius+r));
    float root=sqrt(max(0.0f,b*b+difference));
    return b>0.0f?difference/max(0.001f,root+b):root-b;
}
struct LandingMedium { float3 light;float3 transmittance; };
static LandingMedium landingScatter(float3 ro,float3 rd,float3 sun,float limit,constant LandingUniforms& u) {
    LandingMedium out;
    out.light=float3(0);out.transmittance=float3(1);
    const float h=u.lighting.x;
    if(h<=0.0f || limit<=0.0f)return out;
    float3 planetOrigin=ro+float3(0,u.scene.z,0);
    float reach=min(limit,landingShellExit(planetOrigin,rd,u.scene.z+8.0f*h));
    const float g=0.72f;
    const float mu=clamp(dot(rd,sun),-1.0f,1.0f);
    float rayPhase=0.75f*(1.0f+mu*mu);
    float miePhase=(1.0f-g*g)/pow(max(0.025f,1.0f+g*g-2.0f*g*mu),1.5f);
    float3 optical=float3(0);
    float start=0.0f;
    // Exponential density on the spherical shell, quadrature concentrated near
    // the observer; phase functions distinguish Rayleigh and aerosol scattering.
    for(int i=0;i<9;i++){
        float f=(float(i)+1.0f)/9.0f;
        float end=reach*f*f;
        float ds=end-start;
        float3 p=planetOrigin+rd*((end+start)*0.5f);
        float height=max(0.0f,length(p)-u.scene.z);
        float rhoR=exp(-height/h);
        float rhoM=exp(-height/(0.35f*h));
        float3 betaR=u.air.xyz*(rhoR/h);
        float3 betaM=u.air.www*(rhoM/(0.35f*h));
        float3 extinction=(betaR+betaM)*ds;
        float3 viewT=exp(-optical-extinction*0.5f);
        float3 sunT=landingSolarT(height,dot(normalize(p),sun),u);
        out.light+=viewT*sunT*(betaR*rayPhase+betaM*miePhase)*ds*0.85f;
        optical+=extinction;
        start=end;
    }
    out.transmittance=exp(-optical);
    return out;
}
static float3 landingStars(float3 rd) {
    // Only visible on airless/night backgrounds, tied to direction rather than pixel.
    float2 p=float2(atan2(rd.x,rd.z),asin(clamp(rd.y,-1.0f,1.0f)))*220.0f;
    float2 cell=floor(p);float h=landingHash(cell);
    float center=1.0f-smoothstep(0.035f,0.17f,length(fract(p)-0.5f));
    return float3(0.55f,0.68f,0.85f)*center*step(0.997f,h);
}
static float3 landingSky(float3 ro,float3 rd,float3 sun,constant LandingUniforms& u) {
    LandingMedium a=landingScatter(ro,rd,sun,10000.0f,u);
    float3 sky=a.light*4.2f+landingStars(rd)*a.transmittance*0.35f;
    float angle=acos(clamp(dot(rd,sun),-1.0f,1.0f));
    float aa=max(0.0004f,1.6f/max(u.viewport.y,1.0f));
    float disk=1.0f-smoothstep(max(0.0f,u.lighting.y-aa),u.lighting.y+aa,angle);
    float visible=step(0.0f,sun.y);
    sky+=float3(1.0f,0.96f,0.83f)*a.transmittance*disk*10.0f*visible;
    if(int(u.low.w+0.5f)==1 && rd.y>0.015f && ro.y<2.1f) {
        float travel=(2.1f-ro.y)/rd.y;
        float2 q=(ro+rd*travel).xz;
        float coverage=smoothstep(0.54f,0.74f,landingFBM(q*0.50f+u.high.w));
        coverage*=1.0f-smoothstep(16.0f,50.0f,travel);
        float3 cloudLight=mix(float3(0.3f,0.37f,0.48f),float3(1.2f,1.15f,1.04f),smoothstep(0.0f,0.5f,sun.y));
        sky=mix(sky,cloudLight,0.82f*coverage);
    }
    return sky;
}
static float landingShadow(float3 p,float3 sun,constant LandingUniforms& u) {
    if(sun.y<=0.0f)return 0.0f;
    float result=1.0f;
    for(int i=0;i<6;i++) {
        float distance=0.018f*pow(2.1f,float(i));
        float3 sample=p+sun*distance+float3(0,0.005f,0);
        float gap=landingGap(sample,u);
        result=min(result,clamp(gap/(0.012f+0.07f*distance),0.0f,1.0f));
    }
    return max(0.05f,result);
}
fragment float4 aphLandingFragment(LandingVertex in [[stage_in]],constant LandingUniforms& u [[buffer(0)]]) {
    float2 uv=(in.pos.xy/u.viewport.xy)*2.0f-1.0f;
    uv.y=-uv.y;uv.x*=u.viewport.x/max(u.viewport.y,1.0f);
    float yaw=u.camera.w,pitch=u.scene.x;
    float3 forward=float3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch));
    float3 right=float3(cos(yaw),0,-sin(yaw));
    float3 up=normalize(cross(forward,right));
    float3 rd=normalize(forward+0.68f*(right*uv.x+up*uv.y));
    float2 origin=u.camera.xy;
    float3 ro=float3(origin.x,landingTerrain(origin,u)+u.camera.z,origin.y);
    float sunAngle=u.scene.y;
    float3 sun=normalize(float3(cos(sunAngle)*0.62f,sin(sunAngle),cos(sunAngle)*0.7846f));
    float t=landingHit(ro,rd,u);
    float3 color;
    if(t<0.0f){
        color=landingSky(ro,rd,sun,u);
    }else{
        float3 p=ro+rd*t;
        float3 n=landingGroundNormal(p.xz,u);
        float3 albedo=landingAlbedo(p.xz,n,u);
        float surfaceH=max(0.0f,length(p+float3(0,u.scene.z,0))-u.scene.z);
        float3 direct=landingSolarT(surfaceH,sun.y,u);
        float diffuse=max(u.lighting.x>0.0f?0.23f:0.045f,0.0f);
        int kind=int(u.low.w+0.5f);
        if(kind==4 || kind==5)diffuse=0.46f*max(0.22f,sun.y+0.1f);
        float3 bounced=albedo*(diffuse+max(0.0f,dot(n,sun))*direct*2.2f*landingShadow(p,sun,u));
        LandingMedium medium=landingScatter(ro,rd,sun,t,u);
        color=bounced*medium.transmittance+medium.light*4.2f;
    }
    // SDR output, soft shoulder for directly illuminated sky and landscape.
    color=max(float3(0),color);
    color=1.0f-exp(-1.25f*color);
    color=pow(clamp(color,float3(0),float3(1)),float3(0.454545f));
    return float4(color,1);
}
