#!/usr/bin/env python3
"""Render offline comparison video docs/visuals/ultimate-return-pilot.mp4.

Shows:
  1. Luna (luna.ogv tail -> Old hero_luna_attack.png vs New hero_luna_ultimate.png)
     - 1x speed (14 fps) + 1x native pixel-size comparison
     - 0.5x speed (7 fps) + 1x native pixel-size comparison
  2. Baldo (baldo.ogv tail -> Old hero_baldo_attack.png vs New hero_baldo_ultimate.png)
     - 1x speed (14 fps) + 1x native pixel-size comparison
     - 0.5x speed (7 fps) + 1x native pixel-size comparison

Strictly offline sample: reads splatblade_godot/assets/ read-only and writes only
docs/visuals/ultimate-return-pilot.mp4.
"""
from __future__ import annotations

import json
import os
import subprocess
import tempfile
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

WORK_DIR = Path(__file__).resolve().parent
REPO_ROOT = WORK_DIR.parents[2]
SPRITES_DIR = REPO_ROOT / "splatblade_godot" / "assets" / "sprites"
VIDEOS_DIR = REPO_ROOT / "splatblade_godot" / "assets" / "videos" / "ultimate"
OUT_MP4 = REPO_ROOT / "docs" / "visuals" / "ultimate-return-pilot.mp4"

W, H = 1280, 720
FPS = 28  # Exact 2x multiple of 14 fps -> 1x = 2 ticks/frame, 0.5x = 4 ticks/frame


def load_font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = [
        "/System/Library/Fonts/PingFang.ttc",
        "/System/Library/Fonts/STHeiti Medium.ttc",
        "/System/Library/Fonts/Hiragino Sans GB.ttc",
        "/System/Library/Fonts/Helvetica.ttc",
    ]
    for path in candidates:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size)
            except Exception:
                pass
    return ImageFont.load_default()


FONT_TITLE = load_font(26)
FONT_SUB = load_font(17)
FONT_LABEL = load_font(18)
FONT_SMALL = load_font(14)
FONT_BADGE = load_font(15)


def extract_video_frames(ogv_path: Path, tmp_dir: Path, prefix: str) -> list[Image.Image]:
    """Extract all frames of a short .ogv cut-in at 28 fps via ffmpeg."""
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
    files = sorted(tmp_dir.glob(f"{prefix}_*.png"))
    return [Image.open(f).convert("RGB") for f in files]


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
    highlight: bool = False,
    sub_label: str = "",
) -> None:
    x0, y0, x1, y1 = box
    draw = ImageDraw.Draw(canvas)
    border_col = (245, 200, 90) if highlight else (62, 74, 98)
    border_w = 3 if highlight else 1
    draw.rounded_rectangle(box, radius=10, fill=(24, 30, 44), outline=border_col, width=border_w)

    # Header bar
    draw.text((x0 + 14, y0 + 10), title, fill=accent, font=FONT_LABEL)
    if sub_label:
        draw.text((x0 + 14, y0 + 34), sub_label, fill=(175, 188, 212), font=FONT_SMALL)

    # Tactical ground tile ellipse & baseline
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

    # Paste sprite nearest-neighbor aligned on foot baseline (bottom margin = 4px in 1x)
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
    prov = "离线对比样片 · 未修改 Godot 战斗代码 · 原片尾帧 + 14fps 精灵离线合成"
    bbox = draw.textbbox((0, 0), prov, font=FONT_SMALL)
    pw = bbox[2] - bbox[0]
    draw.text((W - pw - 24, 24), prov, fill=(160, 172, 194), font=FONT_SMALL)


def render_cutin_frame(raw_frame: Image.Image, hero_title: str, mode_text: str, tag: str) -> Image.Image:
    canvas = Image.new("RGB", (W, H), (16, 20, 30))
    # Fit cut-in nicely below header
    avail_h = H - 96
    scaled = raw_frame.resize((int(W * avail_h / H), avail_h), Image.Resampling.BILINEAR)
    x_off = (W - scaled.width) // 2
    canvas.paste(scaled, (x_off, 80))
    make_header_bar(canvas, hero_title, mode_text)
    draw = ImageDraw.Draw(canvas)
    draw.rounded_rectangle((x_off + 18, 94, x_off + 310, 130), radius=6, fill=(15, 19, 29), outline=(245, 200, 90), width=2)
    draw.text((x_off + 30, 102), tag, fill=(252, 224, 130), font=FONT_BADGE)
    return canvas


def render_compare_frame(
    hero_title: str,
    mode_text: str,
    old_cell: Image.Image,
    new_cell: Image.Image,
    idle_cell: Image.Image,
    fidx: int,
    elapsed_sec: float,
    trigger_sec: float,
    trigger_frames: tuple[int, ...],
    trigger_label: str,
    is_idle_hold: bool = False,
) -> Image.Image:
    canvas = Image.new("RGB", (W, H), (16, 20, 30))
    make_header_bar(canvas, hero_title, mode_text)

    is_trig = (not is_idle_hold) and (fidx in trigger_frames)
    f_label = "IDLE (回归待机)" if is_idle_hold else f"F{fidx}  ({elapsed_sec:.2f}s)"

    # Left panel: Old attack (3x)
    draw_battle_panel(
        canvas,
        box=(28, 86, 488, 560),
        title="旧动作 (原普攻回切)",
        accent=(235, 150, 145),
        sprite=idle_cell if is_idle_hold else old_cell,
        scale=3,
        foot_y_offset=95,
        highlight=False,
        sub_label=f"{f_label} · 3x 放大观察",
    )

    # Center panel: New ultimate-return (3x)
    draw_battle_panel(
        canvas,
        box=(508, 86, 968, 560),
        title="新动作 (专属奥义回归)",
        accent=(130, 235, 195),
        sprite=idle_cell if is_idle_hold else new_cell,
        scale=3,
        foot_y_offset=95,
        highlight=is_trig,
        sub_label=f"{f_label} · 3x 放大观察" + (f" · ★ {trigger_label}" if is_trig else ""),
    )

    # Right panel: 1x Native Pixel Size Comparison (Old top, New bottom)
    draw = ImageDraw.Draw(canvas)
    rx0, ry0, rx1, ry1 = 988, 86, 1252, 560
    draw.rounded_rectangle((rx0, ry0, rx1, ry1), radius=10, fill=(24, 30, 44), outline=(72, 86, 112), width=1)
    draw.text((rx0 + 14, ry0 + 10), "1x 原生像素尺寸对照", fill=(215, 226, 245), font=FONT_LABEL)
    draw.text((rx0 + 14, ry0 + 34), "实际战棋 1:1 观感", fill=(160, 174, 198), font=FONT_SMALL)

    # Native Old
    cx_r = (rx0 + rx1) // 2
    old_sp = idle_cell if is_idle_hold else old_cell
    new_sp = idle_cell if is_idle_hold else new_cell

    y_old_base = 265
    draw.text((rx0 + 16, 140), "旧动作 (1x)", fill=(235, 150, 145), font=FONT_SMALL)
    draw.ellipse((cx_r - 36, y_old_base - 8, cx_r + 36, y_old_base + 8), fill=(36, 46, 66), outline=(66, 84, 114))
    canvas.paste(old_sp, (cx_r - old_sp.width // 2, y_old_base - (old_sp.height - 4)), old_sp)

    draw.line([(rx0 + 16, 315), (rx1 - 16, 315)], fill=(48, 58, 80), width=1)

    y_new_base = 475
    draw.text((rx0 + 16, 336), "新动作 (1x)", fill=(130, 235, 195), font=FONT_SMALL)
    draw.ellipse((cx_r - 36, y_new_base - 8, cx_r + 36, y_new_base + 8), fill=(36, 46, 66), outline=(130, 235, 195) if is_trig else (66, 84, 114))
    canvas.paste(new_sp, (cx_r - new_sp.width // 2, y_new_base - (new_sp.height - 4)), new_sp)

    # Bottom timeline strip showing F0..F5 progress and battle trigger point
    ty0, ty1 = 580, 696
    draw.rounded_rectangle((28, ty0, W - 28, ty1), radius=10, fill=(20, 25, 36), outline=(52, 62, 84), width=1)
    draw.text((46, ty0 + 12), f"帧序时间轴 (14 fps, 战斗触发时刻 ~{trigger_sec:.2f}s)", fill=(205, 216, 235), font=FONT_SMALL)

    box_w = 178
    gap = 16
    start_x = 46
    for i in range(6):
        bx0 = start_x + i * (box_w + gap)
        bx1 = bx0 + box_w
        by0, by1 = ty0 + 40, ty1 - 18
        active = (not is_idle_hold) and (i == fidx)
        trig_slot = i in trigger_frames
        fill = (44, 68, 96) if active else (28, 34, 48)
        out_c = (245, 200, 90) if (active and trig_slot) else ((130, 235, 195) if active else ((140, 116, 56) if trig_slot else (56, 66, 88)))
        draw.rounded_rectangle((bx0, by0, bx1, by1), radius=6, fill=fill, outline=out_c, width=2 if active else 1)
        t_s = i / 14.0
        txt = f"F{i}  ({t_s:.2f}s)" + (" ★" if trig_slot else "")
        draw.text((bx0 + 14, by0 + 16), txt, fill=(245, 248, 255) if active else (168, 180, 200), font=FONT_BADGE)

    return canvas


def main() -> None:
    OUT_MP4.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="sb_pilot_") as td:
        tmp = Path(td)
        luna_cutin = extract_video_frames(VIDEOS_DIR / "luna.ogv", tmp, "luna")
        baldo_cutin = extract_video_frames(VIDEOS_DIR / "baldo.ogv", tmp, "baldo")

        heroes = [
            {
                "title": "露娜 · 苍风雪鸮星雨  (Luna Ultimate Return)",
                "cutin": luna_cutin,
                "cutin_tag": "原片尾段 -> F69 满弓切回战场",
                "old": load_strip_cells(SPRITES_DIR / "hero_luna_attack.png", 6),
                "new": load_strip_cells(WORK_DIR / "hero_luna_ultimate.png", 6),
                "idle": Image.open(SPRITES_DIR / "hero_luna.png").convert("RGBA"),
                "trigger_sec": 0.19,
                "trigger_frames": (2, 3),
                "trigger_label": "0.19s 离弦放箭触发点",
            },
            {
                "title": "巴尔多 · 熔岩锻魂破  (Baldo Ultimate Return)",
                "cutin": baldo_cutin,
                "cutin_tag": "原片尾段 -> F74 砸锤下劈切回战场",
                "old": load_strip_cells(SPRITES_DIR / "hero_baldo_attack.png", 6),
                "new": load_strip_cells(WORK_DIR / "hero_baldo_ultimate.png", 6),
                "idle": Image.open(SPRITES_DIR / "hero_baldo.png").convert("RGBA"),
                "trigger_sec": 0.28,
                "trigger_frames": (2, 3),
                "trigger_label": "0.28s 落地冲击波触发点",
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
            # --- 1x Speed (14 fps): 2 loops of (cut-in tail -> 6 action frames -> brief idle hold) ---
            mode_1x = "1x 实速对比 (14 fps) · 连续播放 2 次观察过场衔接与节奏"
            tail_1x = h["cutin"][-20:]  # last ~0.71s of cut-in
            for loop_i in range(2):
                for cf in tail_1x:
                    emit(render_cutin_frame(cf, h["title"], mode_1x, h["cutin_tag"]), 1)
                for fidx in range(6):
                    fr = render_compare_frame(
                        h["title"], mode_1x,
                        h["old"][fidx], h["new"][fidx], h["idle"],
                        fidx, fidx / 14.0, h["trigger_sec"], h["trigger_frames"], h["trigger_label"],
                    )
                    emit(fr, 2)  # 2/28s = 1/14s (14 fps)
                # Hold idle 0.5s
                idle_fr = render_compare_frame(
                    h["title"], mode_1x,
                    h["old"][5], h["new"][5], h["idle"],
                    5, 6 / 14.0, h["trigger_sec"], h["trigger_frames"], h["trigger_label"],
                    is_idle_hold=True,
                )
                emit(idle_fr, 14)

            # --- 0.5x Speed (7 fps): cut-in last 0.4s -> slow-mo 6 action frames -> idle hold ---
            mode_half = "0.5x 慢放对比 (7 fps) · 逐帧审查动作衔接、重心压低与收招"
            tail_half = h["cutin"][-12:]
            for cf in tail_half:
                emit(render_cutin_frame(cf, h["title"], mode_half, h["cutin_tag"]), 2)
            for fidx in range(6):
                fr = render_compare_frame(
                    h["title"], mode_half,
                    h["old"][fidx], h["new"][fidx], h["idle"],
                    fidx, fidx / 14.0, h["trigger_sec"], h["trigger_frames"], h["trigger_label"],
                )
                emit(fr, 4)  # 4/28s = 1/7s (7 fps, exact 0.5x)
            idle_fr = render_compare_frame(
                h["title"], mode_half,
                h["old"][5], h["new"][5], h["idle"],
                5, 6 / 14.0, h["trigger_sec"], h["trigger_frames"], h["trigger_label"],
                is_idle_hold=True,
            )
            emit(idle_fr, 20)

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
