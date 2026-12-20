import Foundation

/// Fixed world cells, not screen cells. A small pan never replaces a star
/// simply because a different object crossed a pixel boundary.
struct NearbyStarLOD {
    struct Point {
        let id:Int
        let opacity:Double
    }
    static let coarseRange=10...25
    private let positions:[Vector]
    private let top:[[SIMD2<Int>:[Int]]]
    private let side:[[SIMD2<Int>:[Int]]]

    /// Input order is the catalogue's fixed bright-first priority.
    init(positions:[Vector]) {
        self.positions=positions
        func build(_ side:Bool)->[[SIMD2<Int>:[Int]]] {
            Self.coarseRange.map { power in
                let width=pow(2,Double(power))
                var grid:[SIMD2<Int>:[Int]]=[:]
                for (index,p) in positions.enumerated() {
                    let cell=SIMD2(Int(floor(p.x/width)),Int(floor((side ? p.z:p.y)/width)))
                    if power==Self.coarseRange.lowerBound || grid[cell]==nil {
                        grid[cell,default:[]].append(index)
                    }
                }
                return grid
            }
        }
        top=build(false);side=build(true)
    }

    static func smooth(_ value:Double)->Double {
        let t=max(0,min(1,value))
        return t*t*(3-2*t)
    }

    func sample(for p:MapProjection)->[Point] {
        guard p.eventView==nil,p.scale.isFinite,p.scale>0,
              p.size.x.isFinite,p.size.y.isFinite,p.size.x>0,p.size.y>0 else{return []}
        if p.isPerspective {
            // The orthographic XY/XZ grids do not bound an oblique view frustum.
            // Check the bounded astrometric data against this frustum, with the
            // same cap and an edge fade before we allocate any render items.
            var result:[Point]=[]
            result.reserveCapacity(220)
            for id in positions.indices {
                let q=p.point(positions[id])
                guard q.x.isFinite,q.y.isFinite else{continue}
                let margin=min(q.x,q.y,p.size.x-q.x,p.size.y-q.y)
                guard margin>0 else{continue}
                result.append(.init(id:id,opacity:Self.smooth(margin/16)))
                if result.count==220 {break}
            }
            return result
        }
        let level=max(Double(Self.coarseRange.lowerBound),min(Double(Self.coarseRange.upperBound),log2(44/p.scale)))
        let lower=Int(floor(level)), upper=min(Self.coarseRange.upperBound,lower+1)
        let mix=Self.smooth(level-Double(lower))
        let y=p.side ? p.origin.z:p.origin.y
        let low=SIMD2(p.origin.x-p.center.x/p.scale,y+(p.center.y-p.size.y)/p.scale)
        let high=SIMD2(p.origin.x+(p.size.x-p.center.x)/p.scale,y+p.center.y/p.scale)
        let grid=p.side ? side:top
        var weights:[Int:Double]=[:]
        func gather(_ power:Int,_ weight:Double) {
            guard weight>0 else{return}
            let width=pow(2,Double(power))
            // The source sphere is bounded; clamp before converting to Int.
            let bound=ceil(5_156_621/width)
            let a=SIMD2(max(-bound,floor(low.x/width)),max(-bound,floor(low.y/width)))
            let b=SIMD2(min(bound,floor(high.x/width)),min(bound,floor(high.y/width)))
            guard a.x<=b.x,a.y<=b.y else{return}
            let table=grid[power-Self.coarseRange.lowerBound]
            for x in Int(a.x)...Int(b.x) {
                for y in Int(a.y)...Int(b.y) {
                    guard let ids=table[SIMD2(x,y)] else {continue}
                    for id in ids {
                        let world=positions[id]
                        let v=p.side ? world.z:world.y
                        guard world.x>=low.x,world.x<=high.x,v>=low.y,v<=high.y else {continue}
                        weights[id,default:0]+=weight
                    }
                }
            }
        }
        gather(lower,1-mix);gather(upper,mix)
        return weights.keys.sorted().prefix(220).map { .init(id:$0,opacity:min(1,weights[$0] ?? 0)) }
    }
}
