import Foundation

struct SceneParticle {
    var position: SIMD3<Float>
    var color: SIMD3<Float>
    var alpha: Float
    var size: Float
    init(_ p: Vector,_ r: Double,_ g: Double,_ b: Double,_ a: Double,_ s: Double) {
        position = SIMD3(Float(p.x),Float(p.y),Float(p.z))
        color = SIMD3(Float(r),Float(g),Float(b))
        alpha = Float(a); size = Float(s)
    }
}

struct SceneRandom {
    var state: UInt32 = 12345
    mutating func next() -> Double {
        state = state &* 1664525 &+ 1013904223
        return Double(state)/4294967296
    }
    mutating func gauss() -> Double {
        (next()+next()+next()+next()-2)*1.7
    }
}
func smoothScene(_ x: Double) -> Double {
    let t = max(0,min(1,x)); return t*t*(3-2*t)
}

// Original illustrative Zeldovich displacement model. Not a precision cosmology.
struct BangScene {
    struct Epoch { let time,title,description: String }
    static let epochs: [Epoch] = [
        .init(time:"10⁻⁴³ с",title:"Эпоха Планка",description:"Физика этой эпохи неизвестна. Модель условна."),
        .init(time:"10⁻³² с",title:"Инфляция",description:"Во время инфляции масштаб пространства быстро растёт, растягивая квантовые флуктуации. Из них позже вырастут галактики."),
        .init(time:"10⁻⁶ с",title:"Кварк-глюонная плазма",description:"Горячий суп из кварков и глюонов. Температура свыше триллиона градусов."),
        .init(time:"3 минуты",title:"Первичный нуклеосинтез",description:"Протоны и нейтроны слипаются в ядра: 75% водорода и 25% гелия по массе, как в звёздах и сегодня."),
        .init(time:"380 000 лет",title:"Реликтовое излучение",description:"Температура падает до 3000 К, электроны соединяются с ядрами в атомы, и свет впервые свободно разлетается. Эхо этого момента мы видим как реликтовое излучение."),
        .init(time:"100 млн лет",title:"Первые звёзды",description:"Тёмные века заканчиваются: под действием гравитации облака водорода собираются в первые массивные звёзды."),
        .init(time:"1 млрд лет",title:"Первые галактики",description:"Звёзды объединяются в протогалактики, скопления формируют космическую паутину."),
        .init(time:"9 млрд лет",title:"Рождение Солнечной системы",description:"Облако газа и пыли в нашей галактике сжимается и рождает Солнце и планеты."),
        .init(time:"13,8 млрд лет",title:"Сегодня",description:"Наблюдаемая Вселенная имеет радиус около 46 млрд световых лет и продолжает расширяться с ускорением.")
    ]
    private struct Wave { var direction: Vector; var k,weight,phase: Double }
    private struct Sample { var q,displacement: Vector; var density: Double }
    private struct Shell { var direction: Vector; var shade: Double }
    private let samples: [Sample]
    private let shell: [Shell]
    private let dense: [Int]
    static let keys = [-3.4,-3.4,-0.95,-0.82,-0.7,-0.52,-0.36,-0.17,0.0]
    static func scale(_ value: Double) -> Double {
        let u = max(0,min(8,value)), i = min(7,Int(floor(u))), f = u-Double(i)
        let ff = i == 1 ? f*f*f*(f*(f*6-15)+10) : smoothScene(f)*0.5+f*0.5
        return exp(keys[i]+(keys[i+1]-keys[i])*ff)
    }
    init(grid: Int = 36) {
        let grid = max(2,min(48,grid))
        var rng = SceneRandom(),waves: [Wave] = [],total = 0.0
        for _ in 0..<46 {
            var p = Vector.zero,l = 0.0
            repeat { p = Vector(rng.next()*2-1,rng.next()*2-1,rng.next()*2-1);l=dot(p,p) } while l>1 || l<0.05
            let k = 1.6+rng.next()*6.4,w = pow(k,-0.8)*(0.5+rng.next())
            total += w
            waves.append(Wave(direction:p/sqrt(l),k:k*6.2832,weight:w,phase:rng.next()*6.2832))
        }
        for i in waves.indices { waves[i].weight *= 3.4/total }
        var data: [Sample] = []
        for i in 0..<grid { for j in 0..<grid { for k in 0..<grid {
            let d = Double(grid-1)
            let q = Vector(Double(i)/d-0.5,Double(j)/d-0.5,Double(k)/d-0.5)
            if dot(q,q)>0.25 { continue }
            var p = Vector.zero,s = 0.0
            for w in waves {
                let a = w.k*dot(w.direction,q)+w.phase
                p += (sin(a)*w.weight/w.k)*w.direction
                s += w.weight*cos(a)
            }
            data.append(Sample(q:q,displacement:p,density:s))
        }}}
        samples = data
        dense = Array(data.indices.sorted{1/max(0.08,abs(1+data[$0].density)) > 1/max(0.08,abs(1+data[$1].density))}.prefix(1100))
        var sphere: [Shell] = []
        for _ in 0..<7000 {
            let z = rng.next()*2-1,t = rng.next()*6.2832,r = sqrt(1-z*z)
            let p = Vector(r*cos(t),z,r*sin(t))
            let shade = 0.55+0.45*(sin(p.x*5+1)*sin(p.y*4+2)*sin(p.z*6)+rng.gauss()*0.35)
            sphere.append(Shell(direction:p,shade:shade))
        }
        shell = sphere
    }
    func particles(at value: Double) -> [SceneParticle] {
        let u = max(0,min(8,value)),a = Self.scale(u),d = u<4 ? 0 : pow((u-4)/4,1.15),sc=2*a
        let dark = smoothScene(u-4)*(1-smoothScene((u-5.2)/1.8))
        var result: [SceneParticle] = []
        result.reserveCapacity(samples.count+shell.count+1321)
        for (i,s) in samples.enumerated() {
            var p = sc*(s.q+d*s.displacement)
            if u<4 { p.x += sin(Double(i)*12.9+u*7)*0.004 }
            let rho = min(14,1/max(0.08,abs(1+d*s.density)))
            let dn = min(1,rho/6),w = min(1,dn*1.6)
            if u<4 {
                let t=u/4,rr=norm(s.q),core=exp(-rr*3.2),sw=0.5+0.5*sin(Double(i)*0.37+u*5+rr*14)
                result.append(SceneParticle(p,1,0.95-0.45*t+0.1*core*(1-t),0.85-0.7*t+0.15*core*(1-t)*sw,
                    (0.45+0.25*core*(1-t))*(1-t*0.55)*(0.85+0.15*sw),0.012+0.01*dn))
            } else {
                let peak = max(0,dn-0.55)*2.2
                let alpha=(0.05+0.55*min(1,pow(rho,0.8)/5))*(0.35+0.65*smoothScene((u-5)/3))*(1-0.5*dark)
                result.append(SceneParticle(p,0.22+0.35*w+0.5*peak,0.28+0.42*w+0.25*peak,0.55+0.4*w-0.2*peak,alpha,0.012+0.01*dn))
            }
        }
        if u>5.2 {
            let fs=smoothScene((u-5.2)/1.3),fg=smoothScene((u-6.6)/1.2)
            for (k,i) in dense.enumerated() {
                let s=samples[i],p=sc*(s.q+d*s.displacement),tw=0.65+0.35*sin(Double(k)*1.7+u*9)
                result.append(SceneParticle(p,0.7,0.85,1,fs*tw*(k<250 ? 1.5 : 0.7),k<250 ? 0.024 : 0.014))
                if k<220 && fg>0 { result.append(SceneParticle(p,1,0.84,0.58,fg*0.55,0.05+0.03*(1-Double(k)/220))) }
            }
        }
        if u>=4 {
            let radius=1.45*a,fl=0.9*exp(-(u-4)*0.6)+0.18,ap=smoothScene((u-4)/0.35)
            for s in shell {
                let t=s.shade
                result.append(SceneParticle(radius*s.direction,1,0.42+0.2*t,0.14+0.1*t,fl*ap*(0.35+0.9*t),0.02+0.012*t))
            }
        }
        if u<1.4 { let f=1-u/1.4;result.append(SceneParticle(.zero,1,0.95,0.8,6*f,0.12+0.3*(1-f))) }
        return result
    }
}

// v205 analytic Milky Way, units kpc and million years; visual planet orbits
// and disk thickness are intentionally enlarged, as in the source.
struct MilkyWayScene {
    private struct Star {
        var r,theta,w,phase,height: Double
        var color: Vector
        var alpha,size: Double
        var arm: Bool
    }
    private let stars: [Star]
    private let disk: [(Double,Double)]
    static func omega(_ r: Double) -> Double { 0.2325/sqrt(r*r+1.5) }
    static func warp(_ r: Double,_ th: Double) -> Double {
        let q=r/15
        return 3.2*pow(q,2.2)*sin(th-0.5)+0.28*q*sin(r*0.85+2*th)
    }
    static func sun(_ t: Double) -> Vector {
        let th=1.2+omega(8.2)*t,r=8.2+0.18*sin(t*0.043)
        return Vector(r*cos(th),0.45*warp(r,th)+0.42*sin(6.2832*t/70),r*sin(th))
    }
    static func planet(_ t: Double,_ k: Int) -> Vector {
        let r=[0.16,0.27,0.4][k],period=[4.2,6.6,10.5][k]
        let a=6.2832*t/period+Double(k)*2.1,c=cos(a)*r,s=sin(a)*r
        return sun(t)+Vector(c,s*cos(Double.pi/3),s*sin(Double.pi/3))
    }
    init(count: Int = 16000) {
        var rng=SceneRandom(),data: [Star]=[]
        while data.count<max(1,min(count,36000)) {
            var r=0.0,ok=false
            repeat {
                r = -4.6*log(1-rng.next()*(1-exp(-3.2)))
                let c=cos(r*1.15)
                ok=rng.next()<0.5+0.5*c*c && r>0.7
            } while !ok
            let arm=rng.next()<0.7
            let theta: Double
            if arm {
                let k=Int(rng.next()*4)
                if k%2==1 && rng.next()<0.5 { continue }
                theta=log(r)/tan(0.34)+Double(k)*1.5708+rng.gauss()*(0.1+0.012*r)
            } else { theta=rng.next()*6.2832 }
            let w=(0.12+0.2*rng.next())*(arm ? 1:0),phase=rng.next()*6.2832,height=rng.gauss()*(0.05+0.035*r)
            let inner=exp(-r/2.2),f=arm ? 1.0:0.4
            let color=Vector((0.62+0.38*inner+0.2*(1-inner))*f+0.1,(0.68+0.1*inner)*f+0.1,(1-0.35*inner)*f+0.15)
            let alpha=(arm ? 0.5:0.12)*(0.45+0.55*rng.next())/(1+2.2*inner)
            let size=0.06+0.06*rng.next()+(arm ? 0.02:0)
            data.append(Star(r:r,theta:theta,w:w,phase:phase,height:height,color:color,alpha:alpha,size:size,arm:arm))
        }
        stars=data
        var disk: [(Double,Double)]=[]
        for _ in 0..<500 { disk.append((0.3+0.9*pow(rng.next(),1.6),rng.next()*6.2832)) }
        self.disk=disk
    }
    func particles(at t: Double) -> [SceneParticle] {
        var result: [SceneParticle]=[]
        result.reserveCapacity(stars.count+disk.count+6000)
        for s in stars {
            let a=s.theta+(s.arm ? 0.0195*t+s.w*sin(t*0.05+s.phase):Self.omega(s.r)*t)
            let p=Vector(s.r*cos(a),Self.warp(s.r,a)+s.height,s.r*sin(a))
            result.append(SceneParticle(p,s.color.x,s.color.y,s.color.z,s.alpha,s.size))
        }
        let ci=cos(0.35),si=sin(0.35)
        for (r,start) in disk {
            let a=start+t*0.9/pow(r,1.5)*0.25,z=r*sin(a),hot=exp(-(r-0.3)*2.2)
            result.append(SceneParticle(Vector(r*cos(a),z*si,z*ci),1,0.55+0.4*hot,0.25+0.6*hot*hot,0.5*(0.3+hot),0.05+0.09*hot))
        }
        for i in 0..<90 {
            let a=Double(i)/90*6.2832,z=0.26*sin(a)
            result.append(SceneParticle(Vector(0.26*cos(a),z*si,z*ci),1,0.9,0.7,0.5,0.06))
        }
        let colors=[Vector(0.7,0.8,1),Vector(0.5,0.75,1),Vector(1,0.8,0.55),Vector(1,0.93,0.72)]
        for k in 0..<4 {
            let dt=k==0 ? 0.5:0.12, n=min(1400,max(0,Int(t/dt)))
            guard n>0 else { continue }
            for j in 0..<n {
                let f=Double(j+1)/Double(n),time=t-Double(n-j)*dt
                let p=k==0 ? Self.sun(time):Self.planet(time,k-1),c=colors[k]
                result.append(SceneParticle(p,c.x,c.y,c.z,(k==0 ? 0.22:0.4)*f*f,(k==0 ? 0.03:0.02)+0.012*f))
            }
        }
        result.append(SceneParticle(Self.sun(t),1,0.7,0.25,2.6,0.5))
        result.append(SceneParticle(Self.sun(t),1,0.85,0.55,1.3,0.14))
        for k in 0..<3 {
            let c=colors[k+1]
            result.append(SceneParticle(Self.planet(t,k),c.x,c.y,c.z,2,0.07+0.025*Double(k)))
        }
        result.append(SceneParticle(.zero,1,0.65,0.35,0.12,2.4))
        return result
    }
}
