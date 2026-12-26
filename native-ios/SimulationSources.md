# Aphelion simulation assumptions

These scenes use different physical approximations and visual scales. None is a catalogue of resolved particles or a full predictive calculation. Color and brightness in the app are display choices.

| Scene | What is grounded in physics | What is illustrative |
|---|---|---|
| Milky Way | Barred stellar disk, two dominant stellar arms with weaker incomplete structure, diffuse disk, dust extinction and differential rotation. The historical Sun marker and its approximate orbital time are larger than scale. | Front-on optical color cannot be measured as a single exterior photograph from our position inside the galaxy. Cream-white old stars, blue young associations and faint warm nebulae are a rendering palette, informed by stellar populations and the estimated integrated color. The Sgr A* reticle marks position only; no accretion structure is resolved on this scale. |
| Black hole | Numerical Kerr null curves in the Kerr option; the comparison Schwarzschild path remains an approximation. Thin-disk brightness has a simple inner boundary and radial profile. | Disk light, temperature palette and turbulence do not model an individual object and are not a fit to Sagittarius A* or an EHT image. |
| Big Bang | The order of cosmological milestones follows standard expansion history, with recombination before dark ages and stars/galaxies later. | Time is compressed nonlinearly. The opening glow is a scene transition, not an explosion inside a room. Recombination colors and the sky pattern represent a visual model, not CMB pixels or a solved cosmological simulation. |
| Galaxy collision | Test-star trajectories in an approximate two-centre gravity and drag model; tidal highlights are tied to differential acceleration. | This is not a self-gravitating N-body galaxy, hydrodynamic collision, or simulation of the actual Antennae encounter. Remnant size, colors and brightness are schematic. |
| Solar System formation | Central mass and differential orbital rates organize the model's gas/dust and planetesimal motion. | Dust streams and gaps are illustrative. A gap does not necessarily mean a planet. This is not a reconstruction of the actual early Solar System. |

Primary references:

- [NASA/JPL Spitzer Milky Way artist's concept](https://science.nasa.gov/photojournal/our-milky-way-gets-a-makeover-artist-concept/), [NASA Chandra outer arm constraints](https://science.nasa.gov/missions/chandra/nasas-chandra-examines-milky-way-at-arms-length/), [Licquia, Newman and Brinchmann integrated optical photometry](https://arxiv.org/abs/1508.04446).
- [Event Horizon Telescope Collaboration, the shadow of Sgr A*](https://eventhorizontelescope.org/publications/first-sagittarius-event-horizon-telescope-results-i-shadow-supermassive-black-hole).
- [NASA Webb early universe](https://science.nasa.gov/mission/webb/early-universe/), [NASA Hubble Antennae galaxies](https://science.nasa.gov/asset/hubble/antennae-galaxies/), [Toomre & Toomre tidal bridges and tails](https://www.giss.nasa.gov/pubs/abs/to03000u.html), and [NASA protoplanetary disks](https://science.nasa.gov/exoplanets/resources/life-and-death/chapter-2/).

For the black-hole display, procedurally sheared emissivity varies the disk’s filament contrast without changing the ray paths or thin-disk radial flux. Edge-directed reconstruction uses cached ray hit classes and local disk contrast; it never adds light outside the local ray samples. The shoulder compresses highlights while keeping more hue contrast. No extra photon ring, shadow glow, or measured object-specific image is introduced.
