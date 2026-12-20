import SwiftUI

/// Illustrative view only: not a claim that the 2019 outburst is ongoing.
struct AccretionPairView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval:1.0/30,paused:reduceMotion)) { tick in
            let angle=reduceMotion ? 0 : tick.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy:10)*2*Double.pi/10
            Canvas { context,size in
                let unit=min(size.width/3.55,size.height/2.8)
                let x=size.width/2,y=size.height/2
                let ratio=V3101Binary.donorMass/(V3101Binary.primaryMass+V3101Binary.donorMass)
                func point(_ a:Double,_ b:Double)->CGPoint {CGPoint(x:x+a*unit,y:y+b*unit)}
                let squash=cos(V3101Binary.inclination)
                let white=point(-ratio*cos(angle),-ratio*sin(angle)*squash)
                let brown=point((1-ratio)*cos(angle),(1-ratio)*sin(angle)*squash)
                func disk(_ center:CGPoint,_ r:Double,_ k:Double=1)->Path {
                    Path(ellipseIn:CGRect(x:center.x-r*unit,y:center.y-r*unit*k,width:2*r*unit,height:2*r*unit*k))
                }
                let sep=V3101Binary.orbitalSeparation*149597870.7
                let diskR=V3101Binary.diskRadiusKm/sep
                for i in (1...18).reversed() {
                    let u=Double(i)/18
                    let c=Color(red:0.36+0.54*(1-u),green:0.63+0.25*(1-u),blue:1)
                    context.stroke(disk(white,diskR*u,squash),with:.color(c.opacity(0.12+0.53*(1-u))),lineWidth:2)
                }
                let start=point((0.70-ratio)*cos(angle),(0.70-ratio)*sin(angle)*squash)
                let endAngle=angle-0.58
                let end=CGPoint(x:white.x+diskR*unit*cos(endAngle),y:white.y+diskR*unit*sin(endAngle)*squash)
                let mid=point(0.54*cos(angle-0.14),0.54*sin(angle-0.14)*squash)
                var stream=Path();stream.move(to:start);stream.addQuadCurve(to:end,control:mid)
                context.stroke(stream,with:.linearGradient(Gradient(colors:[.orange,.cyan]),startPoint:start,endPoint:end),
                               style:StrokeStyle(lineWidth:2.5,lineCap:.round))
                context.fill(disk(end,0.032),with:.color(.white))
                context.fill(disk(white,max(0.036,V3101Binary.whiteDwarfRadiusKm/sep)),with:.color(.white))
                let r=V3101Binary.donorRadiusKm/sep
                context.fill(disk(brown,r),with:.radialGradient(Gradient(colors:[Color(red:0.84,green:0.48,blue:0.29),Color(red:0.25,green:0.1,blue:0.1)]),
                                                               center:brown,startRadius:0,endRadius:r*unit))
            }
        }
        .frame(height:200)
        .background(Color(white:0.025))
        .accessibilityLabel(Text("v3101.diagram"))
    }
}
