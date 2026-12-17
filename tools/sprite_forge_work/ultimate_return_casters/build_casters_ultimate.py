#!/usr/bin/env python3
"""Reproducible Agent Sprite Forge build & validation script for Lyra & Mia ultimate-return sheets.

Reads (read-only):
  - tools/sprite_forge_work/ultimate_return_casters/sources/hero_{lyra,mia}_ultimate_src_3x2.png
  - splatblade_godot/assets/sprites/hero_{lyra,mia}_combat_idle.png (F0 palette, scale & foot-anchor reference)
Writes (offline caster pilot directory only; never touches splatblade_godot/ or ultimate_return/):
  - tools/sprite_forge_work/ultimate_return_casters/hero_lyra_ultimate.png
  - tools/sprite_forge_work/ultimate_return_casters/hero_mia_ultimate.png
  - tools/sprite_forge_work/ultimate_return_casters/ultimate_return_casters_metadata.json
"""
from __future__ import annotations

import json
import math
from pathlib import Path
import numpy as np
from PIL import Image

OUT_DIR = Path(__file__).resolve().parent
SRC_DIR = OUT_DIR / "sources"
REPO_ROOT = OUT_DIR.parents[2]
SPRITES_DIR = REPO_ROOT / "splatblade_godot" / "assets" / "sprites"


def chroma_key_magenta(im: Image.Image) -> Image.Image:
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
    arr = np.array(im, dtype=np.int16)
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    fringe = (a > 0) & (np.minimum(r, b) - g > 55) & (r > 100) & (b > 100)
    arr[fringe] = [0, 0, 0, 0]
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def split_3x2_cells(src_path: Path) -> list[Image.Image]:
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


def find_boot_midpoint_x(im: Image.Image) -> float:
    arr = np.array(im)
    a = arr[:, :, 3] > 0
    ys, xs = np.where(a)
    if len(ys) == 0:
        return im.width / 2.0
    bot_y = int(ys.max())
    sub = a[max(0, bot_y - 5) : bot_y + 1, :]
    col_counts = sub.sum(axis=0)
    runs = []
    in_run = False
    start = 0
    for x in range(len(col_counts)):
        if col_counts[x] >= 2:
            if not in_run:
                start = x
                in_run = True
        else:
            if in_run:
                runs.append((start, x - 1))
                in_run = False
    if in_run:
        runs.append((start, len(col_counts) - 1))
    boot_runs = [r for r in runs if (r[1] - r[0] + 1) >= 3]
    if not boot_runs:
        boot_runs = runs
    if not boot_runs:
        fxs = np.where(sub)[1]
        return 0.5 * (float(fxs.min()) + float(fxs.max()))
    if len(boot_runs) > 2:
        boot_runs = boot_runs[-2:]
    return 0.5 * (boot_runs[0][0] + boot_runs[-1][1])


def build_caster_ultimate(
    name: str,
    src_path: Path,
    combat_idle_path: Path,
    protected_fx: list[tuple[int, int, int]],
    target_f5_height: int,
) -> dict:
    idle_strip = Image.open(combat_idle_path).convert("RGBA")
    idle_f0 = idle_strip.crop((0, 0, 80, 80))
    base_h = idle_f0.size[1]
    base_bot = idle_f0.getbbox()[3]
    assert base_h == 80 and (base_h - base_bot) == 4
    base_pal = sorted({p[:3] for p in idle_f0.getdata() if p[3] > 0})
    idle_foot_x = find_boot_midpoint_x(idle_f0)
    idle_foot_offset = idle_foot_x - 40.0

    raw_cells = split_3x2_cells(src_path)
    f5_bb = raw_cells[5].getbbox()
    f5_h = f5_bb[3] - f5_bb[1]
    scale = target_f5_height / float(f5_h)
    ds_cells = [downsample_cell_crisp(c, scale) for c in raw_cells]

    infos = []
    for c in ds_cells:
        bb = c.getbbox()
        crop = c.crop(bb)
        fx = find_boot_midpoint_x(crop)
        infos.append((crop, fx, crop.width, crop.height))

    max_left_from_center = max(math.ceil(fx - idle_foot_offset) for _, fx, _, _ in infos)
    max_right_from_center = max(math.ceil((w - fx) + idle_foot_offset) for _, fx, w, _ in infos)
    max_h = max(h for _, _, _, h in infos)

    half_w = max(max_left_from_center, max_right_from_center) + 6
    cw = max(100, ((half_w * 2 + 3) // 4) * 4)
    ch = max(80, ((max_h + 8 + 3) // 4) * 4)
    target_foot_x = round(cw / 2.0 + idle_foot_offset)
    expected_bot = ch - (base_h - base_bot)

    placed_cells = []
    for i, (crop, fx, w, h) in enumerate(infos):
        canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
        px_x = max(2, min(cw - 2 - w, round(target_foot_x - fx)))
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

    # Full test_job_actions.py assertions
    cols = {p[:3] for p in strip.getdata() if p[3] > 0}
    alphas = {p[3] for p in strip.getdata()}
    assert strip.mode == "RGBA"
    assert strip.size == (cw * 6, ch)
    assert len(cols) <= 48
    assert alphas <= {0, 255}
    assert len({c.tobytes() for c in q_cells}) == 6
    margins = []
    for i, c in enumerate(q_cells):
        l, t, r, b = c.getbbox()
        assert min(l, t, cw - r) >= 2
        assert b == expected_bot
        margins.append({"frame": i, "left": l, "top": t, "right": cw - r, "bottom": ch - b})

    idle_pad = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    idle_pad.paste(idle_f0, ((cw - 80) // 2, ch - 80))
    f5_foot_x = find_boot_midpoint_x(q_cells[5])
    idle_pad_foot_x = find_boot_midpoint_x(idle_pad)

    return {
        "name": name,
        "frames": 6,
        "cell": [cw, ch],
        "base_height": 80,
        "foot_anchor": [target_foot_x, expected_bot],
        "combat_idle_f0_foot_x_in_cell": round(idle_pad_foot_x, 2),
        "f5_vs_combat_idle_f0_delta_px": round(f5_foot_x - idle_pad_foot_x, 2),
        "color_count": len(cols),
        "alphas": sorted(alphas),
        "margins": margins,
        "source_file": f"tools/sprite_forge_work/ultimate_return_casters/sources/{src_path.name}",
    }


def main() -> None:
    lyra = build_caster_ultimate(
        name="hero_lyra_ultimate",
        src_path=SRC_DIR / "hero_lyra_ultimate_src_3x2.png",
        combat_idle_path=SPRITES_DIR / "hero_lyra_combat_idle.png",
        protected_fx=[(252, 255, 255), (144, 246, 255), (56, 204, 246)],
        target_f5_height=73,
    )
    lyra.update({
        "first_visible_release_frame": 2,
        "holdable_release_frames": [2, 3],
        "caster_fps": 6.5,
        "timings": {
            "bridge": {
                "pre_cutin_frame": 1,
                "manual_release_frame": 2,
                "manual_release_sec": 0.15,
            },
            "elevation_6_5_fps": {
                "fps": 6.5,
                "release_sec": 0.45,
                "first_lightning_sec": 0.65,
            },
        },
        "cutin_video": "splatblade_godot/assets/videos/ultimate/lyra.ogv",
        "recovery_reference": "splatblade_godot/assets/sprites/hero_lyra_combat_idle.png",
    })

    mia = build_caster_ultimate(
        name="hero_mia_ultimate",
        src_path=SRC_DIR / "hero_mia_ultimate_src_3x2.png",
        combat_idle_path=SPRITES_DIR / "hero_mia_combat_idle.png",
        protected_fx=[(255, 254, 232), (255, 224, 118), (242, 180, 64)],
        target_f5_height=64,
    )
    mia.update({
        "first_visible_release_frame": 2,
        "holdable_release_frames": [2, 3],
        "caster_fps": 6.5,
        "timings": {
            "bridge": {
                "pre_cutin_frame": 1,
                "manual_release_frame": 2,
                "manual_release_sec": 0.20,
            },
            "elevation_6_5_fps": {
                "fps": 6.5,
                "effect_cue_sec": 0.48,
                "first_heal_sec": 0.66,
            },
        },
        "cutin_video": "splatblade_godot/assets/videos/ultimate/mia.ogv",
        "recovery_reference": "splatblade_godot/assets/sprites/hero_mia_combat_idle.png",
    })

    meta = {
        "caster_fps": 6.5,
        "sprite_sheets_entries": {
            "hero_lyra_ultimate": {"frames": 6, "cell": lyra["cell"], "base_height": 80},
            "hero_mia_ultimate": {"frames": 6, "cell": mia["cell"], "base_height": 80},
        },
        "details": {
            "hero_lyra_ultimate": lyra,
            "hero_mia_ultimate": mia,
        },
    }
    (OUT_DIR / "ultimate_return_casters_metadata.json").write_text(
        json.dumps(meta, indent=2, ensure_ascii=False) + "\n"
    )
    for item in (lyra, mia):
        print(
            f"PASS {item['name']}.png: cell={item['cell']} frames=6 base_h=80 "
            f"colors={item['color_count']} alphas={item['alphas']} "
            f"foot_anchor={item['foot_anchor']} f5_vs_idle_delta={item['f5_vs_combat_idle_f0_delta_px']:+.2f}px "
            f"release=F{item['first_visible_release_frame']}"
        )


if __name__ == "__main__":
    main()
