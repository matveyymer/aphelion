# Aphelion Native — Swift/Xcode prototype

Source baseline: v205, e7e637b0f9c7148ced7978323415f26f1a48655b.

This is a separate native iOS target, not a replacement for the existing app.
No WebView, JavaScript or Capacitor in this target. Native SwiftUI map and
Double-precision SIMD3 numerical core. Uses the existing bundled DE440s
state vectors, not a new independent ephemeris dataset.

Ported: Sun, eight planetary system barycentres and Pluto system;
Yoshida fourth-order Newtonian integration, RK4 for 1PN, adaptive stepping,
J2 and external tidal acceleration functions, UTC/TAI/TT/TDB conversion.
The J2 and tide functions are not yet wired to satellite subsystems.
Map uses actual simulated positions at current time, symbol sizes are illustrative.

Not yet ported: Standish fallback, satellites and local subsystem wiring,
spacecraft, dwarf planets other than Pluto, nearby stars/exoplanets,
rotation/orientation, textures and Metal rendering, Kerr ray tracing,
pulsars, simulation screens, accuracy UI, audio, OTA and accessibility parity.
The prototype refuses missing/out-of-range ephemerides rather than silently
showing invented positions. Numerical parity with the web implementation
still requires cross-language regression tests.

macOS: run xcodegen generate --spec native-ios/project.yml, open the
generated project. Run swift test --package-path native-ios for core tests.
The native bundle identifier is separate so both apps may coexist.
