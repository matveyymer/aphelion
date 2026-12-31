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
        let hue=(Double(id)*0.618+0.96).truncatingRemainder(dividingBy:1)
        let palette=[UIColor(hue:CGFloat(hue),saturation:0.76,brightness:0.83,alpha:1),rgb(0x1f2538),rgb(0xffb852),rgb(0x59ebff),rgb(0xeff5ff)]
        return SCNNode(geometry:HolidayAssets.mesh((wrap ? "wrap":"prize")+String(id),palette:palette))
    }

    static func preview(_ key:String)->UIImage? {
        let scene=SCNScene(), holder=SCNNode()
        scene.rootNode.addChildNode(holder)
        if let item=HolidayOrnament.allCases.first(where:{$0.key==key}) { drawOrnament(item,on:holder) }
        else if let t=HolidayTopper.allCases.first(where:{$0.key==key}),t != .none {drawTopper(t,height:0,on:holder)}
        else if let l=HolidayLights.allCases.first(where:{$0.key==key}),l != .none {
            for j in 0..<5 { sphere(holder,0.023,Double(j-2)*0.055,Double(j%2)*0.035,0,material(lightColor(l,index:j),glow:0.7)) }
        } else if let g=HolidayGiftStyle.allCases.first(where:{$0.key==key}) {drawGift(HolidayGift(style:g),index:0,on:holder)}
        else { return nil }
        let (center,r)=holder.boundingSphere
        let cam=SCNNode();cam.camera=SCNCamera();cam.camera?.usesOrthographicProjection=true
        cam.camera?.orthographicScale=Double(r)*1.95
        cam.position=SCNVector3(center.x,center.y+0.25,center.z+2);cam.look(at:center)
        scene.rootNode.addChildNode(cam)
        let renderer=SCNRenderer(device:nil,options:nil)
        renderer.scene=scene;renderer.pointOfView=cam;renderer.autoenablesDefaultLighting=true
        return renderer.snapshot(atTime:0,with:CGSize(width:120,height:120),antialiasingMode:.multisampling2X)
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
        for i in 0..<77 {
            let t=0.17+Double(i)/76*0.71,a=Double(i)/76*Double.pi*11
            let r=fir.width*(1-t)*0.83+0.052
            let p=SIMD3<Float>(Float(sin(a)*r),Float(t*fir.height+0.16),Float(cos(a)*r))
            if let q=prior { taper(bulbs,0.005,0.005,q,p,cord) }
            prior=p
            let color=lightColor(style,index:i)
            let n=sphere(bulbs,0.022,Double(p.x),Double(p.y),Double(p.z),material(color,rough:0.3,glow:1.4))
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
        let positions:[(Double,Double,Double)]=[(-0.74,0.45,0.43),(0.72,0.41,0.49),(-0.48,0.20,0.31),(0.42,0.14,0.33),(0.03,0.44,0.32)]
        let p=positions[index%positions.count],w=p.2,h=w*0.78
        let holder=SCNNode()
        holder.name="holiday.gift."+String(index)
        holder.position=SCNVector3(Float(p.0),0,Float(p.1));holder.eulerAngles.y=Float(index)*0.22-0.22
        root.addChildNode(holder)
        if let id=gift.wrapID,!gift.opened {
            let wrapped=collectible(id,wrap:true)
            wrapped.scale=SCNVector3(Float(w),Float(w),Float(w))
            holder.addChildNode(wrapped);return
        }
        let paper=material(giftColor(gift.style),rough:0.55)
        let ribbon=material(gift.style == .snow || gift.style == .gold ? rgb(0x9e334f) : rgb(0xf3d6a3),metal:0.3,rough:0.35)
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

    private static func buildRoom(_ style:HolidayRoom,root:SCNNode,animate:Bool) {
        let base=roomColor(style)
        let wall=material(base.blended(with:.black,fraction:style == .observatory ? 0.28 : 0.15))
        let floor=material(rgb(style == .modern || style == .observatory ? 0x4a515d : 0x76503b),rough:0.86)
        let wood=material(rgb(style == .scandinavian || style == .pastel ? 0xcead84 : 0x593827),rough:0.58)
        let trim=material(base.blended(with:.white,fraction:0.22),rough:0.58)
        box(root,12,0.15,12,0,-0.09,0,floor)
        box(root,10,5.6,0.22,0,2.8,-2.36,wall)
        box(root,0.20,5.6,10,-4.5,2.8,0,wall)
        box(root,0.20,5.6,10,4.5,2.8,0,wall)
        box(root,10,0.21,0.13,0,0.10,-2.18,trim)
        box(root,10,0.13,0.13,0,4.40,-2.20,trim)
        let planks=SCNNode()
        for i in 0..<17 {
            let x=Double(i)*0.45-3.6
            box(planks,0.018,0.005,9,x,0.001,0,material(rgb(0x3e302c)),round:0)
        }
        root.addChildNode(planks.flattenedClone())
        let rug=box(root,3.65,0.025,2.43,0,0.005,0.46,material(base.blended(with:.black,fraction:0.30),rough:1),round:0.01)
        rug.castsShadow=false
        let rim=material(base.blended(with:.white,fraction:0.2))
        for x in [-1.75,1.75] { box(root,0.025,0.006,2.32,x,0.022,0.46,rim,round:0) }
        for z in [-0.69,1.61] { box(root,3.51,0.006,0.025,0,0.022,z,rim,round:0) }

        switch style {
        case .fireplace:
            fireplace(root,center:-1.74,animate:animate)
            window(root,center:1.78,width:1.45,space:false,animate:animate)
            lamp(root,x:2.42,z:-1.35,tint:rgb(0xffdfb0))
        case .classic:
            for i in 0..<8 {
                let x=Double(i)*0.91-3.18
                box(root,0.025,1.03,0.05,x,0.65,-2.16,trim)
            }
            box(root,9,0.09,0.10,0,1.23,-2.15,trim)
            window(root,center:-1.78,width:1.55,space:false,animate:animate)
            sofa(root,x:1.90,z:-1.28,color:rgb(0x94635a))
            frame(root,x:1.8,y:2.45,color:rgb(0xe2b583))
        case .modern:
            window(root,center:0,width:5.8,space:false,animate:animate)
            sofa(root,x:-2.05,z:-0.88,color:rgb(0xa8b9c6))
            lamp(root,x:2.14,z:-1.65,tint:rgb(0xd6e7f6))
        case .scandinavian:
            window(root,center:1.60,width:2.05,space:false,animate:animate)
            sofa(root,x:-1.92,z:-1.25,color:rgb(0xe0d5c5))
            table(root,x:1.94,z:-0.75,wood:wood)
            frame(root,x:-1.9,y:2.45,color:rgb(0x9dc5c4))
        case .loft:
            let brick=SCNNode()
            for row in 0..<13 {
                for col in 0..<13 {
                    let x=Double(col)*0.64-4.0+(row%2==0 ? 0:0.32)
                    let brickColor=base.blended(with:.black,fraction:CGFloat((row*7+col*11)%6)*0.034)
                    box(brick,0.61,0.20,0.085,x,Double(row)*0.23+0.22,-2.17,material(brickColor),round:0.008)
                }
            }
            root.addChildNode(brick.flattenedClone())
            window(root,center:-1.67,width:2.12,space:false,animate:animate)
            sofa(root,x:1.86,z:-1.26,color:rgb(0x764532))
            lamp(root,x:2.55,z:-1.65,tint:rgb(0xffbb8d))
        case .library:
            bookshelf(root,x:-1.83,wood:wood)
            bookshelf(root,x:1.83,wood:wood)
            lamp(root,x:2.50,z:-0.7,tint:rgb(0xffc28b))
        case .pastel:
            window(root,center:-1.68,width:1.8,space:false,animate:animate)
            sofa(root,x:1.87,z:-1.2,color:rgb(0xe6b6cc))
            frame(root,x:1.7,y:2.50,color:rgb(0xc8c7f1))
            lamp(root,x:-2.4,z:-1,tint:rgb(0xffd9ed))
        case .observatory:
            window(root,center:0,width:5.9,space:true,animate:animate)
            sofa(root,x:-1.95,z:-1.22,color:rgb(0x5876a1))
            let column=cylinder(root,0.11,0.84,1.88,0.44,-1.37,material(rgb(0xb4bdc6),metal:0.65))
            column.eulerAngles.z=0.13
            let telescope=cylinder(root,0.15,0.76,1.88,1.02,-1.37,material(rgb(0xdde9f6),metal:0.5))
            telescope.eulerAngles.z = -1.04
            _=sphere(root,0.11,2.18,1.23,-1.37,material(rgb(0x79b9ed),metal:0.3,glow:0.15))
            lamp(root,x:2.52,z:-1.65,tint:rgb(0x97c8ff))
        }
    }

    private static func fireplace(_ root:SCNNode,center:Double,animate:Bool) {
        let stone=material(rgb(0x9c8578))
        let brass=material(rgb(0xc69b59),metal:0.48)
        box(root,1.38,1.15,0.34,center,0.60,-1.87,stone)
        box(root,0.92,0.72,0.05,center,0.48,-1.68,material(rgb(0x17110f)),round:0.055)
        box(root,1.51,0.12,0.49,center,1.22,-1.83,stone)
        box(root,1.28,0.10,0.56,center,0.06,-1.63,stone)
        box(root,0.79,0.035,0.08,center,0.26,-1.58,brass)
        for j in 0..<3 {
            let log=box(root,0.35,0.10,0.13,center+(Double(j)-1)*0.21,0.17,-1.55,material(rgb(0x6f442c)),round:0.04)
            log.eulerAngles.z=Float(j-1)*0.22
            let flame=star(root,0.17,center+(Double(j)-1)*0.20,0.47,-1.52,material(rgb(j%2==0 ? 0xff9c3c : 0xffcf63),glow:1.0),points:3,inner:0.29)
            flame.scale=SCNVector3(0.68,1.44,0.5)
            if animate {
                flame.runAction(.repeatForever(.sequence([.scale(to:0.85,duration:0.37+Double(j)*0.09),.scale(to:1.14,duration:0.44)])))
            }
        }
        let fire=SCNNode();fire.light=SCNLight();fire.light?.type = .omni
        fire.light?.color=rgb(0xffab63);fire.light?.intensity=180
        fire.position=SCNVector3(Float(center),0.59,-1.31);root.addChildNode(fire)
        frame(root,x:center,y:2.07,color:rgb(0xe9be8c))
    }

    private static func window(_ root:SCNNode,center:Double,width:Double,space:Bool,animate:Bool) {
        let h=2.16,y=2.28,z = -2.10
        let night=material(rgb(space ? 0x10172d : 0x32496b),rough:0.95,glow:0.10)
        box(root,width,h,0.035,center,y,z,night,round:0.012)
        let frame=material(rgb(0xded6c6))
        for x in [center-width/2,center+width/2] { box(root,0.075,h+0.08,0.12,x,y,z+0.065,frame) }
        for yy in [y-h/2,y+h/2] { box(root,width+0.10,0.075,0.12,center,yy,z+0.065,frame) }
        if !space {
            for i in 0..<37 {
                let f=Double((i*37)%97)/97
                let x=center-width*0.46+width*0.92*f
                let yy=y-h*0.43+Double((i*17)%89)/89*h*0.86
                let n=sphere(root,0.009+Double(i%4)*0.003,x,yy,z+0.025,material(rgb(0xe4f4ff),glow:0.23))
                if animate {
                    let distance=yy-(y-h*0.42)
                    if distance>0.01 {
                        let duration=2.5+Double(i%8)*0.35
                        n.runAction(.repeatForever(.sequence([.moveBy(x:0,y:CGFloat(-distance),z:0,duration:duration),.moveBy(x:0,y:CGFloat(distance),z:0,duration:0)])))
                    }
                }
            }
            for i in 0..<max(1,Int(width/1.4)) {
                let x=center-width/2+width*Double(i+1)/Double(max(1,Int(width/1.4))+1)
                box(root,0.038,h,0.08,x,y,z+0.08,frame)
            }
        } else {
            for i in 0..<75 {
                let x=center-width*0.46+Double((i*31)%97)/97*width*0.92
                let yy=y-h*0.43+Double((i*53)%101)/101*h*0.86
                let starNode=sphere(root,i%7==0 ? 0.013:0.007,x,yy,z+0.025,material(rgb(0xcbe6ff),glow:0.8))
                if animate && i%5==0 { starNode.runAction(.repeatForever(.sequence([.fadeOpacity(to:0.42,duration:1.3+Double(i%4)*0.2),.fadeOpacity(to:1,duration:1.9)]))) }
            }
            let planet=sphere(root,0.23,center+width*0.31,y+0.35,z+0.20,material(rgb(0x9ea9d2),glow:0.18))
            planet.scale.z=0.10
            let o=ring(root,0.37,0.026,center+width*0.31,y+0.35,z+0.27,material(rgb(0xe2ccab),glow:0.15))
            o.eulerAngles=SCNVector3(1.03,0.15,-0.22)
        }
        box(root,width+0.20,0.065,0.31,center,y-h/2-0.08,z+0.15,frame)
    }

    private static func sofa(_ root:SCNNode,x:Double,z:Double,color:UIColor) {
        let fabric=material(color,rough:1)
        let dark=material(color.blended(with:.black,fraction:0.18))
        box(root,1.48,0.35,0.62,x,0.29,z,fabric,round:0.095)
        box(root,1.48,0.65,0.19,x,0.64,z-0.25,fabric,round:0.095)
        for s in [-1.0,1.0] {
            box(root,0.17,0.42,0.64,x+s*0.72,0.43,z,fabric,round:0.071)
            box(root,0.52,0.11,0.48,x+s*0.30,0.52,z+0.03,dark,round:0.062)
            let cushion=box(root,0.33,0.32,0.13,x+s*0.43,0.76,z-0.11,material(rgb(0xe2c095)),round:0.08)
            cushion.eulerAngles.z=Float(s*0.17)
        }
    }

    private static func lamp(_ root:SCNNode,x:Double,z:Double,tint:UIColor) {
        let metal=material(rgb(0xb18e6a),metal:0.5)
        cylinder(root,0.17,0.045,x,0.035,z,metal)
        cylinder(root,0.025,1.64,x,0.85,z,metal)
        _=node(SCNCone(topRadius:0.13,bottomRadius:0.27,height:0.31),material(tint,rough:0.65,glow:0.24),x,1.78,z,root)
        let lamp=SCNNode();lamp.light=SCNLight();lamp.light?.type = .omni
        lamp.light?.intensity=125;lamp.light?.color=tint
        lamp.position=SCNVector3(Float(x),1.64,Float(z));root.addChildNode(lamp)
    }

    private static func table(_ root:SCNNode,x:Double,z:Double,wood:SCNMaterial) {
        cylinder(root,0.46,0.07,x,0.65,z,wood)
        cylinder(root,0.052,0.58,x,0.31,z,wood)
        cylinder(root,0.24,0.045,x,0.04,z,wood)
        cylinder(root,0.07,0.19,x,0.77,z,material(rgb(0xf0d3b1)))
        sphere(root,0.115,x,0.94,z,material(rgb(0x52785c)))
    }

    private static func frame(_ root:SCNNode,x:Double,y:Double,color:UIColor) {
        let border=material(rgb(0x9b7955))
        box(root,0.83,0.68,0.08,x,y,-2.05,border)
        box(root,0.74,0.59,0.04,x,y,-1.99,material(color))
        _=sphere(root,0.14,x+0.08,y+0.05,-1.96,material(rgb(0xefe2c9)))
    }

    private static func bookshelf(_ root:SCNNode,x:Double,wood:SCNMaterial) {
        box(root,1.24,2.83,0.23,x,1.44,-1.97,wood)
        for level in 0..<5 {
            let y=0.23+Double(level)*0.52
            box(root,1.18,0.075,0.42,x,y,-1.81,wood)
            for j in 0..<8 {
                let h=0.22+Double((j*3+level*7)%7)*0.026
                let colors:[UInt32]=[0x6d3e3a,0x48776a,0x867352,0x43566b,0xa48b65]
                box(root,0.105,h,0.19,x-0.49+Double(j)*0.137,y+0.042+h/2,-1.77,material(rgb(colors[(j+level)%5])),round:0.006)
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
