#!/usr/bin/env python3
"""Render offline comparison video docs/visuals/ultimate-return-casters.mp4.

Shows Lyra & Mia with:
  1. Elevation / standard caster rhythm at 6.5 fps (1x speed AND 0.5x slow-motion)
     - Cut-in tail (lyra.ogv / mia.ogv) -> Old hero_*_cast.png vs New hero_*_ultimate.png
     - Transitions into ACTUAL animated hero_*_combat_idle.png to verify zero-slide recovery
     - Separately annotates first visible release frame (F2), release/cue (0.45s / 0.48s),
       and first settlement tick (0.65s lightning / 0.66s heal)
  2. Stone Bridge manual rhythm (BridgeTacticsManager.gd):
     - Cut-in tail -> pre-charged F1 -> manual snap to holdable F2 at 0.15s (Lyra) / 0.20s (Mia)
       -> settle -> ACTUAL animated hero_*_combat_idle.png
  3. 1x native pixel-size comparison panel on every battle frame.

Strictly offline sample: reads splatblade_godot/assets/ read-only and writes only
docs/visuals/ultimate-return-casters.mp4.
"""
from __future__ import annotations

import os
import subprocess
import tempfile
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

WORK_DIR = Path(__file__).resolve().parent
REPO_ROOT = WORK_DIR.parents[2]
SPRITES_DIR = REPO_ROOT / "splatblade_godot" / "assets" / "sprites"
VIDEOS_DIR = REPO_ROOT / "splatblade_godot" / "assets" / "videos" / "ultimate"
OUT_MP4 = REPO_ROOT / "docs" / "visuals" / "ultimate-return-casters.mp4"

W, H = 1280, 720
FPS = 26  # Exact 4x multiple of 6.5 fps -> 1x = 4 ticks/frame, 0.5x = 8 ticks/frame


def load_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    for path in (
        "/System/Library/Fonts/PingFang.ttc",
        "/System/Library/Fonts/STHeiti Medium.ttc",
        "/System/Library/Fonts/Hiragino Sans GB.ttc",
        "/System/Library/Fonts/Helvetica.ttc",
    ):
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size)
            except Exception:
                pass
    return ImageFont.load_default()


FONT_TITLE = load_font(25)
FONT_LABEL = load_font(18)
FONT_SMALL = load_font(14)
FONT_BADGE = load_font(14)


def extract_video_frames(ogv_path: Path, tmp_dir: Path, prefix: str) -> list[Image.Image]:
    pat = tmp_dir / f"{prefix}_%04d.png"
    env = os.environ.copy()
    env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:" + env.get("PATH", "")
    subprocess.run(
        [
            "ffmpeg", "-y", "-v", "error",
            "-i", str(ogv_path),
            "-vf", f"fps={FPS},scale={W}:{H}:force_original_aspect_ratio=decrease,pad={W}:{H}:(ow-iw)/2:(oh-ih)/2:color=0x10141E",
            str(pat),
        ],
        check=True,
        env=env,
    )
    return [Image.open(f).convert("RGB") for f in sorted(tmp_dir.glob(f"{prefix}_*.png"))]


def load_strip_cells(path: Path, frames: int = 6) -> list[Image.Image]:
    im = Image.open(path).convert("RGBA")
    cw = im.width // frames
    ch = im.height
    return [im.crop((i * cw, 0, (i + 1) * cw, ch)) for i in range(frames)]


def draw_battle_panel(
    canvas: Image.Image,
    box: tuple[int, int, int, int],
    title: str,
    accent: tuple[int, int, int],
    sprite: Image.Image,
    scale: int,
    foot_y_offset: int,
    highlight_col: tuple[int, int, int] | None = None,
    sub_label: str = "",
) -> None:
    x0, y0, x1, y1 = box
    draw = ImageDraw.Draw(canvas)
    border_col = highlight_col if highlight_col else (62, 74, 98)
    border_w = 3 if highlight_col else 1
    draw.rounded_rectangle(box, radius=10, fill=(24, 30, 44), outline=border_col, width=border_w)

    draw.text((x0 + 14, y0 + 10), title, fill=accent, font=FONT_LABEL)
    if sub_label:
        draw.text((x0 + 14, y0 + 34), sub_label, fill=(175, 188, 212), font=FONT_SMALL)

    cx = (x0 + x1) // 2
    base_y = y1 - foot_y_offset
    tile_rx = min(130, (x1 - x0) // 2 - 24)
    tile_ry = max(14, tile_rx // 5)
    draw.ellipse(
        (cx - tile_rx, base_y - tile_ry, cx + tile_rx, base_y + tile_ry),
        fill=(34, 44, 64),
        outline=(64, 82, 112),
        width=1,
    )
    draw.line([(x0 + 18, base_y), (x1 - 18, base_y)], fill=(58, 96, 84), width=1)
    # Center alignment hairline (matches Godot cell center)
    draw.line([(cx, base_y - 16), (cx, base_y + 12)], fill=(70, 110, 145), width=1)

    sw, sh = sprite.width * scale, sprite.height * scale
    big = sprite.resize((sw, sh), Image.Resampling.NEAREST)
    px = cx - sw // 2
    py = base_y - (sprite.height - 4) * scale
    canvas.paste(big, (px, py), big)


def make_header_bar(canvas: Image.Image, title: str, mode_text: str) -> None:
    draw = ImageDraw.Draw(canvas)
    draw.rectangle((0, 0, W, 68), fill=(15, 19, 29))
    draw.line([(0, 68), (W, 68)], fill=(48, 58, 80), width=1)
    draw.text((28, 12), title, fill=(240, 245, 255), font=FONT_TITLE)
    draw.text((28, 44), mode_text, fill=(148, 196, 255), font=FONT_SMALL)
    prov = "离线对比样片 · 未修改 Godot 战斗代码 · 原片尾帧 + 6.5fps/石桥双节奏离线合成"
    bbox = draw.textbbox((0, 0), prov, font=FONT_SMALL)
    pw = bbox[2] - bbox[0]
    draw.text((W - pw - 24, 24), prov, fill=(160, 172, 194), font=FONT_SMALL)


def render_cutin_frame(raw_frame: Image.Image, hero_title: str, mode_text: str, tag: str) -> Image.Image:
    canvas = Image.new("RGB", (W, H), (16, 20, 30))
    avail_h = H - 96
    scaled = raw_frame.resize((int(W * avail_h / H), avail_h), Image.Resampling.BILINEAR)
    x_off = (W - scaled.width) // 2
    canvas.paste(scaled, (x_off, 80))
    make_header_bar(canvas, hero_title, mode_text)
    draw = ImageDraw.Draw(canvas)
    draw.rounded_rectangle((x_off + 18, 94, x_off + 360, 130), radius=6, fill=(15, 19, 29), outline=(245, 200, 90), width=2)
    draw.text((x_off + 30, 102), tag, fill=(252, 224, 130), font=FONT_BADGE)
    return canvas


def render_compare_frame(
    hero_title: str,
    mode_text: str,
    old_cell: Image.Image,
    new_cell: Image.Image,
    fidx: int,
    elapsed_sec: float,
    timeline_title: str,
    slot_labels: list[str],
    release_slots: set[int],
    settle_slots: set[int],
    event_badge: str = "",
    is_combat_idle: bool = False,
    idle_frame_idx: int = 0,
) -> Image.Image:
    canvas = Image.new("RGB", (W, H), (16, 20, 30))
    make_header_bar(canvas, hero_title, mode_text)

    hl_col = None
    if not is_combat_idle:
        if fidx in release_slots:
            hl_col = (245, 200, 90)  # gold for release / cue
        elif fidx in settle_slots:
            hl_col = (120, 225, 255)  # cyan for settlement tick

    if is_combat_idle:
        f_label = f"combat_idle F{idle_frame_idx} (真实战斗待机衔接)"
    else:
        f_label = f"F{fidx} ({elapsed_sec:.2f}s)"

    draw_battle_panel(
        canvas,
        box=(28, 86, 488, 558),
        title="旧动作 (hero_*_cast.png)",
        accent=(235, 150, 145),
        sprite=old_cell,
        scale=3,
        foot_y_offset=85,
        highlight_col=None,
        sub_label=f"{f_label} · 3x 放大观察",
    )

    new_sub = f"{f_label} · 3x 放大观察" + (f" · {event_badge}" if event_badge else "")
    draw_battle_panel(
        canvas,
        box=(508, 86, 968, 558),
        title="新动作 (专属奥义回归)",
        accent=(130, 235, 195),
        sprite=new_cell,
        scale=3,
        foot_y_offset=85,
        highlight_col=hl_col,
        sub_label=new_sub,
    )

    # Right panel: 1x Native Pixel Size Comparison
    draw = ImageDraw.Draw(canvas)
    rx0, ry0, rx1, ry1 = 988, 86, 1252, 558
    draw.rounded_rectangle((rx0, ry0, rx1, ry1), radius=10, fill=(24, 30, 44), outline=(72, 86, 112), width=1)
    draw.text((rx0 + 14, ry0 + 10), "1x 原生像素尺寸对照", fill=(215, 226, 245), font=FONT_LABEL)
    draw.text((rx0 + 14, ry0 + 34), "实际战棋 1:1 观感", fill=(160, 174, 198), font=FONT_SMALL)

    cx_r = (rx0 + rx1) // 2
    y_old_base = 265
    draw.text((rx0 + 16, 140), "旧动作 (1x)", fill=(235, 150, 145), font=FONT_SMALL)
    draw.ellipse((cx_r - 36, y_old_base - 8, cx_r + 36, y_old_base + 8), fill=(36, 46, 66), outline=(66, 84, 114))
    canvas.paste(old_cell, (cx_r - old_cell.width // 2, y_old_base - (old_cell.height - 4)), old_cell)

    draw.line([(rx0 + 16, 315), (rx1 - 16, 315)], fill=(48, 58, 80), width=1)

    y_new_base = 475
    draw.text((rx0 + 16, 336), "新动作 (1x)", fill=(130, 235, 195), font=FONT_SMALL)
    draw.ellipse((cx_r - 36, y_new_base - 8, cx_r + 36, y_new_base + 8), fill=(36, 46, 66), outline=hl_col if hl_col else (66, 84, 114))
    canvas.paste(new_cell, (cx_r - new_cell.width // 2, y_new_base - (new_cell.height - 4)), new_cell)

    # Bottom timeline strip
    ty0, ty1 = 576, 698
    draw.rounded_rectangle((28, ty0, W - 28, ty1), radius=10, fill=(20, 25, 36), outline=(52, 62, 84), width=1)
    draw.text((46, ty0 + 10), timeline_title, fill=(205, 216, 235), font=FONT_SMALL)

    box_w = 178
    gap = 16
    start_x = 46
    for i in range(6):
        bx0 = start_x + i * (box_w + gap)
        bx1 = bx0 + box_w
        by0, by1 = ty0 + 38, ty1 - 14
        active = (not is_combat_idle) and (i == fidx)
        is_rel = i in release_slots
        is_set = i in settle_slots
        fill = (44, 68, 96) if active else (28, 34, 48)
        if active and is_rel:
            out_c = (245, 200, 90)
        elif active and is_set:
            out_c = (120, 225, 255)
        elif active:
            out_c = (130, 235, 195)
        elif is_rel:
            out_c = (145, 118, 56)
        elif is_set:
            out_c = (62, 120, 148)
        else:
            out_c = (56, 66, 88)
        draw.rounded_rectangle((bx0, by0, bx1, by1), radius=6, fill=fill, outline=out_c, width=2 if active else 1)
        lines = slot_labels[i].split("\n")
        draw.text((bx0 + 10, by0 + 8), lines[0], fill=(245, 248, 255) if active else (175, 188, 208), font=FONT_BADGE)
        if len(lines) > 1:
            sub_col = (252, 224, 130) if is_rel else ((140, 230, 255) if is_set else (130, 144, 168))
            draw.text((bx0 + 10, by0 + 30), lines[1], fill=sub_col, font=FONT_SMALL)

    return canvas


def main() -> None:
    OUT_MP4.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="sb_casters_") as td:
        tmp = Path(td)
        lyra_cutin = extract_video_frames(VIDEOS_DIR / "lyra.ogv", tmp, "lyra")
        mia_cutin = extract_video_frames(VIDEOS_DIR / "mia.ogv", tmp, "mia")

        heroes = [
            {
                "title": "莱拉 · 苍雷星陨  (Lyra Ultimate Return · 6.5 fps)",
                "cutin": lyra_cutin,
                "cutin_tag": "lyra.ogv 末帧 (高举法杖引雷) -> 切回战场",
                "old": load_strip_cells(SPRITES_DIR / "hero_lyra_cast.png", 6),
                "new": load_strip_cells(WORK_DIR / "hero_lyra_ultimate.png", 6),
                "idle": load_strip_cells(SPRITES_DIR / "hero_lyra_combat_idle.png", 6),
                "elev_title": "高低差/常规战场 6.5 fps · 首个可见释放帧 F2 (0.31s) · 释放 0.45s (F3) · 首次落雷结算 ~0.65s (F4)",
                "elev_slots": [
                    "F0 (0.00s)\n承接特写高举",
                    "F1 (0.15s)\n蓄力张力顶点",
                    "F2 (0.31s)\n★ 首释放/挥落",
                    "F3 (0.46s)\n★ 0.45s 释放峰",
                    "F4 (0.62s)\n◆ 0.65s 落雷结算",
                    "F5 (0.77s)\n收招接战斗待机",
                ],
                "elev_badges": {2: "★ 首个可见释放帧(可停留)", 3: "★ 0.45s 释放爆发", 4: "◆ ~0.65s 首次落雷结算"},
                "bridge_title": "石桥战场手动节奏 · 特写前蓄力至 F1 -> 切回后 ~0.15s 手动切 F2 释放停留 -> 收招接战斗待机",
                "bridge_release_ticks": 4,  # 4/26 = 0.154s (~0.15s)
                "bridge_release_sec": 0.15,
                "bridge_slots": [
                    "F0 (特写前)\n起势高举",
                    "F1 (0.00s)\n特写回切停留",
                    "F2 (0.15s)\n★ 手动切释放",
                    "F3 (余势)\n雷电回弹",
                    "F4 (收势)\n衣发回落",
                    "F5 (收招)\n接战斗待机",
                ],
            },
            {
                "title": "米娅 · 圣灯祈福  (Mia Ultimate Return · 6.5 fps)",
                "cutin": mia_cutin,
                "cutin_tag": "mia.ogv 末帧 (双手托灯祈福) -> 切回战场",
                "old": load_strip_cells(SPRITES_DIR / "hero_mia_cast.png", 6),
                "new": load_strip_cells(WORK_DIR / "hero_mia_ultimate.png", 6),
                "idle": load_strip_cells(SPRITES_DIR / "hero_mia_combat_idle.png", 6),
                "elev_title": "高低差/常规战场 6.5 fps · 首个可见释放帧 F2 (0.31s) · 起效提示 0.48s (F3) · 首次回复结算 ~0.66s (F4)",
                "elev_slots": [
                    "F0 (0.00s)\n承接双手托灯",
                    "F1 (0.15s)\n舒展高举祈祷",
                    "F2 (0.31s)\n★ 首释放/祝福",
                    "F3 (0.46s)\n★ 0.48s 起效提示",
                    "F4 (0.62s)\n◆ 0.66s 回复结算",
                    "F5 (0.77s)\n收招接战斗待机",
                ],
                "elev_badges": {2: "★ 首个可见释放帧(可停留)", 3: "★ 0.48s 起效提示", 4: "◆ ~0.66s 首次回复结算"},
                "bridge_title": "石桥战场手动节奏 · 特写前蓄力至 F1 -> 切回后 ~0.20s 手动切 F2 祝福停留 -> 收招接战斗待机",
                "bridge_release_ticks": 5,  # 5/26 = 0.192s (~0.20s)
                "bridge_release_sec": 0.20,
                "bridge_slots": [
                    "F0 (特写前)\n双手托灯",
                    "F1 (0.00s)\n特写回切停留",
                    "F2 (0.20s)\n★ 手动切释放",
                    "F3 (余势)\n圣光微扬",
                    "F4 (收势)\n温柔落灯",
                    "F5 (收招)\n接战斗待机",
                ],
            },
        ]

        frame_dir = tmp / "out_frames"
        frame_dir.mkdir()
        seq_idx = 0

        def emit(img: Image.Image, repeat: int = 1) -> None:
            nonlocal seq_idx
            for _ in range(repeat):
                img.save(frame_dir / f"f_{seq_idx:05d}.png")
                seq_idx += 1

        for h in heroes:
            # --- 1. Elevation 1x speed (6.5 fps) ---
            mode_1x = "高低差/常规战场 · 1x 原速 (6.5 fps) · 接真实 combat_idle 动态待机"
            for cf in h["cutin"][-16:]:
                emit(render_cutin_frame(cf, h["title"], mode_1x, h["cutin_tag"]), 1)
            for fidx in range(6):
                fr = render_compare_frame(
                    h["title"], mode_1x, h["old"][fidx], h["new"][fidx],
                    fidx, fidx / 6.5, h["elev_title"], h["elev_slots"],
                    release_slots={2, 3}, settle_slots={4},
                    event_badge=h["elev_badges"].get(fidx, ""),
                )
                emit(fr, 4)  # 4/26s = 1/6.5s
            # Transition directly into actual animated hero_*_combat_idle.png (4 frames at ~6.5fps)
            for idx_i in range(4):
                fr = render_compare_frame(
                    h["title"], mode_1x, h["idle"][idx_i], h["idle"][idx_i],
                    5, (6 + idx_i) / 6.5, h["elev_title"], h["elev_slots"],
                    release_slots={2, 3}, settle_slots={4},
                    is_combat_idle=True, idle_frame_idx=idx_i,
                )
                emit(fr, 4)

            # --- 2. Elevation 0.5x slow-motion (3.25 fps) ---
            mode_half = "高低差/常规战场 · 0.5x 半速慢放 (3.25 fps) · 逐帧审查释放与脚底衔接"
            for cf in h["cutin"][-10:]:
                emit(render_cutin_frame(cf, h["title"], mode_half, h["cutin_tag"]), 2)
            for fidx in range(6):
                fr = render_compare_frame(
                    h["title"], mode_half, h["old"][fidx], h["new"][fidx],
                    fidx, fidx / 6.5, h["elev_title"], h["elev_slots"],
                    release_slots={2, 3}, settle_slots={4},
                    event_badge=h["elev_badges"].get(fidx, ""),
                )
                emit(fr, 8)  # 8/26s = 1/3.25s (exact 0.5x)
            for idx_i in range(2):
                fr = render_compare_frame(
                    h["title"], mode_half, h["idle"][idx_i], h["idle"][idx_i],
                    5, (6 + idx_i) / 6.5, h["elev_title"], h["elev_slots"],
                    release_slots={2, 3}, settle_slots={4},
                    is_combat_idle=True, idle_frame_idx=idx_i,
                )
                emit(fr, 6)

            # --- 3. Stone Bridge manual rhythm (1x speed) ---
            mode_bridge = f"石桥战场手动节奏 · 1x 原速 (回切 F1 -> {h['bridge_release_sec']:.2f}s 手动切 F2 停留)"
            for cf in h["cutin"][-14:]:
                emit(render_cutin_frame(cf, h["title"], mode_bridge, h["cutin_tag"]), 1)
            # Hold F1 for bridge_release_ticks (~0.15s / ~0.20s)
            fr_f1 = render_compare_frame(
                h["title"], mode_bridge, h["old"][1], h["new"][1],
                1, 0.0, h["bridge_title"], h["bridge_slots"],
                release_slots={2}, settle_slots={3},
                event_badge="特写回切停留 F1",
            )
            emit(fr_f1, h["bridge_release_ticks"])
            # Snap manually to holdable F2 (hold ~0.46s = 12 ticks)
            fr_f2 = render_compare_frame(
                h["title"], mode_bridge, h["old"][2], h["new"][2],
                2, h["bridge_release_sec"], h["bridge_title"], h["bridge_slots"],
                release_slots={2}, settle_slots={3},
                event_badge=f"★ {h['bridge_release_sec']:.2f}s 手动切 F2 停留释放",
            )
            emit(fr_f2, 12)
            # Settle F3 -> F4 -> F5 -> combat_idle
            for fidx in (3, 4, 5):
                fr = render_compare_frame(
                    h["title"], mode_bridge, h["old"][fidx], h["new"][fidx],
                    fidx, h["bridge_release_sec"] + (fidx - 1) / 6.5,
                    h["bridge_title"], h["bridge_slots"],
                    release_slots={2}, settle_slots={3},
                )
                emit(fr, 4)
            for idx_i in range(3):
                fr = render_compare_frame(
                    h["title"], mode_bridge, h["idle"][idx_i], h["idle"][idx_i],
                    5, h["bridge_release_sec"] + 0.85,
                    h["bridge_title"], h["bridge_slots"],
                    release_slots={2}, settle_slots={3},
                    is_combat_idle=True, idle_frame_idx=idx_i,
                )
                emit(fr, 4)

        env = os.environ.copy()
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:" + env.get("PATH", "")
        subprocess.run(
            [
                "ffmpeg", "-y", "-v", "error",
                "-framerate", str(FPS),
                "-i", str(frame_dir / "f_%05d.png"),
                "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "18",
                "-movflags", "+faststart",
                str(OUT_MP4),
            ],
            check=True,
            env=env,
        )
        print(f"RENDERED {OUT_MP4} ({seq_idx} frames, {seq_idx / FPS:.2f}s @ {FPS}fps)")


if __name__ == "__main__":
    main()
