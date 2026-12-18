import Foundation

// Native subset of v205's mathematical accuracy suite. Report measured values,
// never hard-code a pass, and distinguish numerical checks from resource checks.
enum Accuracy {
    struct Result: Identifiable {
        let id: String
        var group = ""
        let measured,expected,tolerance: Double
        var passed: Bool { measured.isFinite && abs(measured-expected)<=tolerance }
    }
    /// Propagate from one reference state to the next without resetting to the
    /// target sample. This is an independent residual within the bundled DE440
    /// dataset, not a fresh Horizons query. Both vectors are heliocentric.
    struct EphemerisResidual {
        let id:String
        let days,positionKm,velocityKmS:Double
    }
    static func residuals(ephemeris:Ephemeris,index:Int) throws -> [EphemerisResidual] {
        guard index>=0,index+1<ephemeris.epochs.count else{throw PhysicsError.invalidInterval}
        let start=ephemeris.epochs[index],end=ephemeris.epochs[index+1]
        var model=try ephemeris.initialSystem(near:start)
        try model.advance(to:end)
        return try Ephemeris.ids.dropFirst().enumerated().map { i,id in
            guard let truth=ephemeris.bodies[id]?[index+1],truth.count==6 else{throw PhysicsError.invalidState}
            let pos=model.positions[i+1]-model.positions[0]
            let vel=model.velocities[i+1]-model.velocities[0]
            let p=Vector(truth[0],truth[1],truth[2]),v=Vector(truth[3],truth[4],truth[5])
            return EphemerisResidual(id:id,days:end-start,positionKm:norm(pos-p)*149597870.7,
                                     velocityKmS:norm(vel-v)*149597870.7/86400)
        }
    }

    /// Isolate the 1PN contribution in a Sun–Mercury two-body problem.
    /// Compare equal numbers of radial cycles, not osculating elements at
    /// unrelated orbital phases. Both runs use the same RK4 step so the
    /// Newtonian control does not introduce Yoshida-vs-RK4 apsidal drift.
    static func mercuryPrecession(maxStep: Double = 0.2) throws -> Double {
        guard maxStep.isFinite, (0.01...0.5).contains(maxStep) else { throw PhysicsError.invalidInterval }
        let a = 0.387098, e = 0.20563, century = 36525.0
        let r = a * (1 - e)
        let v = sqrt(Gravity.sun * (1 + e) / r)
        let cycles = 415 // approximately one Julian century
        func radialDot(_ orbit: NBody) -> Double {
            dot(orbit.positions[1] - orbit.positions[0], orbit.velocities[1] - orbit.velocities[0])
        }
        func perihelion(relativistic: Bool) throws -> (direction: Vector, time: Double) {
            var orbit = NBody()
            orbit.relativistic = relativistic
            orbit.add(gm: Gravity.sun, position: .zero, velocity: .zero)
            orbit.add(gm: 0, position: Vector(r, 0, 0), velocity: Vector(0, v, 0))
            var count = 0
            var radial = radialDot(orbit)
            while orbit.time < century + 100 {
                let previous = orbit
                try orbit.stepRK4(maxStep)
                let next = radialDot(orbit)
                // Exclude the starting perihelion (radial == 0) and aphelia.
                if radial < 0 && next >= 0 {
                    count += 1
                    if count == cycles {
                        var lo = 0.0, hi = maxStep
                        for _ in 0..<26 {
                            let mid = (lo + hi) / 2
                            var sample = previous
                            try sample.stepRK4(mid)
                            if radialDot(sample) < 0 { lo = mid } else { hi = mid }
                        }
                        var atPerihelion = previous
                        try atPerihelion.stepRK4((lo + hi) / 2)
                        return (atPerihelion.positions[1] - atPerihelion.positions[0], atPerihelion.time)
                    }
                }
                radial = next
            }
            throw PhysicsError.invalidState
        }
        let gr = try perihelion(relativistic: true), newton = try perihelion(relativistic: false)
        return atan2(cross(newton.direction, gr.direction).z, dot(newton.direction, gr.direction))
            * century / gr.time
    }

    static func solarTextureCheck(hasTexture: (String) -> Bool) -> Result {
        // Only bodies with atlas maps are expected here; the Sun is procedural.
        let required = ["mercury", "venus", "earth", "moon", "mars", "jupiter", "saturn", "uranus", "neptune"]
        return Result(id: "Карты восьми планет и Луны (Солнце процедурное)", group: "Ресурсы",
                      measured: Double(required.filter(hasTexture).count), expected: Double(required.count), tolerance: 0)
    }

    static func run() throws -> [Result] {
        var out:[Result]=[]
        var group="Время"
        func check(_ id:String,_ value:Double,_ expected:Double,_ tol:Double) {
            out.append(Result(id:id,group:group,measured:value,expected:expected,tolerance:tol))
        }
        let epoch=Date(timeIntervalSince1970:946728000)
        check("J2000: TDB − UTC, с",AstronomicalTime.tdbDays(epoch)*86400,64.184,0.003)
        let tdbEpoch=Date(timeIntervalSince1970:946728000-64.184)
        check("JD эпохи J2000",2451545+AstronomicalTime.tdbDays(tdbEpoch),2451545,3e-8)
        let now=Date()
        check("TT − UTC сейчас, с",AstronomicalTime.tdbDays(now)*86400-(now.timeIntervalSince1970-946728000),69.184,0.01)
        group="Константы и математика"
        check("Скорость света, а.е./сут",Gravity.c,299792.458*86400/149597870.7,1e-6)
        check("GM Солнца (сравнение с k²)",Gravity.sun,0.01720209895*0.01720209895,1e-12)
        var seed:UInt32=12345,maxError=0.0
        for e in [0.1,0.5,0.9,0.99] {
            for _ in 0..<1000 {
                seed=seed &* 1664525 &+ 1013904223
                let m=Double(seed)/4294967296*6.2831853
                let E=OrbitalElements.kepler(m,e)
                maxError=max(maxError,abs(E-e*sin(E)-m))
            }
        }
        check("Уравнение Кеплера · 4000 случаев",maxError,0,1e-10)
        var geometry=0.0
        for i in 0..<500 {
            let n=Double(i),a=0.4+n*0.07,e=Double(i%97)/100,E=n*0.37
            let p=OrbitalElements.xyz(a:a,e:e,i:Double(i%30)*0.01,node:n*0.1,peri:n*0.2,anomaly:E)
            geometry=max(geometry,abs(norm(p)-a*(1-e*cos(E))))
        }
        check("Геометрия эллипса · 500 случаев",geometry,0,1e-12)
        group="Законы сохранения"
        var s=NBody()
        s.add(gm:Gravity.sun,position:.zero,velocity:.zero)
        let params:[(Double,Double,Double)]=[(0.387,0.206,6023600),(1,0.0167,328900),(5.2,0.048,1047.3486),(9.58,0.056,3497.898)]
        for (i,param) in params.enumerated() {
            let (a,e,ratio)=param,angle=Double(i),r=a*(1-e),v=sqrt(Gravity.sun*(1+e)/r)
            s.add(gm:Gravity.sun/ratio,position:Vector(r*cos(angle),r*sin(angle),0.05*r*sin(2*angle)),velocity:Vector(-v*sin(angle),v*cos(angle),0.01*v))
        }
        s.barycentre()
        let energy=s.energy(),moment=s.angularMomentum()
        try s.advance(to:73050,maxStep:0.5)
        check("Энергия · 200 лет",abs((s.energy()-energy)/energy),0,1e-8)
        check("Момент импульса · 200 лет",norm(s.angularMomentum()-moment)/norm(moment),0,1e-10)
        let scale=s.gm.indices.reduce(0.0){$0+s.gm[$1]*norm(s.velocities[$1])}
        check("Импульс · 200 лет",norm(s.momentum())/max(scale,1e-30),0,1e-12)
        group="Релятивность"
        check("Прецессия перигелия Меркурия (ОТО), рад/век",try mercuryPrecession(),2.0838e-4,2.5e-7)
        let k=Kerr.Parameters(spin:0)
        check("Шварцшильд: горизонт",k.horizon,2,1e-12)
        check("Шварцшильд: ISCO",k.isco,6,1e-12)
        let ray=try Kerr.ray(x:Vector(20,0,0),direction:Vector(-1,0,0),spin:0.8)
        check("Керр: нулевой гамильтониан",Kerr.hamiltonian(ray,0.8),0,1e-10)
        group="Вращение"
        if let url=Bundle.main.url(forResource:"catalog",withExtension:"json"),let catalog=try? Catalog.load(url) {
            if let earth=catalog.objects.first(where:{$0.id == "earth"})?.rotation { check("Звёздные сутки Земли, сут",earth,0.99726958,1e-7) }
            if let moon=catalog.objects.first(where:{$0.id == "moon"})?.period { check("Сидерический месяц Луны, сут",moon,27.3217,1e-3) }
        }
        if let url=Bundle.main.url(forResource:"de",withExtension:"json"),
           let ephemeris=try? Ephemeris.load(url),ephemeris.epochs.count>1 {
            group="DE440: остатки прогноза за год"
            let day=AstronomicalTime.tdbDays(now)
            let index=(0..<(ephemeris.epochs.count-1)).min(by:{abs(ephemeris.epochs[$0]-day)<abs(ephemeris.epochs[$1]-day)}) ?? 0
            // Broad diagnostic thresholds, not a claim of observational accuracy.
            for residual in try residuals(ephemeris:ephemeris,index:index) {
                check("DE440 · "+residual.id+" · км",residual.positionKm,0,100_000)
            }
        }
        if Bundle.main.url(forResource:"catalog",withExtension:"json") != nil {
            out.append(solarTextureCheck { id in
                Bundle.main.url(forResource:id,withExtension:"jpg",subdirectory:"Textures") != nil
            })
        }
        return out
    }
}
