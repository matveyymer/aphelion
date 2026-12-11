import SwiftUI
import UIKit

// Native opening animation: particles assemble into the title.
// Render the word mask once; no WebView or downloaded executable code.
struct IntroView: View {
    let onFinish:()->Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start=Date()
    private struct Point {
        let x,y,originX,originY,delay:Double
    }
    @MainActor private static let points:[Point] = {
        let width=320,height=72
        let renderer=UIGraphicsImageRenderer(size:CGSize(width:width,height:height),format:{
            let f=UIGraphicsImageRendererFormat();f.scale=1;f.opaque=true;return f
        }())
        let img=renderer.image { ctx in
            UIColor.black.setFill();ctx.fill(CGRect(x:0,y:0,width:width,height:height))
            let text="Aphelion" as NSString
            let attrs:[NSAttributedString.Key:Any]=[.font:UIFont.systemFont(ofSize:52,weight:.semibold),.foregroundColor:UIColor.white]
            let size=text.size(withAttributes:attrs)
            text.draw(at:CGPoint(x:(Double(width)-size.width)/2,y:(Double(height)-size.height)/2),withAttributes:attrs)
        }
        guard let image=img.cgImage else{return []}
        var bytes=[UInt8](repeating:0,count:width*height)
        let ok=bytes.withUnsafeMutableBytes { data -> Bool in
            guard let c=CGContext(data:data.baseAddress,width:width,height:height,bitsPerComponent:8,bytesPerRow:width,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:0) else{return false}
            c.draw(image,in:CGRect(x:0,y:0,width:width,height:height));return true
        }
        guard ok else{return []}
        var rng=SceneRandom(state:205),out:[Point]=[]
        for y in stride(from:1,to:height,by:2) {
            for x in stride(from:1,to:width,by:2) where bytes[y*width+x]>160 {
                out.append(Point(x:Double(x)/Double(width),y:Double(y)/Double(height),originX:rng.next(),originY:0.8+rng.next()*0.35,delay:rng.next()*0.38))
            }
        }
        return out
    }()
    var body:some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if reduceMotion || Self.points.isEmpty {
                Text("Aphelion").font(.system(size:45,weight:.semibold))
            } else {
                TimelineView(.animation(minimumInterval:1.0/60)) { timeline in
                    let t=max(0,timeline.date.timeIntervalSince(start))
                    Canvas { ctx,size in
                        let w=min(size.width*0.85,360),h=w*72/320
                        var path=Path()
                        for p in Self.points {
                            let u=smoothScene((t-p.delay)/1.05)
                            let x0=p.originX*size.width,y0=p.originY*size.height
                            let x1=(size.width-w)/2+p.x*w,y1=(size.height-h)/2+p.y*h
                            let x=x0+(x1-x0)*u,y=y0+(y1-y0)*u
                            path.addEllipse(in:CGRect(x:x,y:y,width:1.6,height:1.6))
                        }
                        ctx.fill(path,with:.color(.white))
                    }
                }.accessibilityLabel("Aphelion")
            }
        }
        .contentShape(Rectangle()).onTapGesture(perform:onFinish)
        .task {
            start=Date()
            try? await Task.sleep(nanoseconds:reduceMotion ? 300_000_000:1_900_000_000)
            if !Task.isCancelled {onFinish()}
        }
    }
}
