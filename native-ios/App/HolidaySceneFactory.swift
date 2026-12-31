import SwiftUI
import SceneKit
import UIKit
import simd

/// A self-contained room scene. No astronomical model or map render targets
/// are used; SceneKit draws the procedural geometry through its Metal renderer.
enum HolidaySceneFactory {
    private static func rgb(_ value:UInt32)->UIColor {
        UIColor(red:CGFloat((value>>16)&255)/255,green:CGFloat((value>>8)&255)/255,blue:CGFloat(value&255)/255,alpha:1)
    }
    static func firColor(_ fir:HolidayFir)->UIColor {
        switch fir {
        case .spruce:return rgb(0x216346)
        case .silver:return rgb(0x679caa)
        case .snowy:return rgb(0xb6d3cd)
        case .slim:return rgb(0x1a7553)
        case .alpine:return rgb(0x426e45)
        case .golden:return rgb(0xbd9754)
        case .midnight:return rgb(0x254e77)
        case .pink:return rgb(0xcb81af)
        }
    }
    static func roomColor(_ room:HolidayRoom)->UIColor {
        switch room {
        case .fireplace:return rgb(0x8d4c35)
        case .classic:return rgb(0x8e925f)
        case .modern:return rgb(0x608298)
        case .scandinavian:return rgb(0xd4c6ad)
        case .loft:return rgb(0x975b4e)
        case .library:return rgb(0x5e4438)
        case .pastel:return rgb(0xc790a8)
        case .observatory:return rgb(0x334669)
        }
    }
    static func ornamentColor(_ ornament:HolidayOrnament)->UIColor {
        switch ornament {
        case .red,.mars:return rgb(0xdb5540)
        case .gold,.star,.bell,.sun,.goldenOrbit:return rgb(0xffd377)
        case .silver,.snowflake,.moon,.mercury,.silverRocket:return rgb(0xdce4eb)
        case .blue,.earth,.neptune,.galaxy:return rgb(0x569de9)
        case .pink,.heart,.magicStar:return rgb(0xf59fce)
        case .violet,.constellation:return rgb(0xa38bf9)
        case .emerald,.uranus:return rgb(0x56c3ad)
        case .candy:return rgb(0xf7eee1)
        case .bow:return rgb(0xd54c5f)
        case .venus,.saturn,.jupiter:return rgb(0xd8b68d)
        case .comet,.crystal:return rgb(0x94edff)
        case .meteor:return rgb(0xe98c48)
        default: return rgb([0xbf234a,0x79d2fb,0xf4ae41][(Int(ornament.rawValue.dropFirst(5)) ?? 0)%3])
        }
    }
    static func giftColor(_ style:HolidayGiftStyle)->UIColor {
        switch style {
        case .scarlet:return rgb(0xad303e)
        case .snow:return rgb(0xe1ecf2)
        case .gold:return rgb(0xc79a45)
        case .mint:return rgb(0x47977b)
        case .violet:return rgb(0x7b58b6)
        case .cosmic:return rgb(0x2d508c)
        case .wood:return rgb(0xb28560)
        case .pink:return rgb(0xdc91b0)
        }
    }
    static func lightColor(_ lights:HolidayLights,index:Int)->UIColor {
        switch lights {
        case .none:return rgb(0x7a7a7a)
        case .warm:return rgb(0xffd282)
        case .ice:return rgb(0xa9e9ff)
        case .pink:return rgb(0xff9ada)
        case .emerald:return rgb(0x9cffc2)
        case .multicolor:return [rgb(0xff6f77),rgb(0x7be3ff),rgb(0xffce6b),rgb(0x74edaf),rgb(0xc4a0ff)][index%5]
        }
    }
    private static func material(_ color:UIColor,metal:Double=0,rough:Double=0.7,glow:Double=0)->SCNMaterial {
        let m=SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents=color
        m.metalness.contents=metal
        m.roughness.contents=rough
        if glow>0 {
            m.emission.contents=color
            m.emission.intensity=CGFloat(glow)
        }
        return m
    }
    private static func node(_ geometry:SCNGeometry,_ mat:SCNMaterial,_ x:Double,_ y:Double,_ z:Double,_ parent:SCNNode)->SCNNode {
        geometry.firstMaterial=mat
        let n=SCNNode(geometry:geometry)
        n.position=SCNVector3(Float(x),Float(y),Float(z))
        parent.addChildNode(n)
        return n
    }
    @discardableResult private static func box(_ parent:SCNNode,_ w:Double,_ h:Double,_ d:Double,_ x:Double,_ y:Double,_ z:Double,_ mat:SCNMaterial,round:Double=0.015)->SCNNode {
        node(SCNBox(width:CGFloat(w),height:CGFloat(h),length:CGFloat(d),chamferRadius:CGFloat(round)),mat,x,y,z,parent)
    }
    @discardableResult private static func sphere(_ parent:SCNNode,_ radius:Double,_ x:Double,_ y:Double,_ z:Double,_ mat:SCNMaterial)->SCNNode {
        let s=SCNSphere(radius:CGFloat(radius)); s.segmentCount=radius < 0.03 ? 8 : 20
        return node(s,mat,x,y,z,parent)
    }
    @discardableResult private static func cylinder(_ parent:SCNNode,_ radius:Double,_ height:Double,_ x:Double,_ y:Double,_ z:Double,_ mat:SCNMaterial)->SCNNode {
        let g=SCNCylinder(radius:CGFloat(radius),height:CGFloat(height));g.radialSegmentCount=18
        return node(g,mat,x,y,z,parent)
    }
    @discardableResult private static func taper(_ parent:SCNNode,_ bottom:Double,_ top:Double,_ a:SIMD3<Float>,_ b:SIMD3<Float>,_ mat:SCNMaterial)->SCNNode {
        let direction=b-a, length=simd_length(direction), center=(a+b)*0.5
        let g=SCNCone(topRadius:CGFloat(top),bottomRadius:CGFloat(bottom),height:CGFloat(max(0.001,length)))
        g.radialSegmentCount=8
        let n=node(g,mat,Double(center.x),Double(center.y),Double(center.z),parent)
        n.simdOrientation=simd_quatf(from:SIMD3<Float>(0,1,0),to:simd_normalize(direction))
        return n
    }
    @discardableResult private static func ring(_ parent:SCNNode,_ radius:Double,_ pipe:Double,_ x:Double,_ y:Double,_ z:Double,_ mat:SCNMaterial)->SCNNode {
        let g=SCNTorus(ringRadius:CGFloat(radius),pipeRadius:CGFloat(pipe));g.ringSegmentCount=40;g.pipeSegmentCount=8
        return node(g,mat,x,y,z,parent)
    }
    private static func star(_ parent:SCNNode,_ radius:Double,_ x:Double,_ y:Double,_ z:Double,_ mat:SCNMaterial,points:Int=5,inner:Double=0.42)->SCNNode {
        let path=UIBezierPath()
        for i in 0..<(points*2) {
            let a=Double(i)*Double.pi/Double(points)+Double.pi/2
            let r=radius*(i%2 == 0 ? 1 : inner)
            let p=CGPoint(x:CGFloat(cos(a)*r),y:CGFloat(sin(a)*r))
            if i==0 { path.move(to:p) } else { path.addLine(to:p) }
        }
        path.close()
        let g=SCNShape(path:path,extrusionDepth:CGFloat(radius*0.22));g.chamferRadius=CGFloat(radius*0.045)
        return node(g,mat,x,y,z,parent)
    }

    static func make(_ state:HolidayTreeState,animate:Bool)->SCNScene {
        let scene=SCNScene()
        scene.background.contents=UIColor.clear
        let root=scene.rootNode
        let fir=SCNNode();fir.name="holiday.fir";root.addChildNode(fir)
        let camera=SCNNode();camera.name="holiday.camera"
        camera.camera=SCNCamera()
        camera.camera?.fieldOfView=39
        camera.camera?.zNear=0.05;camera.camera?.zFar=45
        camera.position=SCNVector3(0,2.04,6.8)
        camera.look(at:SCNVector3(0,1.62,-0.25));root.addChildNode(camera)
        let ambient=SCNNode()
        ambient.light=SCNLight();ambient.light?.type = .ambient
        ambient.light?.color=rgb(0xffe5cf);ambient.light?.intensity=490
        root.addChildNode(ambient)
        let key=SCNNode()
        key.light=SCNLight();key.light?.type = .spot
        key.light?.color=state.room == .observatory ? rgb(0xaad8ff) : rgb(0xffe0b8)
        key.light?.intensity=1200
        key.light?.spotInnerAngle=52;key.light?.spotOuterAngle=83
        key.light?.castsShadow=true;key.light?.shadowMapSize=CGSize(width:1024,height:1024)
        key.light?.shadowRadius=3;key.light?.shadowSampleCount=8
        key.position=SCNVector3(-2.5,5.2,3.4);key.look(at:SCNVector3(0,0.8,0));root.addChildNode(key)
        let fill=SCNNode()
        fill.light=SCNLight();fill.light?.type = .omni
        fill.light?.color=rgb(0xb1ccff);fill.light?.intensity=330
        fill.position=SCNVector3(2.4,2.9,1.8);root.addChildNode(fill)
        ambient.name="ambient"; key.name="key"; fill.name="fill"
        key.light?.castsShadow=false
        update(scene,state,previous:nil,animate:animate)
        return scene
    }

    static func update(_ scene:SCNScene,_ state:HolidayTreeState,previous:HolidayTreeState?,animate:Bool) {
        let root=scene.rootNode
        guard let fir=root.childNode(withName:"holiday.fir",recursively:false) else { return }
        func replace(_ name:String,under parent:SCNNode)->SCNNode {
            parent.childNode(withName:name,recursively:false)?.removeFromParentNode()
            let n=SCNNode(); n.name=name; parent.addChildNode(n);return n
        }
        if previous?.room != state.room {
            let cool=[HolidayRoom.scandinavian,.modern,.observatory].contains(state.room)
            let dim=[HolidayRoom.library,.loft,.fireplace].contains(state.room)
            let light=root.childNode(withName:"key",recursively:false)?.light
            light?.color=rgb(cool ? 0xd7eaff : 0xffdaa9)
            light?.intensity=dim ? 810 : 1190
            root.childNode(withName:"ambient",recursively:false)?.light?.intensity=dim ? 350 : 520
            scene.lightingEnvironment.contents=HolidayAssets.image(state.room.rawValue,"jpg")
            scene.lightingEnvironment.intensity=dim ? 0.38 : 0.57
            let decor=replace("holiday.simready-decor",under:root)
            if state.room == .fireplace || state.room == .classic,
               let candle=HolidayAssets.decorativeModel("simready-candle") {
                candle.position=SCNVector3(-1.05,0.005,0.79)
                candle.scale=SCNVector3(2.4,2.4,2.4)
                decor.addChildNode(candle)
                let small=candle.clone()
                small.position=SCNVector3(-1.18,0.005,0.57)
                small.scale=SCNVector3(1.6,1.6,1.6)
                decor.addChildNode(small)
            }
        }
        let changed=previous?.fir != state.fir
        if changed {
            let foliage=replace("needles",under:fir)
            let base=firColor(state.fir)
            let palette=[rgb(0x593420),base.blended(with:.black,fraction:0.28),base,base.blended(with:.white,fraction:0.16),rgb(0xe6f2fc)]
            let low=HolidayAssets.mesh(state.fir.rawValue+"1",palette:palette)
            if ProcessInfo.processInfo.isLowPowerModeEnabled { foliage.geometry=low }
            else {
                foliage.geometry=HolidayAssets.mesh(state.fir.rawValue+"0",palette:palette)
                if let low { foliage.geometry?.levelsOfDetail=[SCNLevelOfDetail(geometry:low,screenSpaceRadius:280)] }
            }
            if foliage.geometry == nil { buildFir(state.fir,root:foliage) }
        }
        if changed || previous?.ornaments != state.ornaments {
            let ornaments=replace("holiday.ornaments",under:fir)
        for (index,ornament) in state.ornaments.enumerated() {
            let placement=HolidayTreeState.placement(index)
            let h=placement.height, theta=placement.angle
            let radius=state.fir.width*(1-h)*0.80+0.084
            let holder=SCNNode()
            holder.position=SCNVector3(Float(sin(theta)*radius),Float(h*state.fir.height+0.15),Float(cos(theta)*radius))
            holder.eulerAngles.y=Float(theta)
            ornaments.addChildNode(holder)
            drawOrnament(ornament,on:holder)
        }
        }
        if changed || previous?.lights != state.lights {
            buildLights(state.lights,fir:state.fir,root:replace("cord",under:fir),animate:animate)
        }
        if changed || previous?.topper != state.topper {
            drawTopper(state.topper,height:state.fir.height+0.13,on:replace("top",under:fir))
        }
        if previous?.gifts != state.gifts || previous?.displayed != state.displayed {
            let floor=replace("presents",under:root)
            let shadow=SCNPlane(width:2.5,height:1.8)
            let shade=SCNMaterial()
            shade.lightingModel = .constant
            shade.diffuse.contents=UIGraphicsImageRenderer(size:CGSize(width:128,height:128)).image { renderer in
                let cg=renderer.cgContext
                let colors=[UIColor.black.withAlphaComponent(0.46).cgColor,UIColor.clear.cgColor] as CFArray
                if let gradient=CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:colors,locations:nil) {
                    cg.drawRadialGradient(gradient,startCenter:CGPoint(x:64,y:64),startRadius:0,endCenter:CGPoint(x:64,y:64),endRadius:64,options:[])
                }
            }
            shade.writesToDepthBuffer=false
            shadow.firstMaterial=shade
            let contact=SCNNode(geometry:shadow);contact.eulerAngles.x = -.pi/2
            contact.position=SCNVector3(0,0,0.12)
            floor.addChildNode(contact)
            for (i,gift) in state.gifts.enumerated() { drawGift(gift,index:i,on:floor) }
            for (i,id) in state.displayed.enumerated() {
                let model=collectible(id)
                model.position=SCNVector3(Float(i-1)*0.32,0,0.91)
                model.scale=SCNVector3(0.27,0.27,0.27)
                model.name="prize."+String(id)
                floor.addChildNode(model)
            }
        }
    }

    static func collectible(_ id:Int,wrap:Bool=false)->SCNNode {
        if !wrap,let imported=HolidayTreeState.importedPrize(id),
           let model=HolidayAssets.decorativeModel(imported.rawValue,extent:1) {
            return model
        }
        let hue=(Double(id)*0.618+0.96).truncatingRemainder(dividingBy:1)
        let palette=[UIColor(hue:CGFloat(hue),saturation:0.76,brightness:0.83,alpha:1),rgb(0x1f2538),rgb(0xffb852),rgb(0x59ebff),rgb(0xeff5ff)]
        let legacy=id % HolidayTreeState.legacyPrizeCount
        return SCNNode(geometry:HolidayAssets.mesh((wrap ? "wrap":"prize")+String(legacy),palette:palette))
    }

    static func previewPrize(_ id:Int)->UIImage? {
        snapshot(collectible(id))
    }

    static func previewWrap(_ id:Int)->UIImage? {
        let holder=SCNNode()
        let styles=HolidayGiftStyle.allCases
        drawGift(HolidayGift(style:styles[id%styles.count],wrapID:id),index:0,on:holder)
        return snapshot(holder)
    }

    private static func snapshot(_ holder:SCNNode)->UIImage? {
        let scene=SCNScene()
        scene.rootNode.addChildNode(holder)
        let (center,r)=holder.boundingSphere
        guard r.isFinite,r>0.001 else { return nil }
        let cam=SCNNode();cam.camera=SCNCamera();cam.camera?.usesOrthographicProjection=true
        cam.camera?.orthographicScale=Double(r)*2.25
        cam.position=SCNVector3(center.x+r*0.8,center.y+r*0.6,center.z+r*3+0.2)
        cam.look(at:center)
        scene.rootNode.addChildNode(cam)
        let renderer=SCNRenderer(device:nil,options:nil)
        renderer.scene=scene;renderer.pointOfView=cam;renderer.autoenablesDefaultLighting=true
        return renderer.snapshot(atTime:0,with:CGSize(width:144,height:144),antialiasingMode:.multisampling2X)
    }

    static func preview(_ key:String)->UIImage? {
        let holder=SCNNode()
        if let item=HolidayOrnament.allCases.first(where:{$0.key==key}) { drawOrnament(item,on:holder) }
        else if let t=HolidayTopper.allCases.first(where:{$0.key==key}),t != .none {drawTopper(t,height:0,on:holder)}
        else if let l=HolidayLights.allCases.first(where:{$0.key==key}),l != .none {
            for j in 0..<5 { sphere(holder,0.023,Double(j-2)*0.055,Double(j%2)*0.035,0,material(lightColor(l,index:j),glow:0.7)) }
        } else if let g=HolidayGiftStyle.allCases.first(where:{$0.key==key}) {drawGift(HolidayGift(style:g),index:0,on:holder)}
        else { return nil }
        return snapshot(holder)
    }

    private static func buildFir(_ style:HolidayFir,root:SCNNode) {
        let h=style.height,w=style.width,base=firColor(style)
        let trunk=material(rgb(0x5e3c26))
        cylinder(root,0.085,h*0.92,0,h*0.46+0.05,0,trunk)
        cylinder(root,0.29,0.18,0,0.10,0,material(rgb(0x4c3429)))
        cylinder(root,0.34,0.045,0,0.02,0,material(rgb(0xcbb08a)))
        let foliage=SCNNode()
        let materials=(0..<5).map { i in
            let tone=CGFloat(i)*0.043
            return material(base.blended(with: i%2==0 ? UIColor.black : UIColor.white,fraction:tone),rough:0.94)
        }
        let snowMaterial=material(rgb(0xe6f1f5))
        let count=style == .slim ? 12 : 13
        for level in 0..<count {
            let t=Double(level)/Double(count)
            let y=0.35+t*(h-0.38)
            let radius=w*pow(1-t,0.94)
            let n=max(5,14-level/2)
            for j in 0..<n {
                let a=Double(j)*2*Double.pi/Double(n)+Double(level)*0.42
                let jitter=0.92+0.08*sin(Double(level*23+j*11))
                let r=radius*jitter
                let x=Float(cos(a)*r),z=Float(sin(a)*r)
                let start=SIMD3<Float>(0,Float(y+0.25),0)
                let end=SIMD3<Float>(x,Float(y-0.08),z)
                let main=materials[(level+j)%5]
                taper(foliage,0.16*radius+0.028,0.006,start,end,main)
                for side in [-1.0,1.0] {
                    for k in 1...3 {
                        let f=Float(k)*0.23
                        let b=start+(end-start)*f
                        let branchAngle=a+side*(0.64+Double(k)*0.1)
                        let len=radius*(0.31-Double(k)*0.049)
                        let tip=b+SIMD3<Float>(Float(cos(branchAngle)*len),Float(-0.06-Double(k)*0.015),Float(sin(branchAngle)*len))
                        taper(foliage,0.052*radius+0.012,0.001,b,tip,materials[(j+k+level)%5])
                        if style == .snowy && (j+k+level)%3 == 0 {
                            let snowStart=b+SIMD3<Float>(0,0.025,0)
                            let snowTip=tip+SIMD3<Float>(0,0.016,0)
                            taper(foliage,0.029*radius+0.008,0.001,snowStart,snowTip,snowMaterial)
                        }
                    }
                }
            }
        }
        // Inner cones fill the fine branches without triangular silhouette gaps.
        for level in 0..<8 {
            let t=Double(level)/8
            let r=w*(1-t)*0.45
            let y=0.42+t*(h-0.43)
            taper(foliage,r,0.008,SIMD3<Float>(0,Float(y-0.12),0),SIMD3<Float>(0,Float(y+0.52),0),materials[level%5])
        }
        root.addChildNode(foliage.flattenedClone())
    }

    private static func drawOrnament(_ item:HolidayOrnament,on root:SCNNode) {
        let r=0.083
        let color=ornamentColor(item)
        let shiny=material(color,metal:item.cosmic ? 0.16 : 0.62,rough:0.26)
        let gold=material(rgb(0xf2c47f),metal:0.75,rough:0.3)
        if let key=item.simReadyModel,
           let imported=HolidayAssets.decorativeModel(key,extent:0.15,centered:true) {
            root.addChildNode(imported)
            cylinder(root,0.005,0.075,0,0.145,0,gold)
            cylinder(root,0.019,0.024,0,0.104,0,gold)
            return
        }
        cylinder(root,0.008,0.062,0,0.24,0,gold)
        cylinder(root,0.025,0.026,0,0.115,0,gold)
        if item.rawValue.hasPrefix("glass") {
            let shape=HolidayAssets.mesh(item.rawValue,palette:[rgb(0xffd371),color,color],glass:true)
            root.addChildNode(SCNNode(geometry:shape));return
        }
        switch item {
        case .star,.magicStar,.constellation:
            _=star(root,0.12,0,0,0,shiny)
        case .snowflake,.crystal:
            _=star(root,0.135,0,0,0,shiny,points:6,inner:0.23)
            _=star(root,0.064,0,0,0.025,material(rgb(0xffffff),glow:0.12),points:6)
        case .bell:
            let bell=node(SCNCone(topRadius:0.035,bottomRadius:0.10,height:0.14),shiny,0,0,0,root)
            bell.eulerAngles.z = -0.12
            _=sphere(root,0.025,0,-0.083,0,gold)
        case .bow:
            for s in [-1.0,1.0] {
                let loop=sphere(root,0.075,s*0.057,0.015,0,shiny);loop.scale=SCNVector3(1.15,0.65,0.4);loop.eulerAngles.z=Float(s*0.25)
                let tail=box(root,0.048,0.11,0.023,s*0.035,-0.065,0,shiny,round:0.004)
                tail.eulerAngles.z=Float(s*0.35)
            }
            _=sphere(root,0.028,0,0.012,0.025,gold)
        case .heart:
            _=sphere(root,0.061,-0.041,0.028,0,shiny)
            _=sphere(root,0.061,0.041,0.028,0,shiny)
            let tip=box(root,0.095,0.095,0.08,0,-0.035,0,shiny,round:0.024)
            tip.eulerAngles.z=Float.pi/4
        case .candy:
            let white=material(rgb(0xfaf7ef))
            let red=material(rgb(0xdb374e))
            for j in 0..<10 {
                let y=Double(j)*0.022-0.09
                _=sphere(root,0.028,0,y,0,j%2==0 ? red:white)
            }
            for j in 1...6 {
                let a=Double(j)*Double.pi/6
                _=sphere(root,0.028,0.05*(1-cos(a)),0.108+0.05*sin(a),0,j%2==0 ? red:white)
            }
        case .saturn,.goldenOrbit:
            _=sphere(root,r,0,0,0,shiny)
            let orbit=ring(root,0.125,0.022,0,0,0,material(rgb(0xd9c7a2),metal:0.2,rough:0.5))
            orbit.eulerAngles=SCNVector3(0.35,0,0.36)
            planetTexture(item,on:root,radius:r)
        case .silverRocket:
            taper(root,0.046,0.005,SIMD3<Float>(0,-0.1,0),SIMD3<Float>(0,0.12,0),shiny)
            for j in 0..<3 {
                let a=Float(j)*2*Float.pi/3
                taper(root,0.023,0.002,SIMD3<Float>(cos(a)*0.05,-0.11,sin(a)*0.05),SIMD3<Float>(0,-0.02,0),gold)
            }
            _=sphere(root,0.025,0,0.025,0.035,material(rgb(0x28649c),glow:0.2))
        case .comet,.meteor:
            _=sphere(root,0.057,0,-0.065,0,shiny)
            taper(root,0.045,0.001,SIMD3<Float>(0,-0.05,0),SIMD3<Float>(0.12,0.14,0),material(color,glow:0.4))
        case .galaxy:
            let ball=sphere(root,0.09,0,0,0,material(rgb(0x29234f),glow:0.08))
            ball.scale=SCNVector3(1.1,0.65,1)
            for i in 0..<26 {
                let a=Double(i)*0.55,radius=0.025+Double(i)*0.0034
                _=sphere(root,0.008,sin(a)*radius,0.004,cos(a)*radius,material(color,glow:0.7))
            }
        default:
            _=sphere(root,r,0,0,0,shiny)
            if item.cosmic { planetTexture(item,on:root,radius:r) }
            else if item == .gold || item == .silver {
                let band=ring(root,0.083,0.006,0,0,0,gold);band.eulerAngles.z=Float.pi/5
            }
        }
    }

    /// Planets are decorative ornaments, using existing bundled planet atlas
    /// when present, never treated as new physical observations.
    private static func planetTexture(_ item:HolidayOrnament,on root:SCNNode,radius:Double) {
        let name:String
        switch item {
        case .mercury,.venus,.earth,.mars,.jupiter,.saturn,.uranus,.neptune,.moon:
            name=item.rawValue
        default:return
        }
        let url=Bundle.main.url(forResource:name,withExtension:"jpg",subdirectory:"Textures")
        if let url=url,let image=UIImage(contentsOfFile:url.path),
           let body=root.childNodes.first(where:{ $0.geometry is SCNSphere }) {
            body.geometry?.firstMaterial?.diffuse.contents=image
            body.geometry?.firstMaterial?.metalness.contents=0.12
        } else {
            if item == .earth {
                let sea=material(rgb(0x438e5a),rough:0.55)
                for i in 0..<8 {
                    let a=Double(i)*2.39
                    let y=sin(Double(i)*1.63)*radius*0.65, r=sqrt(max(0,radius*radius-y*y))
                    _=sphere(root,radius*0.19,sin(a)*r,y,cos(a)*r,sea)
                }
            } else if item == .jupiter || item == .saturn {
                let stripe=material(rgb(0xa87b59),rough:0.65)
                for y in [-0.035,0.0,0.035] {
                    _=ring(root,sqrt(radius*radius-y*y),0.004,0,y,0,stripe)
                }
            }
        }
    }

    private static func buildLights(_ style:HolidayLights,fir:HolidayFir,root:SCNNode,animate:Bool) {
        guard style != .none else { return }
        let bulbs=SCNNode();root.addChildNode(bulbs)
        var prior:SIMD3<Float>?
        let cord=material(rgb(0x304236))
        let detailIndices=ProcessInfo.processInfo.isLowPowerModeEnabled ? [32] : [8,32,56]
        for i in 0..<77 {
            let t=0.17+Double(i)/76*0.71,a=Double(i)/76*Double.pi*11
            let r=fir.width*(1-t)*0.83+0.052
            let p=SIMD3<Float>(Float(sin(a)*r),Float(t*fir.height+0.16),Float(cos(a)*r))
            if let q=prior { taper(bulbs,0.005,0.005,q,p,cord) }
            prior=p
            let color=lightColor(style,index:i)
            // A few real glass bulb meshes provide close-up detail; the rest are
            // lightweight emissive bulbs to keep interactive rendering inexpensive.
            if detailIndices.contains(i),let detail=HolidayAssets.decorativeModel("consumable_lightBulb_c5w_a01",extent:0.075,centered:true) {
                detail.position=SCNVector3(p.x,p.y,p.z);detail.eulerAngles.z = .pi/2
                bulbs.addChildNode(detail)
            }
            let n=sphere(bulbs,0.021,Double(p.x),Double(p.y),Double(p.z),material(color,rough:0.24,glow:2.0))
            if animate && i%4==0 {
                let start=Double(i%7)*0.1
                n.runAction(.sequence([.wait(duration:start),.repeatForever(.sequence([.fadeOpacity(to:0.40,duration:0.75),.fadeOpacity(to:1,duration:0.9)]))]))
            }
        }
    }

    private static func drawTopper(_ topper:HolidayTopper,height:Double,on root:SCNNode) {
        guard topper != .none else { return }
        let mat=material(topper == .silverStar || topper == .moon ? rgb(0xdde8ef) : rgb(0xffd36c),metal:0.54,rough:0.24,glow:0.30)
        switch topper {
        case .glassSphere:
            if let glass=HolidayAssets.decorativeModel("toy_marble_a02",extent:0.30,centered:true) {
                glass.position=SCNVector3(0,Float(height+0.14),0);root.addChildNode(glass)
            } else { _=star(root,0.2,0,height+0.07,0,mat) }
        case .moon:
            let n=sphere(root,0.14,0,height+0.08,0,mat);n.scale=SCNVector3(0.65,1,0.65)
        case .sun:
            _=sphere(root,0.12,0,height+0.08,0,mat)
            _=star(root,0.20,0,height+0.08,0,mat,points:12,inner:0.70)
        case .bow:
            let holder=SCNNode();holder.position=SCNVector3(0,Float(height+0.08),0);holder.scale=SCNVector3(1.7,1.7,1.7);root.addChildNode(holder)
            drawOrnament(.bow,on:holder)
        default:
            _=star(root,0.22,0,height+0.07,0,mat)
        }
    }

    private static func drawGift(_ gift:HolidayGift,index:Int,on root:SCNNode) {
        let positions:[(Double,Double,Double)]=[(-0.74,0.45,0.43),(0.72,0.41,0.49),(-0.48,0.20,0.31),(0.42,0.14,0.33),(0.03,0.44,0.32),(-0.70,0.92,0.28),(0.67,0.92,0.28),(0.03,0.87,0.24)]
        let p=positions[index%positions.count],w=p.2,h=w*0.78
        let holder=SCNNode()
        holder.name="holiday.gift."+String(index)
        holder.position=SCNVector3(Float(p.0),0,Float(p.1));holder.eulerAngles.y=Float(index)*0.22-0.22
        root.addChildNode(holder)
        let paper=material(giftColor(gift.style),rough:0.55)
        let ribbon=material(gift.style == .snow || gift.style == .gold ? rgb(0x9e334f) : rgb(0xf3d6a3),metal:0.3,rough:0.35)
        if !gift.opened,
           let imported=HolidayAssets.decorativeModel(HolidayTreeState.giftBoxModel(gift.wrapID ?? index),extent:Float(w)) {
            // Recolor only this clone, preserving the original cached mesh and texture.
            imported.enumerateChildNodes { child,_ in
                guard let geometry=child.geometry?.copy() as? SCNGeometry else { return }
                geometry.materials=geometry.materials.map { original in
                    let copy=original.copy() as? SCNMaterial ?? SCNMaterial()
                    copy.multiply.contents=giftColor(gift.style)
                    return copy
                }
                child.geometry=geometry
            }
            // Different proportions of the same real box create distinct gift silhouettes.
            let variants:[SCNVector3]=[SCNVector3(1,1,1),SCNVector3(1.13,0.73,1),SCNVector3(0.78,1.15,0.78),SCNVector3(1.05,0.92,0.82)]
            imported.scale=variants[(gift.wrapID ?? index)%variants.count]
            let prop=SCNNode();prop.addChildNode(imported);holder.addChildNode(prop)
            let b=prop.boundingBox
            let bw=Double(b.max.x-b.min.x),bh=Double(b.max.y-b.min.y),bd=Double(b.max.z-b.min.z)
            box(holder,bw*0.16,bh+0.005,bd+0.008,0,bh/2,0,ribbon,round:0.001)
            box(holder,bw+0.008,bh+0.005,bd*0.16,0,bh/2,0,ribbon,round:0.001)
            for sign in [-1.0,1.0] {
                let bow=ring(holder,w*0.12,w*0.025,sign*w*0.1,bh+0.033,0,ribbon)
                bow.eulerAngles.x=Float.pi/2;bow.eulerAngles.z=Float(sign*0.32)
            }
            return
        }
        if let id=gift.wrapID,!gift.opened {
            let wrapped=collectible(id,wrap:true)
            wrapped.scale=SCNVector3(Float(w),Float(w),Float(w))
            holder.addChildNode(wrapped);return
        }
        if gift.opened {
            box(holder,w,h,w,0,h/2,0,paper)
            let lid=box(holder,w*1.04,0.07,w*1.04,0.09,h+0.13,-w*0.30,paper)
            lid.eulerAngles.x = -0.8
            _=star(holder,0.13,0,h+0.18,0,material(ornamentColor(gift.reward),glow:0.65))
        } else {
            box(holder,w,h,w,0,h/2,0,paper)
            box(holder,w*1.04,0.055,w*1.04,0,h,0,paper)
            box(holder,w*0.17,h+0.065,w*1.05,0,h/2,0,ribbon,round:0.002)
            box(holder,w*1.05,h+0.067,w*0.17,0,h/2,0,ribbon,round:0.002)
            for s in [-1.0,1.0] {
                let n=ring(holder,w*0.12,w*0.027,s*w*0.1,h+0.10,0,ribbon)
                n.eulerAngles.x=Float.pi/2;n.eulerAngles.z=Float(s*0.35)
            }
        }
    }


}

private extension UIColor {
    func blended(with other:UIColor,fraction:CGFloat)->UIColor {
        var r:CGFloat=0,g:CGFloat=0,b:CGFloat=0,a:CGFloat=0
        var rr:CGFloat=0,gg:CGFloat=0,bb:CGFloat=0,aa:CGFloat=0
        getRed(&r,green:&g,blue:&b,alpha:&a)
        other.getRed(&rr,green:&gg,blue:&bb,alpha:&aa)
        return UIColor(red:r+(rr-r)*fraction,green:g+(gg-g)*fraction,blue:b+(bb-b)*fraction,alpha:1)
    }
}
