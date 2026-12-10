// APHELION_ALTERNATE_ICONS
// App-local Capacitor 7 plugin. AppIcon alternatives are compiled into this IPA.
@objc(AphelionAppIconPlugin)
public final class AphelionAppIconPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "AphelionAppIconPlugin"
    public let jsName = "AphelionAppIcon"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "getIcon", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "setIcon", returnType: CAPPluginReturnPromise)
    ]
    private let iconNames = ["light": "AphelionLight", "saturn": "AphelionSaturn"]

    private func resolve(_ call: CAPPluginCall, app: UIApplication) {
        let current = app.alternateIconName.flatMap { name in
            self.iconNames.first(where: { $0.value == name })?.key
        } ?? "default"
        call.resolve(["available": app.supportsAlternateIcons, "name": current])
    }

    @objc public func getIcon(_ call: CAPPluginCall) {
        DispatchQueue.main.async { self.resolve(call, app: UIApplication.shared) }
    }

    @objc public func setIcon(_ call: CAPPluginCall) {
        guard let key = call.getString("name"), key == "default" || iconNames[key] != nil else {
            call.reject("Unknown app icon")
            return
        }
        DispatchQueue.main.async {
            let app = UIApplication.shared
            guard app.supportsAlternateIcons else {
                call.reject("Alternate app icons are unavailable")
                return
            }
            let next = self.iconNames[key] // nil resets the primary AppIcon
            if app.alternateIconName == next {
                self.resolve(call, app: app)
                return
            }
            app.setAlternateIconName(next) { error in
                DispatchQueue.main.async {
                    if let error = error { call.reject(error.localizedDescription) }
                    else { self.resolve(call, app: app) }
                }
            }
        }
    }
}

final class AphelionBridgeViewController: CAPBridgeViewController {
    override func capacitorDidLoad() {
        super.capacitorDidLoad()
        bridge?.registerPluginInstance(AphelionAppIconPlugin())
    }
}
