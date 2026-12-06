# Bundled maps and models

The source URL and original file URL for each 3D model are recorded in [the model catalog](../models/sources.json). The Voyager GLB is the original NASA file, including its embedded materials. The map preview is an orthographic render of that file spanning 32 metres. The interactive viewer uses the GLB itself. Other NASA GLBs retain their meshes, UVs and materials, with embedded images resized to a maximum dimension of 1536 pixels. The shape of comet 67P was converted from the Rosetta OSIRIS plate model hosted by NASA NAIF, with vertex positions converted from kilometres to metres.

- The maps of Ceres, Pluto, Proxima b and selected moons of the Solar System use the equirectangular color textures from the corresponding NASA models. Proxima b, 55 Cancri e and distant dwarf planet models include artistic interpretations. The gas giants' appearances represent a particular model or epoch.
- The TRAPPIST-1 b–h maps use the 2018 artist concepts by NASA/JPL-Caltech/R. Hurt and T. Pyle (IPAC), resampled for mobile displays. [Caltech archive](https://caltech.app.box.com/s/a9kd2sxhirx59vds2dlx95f5rlmnhsec) · [Original credits](../models/TRAPPIST-credits.txt)
- The bundled high-resolution maps of Mercury, Venus, Earth, the Moon, Mars, Jupiter, Saturn and the Sun come from Solar System Scope. The maps are distributed under CC BY 4.0. [Solar Textures](https://www.solarsystemscope.com/textures/) · [License](https://creativecommons.org/licenses/by/4.0/)
- The 16K Earth daytime layer was resized from the July 2004 Blue Marble topography and bathymetry map, credited to NASA Earth Observatory and Reto Stöckli. [Blue Marble](https://science.nasa.gov/earth/earth-observatory/blue-marble-next-generation/base-topography-bathymetry/)
- The offline GLB viewer is Google's model-viewer v4.0.0. [Project](https://github.com/google/model-viewer) · [License](../vendor/LICENSE-model-viewer)

The mobile builds package the files in www. When replacing media, run `node tools/index-media.mjs` to regenerate the SHA-256 index in the OTA HTML. Existing installations can verify and restore the corresponding files from the app's media settings.
