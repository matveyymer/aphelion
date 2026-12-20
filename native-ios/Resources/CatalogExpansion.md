# Catalogue additions — 2026-12-17

| System | Sources and adopted policy |
| --- | --- |
| Gl 725 / Struve 2398 | [NASA Exoplanet Archive](https://exoplanetarchive.ipac.caltech.edu/overview/Gl%20725%20A); [Ould-Elhkim et al. 2026](https://arxiv.org/abs/2601.22815). Gl 725 A has one confirmed planet. A separate B component hosts confirmed B c and candidate B b. B c uses the circular solution without a verified epoch anchor. |
| 55 Cancri | [NASA Exoplanet Archive](https://exoplanetarchive.ipac.caltech.edu/overview/HD75732), Moutou et al. (2026). The two confirmed planets of component B are separate from the five of component A. |
| Alpha Centauri and Proxima | [NASA Exoplanet Archive](https://exoplanetarchive.ipac.caltech.edu/overview/alf%20Cen). Alpha Cen A b and Proxima c are candidates. The older refuted Alpha Cen B b is not added. The plotted A b scenario adopts the nominal Beichman & Sanghi 2025 axis and eccentricity; the period is a model input, not a detection. |

The two newly displayed stellar companions follow their primaries at a
fixed projected separation, not a measured three-dimensional binary
trajectory. Gl 725 B uses the discovery paper's projected separation of
approximately 65 AU. The mass of each component B is used in that star's
local planet model; the new companion position is not added as an
independent coarse stellar force source. An RV minimum mass is not an
observed true mass; unconfirmed candidates have zero gravitational mass.

## Science missions — 2026-12-20

The app displays geometric state vectors in Ecliptic J2000, on the simulation
clock (TDB), not live telemetry. Future positions are predictions. Track-only
probes have no gravity mass and no simulated orbit outside coverage. For the
two Mercury orbiters, the local states are offsets and velocities relative to
Mercury in the same inertial frame and are added to its state on the map.

[JPL Horizons](https://ssd.jpl.nasa.gov/horizons/) inputs for
`tools/build-science-missions.py`: Sun-centered geometric vectors, Ecliptic
J2000, AU-D, CSV, TDB. Save each raw API response with the name listed below.
The daily cruise grid is sampled every 12 h unless specified, and bounded
against discarded input points (15 km for cruises, 2 km for Hera). This is a
sampled interpolation check, not a claim of absolute navigation accuracy.

| Input | Target | Date interval (TDB) |
| --- | --- | --- |
| europaclipper.txt | -159 | 2026-12-08 – 2030-04-15 |
| clipper_flyby.txt | -159 | 2026-12-01 – 2026-12-08 (10 min) |
| juice.txt | -28 | 2026-11-20 – 2031-07-20 |
| juice_flyby.txt | -28 | 2029-01-17 – 2029-01-19 (10 min) |
| lucy.txt | -49 | 2026-11-20 – 2031-08-15 |
| psycheshort.txt | -255 | 2026-11-20 – 2029-02-27 |
| hera.txt | -91 | 2026-10-01 – 2027-01-12 (6 h) |
| hayabusa2.txt | -37 | 2026-10-01 – 2027-03-04 |
| osirisapex.txt | -64 | 2026-11-20 – 2030-03-22 |

BepiColombo uses the [ESA SPICE archive](https://spiftp.esac.esa.int/data/SPICE/BEPICOLOMBO/kernels/spk/)
and its `de432s.bsp` planetary support kernel. Target −121 (MPO) uses
`bc_mpo_fmt_91036_20181020_20270622_v02.bsp`; target −68 (Mio, also called
MMO) uses JAXA’s `bc_mmo_jlp_20261209_20271210_v01.bsp`. Samples use
Mercury center (199), 10-minute knots, 0.75 km position and 0.25 m/s velocity
quantization, 2026-12-10 through 2027-03-12 TDB. The 5-minute midpoint check
of the unquantized kernels was under 1.8 km; the orbit solutions themselves
are predictions and may not match the real spacecraft to that accuracy.

CHEOPS and XMM-Newton are explicitly nominal Earth-centred models from
ESA orbit descriptions, not an orbit prediction for a particular date.
The node and starting phase are not observations.
