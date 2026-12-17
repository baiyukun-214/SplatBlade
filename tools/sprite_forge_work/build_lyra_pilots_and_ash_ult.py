#!/usr/bin/env python3
"""Build Lyra's two新版 job-action pilot sheets and Ash's新版 ultimate sheet in 1x pixel art."""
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


def remove_isolated_pixels(im: Image.Image, min_component: int = 4) -> Image.Image:
    """Remove tiny disconnected stray specks (size < min_component) using BFS."""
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
    """Lock all pixels to <=48 colors: merge closest low-frequency base colors to make room for FX colors."""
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


def extract_lyra_staff(files: list[Path], sx: int, sy: int) -> tuple[Image.Image, tuple[int, int], tuple[int, int]]:
    """Extract clean 1x crescent sun staff from cast f56 in 112x112 local frame."""
    im = Image.open(files[56]).convert("RGBA").crop((sx - 16, sy - 32, sx - 16 + 112, sy - 32 + 112))
    px = im.load()
    staff = Image.new("RGBA", (112, 112), (0, 0, 0, 0))
    spx = staff.load()
    for y in range(6, 34):
        for x in range(68, 95):
            if px[x, y][3] > 0:
                spx[x, y] = px[x, y]
    for y in range(34, 86):
        for x in range(78, 83):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            is_hand_or_sleeve = (43 <= y <= 51 and x <= 81) or (70 <= y <= 78 and r > 170 and b > 140)
            if not is_hand_or_sleeve:
                spx[x, y] = (r, g, b, a)
    for y in range(42, 52):
        spx[79, y] = (54, 38, 36, 255)
        spx[80, y] = (146, 98, 56, 255)
        spx[81, y] = (102, 65, 42, 255)
    for y in range(70, 79):
        spx[79, y] = (54, 38, 36, 255)
        spx[80, y] = (146, 98, 56, 255)
        spx[81, y] = (102, 65, 42, 255)
    # Trim lower shaft below y=79 so horizontal rotation doesn't poke back past Lyra's face/hood
    for y in range(79, 112):
        for x in range(112):
            spx[x, y] = (0, 0, 0, 0)
    # Grip closer to middle of trimmed staff (80, 56), gem center at (80, 18)
    return staff, (80, 56), (80, 18)


def paste_rotated_staff(base: Image.Image, staff: Image.Image, grip: tuple[int, int], gem: tuple[int, int],
                        target_grip: tuple[int, int], deg_cw: float) -> tuple[int, int]:
    pad_sz = 240
    piv = 120
    canvas = Image.new("RGBA", (pad_sz, pad_sz), (0, 0, 0, 0))
    canvas.paste(staff, (piv - grip[0], piv - grip[1]))
    rot = canvas.rotate(-deg_cw, resample=Image.Resampling.NEAREST, center=(piv, piv))
    rot = remove_isolated_pixels(binary_alpha(rot), min_component=3)
    base.alpha_composite(rot, (target_grip[0] - piv, target_grip[1] - piv))
    vx, vy = gem[0] - grip[0], gem[1] - grip[1]
    rad = math.radians(deg_cw)
    rx = vx * math.cos(rad) - vy * math.sin(rad)
    ry = vx * math.sin(rad) + vy * math.cos(rad)
    return round(target_grip[0] + rx), round(target_grip[1] + ry)


def erase_raised_staff_and_arm(im: Image.Image) -> Image.Image:
    """Thoroughly erase the original raised staff, arm & stray specks from f34/f56/f72 while preserving hood & skirt."""
    px = im.load()
    w, h = im.size
    # In 112x112 space: clear everything right of x=71 above y=47 (all upper staff head/shaft)
    # and clear tilted f34 upper staff reaching up to x=62, y=6..45!
    for y in range(0, 47):
        for x in range(60, w):
            # Preserve hood/hair below y=36 at x<=73
            if y >= 35 and x <= 74:
                continue
            px[x, y] = (0, 0, 0, 0)
    # Clear the raised right arm & hand region at x=73..95, y=41..59
    for y in range(41, 60):
        for x in range(74, 96):
            px[x, y] = (0, 0, 0, 0)
    # Clear lower wooden shaft & protruding hand at x=78..94, y=58..92 while keeping blue/purple dress hem at x<=78
    for y in range(58, 93):
        for x in range(79, 95):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if y >= 79 and x <= 80 and b > r and b > 70:
                continue
            px[x, y] = (0, 0, 0, 0)
    return remove_isolated_pixels(im, min_component=8)


def draw_lyra_extended_arm(im: Image.Image, shoulder: tuple[int, int], hand: tuple[int, int]) -> None:
    px = im.load()
    w, h = im.size
    sx, sy = shoulder
    hx, hy = hand
    elbow = (round((sx + hx) * 0.46), round((sy + hy) * 0.54) + 2)
    draw_pixel_seg(px, w, h, sx, sy, elbow[0], elbow[1], (23, 20, 35), thick=5)
    draw_pixel_seg(px, w, h, elbow[0], elbow[1], hx, hy, (23, 20, 35), thick=5)
    draw_pixel_seg(px, w, h, sx, sy, elbow[0], elbow[1], (74, 65, 118), thick=3)
    mid_cuff = (round((elbow[0] + hx) * 0.5), round((elbow[1] + hy) * 0.5))
    draw_pixel_seg(px, w, h, elbow[0], elbow[1], mid_cuff[0], mid_cuff[1], (94, 83, 142), thick=3)
    draw_pixel_seg(px, w, h, mid_cuff[0], mid_cuff[1], hx - 1, hy, (226, 214, 185), thick=3)
    draw_pixel_seg(px, w, h, mid_cuff[0], mid_cuff[1] - 1, hx - 1, hy - 1, (242, 232, 210), thick=1)
    for dy in range(-2, 3):
        for dx in range(-2, 3):
            if abs(dx) + abs(dy) <= 3:
                col = (23, 20, 35) if abs(dx) == 2 or abs(dy) == 2 else (228, 179, 146)
                if 0 <= hx + dx < w and 0 <= hy + dy < h:
                    px[hx + dx, hy + dy] = (*col, 255)


def build_lyra_pilots() -> dict:
    lyra_master = Image.open(MASTERS / "hero_lyra_1x.png").convert("RGBA")
    lyra_pal = sorted({p[:3] for p in lyra_master.getdata() if p[3] > 0})
    fdir = RUNS / "hero_lyra" / "cast" / "frames"
    fmeta = json.loads((fdir / "frames.json").read_text())
    sx, sy = (int(v) for v in fmeta["spriteAt"])  # 80, 40
    files = sorted((fdir / "frames").glob("*.png"))
    staff_img, grip_pt, gem_pt = extract_lyra_staff(files, sx, sy)

    # 200x112 centered horizontally on Lyra (80x80 center -> x=100), bottom at 112
    cw, ch = 200, 112
    x0 = sx + 40 - cw // 2  # 120 - 100 = 20
    y0 = sy + 80 - ch       # 120 - 112 = 8
    ox = 64 - x0            # 44

    # ---------- PILOT A: hero_lyra_job_chain (奔雷网 - 前指法杖 + 青白苍雷电弧) ----------
    cyan_core = (252, 255, 255)
    cyan_mid = (182, 252, 252)
    cyan_edge = (58, 212, 224)
    chain_src = [0, 20, 34, 56, 72, 104]
    chain_cells = []
    for fidx, fi in enumerate(chain_src):
        base = Image.open(files[fi]).convert("RGBA").crop((x0, y0, x0 + cw, y0 + ch))
        base = remove_isolated_pixels(binary_alpha(base), min_component=6)
        if fidx == 0:
            px = base.load()
            draw_pixel_glint(px, cw, ch, 80, 48, 2, cyan_core, cyan_edge)
        elif fidx == 1:
            px = base.load()
            draw_pixel_glint(px, cw, ch, 81, 39, 3, cyan_core, cyan_mid)
        elif fidx in (2, 3, 4):
            tmp112 = Image.open(files[fi]).convert("RGBA").crop((sx - 16, sy - 32, sx - 16 + 112, sy - 32 + 112))
            tmp112 = erase_raised_staff_and_arm(binary_alpha(tmp112))
            base = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
            base.paste(tmp112, (ox, 0))

            if fidx == 2:
                tgrip = (83 + ox, 57)
                deg = 44.0
                sh_pt = (67 + ox, 59)
            elif fidx == 3:
                tgrip = (86 + ox, 58)
                deg = 78.0
                sh_pt = (68 + ox, 59)
            else:
                tgrip = (83 + ox, 60)
                deg = 56.0
                sh_pt = (68 + ox, 60)

            draw_lyra_extended_arm(base, sh_pt, tgrip)
            gx, gy = paste_rotated_staff(base, staff_img, grip_pt, gem_pt, tgrip, deg)
            # Re-draw clutching palm over shaft grip so fingers cleanly wrap the rod
            px = base.load()
            for dy in range(-2, 3):
                for dx in range(-2, 3):
                    if abs(dx) + abs(dy) <= 3:
                        col = (23, 20, 35) if abs(dx) == 2 or abs(dy) == 2 else (228, 179, 146)
                        px[tgrip[0] + dx, tgrip[1] + dy] = (*col, 255)
            if fidx == 2:
                draw_pixel_glint(px, cw, ch, gx, gy, 5, cyan_core, cyan_edge)
                draw_pixel_seg(px, cw, ch, gx + 4, gy - 2, gx + 14, gy - 8, cyan_mid, 1)
                draw_pixel_seg(px, cw, ch, gx + 14, gy - 8, gx + 20, gy - 4, cyan_edge, 1)
            elif fidx == 3:
                draw_pixel_glint(px, cw, ch, gx, gy, 7, cyan_core, cyan_edge)
                pts1 = [(gx + 4, gy - 2), (gx + 10, gy - 9), (gx + 15, gy - 4), (gx + 22, gy - 11), (gx + 27, gy - 6)]
                for a, b in zip(pts1, pts1[1:]):
                    draw_pixel_seg(px, cw, ch, a[0], a[1], b[0], b[1], cyan_edge, 2)
                    draw_pixel_seg(px, cw, ch, a[0], a[1], b[0], b[1], cyan_core, 1)
                pts2 = [(gx + 5, gy + 2), (gx + 11, gy + 8), (gx + 16, gy + 3), (gx + 23, gy + 10), (gx + 27, gy + 5)]
                for a, b in zip(pts2, pts2[1:]):
                    draw_pixel_seg(px, cw, ch, a[0], a[1], b[0], b[1], cyan_edge, 2)
                    draw_pixel_seg(px, cw, ch, a[0], a[1], b[0], b[1], cyan_mid, 1)
                draw_pixel_seg(px, cw, ch, gx + 4, gy, gx + 25, gy + 1, cyan_core, 1)
            else:
                draw_pixel_glint(px, cw, ch, gx, gy, 4, cyan_core, cyan_edge)
                draw_pixel_seg(px, cw, ch, gx + 4, gy, gx + 16, gy - 4, cyan_mid, 1)
        chain_cells.append(base)

    chain_q = quantize_strip_with_effects(chain_cells, lyra_pal, [cyan_core, cyan_mid, cyan_edge])
    c_cw, c_ch = save_sheet_and_gif("hero_lyra_job_chain", chain_q, RUNS / "hero_lyra" / "job_chain")

    # ---------- PILOT B: hero_lyra_job_brand (群星雷篆 - 高举指天 + 紫金星篆阵) ----------
    star_core = (252, 255, 255)
    star_gold = (248, 214, 118)
    star_violet = (204, 152, 255)
    bw, bh = 120, 120
    bx0 = sx + 40 - bw // 2
    by0 = sy + 80 - bh
    box = 64 - bx0
    boy = 8 - by0
    brand_src = [12, 25, 42, 56, 72, 99]
    brand_cells = []
    gem_112 = {2: (80, 19), 3: (80, 18), 4: (82, 24)}
    for fidx, fi in enumerate(brand_src):
        base = Image.open(files[fi]).convert("RGBA").crop((bx0, by0, bx0 + bw, by0 + bh))
        base = remove_isolated_pixels(binary_alpha(base), min_component=6)
        px = base.load()
        if fidx == 0:
            draw_pixel_glint(px, bw, bh, 40, 56, 2, star_core, star_violet)
        elif fidx == 1:
            draw_pixel_glint(px, bw, bh, 44, 34, 3, star_core, star_gold)
        elif fidx in (2, 3, 4):
            gx = gem_112[fidx][0] + box
            gy = gem_112[fidx][1] + boy
            if fidx == 2:
                draw_pixel_glint(px, bw, bh, gx, gy, 5, star_core, star_gold)
                for k in range(5):
                    ang = k * (2 * math.pi / 5) + 0.3
                    draw_pixel_glint(px, bw, bh, round(gx + 14 * math.cos(ang)), round(gy + 11 * math.sin(ang)), 2, star_core, star_violet)
            elif fidx == 3:
                draw_pixel_glint(px, bw, bh, gx, gy, 8, star_core, star_gold)
                pts = []
                for k in range(5):
                    ang = -math.pi / 2 + k * (2 * math.pi / 5) + 0.18
                    pts.append((round(gx + 17 * math.cos(ang)), round(gy + 13 * math.sin(ang))))
                for k in range(5):
                    a = pts[k]
                    b = pts[(k + 2) % 5]
                    draw_pixel_seg(px, bw, bh, a[0], a[1], b[0], b[1], star_violet, 1)
                for p in pts:
                    draw_pixel_glint(px, bw, bh, p[0], p[1], 3, star_core, star_gold)
            else:
                draw_pixel_glint(px, bw, bh, gx, gy, 4, star_core, star_violet)
                for k in range(5):
                    ang = -math.pi / 2 + k * (2 * math.pi / 5) + 0.65
                    draw_pixel_glint(px, bw, bh, round(gx + 12 * math.cos(ang)), round(gy + 9 * math.sin(ang)), 1, star_gold, star_violet)
        brand_cells.append(base)

    brand_q = quantize_strip_with_effects(brand_cells, lyra_pal, [star_core, star_gold, star_violet])
    b_cw, b_ch = save_sheet_and_gif("hero_lyra_job_brand", brand_q, RUNS / "hero_lyra" / "job_brand")

    return {
        "hero_lyra_job_chain": {"frames": 6, "cell": [c_cw, c_ch], "base_height": 80},
        "hero_lyra_job_brand": {"frames": 6, "cell": [b_cw, b_ch], "base_height": 80},
    }


def build_ash_ultimate() -> dict:
    """Build Ash's新版 6-frame exclusive ultimate sheet with crisp tapered starfall slash arc."""
    ash_master = Image.open(MASTERS / "hero_ash_1x.png").convert("RGBA")
    ash_pal = sorted({p[:3] for p in ash_master.getdata() if p[3] > 0})
    fdir = RUNS / "hero_ash" / "attack" / "frames"
    fmeta = json.loads((fdir / "frames.json").read_text())
    sx, sy = (int(v) for v in fmeta["spriteAt"])
    files = sorted((fdir / "frames").glob("*.png"))

    ult_src = [19, 50, 28, 36, 70, 80]
    cw, ch = 152, 96
    x0 = sx + 40 - cw // 2
    y0 = sy + 80 - ch

    star_white = (252, 255, 250)
    star_gold = (252, 212, 108)
    star_amber = (224, 138, 66)

    raw_cells = []
    for fidx, fi in enumerate(ult_src):
        c = Image.open(files[fi]).convert("RGBA").crop((x0, y0, x0 + cw, y0 + ch))
        c = remove_isolated_pixels(binary_alpha(c), min_component=6)
        px = c.load()
        bb = c.getbbox()
        if fidx == 1:
            tip_x = min((x for x in range(cw) if px[x, bb[1] + 2][3] > 0), default=74)
            draw_pixel_glint(px, cw, ch, tip_x, bb[1] + 2, 5, star_white, star_gold)
        elif fidx == 2:
            # Gild the existing sweeping bottom arc of f28
            for y in range(44, ch):
                for x in range(96, cw):
                    r, g, b, a = px[x, y]
                    if a > 0 and r > 180 and g > 180 and b > 180:
                        px[x, y] = (*star_gold, 255) if (x + y) % 2 else (*star_white, 255)
            draw_pixel_glint(px, cw, ch, bb[2] - 4, 72, 4, star_white, star_gold)
        elif fidx == 3:
            # Tapered golden/white crescent wave centered ahead of thrusting blade tip
            tip_x = bb[2] - 1
            tip_y = round(sum(y for y in range(ch) if px[tip_x, y][3] > 0) /
                          max(1, sum(1 for y in range(ch) if px[tip_x, y][3] > 0)))
            cx_wave = tip_x - 6
            for ang_deg in range(-64, 65, 2):
                rad = math.radians(ang_deg)
                # Tapered outer crescent boundary vs inner hollow cut
                t = 1.0 - (abs(ang_deg) / 66.0) ** 1.6
                outer_r = 16.0 + 4.0 * t
                inner_r = outer_r - (4.5 * t + 0.5)
                steps = max(1, int((outer_r - inner_r) * 2))
                for k in range(steps + 1):
                    rr = inner_r + (outer_r - inner_r) * (k / steps)
                    ax = round(cx_wave + rr * math.cos(rad))
                    ay = round(tip_y + rr * 1.12 * math.sin(rad))
                    if 0 <= ax < cw and 0 <= ay < ch:
                        col = star_white if k >= steps - 1 and t > 0.45 else (star_gold if k >= 1 else star_amber)
                        px[ax, ay] = (*col, 255)
            draw_pixel_seg(px, cw, ch, tip_x - 16, tip_y, tip_x + 15, tip_y, star_white, 1)
            draw_pixel_glint(px, cw, ch, tip_x + 4, tip_y, 7, star_white, star_gold)
        elif fidx == 4:
            # Subtle warm-gold spark at swept-back blade tip (top-left edge of blade at bb[0]+2)
            tip_y = min((y for y in range(ch) if px[bb[0] + 2, y][3] > 0), default=44)
            draw_pixel_glint(px, cw, ch, bb[0] + 2, tip_y, 3, star_white, star_amber)
        raw_cells.append(c)

    ult_q = quantize_strip_with_effects(raw_cells, ash_pal, [star_white, star_gold, star_amber])
    u_cw, u_ch = save_sheet_and_gif("hero_ash_ultimate", ult_q, RUNS / "hero_ash" / "ultimate", dur_ms=100)
    return {"hero_ash_ultimate": {"frames": 6, "cell": [u_cw, u_ch], "base_height": 80}}


def main() -> None:
    meta = json.loads(DATA_META.read_text())
    updates = {}
    updates.update(build_lyra_pilots())
    updates.update(build_ash_ultimate())
    meta.update(updates)
    DATA_META.write_text(json.dumps(meta, indent=2, ensure_ascii=False) + "\n")
    for name, info in updates.items():
        im = Image.open(SPRITES / f"{name}.png")
        cols = len({p[:3] for p in im.getdata() if p[3] > 0})
        alphas = sorted({p[3] for p in im.getdata()})
        print(f"BUILT {name}.png size={im.size} cell={info['cell']} frames={info['frames']} cols={cols} alphas={alphas}")


if __name__ == "__main__":
    main()
