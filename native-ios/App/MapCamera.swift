import UIKit
import QuartzCore
import Combine

@MainActor final class MapCamera:ObservableObject {
    private enum Motion {
        case flight(MapCameraFlight,id:String,fallback:Vector)
        case zoom(MapPointZoom,center:Vector?)
    }

    weak var model:SolarModel?
    @Published private var viewport=MapCameraViewport()
    @Published private var orbit=MapOrbitCamera()
    private var perspective=UserDefaults.standard.bool(forKey:MapOrbitCamera.preferenceKey)
    @Published private var eventView:EventViewingBasis?
    @Published var selected="sun"
    @Published var focus="sun"
    @Published private(set) var renderGeneration:UInt64=0
    @Published private var motion:Motion?
    private var started=0.0
    private var finishTask:Task<Void,Never>?
    private var viewportSize=CGSize(width:390,height:760)

    var trackingID:String? {
        if case let .flight(_,id,_)? = motion {return id}
        return viewport.center == nil ? focus : nil
    }

    func updateViewportSize(_ value:CGSize) {
        if value.width>0,value.height>0 {viewportSize=value}
    }

    private func renderViewport(at wall: Double, positions:[String:Vector]) -> MapCameraViewport {
        guard let motion else{return viewport}
        let elapsed=max(0,wall-started)
        switch motion {
        case let .flight(path,id,fallback):
            let pose=path.pose(progress:elapsed/path.duration,target:positions[id] ?? fallback)
            return MapCameraViewport(center:pose.center,scale:pose.scale,pan:pose.pan)
        case let .zoom(path,center):
            let pose=path.pose(progress:elapsed/0.30)
            return MapCameraViewport(center:center,scale:pose.scale,pan:pose.pan)
        }
    }

    func projection(size:CGSize,positions:[String:Vector],wall:Double)->MapProjection {
        var projection=renderViewport(at:wall,positions:positions).projection(
            size:SIMD2(Double(size.width),Double(size.height)),following:positions[focus],side:false)
        projection.eventView=eventView
        if perspective { projection.cameraBasis=orbit.basis }
        return projection
    }

    func setPerspective(_ enabled:Bool) {
        guard perspective != enabled else{return}
        beginManualInteraction()
        perspective=enabled
        viewport.pan = .zero
        eventView=nil
    }

    func clearEventView() {eventView=nil}

    /// A track-only mission has no position outside its observation interval.
    /// Keep a sensible frame when changing dates or crossing the last sample.
    func checkTracking() {
        guard let model,let id=trackingID,let body=model.body(id),body.mode=="track",
              model.position(id)==nil else {return}
        if let parent=body.parent,let host=model.body(parent) {fly(to:host)}
        else {home()}
    }

    func show(_ event:AstronomicalEvent,body:Catalog.Body,positions:[String:Vector]) {
        stopMotion()
        let direction=positions["sun"].flatMap {sun in positions[body.id].map {sun-$0}}
        eventView=direction.flatMap {EventViewingBasis(towardLight:$0)}
        selected=event.targetID;focus=event.targetID
        let screenRadius=0.38*Double(min(viewportSize.width,viewportSize.height))
        let radius=max(1,body.radius ?? 1)
        viewport=MapCameraViewport(center:nil,scale:screenRadius*149597870.7/radius)
    }

    private func stopMotion() {
        finishTask?.cancel()
        finishTask=nil
        motion=nil
    }

    private func startMotion(_ motion:Motion, duration:Double) {
        started=CACurrentMediaTime()
        self.motion=motion
        finishTask=Task { [weak self] in
            do {try await Task.sleep(for:.seconds(duration))} catch {return}
            guard let self,let motion=self.motion else{return}
            switch motion {
            case let .flight(path,id,_):
                self.focus=id
                self.viewport=MapCameraViewport(center:nil,scale:path.goal)
            case let .zoom(path,center):
                let pose=path.pose(progress:1)
                self.viewport=MapCameraViewport(center:center,scale:pose.scale,pan:pose.pan)
            }
            self.motion=nil
            self.finishTask=nil
        }
    }

    private func animate(to id:String,scale requested:Double) {
        clearEventView()
        let now=CACurrentMediaTime()
        let sample=model?.sample(at:now).positions ?? [:]
        let positions=model?.mapPositions(sample,including:[id,selected,focus]) ?? sample
        let visible=renderViewport(at:now,positions:positions)
        stopMotion()
        let size=SIMD2(Double(viewportSize.width),Double(viewportSize.height))
        let goal=MapCameraViewport.boundedScale(requested)
        selected=id
        // Leaving a deep diffuse-volume view should be a clean new framing.
        // Never carry an enormous zoom/pan or a several-second retreat across
        // astronomical scales into the destination's surface renderer.
        // Focus is only updated when a flight commits. An interrupted flight
        // or a pinch in a cloud may still show the previous focus ID. Inspect
        // the actual projection before retargeting, not that bookkeeping ID.
        var currentProjection=visible.projection(size:size,following:positions[focus],side:false)
        if perspective {currentProjection.cameraBasis=orbit.basis}
        let leaveCloud=MapCloudRecovery.shouldResetForDestination(id,projection:currentProjection,positions:positions)
        guard let target=positions[id],!UIAccessibility.isReduceMotionEnabled,!leaveCloud else {
            focus=id;viewport=MapCameraViewport(center:nil,scale:goal)
            if leaveCloud {renderGeneration &+= 1}
            return
        }
        let from=visible.origin(following:positions[focus])
        if norm(from-target)<1e-12 && abs(log(goal/visible.scale))<1e-6 && visible.pan == .zero {
            focus=id
            viewport=MapCameraViewport(center:nil,scale:goal)
            return
        }
        let start=MapCameraFlight.Pose(center:from,scale:visible.scale,pan:visible.pan)
        viewport=MapCameraViewport(center:from,scale:visible.scale,pan:visible.pan)
        let path=MapCameraFlight(start:start,target:target,goal:goal,viewport:size,cameraBasis:perspective ? orbit.basis:nil)
        startMotion(.flight(path,id:id,fallback:target),duration:path.duration)
    }

    func beginManualInteraction() {
        guard motion != nil else{return}
        let wall=CACurrentMediaTime()
        let sample=model?.sample(at:wall).positions ?? [:]
        viewport=renderViewport(at:wall,positions:model?.mapPositions(sample,including:[selected,focus]) ?? sample)
        stopMotion()
        // Interrupt a flight in place. If we're already following an object
        // (including during a zoom), gestures only change the screen offset.
    }

    func move(_ delta:CGSize) {
        guard delta != .zero else {return}
        beginManualInteraction()
        if perspective {
            clearEventView()
            orbit.rotate(horizontal:Double(delta.width),vertical:Double(delta.height))
        } else {
            viewport.translate(SIMD2(Double(delta.width),Double(delta.height)))
        }
    }

    func zoom(by factor:CGFloat,from old:CGPoint,to new:CGPoint,size:CGSize) {
        guard factor.isFinite,factor>0 else{return}
        beginManualInteraction()
        let dimensions=SIMD2(Double(size.width),Double(size.height))
        let factor=Double(factor)
        let maximum=nebulaZoomMaximum(size:dimensions)
        viewport.zoom(by:factor,from:SIMD2(Double(old.x),Double(old.y)),
                      to:SIMD2(Double(new.x),Double(new.y)),size:dimensions,maximum:maximum)
    }

    func doubleTapZoom(at point:CGPoint,size:CGSize) {
        if UIAccessibility.isReduceMotionEnabled { zoom(by:2,from:point,to:point,size:size);return }
        beginManualInteraction()
        let scale=viewport.scale
        let dimensions=SIMD2(Double(size.width),Double(size.height))
        let target=min(nebulaZoomMaximum(size:dimensions),scale*2)
        guard target>scale else {return}
        let anchor=SIMD2(Double(point.x-size.width/2),Double(point.y-size.height/2))
        let path=MapPointZoom(scale:scale,targetScale:target,pan:viewport.pan,anchor:anchor)
        startMotion(.zoom(path,center:viewport.center),duration:0.30)
    }

    private func nebulaZoomMaximum(size:SIMD2<Double>)->Double {
        // Only the currently followed cloud has this finite visual detail
        // limit. Planets, moons and normal free-map navigation are unchanged.
        guard let record=NebulaCatalog.records[focus],
              viewport.center == nil || selected == focus else{return MapCameraViewport.maximumScale}
        return NebulaMapProjection.maximumZoom(radius:record.radiusAU,size:size)
    }

    func home() {animate(to:"sun",scale:5)}
    func fly(to b:Catalog.Body) {
        let small=["craft","scope","meteor"].contains(b.category)
        let target:Double
        if let nebula=NebulaCatalog.records[b.id] {
            target=100/nebula.radiusAU
        } else if b.mode=="nearby" {
            target=MapBodyPresentation.approachScale(radiusKm:CatalogStarNavigation.illustrativeRadiusKm)
        } else if !small,let r=MapBodyPresentation.displayRadiusKm(for:b) {
            target=MapBodyPresentation.approachScale(radiusKm:r)
        } else if let parent=b.parent,let positions=model?.positions,
                  let p=positions[b.id],let host=positions[parent],norm(p-host)>1e-12 {
            // Spacecraft and telescopes: frame the craft together with the body it belongs to.
            target=80/norm(p-host)
        } else if let a=b.axis,a>0 {target=100/a}
        else if let a=b.a,a>0 {target=90/a}
        else {target=5}
        animate(to:b.id,scale:target)
    }
    func system(of b:Catalog.Body,objects:[Catalog.Body]) {
        let host=b.parent ?? b.id
        let outer=objects.filter{$0.parent==host}.compactMap{$0.axis ?? $0.a}.max() ?? 0
        animate(to:host,scale:outer>0 ? 130/outer:5)
    }
}
