import Foundation

/// Read what is inside this installed app, not the latest build on GitHub.
struct InstalledAppVersion {
    let version: String
    let build: String
    let commit: String?

    // The bundle uses Apple's required three-component format. Aphelion's
    // public version series is a single integer when minor and patch are zero.
    var displayVersion: String {
        let fields = version.split(separator:".",omittingEmptySubsequences:false)
        guard fields.count == 3, fields[1] == "0", fields[2] == "0",
              let number = Int(fields[0]), number >= 0 else { return version }
        return String(number)
    }

    init(bundle: Bundle = .main) {
        version = (bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "—"
        build = (bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String) ?? "—"
        let value = (bundle.object(forInfoDictionaryKey: "AphelionSourceCommit") as? String) ?? ""
        commit = value.utf8.count == 40 && value.utf8.allSatisfy {
            (48...57).contains($0) || (97...102).contains($0)
        } ? String(value.prefix(8)) : nil
    }
}
