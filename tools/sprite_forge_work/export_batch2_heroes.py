#!/usr/bin/env python3
"""Batch-2 hero tactics sheet export: expanded cells, master palette, foot-locked."""
from __future__ import annotations

import hashlib
import json
import shutil
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
SPRITES = ROOT / "splatblade_godot" / "assets" / "sprites"
DATA_META = ROOT / "splatblade_godot" / "data" / "sprite_sheets.json"
RUNS = ROOT / "tools" / "sprite_forge_work" / "runs"
MASTERS = ROOT / "tools" / "sprite_forge_work" / "masters"
REVIEW = RUNS / "_hero_view"

# (unit, action, (cw, ch), frame_idxs, gif_ms)
# base_cell always 80 for heroes
SPECS = [
    # hero_ash
    ("hero_ash", "combat_idle", (80, 80), [0, 12, 24, 36, 48, 60], 140),
    ("hero_ash", "walk", (90, 80), [18, 26, 34, 42, 50, 58], 120),
    ("hero_ash", "run", (80, 80), [16, 32, 48, 64, 80, 96], 90),
    ("hero_ash", "attack", (116, 86), [0, 24, 32, 56, 72, 80], 110),
    ("hero_ash", "recoil", (102, 80), [48, 56, 64, 72, 80], 120),
    # hero_lyra
    ("hero_lyra", "combat_idle", (80, 80), [0, 12, 24, 36, 48, 60], 140),
    ("hero_lyra", "walk", (80, 84), [8, 16, 24, 32, 40, 48], 120),
    ("hero_lyra", "run", (80, 94), [16, 24, 32, 40, 48, 56], 90),
    ("hero_lyra", "cast", (80, 108), [0, 16, 24, 34, 50, 76], 120),
    ("hero_lyra", "recoil", (80, 88), [12, 20, 28, 36, 48], 120),
    # hero_mia
    ("hero_mia", "combat_idle", (80, 80), [0, 12, 24, 36, 48, 60], 140),
    ("hero_mia", "walk", (80, 80), [8, 16, 24, 32, 40, 48], 120),
    ("hero_mia", "run", (80, 80), [16, 28, 40, 52, 64, 76], 90),
    ("hero_mia", "cast", (80, 80), [0, 20, 36, 52, 64, 84], 120),
    ("hero_mia", "recoil", (80, 80), [40, 48, 56, 64, 72], 120),
    # hero_baldo
    ("hero_baldo", "combat_idle", (80, 80), [0, 12, 24, 36, 48, 60], 140),
    ("hero_baldo", "walk", (80, 80), [8, 16, 24, 32, 40, 48], 120),
    ("hero_baldo", "run", (84, 80), [20, 36, 48, 64, 80, 92], 90),
    ("hero_baldo", "attack", (94, 90), [0, 20, 30, 40, 60, 72], 110),
    ("hero_baldo", "recoil", (96, 80), [8, 12, 16, 20, 28], 120),
    # hero_luna
    ("hero_luna", "combat_idle", (80, 80), [0, 12, 24, 36, 48, 60], 140),
    ("hero_luna", "walk", (80, 80), [8, 16, 24, 32, 40, 48], 120),
    ("hero_luna", "run", (80, 80), [16, 28, 40, 52, 64, 72], 90),
    ("hero_luna", "attack", (114, 80), [24, 32, 34, 50, 56, 64], 110),
    ("hero_luna", "hurt", (110, 80), [36, 40, 45, 56], 130),
]

BASE_CELL = 80
HEROES = ["hero_ash", "hero_lyra", "hero_mia", "hero_baldo", "hero_luna"]


def load_rgba(path: Path) -> np.ndarray:
    return np.array(Image.open(path).convert("RGBA"))


def master_palette(unit: str) -> tuple[set[tuple[int, int, int]], np.ndarray]:
    img = load_rgba(MASTERS / f"{unit}_1x.png")
    op = img[..., 3] > 0
    pal = {tuple(int(v) for v in p) for p in img[op][:, :3]}
    arr = np.array(sorted(pal), dtype=np.int32)
    return pal, arr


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
    tpl_path = SPRITES / "hero_ash.png.import"
    if not tpl_path.is_file():
        tpl_path = SPRITES / "boss_frost_warden.png.import"
    text = tpl_path.read_text()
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
    # Always rewrite so remapped paths stay consistent after overwrite
    imp_path.write_text("\n".join(lines) + "\n")


def export_one(unit, action, cw, ch, frame_idxs, dur_ms, pal_set, pal_arr):
    fdir = RUNS / unit / action / "frames"
    fmeta = json.loads((fdir / "frames.json").read_text())
    sx, sy = (int(v) for v in fmeta["spriteAt"])
    files = sorted((fdir / "frames").glob("*.png"))
    pad_x = (cw - BASE_CELL) // 2
    pad_top = ch - BASE_CELL
    x0 = sx - pad_x
    y0 = sy - pad_top
    x1 = x0 + cw
    y1 = y0 + ch
    if x0 < 0 or y0 < 0:
        raise SystemExit(f"{unit}_{action} crop origin negative ({x0},{y0})")

    cells = []
    outside_notes = []
    for idx in frame_idxs:
        raw = load_rgba(files[idx])
        if x1 > raw.shape[1] or y1 > raw.shape[0]:
            raise SystemExit(
                f"{unit}_{action} f{idx} crop {(x0,y0,x1,y1)} exceeds room {raw.shape[1]}x{raw.shape[0]}"
            )
        cropped = raw[y0:y1, x0:x1]
        outside = raw[..., 3] > 0
        outside[y0:y1, x0:x1] = False
        n_out = int(outside.sum())
        if n_out > 0:
            outside_notes.append((idx, n_out))
        cells.append(snap_to_palette(cropped, pal_arr))

    n = len(cells)
    strip = np.zeros((ch, cw * n, 4), dtype=np.uint8)
    for i, c in enumerate(cells):
        strip[:, i * cw : (i + 1) * cw] = c

    strip_cols = {tuple(int(v) for v in p) for p in strip[strip[..., 3] > 0][:, :3]}
    alpha_vals = sorted(int(v) for v in np.unique(strip[..., 3]))
    assert len(strip_cols) <= 48, f"{unit}_{action} colours {len(strip_cols)}"
    assert strip_cols <= pal_set, f"{unit}_{action} palette drift {strip_cols - pal_set}"
    assert set(alpha_vals) <= {0, 255}, f"{unit}_{action} alpha {alpha_vals}"

    stem_action = f"{unit}_{action}"
    exp_dir = RUNS / unit / action / "export_wide"
    exp_dir.mkdir(parents=True, exist_ok=True)
    out_png = exp_dir / f"{stem_action}.png"
    Image.fromarray(strip, "RGBA").save(out_png)

    z = 4
    gif_frames = []
    for c in cells:
        big = Image.fromarray(c, "RGBA").resize((cw * z, ch * z), Image.NEAREST)
        bg = Image.new("RGBA", big.size, (96, 108, 128, 255))
        bg.alpha_composite(big)
        gif_frames.append(bg.convert("RGB").quantize(colors=255, dither=Image.Dither.NONE))
    gif_path = exp_dir / f"{stem_action}_preview.gif"
    gif_frames[0].save(
        gif_path,
        save_all=True,
        append_images=gif_frames[1:],
        duration=[dur_ms] * n,
        loop=0,
        disposal=2,
    )

    dest_png = SPRITES / f"{stem_action}.png"
    shutil.copy2(out_png, dest_png)
    write_pixel_import(dest_png)

    return {
        "file": stem_action + ".png",
        "stem": stem_action,
        "sheet_size": f"{cw * n}x{ch}",
        "cell": [cw, ch],
        "frames": n,
        "colors": len(strip_cols),
        "alpha": alpha_vals,
        "picked": frame_idxs,
        "gif": str(gif_path.relative_to(ROOT)),
        "outside": outside_notes,
        "cells": cells,
        "pad_x": pad_x,
        "pad_top": pad_top,
    }


def main() -> None:
    sheet_meta: dict = {}
    if DATA_META.is_file():
        sheet_meta = json.loads(DATA_META.read_text())

    # Preserve batch-1 keys; remove only hero keys we may rewrite to 80x80
    hero_keys_written = []
    summary = []
    by_hero: dict[str, list] = {h: [] for h in HEROES}
    palettes = {h: master_palette(h) for h in HEROES}

    for unit, action, (cw, ch), frame_idxs, dur_ms in SPECS:
        pal_set, pal_arr = palettes[unit]
        rec = export_one(unit, action, cw, ch, frame_idxs, dur_ms, pal_set, pal_arr)
        stem = rec["stem"]
        hero_keys_written.append(stem)
        if cw != BASE_CELL or ch != BASE_CELL:
            sheet_meta[stem] = {
                "frames": rec["frames"],
                "cell": [cw, ch],
                "base_height": BASE_CELL,
            }
        else:
            sheet_meta.pop(stem, None)
        summary.append({k: v for k, v in rec.items() if k != "cells"})
        by_hero[unit].append(rec)
        print(
            f"OK {stem} {rec['sheet_size']} cell {cw}x{ch} colors={rec['colors']} "
            f"outside={rec['outside']}"
        )

    DATA_META.write_text(json.dumps(sheet_meta, indent=2, ensure_ascii=False) + "\n")

    # Replace hero bases after full set exported (QC assertions already passed)
    base_md5 = []
    for unit in HEROES:
        src = MASTERS / f"{unit}_1x.png"
        dst = SPRITES / f"{unit}.png"
        shutil.copy2(src, dst)
        write_pixel_import(dst)
        import hashlib as hl

        def md5(p):
            return hl.md5(p.read_bytes()).hexdigest()

        base_md5.append({"unit": unit, "master_md5": md5(src), "dest_md5": md5(dst), "match": md5(src) == md5(dst)})
        print(f"BASE {unit} replaced match={base_md5[-1]['match']}")

    # Review boards per hero
    scale = 2
    board_paths = []
    for unit in HEROES:
        rows = by_hero[unit]
        label_h = 22
        row_gap = 10
        row_heights = [ch * scale + label_h + 8 for *_, ch in [(0, r["cell"][1]) for r in rows]]
        # fix
        row_heights = [r["cell"][1] * scale + label_h + 8 for r in rows]
        max_w = max(12 + len(r["cells"]) * (r["cell"][0] * scale + 4) + 200 for r in rows)
        total_h = sum(row_heights) + row_gap * (len(rows) + 1)
        board = Image.new("RGBA", (max_w, total_h), (28, 34, 46, 255))
        draw = ImageDraw.Draw(board)
        y = row_gap
        for r in rows:
            cw, ch = r["cell"]
            px, pt = r["pad_x"], r["pad_top"]
            draw.text(
                (12, y),
                f"{r['stem']}  cell {cw}x{ch}  frames {r['picked']}  colors {r['colors']}",
                fill=(240, 220, 150, 255),
            )
            y += label_h
            for f_i, c in enumerate(r["cells"]):
                x = 12 + f_i * (cw * scale + 4)
                cell_im = Image.fromarray(c, "RGBA").resize((cw * scale, ch * scale), Image.NEAREST)
                draw.rectangle([x, y, x + cw * scale - 1, y + ch * scale - 1], outline=(70, 90, 115, 180))
                # original 80 box
                draw.rectangle(
                    [
                        x + px * scale,
                        y + pt * scale,
                        x + (px + BASE_CELL) * scale - 1,
                        y + (pt + BASE_CELL) * scale - 1,
                    ],
                    outline=(80, 200, 230, 200),
                )
                board.alpha_composite(cell_im, (x, y))
            y += ch * scale + row_gap
        out = REVIEW / f"batch2_review_{unit}.png"
        board.save(out)
        board_paths.append(str(out))
        print("REVIEW", out)

    report = {
        "summary": summary,
        "bases": base_md5,
        "sprite_sheets": sheet_meta,
        "review_boards": board_paths,
    }
    (REVIEW / "batch2_export_report.json").write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n")
    print(json.dumps({"bases": base_md5, "n_sheets": len(summary), "registered": [k for k,v in sheet_meta.items() if k.startswith('hero_')]}, indent=2))


if __name__ == "__main__":
    main()
