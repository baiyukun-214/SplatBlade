#!/usr/bin/env python3
"""
Build Captain Kain's 8-frame dedicated Ultimate sprite sheet (boss_kain_ultimate.png)
from the two green-screen Agent Sprite Forge source strips, generate metadata JSON,
and render the high-res inspection sheet docs/visuals/boss-kain-ultimate-sprites.png.

100% reproducible, zero modifications to splatblade_godot/.
"""

import json
import os
from collections import deque
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
WORK_DIR = os.path.join(ROOT, "tools", "sprite_forge_work", "kain_ultimate")
SRC_DIR = os.path.join(WORK_DIR, "sources")
SPRITES_DIR = os.path.join(ROOT, "splatblade_godot", "assets", "sprites")

OUT_SHEET = os.path.join(WORK_DIR, "boss_kain_ultimate.png")
OUT_META = os.path.join(WORK_DIR, "kain_ultimate_metadata.json")
OUT_CONTACT = os.path.join(ROOT, "docs", "visuals", "boss-kain-ultimate-sprites.png")

BASE_HEIGHT = 256
TARGET_BOTTOM_PAD = 8
TARGET_FOOT_Y = BASE_HEIGHT - 1 - TARGET_BOTTOM_PAD  # y = 247

# Godot battle timeline:
#   0.00–0.22s : F0–F3 (CG handoff -> charge release -> dash launch -> high-speed dash)
#   0.22s      : F4 hit + hitstop (~0.133s hold on F4)
#   0.353–0.693s (0.34s return): F5–F7 (follow-through -> recovery -> return to combat idle)
FRAME_SPECS = [
    {"index": 0, "name": "cg_handoff",      "role": "startup",  "duration_s": 0.055, "label": "F0 承接CG低身蓄势"},
    {"index": 1, "name": "charge_release",  "role": "startup",  "duration_s": 0.055, "label": "F1 蓄势释放前倾"},
    {"index": 2, "name": "dash_launch",     "role": "dash",     "duration_s": 0.055, "label": "F2 突进起始蹬地"},
    {"index": 3, "name": "high_speed_dash", "role": "dash",     "duration_s": 0.055, "label": "F3 高速低位突进"},
    {"index": 4, "name": "ultimate_hit",    "role": "hit_hold", "duration_s": 0.133, "label": "F4 奥义命中停顿(0.22s)"},
    {"index": 5, "name": "burst_follow",    "role": "recovery", "duration_s": 0.115, "label": "F5 爆发余势滞后"},
    {"index": 6, "name": "recovery_guard",  "role": "recovery", "duration_s": 0.115, "label": "F6 收势回稳收剑"},
    {"index": 7, "name": "return_idle",     "role": "recovery", "duration_s": 0.110, "label": "F7 回归战斗待机"},
]


def chroma_key_green(im_rgb: Image.Image) -> np.ndarray:
    """Remove solid bright green (#00FF00) background cleanly with despill."""
    arr = np.array(im_rgb, dtype=np.float32)
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]

    # Green dominance metric: pure #00FF00 has g=255, r=0, b=0 => g - max(r,b) = 255
    rb_max = np.maximum(r, b)
    g_excess = g - rb_max

    # Definite background mask: strong green dominance
    bg_seed = (g > 140) & (g_excess > 60)

    # Flood-fill from image borders on soft green candidates to avoid touching interior pixels
    soft_bg = (g > 110) & (g_excess > 30)
    h, w = bg_seed.shape
    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        if soft_bg[0, x]:
            visited[0, x] = True
            q.append((0, x))
        if soft_bg[h - 1, x]:
            visited[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if soft_bg[y, 0] and not visited[y, 0]:
            visited[y, 0] = True
            q.append((y, 0))
        if soft_bg[y, w - 1] and not visited[y, w - 1]:
            visited[y, w - 1] = True
            q.append((y, w - 1))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and soft_bg[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    # Also clear enclosed green holes (e.g. between legs/arms/cape) that are strongly green
    bg_mask = visited | ((g > 155) & (g_excess > 75))

    # Compute smooth alpha on 1-2px fringe around bg_mask, then hard-clean very faint residue
    alpha = np.where(bg_mask, 0.0, 255.0)

    # Anti-aliased edge despill: any kept pixel with green excess gets clamped to max(r, b)
    # and if it still had moderate green excess (e.g. semi-transparent fringe), attenuate alpha cleanly
    fringe = (~bg_mask) & (g_excess > 18) & (g > 85)
    # Linear ramp for soft AA edges
    edge_alpha = np.clip(255.0 * (1.0 - (g_excess - 18.0) / 48.0), 0.0, 255.0)
    alpha = np.where(fringe, np.minimum(alpha, edge_alpha), alpha)

    # Despill green channel on all remaining pixels where g > max(r, b)
    despill_mask = (~bg_mask) & (g > rb_max + 4)
    g_clean = np.where(despill_mask, rb_max + 2.0, g)

    # Zero out very low alpha noise
    alpha = np.where(alpha < 28.0, 0.0, alpha)

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, 0] = np.clip(r, 0, 255).astype(np.uint8)
    rgba[:, :, 1] = np.clip(g_clean, 0, 255).astype(np.uint8)
    rgba[:, :, 2] = np.clip(b, 0, 255).astype(np.uint8)
    rgba[:, :, 3] = np.clip(alpha, 0, 255).astype(np.uint8)
    return rgba


def split_4_sprites(rgba: np.ndarray) -> list[np.ndarray]:
    """Extract the 4 main character sprites left-to-right via 2D connected components,
    assigning small detached spark/ember islands to their nearest character component."""
    h, w, _ = rgba.shape
    mask = rgba[:, :, 3] > 20
    mask[int(h * 0.84):, int(w * 0.90):] = False

    # Downsample 2x for fast 2D connected-component labeling
    sh, sw = h // 2, w // 2
    sm = mask[:sh * 2:2, :sw * 2:2] | mask[1:sh * 2:2, 1:sw * 2:2]
    labels = np.zeros((sh, sw), dtype=np.int32)
    comps = []
    cur = 0
    for y in range(sh):
        for x in range(sw):
            if sm[y, x] and labels[y, x] == 0:
                cur += 1
                q = deque([(y, x)])
                labels[y, x] = cur
                area = 0
                sx = sy = 0
                x0 = x1 = x
                y0 = y1 = y
                while q:
                    cy, cx = q.popleft()
                    area += 1
                    sx += cx
                    sy += cy
                    if cx < x0: x0 = cx
                    if cx > x1: x1 = cx
                    if cy < y0: y0 = cy
                    if cy > y1: y1 = cy
                    for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1),
                                   (cy - 1, cx - 1), (cy - 1, cx + 1), (cy + 1, cx - 1), (cy + 1, cx + 1)):
                        if 0 <= ny < sh and 0 <= nx < sw and sm[ny, nx] and labels[ny, nx] == 0:
                            labels[ny, nx] = cur
                            q.append((ny, nx))
                comps.append((cur, area, sx / area, sy / area, x0, y0, x1, y1))

    comps_by_area = sorted(comps, key=lambda c: c[1], reverse=True)
    assert len(comps_by_area) >= 4, f"Expected >=4 components, got {len(comps_by_area)}"
    main4 = sorted(comps_by_area[:4], key=lambda c: c[2])
    main_ids = [c[0] for c in main4]

    assign = {cid: idx for idx, cid in enumerate(main_ids)}
    for c in comps_by_area[4:]:
        cid, area, cx, cy, x0, y0, x1, y1 = c
        if area < 2:
            continue
        best_i = None
        best_d = 1e9
        for i, mc in enumerate(main4):
            _, _, mcx, mcy, mx0, my0, mx1, my1 = mc
            dx = max(0.0, mx0 - x1, x0 - mx1)
            dy = max(0.0, my0 - y1, y0 - my1)
            d = (dx * dx + dy * dy) ** 0.5
            if d < best_d:
                best_d = d
                best_i = i
        if best_i is not None and best_d < 45.0:
            assign[cid] = best_i

    crops = []
    for idx in range(4):
        keep_ids = [cid for cid, owner in assign.items() if owner == idx]
        sm_keep = np.isin(labels, keep_ids)
        full_m = np.zeros((h, w), dtype=bool)
        full_m[:sh * 2:2, :sw * 2:2] = sm_keep
        full_m[1:sh * 2:2, :sw * 2:2] = sm_keep
        full_m[:sh * 2:2, 1:sw * 2:2] = sm_keep
        full_m[1:sh * 2:2, 1:sw * 2:2] = sm_keep
        dil = full_m.copy()
        dil[1:, :] |= full_m[:-1, :]
        dil[:-1, :] |= full_m[1:, :]
        dil[:, 1:] |= full_m[:, :-1]
        dil[:, :-1] |= full_m[:, 1:]
        sub = rgba.copy()
        sub[~dil] = 0
        ys, xs = np.where(sub[:, :, 3] > 20)
        crops.append(sub[ys.min():ys.max() + 1, xs.min():xs.max() + 1])
    return crops


def detect_boot_anchor(sprite_rgba: np.ndarray, frame_idx: int) -> tuple[float, int, tuple[int, int, int, int]]:
    """
    Detect true armored boot pixels in the lower body, explicitly excluding:
      - bright crimson/red sword blade & red lightning sparks (R > G + 35)
      - dark-red tattered cloak pixels (R > G + 22 and R > B + 22)
    Returns (boot_center_x, boot_bottom_y, (bx0, by0, bx1, by1)).
    """
    h, w, _ = sprite_rgba.shape
    r = sprite_rgba[:, :, 0].astype(np.int16)
    g = sprite_rgba[:, :, 1].astype(np.int16)
    b = sprite_rgba[:, :, 2].astype(np.int16)
    a = sprite_rgba[:, :, 3]

    # Armored steel boots: opaque, dark-to-mid charcoal/steel (neutral chroma: not red/crimson, not gold)
    opaque = a > 180
    lum = (r + g + b) / 3.0
    not_red = (r - g < 22) & (r - b < 28)
    dark_steel = (lum < 125) & not_red

    # Restrict vertically to bottom 34% of sprite where boots live
    y_start = int(h * 0.66)
    boot_mask = np.zeros((h, w), dtype=bool)
    boot_mask[y_start:, :] = opaque[y_start:, :] & dark_steel[y_start:, :]

    # For frames where sword tip extends far right and low (F0, F1, F4, F5),
    # exclude the far-right sword blade region (keep x <= 78% of sprite width for boot detection)
    if frame_idx in (0, 1, 2, 4, 5):
        boot_mask[:, int(w * 0.76):] = False
    # For F0–F5, exclude far-left trailing cloak tip (x < 10% of sprite width)
    if frame_idx in (0, 1, 2, 3, 4, 5):
        boot_mask[:, :int(w * 0.10)] = False

    ys, xs = np.where(boot_mask)
    if len(ys) < 10:
        # Fallback to all opaque pixels in bottom 20%
        ys, xs = np.where(opaque[int(h * 0.80):, :])
        ys = ys + int(h * 0.80)

    # True ground contact y = 99th percentile of boot_mask ys (robust against 1px noise)
    boot_y = int(np.percentile(ys, 99.5))
    if frame_idx == 3:
        # F3 is a high-speed dash stride with front knee lifted; use midpoint of both boots
        # so the character's torso does not jump horizontally relative to F2 and F4.
        boot_cx = float((xs.min() + xs.max()) / 2.0)
    else:
        sole_xs = xs[ys >= boot_y - max(4, int(h * 0.04))]
        boot_cx = float((sole_xs.min() + sole_xs.max()) / 2.0)
    return boot_cx, boot_y, (int(xs.min()), int(ys.min()), int(xs.max()), boot_y)


def load_font(size: int):
    for fp in (
        "/System/Library/Fonts/PingFang.ttc",
        "/System/Library/Fonts/Hiragino Sans GB.ttc",
        "/System/Library/Fonts/Helvetica.ttc",
    ):
        if os.path.exists(fp):
            try:
                return ImageFont.truetype(fp, size)
            except Exception:
                pass
    return ImageFont.load_default()


def main():
    # 1. Measure reference boss_kain_combat_idle.png F0
    idle_im = Image.open(os.path.join(SPRITES_DIR, "boss_kain_combat_idle.png")).convert("RGBA")
    idle_f0 = np.array(idle_im.crop((0, 0, 256, 256)))
    iy, ix = np.where(idle_f0[:, :, 3] > 20)
    ref_height_px = int(iy.max() - iy.min() + 1)  # 192px
    ref_boot_cx, ref_boot_y, _ = detect_boot_anchor(idle_f0, 7)
    print(f"Reference idle F0: body_h={ref_height_px}px, boot_cx={ref_boot_cx:.1f}, boot_y={ref_boot_y}")

    # 2. Key & split both raw strips
    raw0 = Image.open(os.path.join(SRC_DIR, "raw_strip_0_3.png")).convert("RGB")
    raw1 = Image.open(os.path.join(SRC_DIR, "raw_strip_4_7.png")).convert("RGB")
    frames_raw = split_4_sprites(chroma_key_green(raw0)) + split_4_sprites(chroma_key_green(raw1))

    # 3. Compute single uniform scale from F7 (matching idle F0 height = 192px)
    f7_rgba = frames_raw[7]
    f7_boot_cx, f7_boot_y, _ = detect_boot_anchor(f7_rgba, 7)
    f7_body_h = f7_boot_y + 1  # top of head (y=0 in cropped sprite) to boot sole
    global_scale = ref_height_px / float(f7_body_h)
    print(f"F7 raw size={f7_rgba.shape[1]}x{f7_rgba.shape[0]}, f7_body_h={f7_body_h} -> global_scale={global_scale:.5f}")

    # 4. Resize all 8 frames with uniform scale and determine required cell width
    scaled_frames = []
    max_needed_w = 256
    for idx, raw_f in enumerate(frames_raw):
        sh, sw, _ = raw_f.shape
        nw = max(1, int(round(sw * global_scale)))
        nh = max(1, int(round(sh * global_scale)))
        pil_f = Image.fromarray(raw_f, mode="RGBA").resize((nw, nh), Image.Resampling.LANCZOS)
        arr_f = np.array(pil_f)
        # Clean faint alpha fringe after Lanczos resize (keep crisp HD-2D AA matching boss_kain)
        arr_f[arr_f[:, :, 3] < 24, 3] = 0
        arr_f[arr_f[:, :, 3] < 24, :3] = 0
        bcx, by, bbbox = detect_boot_anchor(arr_f, idx)
        scaled_frames.append((arr_f, bcx, by, bbbox))
        print(f"  F{idx}: scaled={nw}x{nh}, boot_cx={bcx:.1f}, boot_y={by}, boot_bbox={bbbox}")
        max_needed_w = max(max_needed_w, nw + 8)

    # Choose clean cell width: 256 if it fits, else smallest multiple of 32 that gives clean margin
    if max_needed_w <= 256:
        cell_w = 256
    else:
        cell_w = int(np.ceil(max_needed_w / 32.0) * 32)
    cell_h = BASE_HEIGHT
    print(f"Selected cell size: {cell_w}x{cell_h} (max_needed_w={max_needed_w})")

    # Compute target horizontal boot anchor x inside cell so character never slides horizontally
    # Center the boot anchor around the idle F0 relative position (or cell center shifted slightly left for sword reach)
    # In idle F0 (256x256), boot_cx is ~108..112. Let's align all frames to a steady torso/boot center
    # while clamping strictly inside [2, cell_w - 2] so zero pixels clip!
    target_boot_x = cell_w * 0.44
    sheet = Image.new("RGBA", (cell_w * 8, cell_h), (0, 0, 0, 0))
    meta_frames = []

    for idx, (arr_f, bcx, by, bbbox) in enumerate(scaled_frames):
        fh, fw, _ = arr_f.shape
        # Place boot sole strictly at y = TARGET_FOOT_Y (247 -> bottom_pad = 8px)
        # Exception: F3 (high-speed dash) has back foot planted at 247 and front knee lifted,
        # so its detected boot_y is the planted back boot -> sits cleanly at y = 247!
        paste_y = TARGET_FOOT_Y - by
        # Clamp if anything extends below y=253 (e.g. sword tip slightly below boot sole in F4)
        ys_all, xs_all = np.where(arr_f[:, :, 3] > 20)
        lowest_px = paste_y + int(ys_all.max())
        if lowest_px > cell_h - 3:
            # Keep boot on 247, only nudge if literally clipping canvas bottom
            paste_y -= (lowest_px - (cell_h - 3))

        paste_x = int(round(target_boot_x - bcx))
        # Clamp strictly within [3, cell_w - 3 - fw] so zero cape/sword clipping
        paste_x = max(3, min(cell_w - 3 - fw, paste_x))

        cell = Image.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
        cell.paste(Image.fromarray(arr_f, mode="RGBA"), (paste_x, paste_y))
        sheet.paste(cell, (idx * cell_w, 0))

        # Re-measure final cell metrics
        c_arr = np.array(cell)
        cys, cxs = np.where(c_arr[:, :, 3] > 20)
        final_boot_x = round(paste_x + bcx, 1)
        final_boot_y = int(paste_y + by)
        final_bottom_pad = int(cell_h - 1 - final_boot_y)
        spec = FRAME_SPECS[idx]
        meta_frames.append({
            "frame": idx,
            "name": spec["name"],
            "role": spec["role"],
            "duration_s": spec["duration_s"],
            "foot_anchor": [final_boot_x, final_boot_y],
            "boot_bottom_pad_px": final_bottom_pad,
            "content_bbox": [int(cxs.min()), int(cys.min()), int(cxs.max()), int(cys.max())],
            "content_size": [int(cxs.max() - cxs.min() + 1), int(cys.max() - cys.min() + 1)],
            "lowest_pixel_y": int(cys.max()),
        })
        print(f"  Packed F{idx}: boot_anchor=({final_boot_x}, {final_boot_y}), boot_pad={final_bottom_pad}px, bbox=x[{cxs.min()}..{cxs.max()}] y[{cys.min()}..{cys.max()}]")

    sheet.save(OUT_SHEET, format="PNG", optimize=True)
    print(f"Saved sprite sheet: {OUT_SHEET} ({sheet.size[0]}x{sheet.size[1]}, {os.path.getsize(OUT_SHEET)/1024:.1f} KB)")

    # 5. Save metadata JSON
    metadata = {
        "asset": "boss_kain_ultimate.png",
        "boss": "王庭猎星队长 · 凯恩 (Captain Kain)",
        "skill": "猎星断罪斩",
        "sheet_size": [cell_w * 8, cell_h],
        "cell_width": cell_w,
        "cell_height": cell_h,
        "frames": 8,
        "base_height": BASE_HEIGHT,
        "reference_idle_bottom_pad_px": TARGET_BOTTOM_PAD,
        "facing": "right",
        "flip_notes": "Default sprites face right matching boss_kain.png / boss_kain_combat_idle.png / boss_kain_attack.png. Engine flips horizontally (flip_h = true) when facing left.",
        "sprite_sheets_json_entry": {
            "boss_kain_ultimate": {
                "frames": 8,
                "base_height": BASE_HEIGHT
            }
        },
        "timeline_mapping_godot": {
            "pre_cutin_charge_s": 0.42,
            "cutin_duration_s": 1.16,
            "dash_window_s": 0.22,
            "hit_time_s": 0.22,
            "hitstop_s": 0.133,
            "return_window_s": 0.34,
            "startup_frames": [0, 1],
            "dash_frames": [2, 3],
            "hit_frame": 4,
            "hitstop_hold_frame": 4,
            "recovery_frames": [5, 6, 7],
            "total_action_duration_s": round(sum(f["duration_s"] for f in FRAME_SPECS), 3),
        },
        "frame_details": meta_frames,
    }
    with open(OUT_META, "w", encoding="utf-8") as f:
        json.dump(metadata, f, ensure_ascii=False, indent=2)
    print(f"Saved metadata: {OUT_META}")

    # 6. Render high-res inspection contact sheet docs/visuals/boss-kain-ultimate-sprites.png
    f_title = load_font(28)
    f_sub = load_font(16)
    f_lbl = load_font(15)
    f_sm = load_font(13)

    cols = 4
    card_w = max(cell_w + 40, 360)
    card_h = cell_h + 76
    pad = 24
    cw = pad * (cols + 1) + card_w * cols
    ch = 110 + card_h * 2 + 76 + (cell_h + 72) + 40
    board = Image.new("RGB", (cw, ch), (15, 18, 26))
    dr = ImageDraw.Draw(board)

    dr.rectangle([0, 0, cw, 86], fill=(22, 26, 38))
    dr.rectangle([0, 84, cw, 88], fill=(186, 46, 56))
    dr.text((28, 16), f"凯恩专属奥义精灵图校验板 — boss_kain_ultimate.png ({cell_w}×{cell_h} × 8 帧, base_height={BASE_HEIGHT})", fill=(246, 238, 222), font=f_title)
    dr.text((28, 54), "青色横线 = 脚底基准 y=247 (bottom_pad=8px) | 黄色十字 = 逐帧靴底锚点 | 下排对照 boss_kain_combat_idle.png 全 4 帧比例", fill=(176, 186, 206), font=f_sub)

    for idx in range(8):
        row = idx // cols
        col = idx % cols
        x0 = pad + col * (card_w + pad)
        y0 = 104 + row * (card_h + 16)
        dr.rectangle([x0, y0, x0 + card_w, y0 + card_h], fill=(24, 28, 40), outline=(74, 82, 106), width=2)
        # Checkerboard behind sprite area
        sx0 = x0 + (card_w - cell_w) // 2
        sy0 = y0 + 8
        for cy in range(0, cell_h, 16):
            for cx in range(0, cell_w, 16):
                c = (32, 37, 50) if ((cx // 16 + cy // 16) % 2 == 0) else (26, 30, 42)
                dr.rectangle([sx0 + cx, sy0 + cy, sx0 + min(cell_w, cx + 16), sy0 + min(cell_h, cy + 16)], fill=c)
        # Ground baseline y=247
        dr.line([sx0, sy0 + TARGET_FOOT_Y, sx0 + cell_w, sy0 + TARGET_FOOT_Y], fill=(64, 210, 210), width=1)
        cell_crop = sheet.crop((idx * cell_w, 0, (idx + 1) * cell_w, cell_h))
        board.paste(cell_crop, (sx0, sy0), cell_crop)
        # Boot anchor crosshair
        bx, by = meta_frames[idx]["foot_anchor"]
        ax, ay = int(sx0 + bx), int(sy0 + by)
        dr.line([ax - 8, ay, ax + 8, ay], fill=(255, 220, 90), width=2)
        dr.line([ax, ay - 8, ax, ay + 8], fill=(255, 220, 90), width=2)
        # Labels
        spec = FRAME_SPECS[idx]
        mf = meta_frames[idx]
        dr.rectangle([x0 + 2, y0 + cell_h + 12, x0 + card_w - 2, y0 + card_h - 2], fill=(28, 32, 46))
        dr.text((x0 + 12, y0 + cell_h + 18), f"{spec['label']}  ({spec['duration_s']:.3f}s)", fill=(244, 232, 210), font=f_lbl)
        dr.text((x0 + 12, y0 + cell_h + 42), f"boot=({bx:.1f}, {by})  pad={mf['boot_bottom_pad_px']}px  size={mf['content_size'][0]}×{mf['content_size'][1]}", fill=(160, 172, 194), font=f_sm)

    # Bottom row: 4 frames of boss_kain_combat_idle.png for direct scale & foot baseline comparison
    ry = 104 + card_h * 2 + 68
    dr.text((pad, ry - 30), "对照参考：现有 boss_kain_combat_idle.png 全 4 帧（256×256, bottom_pad=8px）", fill=(235, 192, 118), font=f_sub)
    for i in range(4):
        x0 = pad + i * (card_w + pad)
        dr.rectangle([x0, ry, x0 + card_w, ry + cell_h + 52], fill=(22, 26, 36), outline=(88, 128, 98), width=2)
        sx0 = x0 + (card_w - 256) // 2
        sy0 = ry + 8
        dr.line([sx0, sy0 + TARGET_FOOT_Y, sx0 + 256, sy0 + TARGET_FOOT_Y], fill=(64, 210, 210), width=1)
        ic = idle_im.crop((i * 256, 0, (i + 1) * 256, 256))
        board.paste(ic, (sx0, sy0), ic)
        dr.text((x0 + 12, ry + cell_h + 18), f"boss_kain_combat_idle F{i} (256×256, y=247)", fill=(180, 224, 190), font=f_lbl)

    os.makedirs(os.path.dirname(OUT_CONTACT), exist_ok=True)
    board.save(OUT_CONTACT, format="PNG", optimize=True)
    print(f"Saved inspection board: {OUT_CONTACT} ({board.size[0]}x{board.size[1]})")


if __name__ == "__main__":
    main()
