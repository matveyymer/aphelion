import SwiftUI
import UIKit

struct HUDIcon:View {
    let symbol:String
    var body:some View {
        Image(systemName:symbol)
            .font(.system(size:21,weight:.semibold))
            .foregroundStyle(.white)
            .frame(width:46,height:46)
            .background(.ultraThinMaterial,in:Circle())
            .overlay(Circle().strokeBorder(.white.opacity(0.12)))
            .contentShape(Circle())
    }
}

// A dedicated touch surface, independent of Metal and body labels.
// One-finger pan, two-finger pinch with moving centroid, tap and double tap.
struct MapGestureSurface:UIViewRepresentable {
    let pan:(CGSize)->Void
    let pinch:(CGPoint,CGPoint,CGFloat,CGSize)->Void
    let tap:(CGPoint)->Void
    let doubleTap:(CGPoint,CGSize)->Void
    func makeCoordinator()->Coordinator{Coordinator(self)}
    func makeUIView(context:Context)->UIView {
        let v=UIView();v.backgroundColor = .clear;v.isMultipleTouchEnabled=true
        let c=context.coordinator
        let p=UIPanGestureRecognizer(target:c,action:#selector(Coordinator.drag(_:)))
        p.minimumNumberOfTouches=1;p.maximumNumberOfTouches=1;p.delegate=c
        let z=UIPinchGestureRecognizer(target:c,action:#selector(Coordinator.magnify(_:)));z.delegate=c
        let t=UITapGestureRecognizer(target:c,action:#selector(Coordinator.single(_:)))
        let d=UITapGestureRecognizer(target:c,action:#selector(Coordinator.double(_:)));d.numberOfTapsRequired=2
        t.require(toFail:d)
        [p,z,t,d].forEach{v.addGestureRecognizer($0)}
        return v
    }
    func updateUIView(_ v:UIView,context:Context){context.coordinator.input=self}
    final class Coordinator:NSObject,UIGestureRecognizerDelegate {
        var input:MapGestureSurface
        private var lastCentroid:CGPoint?
        private var pinching=false
        init(_ input:MapGestureSurface){self.input=input}
        @objc func drag(_ g:UIPanGestureRecognizer){
            guard let v=g.view else{return}
            if g.state == .changed {
                let t=g.translation(in:v);g.setTranslation(.zero,in:v)
                if !pinching {input.pan(CGSize(width:t.x,height:t.y))}
            } else {g.setTranslation(.zero,in:v)}
        }
        @objc func magnify(_ g:UIPinchGestureRecognizer){
            guard let v=g.view else{return}
            switch g.state {
            case .began:pinching=true;lastCentroid=g.location(in:v);g.scale=1
            case .changed:
                guard g.numberOfTouches>=2 else{return}
                let p=g.location(in:v),old=lastCentroid ?? p
                input.pinch(old,p,g.scale,v.bounds.size)
                lastCentroid=p;g.scale=1
            default:pinching=false;lastCentroid=nil;g.scale=1
            }
        }
        @objc func single(_ g:UITapGestureRecognizer){if let v=g.view{input.tap(g.location(in:v))}}
        @objc func double(_ g:UITapGestureRecognizer){if let v=g.view{input.doubleTap(g.location(in:v),v.bounds.size)}}
        func gestureRecognizer(_ gestureRecognizer:UIGestureRecognizer,shouldRecognizeSimultaneouslyWith otherGestureRecognizer:UIGestureRecognizer)->Bool {
            gestureRecognizer is UIPinchGestureRecognizer || otherGestureRecognizer is UIPinchGestureRecognizer
        }
    }
}
