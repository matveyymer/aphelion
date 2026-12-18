#!/usr/bin/env python3
"""Verify the exact offline native atlas and, optionally, its copy in the built app."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import sys
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parents[1] / "Resources"
REQUIRED = set("mercury venus earth moon mars jupiter saturn uranus neptune".split())
AUXILIARY = {"clouds", "earthnight", "plutorelief", "charonrelief", "tritonrelief"}
ALLOWED_KINDS = {"observed", "composite", "illustrative"}
GAP_MAPS = {"pluto", "charon", "triton", "plutorelief", "charonrelief", "tritonrelief"}
SOF = {0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF}


def require(ok, message):
    if not ok:
        raise ValueError(message)


def size_of_jpeg(data):
    require(data[:2] == b"\xff\xd8" and data[-2:] == b"\xff\xd9", "not a complete JPEG")
    pos = 2
    while pos + 4 <= len(data):
        require(data[pos] == 0xFF, "invalid JPEG header")
        while pos < len(data) and data[pos] == 0xFF:
            pos += 1
        require(pos + 3 <= len(data), "truncated JPEG header")
        mark = data[pos]
        length = int.from_bytes(data[pos + 1:pos + 3], "big")
        require(2 <= length and pos + 1 + length <= len(data), "invalid JPEG segment")
        if mark in SOF:
            require(length >= 8 and data[pos + 3] == 8, "expected an 8-bit JPEG")
            return int.from_bytes(data[pos + 6:pos + 8], "big"), int.from_bytes(data[pos + 4:pos + 6], "big")
        if mark == 0xDA:
            break
        pos += length + 1
    raise ValueError("no SOF marker in JPEG")


def load(folder):
    return json.loads((folder / "texture-manifest.json").read_text(encoding="utf8"))


def check(folder, manifest, valid_ids):
    require(manifest.get("schema") == 1, "atlas schema is not 1")
    items = manifest.get("textures")
    require(isinstance(items, list), "atlas manifest has no texture list")
    found = set()
    images = folder / "Textures"
    require(images.is_dir(), f"missing offline atlas in {folder}")
    require(not (folder / "TexturesHi").exists(), "legacy duplicate atlas is packaged")
    require(not (images / "sun.jpg").exists(), "the Sun uses the procedural photosphere, not an atlas texture")
    require((folder / "TextureSources.md").is_file(), "missing attribution notes")
    total = 0
    for item in items:
        key = item["id"]
        require(bool(re.fullmatch(r"[a-z0-9]+", key)), f"unsafe texture id {key!r}")
        require(key not in found and key in valid_ids, f"duplicate/non-Solar System id {key}")
        found.add(key)
        source = urlsplit(item["source"])
        require(source.scheme == "https" and source.hostname and not source.username, f"invalid source: {key}")
        require(item["kind"] in ALLOWED_KINDS and item["credit"].strip(), f"missing/invalid attribution: {key}")
        path = images / (key + ".jpg")
        require(path.is_file() and not path.is_symlink(), f"expected texture missing: {key}")
        data = path.read_bytes()
        total += len(data)
        try:
            w, h = size_of_jpeg(data)
        except ValueError as exc:
            raise ValueError(f"{key}: {exc}") from exc
        require((w, h) == (item["width"], item["height"]), f"wrong declared dimensions: {key}")
        require(512 <= w <= 8192 and h * 2 == w, f"invalid equirectangular dimensions: {key}, {w}×{h}")
        require(hashlib.sha256(data).hexdigest() == item["sha256"], f"digest mismatch: {key}")
    require(REQUIRED <= found, f"missing primary bodies: {', '.join(sorted(REQUIRED - found))}")
    require(GAP_MAPS <= found, "missing flyby albedo or coverage data")
    for item in items:
        if item["id"] in {"plutorelief", "charonrelief", "tritonrelief"}:
            require((item["width"], item["height"]) == (2048, 1024), "wrong flyby coverage dimensions")
    require({child.name for child in images.iterdir()} == {key + ".jpg" for key in found},
            "unlisted assets are present in the atlas")
    return len(found), total


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bundle", type=Path, help="Verify resources also copied into the built .app")
    args = parser.parse_args()
    catalog = json.loads((ROOT / "catalog.json").read_text(encoding="utf8"))
    allowed = {b["id"] for b in catalog["objects"] if b["category"] in {"planet", "moon", "dwarf"}} | AUXILIARY
    manifest = load(ROOT)
    count, size = check(ROOT, manifest, allowed)
    if args.bundle:
        require(load(args.bundle) == manifest, "built app has a different texture manifest")
        require((args.bundle / "TextureSources.md").read_bytes() == (ROOT / "TextureSources.md").read_bytes(),
                "built app is missing the original credits")
        check(args.bundle, manifest, allowed)
    print(f"Verified {count} native texture files, {size / (1024**2):.1f} MiB" + (" (including built app)" if args.bundle else ""))


if __name__ == "__main__":
    try:
        main()
    except (KeyError, TypeError, ValueError, OSError) as exc:
        sys.exit(f"Native texture atlas: {exc}")
