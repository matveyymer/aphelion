# High-resolution terrain and surface maps

Aphelion loads detailed color maps on demand when the selected body is large on screen. The existing images in `www/tex/` remain available offline. For development and offline packaging, same-origin files in `www/tex/hi/` take priority over the online sources. Use `<body>.jpg` or `earth-16k.jpg` for the 16K Earth override.

- **Mercury, Venus surface, Earth, Moon, Mars, Jupiter, Saturn and Sun** — Solar System Scope, [Solar Textures](https://www.solarsystemscope.com/textures/), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The app requests the [Wikimedia Commons copies](https://commons.wikimedia.org/wiki/Category:Solar_System_Scope). The source maps are either 8192 × 4096 or 4096 × 2048. Jupiter, Saturn and Sun have 4096 × 2048 originals in this set despite the `8k` filenames. Aphelion may downsample them for device compatibility.
- **Earth, 16K mode** — NASA Earth Observatory, Reto Stöckli, [Blue Marble: Next Generation, July 2004, topography and bathymetry](https://science.nasa.gov/earth/earth-observatory/blue-marble-next-generation/base-topography-bathymetry/). Aphelion downsamples the 21600 × 10800 JPEG to 16384 × 8192 on supported desktop configurations.

The higher-resolution Earth map is the daytime color layer. The local cloud and night-light layers are used alongside it.
