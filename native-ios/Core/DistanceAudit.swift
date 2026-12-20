import Foundation

/// A local, reproducible snapshot of the same geometric states that the app renders.
struct DistanceAuditRecord: Codable, Identifiable {
    static let kmPerAU=149_597_870.7
    static let offsets:[Double]=[0,1,7,30]
    static let maximumRecords=40
    static let storageKey="accuracy.distanceAudit.v1"

    struct Pair {
        let origin,target:String
        let horizonsOrigin,horizonsTarget:Int
        static let primary:[Self]=[
            .init(origin:"earth",target:"moon",horizonsOrigin:399,horizonsTarget:301),
            .init(origin:"earth",target:"mars",horizonsOrigin:399,horizonsTarget:499),
            .init(origin:"jupiter",target:"io",horizonsOrigin:599,horizonsTarget:501),
            .init(origin:"saturn",target:"titan",horizonsOrigin:699,horizonsTarget:606),
            .init(origin:"sun",target:"earth",horizonsOrigin:10,horizonsTarget:399),
            .init(origin:"sun",target:"mercury",horizonsOrigin:10,horizonsTarget:199),
            .init(origin:"sun",target:"venus",horizonsOrigin:10,horizonsTarget:299),
            .init(origin:"sun",target:"jupiter",horizonsOrigin:10,horizonsTarget:599),
            .init(origin:"sun",target:"saturn",horizonsOrigin:10,horizonsTarget:699),
            .init(origin:"sun",target:"uranus",horizonsOrigin:10,horizonsTarget:799),
            .init(origin:"sun",target:"neptune",horizonsOrigin:10,horizonsTarget:899)
        ]
    }

    struct Settings:Codable {
        let relativistic,adaptive,j2:Bool
    }
    struct Row:Codable,Identifiable {
        let origin,target:String
        let horizonsOrigin,horizonsTarget:Int
        let originModel,targetModel:String
        let x,y,z,distance:Double
        var id:String {origin+"-"+target}
    }

    let id:UUID
    let day:Double
    let utc:Date
    let mode:String
    let build,source:String
    let settings:Settings
    let rows:[Row]

    init(day:Double,utc:Date,positions:[String:Vector],labels:[String:String],mode:String,build:String,source:String,settings:Settings) {
        id=UUID()
        self.day=day;self.utc=utc;self.mode=mode;self.build=build;self.source=source;self.settings=settings
        rows=Pair.primary.compactMap { pair in
            guard let a=positions[pair.origin],let b=positions[pair.target] else{return nil}
            let v=(b-a)*Self.kmPerAU
            let d=norm(v)
            guard d.isFinite else{return nil}
            return Row(origin:pair.origin,target:pair.target,horizonsOrigin:pair.horizonsOrigin,
                       horizonsTarget:pair.horizonsTarget,originModel:labels[pair.origin] ?? "",
                       targetModel:labels[pair.target] ?? "",x:v.x,y:v.y,z:v.z,distance:d)
        }
    }

    static func csv(_ records:[Self])->String {
        let header="sample_id,mode,utc,jd_tdb,tdb_days_since_j2000,frame,origin,target,horizons_center_id,horizons_target_id,dx_km,dy_km,dz_km,distance_km,build,ephemeris_source,origin_model,target_model,1pn,adaptive,j2"
        func field(_ s:String)->String {
            "\""+s.replacingOccurrences(of:"\"",with:"\"\"")+"\""
        }
        let iso=ISO8601DateFormatter()
        iso.formatOptions=[.withInternetDateTime,.withFractionalSeconds]
        let rows=records.reversed().flatMap { r in
            r.rows.map { row -> String in
                let epoch=[r.id.uuidString,r.mode,iso.string(from:r.utc),String(2_451_545+r.day),String(r.day),"ECLIPJ2000"]
                let pair=[row.origin,row.target,String(row.horizonsOrigin),String(row.horizonsTarget)]
                let vector=[String(row.x),String(row.y),String(row.z),String(row.distance)]
                let flags=[r.build,r.source,row.originModel,row.targetModel,
                           String(r.settings.relativistic),String(r.settings.adaptive),String(r.settings.j2)]
                return (epoch+pair+vector+flags).map(field).joined(separator:",")
            }
        }
        return ([header]+rows).joined(separator:"\r\n")+"\r\n"
    }
}

/// The saved format is a JSON array, newest first. Empty data represents a cleared log.
enum DistanceAuditLog {
    static func read(_ data: Data) throws -> [DistanceAuditRecord] {
        guard !data.isEmpty else { return [] }
        return try JSONDecoder().decode([DistanceAuditRecord].self, from: data)
    }

    static func adding(_ samples: [DistanceAuditRecord], to data: Data) throws -> Data {
        let valid = samples.filter { !$0.rows.isEmpty }
        guard !valid.isEmpty else { throw CocoaError(.fileWriteUnknown) }
        // Fail before writing if a previous version of the log cannot be read.
        let existing = try read(data)
        let records = Array(valid.reversed()) + existing
        return try JSONEncoder().encode(Array(records.prefix(DistanceAuditRecord.maximumRecords)))
    }
}
