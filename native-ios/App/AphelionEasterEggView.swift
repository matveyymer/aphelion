import SwiftUI

/// Three original, offline illustrations. Nothing here is a mission photograph or recording.
struct AphelionEasterEggView: View {
    let kind: AphelionEasterEgg

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private var title: LocalizedStringKey {
        switch kind {
        case .voyager: return "easter.voyager.title"
        case .transit: return "easter.transit.title"
        case .pulsar: return "easter.pulsar.title"
        }
    }

    private var explanation: LocalizedStringKey {
        switch kind {
        case .voyager: return "easter.voyager.body"
        case .transit: return "easter.transit.body"
        case .pulsar: return "easter.pulsar.body"
        }
    }

    private var contextURL:URL? {
        switch kind {
        case .voyager: return URL(string:"https://science.nasa.gov/mission/voyager/golden-record-contents/images/")
        case .transit: return URL(string:"https://science.nasa.gov/missions/hubble/hubble-captures-rare-triple-moon-conjunction/")
        case .pulsar: return URL(string:"https://science.nasa.gov/mission/hubble/science/science-behind-the-discoveries/hubble-pulsars/")
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                TimelineView(.animation(minimumInterval:1.0/30,paused:reduceMotion || scenePhase != .active)) { timeline in
                    Canvas { context,size in
                        let t=reduceMotion ? 3.4:timeline.date.timeIntervalSinceReferenceDate
                        draw(context,size:size,time:t)
                    }
                    .frame(height: 300)
                    .background(Color(white:0.035),in:RoundedRectangle(cornerRadius:26))
                    .clipShape(RoundedRectangle(cornerRadius:26))
                    .accessibilityHidden(true)
                }

                VStack(spacing: 9) {
                    Text(title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
                    Text(explanation).font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)

                if let contextURL {
                    Link("easter.source",destination:contextURL).font(.footnote)
                }
                Button("easter.close") { dismiss() }
                    .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth:460)
            .frame(maxWidth:.infinity)
            .padding(24)
        }
    }

    private func draw(_ g:GraphicsContext,size:CGSize,time:Double) {
        let center=CGPoint(x:size.width/2,y:size.height/2)
        let edge=min(size.width,size.height)
        guard edge>0 else{return}
        var stars=Path()
        for i in 0..<45 {
            let x=CGFloat((i*137+19)%457)/457*size.width
            let y=CGFloat((i*97+43)%337)/337*size.height
            let d:CGFloat=i%11==0 ? 1.9:1.05
            stars.addEllipse(in:CGRect(x:x,y:y,width:d,height:d))
        }
        g.fill(stars,with:.color(.white.opacity(0.34)))
        switch kind {
        case .voyager: record(g,center:center,radius:edge*0.33,time:time)
        case .transit: transit(g,center:center,radius:edge*0.30,time:time)
        case .pulsar: pulsar(g,center:center,radius:edge*0.12,time:time)
        }
    }

    private func phase(_ time:Double,over period:Double)->Double {
        let cycles=time/period
        return cycles-floor(cycles)
    }

    private func disk(_ center:CGPoint,_ radius:CGFloat)->Path {
        Path(ellipseIn:CGRect(x:center.x-radius,y:center.y-radius,width:2*radius,height:2*radius))
    }

    private func record(_ g:GraphicsContext,center:CGPoint,radius r:CGFloat,time:Double) {
        let gold=Color(red:0.95,green:0.69,blue:0.25)
        let bronze=Color(red:0.29,green:0.13,blue:0.035)
        let angle=phase(time,over:9)*2*Double.pi
        let glare=CGPoint(x:center.x+CGFloat(cos(angle))*r*0.67,y:center.y+CGFloat(sin(angle))*r*0.67)
        let surface=disk(center,r)
        g.fill(surface,with:.radialGradient(
            Gradient(colors:[Color(red:1,green:0.89,blue:0.57),gold,bronze]),
            center:glare,startRadius:r*0.04,endRadius:r*1.68))
        var grooves=Path()
        for i in 0..<29 {
            let grooveRadius=r*(0.32+CGFloat(i)*0.0218)
            grooves.addPath(disk(center,grooveRadius))
        }
        g.stroke(grooves,with:.color(bronze.opacity(0.65)),lineWidth:0.65)
        g.stroke(surface,with:.color(gold.opacity(0.95)),lineWidth:1.25)
        g.fill(disk(center,r*0.22),with:.color(bronze.opacity(0.78)))
        g.stroke(disk(center,r*0.22),with:.color(gold.opacity(0.66)),lineWidth:0.8)
        var radialSketch=Path()
        for i in 0..<7 {
            let a=angle+Double(i)*2*Double.pi/7
            let x=CGFloat(cos(a)),y=CGFloat(sin(a))
            radialSketch.move(to:CGPoint(x:center.x+x*r*0.061,y:center.y+y*r*0.061))
            radialSketch.addLine(to:CGPoint(x:center.x+x*r*0.174,y:center.y+y*r*0.174))
        }
        g.stroke(radialSketch,with:.color(gold.opacity(0.91)),lineWidth:0.9)
        g.fill(disk(center,r*0.026),with:.color(Color(white:0.035)))
    }

    private func transit(_ g:GraphicsContext,center:CGPoint,radius r:CGFloat,time:Double) {
        let globe=disk(center,r)
        let cream=Color(red:0.99,green:0.79,blue:0.57)
        let copper=Color(red:0.56,green:0.32,blue:0.25)
        g.fill(globe,with:.linearGradient(Gradient(colors:[cream,copper]),
               startPoint:CGPoint(x:center.x-r,y:center.y-r),endPoint:CGPoint(x:center.x+r,y:center.y+r)))
        var surface=g
        surface.clip(to:globe)
        for i in 0..<11 {
            let y=center.y-r+CGFloat(i)*r*0.182
            let right=center.x+r,left=center.x-r
            let h=r*CGFloat(i%3==0 ? 0.083:0.046)
            var band=Path()
            band.move(to:CGPoint(x:left,y:y))
            band.addQuadCurve(to:CGPoint(x:right,y:y+h*0.30),control:CGPoint(x:center.x,y:y+h*1.30))
            surface.stroke(band,with:.color((i%2==0 ? copper:cream).opacity(0.53)),lineWidth:h)
        }
        surface.fill(globe,with:.radialGradient(
            Gradient(stops:[.init(color:.clear,location:0.37),.init(color:.black.opacity(0.43),location:1)]),
            center:CGPoint(x:center.x-r*0.26,y:center.y-r*0.24),startRadius:0,endRadius:r*1.27))
        let q=phase(time,over:8)
        if q<0.89 {
            let x=CGFloat(2.86*(q/0.89)-1.43)
            let y:CGFloat = -0.16+x*0.20
            let moon=CGPoint(x:center.x+r*x,y:center.y+r*y)
            let moonDisk=disk(moon,r*0.067)
            // Off the Jovian limb Europa remains visible; over Jupiter it is a silhouette.
            let edgeFade=max(0,min(1,min(q,0.89-q)/0.085))
            g.fill(moonDisk,with:.color(cream.opacity(0.84*edgeFade)))
            surface.fill(moonDisk,with:.color(Color(white:0.07)))
        }
        g.stroke(globe,with:.color(cream.opacity(0.36)),lineWidth:0.85)
    }

    private func pulsar(_ g:GraphicsContext,center:CGPoint,radius r:CGFloat,time:Double) {
        let ice=Color(red:0.29,green:0.72,blue:1.0)
        let a=phase(time,over:5)*2*Double.pi
        let angle = -0.7+0.34*sin(a)
        let dx=CGFloat(cos(angle)),dy=CGFloat(sin(angle))
        let pulse=0.52+0.44*pow(0.5+0.5*cos(a),8)
        for side in [CGFloat(-1),CGFloat(1)] {
            let beamLength=r*3.8
            let end=CGPoint(x:center.x+side*dx*beamLength,y:center.y+side*dy*beamLength)
            let w=r*0.64
            var beam=Path()
            beam.move(to:center)
            beam.addLine(to:CGPoint(x:end.x-dy*w,y:end.y+dx*w))
            beam.addQuadCurve(to:CGPoint(x:end.x+dy*w,y:end.y-dx*w),control:
                CGPoint(x:end.x+side*dx*r*0.52,y:end.y+side*dy*r*0.52))
            beam.closeSubpath()
            g.fill(beam,with:.linearGradient(Gradient(colors:[ice.opacity(pulse),ice.opacity(0)]),
                    startPoint:center,endPoint:end))
            var axis=Path()
            axis.move(to:center)
            axis.addLine(to:end)
            g.stroke(axis,with:.linearGradient(Gradient(colors:[Color.white.opacity(pulse),ice.opacity(0)]),
                     startPoint:center,endPoint:end),lineWidth:1.1)
        }
        g.fill(disk(center,r*1.76),with:.radialGradient(
            Gradient(colors:[ice.opacity(0.80),ice.opacity(0)]),center:center,startRadius:r*0.62,endRadius:r*1.76))
        let star=disk(center,r)
        g.fill(star,with:.radialGradient(
            Gradient(colors:[.white,ice,Color(red:0.12,green:0.31,blue:0.65)]),
            center:CGPoint(x:center.x-r*0.22,y:center.y-r*0.31),startRadius:0,endRadius:r*1.23))
        g.stroke(star,with:.color(.white.opacity(0.71)),lineWidth:1)
    }
}
