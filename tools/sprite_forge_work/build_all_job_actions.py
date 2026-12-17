#!/usr/bin/env python3
"""Build新版 1x pixel job-action sheets (all 5 heroes, 10 paths) + Ash ultimate, 48 colors, binary alpha, sole-locked."""
from __future__ import annotations

import hashlib
import json
import math
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SPRITES = ROOT / "splatblade_godot" / "assets" / "sprites"
DATA_META = ROOT / "splatblade_godot" / "data" / "sprite_sheets.json"
RUNS = ROOT / "tools" / "sprite_forge_work" / "runs"
MASTERS = ROOT / "tools" / "sprite_forge_work" / "masters"


def write_pixel_import(png_path: Path) -> None:
    imp_path = png_path.with_suffix(".png.import")
    tpl_path = SPRITES / "hero_ash.png.import"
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
    imp_path.write_text("\n".join(lines) + "\n")


def binary_alpha(im: Image.Image) -> Image.Image:
    out = im.copy()
    px = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)
    return out


def remove_isolated_pixels(im: Image.Image, min_component: int = 5) -> Image.Image:
    w, h = im.size
    px = im.load()
    visited = [[False] * w for _ in range(h)]
    out = im.copy()
    opx = out.load()
    for y in range(h):
        for x in range(w):
            if visited[y][x] or px[x, y][3] == 0:
                continue
            comp = []
            stack = [(x, y)]
            visited[y][x] = True
            while stack:
                cx, cy = stack.pop()
                comp.append((cx, cy))
                for dy in (-1, 0, 1):
                    for dx in (-1, 0, 1):
                        if dx == 0 and dy == 0:
                            continue
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx] and px[nx, ny][3] > 0:
                            visited[ny][nx] = True
                            stack.append((nx, ny))
            if len(comp) < min_component:
                for cx, cy in comp:
                    opx[cx, cy] = (0, 0, 0, 0)
    return out


def quantize_strip_with_effects(cells: list[Image.Image], base_pal: list[tuple[int, int, int]],
                                protected_fx: list[tuple[int, int, int]]) -> list[Image.Image]:
    fx_extra = [c for c in protected_fx if c not in base_pal]
    target_base_n = 48 - len(fx_extra)
    freq: dict[tuple[int, int, int], int] = {c: 0 for c in base_pal}
    for cell in cells:
        for r, g, b, a in cell.getdata():
            if a > 0 and (r, g, b) in freq:
                freq[(r, g, b)] += 1
    active = list(base_pal)
    while len(active) > target_base_n:
        best_pair = None
        best_cost = 10**18
        for i in range(len(active)):
            c1 = active[i]
            for j in range(i + 1, len(active)):
                c2 = active[j]
                d2 = (c1[0]-c2[0])**2 + (c1[1]-c2[1])**2 + (c1[2]-c2[2])**2
                w = min(freq[c1], freq[c2]) + 1
                cost = d2 * (1.0 + 0.02 * w)
                if cost < best_cost:
                    best_cost = cost
                    best_pair = (i, j)
        i, j = best_pair
        c1, c2 = active[i], active[j]
        keep = c1 if freq[c1] >= freq[c2] else c2
        drop = c2 if keep == c1 else c1
        freq[keep] += freq[drop]
        active.remove(drop)

    final_pal = active + fx_extra
    cache: dict[tuple[int, int, int], tuple[int, int, int]] = {}
    out_cells = []
    for cell in cells:
        c = Image.new("RGBA", cell.size, (0, 0, 0, 0))
        spx = cell.load()
        dpx = c.load()
        w, h = cell.size
        for y in range(h):
            for x in range(w):
                r, g, b, a = spx[x, y]
                if a < 128:
                    continue
                rgb = (r, g, b)
                m = cache.get(rgb)
                if m is None:
                    m = min(final_pal, key=lambda p: (p[0]-r)**2 + (p[1]-g)**2 + (p[2]-b)**2)
                    cache[rgb] = m
                dpx[x, y] = (m[0], m[1], m[2], 255)
        out_cells.append(c)
    return out_cells


def save_sheet_and_gif(name: str, cells: list[Image.Image], out_sub: Path, dur_ms: int = 110) -> tuple[int, int]:
    cw, ch = cells[0].size
    strip = Image.new("RGBA", (cw * len(cells), ch), (0, 0, 0, 0))
    for i, c in enumerate(cells):
        strip.paste(c, (i * cw, 0))
    out_sub.mkdir(parents=True, exist_ok=True)
    strip.save(out_sub / f"{name}.png")
    dest = SPRITES / f"{name}.png"
    strip.save(dest)
    write_pixel_import(dest)

    z = 4
    gifs = []
    for c in cells:
        big = c.resize((cw * z, ch * z), Image.Resampling.NEAREST)
        bg = Image.new("RGBA", big.size, (52, 62, 82, 255))
        bg.alpha_composite(big)
        gifs.append(bg.convert("RGB").quantize(colors=255, dither=Image.Dither.NONE))
    gifs[0].save(out_sub / f"{name}_preview.gif", save_all=True, append_images=gifs[1:],
                 duration=[dur_ms] * len(cells), loop=0, disposal=2)
    return cw, ch


def load_frames_ctx(hero: str, action: str):
    master = Image.open(MASTERS / f"{hero}_1x.png").convert("RGBA")
    pal = sorted({p[:3] for p in master.getdata() if p[3] > 0})
    fdir = RUNS / hero / action / "frames"
    fmeta = json.loads((fdir / "frames.json").read_text())
    sx, sy = (int(v) for v in fmeta["spriteAt"])
    files = sorted((fdir / "frames").glob("*.png"))
    return pal, sx, sy, files


def crop_aligned(files: list[Path], fi: int, sx: int, sy: int, cw: int, ch: int) -> Image.Image:
    x0 = sx + 40 - cw // 2
    y0 = sy + 80 - ch
    im = Image.open(files[fi]).convert("RGBA").crop((x0, y0, x0 + cw, y0 + ch))
    return remove_isolated_pixels(binary_alpha(im), min_component=6)


def draw_pixel_glint(px, w: int, h: int, cx: int, cy: int, rad: int, core: tuple[int, int, int], rim: tuple[int, int, int]) -> None:
    def put(x, y, col):
        if 0 <= x < w and 0 <= y < h:
            px[x, y] = (*col, 255)
    for d in range(-rad, rad + 1):
        col = core if abs(d) <= max(1, rad // 2) else rim
        put(cx + d, cy, col)
        put(cx, cy + d, col)
    diag = max(1, rad // 2)
    for d in range(-diag, diag + 1):
        put(cx + d, cy + d, rim)
        put(cx + d, cy - d, rim)
    put(cx, cy, (252, 255, 255))


def draw_pixel_seg(px, w: int, h: int, x0: int, y0: int, x1: int, y1: int, col: tuple[int, int, int], thick: int = 1) -> None:
    steps = max(abs(x1 - x0), abs(y1 - y0), 1)
    for s in range(steps + 1):
        t = s / steps
        x = round(x0 + (x1 - x0) * t)
        y = round(y0 + (y1 - y0) * t)
        for dy in range(-(thick // 2), (thick + 1) // 2):
            for dx in range(-(thick // 2), (thick + 1) // 2):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h:
                    px[nx, ny] = (*col, 255)


def draw_crescent_wave(px, w: int, h: int, cx: int, cy: int, r_base: float, thick_peak: float,
                       ang_span: tuple[int, int], core: tuple[int, int, int], mid: tuple[int, int, int], rim: tuple[int, int, int],
                       tilt_y: float = 1.12) -> None:
    lo, hi = ang_span
    half = max(1.0, (hi - lo) * 0.5)
    mid_ang = (lo + hi) * 0.5
    for ang_deg in range(lo, hi + 1, 2):
        rad = math.radians(ang_deg)
        t = max(0.0, 1.0 - (abs(ang_deg - mid_ang) / half) ** 1.6)
        outer_r = r_base + 3.5 * t
        inner_r = outer_r - (thick_peak * t + 0.6)
        steps = max(1, int((outer_r - inner_r) * 2))
        for k in range(steps + 1):
            rr = inner_r + (outer_r - inner_r) * (k / steps)
            ax = round(cx + rr * math.cos(rad))
            ay = round(cy + rr * tilt_y * math.sin(rad))
            if 0 <= ax < w and 0 <= ay < h:
                col = core if k >= steps - 1 and t > 0.45 else (mid if k >= 1 else rim)
                px[ax, ay] = (*col, 255)


# ==============================================================================
# 1. ASH: gale (回月轮) & ember (炽烬)
# ==============================================================================
def build_ash_jobs() -> dict:
    pal, sx, sy, files = load_frames_ctx("hero_ash", "attack")
    cw, ch = 152, 96

    # A. gale: cyan/white whirlwind crescent thrust ([0, 46, 48, 34, 38, 80])
    c_core = (252, 255, 255)
    c_mid = (164, 244, 252)
    c_rim = (58, 178, 224)
    gale_cells = []
    for fidx, fi in enumerate([0, 46, 48, 34, 38, 80]):
        c = crop_aligned(files, fi, sx, sy, cw, ch)
        px = c.load()
        bb = c.getbbox()
        if fidx == 1:
            draw_pixel_glint(px, cw, ch, bb[0] + 3, 47, 3, c_core, c_rim)
        elif fidx == 2:
            draw_pixel_glint(px, cw, ch, 56, bb[1] + 4, 4, c_core, c_mid)
        elif fidx == 3:
            tip_x = bb[2] - 1
            tip_y = round(sum(y for y in range(ch) if px[tip_x, y][3] > 0) /
                          max(1, sum(1 for y in range(ch) if px[tip_x, y][3] > 0)))
            draw_crescent_wave(px, cw, ch, tip_x - 8, tip_y, 17.0, 4.8, (-62, 62), c_core, c_mid, c_rim)
            draw_pixel_seg(px, cw, ch, tip_x - 20, tip_y, tip_x + 12, tip_y, c_core, 1)
            draw_pixel_glint(px, cw, ch, tip_x + 2, tip_y, 6, c_core, c_mid)
        elif fidx == 4:
            tip_x = bb[2] - 1
            draw_pixel_glint(px, cw, ch, tip_x, 57, 3, c_core, c_rim)
        gale_cells.append(c)
    gale_q = quantize_strip_with_effects(gale_cells, pal, [c_core, c_mid, c_rim])
    gcw, gch = save_sheet_and_gif("hero_ash_job_gale", gale_q, RUNS / "hero_ash" / "job_gale")

    # B. ember: fiery overhead cleave ([19, 61, 56, 70, 72, 84])
    f_core = (255, 250, 214)
    f_mid = (255, 176, 68)
    f_rim = (224, 82, 46)
    ember_cells = []
    for fidx, fi in enumerate([19, 61, 56, 70, 72, 84]):
        c = crop_aligned(files, fi, sx, sy, cw, ch)
        px = c.load()
        bb = c.getbbox()
        if fidx in (1, 2):
            # Locate highest bright pixels (raised sword tip)
            tip_y = bb[1] + 2
            tip_x = round(sum(x for x in range(cw) if px[x, tip_y][3] > 0) /
                          max(1, sum(1 for x in range(cw) if px[x, tip_y][3] > 0)))
            draw_pixel_glint(px, cw, ch, tip_x, tip_y, 4 if fidx == 1 else 5, f_core, f_mid if fidx == 1 else f_rim)
        elif fidx == 3:
            # Flame cleave sweeping along forward-down diagonal in f70 (blade sweeps left/forward)
            draw_crescent_wave(px, cw, ch, 84, 54, 24.0, 4.8, (-165, -75), f_core, f_mid, f_rim, tilt_y=0.95)
            draw_pixel_glint(px, cw, ch, 66, 36, 5, f_core, f_mid)
        elif fidx == 4:
            draw_pixel_glint(px, cw, ch, bb[0] + 4, 58, 3, f_core, f_rim)
        ember_cells.append(c)
    ember_q = quantize_strip_with_effects(ember_cells, pal, [f_core, f_mid, f_rim])
    ecw, ech = save_sheet_and_gif("hero_ash_job_ember", ember_q, RUNS / "hero_ash" / "job_ember")

    return {
        "hero_ash_job_gale": {"frames": 6, "cell": [gcw, gch], "base_height": 80},
        "hero_ash_job_ember": {"frames": 6, "cell": [ecw, ech], "base_height": 80},
    }


# ==============================================================================
# 2. BALDO: breach (断层锤) & rally (连城盾/炉心壁)
# ==============================================================================
def draw_baldo_tower_shield(px, w: int, h: int, cx: int, cy: int, scale: float,
                            bright: tuple[int, int, int], gold: tuple[int, int, int], edge_glow: bool) -> None:
    """Draw a stout, beveled 1x iron tower shield in Baldo's forged-armor style (slanted kite/tower silhouette)."""
    # Erase small old shield overhang right of shield center first
    for yy in range(cy - 18, cy + 26):
        for xx in range(cx - 4, cx + 28):
            if 0 <= xx < w and 0 <= yy < h and yy < 94:
                px[xx, yy] = (0, 0, 0, 0)

    rx = round(9 * scale)
    ry = round(15 * scale)
    ink = (23, 20, 35)
    iron_dark = (46, 50, 64)
    iron_mid = (76, 86, 102)
    iron_hi = (128, 138, 156)
    bronze = (164, 114, 62)
    for dy in range(-ry - 1, ry + 2):
        t_y = dy / max(1, ry)
        half_w = rx * (1.0 - 0.12 * max(0.0, t_y) ** 2 - 0.28 * max(0.0, t_y) ** 4 - 0.16 * max(0.0, -t_y) ** 3)
        hw = round(half_w)
        # Subtle forward-leaning perspective shear matching Baldo's stance
        slant = round(dy * 0.12)
        for dx in range(-hw - 1, hw + 2):
            nx, ny = cx + dx + slant, cy + dy
            if not (0 <= nx < w and 0 <= ny < h):
                continue
            is_border = abs(dx) >= hw or abs(dy) >= ry
            is_rim = abs(dx) >= hw - 2 or abs(dy) >= ry - 2
            if is_border:
                px[nx, ny] = (*ink, 255)
            elif is_rim:
                # Metallic bronze-gold rim with top-left specular bevel
                px[nx, ny] = (*(gold if (dx < 0 or dy < -ry + 3) else bronze), 255)
            else:
                # Shaded iron face with subtle vertical ridge & cross brace
                if abs(dx) <= 1 or abs(dy) <= 1:
                    px[nx, ny] = (*(gold if dx <= 0 and dy <= 0 else bronze), 255)
                elif (dx + dy) < -4:
                    px[nx, ny] = (*iron_hi, 255)
                elif dx > hw * 0.35 or dy > ry * 0.35:
                    px[nx, ny] = (*iron_dark, 255)
                else:
                    px[nx, ny] = (*iron_mid, 255)
    draw_pixel_glint(px, w, h, cx, cy, 4 if edge_glow else 2, bright, gold)


def build_baldo_jobs() -> dict:
    pal, sx, sy, files = load_frames_ctx("hero_baldo", "attack")
    cw, ch = 136, 108

    # A. breach: overhead windup -> explosive low hammer smash ([18, 32, 42, 76, 86, 102])
    b_core = (255, 246, 204)
    b_gold = (248, 178, 72)
    b_red = (218, 86, 48)
    breach_cells = []
    for fidx, fi in enumerate([18, 32, 42, 76, 86, 102]):
        c = crop_aligned(files, fi, sx, sy, cw, ch)
        px = c.load()
        bb = c.getbbox()
        if fidx == 1:
            draw_pixel_glint(px, cw, ch, 54, bb[1] + 5, 4, b_core, b_gold)
        elif fidx == 2:
            draw_pixel_glint(px, cw, ch, bb[0] + 10, bb[1] + 6, 5, b_core, b_red)
        elif fidx == 3:
            # Ground hammer smash at bottom-right (around x=86, y=94..103)
            hx, hy = bb[2] - 8, 90
            draw_pixel_glint(px, cw, ch, hx, hy, 7, b_core, b_gold)
            draw_pixel_seg(px, cw, ch, hx - 16, 102, hx + 18, 102, b_red, 2)
            draw_pixel_seg(px, cw, ch, hx - 12, 101, hx + 14, 101, b_gold, 1)
            draw_pixel_seg(px, cw, ch, hx - 10, hy - 4, hx - 18, hy - 14, b_gold, 1)
            draw_pixel_seg(px, cw, ch, hx + 8, hy - 5, hx + 17, hy - 15, b_core, 1)
        elif fidx == 4:
            draw_pixel_glint(px, cw, ch, bb[2] - 8, 88, 3, b_core, b_red)
        breach_cells.append(c)
    breach_q = quantize_strip_with_effects(breach_cells, pal, [b_core, b_gold, b_red])
    bcw, bch = save_sheet_and_gif("hero_baldo_job_breach", breach_q, RUNS / "hero_baldo" / "job_breach")

    # B. rally: keep hammer low at hip & surge forward raising massive star-forged tower shield ([0, 14, 22, 92, 96, 106])
    r_core = (252, 255, 240)
    r_gold = (242, 198, 92)
    r_warm = (212, 118, 62)
    rally_cells = []
    for fidx, fi in enumerate([0, 14, 22, 92, 96, 106]):
        c = crop_aligned(files, fi, sx, sy, cw, ch)
        px = c.load()
        if fidx == 1:
            draw_baldo_tower_shield(px, cw, ch, 84, 72, 0.85, r_core, r_gold, False)
        elif fidx == 2:
            draw_baldo_tower_shield(px, cw, ch, 88, 69, 1.0, r_core, r_gold, True)
        elif fidx == 3:
            # Peak forward shield-wall guard + radiant bastion crest wave
            draw_baldo_tower_shield(px, cw, ch, 92, 68, 1.18, r_core, r_gold, True)
            draw_crescent_wave(px, cw, ch, 95, 68, 18.0, 3.8, (-58, 58), r_core, r_gold, r_warm)
        elif fidx == 4:
            draw_baldo_tower_shield(px, cw, ch, 88, 70, 1.0, r_core, r_gold, False)
        rally_cells.append(c)
    rally_q = quantize_strip_with_effects(rally_cells, pal, [r_core, r_gold, r_warm])
    rcw, rch = save_sheet_and_gif("hero_baldo_job_rally", rally_q, RUNS / "hero_baldo" / "job_rally")

    return {
        "hero_baldo_job_breach": {"frames": 6, "cell": [bcw, bch], "base_height": 80},
        "hero_baldo_job_rally": {"frames": 6, "cell": [rcw, rch], "base_height": 80},
    }


# ==============================================================================
# 3. MIA: rescue (长明灯) & ward (天幕祷歌)
# ==============================================================================
def build_mia_jobs() -> dict:
    pal, sx, sy, files = load_frames_ctx("hero_mia", "cast")
    cw, ch = 136, 108

    # A. rescue: forward-lowered extended lantern releasing golden light ([0, 18, 52, 62, 72, 92])
    m_core = (252, 255, 236)
    m_gold = (255, 204, 78)
    m_amber = (232, 134, 52)
    rescue_cells = []
    # Lantern center coords in 136x108 (f52/f62/f72 push lantern forward low right)
    l_pos_r = {1: (88, 62), 2: (94, 65), 3: (98, 74), 4: (91, 80)}
    for fidx, fi in enumerate([0, 18, 52, 62, 72, 92]):
        c = crop_aligned(files, fi, sx, sy, cw, ch)
        px = c.load()
        if fidx in l_pos_r:
            lx, ly = l_pos_r[fidx]
            rad = 7 if fidx == 3 else (5 if fidx == 2 else 3)
            draw_pixel_glint(px, cw, ch, lx, ly, rad, m_core, m_gold)
            if fidx == 3:
                for k in range(3):
                    draw_pixel_glint(px, cw, ch, lx + 11 + k * 7, ly - 5 - k * 4, 3 + (k % 2), m_core, m_gold)
            elif fidx == 2:
                draw_pixel_glint(px, cw, ch, lx + 9, ly - 4, 2, m_core, m_amber)
        rescue_cells.append(c)
    rescue_q = quantize_strip_with_effects(rescue_cells, pal, [m_core, m_gold, m_amber])
    mcw, mch = save_sheet_and_gif("hero_mia_job_rescue", rescue_q, RUNS / "hero_mia" / "job_rescue")

    # B. ward: high-raised overhead lantern casting mint-cyan sky prayer halo ([8, 28, 38, 46, 80, 104])
    w_core = (252, 255, 255)
    w_mint = (137, 242, 224)
    w_teal = (62, 198, 186)
    ward_cells = []
    l_pos_w = {1: (88, 46), 2: (89, 45), 3: (90, 47), 4: (89, 76)}
    for fidx, fi in enumerate([8, 28, 38, 46, 80, 104]):
        c = crop_aligned(files, fi, sx, sy, cw, ch)
        px = c.load()
        if fidx in l_pos_w:
            lx, ly = l_pos_w[fidx]
            if fidx == 1:
                draw_pixel_glint(px, cw, ch, lx, ly, 4, w_core, w_mint)
            elif fidx == 2:
                draw_pixel_glint(px, cw, ch, lx, ly, 5, w_core, w_teal)
                draw_pixel_glint(px, cw, ch, lx - 10, ly - 10, 2, w_core, w_mint)
            elif fidx == 3:
                # Overhead prayer halo & 3 upward rising sanctuary stars
                draw_pixel_glint(px, cw, ch, lx, ly, 7, w_core, w_mint)
                draw_crescent_wave(px, cw, ch, 70, 34, 21.0, 2.8, (-150, -30), w_core, w_mint, w_teal, tilt_y=0.75)
                for ox, oy in [(lx + 11, ly - 9), (66, 26), (52, 34)]:
                    draw_pixel_glint(px, cw, ch, ox, oy, 3, w_core, w_mint)
            else:
                draw_pixel_glint(px, cw, ch, lx, ly, 3, w_core, w_teal)
        ward_cells.append(c)
    ward_q = quantize_strip_with_effects(ward_cells, pal, [w_core, w_mint, w_teal])
    wcw, wch = save_sheet_and_gif("hero_mia_job_ward", ward_q, RUNS / "hero_mia" / "job_ward")

    return {
        "hero_mia_job_rescue": {"frames": 6, "cell": [mcw, mch], "base_height": 80},
        "hero_mia_job_ward": {"frames": 6, "cell": [wcw, wch], "base_height": 80},
    }


# ==============================================================================
# 4. LUNA: snipe (贯日箭) & bind (霜棘丛)
# ==============================================================================
def build_luna_jobs() -> dict:
    pal, sx, sy, files = load_frames_ctx("hero_luna", "attack")

    # A. snipe: full golden piercing sun-arrow ([16, 30, 35, 53, 56, 70])
    cw, ch = 204, 100
    s_core = (252, 255, 240)
    s_gold = (255, 210, 110)
    s_sun = (232, 138, 56)
    snipe_cells = []
    for fidx, fi in enumerate([16, 30, 35, 53, 56, 70]):
        c = crop_aligned(files, fi, sx, sy, cw, ch)
        px = c.load()
        bb = c.getbbox()
        if fidx == 1:
            draw_pixel_glint(px, cw, ch, bb[2] - 2, 65, 3, s_core, s_gold)
        elif fidx == 2:
            draw_pixel_glint(px, cw, ch, bb[2] - 2, 63, 5, s_core, s_gold)
        elif fidx == 3:
            # Gild the soaring arrow from bow (x=126) to tip (bb[2]-1) and add blinding golden sunbeam!
            tip_x = bb[2] - 1
            tip_y = round(sum(y for y in range(ch) if px[tip_x, y][3] > 0) /
                          max(1, sum(1 for y in range(ch) if px[tip_x, y][3] > 0)))
            draw_pixel_seg(px, cw, ch, 124, tip_y, tip_x + 12, tip_y, s_sun, 3)
            draw_pixel_seg(px, cw, ch, 126, tip_y, tip_x + 12, tip_y, s_core, 1)
            draw_pixel_glint(px, cw, ch, tip_x + 4, tip_y, 7, s_core, s_gold)
            draw_pixel_glint(px, cw, ch, 124, tip_y, 4, s_core, s_gold)
        elif fidx == 4:
            draw_pixel_glint(px, cw, ch, 126, 62, 3, s_core, s_sun)
        snipe_cells.append(c)
    snipe_q = quantize_strip_with_effects(snipe_cells, pal, [s_core, s_gold, s_sun])
    scw, sch = save_sheet_and_gif("hero_luna_job_snipe", snipe_q, RUNS / "hero_luna" / "job_snipe")

    # B. bind: frost-briar ice arrows bursting from bow release point ([10, 32, 40, 55, 60, 70])
    cw, ch = 160, 100
    f_core = (252, 255, 255)
    f_ice = (151, 231, 255)
    f_deep = (58, 158, 214)
    bind_cells = []
    for fidx, fi in enumerate([10, 32, 40, 55, 60, 70]):
        c = crop_aligned(files, fi, sx, sy, cw, ch)
        px = c.load()
        if fidx == 1:
            draw_pixel_glint(px, cw, ch, 114, 61, 3, f_core, f_ice)
        elif fidx == 2:
            draw_pixel_glint(px, cw, ch, 117, 60, 5, f_core, f_ice)
            draw_pixel_glint(px, cw, ch, 115, 49, 2, f_core, f_deep)
            draw_pixel_glint(px, cw, ch, 115, 71, 2, f_core, f_deep)
        elif fidx == 3:
            # Triple fan frost-briar arrows launched cleanly from bow arrow tip (114, 60)
            ox, oy = 112, 60
            for dx, dy in [(28, -14), (32, 1), (27, 16)]:
                draw_pixel_seg(px, cw, ch, ox, oy, ox + dx, oy + dy, f_deep, 2)
                draw_pixel_seg(px, cw, ch, ox, oy, ox + dx - 1, oy + dy, f_core, 1)
                # Crisp arrowhead barbs
                px[ox + dx + 1, oy + dy] = (*f_core, 255)
                draw_pixel_glint(px, cw, ch, ox + dx, oy + dy, 3, f_core, f_ice)
            draw_pixel_glint(px, cw, ch, ox, oy, 4, f_core, f_ice)
        elif fidx == 4:
            draw_pixel_glint(px, cw, ch, 112, 60, 3, f_core, f_deep)
        bind_cells.append(c)
    bind_q = quantize_strip_with_effects(bind_cells, pal, [f_core, f_ice, f_deep])
    fcw, fch = save_sheet_and_gif("hero_luna_job_bind", bind_q, RUNS / "hero_luna" / "job_bind")

    return {
        "hero_luna_job_snipe": {"frames": 6, "cell": [scw, sch], "base_height": 80},
        "hero_luna_job_bind": {"frames": 6, "cell": [fcw, fch], "base_height": 80},
    }


def main() -> None:
    meta = json.loads(DATA_META.read_text())
    updates = {}
    updates.update(build_ash_jobs())
    updates.update(build_baldo_jobs())
    updates.update(build_mia_jobs())
    updates.update(build_luna_jobs())
    meta.update(updates)
    DATA_META.write_text(json.dumps(meta, indent=2, ensure_ascii=False) + "\n")
    for name, info in updates.items():
        im = Image.open(SPRITES / f"{name}.png")
        cols = len({p[:3] for p in im.getdata() if p[3] > 0})
        alphas = sorted({p[3] for p in im.getdata()})
        print(f"BUILT {name}.png size={im.size} cell={info['cell']} frames={info['frames']} cols={cols} alphas={alphas}")


if __name__ == "__main__":
    main()
