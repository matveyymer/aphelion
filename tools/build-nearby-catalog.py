"""Convert corrected CNS5 VizieR asu-tsv (-out.all=1, -out.add=_RAJ2000,_DEJ2000).
Input catalog coordinates are J2000. Distances use inverse published parallax.
"""
import csv
import json
import math
import sys
from pathlib import Path

base = Path(__file__).resolve().parents[1] / 'native-ios/Resources'
rows = csv.DictReader((l for l in open(sys.argv[1]) if l.strip() and not l.startswith('#')), delimiter='\t')
angle = math.radians(84381.448/3600)
units = 206264.80624709636
objects = json.loads((base/'catalog.json').read_text())['objects']
# Close binaries unresolved in the main curated catalog are not silently
# replaced by a CNS5 barycentre. Keep their independent components.
curated = [(b['id'],b['position']) for b in objects if b['category']=='star' and b.get('position')]
# Alpha Cen has two proper orbit entries rather than a static position.
skip_gj = {('559','A'),('559','B'),('887','')}
data = []
excluded = []
for row in rows:
    row = {k: (v or '').strip() for k,v in row.items()}
    try:
        ident = int(row['CNS5'])
        p = float(row['plx'])
        ra, de = map(math.radians, [float(row['_RAJ2000']), float(row['_DEJ2000'])])
    except (ValueError, KeyError):
        continue
    if ident == 0 or p < 40 or (row['GJ'],row['Comp']) in skip_gj:
        continue
    if len(row['Comp'])>1 and row['Comp'].isalpha() and row['Comp'].isupper() and not row['Gmagr'] and not row['W1mag']:
        continue
    pc = 1000/p
    x,y,z = math.cos(de)*math.cos(ra),math.cos(de)*math.sin(ra),math.sin(de)
    xyz = [x,y*math.cos(angle)+z*math.sin(angle),-y*math.sin(angle)+z*math.cos(angle)]
    distance = pc*units
    matched = None
    for name, pos in curated:
        d = math.hypot(*pos)
        if abs(d-distance)>distance*0.08:continue
        # Existing catalogue uses rounded coordinates for a few stars.
        arcsec = math.dist(xyz,[v/d for v in pos])*units
        if arcsec < 28:
            matched = name
            break
    if matched:
        excluded.append((matched,ident,row['GJ'],row['Comp']))
        continue
    name = ('GJ '+row['GJ']+(' '+row['Comp'] if row['Comp'] else '')) if row['GJ'] else ('CNS5 '+str(ident))
    g = float(row['Gmagr']) if row['Gmagr'] else None
    gp = float(row['(G-RP)r']) if row['(G-RP)r'] else None
    data.append(dict(i=ident,n=name,p=[round(v*distance,3) for v in xyz],
                     g=round(g,3) if g is not None else None,
                     c=round(gp,3) if gp is not None else None))
print("rows",len(data),"unique",len({r["i"] for r in data}))
assert len({r['i'] for r in data}) == len(data) and len(data)>5500
# Order once, not per rendered frame. Apparent magnitude only prioritizes
# which objects to label/show at overview zoom, not stellar luminosity.
data.sort(key=lambda r:(r['g'] if r['g'] is not None else 99,r['i']))
(base/'nearby-stars.json').write_text(json.dumps({'schema':1,'objects':data},separators=(',',':'))+'\n')
print('Bundled',len(data),'matches',excluded)
