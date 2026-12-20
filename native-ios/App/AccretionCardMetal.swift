import MetalKit

struct AccretionCardFrame {
    let seconds:Double
}

final class AccretionCardRenderer {
    /// Matches AphAccretionUniforms in AccretionCard.metal, all float4.
    private struct Uniforms {
        var viewport,right,up,view,aim,primary,donor,disk:SIMD4<Float>
    }
    private let volume,particles:MTLRenderPipelineState
    private let points:MTLBuffer

    init?(device:MTLDevice,pixelFormat:MTLPixelFormat) {
        guard let library=device.makeDefaultLibrary() else{return nil}
        func make(_ vertex:String,_ fragment:String,_ additive:Bool)->MTLRenderPipelineState? {
            guard let vs=library.makeFunction(name:vertex),let fs=library.makeFunction(name:fragment) else{return nil}
            let d=MTLRenderPipelineDescriptor()
            d.vertexFunction=vs;d.fragmentFunction=fs
            let color=d.colorAttachments[0]!
            color.pixelFormat=pixelFormat;color.isBlendingEnabled=true
            color.sourceRGBBlendFactor = .one
            color.destinationRGBBlendFactor = additive ? .one:.oneMinusSourceAlpha
            color.sourceAlphaBlendFactor = .zero;color.destinationAlphaBlendFactor = .one
            return try? device.makeRenderPipelineState(descriptor:d)
        }
        let positions=V3101AccretionFlow.stream.map {SIMD4(Float($0.x),Float($0.y),Float($0.z),0)}
        guard let volume=make("aphAccretionDiskVertex","aphAccretionDisk",false),
              let particles=make("aphAccretionParticle","aphAccretionParticleLight",true),
              let buffer=positions.withUnsafeBufferPointer({ ptr -> MTLBuffer? in
                  guard let bytes=ptr.baseAddress else{return nil}
                  return device.makeBuffer(bytes:bytes,length:MemoryLayout<SIMD4<Float>>.stride*ptr.count,
                                           options:.storageModeShared)
              }) else{return nil}
        self.volume=volume;self.particles=particles;self.points=buffer
    }

    func draw(_ e:MTLRenderCommandEncoder,frame:AccretionCardFrame,
              projection p:MapProjection,width:Int,height:Int) {
        guard let basis=p.eventView,p.size.x>0,p.size.y>0 else{return}
        func pack(_ v:Vector,_ last:Double=0)->SIMD4<Float> {
            .init(Float(v.x),Float(v.y),Float(v.z),Float(last))
        }
        let sx=Double(width)/p.size.x,sy=Double(height)/p.size.y
        let scale=p.scale*min(sx,sy)
        let clock=frame.seconds.truncatingRemainder(dividingBy:512)
        var u=Uniforms(viewport:.init(Float(width),Float(height),Float(scale),Float(clock)),
                       right:pack(basis.right),up:pack(basis.up),view:pack(basis.towardViewer),
                       aim:pack(p.origin),primary:pack(V3101AccretionFlow.primary,V3101AccretionFlow.primaryRadius),
                       donor:pack(V3101AccretionFlow.donor,V3101AccretionFlow.donorRadius),
                       disk:.init(Float(V3101AccretionFlow.primaryRadius*1.08),Float(V3101AccretionFlow.diskRadius),
                                  0.075,Float(V3101AccretionFlow.impactAzimuth)))
        let center=p.point(V3101AccretionFlow.primary)
        let extent=(V3101AccretionFlow.diskRadius+0.11)*scale
        let minX=max(0,Int(floor(center.x*sx-extent))),minY=max(0,Int(floor(center.y*sy-extent)))
        let maxX=min(width,Int(ceil(center.x*sx+extent))),maxY=min(height,Int(ceil(center.y*sy+extent)))
        if maxX>minX,maxY>minY {
            e.setScissorRect(.init(x:minX,y:minY,width:maxX-minX,height:maxY-minY))
            e.setRenderPipelineState(volume)
            e.setFragmentBytes(&u,length:MemoryLayout<Uniforms>.stride,index:0)
            e.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
        }
        e.setScissorRect(.init(x:0,y:0,width:width,height:height))
        e.setRenderPipelineState(particles)
        e.setVertexBytes(&u,length:MemoryLayout<Uniforms>.stride,index:0)
        e.setVertexBuffer(points,offset:0,index:1)
        e.setFragmentBytes(&u,length:MemoryLayout<Uniforms>.stride,index:0)
        e.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:6,instanceCount:440)
    }
}
