import Foundation
import SwiftUI
import AVFoundation

/// Quiet original procedural room ambience. No songs, downloads, microphone,
/// or external services. Ambient audio respects silent mode and other apps.
final class HolidayRoomAudio: ObservableObject {
    private var player:AVAudioPlayer?
    private var effect:AVAudioPlayer?
    func accent(fire:Bool) {
        guard player?.isPlaying == true else { return }
        effect=try? AVAudioPlayer(data:Self.makeLoop(fire ? .fireplace : .modern))
        effect?.volume=0.62
        effect?.play()
        effect?.setVolume(0,fadeDuration:2.1)
    }
    private var current:HolidayRoom?

    func play(room:HolidayRoom) {
        if current == room,player?.isPlaying == true { return }
        stop()
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient)
            try AVAudioSession.sharedInstance().setActive(true)
            let p=try AVAudioPlayer(data:Self.makeLoop(room))
            p.numberOfLoops = -1
            p.volume=room == .fireplace ? 0.27 : 0.20
            p.prepareToPlay()
            p.play()
            current=room; player=p
        } catch {
            player=nil; current=nil
        }
    }
    func stop() {
        effect?.stop();effect=nil;player?.stop();player=nil;current=nil
    }

    private static func makeLoop(_ room:HolidayRoom)->Data {
        let rate=22050,count=rate*9
        var samples=[Int16]();samples.reserveCapacity(count)
        var seed:UInt32=0xA27B801D,smooth=0.0,slow=0.0,crackle=0.0
        for i in 0..<count {
            seed=seed &* 1664525 &+ 1013904223
            let n=Double(seed>>8)/8388608-1
            smooth += (n-smooth)*0.027
            slow += (n-slow)*0.0021
            let t=Double(i)/Double(rate)
            let fade=min(1,min(t/0.24,(9-t)/0.24))
            let air=smooth*0.22+slow*0.40
            let sample:Double
            switch room {
            case .fireplace:
                if seed%2391 == 0 { crackle=0.30+Double(seed%97)/250 }
                crackle*=0.956
                sample=air*0.8+crackle*n*0.82
            case .modern,.loft:
                sample=air*(0.7+0.15*sin(t*0.7))+slow*0.22
            case .observatory:
                sample=air*0.58+slow*0.38
            case .library:
                if seed%15071 == 0 { crackle=0.09 }
                crackle*=0.975
                sample=air*0.38+crackle*n*0.25
            case .classic,.scandinavian,.pastel:
                sample=air*(0.49+0.22*sin(t*0.49))+smooth*0.13
            }
            samples.append(Int16(max(-32760,min(32760,sample*fade*32760))))
        }
        var data=Data()
        func tag(_ s:String) { data.append(contentsOf:s.utf8) }
        func u16(_ n:UInt16) { var little=n.littleEndian; withUnsafeBytes(of:&little) { data.append(contentsOf:$0) } }
        func u32(_ n:UInt32) { var little=n.littleEndian; withUnsafeBytes(of:&little) { data.append(contentsOf:$0) } }
        tag("RIFF");u32(UInt32(36+samples.count*2));tag("WAVEfmt ");u32(16)
        u16(1);u16(1);u32(UInt32(rate));u32(UInt32(rate*2));u16(2);u16(16)
        tag("data");u32(UInt32(samples.count*2))
        for sample in samples { u16(UInt16(bitPattern:sample)) }
        return data
    }
}
