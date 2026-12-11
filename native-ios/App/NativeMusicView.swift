import SwiftUI
import AVFoundation
import UniformTypeIdentifiers
import Combine

@MainActor final class NativeMusic:ObservableObject {
    @Published var volume:Double=0.65 {didSet{player?.volume=Float(volume)}}
    @Published private(set) var title=""
    @Published private(set) var playing=false
    @Published private(set) var loading=false
    @Published private(set) var message=""
    private var player:AVAudioPlayer?
    private var generation:Task<Data,Never>?
    private var request=0
    func play(_ sequence:MusicScore.Sequence,title:String) async {
        request += 1;let token=request
        generation?.cancel();player?.stop();playing=false;loading=true;message="";self.title=title
        let task=Task.detached(priority:.userInitiated){MusicScore.wav(sequence)}
        generation=task
        let data=await task.value
        guard token==request else{return}
        loading=false
        guard !data.isEmpty else{return}
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback,mode:.default)
            try AVAudioSession.sharedInstance().setActive(true)
            let p=try AVAudioPlayer(data:data)
            p.numberOfLoops = -1;p.volume=Float(volume);p.prepareToPlay()
            player=p;playing=p.play()
        } catch {message=error.localizedDescription}
    }
    func file(_ url:URL) {
        stop()
        let accessed=url.startAccessingSecurityScopedResource()
        defer{if accessed{url.stopAccessingSecurityScopedResource()}}
        do {
            let data=try Data(contentsOf:url)
            try AVAudioSession.sharedInstance().setCategory(.playback,mode:.default)
            try AVAudioSession.sharedInstance().setActive(true)
            let p=try AVAudioPlayer(data:data)
            p.numberOfLoops = -1;p.volume=Float(volume)
            title=url.deletingPathExtension().lastPathComponent
            player=p;playing=p.play()
        } catch {message=error.localizedDescription}
    }
    func toggle() {
        guard let p=player else{return}
        if playing{p.pause();playing=false}
        else {playing=p.play()}
    }
    func stop() {
        request += 1;generation?.cancel();generation=nil
        player?.stop();player=nil;playing=false;loading=false;title=""
    }
}

struct NativeMusicView:View {
    @ObservedObject var music:NativeMusic
    @State private var importer=false
    var body:some View {
        NavigationStack {
            List {
                Section("Сейчас играет") {
                    if music.loading{ProgressView("Синтез звука…")}
                    Text(LocalizedStringKey(music.title.isEmpty ? "Выберите трек":music.title))
                    HStack {
                        Button{music.toggle()}label:{Image(systemName:music.playing ? "pause.fill":"play.fill")}
                        Button{music.stop()}label:{Image(systemName:"stop.fill")}
                        Slider(value:$music.volume,in:0...1).accessibilityLabel("Громкость")
                    }.buttonStyle(.borderless)
                    if !music.message.isEmpty{Text(music.message).font(.caption).foregroundStyle(.secondary)}
                }
                ForEach(0..<3,id:\.self){group in
                    Section(LocalizedStringKey(["Эмбиент","Ритм","Фортепиано"][group])) {
                        ForEach(group==0 ? 0..<6:group==1 ? 6..<11:11..<16,id:\.self){i in
                            Button{
                                Task{await music.play(MusicScore.score(i),title:MusicScore.names[i])}
                            }label:{
                                HStack{
                                    Image(systemName:"music.note")
                                    Text(LocalizedStringKey(MusicScore.names[i]))
                                    Spacer()
                                    if music.title==MusicScore.names[i]{Image(systemName:"waveform")}
                                }
                            }
                        }
                    }
                }
                Section {
                    Button("Открыть аудиофайл"){importer=true}
                    NavigationLink("Конструктор треков"){NativeTrackBuilder(music:music)}
                    Text("Мелодии и ритмы из v205; нативный синтез с приближёнными тембрами.").font(.caption).foregroundStyle(.secondary)
                }
            }.navigationTitle("Музыка")
                .fileImporter(isPresented:$importer,allowedContentTypes:[.audio]){result in
                    if case .success(let url)=result {music.file(url)}
                }
        }
    }
}

struct NativeTrackBuilder:View {
    @ObservedObject var music:NativeMusic
    @State private var bpm=136.0
    @State private var key=45
    @State private var selections:[String:Int]=["kit":0,"kick":0,"snare":0,"hat":0,"bass":0,"mel":0]
    @State private var grids:[String:String]=[:]
    @State private var bar=0
    var body:some View {
        Form {
            Section("Темп и тональность") {
                LabeledContent("BPM",value:String(Int(bpm)))
                Slider(value:$bpm,in:40...220,step:1)
                Picker("Тональность",selection:$key) {
                    Text("Am").tag(45);Text("Cm").tag(48);Text("Dm").tag(50);Text("Fm").tag(41);Text("Gm").tag(43)
                }
                Button("Играть трек") {
                    let sequence=MusicScore.custom(bpm:bpm,key:key,selections:selections,grids:grids)
                    Task{await music.play(sequence,title:"Мой трек")}
                }
                Button("Стоп"){music.stop()}
            }
            Section("Такт"){
                Picker("Такт",selection:$bar){ForEach(0..<4,id:\.self){Text(String($0+1)).tag($0)}}.pickerStyle(.segmented)
            }
            ForEach(MusicScore.categories){category in
                Section(LocalizedStringKey(category.t)) {
                    Picker("Шаблон",selection:Binding(get:{selections[category.id] ?? -1},set:{value in
                        selections[category.id]=value;grids.removeValue(forKey:category.id)
                    })){
                        Text("Выключено").tag(-1)
                        ForEach(category.items){Text($0.n).tag($0.id)}
                    }
                    if let i=selections[category.id],category.items.indices.contains(i),let patterns=category.items[i].p,!patterns.isEmpty {
                        let chars=pattern(category.id,patterns)
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:8),spacing:6){
                            ForEach(0..<16,id:\.self){step in
                                let index=bar*16+step
                                Button{
                                    var c=chars
                                    if category.id=="mel" {
                                        if let n=c[index].wholeNumberValue,n<9{c[index]=Character(String(n+1))}
                                        else{c[index]=c[index]=="." ? "0":"."}
                                    } else {c[index]=c[index]=="." ? "x":"."}
                                    grids[category.id]=String(c)
                                }label:{
                                    Text(chars[index]=="." ? "·":String(chars[index]))
                                        .font(.caption.monospacedDigit()).frame(maxWidth:.infinity).padding(.vertical,8)
                                        .background(chars[index]=="." ? Color.gray.opacity(0.15):Color.cyan.opacity(0.4),in:RoundedRectangle(cornerRadius:5))
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }.navigationTitle("Конструктор")
    }
    private func pattern(_ id:String,_ patterns:[String])->[Character] {
        if let saved=grids[id],saved.count==64{return Array(saved)}
        var result:[Character]=[]
        for b in 0..<4 {
            let p=Array(patterns[b%patterns.count])
            for s in 0..<16 {result.append(s<p.count ? p[s]:".")}
        }
        return result
    }
}
