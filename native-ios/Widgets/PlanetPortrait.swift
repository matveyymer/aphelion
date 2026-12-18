import CoreGraphics
import Foundation
import ImageIO

/// A close-up from the bundled equirectangular textures, not an observing-camera view.
enum PlanetPortrait {
    static func render(_ planet: WidgetPlanet) -> CGImage? {
        guard let url = Bundle.main.url(forResource: planet.rawValue, withExtension: "jpg"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let map = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceThumbnailMaxPixelSize: 1024
              ] as CFDictionary) else { return nil }

        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let width = map.width, height = map.height, size = 448
        let alpha = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
        var sourcePixels = [UInt8](repeating: 0, count: width * height * 4)
        let readOK = sourcePixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let ctx = CGContext(data: buffer.baseAddress, width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: space, bitmapInfo: alpha) else { return false }
            ctx.draw(map, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard readOK else { return nil }

        var result = [UInt8](repeating: 0, count: size * size * 4)
        let radius = Double(size) * (planet == .saturn ? 0.235 : 0.475)
        let subObserverLongitude = planet == .earth ? -0.95 : planet == .mars ? -1.60 : 0
        let lean = -0.30, tiltCos = cos(lean), tiltSin = sin(lean)
        func write(_ i: Int, _ r: Double, _ g: Double, _ b: Double, _ opacity: Double) {
            func channel(_ component: Double) -> UInt8 { UInt8(max(0, min(255, (component * opacity).rounded()))) }
            result[i] = channel(r)
            result[i+1] = channel(g)
            result[i+2] = channel(b)
            result[i+3] = UInt8((255 * opacity).rounded())
        }
        for row in 0..<size {
            for col in 0..<size {
                let x = (Double(col) + 0.5 - Double(size) / 2) / radius
                let y = (Double(row) + 0.5 - Double(size) / 2) / radius
                let radial = x*x+y*y
                let offset = (row*size + col)*4
                let ringY = (-x * tiltSin + y * tiltCos) / 0.36
                let ringRadius = hypot(x * tiltCos + y * tiltSin, ringY)
                if planet == .saturn, (radial > 1 || ringY > 0),
                   ringRadius >= 1.23, ringRadius <= 2.08 {
                    let gap = ringRadius >= 1.73 && ringRadius <= 1.80
                    if !gap {
                        let grain = 0.89 + 0.06 * cos(ringRadius * 86) + 0.035 * cos(ringRadius * 145)
                        let edge = min(1, (ringRadius - 1.23) * 48, (2.08 - ringRadius) * 48)
                        write(offset, 222 * grain, 193 * grain, 153 * grain, min(1, max(0, edge)))
                        continue
                    }
                }
                let coverage = max(0, min(1, (1 - sqrt(radial)) * radius + 0.4))
                guard coverage > 0 else { continue }
                let z = sqrt(max(0, 1-radial))
                let longitude = atan2(x, z) + subObserverLongitude
                let latitude = asin(min(1, max(-1, -y)))
                let u = (longitude / (2 * .pi) + 0.5)
                let v = 0.5 - latitude / .pi
                let sampleX = (u - floor(u)) * Double(width)
                let sampleY = v * Double(height - 1)
                let ix = Int(sampleX) % width, iy = min(height - 1, max(0, Int(sampleY)))
                let fx = sampleX - floor(sampleX), fy = sampleY - floor(sampleY)
                let nx = (ix+1)%width, ny = min(iy+1,height-1)
                let shade = 0.27 + 0.73 * max(0, min(1, -0.52*x - 0.32*y + 0.79*z))
                func sample(_ channel: Int) -> Double {
                    let top = Double(sourcePixels[(iy*width+ix)*4+channel]) * (1-fx)
                            + Double(sourcePixels[(iy*width+nx)*4+channel]) * fx
                    let bottom = Double(sourcePixels[(ny*width+ix)*4+channel]) * (1-fx)
                               + Double(sourcePixels[(ny*width+nx)*4+channel]) * fx
                    return (top * (1-fy) + bottom * fy) * shade
                }
                write(offset, sample(0), sample(1), sample(2), coverage)
            }
        }

        guard let data = CGDataProvider(data: Data(result) as CFData) else { return nil }
        return CGImage(width: size, height: size, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: size * 4,
                       space: space, bitmapInfo: CGBitmapInfo(rawValue: alpha), provider: data,
                       decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}
