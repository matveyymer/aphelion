import Foundation

// Educational v205 galaxy collision: two massive cores and massless stars.
// Same softened core/halo field, Yoshida-4 stages and friction law.
// Double-precision CPU reference; Metal Compute uses recorded core kick states.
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

    init(perGalaxy: Int = 8000) {
        var rng = SceneRandom()
        let count = max(1,min(36000,perGalaxy))
        let alphaScale = pow(28000.0/Double(count*2),0.8)
        for _ in 0..<count {
            for gi in 0..<2 {
                let inc = gi == 0 ? 1.05 : 0.35, node = gi == 0 ? 0.4 : 2.2
                func rotate(_ p: Vector) -> Vector {
                    let y = p.y*cos(inc)-p.z*sin(inc),z=p.y*sin(inc)+p.z*cos(inc)
                    return Vector(p.x*cos(node)+z*sin(node),y,-p.x*sin(node)+z*cos(node))
                }
                let bulge = rng.next()<0.2
                var p = Vector.zero, r = 0.0, armStrength = 0.0
                if bulge {
                    r=abs(rng.gauss())*0.45+0.05
                    let phi=rng.next()*6.2832,c=rng.next()*2-1,s=sqrt(1-c*c)
                    p=Vector(r*s*cos(phi),r*c*0.8,r*s*sin(phi))
                } else {
                    r=0.35-1.15*log(1-rng.next()*0.985)
                    if r>6 {r=6*rng.next()+0.2}
                    let arm=rng.next()<0.5 ? 0.0:Double.pi
                    let dv=rng.gauss(),theta=log(r/0.3)/0.31+arm+dv*(0.18+0.55/(1+r))
                    armStrength=exp(-0.5*dv*dv)
                    p=Vector(r*cos(theta),rng.gauss()*0.05*(1+r*0.12),r*sin(theta))
                }
                let rr=max(0.05,hypot(p.x,p.z)),r2=rr*rr
                let vc=sqrt(r2*(1/pow(r2+0.1225,1.5)+0.34/((r2+2.56)*(1+r2/49))))
                let vx=vc*p.z/rr+rng.gauss()*0.03
                let vz = -vc*p.x/rr+rng.gauss()*0.03
                let vy=rng.gauss()*0.02
                let v=Vector(vx,vy,vz)
                let warm=Double(gi)
                var color=Vector.zero,alpha=0.0,size=0.0
                if bulge {
                    let w=exp(-norm(p)/0.35)
                    color=Vector(1,0.80+0.12*w-0.04*warm,0.50+0.30*w-0.06*warm)
                    alpha=0.5+0.2*w;size=0.07
                } else {
                    let u=rng.next(),young=armStrength*min(1,0.35+r/2.2),bl=min(1,r/4.5)
                    if u<0.028*armStrength*(r>0.7 ? 1:0.2) {
                        color=Vector(1,0.42+0.1*rng.next(),0.58+0.15*rng.next());alpha=1;size=0.13
                    } else if u<0.04+0.55*young {
                        color=Vector(0.66+0.14*rng.next(),0.80+0.1*rng.next(),1);alpha=0.55+0.45*rng.next();size=0.06
                    } else if u<0.07+0.55*young && r>0.9 {
                        color=Vector(0.9,0.95,1);alpha=0.9;size=0.075
                    } else {
                        color=Vector(1,0.86+0.06*rng.next()-0.05*warm,0.66+0.14*rng.next()-0.08*warm)
                        alpha=0.36+0.12*rng.next();size=0.055
                    }
                    let inner=exp(-r/1.4)
                    color.x=(color.x*(1-0.15*inner)+0.15*inner)*(1-0.12*bl)
                    color.y=color.y*(1-0.1*inner)+0.09*inner
                    color.z=color.z*(1-0.35*inner)*(1-0.25*bl)+0.25*bl
                }
                stars.append(Star(p:rotate(p)+cores[gi].p,v:rotate(v)+cores[gi].v,color:color,alpha:alpha*alphaScale,size:size))
            }
        }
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
    func particles()->[SceneParticle] {
        var p=stars.map{SceneParticle($0.p,$0.color.x,$0.color.y,$0.color.z,$0.alpha,$0.size)}
        for c in cores where c.mass>0 {p.append(SceneParticle(c.p,1,0.85,0.55,2.4,c.mass>1.5 ? 0.9:0.6))}
        return p
    }
}

// Original v205 collapse model in dimensionless units. Central enclosed mass,
// giant migration, viscosity, gas clearing, accretion and inelastic mergers.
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
    private var rng=SceneRandom()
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
    init(count:Int=12000) {
        let n=max(1,min(24000,count))
        grainMass=1/Double(n)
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
        for _ in 0..<n {step(h)}
    }
    func particles()->[SceneParticle] {
        let tt=time-150,cf=1-smoothScene((time-120)/70),disp=smoothScene((tt-90)/80),sm=sqrt(stellarMass)
        var result=[SceneParticle(.zero,1,0.72+0.2*sm,0.45+0.4*sm,0.5+5*sm,0.08+0.5*sm),
                    SceneParticle(.zero,1,0.6,0.4,0.08+0.5*sm,0.5+2.2*sm)]
        let ja=smoothScene((time-35)/40)*(1-smoothScene((tt-30)/80))
        if ja>0.02 {
            for j in jets {
                let s=(j.phase+time*0.012*j.speed).truncatingRemainder(dividingBy:1)*14,w=j.width*(0.4+s*0.35)
                result.append(SceneParticle(Vector(cos(j.angle)*w,j.side*s,sin(j.angle)*w),0.55,0.78,1,ja*0.5*(1-s/14),0.07))
            }
        }
        for g in grains where g.alive {
            let r=norm(g.p),rc=hypot(g.p.x,g.p.z),ice=smoothScene((rc-2.6)/0.8),heat=exp(-r/2.2)
            let cr=cf*(0.62+0.38*heat)+(1-cf)*(1-0.45*ice)
            let cg=cf*(0.4+0.4*heat)+(1-cf)*0.7
            let cb=cf*(0.36+0.3*heat)+(1-cf)*(0.5+0.5*ice)
            let alpha=(cf*0.05+(1-cf)*0.04)*(1-0.8*disp)*(1+2*heat)
            result.append(SceneParticle(g.p,cr,cg,cb,alpha,(cf*0.55+(1-cf)*0.9)/(0.5+min(r,14)*0.12)))
        }
        for e in embryos {
            let ice=smoothScene((hypot(e.p.x,e.p.z)-2.6)/0.8)
            result.append(SceneParticle(e.p,1-0.4*ice,0.75+0.1*ice,0.62+0.38*ice,0.9,0.045+6*cbrt(e.mass)))
        }
        for g in giants where tt>2 && g.currentMass>1e-7 {
            result.append(SceneParticle(g.p,g.color.x,g.color.y,g.color.z,2.2,0.12+3.2*cbrt(g.currentMass)))
        }
        return result
    }
}
