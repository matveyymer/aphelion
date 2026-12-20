import Foundation

struct Catalog: Decodable {
    struct Basis: Decodable {
        let u: [Double]
        let v: [Double]
        let n: [Double]?
    }
    struct Body: Decodable, Identifiable {
        let id: String
        let name: String
        let category: String
        let mode: String?
        let parent: String?
        let radius: Double?
        let color: String?
        let type: String?
        let description: String?
        let a: Double?
        let e: Double?
        let i: Double?
        let node: Double?
        let peri: Double?
        let period: Double?
        let epoch: Double?
        let axis: Double?
        let phase: Double?
        let basis: Basis?
        let ecc: Double?
        let ecw: Double?
        let position: [Double]?
        let direction: [Double]?
        let distance: Double?
        let rate: Double?
        let who: String?
        let sign: Double?
        let offset: Double?
        let lagPhase: Double?
        let rotation: Double?
        let pulsarPeriod: Double?
        let pulsarRadio: Bool?
        let massText: String?
        let temperature: Double?
        let gm: Double?

        var relativeGM: Double { (gm ?? 0) * Gravity.scale }

        func relativePosition(at day: Double) -> Vector? {
            guard let axis, let period, period != 0 else { return nil }
            let angle = (phase ?? 0) + 2 * Double.pi * day / period
            var c = axis * cos(angle), s = axis * sin(angle)
            if id == "moon" {
                let rad = Double.pi / 180
                let m = (134.963 + 13.064993*day)*rad
                let d = (297.850 + 12.190749*day)*rad
                let longitude = (218.316+13.176396*day+6.289*sin(m)+1.274*sin(2*d-m)+0.658*sin(2*d))*rad
                let r = (385001-20905*cos(m)-3699*cos(2*d-m)-2956*cos(2*d))/149597870.7
                let tilt = 5.145*rad
                let node = (125.0445479-0.0529538083*day)*rad
                let p = Vector(r*cos(longitude),r*sin(longitude),0)
                let k = Vector(cos(node),sin(node),0)
                return cos(tilt)*p + sin(tilt)*cross(k,p) + ((1-cos(tilt))*dot(k,p))*k
            } else if let e = ecc, e > 0, e < 1 {
                let anomaly = OrbitalElements.kepler(OrbitalElements.wrap(angle),e)
                let x = axis*(cos(anomaly)-e)
                let y = axis*sqrt(1-e*e)*sin(anomaly)
                let w = ecw ?? 0
                c = x*cos(w)-y*sin(w)
                s = x*sin(w)+y*cos(w)
            }
            if let b = basis, let u = vector(b.u), let v = vector(b.v) {
                return c*u+s*v
            }
            return Vector(c,s,0)
        }

        func keplerPosition(at day: Double) -> Vector? {
            guard let a, let e, let i, let node, let peri, let period, let epoch, period > 0 else { return nil }
            let m = OrbitalElements.wrap(2*Double.pi*(day-epoch)/period)
            return OrbitalElements.xyz(a:a,e:e,i:i,node:node,peri:peri,anomaly:OrbitalElements.kepler(m,e))
        }
    }

    let objects: [Body]
    let starMotion: [String:[Double]]
    let barycentre: [Double]
    let poles: [String:Basis]
    let j2: [String:[Double]]
    let referenceDay: Double

    /// Construct once during decoding. Lighting, rotation, AR and the live map
    /// all share this immutable index while the original order stays intact.
    let byID: [String:Body]

    private enum CodingKeys: String, CodingKey {
        case objects, starMotion, barycentre, poles, j2, referenceDay
    }

    init(from decoder: Decoder) throws {
        let data=try decoder.container(keyedBy:CodingKeys.self)
        objects=try data.decode([Body].self,forKey:.objects)
        starMotion=try data.decode([String:[Double]].self,forKey:.starMotion)
        barycentre=try data.decode([Double].self,forKey:.barycentre)
        poles=try data.decode([String:Basis].self,forKey:.poles)
        j2=try data.decode([String:[Double]].self,forKey:.j2)
        referenceDay=try data.decode(Double.self,forKey:.referenceDay)
        guard !objects.isEmpty else {throw PhysicsError.invalidState}
        var index=[String:Body](minimumCapacity:objects.count)
        for body in objects {
            guard !body.id.isEmpty,index.updateValue(body,forKey:body.id)==nil else {
                throw PhysicsError.invalidState
            }
        }
        byID=index
        for b in objects {
            if let host=b.parent,byID[host] == nil {throw PhysicsError.invalidState}
            if b.mode=="companion" {
                guard let id=b.who,let host=byID[id],host.category=="star",host.mode=="static",
                      vector(b.position) != nil,vector(host.position) != nil else{throw PhysicsError.invalidState}
            }
        }
    }

    static func load(_ url: URL) throws -> Self {
        try JSONDecoder().decode(Self.self,from:Data(contentsOf:url))
    }
}

func vector(_ values: [Double]?) -> Vector? {
    guard let values, values.count == 3, values.allSatisfy({$0.isFinite}) else { return nil }
    return Vector(values[0],values[1],values[2])
}


/// Observational links and illustrative render bounds are not body radii
/// or dynamical inputs. Distances correspond to the bundled map centres.
enum NebulaCatalog {
    struct Record: Sendable {
        let distanceLY: Double
        let renderRadiusLY: Double
        let style: Float
        let stellarKey: String
        let imagePage: String
        let imagePreview: String
        let credits: String
        let aliases: String
        var radiusAU: Double { renderRadiusLY * 63_241.077 }
    }

    static let records: [String:Record] = [
        "m42": .init(distanceLY:1500,renderRadiusLY:20,style:1,stellarKey:"nebula.m42.stars",
                     imagePage:"https://science.nasa.gov/image-detail/orion-nebula-xlarge_web/",
                     imagePreview:"https://science.nasa.gov/wp-content/uploads/2023/04/orion-nebula-xlarge_web-jpg.webp",credits:"NASA, ESA, M. Robberto (Space Telescope Science Institute/ESA) and the Hubble Space Telescope Orion Treasury Project Team",aliases:"NGC 1976 Orion Орион Трапеция"),
        "m8": .init(distanceLY:4000,renderRadiusLY:25,style:2,stellarKey:"nebula.m8.stars",
                     imagePage:"https://science.nasa.gov/image-detail/hubble-lagoon-nebula-visible-light/",
                     imagePreview:"https://science.nasa.gov/wp-content/uploads/2024/03/hubble-lagoon-nebula-visible-light.jpg",credits:"NASA, ESA, and STScI",aliases:"NGC 6523 Lagoon Лагуна Herschel 36"),
        "m1": .init(distanceLY:6500,renderRadiusLY:3,style:3,stellarKey:"nebula.m1.stars",
                     imagePage:"https://science.nasa.gov/image-detail/hubble-nebula-crab-nebula-display-1/",
                     imagePreview:"https://science.nasa.gov/wp-content/uploads/2023/04/hubble-nebula-crab-nebula-display-1-jpg.webp",credits:"NASA, ESA, J. Hester and A. Loll (Arizona State University)",aliases:"NGC 1952 Crab Краб B0531+21"),
        "m57": .init(distanceLY:2000,renderRadiusLY:0.65,style:4,stellarKey:"nebula.m57.stars",
                     imagePage:"https://science.nasa.gov/image-detail/ring-nebula-full_jpg/",
                     imagePreview:"https://science.nasa.gov/wp-content/uploads/2023/04/ring-nebula-full_jpg-jpg.webp",credits:"NASA, ESA and the Hubble Heritage (STScI/AURA)-ESA/Hubble Collaboration",aliases:"NGC 6720 Ring Кольцо")
    ]
}
