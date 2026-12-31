#!/usr/bin/env python3
"""Validate bundled holiday USDZ geometry, bounds and internal packaged materials."""
import argparse,hashlib,json,zipfile
from pathlib import Path
from pxr import Usd,UsdGeom,Sdf

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("directory",type=Path);p.add_argument("--max-mib",type=float,default=18);a=p.parse_args()
    directory=a.directory
    manifest=json.loads((directory/"manifest.json").read_text())
    total=0
    ids=set()
    for row in manifest["models"]:
        asset=row["id"];f=directory/row["file"]
        assert asset not in ids,asset;ids.add(asset)
        assert row.get("license")=="CC BY 4.0",asset
        assert f.name==asset+".usdz",asset
        assert f.stat().st_size==row["byteSize"],asset
        assert hashlib.sha256(f.read_bytes()).hexdigest()==row["fileSHA256"],asset
        s=Usd.Stage.Open(str(f));assert s and s.GetDefaultPrim(),asset
        assert UsdGeom.GetStageUpAxis(s)==UsdGeom.Tokens.y,asset
        bbox=UsdGeom.BBoxCache(Usd.TimeCode.Default(),[UsdGeom.Tokens.default_,UsdGeom.Tokens.render]).ComputeWorldBound(s.GetDefaultPrim()).ComputeAlignedRange()
        bmin,bmax=list(bbox.GetMin()),list(bbox.GetMax())
        assert all(abs(x-y)<1e-6 for x,y in zip(bmin,row["boundsMin"])) and all(abs(x-y)<1e-6 for x,y in zip(bmax,row["boundsMax"])),asset
        meshes=[UsdGeom.Mesh(prim) for prim in s.Traverse() if prim.IsA(UsdGeom.Mesh)]
        tris=sum(sum(max(0,k-2) for k in m.GetFaceVertexCountsAttr().Get()) for m in meshes)
        assert tris>0 and len(meshes)==row["meshCount"] and tris==row["triangleCount"],asset
        textures=set()
        for prim in s.Traverse():
            for attr in prim.GetAttributes():
                if attr.GetTypeName()==Sdf.ValueTypeNames.Asset:
                    v=attr.Get()
                    if v and v.path:
                        assert v.resolvedPath and "[" in v.resolvedPath,(asset,v.path)
                        textures.add(v.path)
        assert len(textures)==row["textureCount"],asset
        with zipfile.ZipFile(f) as z:assert z.testzip() is None,asset
        if row.get("thumbnail"):assert (directory/row["thumbnail"]).is_file(),asset
        total+=f.stat().st_size
        print(f"OK {asset}: {tris:,} triangles, {len(textures)} textures, {f.stat().st_size:,} bytes")
    assert total<=a.max_mib*1024**2,(total,a.max_mib)
    assert ids=={x.stem for x in directory.glob("*.usdz")},"Manifest/file mismatch"
    print(f"Validated {len(ids)} models; total {total:,} bytes.")
if __name__=="__main__":main()
