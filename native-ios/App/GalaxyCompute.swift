import Foundation
import Metal

// Persistent GPU particle buffers. No per-frame CPU readback of star positions.
// The command queue orders compute before drawing; every star is independent.
final class GalaxyCompute {
    private struct Step {
        var h:Float
        var count,steps,unused:UInt32
    }
    private let pipeline:MTLComputePipelineState
    let particles:MTLBuffer
    private let velocities:MTLBuffer
    private(set) var scene:GalaxyScene
    let count:Int

    init?(device:MTLDevice,library:MTLLibrary) {
        guard let fn=library.makeFunction(name:"aphGalaxyStep"),
              let p=try? device.makeComputePipelineState(function:fn) else{return nil}
        pipeline=p
        let s=GalaxyScene(perGalaxy:23_904) // reserve 192 draw slots for the CPU-integrated tidal knots
        scene=s
        count=s.stars.count
        let x=s.stars.map{SceneParticle($0.p,$0.color.x,$0.color.y,$0.color.z,$0.alpha,$0.size)}
        let v=s.stars.map{SIMD4(Float($0.v.x),Float($0.v.y),Float($0.v.z),0)}
        guard let a=x.withUnsafeBytes({ bytes -> MTLBuffer? in
            guard let ptr=bytes.baseAddress else{return nil}
            return device.makeBuffer(bytes:ptr,length:bytes.count,options:.storageModeShared)
        }),let b=v.withUnsafeBytes({bytes -> MTLBuffer? in
            guard let ptr=bytes.baseAddress else{return nil}
            return device.makeBuffer(bytes:ptr,length:bytes.count,options:.storageModeShared)
        }) else{return nil}
        particles=a;velocities=b
    }
    func advance(_ interval:Double,command:MTLCommandBuffer) {
        guard interval>0,interval.isFinite else{return}
        let dt=min(4,interval)
        let n=max(1,min(24,Int(ceil(dt/0.06)))),h=dt/Double(n) // bounded GPU work per frame
        var remaining=n
        while remaining>0 {
            let k=min(12,remaining)
            guard let e=command.makeComputeCommandEncoder() else{return}
            var stages:[SIMD4<Float>]=[]
            stages.reserveCapacity(k*6)
            for _ in 0..<k {
                for pair in scene.coreStep(h) {
                    for c in pair {stages.append(SIMD4(Float(c.p.x),Float(c.p.y),Float(c.p.z),Float(c.mass)))}
                }
            }
            var u=Step(h:Float(h),count:UInt32(count),steps:UInt32(k),unused:0)
            e.setComputePipelineState(pipeline)
            e.setBuffer(particles,offset:0,index:0)
            e.setBuffer(velocities,offset:0,index:1)
            stages.withUnsafeBytes { bytes in
                if let ptr=bytes.baseAddress {e.setBytes(ptr,length:bytes.count,index:2)}
            }
            e.setBytes(&u,length:MemoryLayout<Step>.stride,index:3)
            let width=max(1,min(pipeline.threadExecutionWidth*4,pipeline.maxTotalThreadsPerThreadgroup))
            e.dispatchThreads(MTLSize(width:count,height:1,depth:1),threadsPerThreadgroup:MTLSize(width:width,height:1,depth:1))
            e.endEncoding()
            remaining-=k
        }
    }
    func coreParticles()->[SceneParticle] {
        scene.tidalParticles()+scene.coreParticles()
    }
}
