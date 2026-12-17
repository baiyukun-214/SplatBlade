#!/usr/bin/env python3
"""Re-export selected batch-1 frames using symmetric horizontal and top-only padding
so tall/wide combat poses keep full weapons/halos while preserving exact 1x pixel size
and sole anchoring inside TacticsSpriteAnimator.gd."""
from __future__ import annotations

import json
import shutil
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
SPRITES = ROOT / "splatblade_godot" / "assets" / "sprites"
DATA_META = ROOT / "splatblade_godot" / "data" / "sprite_sheets.json"
RUNS = ROOT / "tools" / "sprite_forge_work" / "runs"

# Actions to re-cut from raw pixel frames (keeps pixel size & sole line unchanged)
REEXPORT_SPECS = [
    ("boss_frost_warden", "walk", 128, (168, 128), [18, 24, 30, 42, 48, 54], 125),
    ("boss_frost_warden", "attack", 128, (200, 160), [16, 24, 36, 52, 68, 84], 130),
    ("boss_frost_warden", "hurt", 128, (164, 128), [0, 32, 56, 72], 120),
    ("enemy_aurora_mage", "cast", 80, (108, 108), [0, 16, 28, 48, 84, 120], 140),
    ("enemy_aurora_mage", "hurt", 80, (80, 80), [0, 62, 70, 88], 120),
    ("enemy_frost_scout", "attack", 80, (108, 80), [0, 48, 62, 68, 74, 84], 120),
]


def load_rgba(path: Path) -> np.ndarray:
    return np.array(Image.open(path).convert("RGBA"))


def snap_to_palette(cell: np.ndarray, base_pal_arr: np.ndarray) -> np.ndarray:
    c = cell.copy()
    alpha = c[..., 3]
    c[..., 3] = np.where(alpha >= 128, 255, 0).astype(np.uint8)
    op = c[..., 3] > 0
    if np.any(op):
        px = c[op][:, :3].astype(np.int32)
        d = ((px[:, None, :] - base_pal_arr[None, :, :]) ** 2).sum(-1)
        c[op, :3] = base_pal_arr[d.argmin(1)].astype(np.uint8)
    c[~op] = 0
    return c


def write_pixel_import(png_path: Path) -> None:
    imp_path = png_path.with_suffix(".png.import")
    if imp_path.exists():
        return
    # Match existing pixel sprite import settings (lossless, no mipmaps)
    tpl_path = SPRITES / "boss_frost_warden.png.import"
    text = tpl_path.read_text()
    import hashlib
    uid_hex = hashlib.md5(png_path.name.encode()).hexdigest()[:12]
    res_hash = hashlib.md5(f"res://assets/sprites/{png_path.name}".encode()).hexdigest()
    ctex = f"res://.godot/imported/{png_path.name}-{res_hash}.ctex"
    lines = []
    for line in text.splitlines():
        if line.startswith("uid="):
            lines.append(f'uid="uid://sf{uid_hex}"')
        elif line.startswith("path="):
            lines.append(f'path="{ctex}"')
        elif line.startswith("source_file="):
            lines.append(f'source_file="res://assets/sprites/{png_path.name}"')
        elif line.startswith("dest_files="):
            lines.append(f'dest_files=["{ctex}"]')
        else:
            lines.append(line)
    imp_path.write_text("\n".join(lines) + "\n")


def main() -> None:
    sheet_meta: dict[str, dict] = {}
    if DATA_META.is_file():
        sheet_meta = json.loads(DATA_META.read_text())

    review_rows = []
    summary = []

    for unit, action, base_cell, (cw, ch), frame_idxs, dur_ms in REEXPORT_SPECS:
        base_img = load_rgba(SPRITES / f"{unit}.png")
        op = base_img[..., 3] > 0
        pal_set = {tuple(int(v) for v in p) for p in base_img[op][:, :3]}
        pal_arr = np.array(sorted(pal_set), dtype=np.int32)

        fdir = RUNS / unit / action / "frames"
        fmeta = json.loads((fdir / "frames.json").read_text())
        sx, sy = (int(v) for v in fmeta["spriteAt"])
        files = sorted((fdir / "frames").glob("*.png"))

        pad_x = (cw - base_cell) // 2
        pad_top = ch - base_cell
        x0 = sx - pad_x
        y0 = sy - pad_top
        x1 = x0 + cw
        y1 = y0 + ch
        assert x0 >= 0 and y0 >= 0, f"{unit}_{action} crop out of room bounds ({x0},{y0})"

        cells = []
        for idx in frame_idxs:
            raw = load_rgba(files[idx])
            assert x1 <= raw.shape[1] and y1 <= raw.shape[0], f"{unit}_{action} crop right/bottom out of room"
            cropped = raw[y0:y1, x0:x1]
            # Check if frame content touches outside crop box in original room
            outside = raw[..., 3] > 0
            outside[y0:y1, x0:x1] = False
            n_out = int(outside.sum())
            if n_out > 0:
                print(f"WARNING: {unit}_{action} frame {idx} still has {n_out} pixels outside {cw}x{ch}!")
            cells.append(snap_to_palette(cropped, pal_arr))

        n = len(cells)
        strip = np.zeros((ch, cw * n, 4), dtype=np.uint8)
        for i, c in enumerate(cells):
            strip[:, i * cw:(i + 1) * cw] = c

        strip_cols = {tuple(int(v) for v in p) for p in strip[strip[..., 3] > 0][:, :3]}
        alpha_vals = sorted(int(v) for v in np.unique(strip[..., 3]))
        assert len(strip_cols) <= 48 and strip_cols <= pal_set
        assert set(alpha_vals) <= {0, 255}

        stem_action = f"{unit}_{action}"
        exp_dir = RUNS / unit / action / "export_wide"
        exp_dir.mkdir(parents=True, exist_ok=True)
        out_png = exp_dir / f"{stem_action}.png"
        Image.fromarray(strip, "RGBA").save(out_png)

        # Save GIF preview (4x)
        z = 4
        gif_frames = []
        for c in cells:
            big = Image.fromarray(c, "RGBA").resize((cw * z, ch * z), Image.NEAREST)
            bg = Image.new("RGBA", big.size, (96, 108, 128, 255))
            bg.alpha_composite(big)
            gif_frames.append(bg.convert("RGB").quantize(colors=255, dither=Image.Dither.NONE))
        gif_path = exp_dir / f"{stem_action}_preview.gif"
        gif_frames[0].save(gif_path, save_all=True, append_images=gif_frames[1:], duration=[dur_ms] * n, loop=0, disposal=2)

        # Copy to Godot sprites + register in sprite_sheets.json if non-square
        dest_png = SPRITES / f"{stem_action}.png"
        shutil.copy2(out_png, dest_png)

        if cw != base_cell or ch != base_cell:
            sheet_meta[stem_action] = {
                "frames": n,
                "cell": [cw, ch],
                "base_height": base_cell,
            }
        else:
            sheet_meta.pop(stem_action, None)

        summary.append({
            "file": stem_action + ".png",
            "sheet_size": f"{cw * n}x{ch}",
            "cell": f"{cw}x{ch}",
            "frames": n,
            "colors": len(strip_cols),
            "alpha": alpha_vals,
            "picked": frame_idxs,
            "gif": str(gif_path.relative_to(ROOT)),
        })
        review_rows.append((stem_action, cells, cw, ch, base_cell, pad_x, pad_top))

    # Ensure all batch-1 sprites have lossless pixel .import sidecars
    for unit in ("boss_frost_warden", "enemy_aurora_mage", "enemy_frost_scout"):
        for act in ("combat_idle", "walk", "attack", "cast", "hurt"):
            p = SPRITES / f"{unit}_{act}.png"
            if p.is_file():
                write_pixel_import(p)

    DATA_META.write_text(json.dumps(sheet_meta, indent=2, ensure_ascii=False) + "\n")

    # Compose visual review sheet at 2x scale
    scale = 2
    pad = 12
    row_h = max(ch * scale + 28 for _, _, _, ch, _, _, _ in review_rows)
    max_w = max(len(cells) * cw * scale for _, cells, cw, _, _, _, _ in review_rows) + 280
    board = Image.new("RGBA", (max_w, len(review_rows) * row_h + pad), (28, 34, 46, 255))
    draw = ImageDraw.Draw(board)
    for r_i, (label, cells, cw, ch, base_c, px, pt) in enumerate(review_rows):
        y = r_i * row_h + 24
        draw.text((12, y - 16), f"{label} ({cw}x{ch}, {len(cells)}f)", fill=(240, 220, 150, 255))
        for f_i, c in enumerate(cells):
            x = 12 + f_i * (cw * scale + 4)
            cell_im = Image.fromarray(c, "RGBA").resize((cw * scale, ch * scale), Image.NEAREST)
            draw.rectangle([x, y, x + cw * scale - 1, y + ch * scale - 1], outline=(70, 90, 115, 180))
            draw.rectangle([x + px * scale, y + pt * scale, x + (px + base_c) * scale - 1, y + (pt + base_c) * scale - 1], outline=(80, 200, 230, 110))
            board.alpha_composite(cell_im, (x, y))
    board.save(RUNS / "batch1_reexport_review.png")
    print(json.dumps(summary, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
