import Foundation

struct MusicScore {
    struct Preset:Decodable {
        let name:String
        let d:String
        let bpm:Double
        let vol:Double
        let voice,bass:String?
        let bd:Double?
        let root:[Int]
        let ch:[[Int]]
        let ar:[Int]?
        let mel:[[Int]]?
        let k,s,h,b,sh,lh,stab:[String]?
        let arp,pad,clap:Bool?
        let arpStep:Int?
        let roll:Double?
    }
    struct Category:Decodable,Identifiable {
        struct Item:Decodable,Identifiable {
            let id:Int
            let n,d:String
            let p:[String]?
            let voice:String?
            let kit:[String:Double]?
        }
        let id,t:String
        let items:[Item]
    }
    static let ambientNames=["Тихая бездна","Рассвет у Солнца","Кольца Сатурна","Глубокий космос","Туманность","Пульсар"]
    static let presets:[Preset] = decode("""
        [{"name":"Орбитальный дрейф","d":"Трэп-бит, 808 и гитарные арпеджио","bpm":140,"vol":0.55,"voice":"pluck","bass":"slide","roll":0.6,"root":[45,41,48,43],"ch":[[57,60,64,69],[53,57,60,65],[60,64,67,72],[55,59,62,67]],"ar":[0,2,1,3,2,1,3,2],"k":["x.........x.....","x......x..x.....","x.........x.....","x......x..x...x."],"s":["........x......."],"h":["x.x.x.x.x.x.x.x."],"b":["x.........x....."]},{"name":"Красное смещение","d":"Неспешный бит, колокольчики и густой бас","bpm":92,"vol":0.6,"voice":"bell","bass":"reese","bd":9,"pad":true,"root":[38,46,41,48],"ch":[[50,53,57,62],[58,62,65,70],[53,57,60,65],[60,64,67,72]],"mel":[[74,0,0,0,77,0,0,0,76,0,74,0,0,0,0,0],[0,0,74,0,0,0,70,0,72,0,0,0,74,0,0,0],[77,0,0,0,0,0,81,0,79,0,0,0,77,0,0,0],[76,0,0,74,0,0,72,0,0,0,69,0,0,0,0,0]],"k":["x.....x...x.....","x.......x.x....."],"s":["........x......."],"h":["x.x.x.x.x.x.x.x."],"sh":["..x...x...x...x."],"b":["x.......x......."]},{"name":"Ночная сторона","d":"Быстрый брейкбит и рубленый бас","bpm":172,"vol":0.5,"voice":"sq","bass":"pluck","bd":2,"arpStep":1,"root":[40,36,43,38],"ch":[[52,55,59,64],[48,52,55,60],[55,59,62,67],[50,54,57,62]],"ar":[3,2,0,1,3,1,2,0,2,3,1,0,3,0,1,2],"k":["x.........x.....","x.....x...x....."],"s":["....x.......x..."],"h":["xxxxxxxxxxxxxxxx"],"b":["x..x..x...x.x...","x..x....x.x..x.."]},{"name":"Сверхновая","d":"Танцевальный пульс: бочка в каждую долю и аккорды","bpm":124,"vol":0.55,"voice":"pluck","bass":"sub","bd":2,"clap":true,"arp":false,"pad":true,"root":[43,40,47,45],"ch":[[55,58,62,67],[52,55,59,64],[59,63,66,71],[57,60,64,69]],"stab":["x..x..x...x.....","x..x..x...x..x.."],"k":["x...x...x...x..."],"s":["....x.......x..."],"h":["..o...o...o...o."],"b":["..x...x...x...x."]},{"name":"Горизонт событий","d":"Медленный тяжёлый 808 без бочки и редкая мелодия","bpm":70,"vol":0.55,"voice":"harp","bass":"slide","bd":14,"pad":true,"root":[41,37,44,39],"ch":[[53,56,60,65],[49,53,56,61],[56,60,63,68],[51,55,58,63]],"mel":[[0,0,0,0,0,0,0,0,72,0,0,0,68,0,0,0],[0,0,0,0,65,0,0,0,0,0,0,0,68,0,70,0],[0,0,0,0,0,0,75,0,0,0,72,0,0,0,0,0],[70,0,0,0,0,0,68,0,0,0,65,0,0,0,0,0]],"s":["........x......."],"h":["x...x...x...x..."],"b":["x.......x.x.....","x.....x.....x..."]},{"name":"Тихий сигнал","d":"Грустное фортепиано в длинной реверберации","bpm":66,"vol":0.7,"voice":"piano","arp":false,"root":[45,41,48,40],"ch":[[57,60,64,67],[53,57,60,64],[60,64,67,71],[52,56,59,64]],"mel":[[76,0,0,0,72,0,74,0,76,0,0,0,79,0,76,0],[77,0,0,0,72,0,74,0,77,0,0,0,76,0,74,0],[76,0,0,0,72,0,67,0,72,0,0,0,74,0,76,0],[75,0,0,0,76,0,71,0,68,0,0,0,71,0,0,0]],"lh":["x.......x......."]},{"name":"Лунная пыль","d":"Медленное печальное фортепиано","bpm":60,"vol":0.7,"voice":"piano","arp":false,"root":[38,34,43,33],"ch":[[50,53,57,62],[46,50,53,58],[55,58,62,67],[45,49,52,57]],"mel":[[81,0,0,0,0,0,77,0,79,0,0,0,81,0,84,0],[82,0,0,0,0,0,77,0,79,0,0,0,82,0,0,0],[79,0,0,0,74,0,0,0,77,0,0,0,79,0,82,0],[81,0,0,0,76,0,73,0,69,0,0,0,0,0,0,0]],"lh":["x.......x......."]},{"name":"Последний свет","d":"Одинокая мелодия в тёмной реверберации","bpm":72,"vol":0.7,"voice":"piano","arp":false,"root":[47,43,50,45],"ch":[[59,62,66,71],[55,59,62,67],[62,66,69,74],[57,61,64,69]],"mel":[[78,0,0,0,0,0,74,0,76,0,0,0,78,0,81,0],[79,0,0,0,0,0,76,0,74,0,0,0,71,0,0,0],[78,0,0,76,0,0,74,0,78,0,0,0,81,0,0,0],[80,0,0,0,76,0,73,0,76,0,0,0,0,0,0,0]],"lh":["x...............","....x.......x..."]},{"name":"Дрейф","d":"Редкие ноты, много тишины","bpm":58,"vol":0.7,"voice":"piano","arp":false,"root":[43,39,46,41],"ch":[[55,58,62,67],[51,55,58,63],[58,62,65,70],[53,57,60,65]],"mel":[[74,0,0,0,70,0,0,0,72,0,74,0,77,0,0,0],[75,0,0,0,70,0,0,0,72,0,75,0,74,0,0,0],[74,0,0,0,77,0,0,0,76,0,74,0,70,0,0,0],[72,0,0,0,69,0,0,0,72,0,0,0,0,0,0,0]],"lh":["x.......x......."]},{"name":"Зимняя орбита","d":"Высокий хрустальный рояль","bpm":76,"vol":0.65,"voice":"piano","arp":false,"root":[42,38,45,40],"ch":[[54,57,61,66],[50,54,57,62],[57,61,64,69],[52,56,59,64]],"mel":[[85,0,81,0,78,0,0,0,81,0,85,0,88,0,0,0],[86,0,0,0,81,0,78,0,74,0,0,0,78,0,81,0],[85,0,0,0,88,0,85,0,81,0,0,0,76,0,0,0],[83,0,80,0,76,0,0,0,80,0,83,0,0,0,0,0]],"lh":["x.......x.......","x.....x........."]}]
        """)
    static let categories:[Category] = decode("""
        [{"id":"kit","t":"Драмкит","items":[{"id":0,"n":"808","d":"Глубокая бочка, цифровой хлопок","kit":{"kf0":150,"kf1":42,"kd":0.34,"sf":185,"sd":0.18,"hf":7500,"hd":1,"cf":1500,"sv":1}},{"id":1,"n":"Акустика","d":"Живая установка","kit":{"kf0":120,"kf1":55,"kd":0.22,"sf":220,"sd":0.24,"hf":6500,"hd":1.5,"cf":1900,"sv":1.1,"ac":1}},{"id":2,"n":"Лоу-фай","d":"Тёмные, пыльные удары","kit":{"kf0":95,"kf1":50,"kd":0.28,"sf":170,"sd":0.15,"hf":4200,"hd":1.3,"cf":1100,"sv":0.9,"lp":3800}},{"id":3,"n":"Трэп","d":"Длинная бочка, острые хэты","kit":{"kf0":180,"kf1":34,"kd":0.65,"sf":200,"sd":0.12,"hf":9500,"hd":0.75,"cf":1700,"sv":1}},{"id":4,"n":"Хаус","d":"Плотный клубный","kit":{"kf0":140,"kf1":48,"kd":0.3,"sf":200,"sd":0.16,"hf":8500,"hd":1.1,"cf":2000,"sv":1}},{"id":5,"n":"Рок","d":"Тяжёлый снейр и тарелки","kit":{"kf0":130,"kf1":60,"kd":0.2,"sf":240,"sd":0.32,"hf":6000,"hd":1.7,"cf":2200,"sv":1.35,"ac":1}},{"id":6,"n":"Электро","d":"Сухие короткие удары","kit":{"kf0":200,"kf1":50,"kd":0.15,"sf":260,"sd":0.1,"hf":10000,"hd":0.7,"cf":2500,"sv":0.9}},{"id":7,"n":"909","d":"Классика танцпола","kit":{"kf0":165,"kf1":46,"kd":0.4,"sf":210,"sd":0.2,"hf":9000,"hd":1.2,"cf":2100,"sv":1.1}}]},{"id":"kick","t":"Кик","items":[{"id":0,"n":"Четыре на пол","d":"Бочка в каждую долю","p":["x...x...x...x..."]},{"id":1,"n":"Трэп","d":"Редкая бочка и синкопа","p":["x.........x.....","x......x..x..x.."]},{"id":2,"n":"Джерк","d":"Подпрыгивающий","p":["x..x......x.x..."]},{"id":3,"n":"Бумбап","d":"Классика 90-х","p":["x.....x...x....."]},{"id":4,"n":"Синкопа","d":"Танцевальная","p":["x..x..x...x..x.."]}]},{"id":"snare","t":"Снейр","items":[{"id":0,"n":"Обычный","d":"На 2 и 4 долю","p":["....x.......x..."]},{"id":1,"n":"Полтемпа","d":"Одна опора","p":["........x......."]},{"id":2,"n":"Призрачный","d":"С тихими ударами","p":["....x..g....x..g","....x.g.....x.g."]},{"id":3,"n":"Ролл","d":"Дробь в конце такта","p":["....x.......x.xx","....x.......xxxx"]},{"id":4,"n":"Рок","d":"Тяжёлый на 2 и 4","p":["....X.......X..."]}]},{"id":"crash","t":"Краш","items":[{"id":0,"n":"Начало такта","d":"Тарелка на первую долю","p":["x...............","x..............."]},{"id":1,"n":"Раз в два такта","d":"Редкий акцент","p":["x...............","................"]},{"id":2,"n":"Перед переходом","d":"Удар на последней доле","p":["............x...","x...........x..."]}]},{"id":"clap","t":"Клэпы","items":[{"id":0,"n":"Обычный","d":"Хлопок на 2 и 4 долю","p":["....x.......x..."]},{"id":1,"n":"Джерк","d":"Сдвинутый хлопок","p":["....x.....x.....","....x......x.x.."]},{"id":2,"n":"Трэп","d":"Полтемпа, одна опора","p":["........x.......","........x.....x."]},{"id":3,"n":"Двойной","d":"Рубленый двойной удар","p":["....x.x.....x...","....x.......x.x."]},{"id":4,"n":"Шаффл","d":"С призрачными хлопками","p":["....x..g....x...","....x.....g.x..g"]}]},{"id":"hat","t":"Хай-хэты","items":[{"id":0,"n":"Ровные","d":"Восьмые","p":["x.x.x.x.x.x.x.x."]},{"id":1,"n":"Шестнадцатые","d":"С акцентами","p":["XxxxXxxxXxxxXxxx"]},{"id":2,"n":"Трэп-роллы","d":"Быстрые дроби в конце","p":["x.x.x.x.x.x.xxxx","x.x.x.x.x.xxxxxx"]},{"id":3,"n":"Открытый офбит","d":"Открытый хэт между ударами","p":["x.o.x.o.x.o.x.o."]},{"id":4,"n":"Свинг","d":"Прыгающий ритм","p":["x..xx..xx..xx..x"]}]},{"id":"bass","t":"Басы","items":[{"id":0,"n":"Рис-бас","d":"Тягучий гудящий","p":["x.......x.......","x.......x.....x."],"voice":"reese"},{"id":1,"n":"808","d":"Мягкий с глайдом","p":["x.....x...x....."],"voice":"b808"},{"id":2,"n":"808 дисторшн","d":"Грязный и тяжёлый","p":["x..x....x.x.....","x..x....x...x.x."],"voice":"dist"},{"id":3,"n":"Саб","d":"Чистый синус","p":["x.......x.x....."],"voice":"sub"},{"id":4,"n":"Щипок","d":"Пилообразный, рубленый","p":["x.x...x.x.x...x.","x.x...x.x...x.x."],"voice":"pluck"}]},{"id":"mel","t":"Мелодия","items":[{"id":0,"n":"Пианино","d":"Мягкие ноты","p":["5...3...2...3...","5...3...7...5...","8...5...3...2...","3...2...0...2..."],"voice":"piano"},{"id":1,"n":"Синт-плак","d":"Короткий щипок","p":["5.3.5.7.5.3.2.3.","5.3.5.8.7.5.3.2.","8.7.5.7.8.7.5.3.","5.3.2.3.5.3.2.0."],"voice":"pluck"},{"id":2,"n":"Колокольчики","d":"Звонкие и высокие","p":["....8.......7...","5...........3...","....9.......8...","7...5..........."],"voice":"bell"},{"id":3,"n":"Арфа","d":"Бегущие арпеджио","p":["0.2.3.5.3.2.0.2.","2.3.5.7.5.3.2.3.","3.5.7.8.7.5.3.5.","2.3.2.0.2.3.5.3."],"voice":"harp"},{"id":4,"n":"Квадрат","d":"8-бит лид","p":["5.5.7.5.3.3.2.3.","5.5.8.7.5.3.2.0.","7.7.8.7.5.5.3.5.","3.5.3.2.0.0.2.3."],"voice":"sq"},{"id":5,"n":"Рояль","d":"Полный, с долгим звуком","p":["5...3...2...0...","5...7...8...5...","8...7...5...3...","3...5...3...2..."],"voice":"grand"},{"id":6,"n":"Лоу-фай пианино","d":"Тёплое, чуть расстроенное","p":["3...5...7.5.3...","5...3...2...3.2.","7...8...7.5.3...","2...3...5.3.2..."],"voice":"lofi"},{"id":7,"n":"Электропиано","d":"Мягкий звон, как Rhodes","p":["5..3..2.0..2..3.","7..5..3.5..7..8.","3..5..7.8..7..5.","2..0..2.3..5..3."],"voice":"epiano"},{"id":8,"n":"Шкатулка","d":"Хрупкие высокие ноты","p":["8.7.5.7.8.7.5.3.","5.7.8.9.8.7.5.7.","9.8.7.8.5.7.8.5.","7.5.3.5.7.5.3.2."],"voice":"musicbox"},{"id":9,"n":"Маримба","d":"Деревянные удары","p":["5.3.5.3.2.3.5.7.","3.5.7.5.3.2.0.2.","7.5.7.8.7.5.3.5.","2.3.5.3.2.0.2.3."],"voice":"marimba"},{"id":10,"n":"Вибрафон","d":"Металлические, с отзвуком","p":["5...7...8...7...","3...5...7...5...","8...9...8...7...","5...3...5...2..."],"voice":"vibes"},{"id":11,"n":"Калимба","d":"Африканское пианино","p":["5.7.8.7.5.3.5.7.","3.5.3.2.3.5.7.5.","8.7.5.7.8.9.8.7.","2.3.5.3.2.0.2.3."],"voice":"kalimba"},{"id":12,"n":"Флейта","d":"Дыхание и плавные ноты","p":["5.......7.......","8...7...5.......","3...5...7...8...","7.......5...3..."],"voice":"flute"}]},{"id":"pad","t":"Пады","items":[{"id":0,"n":"Тёплый","d":"Мягкий аналоговый","voice":"warm"},{"id":1,"n":"Стеклянный","d":"Холодный и воздушный","voice":"glass"},{"id":2,"n":"Вокал «Аа»","d":"Женский хор на гласной","voice":"aa"},{"id":3,"n":"Хор «Оо»","d":"Глубокий мужской хор","voice":"oo"},{"id":4,"n":"Тёмный дрон","d":"Низкий с шумом","voice":"dark"},{"id":5,"n":"Струнные","d":"Живой оркестровый ансамбль","voice":"str"},{"id":6,"n":"Орган","d":"Церковный, плавный","voice":"org"},{"id":7,"n":"Свип","d":"Открывающийся фильтр","voice":"swp"},{"id":8,"n":"Мерцающий","d":"Высокие, как звёздный блеск","voice":"shm"},{"id":9,"n":"Воздушный","d":"С лёгким дыханием","voice":"air"}]}]
        """)
    private static func decode<T:Decodable>(_ s:String)->T {
        do{return try JSONDecoder().decode(T.self,from:Data(s.utf8))}
        catch{preconditionFailure("Invalid bundled music preset: \(error)")}
    }
    static var names:[String] {ambientNames+presets.map(\.name)}
    enum Wave:String {case sine,triangle,sawtooth,square,kick,snare,hat,clap,noise}
    struct Note {
        var start,duration,frequency,volume,attack:Double
        var wave:Wave
        var decay:Bool
        var pan:Double
    }
    struct Sequence {
        var length:Double
        var notes:[Note]=[]
        mutating func note(_ t:Double,_ midi:Int,_ d:Double,_ vol:Double,wave:Wave = .triangle,attack:Double=0.4,decay:Bool=false,pan:Double=0) {
            tone(t,440*pow(2,Double(midi-69)/12),d,vol,wave:wave,attack:attack,decay:decay,pan:pan)
        }
        mutating func tone(_ t:Double,_ hz:Double,_ d:Double,_ vol:Double,wave:Wave = .sine,attack:Double=0.01,decay:Bool=true,pan:Double=0) {
            notes.append(Note(start:t,duration:d,frequency:hz,volume:vol,attack:attack,wave:wave,decay:decay,pan:pan))
        }
        mutating func lead(_ t:Double,_ m:Int,_ voice:String,_ step:Double,_ volume:Double=0.065) {
            switch voice {
            case "bell","vibes","musicbox","kalimba":
                note(t,m,3,volume,wave:.sine,attack:0.004,decay:true)
                tone(t,440*pow(2,Double(m-69)/12)*2.76,1.2,volume*0.25)
            case "piano","grand","lofi","epiano":
                note(t,m,4.5,volume*1.6,attack:0.005,decay:true)
                note(t,m+12,2.2,volume*0.45,wave:.sine,attack:0.004,decay:true)
            case "harp","marimba":note(t,m,1.4,volume*1.4,attack:0.004,decay:true)
            case "sq":note(t,m,step*1.6,volume*0.6,wave:.square,attack:0.01,decay:true)
            case "flute":note(t,m,step*4,volume,wave:.sine,attack:0.2,decay:false)
            default:note(t,m,1.1,volume,wave:.sawtooth,attack:0.004,decay:true)
            }
        }
        mutating func bass(_ t:Double,_ m:Int,_ voice:String,_ d:Double) {
            switch voice {
            case "reese":
                note(t,m,d,0.14,wave:.sawtooth,attack:0.02)
                note(t,m-12,d,0.16,wave:.sine,attack:0.02)
            case "pluck","dist":note(t,m,d,0.17,wave:.sawtooth,attack:0.006,decay:true)
            default:note(t,m,d,0.24,wave:.sine,attack:0.02,decay:true)
            }
        }
        mutating func drum(_ t:Double,_ kind:String,_ symbol:Character,kit:[String:Double]=[:]) {
            let v=symbol=="X" ? 1.25:symbol=="g" ? 0.4:1
            switch kind {
            case "kick":tone(t,kit["kf0"] ?? 140,kit["kd"] ?? 0.38,0.38*v,wave:.kick)
            case "snare":tone(t,kit["sf"] ?? 220,kit["sd"] ?? 0.22,0.18*v,wave:.snare)
            case "clap":tone(t,1500,0.2,0.15*v,wave:.clap)
            case "crash":tone(t,6500,0.9,0.11*v,wave:.hat)
            default:tone(t,kit["hf"] ?? 7500,symbol=="o" ? 0.2:0.035,0.07*v,wave:.hat)
            }
        }
    }
    static func symbol(_ patterns:[String]?,bar:Int,step:Int)->Character? {
        guard let patterns,!patterns.isEmpty else{return nil}
        let p=Array(patterns[bar%patterns.count])
        guard step<p.count,p[step] != "." else{return nil}
        return p[step]
    }
    static func score(_ index:Int)->Sequence {
        if index<6{return ambient(max(0,index))}
        let cf=presets[min(presets.count-1,index-6)]
        let dt=60/cf.bpm/4
        var seq=Sequence(length:64*dt)
        let arp=cf.ar ?? [0,1,2,3,2,1,3,2]
        for i in 0..<64 {
            let bar=i/16,s=i%16,t=Double(i)*dt,ch=cf.ch[bar]
            for (id,pattern) in [("kick",cf.k),(cf.clap==true ? "clap":"snare",cf.s),("hat",cf.h),("hat",cf.sh)] {
                if let symbol=symbol(pattern,bar:bar,step:s){seq.drum(t,id,symbol)}
            }
            if let b=symbol(cf.b,bar:bar,step:s){seq.bass(t,cf.root[bar]-12+(b=="5" ? 7:0),cf.bass ?? "slide",dt*(cf.bd ?? 5))}
            if let m=cf.mel {
                let n=m[bar%m.count][s];if n>0{seq.lead(t,n,cf.voice ?? "pluck",dt)}
            } else if cf.arp != false {
                let k=cf.arpStep ?? 2
                if s%k==0 {seq.lead(t,ch[arp[(s/k)%arp.count]%ch.count],cf.voice ?? "pluck",dt,0.05)}
            }
            if symbol(cf.lh,bar:bar,step:s) != nil {
                seq.lead(t,ch[0]-12,cf.voice ?? "piano",dt,0.05)
                seq.lead(t+0.01,ch[2]-12,cf.voice ?? "piano",dt,0.04)
            }
            if symbol(cf.stab,bar:bar,step:s) != nil {
                for m in ch {seq.note(t,m,dt*2.2,0.035,wave:.sawtooth,attack:0.005,decay:true)}
            }
            if cf.pad==true && s==0 && bar%2==0 {
                for (j,m) in ch.enumerated(){seq.note(t+Double(j)*0.2,m-12,dt*30,0.03)}
            }
        }
        return seq
    }
    static func ambient(_ index:Int)->Sequence {
        let intervals:[Double]=[10,9,12,12,12,12]
        let interval=intervals[index]
        var seq=Sequence(length:interval*4),rng=SceneRandom(state:UInt32(200+index))
        let chords:[[[Int]]]=[
            [[50,57,60,64,65],[46,53,57,62,65],[43,50,58,62,65],[45,52,55,60,64]],
            [[50,57,61,66],[43,50,59,62],[47,54,59,64],[45,52,57,61]],
            [[38,45,50]],[[33,45],[36,48],[38,50],[40,52]],
            [[45,52,57,60],[41,48,53,57],[48,55,60,64],[43,50,55,59]],
            [[40,47,52,55,59]]
        ]
        let scales=[[74,77,79,81,84,86],[62,64,66,67,69,71,73,74,76,78],[74,81,86,88,93,98],[33,36,38,40,43],[57,60,62,64,67,69,72,74,76,79],[64,67,71,74,76,79,83]]
        if index==2 || index==3 {
            if index==2 {for (m,v) in [(38,0.10),(45,0.07),(50,0.05)] {seq.note(0,m,seq.length,v)}}
            else {seq.tone(0,55,seq.length,0.14,attack:0.1,decay:false);seq.tone(0,82.4,seq.length,0.06,attack:0.1,decay:false)}
        }
        for i in 0..<4 where index != 2 {
            let ch=chords[index][i%chords[index].count],t=Double(i)*interval
            for (j,m) in ch.enumerated(){seq.note(t+Double(j)*0.35,m,index==1 ? 12:14,0.045,pan:Double(j%3-1)*0.5)}
            if index<2 {seq.note(t,ch[0]-12,13,0.1)}
        }
        let gap:[[Double]]=[[3,8],[0.7,2.2],[1.8,3.5],[9,15],[1.8,4.2],[0.31,0.31]]
        var t=0.0
        while t<seq.length {
            let sc=scales[index],m=sc[min(sc.count-1,Int(rng.next()*Double(sc.count)))]
            if index != 5 || rng.next()<0.55 {
                seq.note(t,m,index==2 ? 9:index==5 ? 1.6:5,index==2 ? 0.025:0.05,
                         wave:.sine,attack:index==2 ? 0.45:0.006,decay:index != 2,pan:rng.next()*1.4-0.7)
            }
            t += gap[index][0]+rng.next()*(gap[index][1]-gap[index][0])
        }
        if index==5 {
            for t in stride(from:0.0,to:seq.length,by:1.25){seq.tone(t,70,0.6,0.16,wave:.kick)}
        }
        return seq
    }

    static func custom(bpm:Double,key:Int,selections:[String:Int],grids:[String:String])->Sequence {
        let dt=60/max(40,min(220,bpm))/4
        var seq=Sequence(length:64*dt)
        let root=[0,-4,3,-2],chords=[[0,3,7,10],[-4,0,3,7],[3,7,10,14],[-2,2,5,10]]
        let scale=[0,3,5,7,10,12,15,17,19,22]
        func item(_ id:String)->Category.Item? {
            guard let c=categories.first(where:{$0.id==id}),let n=selections[id],c.items.indices.contains(n) else{return nil}
            return c.items[n]
        }
        let kit=item("kit")?.kit ?? [:]
        for i in 0..<64 {
            let bar=i/16,s=i%16,t=Double(i)*dt
            for id in ["kick","snare","crash","clap","hat","bass","mel"] {
                guard let preset=item(id) else{continue}
                let custom=grids[id].flatMap {v -> Character? in let a=Array(v);return i<a.count ? a[i]:nil}
                guard let c=custom ?? symbol(preset.p,bar:bar,step:s),c != "." else{continue}
                if id=="mel",let n=c.wholeNumberValue,n<scale.count {seq.lead(t,key+12+scale[n],preset.voice ?? "piano",dt)}
                else if id=="bass"{seq.bass(t,key-12+root[bar],preset.voice ?? "sub",dt*4)}
                else if id != "mel" {seq.drum(t,id,c,kit:kit)}
            }
            if s==0,let pad=item("pad") {
                let wave:Wave=["glass","shm","air"].contains(pad.voice ?? "") ? .sine:.triangle
                for m in chords[bar] {seq.note(t,key+m,dt*18,0.045,wave:wave)}
            }
        }
        return seq
    }

    // Bounded offline synthesis. Native AVAudioPlayer loops this PCM WAV.
    // Timbres, echo and filtering are approximations to the Web Audio graph.
    static func wav(_ sequence:Sequence,sampleRate:Int=22050)->Data {
        let n=max(1,Int(sequence.length*Double(sampleRate)))
        var l=[Float](repeating:0,count:n),r=l,rng=SceneRandom(state:487)
        let rate=Double(sampleRate),twoPi=2*Double.pi
        for note in sequence.notes {
            if Task.isCancelled {return Data()}
            let frames=max(1,Int(note.duration*rate)),start=Int(note.start*rate)
            let attack=max(0.003,note.duration*note.attack)
            let gains=(Float(sqrt((1-note.pan)*0.5)*note.volume),Float(sqrt((1+note.pan)*0.5)*note.volume))
            var phase=0.0,previous=0.0
            for i in 0..<frames {
                let t=Double(i)/rate
                let envelope=t<attack ? t/attack:note.decay ? exp(-6*(t-attack)/max(0.001,note.duration-attack)):max(0,1-(t-attack)/max(0.001,note.duration-attack))
                let fade=min(1,Double(frames-i)/max(1,rate*0.008))
                let hz=note.wave == .kick ? 42+(note.frequency-42)*exp(-t*18):note.frequency
                phase += twoPi*hz/rate
                if phase>twoPi{phase -= twoPi}
                let x:Double
                switch note.wave {
                case .sine,.kick:x=sin(phase)
                case .triangle:x=2/Double.pi*asin(sin(phase))
                case .sawtooth:x=(sin(phase)+0.35*sin(2*phase)+0.18*sin(3*phase))/1.53
                case .square:x=(sin(phase)+sin(3*phase)/3+sin(5*phase)/5)/1.5
                case .noise,.hat,.snare,.clap:
                    let v=rng.next()*2-1
                    let h=v-previous;previous=v
                    x=note.wave == .snare ? 0.7*h+0.3*sin(phase):0.65*h
                }
                let v=Float(x*envelope*fade),j=(start+i)%n
                l[j]+=v*gains.0;r[j]+=v*gains.1
            }
        }
        // Three circular echo taps preserve seamless looping.
        let dryL=l,dryR=r
        for (k,gain) in [(1,Float(0.22)),(2,Float(0.11)),(3,Float(0.055))] {
            let d=Int(0.62*rate*Double(k))%n
            for i in 0..<n {let j=(i+n-d)%n;l[i]+=gain*dryR[j];r[i]+=gain*dryL[j]}
        }
        var data=Data()
        func ascii(_ s:String){data.append(contentsOf:s.utf8)}
        func u32(_ v:UInt32){var x=v.littleEndian;withUnsafeBytes(of:&x){data.append(contentsOf:$0)}}
        func u16(_ v:UInt16){var x=v.littleEndian;withUnsafeBytes(of:&x){data.append(contentsOf:$0)}}
        ascii("RIFF");u32(UInt32(36+n*4));ascii("WAVEfmt ");u32(16);u16(1);u16(2);u32(UInt32(sampleRate));u32(UInt32(sampleRate*4));u16(4);u16(16);ascii("data");u32(UInt32(n*4))
        for i in 0..<n {
            u16(UInt16(bitPattern:Int16(tanh(l[i]*0.85)*32760)))
            u16(UInt16(bitPattern:Int16(tanh(r[i]*0.85)*32760)))
        }
        return data
    }
}
