import Foundation

struct NearbyMapStars {
    struct Star {
        let body:Catalog.Body
        let position:Vector
    }
    let records:[Star]
    let index:NearbyStarLOD
    let searchIndex:CatalogSearchIndex
    let byID:[String:Star]

    init(_ catalog:NearbyStarCatalog?) {
        records=(catalog?.objects ?? []).compactMap { row in
            guard let p=vector(row.p) else{return nil}
            let body=Catalog.Body(id:"cns5-\(row.i)",name:row.n,category:"star",mode:"nearby",
                                  parent:nil,radius:nil,color:row.color,type:"nearby.type",description:nil,
                                  a:nil,e:nil,i:nil,node:nil,peri:nil,period:nil,epoch:nil,axis:nil,phase:nil,
                                  basis:nil,ecc:nil,ecw:nil,position:row.p,direction:nil,distance:nil,rate:nil,
                                  who:nil,sign:nil,offset:nil,lagPhase:nil,rotation:nil,pulsarPeriod:nil,
                                  pulsarRadio:nil,massText:nil,temperature:nil,gm:nil)
            return Star(body:body,position:p)
        }
        byID=Dictionary(uniqueKeysWithValues:records.map { ($0.body.id,$0) })
        searchIndex=CatalogSearchIndex(objects:records.map(\.body))
        index=NearbyStarLOD(positions:records.map(\.position))
    }
    static let bundled=Self(NearbyStarCatalog.bundled)
}
