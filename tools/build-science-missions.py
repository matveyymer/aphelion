"""Generate offline scientific-mission samples from approved JPL/ESA state data.

Usage: python tools/build-science-missions.py CACHE_DIRECTORY
See CatalogExpansion.md for the input files and sampling rules.
"""
import json
import base64
import re
import sys
from pathlib import Path

import numpy as np
import spiceypy as sp

AU = 149597870.7
DAY = 86400
J2000 = 2451545
ROOT = Path(__file__).resolve().parents[1]
CACHE = Path(sys.argv[1])

def horizons(name, code):
    text = (CACHE / (name + ".txt")).read_text()
    target = re.search(r"^Target body name:.*?\((-?\d+)\)\s+\{source:\s*([^}]+)\}", text, re.M)
    assert target and int(target[1]) == code
    for item in ("Center body name: Sun (10)", "AU-D", "GEOMETRIC cartesian states", "Ecliptic of J2000.0"):
        assert item in text
    data = np.array([[float(x) for x in row.split(",")[:1] + row.split(",")[2:8]]
                     for row in text.split("$$SOE")[1].split("$$EOE")[0].strip().splitlines()])
    data[:, 0] -= J2000
    assert data.shape[1] == 7 and np.all(np.isfinite(data)) and np.all(np.diff(data[:, 0]) > 0)
    return data, target[2].strip()

def thin(data, limit, span):
    # Keep a whole cubic segment only when every discarded source sample
    # (both position and velocity) agrees with the interpolation.
    keep = {0, len(data) - 1}
    def visit(a, b):
        if b - a < 2:
            return
        left, right = data[a], data[b]
        width = right[0] - left[0]
        if width > span:
            mid = (a + b) // 2
        else:
            midrows = data[a+1:b]
            u = ((midrows[:, 0] - left[0]) / width)[:, None]
            p0, p1, v0, v1 = left[1:4], right[1:4], left[4:7], right[4:7]
            p = (2*u**3-3*u**2+1)*p0 + (u**3-2*u**2+u)*width*v0 + (-2*u**3+3*u**2)*p1 + (u**3-u**2)*width*v1
            v = 6*u*(1-u)/width*(p1-p0) + (3*u**2-4*u+1)*v0 + (3*u**2-2*u)*v1
            error = np.maximum(np.linalg.norm(p-midrows[:, 1:4], axis=1)*AU/limit,
                               np.linalg.norm(v-midrows[:, 4:7], axis=1)*AU/DAY/(limit/1200))
            worst = int(np.argmax(error))
            if error[worst] <= 1:
                return
            mid = a + 1 + worst
        keep.add(mid)
        visit(a, mid)
        visit(mid, b)
    visit(0, len(data)-1)
    return data[sorted(keep)]

def encode(data, code, solution, source=None, center=None):
    row = dict(id=code, first=float(data[0, 0]), step=1, solution=solution,
               offsets=[round(float(t-data[0, 0]), 10) for t in data[:, 0]],
               states=[[float(f"{x:.13g}") for x in state] for state in data[:, 1:]])
    if source: row["source"] = source
    if center: row["centerBody"] = center
    print(code, len(data), data[0, 0], data[-1, 0], solution)
    return row

def bundle(name, tracks, source="JPL Horizons"):
    value = dict(schema=1, source=source, frame="ECLIPJ2000", center=10, time="TDB", units="AU-D", tracks=tracks)
    (ROOT / "ephemerides" / (name + ".json")).write_text(json.dumps(value, separators=(",", ":"))+"\n")

def replace_samples(original, extra):
    return np.concatenate((original[original[:,0] < extra[0,0]], extra, original[original[:,0] > extra[-1,0]]))

def science():
    tracks = {}
    for key, code in (("europaclipper", -159), ("juice", -28), ("lucy", -49), ("psychecraft", -255),
                      ("hera", -91), ("hayabusa2", -37), ("osirisapex", -64)):
        data, solution = horizons("psycheshort" if key == "psychecraft" else key, code)
        if key in ("europaclipper", "juice"):
            dense, dense_solution = horizons("clipper_flyby" if key == "europaclipper" else "juice_flyby", code)
            assert solution == dense_solution
            data = replace_samples(data, dense)
        tracks[key] = encode(thin(data, 2 if key == "hera" else 15, 7), code, solution)
    bundle("science-missions", tracks)

def mercury():
    tracks = {}
    kernels = (("bepi-mpo", -121, "bc_mpo_fmt_91036_20181020_20270622_v02.bsp"),
               ("bepi-mio", -68, "bc_mmo_jlp_20261209_20271210_v01.bsp"))
    # TDB day 9839.5 is 2026-12-10. The checked release covers the arrival
    # campaign through 2027-03-12, not an indefinite repeating orbit.
    times = np.arange(9839.5*DAY, 9931.5*DAY + 1, 300.0)
    for id, code, file in kernels:
        with sp.KernelPool([str(CACHE / "de432s.bsp"), str(CACHE / file)]):
            state = np.array([sp.spkez(code, float(t), "ECLIPJ2000", "NONE", 199)[0] for t in times])
        assert np.all(np.linalg.norm(state[:,:3], axis=1) > 2439.7)
        state[:,:3] /= AU
        state[:,3:] *= DAY/AU
        # Ten-minute knots; validate Hermite at every interleaved five-minute sample.
        left, right, check = state[:-1:2], state[2::2], state[1::2]
        step = 600/DAY
        mid = (left[:,:3]+right[:,:3])/2 + step*(left[:,3:]-right[:,3:])/8
        err = np.linalg.norm(mid-check[:,:3],axis=1)*AU
        print(id, "max checked position error, km", float(np.max(err)))
        assert np.max(err)<2
        scales = np.array([0.75/AU]*3 + [0.00025*DAY/AU]*3)
        knots = np.rint(state[::2]/scales)
        assert np.max(np.abs(knots)) < 32767
        sample = knots.astype("<i2")
        tracks[id] = dict(id=code, first=float(times[0]/DAY), step=step,
                          solution=file, source="ESA SPICE", centerBody="mercury",
                          packedStates=base64.b64encode(sample.tobytes()).decode("ascii"))
    bundle("mercury-orbiters", tracks,"ESA SPICE")

if __name__ == "__main__":
    science()
    mercury()
