# Aphelion Native — Swift/Xcode port (incomplete)

Source baseline: v205, e7e637b0f9c7148ced7978323415f26f1a48655b.
Separate iOS bundle and branch; no WebView or runtime JavaScript.

## Implemented in source
- Original 218-object catalog exported from the v205 source into static JSON (names, object types, initial orbital elements, rotation periods, masses, descriptions).
- Double-precision N-body Yoshida/RK4, 1PN, adaptive stepping, J2 and external differential acceleration.
- Planetary DE440s state vectors, Standish fallback, Moon Chebyshev reader, Horizons spacecraft interpolation.
- Solar N-body with dwarf planets and massless bodies, stellar subsystem including Alpha Centauri barycentre, binary Alpha Centauri local orbit, satellites/exoplanet local systems.
- SwiftUI map with search, object focus, pan/zoom, top/side camera, approximate planetary orbit paths, object cards and physics toggles.
- Kerr parameters and numerical geodesics core, initial Metal ray renderer for Kerr and approximate Schwarzschild with interactive camera.
- Axial precession/Cassini model, host-star illumination, initial Metal textured-sphere detail renderer and pulsar shader using the catalogued periods. Textures copied from original offline resources by CI.

- Live osculating orbital paths from integrated positions and velocities, plus native mathematical self-check screen with measured numerical results (subset of v205).

- Big Bang and Milky Way analytic simulations ported from v205 to Swift with Metal particle rendering. Original postprocessing and exact visual parity remain incomplete.

- Galaxy collision and solar formation models now implemented in Swift with Metal point rendering. Galaxy CPU reference uses 16,000 stars (original mobile GPU uses up to 72,000); formation uses 12,000 grains. Physics equations follow v205 but scheduling, numerical precision, particle counts and rendering differ. All five simulation entries are connected.

- v205 atmosphere parameters, projected flattening and elongation, approximate per-pixel finite stellar disk occultation (up to four spherical blockers), Saturn ring shadow, and original 452-entry NASA eclipse timestamp calendar. Multiple overlapping blockers and atmospheric radiative transfer are approximated; the rest of the astronomy calendar is not yet ported.

- Original three periodic Sun–Earth halo orbit tables, massless L1/L2 spacecraft, 20-day finite-difference station-keeping, seven-day Horizons boundary blending, common planetary/minor-body DE440s initialization epoch. Halo orbits initialize at the requested epoch; station-keeping is modeled, not telemetry. Stellar tides during the initial integration use a frozen initial field.

- Native music tab: 16 original track names, extracted beat patterns and notes, original builder categories and presets, editable 64-step grid, WAV synthesis, native file import, looping/pause/volume. Timbres and ambient schedules are approximations; native output is a repeated synthesized sequence rather than the original continuous stochastic Web Audio graph.

- Native launch animation with particle title, Reduce Motion support, and persistent physics/intro preferences. SwiftUI appearance is intentionally different from v205.

- Native release update checker using GitHub releases tagged native-N, installed build numbering from Actions, optional explicit workflow_dispatch publication of unsigned IPA. Automatic checking is available; automatic signing/installing native code is not implemented and requires the user's sideloading mechanism.

## Important remaining gaps
- Cross-language numerical parity and device performance have not yet been established. Halo station-keeping convergence, time-varying stellar tides during initialization and spacecraft boundary behavior require additional validation. Remaining spin/texture orientation parity needs work. Asteroid/Kuiper test particles (4050) now use the original seeded population and leapfrog with planetary perturbations; the Oort cloud is an illustrative fixed population (6500).
- Full original procedural rendering and visual parity (initial shared Metal map renderer implemented), full eclipse/ring/atmosphere visual parity, artistic pulsar cloud, GPU galaxy integrator, original simulation effects and performance parity, full mathematical accuracy checks, localization, exact music synthesis parity, signed update distribution, accessibility and platform-specific behavior remain incomplete.
- Native SwiftUI design intentionally retained rather than replicating HTML layout. Catalog coverage does not equal full feature or physics parity. This target must not replace the current app until validated.
- Build unsigned IPA via native-swift branch workflow, install using a suitable signing tool.

On macOS: swift test --package-path native-ios; cd native-ios && xcodegen generate; open AphelionNative.xcodeproj.
