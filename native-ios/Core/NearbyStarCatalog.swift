import Foundation

/// The astrometric catalogue stays outside Universe/N-body and its frame snapshots.
struct NearbyStarCatalog: Decodable {
    struct Record: Decodable {
        let i:Int
        let n:String
        let p:[Double]
        let g,c:Double?

        var color:String {
            guard let c else {return "#c8bbaf"}
            return c<0.35 ? "#bfd5ff" : c<0.80 ? "#fff0ce" : c<1.45 ? "#ffd0a1" : "#ec9871"
        }
    }
    let schema:Int
    let objects:[Record]
    static func load(_ url:URL) throws -> Self {
        let pack=try JSONDecoder().decode(Self.self,from:Data(contentsOf:url))
        guard pack.schema==1,Set(pack.objects.map(\.i)).count==pack.objects.count,
              pack.objects.allSatisfy({row in
                  row.i>0 && !row.n.isEmpty && row.p.count==3 && row.p.allSatisfy(\.isFinite)
                  && (0...5_156_621).contains(norm(Vector(row.p[0],row.p[1],row.p[2])))
              }) else {throw PhysicsError.invalidState}
        return pack
    }
    static let bundled:Self? = {
        guard let url=Bundle.main.url(forResource:"nearby-stars",withExtension:"json") else{return nil}
        return try? load(url)
    }()
}
