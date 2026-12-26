import ARKit
import CoreImage
import CoreML
import Combine
import UIKit
import simd

/// Reproject celestial rays through the original segmentation-frame camera pose.
@MainActor final class SkyCameraMask: ObservableObject {
    private struct Sample {
        let timestamp: TimeInterval
        let rotation: simd_quatf
        let position: SIMD3<Float>
        let size: CGSize
        let orientation: UIInterfaceOrientation
        let mask: SkyVisibility?
        let hasConfirmedSky: Bool
        let viewProjection: simd_float4x4
    }
    private var sample: Sample?
    private var targetVisibility:[String:SkyTargetVisibility]=[:]
    var inferenceUnavailable:Bool {sample != nil && sample?.mask == nil}
    private var lastStart: TimeInterval = -.infinity
    private var inFlight = false
    private var generation = 0
    private let worker = Worker()

    func reset() {
        generation += 1
        sample = nil
        targetVisibility.removeAll()
        lastStart = -.infinity
    }

    func refresh(_ frame: ARFrame, size: CGSize, orientation: UIInterfaceOrientation) -> SkyVisibility? {
        let rotation = simd_quatf(frame.camera.transform)
        let t = frame.camera.transform.columns.3
        let position = SIMD3(t.x,t.y,t.z)
        if !inFlight && frame.timestamp-lastStart >= 0.13 {
            lastStart=frame.timestamp
            inFlight=true
            let buffer=frame.capturedImage
            let display=frame.displayTransform(for:orientation,viewportSize:size)
            let timestamp=frame.timestamp
            let vp=frame.camera.projectionMatrix(for:orientation,viewportSize:size,zNear:0.01,zFar:500) * frame.camera.viewMatrix(for:orientation)
            let revision=generation
            let worker=self.worker
            Task { [weak self] in
                let mask=await worker.predict(buffer, display:display)
                guard let self else {return}
                self.inFlight=false
                guard self.generation==revision else {return}
                self.sample=Sample(timestamp:timestamp,rotation:rotation,position:position,
                                   size:size,orientation:orientation,mask:mask,hasConfirmedSky:mask?.hasSky == true,viewProjection:vp)
            }
        }
        guard let sample,frame.timestamp>=sample.timestamp,frame.timestamp-sample.timestamp<0.40,
              size==sample.size,orientation==sample.orientation,
              abs(simd_dot(rotation.vector,sample.rotation.vector))>0.999657,
              simd_distance(position,sample.position)<0.06 else {return nil}
        return sample.mask
    }

    // An asynchronous or off-screen sample is unknown, not a blocked ray.
    func allowsTarget(id:String,direction:SIMD3<Float>,now:TimeInterval,night:Bool=false)->Bool {
        var state=targetVisibility[id] ?? SkyTargetVisibility()
        var observation:Bool?=nil
        var capturedAt:TimeInterval?=nil
        if let sample,let mask=sample.mask,now>=sample.timestamp,now-sample.timestamp<=1.0 {
            let clip=sample.viewProjection*SIMD4(direction.x,direction.y,direction.z,0)
            if let point=SkyARProjection.normalized(clipX:Double(clip.x),clipY:Double(clip.y),
                                                    clipW:Double(clip.w)),
               point.x>=0,point.x<1,point.y>=0,point.y<1 {
                observation = night
                    ? mask.nightObservation(x:point.x,y:point.y,hasConfirmedSky:sample.hasConfirmedSky)
                    : mask.observation(x:point.x,y:point.y)
                capturedAt=sample.timestamp
            }
        }
        let visible=state.update(observation:observation,capturedAt:capturedAt,now:now,allowUnconfirmed:night)
        targetVisibility[id]=state
        return visible
    }

    private actor Worker {
        private let context=CIContext(options:[.cacheIntermediates:false])
        private let rgb=CGColorSpace(name:CGColorSpace.sRGB)!
        private var model:MLModel?
        private var triedLoading=false

        func predict(_ buffer:CVPixelBuffer, display:CGAffineTransform) -> SkyVisibility? {
            if !triedLoading {
                triedLoading=true
                if let url=Bundle.main.url(forResource:"SkySegmentation",withExtension:"mlmodelc") {
                    let options=MLModelConfiguration()
                    options.computeUnits = .cpuAndNeuralEngine
                    model=try? MLModel(contentsOf:url,configuration:options)
                }
            }
            guard let model else {return nil}
            let n=320,count=n*n
            let side=CGFloat(n)
            let image=CIImage(cvPixelBuffer:buffer)
            let w=image.extent.width,h=image.extent.height
            guard w>0,h>0 else{return nil}
            // ARKit works in normalized top-left coordinates; Core Image
            // uses bottom-left pixel coordinates. Apply the same crop as AR.
            let transform=CGAffineTransform(a:side*display.a/w,b:-side*display.b/w,
                                            c:-side*display.c/h,d:side*display.d/h,
                                            tx:side*(display.c+display.tx),ty:side*(1-display.d-display.ty))
            guard let raster=context.createCGImage(image.transformed(by:transform),
                                                    from:CGRect(x:0,y:0,width:n,height:n),
                                                    format:.RGBA8,colorSpace:rgb),
                  let bitmap=CGContext(data:nil,width:n,height:n,bitsPerComponent:8,bytesPerRow:n*4,
                                       space:rgb,bitmapInfo:CGBitmapInfo.byteOrder32Big.rawValue |
                                       CGImageAlphaInfo.premultipliedLast.rawValue) else {return nil}
            bitmap.draw(raster,in:CGRect(x:0,y:0,width:n,height:n))
            guard let pixels=bitmap.data?.assumingMemoryBound(to:UInt8.self) else {return nil}
            guard let input=try? MLMultiArray(shape:[1,3,320,320],dataType:.float16) else {return nil}
            let values=input.dataPointer.bindMemory(to:Float16.self,capacity:count*3)
            let mean:[Float]=[0.485,0.456,0.406], std:[Float]=[0.229,0.224,0.225]
            for c in 0..<3 {
                for y in 0..<n {
                    let row=y*n
                    for x in 0..<n {
                        values[c*count+row+x]=Float16((Float(pixels[(row+x)*4+c])/255-mean[c])/std[c])
                    }
                }
            }
            guard let provider=try? MLDictionaryFeatureProvider(dictionary:["image":MLFeatureValue(multiArray:input)]),
                  let result=try? model.prediction(from:provider),
                  let score=result.featureValue(for:"score")?.multiArrayValue,
                  score.shape.map({$0.intValue}) == [1,1,n,n] else {return nil}
            // Pool conservatively to a 160×160 byte mask. Don't boost a low-confidence frame.
            let stepY=score.strides[2].intValue,stepX=score.strides[3].intValue
            let half=n/2
            var mask=[UInt8](repeating:0,count:half*half)
            unsafeRead(score) { read in
                for y in 0..<half {
                    for x in 0..<half {
                        let i=(y*2)*stepY+(x*2)*stepX
                        let p=min(read(i),read(i+stepX),read(i+stepY),read(i+stepY+stepX))
                        if p.isFinite {mask[y*half+x]=UInt8(max(0,min(1,p))*255)}
                    }
                }
            }
            return SkyVisibility(side:half,scores:mask)
        }

        private func unsafeRead(_ array:MLMultiArray, _ body:((Int)->Float)->Void) {
            switch array.dataType {
            case .float32:
                let p=array.dataPointer.assumingMemoryBound(to:Float.self)
                body {p[$0]}
            case .float16:
                let p=array.dataPointer.assumingMemoryBound(to:Float16.self)
                body {Float(p[$0])}
            case .double:
                let p=array.dataPointer.assumingMemoryBound(to:Double.self)
                body {Float(p[$0])}
            default: body {_ in 0}
            }
        }
    }
}
