import SafariServices
import SwiftUI

struct MissionMediaSection:View {
    let sources:[MissionMediaLink]
    let open:(MissionMediaLink)->Void

    private var observations:[MissionMediaLink] {sources.filter{$0.kind != .live}}
    private var broadcasts:[MissionMediaLink] {sources.filter{$0.kind == .live}}

    var body:some View {
        if !observations.isEmpty {
            Section {
                ForEach(observations) {source in row(source)}
            } header: {
                Text("mission.media.title")
            } footer: {
                Text("mission.media.publicNote")
            }
        }
        if !broadcasts.isEmpty {
            Section {
                ForEach(broadcasts) {source in row(source)}
            } header: {
                Text("mission.media.broadcasts")
            } footer: {
                Text("mission.media.liveNote")
            }
        }
    }

    private func row(_ source:MissionMediaLink)->some View {
        Button {
            open(source)
        } label: {
            VStack(alignment:.leading,spacing:4) {
                Label(LocalizedStringKey("mission.media."+source.kind.rawValue),systemImage:symbol(source.kind))
                Text(verbatim:source.provider).font(.caption).foregroundStyle(.secondary)
            }.accessibilityElement(children:.combine)
        }
    }

    private func symbol(_ kind:MissionMediaLink.Kind)->String {
        switch kind {
        case .live:return "dot.radiowaves.left.and.right"
        case .gallery:return "photo.on.rectangle"
        case .image:return "photo"
        case .latest:return "clock"
        case .archive:return "archivebox"
        }
    }
}

struct MissionMediaBrowser:UIViewControllerRepresentable {
    let url:URL
    @Environment(\.dismiss) private var dismiss

    final class Coordinator:NSObject,SFSafariViewControllerDelegate {
        let close:()->Void
        init(close:@escaping ()->Void) {self.close=close}
        func safariViewControllerDidFinish(_ controller:SFSafariViewController) {close()}
    }

    func makeCoordinator()->Coordinator {Coordinator(close:{dismiss()})}
    func makeUIViewController(context:Context)->SFSafariViewController {
        let configuration=SFSafariViewController.Configuration()
        configuration.entersReaderIfAvailable=false
        let browser=SFSafariViewController(url:url,configuration:configuration)
        browser.dismissButtonStyle = .done
        browser.delegate=context.coordinator
        return browser
    }
    func updateUIViewController(_ browser:SFSafariViewController,context:Context) {}
}
