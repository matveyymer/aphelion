#!/usr/bin/env python3
"""Select and fetch NVIDIA SimReady packages for Aphelion's art pipeline.

Never mirrors the entire library. The exported assets are decorative, not
astronomical evidence. Python 3.10+, standard library only.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path, PurePosixPath
from urllib.parse import quote, urlsplit
from urllib.request import Request, urlopen

REPO = "nvidia/simready-assets"
HUB = "https://huggingface.co"
SOURCE = f"{HUB}/datasets/{REPO}"
LICENSE = "https://creativecommons.org/licenses/by/4.0/"
DEFAULT_REVISION = "c87614185fef57102b9c9dc1d44b5fa7a2a5d844"
DEFAULT_CACHE = Path(__file__).resolve().parents[1] / ".simready-cache"
ROOTS = ".metadata/com.nvidia.simready.root_usds.json"
BOM = ".metadata/com.nvidia.simready.packaging.bom.json"
PACKAGING = "com.nvidia.simready.packaging.json"


def request(url: str):
    return urlopen(Request(url, headers={"User-Agent": "Aphelion-SimReady/1.0"}), timeout=90)


def asset_id(value: str) -> str:
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_-]{0,159}", value):
        raise ValueError("Expected one SimReady directory name")
    return value


def revision_id(value: str) -> str:
    if not re.fullmatch(r"[0-9a-f]{40}", value):
        raise ValueError("Use a pinned 40-character dataset commit SHA")
    return value


def items(revision: str, path: str = "", recursive: bool = False):
    suffix = "/" + quote(path, safe="/") if path else ""
    endpoint = f"{HUB}/api/datasets/{REPO}/tree/{revision}{suffix}"
    url = f"{endpoint}?recursive={str(recursive).lower()}&limit=1000"
    while url:
        with request(url) as response:
            for item in json.load(response):
                yield item
            links = response.headers.get("Link", "")
        next_link = re.search(r'<([^>]+)>;\s*rel="next"', links)
        url = next_link.group(1) if next_link else ""
        if url and (urlsplit(url).scheme != "https" or urlsplit(url).netloc != "huggingface.co" or urlsplit(url).path != urlsplit(endpoint).path):
            raise ValueError("Unexpected pagination URL")


def relative_file(asset: str, remote: str) -> Path:
    p = PurePosixPath(remote)
    if (p.is_absolute() or len(p.parts) < 2 or p.parts[0] != asset
            or ".." in p.parts or "\\" in remote or any(":" in x for x in p.parts)):
        raise ValueError(f"Unexpected package path: {remote}")
    return Path(*p.parts[1:])


def download(revision: str, remote: str, target: Path, expected: int, expected_hash: str | None):
    target.parent.mkdir(parents=True, exist_ok=True)
    digest = hashlib.sha256()
    count = 0
    with request(f"{SOURCE}/resolve/{revision}/{quote(remote, safe='/')}") as response, target.open("wb") as stream:
        while True:
            data = response.read(1024 * 1024)
            if not data:
                break
            count += len(data)
            if count > expected:
                raise ValueError(f"File exceeded listed size: {remote}")
            digest.update(data)
            stream.write(data)
    if count != expected or (expected_hash and digest.hexdigest() != expected_hash):
        raise ValueError(f"Size/hash mismatch: {remote}")
    return digest.hexdigest()


def fetch(asset: str, revision: str, cache: Path, max_bytes: int):
    asset_id(asset)
    revision_id(revision)
    records = [(r, relative_file(asset, r["path"])) for r in items(revision, asset, True) if r["type"] == "file"]
    if not records:
        raise ValueError("Package has no files")
    total = sum(r["size"] for r, _ in records)
    if total > max_bytes:
        raise ValueError(f"Package requires {total:,} bytes; limit is {max_bytes:,}. Increase --max-mib explicitly.")
    destination = cache / revision / asset
    if destination.exists():
        raise FileExistsError(f"Already exists: {destination}; use manifest.json to identify its source")
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".fetch-", dir=destination.parent) as temporary:
        stage = Path(temporary) / asset
        stage.mkdir()
        def get(record_and_path):
            record, relative = record_and_path
            sha = (record.get("lfs") or {}).get("oid")
            return relative.as_posix(), download(revision, record["path"], stage / relative, record["size"], sha)
        with ThreadPoolExecutor(max_workers=4) as pool:
            hashes = dict(pool.map(get, records))
        package = json.loads((stage / PACKAGING).read_text())
        if package.get("license", "").lower() != "cc-by-4.0":
            raise ValueError("Unexpected asset licence; review it manually")
        if not (stage / ".metadata/LICENSE.txt").is_file():
            raise ValueError("Missing licence text")
        roots = json.loads((stage / ROOTS).read_text())["entries"]
        if not roots or any(relative_file(asset, asset + "/" + root).as_posix() not in hashes for root in roots):
            raise ValueError("Missing USD asset root")
        expected_bom = next((m.get("hash", {}).get("sha256") for m in package.get("metadata", []) if m.get("name") == Path(BOM).name), None)
        if not expected_bom or hashes.get(BOM) != expected_bom:
            raise ValueError("Package BOM hash mismatch")
        for entry in json.loads((stage / BOM).read_text())["items"]:
            relative = relative_file(asset, asset + "/" + entry["relative_path"])
            if hashes.get(relative.as_posix()) != entry["hash"]["sha256"]:
                raise ValueError(f"BOM file hash mismatch: {relative}")
        manifest = {"asset": asset, "revision": revision, "source": f"{SOURCE}/tree/{revision}/{asset}", "credit": "NVIDIA SimReady Assets", "license": "CC BY 4.0", "licenseURL": LICENSE, "roots": roots, "bytes": total, "sha256": hashes}
        (stage / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
        stage.rename(destination)
    return destination, manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--revision", default=DEFAULT_REVISION, type=revision_id)
    parser.add_argument("--cache", type=Path, default=DEFAULT_CACHE)
    cmd = parser.add_subparsers(dest="command", required=True)
    search = cmd.add_parser("search", help="Search asset directory names without downloading geometry")
    search.add_argument("query", nargs="+")
    search.add_argument("--limit", type=int, default=40)
    pull = cmd.add_parser("fetch", help="Fetch a single complete package with a size cap")
    pull.add_argument("asset", type=asset_id)
    pull.add_argument("--max-mib", type=int, default=64)
    args = parser.parse_args()
    if args.command == "search":
        terms = [s.lower() for s in args.query]
        match = [r["path"] for r in items(args.revision) if r["type"] == "directory" and all(term in r["path"].lower() for term in terms)]
        print("\n".join(match[:max(0, args.limit)]))
        print(f"{len(match)} matching directories (metadata only)")
    else:
        if args.max_mib <= 0:
            parser.error("--max-mib must be positive")
        path, manifest = fetch(args.asset, args.revision, args.cache, args.max_mib * 1024**2)
        print(f"{path}\n{manifest['bytes']:,} bytes; USD: {', '.join(manifest['roots'])}")


if __name__ == "__main__":
    main()
