"""Regression checks for the articulated Valhara asset, independent of Godot."""
import math
from pathlib import Path
import tempfile
import unittest

if __package__:
    from . import build_valhara as model
else:
    import build_valhara as model


class ValharaModel(unittest.TestCase):
    def test_repeatable_glb(self):
        # The faceted writer finalizes meshes in-place. Two writes must never
        # consume the geometry or double the chest gem's separate faces.
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / 'valhara.glb'
            model.export(path)
            first = path.read_bytes()
            model.export(path)
            self.assertEqual(first, path.read_bytes())
            checked_in = Path(__file__).resolve().parents[1] / 'splatblade_godot/assets/props/valhara.glb'
            self.assertEqual(first, checked_in.read_bytes())

    def test_rig_and_surface(self):
        parts = {p.name: p for p in model.joints}
        self.assertEqual(len(parts), 19)
        self.assertIs(parts['Jaw'].parent, parts['Crown'])
        self.assertIs(parts['Crown'].parent, parts['Throat'])
        for name, part in parts.items():
            part.finalize()
            for point, normal, uv in zip(part.positions, part.normals, part.uv):
                self.assertTrue(all(map(math.isfinite, point+normal+uv)), name)
                self.assertAlmostEqual(sum(n*n for n in normal), 1., places=4, msg=name)
                self.assertIn(round(16 * uv[0]), range(16), name)
        for side in ('L', 'R'):
            sail = parts['Sail'+side]
            self.assertIs(sail.parent, parts['Spar'+side])
            web = [(u*16-model.WING_MEMB, t) for u,t in sail.uv if round(u*16)==model.WING_MEMB]
            self.assertAlmostEqual(min(u for u,_ in web), -.40)
            self.assertAlmostEqual(max(u for u,_ in web), .40)
            self.assertEqual({min(t for _,t in web),max(t for _,t in web)}, {0.,1.})


if __name__ == '__main__':
    unittest.main()
