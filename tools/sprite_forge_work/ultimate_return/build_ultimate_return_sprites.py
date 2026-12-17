#!/usr/bin/env python3
"""Reproducible Agent Sprite Forge build & validation script for Luna & Baldo ultimate-return sheets.

Reads:
  - tools/sprite_forge_work/ultimate_return/sources/hero_{luna,baldo}_ultimate_src_3x2.png
  - splatblade_godot/assets/sprites/hero_{luna,baldo}.png (palette & base_height=80 reference only; untouched)
Writes (offline pilot directory only, never touches splatblade_godot/):
  - tools/sprite_forge_work/ultimate_return/hero_luna_ultimate.png
  - tools/sprite_forge_work/ultimate_return/hero_baldo_ultimate.png
  - tools/sprite_forge_work/ultimate_return/ultimate_return_metadata.json
"""
from __future__ import annotations

import json
import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

OUT_DIR = Path(__file__).resolve().parent
SRC_DIR = OUT_DIR / "sources"
REPO_ROOT = OUT_DIR.parents[2]
SPRITES_DIR = REPO_ROOT / "splatblade_godot" / "assets" / "sprites"


def chroma_key_magenta(im: Image.Image) -> Image.Image:
    """Remove solid #FF00FF background and magenta fringe cleanly."""
    arr = np.array(im.convert("RGBA"), dtype=np.int16)
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    magenta_score = np.minimum(r, b) - g
    is_bg = (
        ((r > 180) & (b > 180) & (g < 110))
        | ((magenta_score > 75) & (r > 120) & (b > 120))
    )
    arr[is_bg] = [0, 0, 0, 0]
    arr[~is_bg, 3] = 255
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def remove_magenta_halo_1x(im: Image.Image) -> Image.Image:
    """Drop any residual 1px magenta-tinted fringe pixels after downsampling."""
    arr = np.array(im, dtype=np.int16)
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    fringe = (a > 0) & (np.minimum(r, b) - g > 55) & (r > 100) & (b > 100)
    arr[fringe] = [0, 0, 0, 0]
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def split_3x2_cells(src_path: Path) -> list[Image.Image]:
    """Split a 3x2 generated sheet into 6 cropped RGBA pose images (F0..F5)."""
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    wm = max(60, round(w * 0.06))
    arr = np.array(im)
    arr[h - wm : h, w - wm : w] = [255, 0, 255, 255]
    im = Image.fromarray(arr, "RGBA")

    cw, ch = w // 3, h // 2
    cells = []
    for row in range(2):
        for col in range(3):
            cell = im.crop((col * cw, row * ch, (col + 1) * cw, (row + 1) * ch))
            cells.append(chroma_key_magenta(cell))
    return cells


def downsample_cell_crisp(cell: Image.Image, scale: float) -> Image.Image:
    """Downsample RGBA pose cleanly while keeping sharp pixel-art edges and binary alpha."""
    w, h = cell.size
    nw = max(1, round(w * scale))
    nh = max(1, round(h * scale))
    rgb_near = cell.convert("RGB").resize((nw, nh), Image.Resampling.NEAREST)
    a_box = cell.getchannel("A").resize((nw, nh), Image.Resampling.BOX)
    a_arr = np.array(a_box)
    rgb_arr = np.array(rgb_near)
    a_near = np.array(cell.getchannel("A").resize((nw, nh), Image.Resampling.NEAREST))

    out = np.zeros((nh, nw, 4), dtype=np.uint8)
    mask = (a_arr >= 100) | (a_near >= 128)

    cell_arr = np.array(cell, dtype=np.float32)
    alpha_f = (cell_arr[:, :, 3:4] > 0).astype(np.float32)
    premul = cell_arr[:, :, :3] * alpha_f
    premul_r = np.array(Image.fromarray(premul[:, :, 0]).resize((nw, nh), Image.Resampling.BOX))
    premul_g = np.array(Image.fromarray(premul[:, :, 1]).resize((nw, nh), Image.Resampling.BOX))
    premul_b = np.array(Image.fromarray(premul[:, :, 2]).resize((nw, nh), Image.Resampling.BOX))
    cov = np.array(Image.fromarray(alpha_f[:, :, 0]).resize((nw, nh), Image.Resampling.BOX))
    cov_safe = np.maximum(cov, 1e-4)
    box_rgb = np.stack([premul_r / cov_safe, premul_g / cov_safe, premul_b / cov_safe], axis=-1)
    box_rgb = np.clip(np.round(box_rgb), 0, 255).astype(np.uint8)

    use_near = a_near >= 128
    final_rgb = np.where(use_near[:, :, None], rgb_arr, box_rgb)
    out[mask, :3] = final_rgb[mask]
    out[mask, 3] = 255
    return remove_magenta_halo_1x(Image.fromarray(out, "RGBA"))


def quantize_strip_with_effects(
    cells: list[Image.Image],
    base_pal: list[tuple[int, int, int]],
    protected_fx: list[tuple[int, int, int]],
    max_colors: int = 48,
) -> list[Image.Image]:
    """Lock all pixels to <=48 colors: base hero palette + protected local FX colors."""
    fx_extra = [c for c in protected_fx if c not in base_pal]
    target_base_n = max_colors - len(fx_extra)
    base_arr = np.array(base_pal, dtype=np.int32)
    freq = np.zeros(len(base_pal), dtype=np.int64)
    for cell in cells:
        arr = np.array(cell)
        pts = arr[arr[:, :, 3] > 0][:, :3].astype(np.int32)
        if len(pts) == 0:
            continue
        d2 = ((pts[:, None, :] - base_arr[None, :, :]) ** 2).sum(axis=2)
        np.add.at(freq, d2.argmin(axis=1), 1)

    active = list(range(len(base_pal)))
    freq_dict = {i: int(freq[i]) for i in active}
    while len(active) > target_base_n:
        best_pair = None
        best_cost = 10**18
        for a_i in range(len(active)):
            i = active[a_i]
            c1 = base_pal[i]
            for a_j in range(a_i + 1, len(active)):
                j = active[a_j]
                c2 = base_pal[j]
                d2 = (c1[0] - c2[0]) ** 2 + (c1[1] - c2[1]) ** 2 + (c1[2] - c2[2]) ** 2
                w = min(freq_dict[i], freq_dict[j]) + 1
                cost = d2 * (1.0 + 0.02 * w)
                if cost < best_cost:
                    best_cost = cost
                    best_pair = (i, j)
        i, j = best_pair
        keep = i if freq_dict[i] >= freq_dict[j] else j
        drop = j if keep == i else i
        freq_dict[keep] += freq_dict[drop]
        active.remove(drop)

    final_pal = [base_pal[i] for i in active] + fx_extra
    pal_arr = np.array(final_pal, dtype=np.int32)

    out_cells = []
    for cell in cells:
        arr = np.array(cell)
        out = np.zeros_like(arr)
        mask = arr[:, :, 3] >= 128
        pts = arr[mask][:, :3].astype(np.int32)
        if len(pts):
            diff = pts[:, None, :] - pal_arr[None, :, :]
            d2 = 2 * diff[:, :, 0] ** 2 + 4 * diff[:, :, 1] ** 2 + 3 * diff[:, :, 2] ** 2
            nearest = pal_arr[d2.argmin(axis=1)].astype(np.uint8)
            out[mask, :3] = nearest
            out[mask, 3] = 255
        out_cells.append(Image.fromarray(out, "RGBA"))
    return out_cells


def find_body_foot_x(im: Image.Image, anchor_rear_boot: bool = False) -> float:
    """Compute stable foot-anchor X center from character boots."""
    arr = np.array(im)
    a = arr[:, :, 3] > 0
    ys, xs = np.where(a)
    if len(ys) == 0:
        return im.width / 2.0
    bot_y = int(ys.max())
    if anchor_rear_boot:
        sub_y0 = max(0, bot_y - 7)
        sub_a = a[sub_y0 : bot_y + 1, :]
        left_cols = np.where(sub_a.any(axis=0))[0]
        if len(left_cols):
            rear_start = int(left_cols[0])
            rear_boot = left_cols[left_cols <= rear_start + 10]
            return float(rear_boot.mean()) + 16.0
    sub_y0 = max(0, bot_y - 5)
    sub_a = a[sub_y0 : bot_y + 1, :]
    fxs = np.where(sub_a)[1]
    if len(fxs) == 0:
        fxs = np.where(a[bot_y : bot_y + 1, :])[1]
    return 0.5 * (float(fxs.min()) + float(fxs.max()))


def build_hero_ultimate(
    name: str,
    src_path: Path,
    ref_1x_path: Path,
    protected_fx: list[tuple[int, int, int]],
    target_f5_height: int,
    anchor_rear_boot: bool = False,
) -> dict:
    ref = Image.open(ref_1x_path).convert("RGBA")
    base_h = ref.size[1]
    base_bot = ref.getbbox()[3]
    assert base_h == 80 and (base_h - base_bot) == 4
    base_pal = sorted({p[:3] for p in ref.getdata() if p[3] > 0})
    raw_cells = split_3x2_cells(src_path)

    f5_bb = raw_cells[5].getbbox()
    f5_h = f5_bb[3] - f5_bb[1]
    scale = target_f5_height / float(f5_h)
    ds_cells = [downsample_cell_crisp(c, scale) for c in raw_cells]

    infos = []
    for c in ds_cells:
        bb = c.getbbox()
        crop = c.crop(bb)
        fx = find_body_foot_x(crop, anchor_rear_boot=anchor_rear_boot)
        infos.append((crop, fx, crop.width, crop.height))

    max_left = max(math.ceil(fx) for _, fx, _, _ in infos)
    max_right = max(math.ceil(w - fx) for _, fx, w, _ in infos)
    max_h = max(h for _, _, _, h in infos)

    half_w = max(max_left, max_right) + 6
    cw = max(100, ((half_w * 2 + 3) // 4) * 4)
    ch = max(80, ((max_h + 8 + 3) // 4) * 4)
    anchor_x = cw // 2
    expected_bot = ch - (base_h - base_bot)

    placed_cells = []
    for i, (crop, fx, w, h) in enumerate(infos):
        canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        px_x = max(2, min(cw - 2 - w, round(anchor_x - fx)))
        px_y = expected_bot - h
        assert px_y >= 2, f"{name} F{i} top margin {px_y} < 2"
        canvas.paste(crop, (px_x, px_y))
        placed_cells.append(canvas)

    q_cells = quantize_strip_with_effects(placed_cells, base_pal, protected_fx, max_colors=48)
    strip = Image.new("RGBA", (cw * 6, ch), (0, 0, 0, 0))
    for i, c in enumerate(q_cells):
        strip.paste(c, (i * cw, 0))

    out_png = OUT_DIR / f"{name}.png"
    strip.save(out_png)

    # Full test_job_actions.py rule assertions
    cols = {p[:3] for p in strip.getdata() if p[3] > 0}
    alphas = {p[3] for p in strip.getdata()}
    assert strip.mode == "RGBA"
    assert strip.size == (cw * 6, ch)
    assert len(cols) <= 48, f"colors={len(cols)} > 48"
    assert alphas <= {0, 255}, f"alphas={alphas}"
    assert len({c.tobytes() for c in q_cells}) == 6, "duplicate frames"
    margins = []
    for i, c in enumerate(q_cells):
        l, t, r, b = c.getbbox()
        assert min(l, t, cw - r) >= 2
        assert b == expected_bot
        margins.append({"frame": i, "left": l, "top": t, "right": cw - r, "bottom": ch - b})

    return {
        "name": name,
        "frames": 6,
        "cell": [cw, ch],
        "base_height": 80,
        "foot_anchor": [anchor_x, expected_bot],
        "color_count": len(cols),
        "alphas": sorted(alphas),
        "margins": margins,
        "source_file": f"tools/sprite_forge_work/ultimate_return/sources/{src_path.name}",
    }


def main() -> None:
    luna = build_hero_ultimate(
        name="hero_luna_ultimate",
        src_path=SRC_DIR / "hero_luna_ultimate_src_3x2.png",
        ref_1x_path=SPRITES_DIR / "hero_luna.png",
        protected_fx=[(252, 255, 255), (176, 242, 255), (96, 206, 246)],
        target_f5_height=68,
        anchor_rear_boot=False,
    )
    luna.update({
        "release_frame": 2,
        "release_window_frames": [2, 3],
        "battle_trigger_sec": 0.19,
        "cutin_video": "splatblade_godot/assets/videos/ultimate/luna.ogv",
    })

    baldo = build_hero_ultimate(
        name="hero_baldo_ultimate",
        src_path=SRC_DIR / "hero_baldo_ultimate_src_3x2.png",
        ref_1x_path=SPRITES_DIR / "hero_baldo.png",
        protected_fx=[(255, 250, 210), (255, 196, 62), (242, 108, 28)],
        target_f5_height=63,
        anchor_rear_boot=True,
    )
    baldo.update({
        "release_frame": 3,
        "release_window_frames": [2, 3],
        "battle_trigger_sec": 0.28,
        "cutin_video": "splatblade_godot/assets/videos/ultimate/baldo.ogv",
    })

    meta = {
        "preview_fps": 14,
        "sprite_sheets_entries": {
            "hero_luna_ultimate": {"frames": 6, "cell": luna["cell"], "base_height": 80},
            "hero_baldo_ultimate": {"frames": 6, "cell": baldo["cell"], "base_height": 80},
        },
        "details": {
            "hero_luna_ultimate": luna,
            "hero_baldo_ultimate": baldo,
        },
    }
    (OUT_DIR / "ultimate_return_metadata.json").write_text(
        json.dumps(meta, indent=2, ensure_ascii=False) + "\n"
    )
    for item in (luna, baldo):
        print(f"PASS {item['name']}.png: cell={item['cell']} frames=6 base_h=80 colors={item['color_count']} alphas={item['alphas']} foot_anchor={item['foot_anchor']} release=F{item['release_frame']}")


if __name__ == "__main__":
    main()
