"""Small fixture tests for demo staging. No Godot or local asset library required."""
import json
from pathlib import Path
import struct
import tempfile
import unittest

if __package__:
    from .demo_assets import selection, inventory, check_inventory
else:
    from demo_assets import selection, inventory, check_inventory


class ModelInputs(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.game = Path(temp.name)
        self.models = self.game / "assets/models"
        (self.models / "nature/Textures").mkdir(parents=True)
        (self.models / "medieval/Textures").mkdir(parents=True)
        (self.game / "project.godot").write_text('test="nature/Tree_1.glb"')
        self.glb("nature/Tree_1.glb", images=[{"bufferView": 0}, {"uri": "data:image/png;base64,AQ=="}])
        self.glb("nature/Tree_10.glb")
        self.glb("medieval/Tower.glb")

    def glb(self, name, **info):
        data = json.dumps(info).encode()
        data += b" " * (-len(data) % 4)
        (self.models / name).write_bytes(
            struct.pack("<4sIII4s", b"glTF", 2, 20 + len(data), len(data), b"JSON") + data)

    def skipped(self):
        return {str(path.relative_to(self.models)) for path in selection(self.game)[1]}

    def test_imports_and_similar_names(self):
        for n in ("1", "10"):
            for ending in (".glb.import", "_Leaf.png", "_Leaf.png.import"):
                (self.models / ("nature/Tree_" + n + ending)).touch()
        self.assertEqual(self.skipped(), {"nature/Tree_10.glb", "nature/Tree_10.glb.import",
            "nature/Tree_10_Leaf.png", "nature/Tree_10_Leaf.png.import", "medieval/Tower.glb"})

    def test_explicit_and_external_references(self):
        (self.game / "scripts").mkdir()
        (self.game / "scripts/map.gd").write_text(
            '["res://assets/models/medieval/Tower.glb","nature/Textures/spot.png"]')
        for name in ["medieval/Textures/Light oak.png", "medieval/Textures/Light oak.png.import",
                     "nature/Textures/spot.png", "nature/Textures/old.png", "nature/Tree_10_Bark.png"]:
            (self.models / name).touch()
        self.glb("medieval/Tower.glb", images=[{"uri": "Textures/Light%20oak.png"},
                                               {"uri": "../nature/Tree_10_Bark.png"}])
        self.assertEqual(self.skipped(), {"nature/Tree_10.glb", "nature/Textures/old.png"})

    def test_missing_buffer(self):
        self.glb("nature/Tree_1.glb", buffers=[{"uri": "Tree.bin"}])
        with self.assertRaisesRegex(ValueError, "Missing GLB dependency"):
            selection(self.game)

    def test_no_external_fetch(self):
        self.glb("nature/Tree_1.glb", images=[{"uri": "https://example.invalid/Leaf.png"}])
        with self.assertRaisesRegex(ValueError, "Non-project"):
            selection(self.game)

    def test_full(self):
        self.assertFalse(selection(self.game, full=True)[1])
        self.assertEqual(inventory(self.game, full=True)["excluded_source_bytes"], 0)

    def test_broken_glb(self):
        (self.models / "nature/Tree_1.glb").write_bytes(b"bad")
        with self.assertRaisesRegex(ValueError, "Truncated"):
            selection(self.game)

    def test_missing_library(self):
        (self.models / "nature/Tree_1.glb").unlink()
        with self.assertRaisesRegex(ValueError, "Missing required"):
            selection(self.game)

    def test_manifest(self):
        report = inventory(self.game)
        check_inventory(self.game, report)
        with self.assertRaisesRegex(ValueError, "Unexpected"):
            check_inventory(self.game, report, strict=True)
        for path in selection(self.game)[1]:
            path.unlink()
        check_inventory(self.game, report, strict=True)
        path = self.models / "nature/Tree_1.glb"
        path.write_bytes(bytes(path.stat().st_size))
        with self.assertRaisesRegex(ValueError, "Changed"):
            check_inventory(self.game, report)
        path.unlink()
        with self.assertRaisesRegex(ValueError, "Missing"):
            check_inventory(self.game, report)


if __name__ == "__main__":
    unittest.main()
