"""Build the Saturn ring GPU profile from pinned NASA PDS optical depth data."""
import argparse
import bisect
import csv
import hashlib
import math
from pathlib import Path

CASSINI_SHA256 = "617453b73574f9314373cc998e393472b0232c1fe7b2f2f56ec057b6ff05786d"
VOYAGER_SHA256 = "3ba9cb653ac3d2ecfc8baef4acbb76450fbc4cf91873be9886ce0e0bc0ad4951"
# Satellite ring occultation archive, VG_2802/EASYDATA/KM005/US1P01.TAB.
START, END, COUNT, QUANT = 74491, 136770, 8192, 1024


def build(source: Path, voyager: Path) -> str:
    if hashlib.sha256(voyager.read_bytes()).hexdigest() != VOYAGER_SHA256:
        raise ValueError("Not the pinned NASA PDS US1P01.TAB product")
    with voyager.open() as stream:
        rows = [(float(row[0]), float(row[3])) for row in csv.reader(stream)]
    assert len(rows) == 12846
    radii = [r for r, _ in rows]
    assert radii[0] == 73665 and radii[-1] == 137890
    assert all(y-x == 5 for x,y in zip(radii,radii[1:]))
    # PDS sentinel 99 denotes an opaque ring, not a numerical measurement.
    # Cap its rendering estimate at four. Tiny negative values/noise have no opacity.
    depths = [max(0., min(4., t)-0.025) for _,t in rows]

    def voyager_at(r):
        right = bisect.bisect_right(radii,r)
        i = right-1
        t = (r-radii[i])/(radii[right]-radii[i])
        return (1-t)*depths[i]+t*depths[right]

    if hashlib.sha256(source.read_bytes()).hexdigest() != CASSINI_SHA256:
        raise ValueError("Not the pinned Cassini UVIS 126 Tau egress product")
    with source.open() as stream:
        cassini = list(csv.reader(stream))
    assert len(cassini) == 71007
    first = 70380
    data = []
    missing = 0
    for i,row in enumerate(cassini):
        radius = float(row[0])
        assert radius == first+i
        invalid = int(row[10]) <= 0 or int(row[11]) & 64
        if invalid and START-1 <= radius <= END+1:
            missing += 1
            data.append(voyager_at(radius))
        else:
            data.append(max(0., min(4., float(row[4]))-0.025))
    assert missing == 2280

    def tau_at(radius):
        left = math.floor(radius)-first
        t = radius-first-left
        return (1-t)*data[left]+t*data[left+1]

    step = (END-START)/COUNT
    profile = [sum(tau_at(START+(i+off)*step) for off in (0.125,0.375,0.625,0.875))/4
               for i in range(COUNT)]
    sums = [0]
    for tau in profile:
        sums.append(sums[-1]+round(QUANT*tau))
    def mean(lo,hi):
        a,b = (math.floor((v-START)/step) for v in (lo,hi))
        return (sums[b]-sums[a])/(QUANT*(b-a))
    assert 0.025<mean(76000,91500)<0.25
    assert mean(92500,116000)>mean(122500,135000)>mean(118000,121000)
    assert sum(a!=b for a,b in zip(sums,sums[1:]))>6000
    assert sums[-1] < 2**24
    lines=["// Generated from NASA PDS Cassini UVIS and Voyager 2 UVS. Do not hand edit.",
           "// One-dimensional integral of normal optical depth; see TextureSources.md.",
           "#ifndef APHELION_SATURN_RING_PROFILE", "#define APHELION_SATURN_RING_PROFILE",
           f"constant uint aphRingProfileCount = {COUNT}u;",
           f"constant float aphRingProfileQuant = {QUANT}.0f;",
           f"constant uint aphRingTauIntegral[{COUNT+1}] = {{"]
    for i in range(0,len(sums),16):
        lines.append("    "+",".join(map(str,sums[i:i+16]))+",")
    lines+=["};","#endif",""]
    return "\n".join(lines)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("table",type=Path)
    parser.add_argument("voyager",type=Path)
    parser.add_argument("header",type=Path)
    args = parser.parse_args()
    args.header.write_text(build(args.table,args.voyager))
