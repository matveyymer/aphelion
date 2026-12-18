import Foundation

enum AphelionEasterEgg:String,CaseIterable,Identifiable {
    case voyager, transit, pulsar
    var id:String {rawValue}

    static func match(_ code:String)->Self? {
        switch code.trimmingCharacters(in:.whitespacesAndNewlines).uppercased() {
        case "VOYAGER","ВОЯДЖЕР": return .voyager
        case "TRANSIT","EUROPA","ТРАНЗИТ","ЕВРОПА": return .transit
        case "PULSAR","ПУЛЬСАР": return .pulsar
        default: return nil
        }
    }
}
