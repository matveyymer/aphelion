#!/usr/bin/env python3
"""Prepare render-only SimReady assets with small mobile textures.

Place in Aphelion's tools/ directory alongside simready.py and simready_usdz.py.
Dependencies: Python 3.10+, usd-core 26.11, Pillow.
Example: python tools/prepare_holiday_models.py --cache .simready-cache/holiday --output native-ios/Resources/Holiday/SimReady toy_marble_a01 box_cube_a01
"""
from __future__ import annotations
import argparse
import concurrent.futures as cf
import hashlib
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from PIL import Image
import simready

def sha256(path:Path)->str:
    h=hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda:f.read(1024*1024),b""): h.update(block)
    return h.hexdigest()

def download(rev:str, record:dict, destination:Path, digest:str|None):
    if destination.is_file() and destination.stat().st_size == record["size"] and digest and sha256(destination)==digest:
        return digest
    for retry in range(3):
        try:
            result=simready.download(rev,record["path"],destination,record["size"],digest)
            return result
        except (OSError,ValueError):
            if retry==2: raise
    raise AssertionError("unreachable")

def fetch(asset:str,rev:str,cache:Path,cap:int,workers:int):
    simready.asset_id(asset); simready.revision_id(rev)
    stage=cache/rev/asset
    stage.mkdir(parents=True,exist_ok=True)
    records={simready.relative_file(asset,r["path"]).as_posix():r for r in simready.items(rev,asset,True) if r["type"]=="file"}
    meta=[".metadata/LICENSE.txt",simready.PACKAGING,simready.BOM,simready.ROOTS]
    def fetch_meta(name):
        r=records[name]
        return name,download(rev,r,stage/name,(r.get("lfs") or {}).get("oid"))
    with cf.ThreadPoolExecutor(max_workers=min(workers,4)) as pool:
        hashes=dict(pool.map(fetch_meta,meta))
    package=json.loads((stage/simready.PACKAGING).read_text())
    if package["license"].lower()!="cc-by-4.0":raise ValueError("Unexpected license")
    expected_bom=next((m["hash"]["sha256"] for m in package["metadata"] if m["name"]==Path(simready.BOM).name),None)
    if hashes[simready.BOM]!=expected_bom:raise ValueError("BOM hash mismatch")
    roots=json.loads((stage/simready.ROOTS).read_text())["entries"]
    if len(roots)!=1:raise ValueError("Expected one render root")
    bom={x["relative_path"]:x["hash"]["sha256"] for x in json.loads((stage/simready.BOM).read_text())["items"]}
    picks=[n for n in bom if ".thumbs/" not in n and ".simready/" not in n]
    thumbs=sorted((n for n in bom if "/.thumbs/256x256/" in n and "/Textures/" not in n and "/source_assets/" not in n and ("_transparent." in n or n.endswith((".usd.png",".usda.png")))),key=lambda n:("_transparent" not in n,n))
    preview=thumbs[0] if thumbs else None
    if preview:picks.append(preview)
    if roots[0] not in picks:raise ValueError("Root missing from BOM")
    groups={}
    for name in picks:
        simready.relative_file(asset,asset+"/"+name)
        groups.setdefault(bom[name],[]).append(name)
    total=sum(records[names[0]]["size"] for names in groups.values())
    if total>cap:raise ValueError(f"Unique selected download requires {total:,} bytes, cap {cap:,}")
    def fetch_group(pair):
        digest,names=pair;name=names[0]
        result=download(rev,records[name],stage/name,digest)
        for duplicate in names[1:]:
            target=stage/duplicate
            target.parent.mkdir(parents=True,exist_ok=True)
            shutil.copy2(stage/name,target)
        return [(n,result) for n in names]
    with cf.ThreadPoolExecutor(max_workers=workers) as pool:
        for group in pool.map(fetch_group,groups.items()):hashes.update(group)
    manifest={"asset":asset,"revision":rev,"source":f"{simready.SOURCE}/tree/{rev}/{asset}",
              "license":"CC BY 4.0","licenseURL":simready.LICENSE,"credit":"NVIDIA SimReady Assets",
              "roots":roots,"bytes":sum(records[n]["size"] for n in hashes),"uniqueDownloadBytes":total,
              "sha256":hashes,"selective":True,"omitted":"Nonessential previews and validator reports; downloaded render dependencies individually checked against the verified BOM."}
    (stage/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
    return stage,manifest,preview

def prepare(asset,args):
    stage,manifest,preview=fetch(asset,args.revision,args.cache,args.max_source_mib*1024**2,args.workers)
    with tempfile.TemporaryDirectory(prefix="simready-mobile-") as t:
        derived=Path(t)/asset
        # Only copy the individually verified files plus manifest; source cache is not modified.
        for name in list(manifest["sha256"])+["manifest.json"]:
            target=derived/name;target.parent.mkdir(parents=True,exist_ok=True)
            shutil.copy2(stage/name,target)
        for p in derived.rglob("*.png"):
            if ".thumbs" in p.parts:continue
            with Image.open(p) as img:
                if max(img.size)>args.texture_size:
                    img.thumbnail((args.texture_size,args.texture_size),Image.Resampling.LANCZOS)
                    img.save(p,optimize=True)
        # Converter validates packaged render geometry and all resolved dependencies.
        dest=args.output/(asset+".usdz")
        tmpdest=Path(t)/(asset+".usdz")
        subprocess.run([sys.executable,str(Path(simready.__file__).with_name("simready_usdz.py")),str(derived),str(tmpdest),"--max-mib",str(args.max_output_mib)],check=True)
        shutil.copy2(tmpdest,dest)
        if preview:
            with Image.open(stage/preview) as img:
                img.thumbnail((192,192),Image.Resampling.LANCZOS)
                img.save(args.output/(asset+".png"),optimize=True)
    source={k:v for k,v in manifest.items() if k!="sha256"}
    source.update({"textureMaxPixels":args.texture_size,"fileSHA256":sha256(dest),"file":dest.name,"fileBytes":dest.stat().st_size})
    (args.output/(asset+".source.json")).write_text(json.dumps(source,indent=2)+"\n")
    print(f"{asset}: {dest.stat().st_size:,} bytes",flush=True)

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("assets",nargs="+",type=simready.asset_id)
    p.add_argument("--revision",default=simready.DEFAULT_REVISION,type=simready.revision_id)
    p.add_argument("--cache",type=Path,required=True)
    p.add_argument("--output",type=Path,required=True)
    p.add_argument("--texture-size",type=int,default=512,choices=[256,512,1024])
    p.add_argument("--max-source-mib",type=int,default=150)
    p.add_argument("--max-output-mib",type=int,default=4)
    p.add_argument("--workers",type=int,default=8,choices=range(1,13))
    args=p.parse_args();args.output.mkdir(parents=True,exist_ok=True)
    if args.max_source_mib<=0 or args.max_output_mib<=0:p.error("size limits must be positive")
    for asset in args.assets:prepare(asset,args)
if __name__=="__main__":main()
