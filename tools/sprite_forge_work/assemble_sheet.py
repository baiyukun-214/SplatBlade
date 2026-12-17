#!/usr/bin/env python3
"""Put pixel_motion finish drawings back on the fixed 1x cell, join them into a horizontal strip,
write a preview GIF and run QC. Nothing is rescaled: a drawing is only cropped to the cell the
1x base sprite occupied, so the character keeps the base's size and foot line.

Inputs
  --finish-dir   output folder of  pixel_motion.py finish ... --no-trim   (clean/frame_NNN.png, motion.json)
  --frames-dir   output folder of  pixel_motion.py frames                 (frames.json: canvas, spriteAt)
  --base         the approved 1x base sprite (read only): boss 128x128, others 80x80
  --stem/--action  names; cell size is 128 for boss_frost_warden, else 80 (override with --cell)

Outputs (default under tools/sprite_forge_work/runs/<stem>/<action>/export/)
  <stem>_<action>.png          horizontal strip, N cells of cell x cell
  <stem>_<action>_preview.gif  nearest-neighbour enlarged preview on grey, loops
  <stem>_<action>_qc.json      sizes, frame count, colours, alpha, foot line, overflow, verdict

Exit codes: 0 = QC pass, 4 = QC fail (files are still written for inspection), 1 = error.
Writing anywhere inside splatblade_godot/ is refused.
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent            # tools/sprite_forge_work
RUNS = HERE / "runs"
CELL_BY_STEM = {"boss_frost_warden": 128}
FRAME_RANGE = {  # action -> (min, max) drawings, from the batch spec
    "combat_idle": (4, 6), "walk": (6, 6), "run": (6, 6), "attack": (6, 6), "cast": (6, 6),
    "hurt": (3, 4), "recoil": (4, 5),
}
LOOP_ACTIONS = {"combat_idle", "walk", "run"}


class Fail(Exception):
    pass


def rgba(path: Path) -> np.ndarray:
    return np.array(Image.open(path).convert("RGBA"))


def palette_of(img: np.ndarray) -> set[tuple[int, int, int]]:
    op = img[..., 3] > 0
    return {tuple(int(v) for v in c) for c in img[op][:, :3]}


def bbox(img: np.ndarray):
    ys, xs = np.nonzero(img[..., 3] > 0)
    if len(xs) == 0:
        return None
    return int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())


def refuse_assets(path: Path) -> None:
    parts = path.resolve().parts
    if "splatblade_godot" in parts:
        raise Fail(f"refusing to write inside splatblade_godot/: {path}")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--stem", required=True)
    ap.add_argument("--action", required=True, help="output action name: combat_idle, walk, attack, cast, hurt ...")
    ap.add_argument("--finish-dir", required=True, type=Path)
    ap.add_argument("--frames-dir", required=True, type=Path)
    ap.add_argument("--base", required=True, type=Path)
    ap.add_argument("--cell", type=int, help="cell size (default 128 for boss_frost_warden, 80 otherwise)")
    ap.add_argument("--out-dir", type=Path, help="default runs/<stem>/<action>/export")
    ap.add_argument("--gif-scale", type=int, default=4)
    ap.add_argument("--fps", type=float, default=8.0, help="preview fps when finish wrote no durations")
    ap.add_argument("--foot-tolerance", type=int, default=0, help="allowed difference of the lowest opaque row vs base")
    ap.add_argument("--allow-outside-cell", action="store_true",
                    help="report instead of failing when a drawing has pixels outside the fixed cell")
    o = ap.parse_args()

    cell = o.cell or CELL_BY_STEM.get(o.stem, 80)
    out_dir = o.out_dir or (RUNS / o.stem / o.action / "export")
    refuse_assets(out_dir)

    base = rgba(o.base)
    if base.shape[0] != cell or base.shape[1] != cell:
        raise Fail(f"base {o.base} is {base.shape[1]}x{base.shape[0]}, expected {cell}x{cell}")
    base_pal = palette_of(base)
    bb = bbox(base)
    if bb is None:
        raise Fail("base is empty")
    base_foot = bb[3]

    frames_rec = json.loads((o.frames_dir / "frames.json").read_text())
    room_w, room_h = (int(v) for v in frames_rec["canvas"])
    sx, sy = (int(v) for v in frames_rec["spriteAt"])
    motion_path = o.finish_dir / "motion.json"
    motion = json.loads(motion_path.read_text()) if motion_path.is_file() else {}
    trimmed = motion.get("trimmedTo")
    if trimmed:
        raise Fail("finish was run without --no-trim: drawings are cropped to their content and lost the "
                   "sprite position; rerun finish with --no-trim")

    files = sorted((o.finish_dir / "clean").glob("frame_*.png"))
    if not files:
        raise Fail(f"no clean/frame_*.png in {o.finish_dir}")
    durations = motion.get("durationsMs") or [int(round(1000 / o.fps))] * len(files)

    cells, report_frames = [], []
    problems: list[str] = []
    for i, f in enumerate(files):
        img = rgba(f)
        h, w = img.shape[:2]
        if (w, h) != (room_w, room_h):
            raise Fail(f"{f.name} is {w}x{h}, frames.json canvas is {room_w}x{room_h}")
        x0, y0 = sx, sy
        if x0 < 0 or y0 < 0 or x0 + cell > w or y0 + cell > h:
            raise Fail(f"sprite cell at {sx},{sy} of size {cell} does not fit the {w}x{h} room")
        outside = img[..., 3] > 0
        outside[y0:y0 + cell, x0:x0 + cell] = False
        n_out = int(outside.sum())
        out_box = bbox(np.dstack([img[..., :3], np.where(outside, 255, 0).astype(np.uint8)])) if n_out else None
        c = np.ascontiguousarray(img[y0:y0 + cell, x0:x0 + cell])
        # alpha strictly binary
        alpha_vals = sorted(int(v) for v in np.unique(c[..., 3]))
        binary = set(alpha_vals) <= {0, 255}
        if not binary:
            a = c[..., 3]
            c = c.copy()
            c[..., 3] = np.where(a >= 128, 255, 0).astype(np.uint8)
        op = c[..., 3] > 0
        cols = {tuple(int(v) for v in p) for p in c[op][:, :3]}
        off_pal = sorted(cols - base_pal)
        if off_pal:  # snap to nearest base colour, record it
            pal = np.array(sorted(base_pal), dtype=np.int32)
            px = c[op][:, :3].astype(np.int32)
            d = ((px[:, None, :] - pal[None, :, :]) ** 2).sum(-1)
            snapped = pal[d.argmin(1)].astype(np.uint8)
            c = c.copy()
            c[op, :3] = snapped
            op = c[..., 3] > 0
            cols = {tuple(int(v) for v in p) for p in c[op][:, :3]}
        c = c.copy()
        c[~op] = 0  # transparent pixels black, like the base
        cb = bbox(c)
        foot = cb[3] if cb else None
        fr = {
            "index": i, "file": f.name,
            "outsideCellPixels": n_out,
            "outsideCellBBoxInRoom": out_box,
            "alphaValuesBefore": alpha_vals, "alphaBinaryBefore": binary,
            "coloursOutsideBasePaletteBefore": ["#%02x%02x%02x" % p for p in off_pal],
            "colours": len(cols),
            "bbox": cb, "footRow": foot,
            "footRowDeltaVsBase": None if foot is None else foot - base_foot,
            "empty": cb is None,
        }
        if n_out and not o.allow_outside_cell:
            problems.append(f"frame {i}: {n_out} opaque pixels outside the {cell}x{cell} cell (motion leaves the cell)")
        if foot is None:
            problems.append(f"frame {i}: empty")
        elif abs(foot - base_foot) > o.foot_tolerance:
            problems.append(f"frame {i}: foot row {foot} vs base {base_foot}")
        if off_pal:
            problems.append(f"frame {i}: {len(off_pal)} colours outside the base palette were snapped")
        if not binary:
            problems.append(f"frame {i}: alpha was not binary and was thresholded")
        cells.append(c)
        report_frames.append(fr)

    n = len(cells)
    rng = FRAME_RANGE.get(o.action)
    if rng and not (rng[0] <= n <= rng[1]):
        problems.append(f"frame count {n} outside required {rng[0]}..{rng[1]} for {o.action}")

    strip = np.zeros((cell, cell * n, 4), dtype=np.uint8)
    for i, c in enumerate(cells):
        strip[:, i * cell:(i + 1) * cell] = c
    strip_cols = palette_of(strip)
    if not strip_cols <= base_pal:
        problems.append("strip uses colours outside the base palette")
    if not set(int(v) for v in np.unique(strip[..., 3])) <= {0, 255}:
        problems.append("strip alpha not binary")

    out_dir.mkdir(parents=True, exist_ok=True)
    name = f"{o.stem}_{o.action}"
    sheet_path = out_dir / f"{name}.png"
    Image.fromarray(strip, "RGBA").save(sheet_path)

    # preview GIF: nearest enlargement on grey, timing from finish durations
    z = max(1, o.gif_scale)
    gif_frames = []
    for c in cells:
        big = Image.fromarray(c, "RGBA").resize((cell * z, cell * z), Image.NEAREST)
        bg = Image.new("RGBA", big.size, (128, 128, 128, 255))
        bg.alpha_composite(big)
        gif_frames.append(bg.convert("RGB").quantize(colors=255, dither=Image.Dither.NONE))
    gif_path = out_dir / f"{name}_preview.gif"
    durs = [int(d) for d in durations][:n] if len(durations) >= n else [int(round(1000 / o.fps))] * n
    gif_frames[0].save(gif_path, save_all=True, append_images=gif_frames[1:], duration=durs, loop=0,
                       disposal=2)

    qc = {
        "stem": o.stem, "action": o.action,
        "sheet": str(sheet_path), "previewGif": str(gif_path),
        "size": [int(strip.shape[1]), int(strip.shape[0])],
        "cell": [cell, cell], "frames": n,
        "expectedFrames": list(rng) if rng else None,
        "colours": len(strip_cols), "basePaletteSize": len(base_pal),
        "alphaValues": sorted(int(v) for v in np.unique(strip[..., 3])),
        "baseFootRow": base_foot, "baseBBox": bb,
        "loop": o.action in LOOP_ACTIONS,
        "durationsMs": durs,
        "spriteAt": [sx, sy], "roomCanvas": [room_w, room_h],
        "framesDetail": report_frames,
        "problems": problems,
        "verdict": "pass" if not problems else "fail",
        "note": "needs visual review: facing, identity, weapon shape and loop seam are checked by eye",
    }
    qc_path = out_dir / f"{name}_qc.json"
    qc_path.write_text(json.dumps(qc, indent=2, ensure_ascii=False))
    print(json.dumps({k: qc[k] for k in ("sheet", "previewGif", "size", "frames", "colours", "alphaValues",
                                         "verdict", "problems")}, ensure_ascii=False))
    return 0 if not problems else 4


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Fail as e:
        print(f"error: {e}", file=sys.stderr)
        sys.exit(1)
