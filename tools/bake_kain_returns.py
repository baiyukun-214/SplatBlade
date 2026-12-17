"""Build the approved Kain cuts and five aligned action strips. Requires Pillow and libtheora FFmpeg."""
import json
import os
from pathlib import Path
import subprocess
import tempfile

from PIL import Image

from bake_ultimate_cutins import ROOT, TARGET, inspect

ART = ROOT / "tools/sprite_forge_work"
RAW = ROOT / "tools/boss_cinematics/kain/previews"
GAME = ROOT / "splatblade_godot"


def bake(tmp):
    for name, src, first, count in [("kain_intro", "intro", 18, 96), ("kain", "ultimate", 52, 28)]:
        dst = tmp / (name + ".ogv")
        subprocess.run([
            os.environ.get("FFMPEG", "ffmpeg"), "-v", "error", "-xerror",
            "-i", RAW / f"kain_{src}_flow_raw.mp4", "-map", "0:v:0", "-an", "-map_metadata", "-1",
            "-vf", f"trim=start_frame={first}:end_frame={first+count},setpts=PTS-STARTPTS",
            "-r", "24", "-c:v", "libtheora", "-q:v", "9", "-pix_fmt", "yuv420p", dst
        ], check=True)
        stream, = inspect(dst)
        assert (stream["codec_name"], stream["width"], stream["height"],
                stream["r_frame_rate"], int(stream["nb_read_frames"])) == ("theora", 1280, 720, "24/1", count)
        print(name, count, dst.stat().st_size)


def align(tmp):
    registry = GAME / "data/sprite_sheets.json"
    meta = json.loads(registry.read_text())
    for actor in ("lyra", "mia", "luna", "baldo", "kain"):
        boss = actor == "kain"
        folder = "kain_ultimate" if boss else ("ultimate_return_casters" if actor in ("lyra", "mia") else "ultimate_return")
        key = ("boss_" if boss else "hero_") + actor + "_ultimate"
        original = Image.open(ART / folder / (key + ".png"))
        n = 8 if boss else 6
        width, height = original.width // n, original.height
        assert original.mode == "RGBA" and original.width == width * n
        # Kain's idle boot midpoint is x=100 in a 256px cell. Allow extra reach in F5.
        out_width = 368 if boss else width
        strip = Image.new("RGBA", (n * out_width, height))
        if boss:
            frames = json.loads((ART / folder / "kain_ultimate_metadata.json").read_text())["frame_details"]
        for i in range(n):
            cell = original.crop((width*i, 0, width*(i+1), height))
            # Lyra F4: the staff tip was counted as a boot in the source.
            dx = 6 if actor == "lyra" and i == 4 else 0
            if boss:
                dx = round(out_width/2 - 28 - frames[i]["foot_anchor"][0])
            left, top, right, bottom = cell.getbbox()
            assert min(left+dx, top, out_width-right-dx, height-bottom) >= 2
            strip.paste(cell, (i*out_width+dx, 0))
        strip.save(tmp / (key + ".png"))
        meta[key] = {"frames": n, "cell": [out_width, height], "base_height": 256 if boss else 80}
    (tmp / registry.name).write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp)
        bake(work)
        align(work)
        for item in work.iterdir():
            target = {".png": GAME/"assets/sprites", ".ogv": TARGET, ".json": GAME/"data"}[item.suffix]
            item.replace(target / item.name)
