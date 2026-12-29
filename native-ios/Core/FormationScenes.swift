import Foundation

// Illustrative restricted encounter: two extended potentials, massless disc tracers.
// Qualitative precedent: Toomre & Toomre (1972), Galactic Bridges and Tails,
// https://www.giss.nasa.gov/pubs/abs/to03000u.html
// The legacy soft cores, halo term and empirical drag are not a hydrodynamic fit.
// Optical inspiration: https://science.nasa.gov/asset/hubble/antennae-galaxies/
struct GalaxyScene {
    struct Core {
        var p,v: Vector
        var mass: Double = 1
    }
    struct Star {
        var p,v,color: Vector
        var alpha,size: Double
    }
    private(set) var cores = [
        Core(p:Vector(-9,0,3),v:Vector(0.2,0,-0.17)),
        Core(p:Vector(9,0,-3),v:Vector(-0.2,0,0.17))
    ]
    private(set) var stars: [Star] = []
    private(set) var time = 0.0
    private(set) var merged = false
    private(set) var closestPassage = 20.0
    private var mergerTime: Double?
    private struct TidalKnot {
        var p,v: Vector
        let origin: Int
        let initialRadius,brightness: Double
        var tidalMemory=0.0
    }
    private var tidalKnots:[TidalKnot]=[]

    init(perGalaxy: Int = 8000) {
        let count = max(1,min(36_000,perGalaxy))
        stars.reserveCapacity(count*2)
        let lightScale = min(2.1,pow(16_000.0/Double(count),0.46))
        let primary=DiskLook(inclination:1.08,node:0.54,scale:1.18,pitch:0.26,armNoise:0.30,spin:-1,warm:false)
        let companion=DiskLook(inclination:0.46,node:2.31,scale:0.99,pitch:0.37,armNoise:0.36,spin:1,warm:true)
        var cold=SceneRandom(state:0x8f49e617), warm=SceneRandom(state:0x71b45cb3)
        for _ in 0..<count {
            stars.append(Self.seed(look:primary, core:cores[0], lightScale:lightScale, rng:&cold))
            stars.append(Self.seed(look:companion, core:cores[1], lightScale:lightScale, rng:&warm))
        }
        // Gravity-driven associations share the same staged forces in both paths.
        var tracers=SceneRandom(state:0x54a7_81f2)
        tidalKnots.reserveCapacity(192)
        for (index,look) in [primary,companion].enumerated() {
            for group in 0..<24 {
                let r=2.0+3.1*tracers.next()
                let branch=group.isMultiple(of:2) ? 0.0:Double.pi
                let phase=branch+log(r/(look.warm ? 1.04:0.38))/look.pitch
                for _ in 0..<4 {
                    let rr=r+0.14*tracers.gauss(), phi=phase+0.11*tracers.gauss()
                    let local=Vector(rr*cos(phi),0.065*tracers.gauss(),rr*sin(phi))
                    let t=look.spin*Self.circularSpeed(rr)/rr
                    let v=Vector(t*local.z,0.009*tracers.gauss(),-t*local.x)
                    tidalKnots.append(TidalKnot(p:cores[index].p+look.rotated(local),
                                                v:cores[index].v+look.rotated(v),origin:index,
                                                initialRadius:norm(local),brightness:tracers.next()))
                }
            }
        }
    }

    private static func circularSpeed(_ r:Double)->Double {
        let r2=r*r
        return sqrt(r2*(1/pow(r2+0.1225,1.5)+0.34/((r2+2.56)*(1+r2/49))))
    }

    private struct DiskLook {
        let inclination,node,scale,pitch,armNoise,spin: Double
        let warm: Bool

        func rotated(_ p: Vector) -> Vector {
            let y=p.y*cos(inclination)-p.z*sin(inclination)
            let z=p.y*sin(inclination)+p.z*cos(inclination)
            return Vector(p.x*cos(node)+z*sin(node),y,-p.x*sin(node)+z*cos(node))
        }
    }

    private static func seed(look:DiskLook,core:Core,lightScale:Double,rng:inout SceneRandom)->Star {
        let population=rng.next(), f=rng.next()
        let dustJitter=rng.gauss()
        let turn=2*Double.pi
        let plume=population>=0.90
        let oldDisc=population>=0.70 && !plume
        let bulge=population<(look.warm ? 0.18:0.115)
        var p=Vector.zero, color=Vector.zero, alpha=0.0, size=0.0
        var dispersion=0.014

        if bulge {
            // Compact, thick older population; the companion also has a bright bar.
            let azimuth=turn*rng.next(), latitude=2*rng.next()-1
            let planar=sqrt(max(0,1-latitude*latitude))
            let r=0.045+0.42*(abs(rng.gauss())+0.30*rng.next())
            p=Vector(r*planar*cos(azimuth)*(look.warm ? 1.7:1.03),
                     r*latitude*(look.warm ? 0.46:0.67),r*planar*sin(azimuth)*0.83)
            let heat=exp(-norm(p)*1.45)
            color=look.warm ? Vector(1,0.60+0.24*heat,0.32+0.23*heat)
                            : Vector(1,0.72+0.18*heat,0.44+0.28*heat)
            alpha=(look.warm ? 0.34:0.31)+0.25*f
            size=0.022+0.028*f*f
            dispersion=0.037
        } else {
            let armTracer=population<(look.warm ? 0.66:0.70)
            let bar=look.warm && population<0.33
            let u=max(0.000001,rng.next())
            let r:Double
            if plume {
                // A broad, near-circular outer population stretches into tidal tails.
                r=look.scale*(2.25+3.40*pow(rng.next(),0.90))
            } else if bar {
                r=0.27+1.33*sqrt(rng.next())
            } else {
                let scale=look.scale*(armTracer ? 0.89:0.96)
                let sample=0.20-scale*log(u*(0.20+0.80*rng.next()))
                // A smooth outer taper, not a pile of stars at one clipped radius.
                r=0.19+5.65*(1-exp(-(sample-0.19)/5.65))
            }
            let arm=rng.next()<0.5 ? 0.0:Double.pi
            let root=max(r,0.28)
            let wind=log(root/(look.warm ? 1.04:0.38))/look.pitch
            let kink=0.15*sin(root*2.5)+0.07*sin(root*6.4+arm)
            let branch=sin(4.5*root+arm)>0.32 && f>0.76 && !bar
            let spur=branch ? (look.warm ? 0.12:0.26):0.0
            let lane=look.armNoise*dustJitter*(0.71+0.48/(0.48+r))+spur
            let shoulder=armTracer && f>0.65 ? (f-0.65)*(look.warm ? 0.8:1.15):0
            let theta:Double
            if bar {
                theta=arm+(0.18+0.19/(0.25+r))*dustJitter
            } else if armTracer || plume && f<0.60 {
                theta=arm+wind+kink+lane+shoulder
            } else {
                theta=turn*rng.next()
            }
            let flare=1+0.20*r+0.13*max(0,r-2.4)*max(0,r-2.4)
            let height=(look.warm ? 0.078:0.058)*flare*(oldDisc ? 1.7:1)
            p=Vector(r*cos(theta),rng.gauss()*height,r*sin(theta))
            if plume {
                // Muted diffuse material and faint stars are co-moving test tracers,
                // not a gas/hydrodynamics simulation.
                color=look.warm ? Vector(0.85,0.56+0.15*f,0.39)
                                : Vector(0.34+0.29*f,0.53+0.20*f,0.90)
                alpha=0.016+0.083*f*f
                size=0.052+0.14*pow(1-f,2)
                dispersion=0.011
            } else if !bar && armTracer && r>0.68 && f<0.044 {
                // Rare small star-forming knots; the contrast comes from neighboring
                // blue/white stars, not from large opaque magenta circles.
                color=look.warm ? Vector(1,0.56,0.44):Vector(1,0.50,0.67)
                alpha=0.24+0.24*rng.next()
                size=0.042+0.035*rng.next()
            } else {
                let dustAxis = -0.37+0.14*sin(root*5.9+arm)
                let dust=(!bar && armTracer) ? exp(-pow((dustJitter-dustAxis)/0.30,2)) : 0
                let gap=(1-0.86*dust)*(0.81+0.19*cos(9.5*root+2.3*theta))
                let young = !bar && armTracer && f<(look.warm ? 0.35:0.59)
                if young {
                    let t=rng.next()
                    color=Vector(0.49+0.45*t,0.70+0.26*t,1)
                } else {
                    let t=rng.next()
                    color=look.warm ? Vector(1,0.58+0.30*t,0.30+0.30*t)
                                    : Vector(1,0.72+0.24*t,0.54+0.33*t)
                }
                alpha=(armTracer ? 0.32:0.13)*gap+(young ? 0.32:0.18)*f*f*gap
                size=oldDisc ? 0.066+0.078*f : 0.018+0.039*f*f+(young ? 0.009:0)
                if oldDisc {alpha *= 0.40;dispersion=0.027}
            }
        }
        let rr=max(0.048,hypot(p.x,p.z))
        let tangent=look.spin*circularSpeed(rr)/rr
        let v=Vector(tangent*p.z+dispersion*rng.gauss(),
                     0.62*dispersion*rng.gauss(), -tangent*p.x+dispersion*rng.gauss())
        return Star(p:look.rotated(p)+core.p,v:look.rotated(v)+core.v,
                    color:color,alpha:alpha*lightScale,size:size)
    }

    static func field(_ p:Vector,_ core:Core)->Vector {
        let d=p-core.p,s2=dot(d,d),q=s2+0.1225
        let k=core.mass/(q*sqrt(q))+0.34*core.mass/((s2+2.56)*(1+s2/49))
        return -k*d
    }
    // Record the double-precision core states at each kick stage. Both CPU
    // reference and Metal compute stars use exactly these same core states.
    mutating func coreStep(_ h:Double)->[[Core]] {
        guard h>0,h.isFinite else{return []}
        let w1=1.3512071919596578,w0 = -1.7024143839193153
        let drift=[w1/2,(w0+w1)/2,(w0+w1)/2,w1/2],kick=[w1,w0,w1]
        var stages:[[Core]]=[]
        for stage in 0..<4 {
            let dt=drift[stage]*h
            for i in cores.indices {cores[i].p += dt*cores[i].v}
            if stage<3 {
                let a=cores[0],b=cores[1],dt=kick[stage]*h
                stages.append([a,b])
                cores[0].v += dt*Self.field(a.p,b)
                if !merged {cores[1].v += dt*Self.field(b.p,a)}
            }
        }
        if !merged {
            let d=cores[0].p-cores[1].p,v=cores[0].v-cores[1].v
            let d2=dot(d,d),f=0.05*exp(-d2/(2*3.4*3.4))*h
            cores[0].v -= f*v;cores[1].v += f*v
            if d2<0.09 && norm(v)<0.35 {
                let p=(cores[0].p+cores[1].p)/2,w=(cores[0].v+cores[1].v)/2
                cores=[Core(p:p,v:w,mass:2),Core(p:p,v:w,mass:0)]
                merged=true
            }
        }
        time += h
        closestPassage=min(closestPassage,norm(cores[0].p-cores[1].p))
        if merged && mergerTime == nil {mergerTime=time}
        let middle=stages[1]
        let companionFieldAtCore=[Self.field(middle[0].p,middle[1]),Self.field(middle[1].p,middle[0])]
        let tidalDecay=exp(-h/12)
        for i in tidalKnots.indices {
            var knot=tidalKnots[i]
            for j in 0..<4 {
                knot.p += (drift[j]*h)*knot.v
                if j<3 {
                    let pair=stages[j]
                    let own=Self.field(knot.p,pair[knot.origin])
                    let other=Self.field(knot.p,pair[1-knot.origin])
                    knot.v += (kick[j]*h)*(own+other)
                    if j==1 && !merged {
                        let differential=norm(other-companionFieldAtCore[knot.origin])
                        let strength=differential/(0.022+norm(own))
                        knot.tidalMemory=max(knot.tidalMemory*tidalDecay,smoothScene((strength-0.06)/0.65))
                    } else if j==1 {knot.tidalMemory *= tidalDecay}
                }
            }
            tidalKnots[i]=knot
        }
        return stages
    }
    mutating func step(_ h:Double) {
        let stages=coreStep(h)
        guard stages.count==3 else{return}
        let w1=1.3512071919596578,w0 = -1.7024143839193153
        let drift=[w1/2,(w0+w1)/2,(w0+w1)/2,w1/2],kick=[w1,w0,w1]
        for i in stars.indices {
            var s=stars[i]
            for stage in 0..<4 {
                s.p += (drift[stage]*h)*s.v
                if stage<3 {
                    let a=stages[stage][0],b=stages[stage][1]
                    s.v += (kick[stage]*h)*(Self.field(s.p,a)+Self.field(s.p,b))
                }
            }
            stars[i]=s
        }
    }
    mutating func advance(_ dt:Double) {
        guard dt>0,dt.isFinite else{return}
        let n=max(1,Int(ceil(min(dt,4)/0.06))),h=min(dt,4)/Double(n)
        for _ in 0..<n {step(h)}
    }
    // Emissions follow stripped trajectories, never a line imposed between
    // the cores. This does not integrate gas or the formation of stars.
    func tidalParticles()->[SceneParticle] {
        let encounter=smoothScene((8.6-closestPassage)/5.1)
        guard encounter>0.001 else{return []}
        var out:[SceneParticle]=[]
        out.reserveCapacity(tidalKnots.count)
        for knot in tidalKnots {
            let r=norm(knot.p-cores[knot.origin].p)
            let release=smoothScene((r-knot.initialRadius*1.18-0.18)/1.55)
            let persistence=1-0.65*smoothScene((r-12)/23)
            let trace=0.46+0.54*knot.tidalMemory
            let a=release*encounter*persistence*trace*(0.075+0.29*knot.brightness*knot.brightness)
            if a<0.004 {continue}
            let c:Vector=knot.origin==1 ? Vector(1,0.72,0.50):Vector(0.60,0.82,1)
            let spread=0.061+0.096*knot.brightness+0.053*smoothScene((r-5)/8)
            out.append(SceneParticle(knot.p,c.x,c.y,c.z,a,spread))
        }
        return out
    }

    func coreParticles()->[SceneParticle] {
        var out:[SceneParticle]=[]
        out.reserveCapacity(6)
        let remnant=mergerTime.map{smoothScene((time-$0)/8)} ?? 0
        // Optical layers, not a separation-triggered flare or nucleus dynamics.
        for (i,c) in cores.enumerated() where c.mass>0 {
            let base:Vector=i==0 ? Vector(0.62,0.74,1):Vector(1,0.53,0.26)
            let rim=base+remnant*(Vector(1,0.68,0.42)-base)
            let source:Vector=i==0 ? Vector(0.86,0.92,1):Vector(1,0.81,0.56)
            let inner=source+remnant*(Vector(1,0.90,0.72)-source)
            out.append(SceneParticle(c.p,rim.x,rim.y,rim.z,0.058+0.036*remnant,0.35+0.20*remnant))
            out.append(SceneParticle(c.p,inner.x,inner.y,inner.z,0.28+0.12*remnant,0.125+0.055*remnant))
            out.append(SceneParticle(c.p,1,0.96,0.88,0.93+0.33*remnant,0.045+0.017*remnant))
        }
        return out
    }

    func particles()->[SceneParticle] {
        var particles=stars.map{SceneParticle($0.p,$0.color.x,$0.color.y,$0.color.z,$0.alpha,$0.size)}
        particles.append(contentsOf:tidalParticles())
        particles.append(contentsOf:coreParticles())
        return particles
    }
}

// Dimensionless collapse model. Existing mass/viscosity/accretion integration
// drives the bodies; the new cloud, gas lanes, glow and jets are illustrative.
struct FormationScene {
    struct Grain { var p,v:Vector;var alive=true }
    struct Embryo { var p,v:Vector;var mass:Double }
    struct Giant {
        let mass,a0,a1:Double
        let color:Vector
        var theta,a,currentMass:Double
        var p:Vector
    }
    struct Jet {let phase,side,width,angle,speed:Double}
    private struct Vapor {
        let longitude, radius, height, shade: Double
    }
    private var rng=SceneRandom()
    private let vapor: [Vapor]
    private let wisps: [Vapor]
    // Illustrative gas streaks are sampled independently and never enter the forces.
    private struct StreamSeed {
        let arm, travel, width, hue, drift: Double
    }
    private let streams: [StreamSeed]
    private let renderDensity: Double
    private(set) var grains:[Grain]=[]
    private(set) var embryos:[Embryo]=[]
    private(set) var giants:[Giant]=[]
    private var jets:[Jet]=[]
    private var counts=Array(repeating:0.0,count:202),enclosed=Array(repeating:0.0,count:202)
    private var frame=0
    private(set) var time=0.0
    private(set) var stellarMass=0.004
    private let grainMass:Double
    private let dustMass=4e-8
    init(count:Int=6000) {
        let n=max(1,min(24000,count))
        grainMass=1/Double(n)
        renderDensity=min(2,sqrt(6_000/Double(n)))
        // A second seed keeps visual layers independent from simulation noise.
        var art=SceneRandom(state:0x2849_c6d3)
        var gas: [Vapor]=[]
        gas.reserveCapacity(1350)
        for i in 0..<1350 {
            let r=0.65+17.65*pow(art.next(),1.4)
            let cluster=Double(i%12)*Double.pi/6
            let theta=cluster+0.6*art.gauss()+0.45*log(max(r,0.65))
            gas.append(Vapor(longitude:theta,radius:r,height:art.gauss(),shade:art.next()))
        }
        vapor=gas
        var cloud: [Vapor]=[]
        cloud.reserveCapacity(680)
        for i in 0..<680 {
            let warp=Double(i%11)*2*Double.pi/11
            cloud.append(Vapor(longitude:warp+0.60*art.gauss(),radius:5+26*art.next(),
                               height:art.gauss(),shade:art.next()))
        }
        wisps=cloud
        var ribbons: [StreamSeed]=[]
        ribbons.reserveCapacity(480)
        for i in 0..<480 {
            let arm=Double(i%4)*Double.pi/2
            let f=(Double(i/4)+art.next())/120
            ribbons.append(StreamSeed(arm:arm,travel:f,width:art.gauss(),hue:art.next(),drift:0.85+0.30*art.next()))
        }
        streams=ribbons
        var cl:[(Vector,Double)]=[]
        for _ in 0..<70 {
            let r=30*pow(rng.next(),0.7),c=rng.next()*2-1,s=sqrt(1-c*c),t=rng.next()*6.2832
            cl.append((Vector(r*s*cos(t),r*c,r*s*sin(t)),1.2+3*rng.next()))
        }
        for _ in 0..<n {
            var p:Vector
            if rng.next()<0.45 {
                let (center,spread)=cl[min(cl.count-1,Int(rng.next()*Double(cl.count)))]
                p=center+spread*Vector(rng.gauss(),rng.gauss(),rng.gauss())
            } else {
                let r=30*pow(rng.next(),0.62),c=rng.next()*2-1,s=sqrt(1-c*c),t=rng.next()*6.2832
                p=Vector(r*s*cos(t),r*c,r*s*sin(t))
            }
            let r=norm(p)
            if r>37.5 {p *= 37.5/r}
            let vx = -0.0039*p.z*(1+rng.gauss()*0.15)+rng.gauss()*0.004
            let vy=rng.gauss()*0.004
            let vz=0.0039*p.x*(1+rng.gauss()*0.15)+rng.gauss()*0.004
            grains.append(Grain(p:p,v:Vector(vx,vy,vz)))
        }
        for (m,a,b,c) in [(1e-3,5.2,3.3,Vector(0.95,0.78,0.5)),(3e-4,9.0,7.0,Vector(0.9,0.85,0.6)),(6e-5,12.5,14.2,Vector(0.5,0.75,1)),(6e-5,15.0,16.2,Vector(0.4,0.6,1))] {
            giants.append(Giant(mass:m,a0:a,a1:b,color:c,theta:rng.next()*6.2832,a:a,currentMass:0,p:Vector(a,0,0)))
        }
        for _ in 0..<700 {
            jets.append(Jet(phase:rng.next(),side:rng.next()<0.5 ? 1:-1,width:0.04+0.07*rng.next(),angle:rng.next()*6.2832,speed:0.7+0.6*rng.next()))
        }
        profile()
    }
    private mutating func profile() {
        counts=Array(repeating:0,count:202)
        for p in grains where p.alive {counts[min(200,Int(norm(p.p)/0.25))] += 1}
        var sum=0.0
        for i in 0...200 {enclosed[i]=sum;sum += counts[i]}
    }
    private func mass(_ r:Double)->Double {
        let f=max(0,r/0.25),b=min(200,Int(f))
        return stellarMass+grainMass*(enclosed[b]+(f-floor(f))*counts[b])
    }
    private func acceleration(_ p:Vector,_ m:Double)->Vector {
        let r2=dot(p,p)+0.0025
        var a=(-m/(r2*sqrt(r2)))*p
        for g in giants where g.currentMass>=1e-7 {
            let d=p-g.p,soft=0.45*g.a*cbrt(g.currentMass/3)
            let d2=dot(d,d)+soft*soft+1e-4
            a -= (g.currentMass/(d2*sqrt(d2)))*d
        }
        return a
    }
    mutating func step(_ h:Double) {
        guard h>0,h.isFinite else{return}
        let tt=time-150,mig=smoothScene(tt/95),grow=smoothScene((tt-8)/40),disp=smoothScene((tt-90)/80)
        for i in giants.indices {
            var g=giants[i]
            g.a=g.a0+(g.a1-g.a0)*mig
            g.theta += pow(g.a,-1.5)*sqrt(max(stellarMass,0.05))*h
            g.currentMass=tt>0 ? g.mass*grow:0
            g.p=Vector(g.a*cos(g.theta),0,g.a*sin(g.theta))
            giants[i]=g
        }
        if time<180 && frame%3==0 {profile()}
        let kd=0.3*h
        for i in grains.indices where grains[i].alive {
            var g=grains[i]
            let r=norm(g.p)
            if r<0.3 {grains[i].alive=false;stellarMass += grainMass;continue}
            g.v += (h/2)*acceleration(g.p,mass(r));g.p += h*g.v
            let r2=norm(g.p),rc=hypot(g.p.x,g.p.z)
            g.v += (h/2)*acceleration(g.p,mass(r2))
            if rc>0.3 && rc<16 && abs(g.p.y)<0.3*rc+0.2 {
                let vc=sqrt(mass(r2)/rc)*(tt > -20 && rc<9 ? 0.9:1)
                g.v.x += (-g.p.z/rc*vc-g.v.x)*kd
                g.v.z += (g.p.x/rc*vc-g.v.z)*kd
                g.v.y -= g.v.y*kd*2;g.p.y -= g.p.y*kd*0.8
            }
            if tt>0 && rc>19 && rng.next()<0.004 {g.alive=false}
            else if disp>0 && rng.next()<disp*8e-4 {g.alive=false;if rc<5 {stellarMass += grainMass}}
            grains[i]=g
        }
        if tt>0 && embryos.count<500 && rng.next()<0.12 {
            let r=1.2+13*pow(rng.next(),1.3),th=rng.next()*6.2832,vc=sqrt(stellarMass/r)
            let p=Vector(r*cos(th),rng.gauss()*0.004*r,r*sin(th))
            let v=Vector(-vc*sin(th)+rng.gauss()*0.01*vc,0,vc*cos(th)+rng.gauss()*0.01*vc)
            embryos.append(Embryo(p:p,v:v,mass:2e-8*(1+rng.next()*4)))
        }
        for i in embryos.indices {
            var p=embryos[i]
            p.v += (h/2)*acceleration(p.p,stellarMass);p.p += h*p.v
            p.v += (h/2)*acceleration(p.p,stellarMass);embryos[i]=p
        }
        if frame%3==0 {
            for g in giants {
                let w=2.6*g.a*cbrt(g.currentMass/3)
                if w<0.01 {continue}
                let kick=3*h*0.012*g.currentMass/1e-3*min(1,g.a/5)
                for i in grains.indices where grains[i].alive {
                    let p=grains[i].p,r=hypot(p.x,p.z),d=r-g.a
                    if r>0 && abs(d)<w {
                        let f=kick*(1-abs(d)/w)*(d>=0 ? 1:-1)/r
                        grains[i].v += Vector(p.x*f,0,p.z*f)
                    }
                }
            }
        }
        time += h;frame += 1
        if time>150 && !embryos.isEmpty && frame%2==0 {accrete()}
    }
    private mutating func accrete() {
        let cell=0.3,half=18.0,width=120
        var buckets:[Int:[Int]]=[:]
        for i in grains.indices where grains[i].alive {
            let p=grains[i].p,x=Int((p.x+half)/cell),z=Int((p.z+half)/cell)
            if x<0 || z<0 || x>=width || z>=width {grains[i].alive=false;continue}
            buckets[z*width+x,default:[]].append(i)
        }
        for j in embryos.indices {
            var e=embryos[j]
            let r=0.09+5*cbrt(e.mass),x=Int((e.p.x+half)/cell),z=Int((e.p.z+half)/cell),n=Int(ceil(r/cell))
            for a in (x-n)...(x+n) {for b in (z-n)...(z+n) {
                if a<0 || b<0 || a>=width || b>=width {continue}
                for i in buckets[b*width+a] ?? [] where grains[i].alive {
                    let d=grains[i].p-e.p
                    if dot(d,d)<r*r {
                        e.v=(e.mass*e.v+dustMass*grains[i].v)/(e.mass+dustMass)
                        e.mass += dustMass;grains[i].alive=false
                    }
                }
            }}
            embryos[j]=e
        }
        var a=0
        while a<embryos.count {
            var b=a+1
            while b<embryos.count {
                let e=embryos[a],f=embryos[b],d=e.p-f.p
                let radius=0.06+2.4*(cbrt(e.mass)+cbrt(f.mass))
                if abs(d.x)<=0.5 && abs(d.z)<=0.5 && dot(d,d)<radius*radius {
                    let m=e.mass+f.mass
                    embryos[a]=Embryo(p:(e.mass*e.p+f.mass*f.p)/m,v:(e.mass*e.v+f.mass*f.v)/m,mass:m)
                    embryos.swapAt(b,embryos.count-1);embryos.removeLast()
                } else {b += 1}
            }
            a += 1
        }
        embryos.removeAll{let r=hypot($0.p.x,$0.p.z);return r<0.35 || r>34}
    }
    mutating func advance(_ dt:Double) {
        guard dt>0,dt.isFinite else{return}
        let wc=1-smoothScene((time-130)/40),hmax=0.04+0.06*wc
        let n=max(1,Int(ceil(min(4,dt)/hmax))),h=min(4,dt)/Double(n)
        // The CPU solver runs on the render thread: stop at a time budget instead of
        // stalling the frame at high playback speed.
        let deadline=ProcessInfo.processInfo.systemUptime+0.008
        for i in 0..<n {
            step(h)
            if i>=1 && ProcessInfo.processInfo.systemUptime>deadline {break}
        }
    }
    // The displayed orbital phase uses the existing central mass in model
    // units and a softened inner radius. It does not add a force to the gas.
    static func dustAngularRate(radius: Double, centralMass: Double) -> Double {
        guard radius.isFinite, centralMass.isFinite, radius>=0, centralMass>=0 else { return 0 }
        let softened=max(0.5,radius)
        return sqrt(centralMass/softened)/softened
    }

    /// Bounded, continuous density perturbations for the *visual* gas layer.
    /// They follow the advected azimuth and do not enter the force integrator.
    static func gasDetail(radius r: Double, azimuth phi: Double, time: Double)
        -> (ridge: Double, knots: Double, corrugation: Double) {
        guard r.isFinite, phi.isFinite, time.isFinite else { return (0, 0.5, 0) }
        let crest = sin(3*phi+1.15*r-0.018*time)
        let shear = sin(5*phi-0.67*r+0.013*time)*sin(2*phi+1.83*r)
        let knots = 0.5+0.5*sin(7*phi+2.7*r+0.93*crest)*cos(3*phi-1.6*r)
        return (0.72*crest+0.28*shear, knots, 0.65*crest+0.35*shear)
    }

    func particles()->[SceneParticle] {
        let tt=time-150, cloudFade=1-smoothScene((time-36)/102)
        let diskRise=smoothScene((time-38)/76)
        let disperse=smoothScene((tt-90)/80)
        let diskVis=diskRise*(1-0.82*disperse)
        let ignition=smoothScene((time-12)/55)
        let head=smoothScene((time-49)/63)
        let innerMass=max(0.012,stellarMass)
        let luminosity=min(1,max(0,ignition*(0.48+0.72*sqrt(max(0,stellarMass)))))
        var result: [SceneParticle]=[]
        result.reserveCapacity(grains.count+wisps.count+vapor.count+jets.count+embryos.count+streams.count+160)
        if cloudFade>0.01 {
            let shrink=1-0.62*smoothScene(time/140)
            for s in wisps {
                let twist=0.20*log(max(s.radius,1))+0.002*time
                let eddy=sin(2*s.longitude+0.38*s.radius-0.05*time)
                let phi=s.longitude+twist+0.060*eddy
                let r=s.radius*shrink*(1+0.026*eddy)
                let y=s.height*(3.1+0.13*r)*shrink*(1-0.63*diskRise)+0.10*eddy
                let p=Vector(r*cos(phi),y,r*sin(phi))
                let rosy=s.shade*s.shade, fade=1-0.34*s.shade
                let alpha=(0.014+0.026*s.shade)*cloudFade*fade
                result.append(SceneParticle(p,0.27+0.30*rosy,0.38+0.13*s.shade,0.70+0.21*fade,
                                            alpha,0.56+1.18*s.shade))
            }
        }

        // The thin gas layer is distinct from the integrated grain population.
        // Growing giants dim their local lanes; the remaining rings don't clear
        // simultaneously. Ice-line colour is illustrative, not a measured map.
        if diskVis>0.01 {
            for s in vapor {
                let r=s.radius, hot=exp(-r/3.3), cold=smoothScene((r-2.6)/1.9)
                var clear=1.0
                for giant in giants where giant.currentMass>1e-7 {
                    let width=0.18+2.25*giant.a*cbrt(giant.currentMass/3)
                    let blend=smoothScene((abs(r-giant.a)-width*0.40)/(width*0.80))
                    clear *= 0.16+0.84*blend
                }
                // Differential rotation shears compact knots inside broader pressure bands.
                // Stylized shear follows the radial ordering of Keplerian motion.
                // The gradually changing central mass is visual, not an integration.
                let omega=Self.dustAngularRate(radius:r,centralMass:innerMass)
                let phi=s.longitude+time*omega
                let texture=Self.gasDetail(radius:r,azimuth:phi,time:time)
                let spiral=1+0.024*texture.ridge
                // Pressure lanes have irregular, sheared bright patches rather
                // than perfectly concentric rings; the particle count stays fixed.
                let interior=pow(0.5+0.5*cos(2.25*r+0.58*texture.ridge),3)
                let band=1-head*(0.55-0.55*interior)
                let z=s.height*(0.035+0.012*r)+0.038*texture.corrugation
                let p=Vector(r*spiral*cos(phi),z,r*spiral*sin(phi))
                let contrast=0.76+0.48*texture.knots
                let a=diskVis*clear*band*contrast*(0.028+0.052*s.shade+0.091*hot)
                // A false-color thermal cue, not the appearance in visible light:
                // blue is reserved for cool outer material, amber for warm dust.
                let young=0.38+0.62*head
                let color=Vector(0.91-0.42*cold*young,0.43+0.21*hot+0.18*cold,0.21+0.65*cold*young)
                result.append(SceneParticle(p,color.x,color.y,color.z,a,0.11+0.22*s.shade))
            }
        }

        // Curved animated inflow from the inner disk. Particles fade before wrapping so
        // the disk doesn't flash when they re-enter. This is an illustration, not a solver.
        let inflow=smoothScene((time-28)/35)*(1-smoothScene((time-205)/110))
        if inflow>0.01 {
            for s in streams {
                let f=(s.travel+time*0.0037*s.drift).truncatingRemainder(dividingBy:1)
                let remaining=1-f
                let edge=smoothScene(f/0.095)*smoothScene(remaining/0.16)
                if edge<0.01 { continue }
                let r=0.42+10.2*remaining*remaining
                // Inflow is warped and intermittent rather than four exact spokes.
                let asymmetry=0.16*cos(2*s.arm+0.018*time)+0.24*sin(s.arm+5.0*f)
                let theta=s.arm+time*0.023+3.1*f+asymmetry+0.055*s.width*(1.1-f)
                let z=s.width*(0.025+0.035*remaining)
                let p=Vector(r*cos(theta),z,r*sin(theta))
                let hot=smoothScene((f-0.37)/0.58)
                let lobe=0.54+0.46*cos(11*f-0.17*time+s.arm)
                let armFade=0.58+0.42*cos(s.arm-0.017*time)
                let a=inflow*edge*(0.045+0.15*lobe+0.036*s.hue)*armFade
                result.append(SceneParticle(p,0.62+0.38*hot,0.49+0.33*hot,0.34+0.55*remaining,
                                            a,0.035+0.078*remaining))
            }
        }

        if luminosity>0.001 {
            result.append(SceneParticle(.zero,1,0.39,0.15,0.085*luminosity,2.1))
            result.append(SceneParticle(.zero,1,0.64,0.33,0.37*luminosity,0.72))
            result.append(SceneParticle(.zero,1,0.92,0.74,1.8*luminosity,0.24))
            result.append(SceneParticle(.zero,1,0.98,0.91,3.0*luminosity,0.090))
        }
        let jetLight=smoothScene((time-34)/40)*(1-smoothScene((tt-13)/80))
        if jetLight>0.02 {
            for j in jets {
                let f=(j.phase+time*0.010*j.speed).truncatingRemainder(dividingBy:1)
                let distance=f*(8+7*ignition)
                let crest=0.5+0.5*sin(distance*2.6-0.15*time+j.side)
                let knot=0.50+0.50*crest*crest
                let w=j.width*(0.28+0.78*distance)
                let p=Vector(w*cos(j.angle),j.side*distance,w*sin(j.angle))
                let tip=smoothScene(f/0.04)*smoothScene((1-f)/0.14)
                let a=jetLight*tip*(1-f)*(0.13+0.60*knot)
                result.append(SceneParticle(p,0.27+0.31*knot,0.65+0.28*knot,1,
                                            a,0.036+0.038*f))
            }
        }

        // Resolved grains retain the positions provided by the evolution model.
        // The broad colour is carried by vapor rather than by overgrown points.
        for (index,g) in grains.enumerated() where g.alive {
            let r=hypot(g.p.x,g.p.z)
            let heat=exp(-r/2.8)
            let ice=smoothScene((r-2.6)/1.9)
            let mottling=Double(index%29)/28
            let cloudColor=Vector(0.41+0.36*mottling,0.51+0.16*mottling,0.87+0.08*heat)
            let compactColor=Vector(0.96-0.53*ice,0.54+0.21*heat+0.22*ice,0.32+0.64*ice)
            let color=cloudColor+diskRise*(compactColor-cloudColor)
            let alpha=renderDensity*(0.14+0.25*mottling)*(1-0.73*disperse)*(0.88+0.80*heat)
            let size=(0.024+0.035*mottling)*(1+0.33*cloudFade+0.45*heat)
            result.append(SceneParticle(g.p,color.x,color.y,color.z,alpha,size))
        }

        for (index,e) in embryos.enumerated() {
            let r=hypot(e.p.x,e.p.z)
            let ice=smoothScene((r-2.6)/1.9)
            let size=0.046+4.2*cbrt(e.mass)
            let c=Vector(1-0.47*ice,0.72+0.18*ice,0.50+0.49*ice)
            result.append(SceneParticle(e.p,c.x,c.y,c.z,0.95,size))
            let vigor=smoothScene((log10(max(e.mass,1e-10))+7.8)/1.2)*(1-0.82*disperse)
            if index<12 && vigor>0.12 && r>0.45 {
                // The wake attaches to the resolved embryo and trails its orbit.
                let angle=atan2(e.p.z,e.p.x)
                for j in 1...10 {
                    let q=Double(j)/11
                    let theta=angle-q*(0.075+0.15*vigor)
                    let shift=0.017*q*sin(7*q+0.18*time+Double(index))
                    let p=Vector((r+shift)*cos(theta),e.p.y+0.04*q*sin(6*q), (r+shift)*sin(theta))
                    let a=vigor*(1-q)*(0.14+0.18*cos(11*q-0.25*time))
                    result.append(SceneParticle(p,c.x,c.y,c.z,max(0,a),0.025+0.037*q))
                }
            }
        }
        for g in giants where g.currentMass>1e-7 {
            let a=min(1,g.currentMass/max(g.mass,1e-7))
            let size=0.11+2.45*cbrt(g.currentMass)
            let c=g.color
            result.append(SceneParticle(g.p,c.x,c.y,c.z,0.22*a,size*2.1))
            result.append(SceneParticle(g.p,c.x,c.y,c.z,1.45*a,size))
            result.append(SceneParticle(g.p,1,0.96,0.86,a,size*0.33))
        }
        return result
    }
}
