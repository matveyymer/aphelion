import Foundation

// Native subset of v205's mathematical accuracy suite. Report measured values,
// never hard-code a pass, and distinguish numerical checks from resource checks.
enum Accuracy {
    struct Result: Identifiable {
        let id: String
        let measured,expected,tolerance: Double
        var passed: Bool { measured.isFinite && abs(measured-expected)<=tolerance }
    }
    static func run() throws -> [Result] {
        var out:[Result]=[]
        func check(_ id:String,_ value:Double,_ expected:Double,_ tol:Double) {
            out.append(Result(id:id,measured:value,expected:expected,tolerance:tol))
        }
        let epoch=Date(timeIntervalSince1970:946728000)
        check("J2000: TDB − UTC, с",AstronomicalTime.tdbDays(epoch)*86400,64.184,0.003)
        let tdbEpoch=Date(timeIntervalSince1970:946728000-64.184)
        check("JD эпохи J2000",2451545+AstronomicalTime.tdbDays(tdbEpoch),2451545,3e-8)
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
        let k=Kerr.Parameters(spin:0)
        check("Шварцшильд: горизонт",k.horizon,2,1e-12)
        check("Шварцшильд: ISCO",k.isco,6,1e-12)
        let ray=try Kerr.ray(x:Vector(20,0,0),direction:Vector(-1,0,0),spin:0.8)
        check("Керр: нулевой гамильтониан",Kerr.hamiltonian(ray,0.8),0,1e-10)
        return out
    }
}
