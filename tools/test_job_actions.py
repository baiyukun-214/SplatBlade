"""Regression checks for the five heroes' job-action strips and import metadata."""
import json
import unittest
from pathlib import Path

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[1]
SPRITES_ROOT = REPO_ROOT / "splatblade_godot" / "assets" / "sprites"
META_PATH = REPO_ROOT / "splatblade_godot" / "data" / "sprite_sheets.json"
PATHS = {
    "ash": ("gale", "ember"),
    "lyra": ("chain", "brand"),
    "mia": ("rescue", "ward"),
    "baldo": ("breach", "rally"),
    "luna": ("snipe", "bind"),
}


class JobActions(unittest.TestCase):
    def test_cells(self):
        meta = json.loads(META_PATH.read_text())
        for hero, jobs in PATHS.items():
            with Image.open(SPRITES_ROOT / f"hero_{hero}.png") as base:
                base_bot = base.getbbox()[3]
                base_h = base.size[1]
            self.assertEqual(base_h, 80)
            for job in jobs:
                key = f"hero_{hero}_job_{job}"
                with self.subTest(hero=hero, job=job):
                    self.assertIn(key, meta)
                    entry = meta[key]
                    cw, ch = entry["cell"]
                    frames = entry["frames"]
                    self.assertEqual(frames, 6)
                    self.assertEqual(entry["base_height"], 80)
                    src = SPRITES_ROOT / f"{key}.png"
                    with Image.open(src) as im:
                        self.assertEqual(im.mode, "RGBA")
                        self.assertEqual(im.size, (cw * 6, ch))
                        cols = {p[:3] for p in im.getdata() if p[3] > 0}
                        alphas = {p[3] for p in im.getdata()}
                        self.assertLessEqual(len(cols), 48)
                        self.assertLessEqual(alphas, {0, 255})
                        cells = [im.crop((i * cw, 0, (i + 1) * cw, ch)) for i in range(6)]
                    self.assertEqual(len({c.tobytes() for c in cells}), 6)
                    expected_bot = ch - (base_h - base_bot)
                    for cell in cells:
                        left, top, right, bottom = cell.getbbox()
                        self.assertGreaterEqual(min(left, top, cw - right), 2)
                        self.assertEqual(bottom, expected_bot)
                    imp = src.with_suffix(".png.import").read_text()
                    self.assertIn("compress/mode=0", imp)
                    self.assertIn("mipmaps/generate=false", imp)
                    self.assertIn(f'source_file="res://assets/sprites/{src.name}"', imp)

    def test_silhouettes(self):
        meta = json.loads(META_PATH.read_text())
        for hero, (a, b) in PATHS.items():
            aw, ah = meta[f"hero_{hero}_job_{a}"]["cell"]
            bw, bh = meta[f"hero_{hero}_job_{b}"]["cell"]
            with Image.open(SPRITES_ROOT / f"hero_{hero}_job_{a}.png") as ia, \
                 Image.open(SPRITES_ROOT / f"hero_{hero}_job_{b}.png") as ib:
                for idx in (2, 3):
                    with self.subTest(hero=hero, frame=idx):
                        ca = ia.crop((idx * aw, 0, (idx + 1) * aw, ah)).getchannel("A")
                        cb = ib.crop((idx * bw, 0, (idx + 1) * bw, bh)).getchannel("A")
                        w, h = max(aw, bw), max(ah, bh)
                        pa = Image.new("L", (w, h), 0)
                        pb = Image.new("L", (w, h), 0)
                        pa.paste(ca, ((w - aw) // 2, h - ah))
                        pb.paste(cb, ((w - bw) // 2, h - bh))
                        unique = sum((x > 127) != (y > 127) for x, y in zip(pa.getdata(), pb.getdata()))
                        self.assertGreater(unique, 480)
