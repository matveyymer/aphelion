# Procedural surfaces

The catalog supplies identity, existing size and thermal/spectral priors. Stable, independent per-object seeds choose a material family and separate controls for its scale, contrast, and relief. The resulting appearance is illustration only: no new geological, weather, compositional, or astrophysical measurements are inferred. Rendering values never enter the physics model.

- Solid bodies use distinct landform fields: plains, impact basins, strata, scarps, dunes, smooth frost fields, ice plates, and crevasses. Larger profiles are legible at intermediate zoom; fine detail fades when it no longer fits a pixel.
- Envelope models differ in band spacing, shear, opacity, latitude structure, texture, and storms. Hot envelopes and young self-luminous giants retain different base models. Unknown rocky atmospheres are not assigned clouds or haze.
- Ordinary stars use spectral color and different photosphere patterns. White dwarfs retain smooth disks; pulsars and neutron stars keep their own rendering and beaming models. Comet nuclei distinguish lobe shape, dust terraces, pits, and exposed patches; no synthetic observed tail is claimed.
- Real albedo and measured relief maps keep precedence; procedural fill is restricted to previously marked gaps or fallback. Jupiter/Saturn/ice giant measured maps, Io's atlas, and Saturn’s ring measurements are not replaced. Spacecraft, telescopes and meteor markers are not rendered as invented planets.

Visual checks on iPhone: compare two warm rocky exoplanets, a cold rocky candidate, a sub-Neptune, a hot Jupiter, two non-atlas icy moons, 67P and Halley, a solar analogue and a cool star. Verify shadows and source attribution, smooth zoom, no seam at rotation wrap, AR and regular map readability, and frame time in identical views before/after.
