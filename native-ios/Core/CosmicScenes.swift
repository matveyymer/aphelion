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

// An illustrative history, not a fitted cosmology. The introductory flash
// is a transition effect, never an explosion or a location in the universe.
struct BangScene {
    struct Epoch {
        let start: Double
        let time,title,description: String
    }
    static let firstScienceEpoch=0.88
    static let lastEpoch=8.0
    static let epochs: [Epoch] = [
        .init(start:0,time:"sim.bang.intro.time",title:"sim.bang.intro.title",description:"sim.bang.intro.explain"),
        .init(start:BangScene.firstScienceEpoch,time:"10⁻⁴³ с",title:"Эпоха Планка",description:"Физика этой эпохи неизвестна. Модель условна."),
        .init(start:1.35,time:"10⁻³² с",title:"Инфляция",description:"Во время инфляции масштаб пространства быстро растёт, растягивая квантовые флуктуации. Из них позже вырастут галактики."),
        .init(start:2.0,time:"10⁻⁶ с",title:"Кварк-глюонная плазма",description:"Горячий суп из кварков и глюонов. Температура свыше триллиона градусов."),
        .init(start:3.0,time:"3 минуты",title:"Первичный нуклеосинтез",description:"Протоны и нейтроны слипаются в ядра: 75% водорода и 25% гелия по массе, как в звёздах и сегодня."),
        .init(start:3.90,time:"380 000 лет",title:"Реликтовое излучение",description:"Температура падает до 3000 К, электроны соединяются с ядрами в атомы, и свет впервые свободно разлетается. Эхо этого момента мы видим как реликтовое излучение."),
        .init(start:4.51,time:"sim.bang.dark.time",title:"sim.bang.dark.title",description:"sim.bang.dark.explain"),
        .init(start:5.23,time:"sim.bang.stars.time",title:"Первые звёзды",description:"sim.bang.stars.explain"),
        .init(start:5.96,time:"sim.bang.galaxy.time",title:"Первые галактики",description:"sim.bang.galaxy.explain"),
        .init(start:6.57,time:"sim.bang.seed.time",title:"sim.bang.seed.title",description:"sim.bang.seed.explain"),
        .init(start:7.42,time:"9 млрд лет",title:"Рождение Солнечной системы",description:"Облако газа и пыли в нашей галактике сжимается и рождает Солнце и планеты."),
        .init(start:8,time:"13,8 млрд лет",title:"Сегодня",description:"Наблюдаемая Вселенная имеет радиус около 46 млрд световых лет и продолжает расширяться с ускорением.")
    ]

    struct Backdrop {
        let flash, radius, plasma, microwave: Double
    }
    static func bounded(_ value: Double) -> Double {
        value.isFinite ? min(lastEpoch,max(0,value)) : 0
    }
    static func epoch(at value: Double) -> Epoch {
        let u=bounded(value)
        return epochs.last(where: { $0.start<=u }) ?? epochs[0]
    }
    static func backdrop(at value: Double, allowFlash: Bool) -> Backdrop {
        let u=bounded(value)
        let grow=smoothScene((u-0.12)/0.38)
        let fade=1-smoothScene((u-0.50)/0.38)
        let flash=allowFlash ? 0.40*grow*fade : 0
        let radius=0.012+0.85*smoothScene((u-0.13)/0.75)
        let plasma=smoothScene((u-0.60)/0.44)*(1-smoothScene((u-3.55)/0.56))
        let microwave=smoothScene((u-3.65)/0.36)*(1-smoothScene((u-4.12)/0.52))
        return Backdrop(flash:flash,radius:radius,plasma:plasma,microwave:microwave)
    }

    private struct WebPoint {
        let origin, settled: Vector
        let heat, opacity, size, birth, strandPhase: Double
    }

    private let web: [WebPoint]
    private struct Knot {
        let position: Vector
        let birth, plane, spin: Double
    }
    private let knots: [Knot]
    static let keys = [-3.4,-3.4,-0.95,-0.82,-0.7,-0.52,-0.36,-0.17,0.0]

    static func scale(_ value: Double) -> Double {
        let u = bounded(value)
        let i = min(7,Int(u)), f = u-Double(i)
        let ff = i == 1 ? f*f*f*(f*(f*6-15)+10) : 0.5*(smoothScene(f)+f)
        return exp(keys[i]+(keys[i+1]-keys[i])*ff)
    }

    private static func randomVector(_ rng: inout SceneRandom) -> Vector {
        Vector(rng.next()*2-1,rng.next()*2-1,rng.next()*2-1)
    }

    init(grid: Int = 36) {
        var rng = SceneRandom(state:0x4a73_bca1)
        let density=max(8,min(grid,48))
        let span=density>=20 ? 4 : 1
        var nodes: [Vector]=[]
        for i in -span...span { for j in -span...span { for k in -span...span {
            let cell=Vector(Double(i),Double(j),Double(k))
            let p=0.50*cell+0.30*Self.randomVector(&rng)
            // A roughly spherical region, not a cube: the grid corners are culled.
            guard norm(p)<1.85 else { continue }
            let edge=0.45*smoothScene((norm(p)-1.1)/0.75)
            guard rng.next()<0.72-edge else { continue }
            nodes.append(p)
        }}}
        knots=nodes.map { p in
            Knot(position:p,birth:0.10+0.58*rng.next(),plane:0.30+1.18*rng.next(),
                 spin:(rng.next()<0.5 ? -1:1)*(0.18+0.47*rng.next()))
        }
        var threads: [WebPoint]=[]
        var edges=Set<Int>()
        for i in nodes.indices {
            let p=nodes[i]
            var near: [(index: Int, length: Double)] = []
            near.reserveCapacity(nodes.count-1)
            for j in nodes.indices where j != i {
                let distance = norm(nodes[j] - p)
                near.append((index:j,length:distance))
            }
            near.sort { a,b in
                if a.length == b.length { return a.index < b.index }
                return a.length < b.length
            }
            for pair in near.prefix(3) where pair.length<1.0 {
                let j=pair.index
                guard edges.insert(min(i,j)*nodes.count+max(i,j)).inserted else { continue }
                let toward: Vector = nodes[j] - p
                let bend: Vector = Self.randomVector(&rng) * 0.40
                let strands=23+Int(21*pair.length)
                let birth=min(knots[i].birth,knots[j].birth)
                let strandPhase=rng.next()*2*Double.pi
                for k in 0..<strands {
                    let f: Double = (Double(k)+rng.next())/Double(strands)
                    let envelope: Double = 4*f*(1-f)
                    let center: Vector = p + toward * f
                    let p0: Vector = center + bend * envelope
                    let jitter=Self.randomVector(&rng)
                    let blur=0.011+0.040*envelope*rng.next()
                    let heat=rng.next(), opacity=0.17+0.48*rng.next()
                    let size=0.004+0.009*rng.next()
                    threads.append(WebPoint(origin:p0+(0.14+0.13*heat)*jitter,
                                             settled:p0+blur*jitter,heat:heat,opacity:opacity,size:size,
                                             birth:birth,strandPhase:strandPhase+3*f))
                }
            }
        }
        for knot in knots {
            let node=knot.position
            let strong=rng.next()<0.35
            for _ in 0..<(strong ? 24:11) {
                let jitter=Self.randomVector(&rng)
                let size=0.017+0.065*rng.next()
                let p=node+size*jitter
                threads.append(WebPoint(origin:node+0.18*jitter,
                    settled:p,heat:0.55+0.45*rng.next(),opacity:0.5+0.48*rng.next(),size:0.006+0.009*rng.next(),
                    birth:knot.birth,strandPhase:2*Double.pi*rng.next()))
            }
        }
        web=threads
    }

    /// The two families are illustrative, not a fit to survey images. The earliest
    /// galaxies are compact and clumpy; regular, extended disks are a later option.
    static func clumpyGalaxyGrowth(at value: Double) -> Double {
        smoothScene((bounded(value)-5.96)/0.84)
    }

    static func orderedGalaxyGrowth(at value: Double) -> Double {
        smoothScene((bounded(value)-6.86)/0.93)
    }

    func particles(at value: Double) -> [SceneParticle] {
        let u=Self.bounded(value)
        // The dark ages show no stars, galaxies or black-hole emission.
        // The matter web emerges gradually out of the dark ages instead of popping in.
        guard u >= 4.5 else { return [] }
        let structure=smoothScene((u-4.5)/1.8)
        let bright=smoothScene((u-5.23)/1.84)
        let ordered=Self.orderedGalaxyGrowth(at:u)
        var result: [SceneParticle]=[]
        result.reserveCapacity(web.count+knots.count*12)
        if structure>0.001 {
            let settle=smoothScene((u-4.6)/3.4), displayScale=0.93+0.22*settle
            for (index,s) in web.enumerated() {
                let assembly=smoothScene((u-4.6-s.birth)/(3.4-s.birth))
                let p=displayScale*(s.origin+(s.settled-s.origin)*assembly)
                let color=Vector(0.29+0.53*s.heat,0.46+0.31*s.heat,0.96-0.20*s.heat)
                // A faint moving contrast along the threads keeps the collapse legible;
                // never interpret it as a simulated velocity or a burst from the origin.
                let lightFront=0.80+0.20*cos(s.strandPhase-u*4.8)
                let alpha=structure*s.opacity*(0.21+0.77*bright)*lightFront
                result.append(SceneParticle(p,color.x,color.y,color.z,alpha,s.size))
                // Soft halo on a sparse subset gives the filaments a volumetric glow.
                if index%7 == 0 {
                    result.append(SceneParticle(p,color.x,color.y,color.z,alpha*0.22,s.size*5.5))
                }
            }
            if bright>0.04 {
                for (i,knot) in knots.enumerated() where i%2 == 0 {
                    let appear=smoothScene((u-5.23-1.02*knot.birth)/0.89)
                    if appear<0.01 { continue }
                    let p=displayScale*knot.position
                    let seed=smoothScene((u-6.57-0.67*knot.birth)/0.68)
                    if i%18 != 0 || seed<0.025 {
                        result.append(SceneParticle(p,1,0.80,0.51,0.20*appear,0.051))
                        result.append(SceneParticle(p,1,0.94,0.81,0.98*appear,0.011))
                    }
                    // A compact irregular starlight distribution in early
                    // galaxies. Only a subset settles into ordered disks later.
                    let galaxy=Self.clumpyGalaxyGrowth(at:u-0.56*knot.birth)
                    if i%4 == 0 && galaxy>0.01 {
                        let plane=knot.plane, cp=cos(plane), sp=sin(plane)
                        let order=i%8 == 0 ? ordered:0
                        let wobble=0.40*Double(i%7)
                        for j in 0..<20 {
                            let phase=Double(j/2)/10
                            let r=0.014+(0.048+0.023*order)*phase
                            let lane=12.9898*Double(j)+wobble
                            let irregular=lane+0.65*sin(lane*2.1)
                            let arm=2.7*phase+Double(j%2)*Double.pi
                            let shear=u*knot.spin/(0.65+phase)
                            let phi=irregular+order*(arm-irregular)+shear
                            let flatten=0.66+0.34*order
                            let x=r*cos(phi), z=r*flatten*sin(phi)
                            let y=(1-order)*0.013*sin(lane*1.8)
                            let offset=Vector(x,z*sp+y*cp,z*cp-y*sp)
                            let light=galaxy*(0.38-0.18*phase)
                            result.append(SceneParticle(p+offset,0.60+0.27*(1-phase),0.74,0.97,
                                                        light,0.003+0.004*(1-phase)))
                        }
                    }
                    // A few potential accreting seeds, not ubiquitous black
                    // holes. Only the surrounding gas glows; no dark sphere.
                    if i%18 == 0 && seed>0.025 {
                        let tilt=knot.plane+0.5
                        let glow=0.30*seed
                        let cp=cos(tilt),sp=sin(tilt)
                        let drift=u*0.54
                        for j in 0..<26 {
                            let phi=2*Double.pi*Double(j)/26+drift
                            let distance=0.034+0.004*sin(3*phi+u)
                            let xx=distance*cos(phi),zz=distance*sin(phi)
                            let p1=p+Vector(xx,zz*sp,zz*cp)
                            let brightness=glow*(0.73+0.27*cos(phi))
                            result.append(SceneParticle(p1,1,0.40+0.28*seed,0.21,brightness,0.008))
                        }
                    }
                }
            }
        }
        return result
    }
}

// Illustrative barred stellar disk. Coordinates are kpc and time is Myr;
// the dust gaps, H II-like knots and Solar-system overlays are art, not sky data.
struct MilkyWayScene {
    private enum Layer: Equatable {
        case oldDisk, youngStars, gas, bar, halo
    }
    private struct Sample {
        let r, theta, height, warpAmplitude, rate: Double
        let drift, driftRate, driftPhase: Double
        let color: Vector
        let alpha, size: Double

        init(r: Double, theta: Double, height: Double, layer: Layer,
             color: Vector, alpha: Double, size: Double, phase: Double = 0) {
            self.r = r
            self.theta = theta
            self.height = height
            self.color = color
            self.alpha = alpha
            self.size = size
            warpAmplitude = layer == .bar || layer == .halo ? 0 : MilkyWayScene.warpAmplitude(r)
            driftPhase = phase
            switch layer {
            case .oldDisk:
                rate = MilkyWayScene.omega(r); drift = 0; driftRate = 0
            case .youngStars:
                // Bounded epicyclic-style offset: associations drift relative to
                // the gas ridge without winding up the illustrative arms.
                rate = MilkyWayScene.spiralRate; drift = (0.14 + 0.012*r)/r
                driftRate = 0.032 + MilkyWayScene.omega(r)*0.35
            case .gas:
                rate = MilkyWayScene.spiralRate; drift = 0.045/r; driftRate = 0.025
            case .bar:
                rate = MilkyWayScene.spiralRate; drift = 0; driftRate = 0
            case .halo:
                rate = 0.006; drift = 0; driftRate = 0
            }
        }
    }
    private let samples: [Sample]
    private static let tau = 2 * Double.pi
    private static let spiralRate = 0.0195
    static let sagittariusA = Vector.zero // physical event horizon is unresolved in this scene
    private static let warm = Vector(1, 0.73, 0.48)
    private static let cream = Vector(1.0, 0.87, 0.71)
    private static let white = Vector(0.94, 0.91, 0.88)
    private static let rose = Vector(0.95, 0.35, 0.49)

    static func omega(_ r: Double) -> Double { 0.2325 / sqrt(r*r + 1.5) }

    private static func warpAmplitude(_ r: Double) -> Double {
        let q = max(0, (r - 7.6) / 8.4)
        return 1.24 * q * q
    }
    static func warp(_ r: Double, _ th: Double) -> Double {
        warpAmplitude(r) * sin(th - 0.55)
    }
    static func sun(_ t: Double) -> Vector {
        let th = 1.2 + omega(8.2)*t
        let r = 8.2 + 0.10*sin(t*0.036)
        return Vector(r*cos(th), warp(r,th)+0.11*sin(tau*t/70), r*sin(th))
    }

    private static func spiralAngle(_ r: Double, arm: Int) -> Double {
        // NASA/Spitzer: two dominant stellar arms connected to a central bar;
        // weaker partial arms are visible in gas/dust. ESA Gaia's face-on
        // illustration motivates the diffuse disk, not the exact geometry.
        // https://science.nasa.gov/resource/the-milky-way-galaxy/
        // https://www.esa.int/media/the-best-milky-way-map-by-gaia-labelled
        let phase = 0.47 + Double(arm) * Double.pi / 2
        let pitch = arm % 2 == 0 ? 0.244 : 0.305
        return phase + log(r / 3.25) / tan(pitch)
            + 0.055 * sin(r * 0.93 + Double(arm)) + 0.029 * sin(r * 2.7)
    }
    private static func mix(_ a: Vector, _ b: Vector, _ t: Double) -> Vector {
        a + (b-a)*t
    }

    // Illustrative light samples, not a resolved star catalogue or N-body run.
    // Widths and heights are in kpc-like scene units; soft particles stand in
    // for unresolved starlight. Exactly this budget is emitted before markers.
    init(count: Int = 12800) {
        let budget = max(1, min(count, 18000))
        var rng = SceneRandom(state: 0x15B4C97)
        var data: [Sample] = []
        data.reserveCapacity(budget)
        let armCount = budget * 39 / 100
        let bulgeCount = budget * 19 / 100
        let glowCount = budget * 14 / 100
        let haloCount = budget * 2 / 100
        let diskCount = budget - armCount - bulgeCount - glowCount - haloCount
        let diskColor = Vector(0.78, 0.76, 0.84)
        let blueCloud = Vector(0.43, 0.58, 0.86)

        for i in 0..<diskCount {
            let r = 0.75 + 15.4 * pow(rng.next(), 0.91)
            let theta = rng.next() * Self.tau
            let thick = i % 8 == 0
            let haze = i % 3 == 0
            let softness = pow(rng.next(), 3)
            let radialFade = exp(-r / 13) * (1 - 0.88 * smoothScene((r - 12) / 4.3))
            let d = (0.11 + 0.011 * r) * (thick ? 2.35 : 1.0)
            let color = Self.mix(diskColor, Self.cream, rng.next() * (thick ? 0.66 : 0.46))
            data.append(.init(r:r,theta:theta,height:rng.gauss()*d,layer:.oldDisk,color:color,
                              alpha:(haze ? 0.065 : (0.13+0.36*softness))*radialFade,
                              size:haze ? (0.18+0.36*rng.next()) : (0.016+0.035*softness)))
        }
        // Young associations, broad unresolved arm light, and a patchy warm
        // spur population share a smoothed spiral envelope, not a narrow curve.
        for i in 0..<(armCount+glowCount) {
            let diffuse = i >= armCount
            let pick = i % 10
            let arm = pick < 4 ? 0 : (pick < 8 ? 2 : (pick == 8 ? 1 : 3))
            let major = arm % 2 == 0
            let u = rng.next()
            let r: Double = major ? 3.15 + 12.2*pow(u,0.90)
                : (u < 0.60 ? 4.7 + 5.3*u : 9.45 + 7.8*(u-0.60))
            let phase = Double(arm) * 1.71
            let knot = 0.5 + 0.5 * sin(r*1.7+phase) * cos(r*0.62-phase)
            // Associations have short, uneven substructure along the wide arms.
            // Keeping the original sample budget avoids adding GPU work.
            let nest = 0.5 + 0.5 * sin(r*4.3+phase*1.3) * cos(r*2.7-phase*0.9)
            let width = (0.32 + 0.025*r) * (0.86+0.22*knot+0.12*nest)
            // Scatter measured normal to an arm. An angular-only offset would
            // compress this width by sin(pitch), producing luminous wires.
            let pitch = major ? 0.244 : 0.305
            let offset = width*rng.gauss() + (diffuse ? 0.10 : 0.25)
            let theta = Self.spiralAngle(r,arm:arm) + offset/(r*sin(pitch))
            let h = rng.gauss() * (0.075+0.008*r)
            let fade = 1 - 0.89 * smoothScene((r-11.1)/4.4)
            let weight = (major ? 1.0 : 0.71) * fade
            // Clumpy obscuring stripe/neighboring star formation, not black paint.
            let braid = -0.22 + 0.18*sin(r*2.25+phase) + 0.055*sin(r*6.8+phase)
            let laneCore = exp(-pow((offset-braid)/0.18,2))
            let laneLoss = 1 - laneCore*(0.41+0.29*knot+0.10*nest)
            let pink = diffuse && i % 11 == 0 && knot > 0.48
            let blueMix = diffuse ? 0.32 + 0.49*rng.next() : 0.17 + 0.62*rng.next()
            let tint = Self.mix(Self.white, pink ? Self.rose : blueCloud, blueMix)
            let bright = pow(rng.next(), 4.5)
            let size = diffuse ? (0.16+0.48*rng.next()) : (0.018+0.033*bright)
            let alpha = diffuse ? (0.040+0.067*knot+0.030*nest) : (0.16+0.55*bright+0.16*knot+0.065*nest)
            data.append(.init(r:r,theta:theta,height:h,layer:diffuse ? .gas : .youngStars,color:tint,
                              alpha:alpha*weight*laneLoss,size:size,phase:rng.next()*Self.tau))
        }
        for i in 0..<bulgeCount {
            let fuzz = i % 4 == 0
            let bar = i % 10 < 6
            let span = bar ? 1.58 : 0.92
            let along = rng.gauss()*span
            let tight = exp(-abs(along)*0.72)
            let across = rng.gauss()*(bar ? 0.30+0.46*tight : 0.66)
            let height = rng.gauss()*(0.19+0.57*tight)
            let r = hypot(along,across)
            let theta = atan2(across,along)+0.47
            let gold = Self.mix(Self.cream,Self.white,0.28+0.62*rng.next())
            let bright = pow(rng.next(),3)
            let fade = 1-0.9*smoothScene((abs(along)-2.7)/2.3)
            data.append(.init(r:r,theta:theta,height:height,layer:.bar,color:gold,
                              alpha:(fuzz ? 0.055+0.030*bright : 0.29+0.57*bright)*fade,
                              size:fuzz ? 0.20+0.35*rng.next() : 0.017+0.030*bright))
        }
        for i in 0..<haloCount {
            let r = 2.4 + 11.2*pow(rng.next(),1.6)
            let theta = rng.next()*Self.tau
            let h = (i%2==0 ? 1.0 : -1.0)*(0.5+2.8*pow(rng.next(),1.5))
            data.append(.init(r:r,theta:theta,height:h,layer:.halo,color:Self.mix(Self.white,Self.warm,0.38),
                              alpha:0.085+0.17*rng.next(),size:0.014+0.019*rng.next()))
        }
        samples = data
    }

    // Illustrative foreground extinction: trace each sample to the nearest
    // point in a thin, patchy equatorial sheet. Its braided lanes obscure only
    // light behind them and remain spatially stable under a camera orbit.
    // No measured dust map or black-hole shadow is implied by the dark band.
    static func dustTransmission(from p: Vector, to eye: Vector, barPhase: Double) -> Double {
        dustTransmission(from:p,to:eye,c:cos(barPhase),s:sin(barPhase))
    }
    private static func dustTransmission(from p: Vector, to eye: Vector, c: Double, s: Double) -> Double {
        let d = eye-p
        let offset = abs(d.y)>1e-7 ? max(0,min(1,-p.y/d.y)) : 0
        let q = p+offset*d
        let radial2 = q.x*q.x + q.z*q.z
        guard radial2 < 58, abs(q.y)<0.33 else { return 1 }
        let u = q.x*c+q.z*s, v = q.z*c-q.x*s
        let bend = 0.22*sin(1.13*u)+0.065*sin(3.6*u+1.2)
        let braid = bend + 0.42 + 0.10*sin(1.65*u-0.7)
        let laneA = 1-smoothScene((abs(v-bend)-0.14)/0.39)
        let laneB = (1-smoothScene((abs(v-braid)-0.05)/0.19))*0.68
        let ripple = 0.71+0.18*sin(u*2.7+v*3.1)+0.11*sin(u*6.7-v*5.3)
        let sheet = 1-smoothScene((abs(q.y)-0.045)/0.27)
        let fade = 1-smoothScene((radial2-19)/39)
        // A ray ending inside the dust sees less than the full column.
        let path = 0.39+0.61*smoothScene(min(abs(p.y),abs(eye.y))/0.28)
        let opticalDepth = (0.35+3.75*max(laneA,laneB))*ripple*sheet*fade*path
        return exp(-opticalDepth)
    }

    func particles(at value: Double, eye: Vector? = nil) -> [SceneParticle] {
        let t = value.isFinite ? min(1_000_000,max(0,value)) : 0
        let barPhase = 0.47+Self.spiralRate*t
        let c = cos(barPhase), sinBar = sin(barPhase)
        var result: [SceneParticle] = []
        result.reserveCapacity(samples.count+361)
        // Per-sample dust tracing is independent, so spread it over the CPU cores.
        let count = samples.count
        var stars = [SceneParticle](repeating: SceneParticle(.zero,0,0,0,0,0), count: count)
        samples.withUnsafeBufferPointer { src in
            stars.withUnsafeMutableBufferPointer { out in
                let outBase = out.baseAddress!
                let chunks = 8, per = (count+chunks-1)/chunks
                DispatchQueue.concurrentPerform(iterations: chunks) { chunk in
                    let lo = chunk*per, hi = min(count,lo+per)
                    guard lo < hi else { return }
                    for i in lo..<hi {
                        let s = src[i]
                        let drift = s.drift == 0 ? 0 : s.drift*(sin(s.driftPhase+s.driftRate*t)-sin(s.driftPhase))
                        let th = s.theta+s.rate*t+drift
                        let warpedHeight = s.warpAmplitude == 0 ? 0 : s.warpAmplitude*sin(th-0.55-t*0.0013)
                        let xyz = Vector(s.r*cos(th),s.height+warpedHeight,s.r*sin(th))
                        let visibility = eye.map { Self.dustTransmission(from:xyz,to:$0,c:c,s:sinBar) } ?? 1
                        let redden = 1-visibility
                        outBase[i] = SceneParticle(xyz,s.color.x,s.color.y*(1-0.13*redden),
                            s.color.z*(1-0.25*redden),s.alpha*visibility,s.size)
                    }
                }
            }
        }
        result.append(contentsOf: stars)
        let accent = Vector(0.94,0.62,0.29)
        let solarSamples = min(360,Int(t/0.65))
        if solarSamples>0 {
            for j in 0..<solarSamples {
                let f=Double(j+1)/Double(solarSamples)
                let p=Self.sun(t-Double(solarSamples-j)*0.65)
                result.append(SceneParticle(p,accent.x,accent.y,accent.z,0.20*f*f,0.018+0.01*f))
            }
        }
        // The Solar System is unresolved at this scale. This single amber
        // point indicates the Sun's location, not its rendered diameter.
        result.append(SceneParticle(Self.sun(t),1,0.78,0.48,0.85,0.072))
        return result
    }
}
