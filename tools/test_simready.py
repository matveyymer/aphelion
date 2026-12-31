"""Offline regression tests for the selective SimReady downloader."""
import hashlib
import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
import simready


class SimReadyTests(unittest.TestCase):
    def test_rejects_traversal(self):
        for value in ("../asset", "/asset", "asset/sub", "C:asset"):
            with self.assertRaises(ValueError):
                simready.asset_id(value)
        for value in ("a/../b", "b/file", "a/C:file", "a/file\\name"):
            with self.assertRaises(ValueError):
                simready.relative_file("a", value)

    def test_size_limit_before_download(self):
        with tempfile.TemporaryDirectory() as cache, patch.object(simready, "items", return_value=[{"type": "file", "path": "a/large.bin", "size": 200}]), patch.object(simready, "download") as download:
            with self.assertRaisesRegex(ValueError, "limit"):
                simready.fetch("a", simready.DEFAULT_REVISION, Path(cache), 100)
            download.assert_not_called()

    def test_valid_package_and_bad_bom(self):
        asset = "test_asset"
        root = "simready_usd/root.usda"
        def sha(b): return hashlib.sha256(b).hexdigest()
        def mock_files(bad=False):
            contents = {root:b"#usda 1.0", ".metadata/LICENSE.txt":b"CC BY 4.0", simready.ROOTS:json.dumps({"entries":[root]}).encode()}
            bom = json.dumps({"items":[{"relative_path":root,"hash":{"sha256":"0"*64 if bad else sha(contents[root])}}]}).encode()
            contents[simready.BOM]=bom
            contents[simready.PACKAGING]=json.dumps({"license":"CC-BY-4.0","metadata":[{"name":Path(simready.BOM).name,"hash":{"sha256":sha(bom)}}]}).encode()
            return contents
        for bad in (False, True):
            contents = mock_files(bad)
            records = [{"type":"file","path":f"{asset}/{key}","size":len(value)} for key,value in contents.items()]
            def fake_download(revision, remote, target, expected, expected_hash):
                b = contents[remote.split("/",1)[1]]
                target.parent.mkdir(parents=True,exist_ok=True)
                target.write_bytes(b)
                return sha(b)
            with tempfile.TemporaryDirectory() as cache, patch.object(simready,"items",return_value=records), patch.object(simready,"download",side_effect=fake_download):
                if bad:
                    with self.assertRaisesRegex(ValueError,"BOM file hash mismatch"):
                        simready.fetch(asset,simready.DEFAULT_REVISION,Path(cache),100000)
                    self.assertFalse((Path(cache)/simready.DEFAULT_REVISION/asset).exists())
                else:
                    folder, manifest = simready.fetch(asset,simready.DEFAULT_REVISION,Path(cache),100000)
                    self.assertTrue((folder/root).exists())
                    self.assertEqual(manifest["roots"],[root])
                    self.assertTrue((folder/"manifest.json").exists())


if __name__ == "__main__":
    unittest.main()
