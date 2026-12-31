#!/usr/bin/env python3
"""Convert a fetched SimReady prop into a small, self-contained Apple USDZ.
Install usd-core==26.11 into a development virtual environment first.
Review the converted visual appearance before using new assets in the app.
"""
import argparse
import json
import tempfile
from pathlib import Path
from pxr import Sdf, Usd, UsdGeom, UsdUtils, UsdShade


def convert(package: Path, output: Path, max_mib=8):
    package = package.resolve()
    manifest = json.loads((package / "manifest.json").read_text())
    if manifest["license"] != "CC BY 4.0" or len(manifest["roots"]) != 1:
        raise ValueError("Expected a verified single-root CC BY 4.0 package")
    source = (package / manifest["roots"][0]).resolve()
    if not source.is_relative_to(package):
        raise ValueError("Root is outside package")
    stage = Usd.Stage.Open(str(source))
    root = stage.GetDefaultPrim()
    if not root:
        raise ValueError("Missing default prim")
    stage.SetEditTarget(stage.GetSessionLayer())
    # Simulation engines are not required for static decor. Disable their
    # variants and flatten instances into renderable geometry.
    for name in root.GetVariantSets().GetNames():
        variant = root.GetVariantSet(name)
        if "Disabled" in variant.GetVariantNames():
            variant.SetVariantSelection("Disabled")
    while instances := [p for p in stage.Traverse() if p.IsInstance()]:
        for prim in instances:
            prim.SetInstanceable(False)
    if not any(p.IsA(UsdGeom.Mesh) for p in stage.Traverse()):
        raise ValueError("No renderable meshes")
    clean = Usd.Stage.Open(stage.Flatten())
    root = clean.GetDefaultPrim()
    # Remove robot-only scopes, guide curves, and renderer-specific MDL nodes.
    excluded = {"PhysicsMaterials", "ReferencePrims", "Grasp", "Joints"}
    for prim in list(clean.Traverse()):
        if not prim:
            continue
        name = prim.GetName()
        if name in excluded or name.startswith("Grasp_Point") or name == "grasp_identifier" or name == "OmniPBR_Shader":
            clean.RemovePrim(prim.GetPath())
            continue
        if prim.IsA(UsdShade.Material):
            for prop in prim.GetProperties():
                if prop.GetName().startswith("outputs:mdl:"):
                    prim.RemoveProperty(prop.GetName())
        # Delete physics and simulator metadata; keep geometry & material bindings.
        prim.ClearMetadata("assetInfo")
        prim.ClearMetadata("customData")
        for prop in prim.GetProperties():
            if prop.GetName().startswith(("physics:", "physx", "omni:", "pxr:usd:", "semantics:", "material:binding:physics")):
                prim.RemoveProperty(prop.GetName())
    clean.GetRootLayer().customLayerData = {}
    from decimate_usd import decimate
    decimate(clean)
    if UsdGeom.GetStageUpAxis(clean) == UsdGeom.Tokens.z:
        UsdGeom.Xformable(root).AddRotateXOp(opSuffix="aphelionYUp").Set(-90)
        UsdGeom.SetStageUpAxis(clean, UsdGeom.Tokens.y)
    # Prevent shipping references to arbitrary external files.
    for prim in clean.Traverse():
        for attr in prim.GetAttributes():
            if attr.GetTypeName() == Sdf.ValueTypeNames.Asset:
                value = attr.Get()
                if value and value.path:
                    resolved = Path(value.resolvedPath or value.path).resolve()
                    if not resolved.is_relative_to(package) or not resolved.is_file():
                        raise ValueError(f"External or missing material dependency: {value.path}")
    with tempfile.TemporaryDirectory() as temp:
        scene = Path(temp) / "render.usdc"
        result = Path(temp) / "render.usdz"
        clean.GetRootLayer().Export(str(scene))
        if not UsdUtils.CreateNewARKitUsdzPackage(Sdf.AssetPath(str(scene)), str(result)):
            raise ValueError("USDZ packaging failed")
        check = Usd.Stage.Open(str(result))
        meshes = [p for p in check.Traverse() if p.IsA(UsdGeom.Mesh)]
        for prim in check.Traverse():
            for attr in prim.GetAttributes():
                if attr.GetTypeName() == Sdf.ValueTypeNames.Asset:
                    value = attr.Get()
                    if value and value.path and not value.resolvedPath:
                        raise ValueError(f"Unresolved packaged dependency: {value.path}")
        if not meshes or result.stat().st_size > max_mib * 1024**2:
            raise ValueError("USDZ lacks geometry or exceeds size budget")
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_bytes(result.read_bytes())
        print(f"{output}: {len(meshes)} meshes, {output.stat().st_size:,} bytes")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("package", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--max-mib", type=int, default=8)
    args = parser.parse_args()
    convert(args.package, args.output, args.max_mib)


if __name__ == "__main__":
    main()
