# Aphelion Native — Swift/Xcode port (incomplete)

Source baseline: v205, e7e637b0f9c7148ced7978323415f26f1a48655b.
Separate iOS bundle and branch; no WebView or runtime JavaScript.

## Implemented in source
- Original 218-object catalog exported from the v205 source into static JSON (names, object types, initial orbital elements, rotation periods, masses, descriptions).
- Double-precision N-body Yoshida/RK4, 1PN, adaptive stepping, J2 and external differential acceleration.
- Planetary DE440s state vectors, Standish fallback, Moon Chebyshev reader, Horizons spacecraft interpolation.
- Solar N-body with dwarf planets and massless bodies, stellar subsystem including Alpha Centauri barycentre, binary Alpha Centauri local orbit, satellites/exoplanet local systems.
- SwiftUI map with search, object focus, pan/zoom, top/side camera, approximate planetary orbit paths, object cards and physics toggles.
- Kerr parameters and numerical geodesics core.

## Important remaining gaps
- Cross-language numerical parity and device performance have not yet been established. Minor bodies are initialized at the current epoch rather than the planetary DE440 initialization epoch. Stellar tidal acceleration is currently attached after the initial planetary integration. Lagrange station keeping and spacecraft boundary blending remain incomplete. Asteroid/Kuiper particle belts and full axial spin dynamics remain to be ported.
- Original photographic/procedural planet rendering, shadows, rings, Metal GPU renderer, pulsar visuals, Kerr ray-rendering UI, other simulations, full mathematical accuracy checks, original UI, localization, music, OTA, accessibility and platform-specific behavior remain incomplete.
- Catalog coverage does not equal full feature or physics parity. This target must not replace the current app until validated.
- Build unsigned IPA via native-swift branch workflow, install using a suitable signing tool.

On macOS: swift test --package-path native-ios; cd native-ios && xcodegen generate; open AphelionNative.xcodeproj.
