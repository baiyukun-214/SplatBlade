#!/usr/bin/env python3
"""
生成《碎星远征 SPLATBLADE》高定精雕古铜金透明 PNG 主标题徽标。
输出：splatblade_godot/assets/textures/title_logo_splatblade.png (1800x440 RGBA)
"""
from __future__ import annotations

import math
import os
import random
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT_PATH = os.path.join(ROOT, "splatblade_godot", "assets", "fonts", "classical_serif.ttf")
OUT_PATH = os.path.join(ROOT, "splatblade_godot", "assets", "textures", "title_logo_splatblade.png")

W, H = 1320, 420


def make_brushed_gold_texture(w: int, h: int, y_top: int, y_bot: int) -> Image.Image:
    """生成古铜金垂直拉丝金属渐变纹理（带细微水平金属拉丝质感）。"""
    tex = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = tex.load()
    # 颜色锚点: 象牙金 -> 晨星亮金 -> 暖金 -> 暗青铜
    stops = [
        (0.00, (255, 246, 218)),
        (0.28, (238, 199, 120)),
        (0.56, (206, 156, 78)),
        (0.82, (158, 108, 46)),
        (1.00, (115, 77, 34)),
    ]

    def sample_stop(t: float) -> tuple[int, int, int]:
        t = max(0.0, min(1.0, t))
        for i in range(len(stops) - 1):
            t0, c0 = stops[i]
            t1, c1 = stops[i + 1]
            if t <= t1:
                u = (t - t0) / max(1e-5, (t1 - t0))
                return (
                    int(c0[0] + (c1[0] - c0[0]) * u),
                    int(c0[1] + (c1[1] - c0[1]) * u),
                    int(c0[2] + (c1[2] - c0[2]) * u),
                )
        return stops[-1][1]

    rng = random.Random(42)
    span = max(1, y_bot - y_top)
    row_colors = []
    for y in range(h):
        t = (y - y_top) / span
        base = sample_stop(t)
        # 细微水平金属拉丝噪点
        streak = rng.uniform(-7.0, 7.0)
        # 微妙的高光带
        sheen = 10.0 * math.exp(-((t - 0.34) ** 2) / 0.012)
        r = max(0, min(255, int(base[0] + streak + sheen)))
        g = max(0, min(255, int(base[1] + streak * 0.9 + sheen * 0.85)))
        b = max(0, min(255, int(base[2] + streak * 0.6 + sheen * 0.55)))
        row_colors.append((r, g, b, 255))

    for y in range(h):
        c = row_colors[y]
        for x in range(w):
            # 微弱横向微波动增强拉丝感
            px[x, y] = c
    return tex


def draw_spaced_text_mask(
    size: tuple[int, int],
    chars: list[str],
    font: ImageFont.FreeTypeFont,
    center_x: int,
    baseline_y: int,
    spacing: int,
) -> tuple[Image.Image, list[tuple[int, int, int, int]]]:
    """按自定义字距绘制居中文本遮罩，返回遮罩图和每个字元的 bbox。"""
    mask = Image.new("L", size, 0)
    draw = ImageDraw.Draw(mask)
    widths = []
    boxes = []
    for ch in chars:
        bbox = draw.textbbox((0, 0), ch, font=font, anchor="ls")
        cw = bbox[2] - bbox[0]
        # 空格给固定宽度
        if ch == " ":
            cw = max(cw, int(font.size * 0.45))
        widths.append(cw)
    total_w = sum(widths) + spacing * max(0, len(chars) - 1)
    cur_x = center_x - total_w / 2.0
    for ch, cw in zip(chars, widths):
        if ch != " ":
            bbox = draw.textbbox((0, 0), ch, font=font, anchor="ls")
            draw_x = cur_x - bbox[0]
            draw.text((draw_x, baseline_y), ch, font=font, fill=255, anchor="ls")
            boxes.append((int(cur_x), int(baseline_y + bbox[1]), int(cur_x + cw), int(baseline_y + bbox[3])))
        else:
            boxes.append((int(cur_x), baseline_y, int(cur_x + cw), baseline_y))
        cur_x += cw + spacing
    return mask, boxes


def draw_four_point_star(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    rx: float,
    ry: float,
    fill: tuple[int, int, int, int],
) -> None:
    pts = []
    steps = 8
    for i in range(steps):
        ang = i * (math.pi / 4.0)
        if i % 2 == 0:
            r_scale = 1.0
        else:
            r_scale = 0.22
        pts.append((cx + math.cos(ang) * rx * r_scale, cy + math.sin(ang) * ry * r_scale))
    draw.polygon(pts, fill=fill)


def build_logo() -> None:
    canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    # 1. 加载字体
    font_main = ImageFont.truetype(FONT_PATH, 152)
    font_sub1 = ImageFont.truetype(FONT_PATH, 34)
    font_sub2 = ImageFont.truetype(FONT_PATH, 18)

    # 2. 主标题 “碎 星 远 征”
    main_chars = ["碎", "星", "远", "征"]
    main_baseline_y = 204
    main_mask, main_boxes = draw_spaced_text_mask(
        (W, H), main_chars, font_main, W // 2, main_baseline_y, spacing=64
    )

    # 计算字形纵跨用于金属渐变
    mask_bbox = main_mask.getbbox() or (0, 60, W, 220)
    y_top, y_bot = mask_bbox[1], mask_bbox[3]

    # 2a. 柔和深靛墨色多层高斯扩散投影（绝不用粗黑硬描边）
    shadow_layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    shadow_alpha_1 = ImageChops.offset(main_mask, 0, 7).filter(ImageFilter.GaussianBlur(11))
    shadow_alpha_2 = ImageChops.offset(main_mask, 0, 3).filter(ImageFilter.GaussianBlur(4))
    s1 = Image.new("RGBA", (W, H), (7, 10, 24, 210))
    s1.putalpha(ImageChops.multiply(shadow_alpha_1, Image.new("L", (W, H), 215)))
    s2 = Image.new("RGBA", (W, H), (5, 7, 18, 225))
    s2.putalpha(ImageChops.multiply(shadow_alpha_2, Image.new("L", (W, H), 205)))
    canvas = Image.alpha_composite(canvas, s1)
    canvas = Image.alpha_composite(canvas, s2)

    # 2b. 极细 1.5px 暗青铜外沿（仅用于提锐边缘轮廓，避免发虚）
    rim_mask = main_mask.filter(ImageFilter.MaxFilter(3))
    rim_only = ImageChops.subtract(rim_mask, main_mask)
    rim_layer = Image.new("RGBA", (W, H), (52, 34, 15, 220))
    rim_layer.putalpha(rim_only)
    canvas = Image.alpha_composite(canvas, rim_layer)

    # 2c. 古铜金拉丝金属主体填充
    gold_tex = make_brushed_gold_texture(W, H, y_top, y_bot)
    gold_fill = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gold_fill.paste(gold_tex, (0, 0), main_mask)
    canvas = Image.alpha_composite(canvas, gold_fill)

    # 2d. 顶部 2px 象牙金内高光浮雕
    shifted_down = ImageChops.offset(main_mask, 0, 2)
    inner_bevel = ImageChops.subtract(main_mask, shifted_down)
    bevel_layer = Image.new("RGBA", (W, H), (255, 250, 232, 175))
    bevel_layer.putalpha(inner_bevel)
    canvas = Image.alpha_composite(canvas, bevel_layer)

    # 2e. “碎”“星”交界处的星剑光痕与四芒星芒
    if len(main_boxes) >= 2:
        b0 = main_boxes[0]
        b1 = main_boxes[1]
        slash_cx = (b0[2] + b1[0]) * 0.5
        slash_cy = (y_top + y_bot) * 0.50 - 6
        slash_layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        sd = ImageDraw.Draw(slash_layer)
        # 纤细斜切星剑光痕
        x0, y0 = slash_cx - 42, slash_cy + 56
        x1, y1 = slash_cx + 46, slash_cy - 64
        sd.polygon(
            [
                (x0, y0),
                (slash_cx - 2, slash_cy - 3),
                (x1, y1),
                (slash_cx + 3, slash_cy + 2),
            ],
            fill=(255, 248, 224, 210),
        )
        # 轻微光晕副本
        slash_glow = slash_layer.filter(ImageFilter.GaussianBlur(4))
        canvas = Image.alpha_composite(canvas, slash_glow)
        canvas = Image.alpha_composite(canvas, slash_layer)

        star_layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        std = ImageDraw.Draw(star_layer)
        draw_four_point_star(std, slash_cx + 2, slash_cy - 12, 19, 25, (255, 251, 232, 235))
        star_glow = star_layer.filter(ImageFilter.GaussianBlur(5))
        canvas = Image.alpha_composite(canvas, star_glow)
        canvas = Image.alpha_composite(canvas, star_layer)

    # 3. 中间分割装饰线（左右渐隐晨星金丝 + 双层菱形四芒星徽 + 两侧金钻点）
    div_y = 266
    div_w = 960
    div_x0 = (W - div_w) // 2
    div_layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    dd = ImageDraw.Draw(div_layer)
    # 分段渐隐金丝
    for x in range(div_x0, div_x0 + div_w):
        dist = abs(x - W // 2) / (div_w * 0.5)
        if abs(x - W // 2) < 28:
            continue
        fade = max(0.0, 1.0 - dist ** 1.65)
        alpha = int(215 * fade)
        dd.line([(x, div_y), (x, div_y + 1)], fill=(235, 196, 118, alpha))

    # 两侧细小金钻点
    for offset in (-26, 26):
        dx = W // 2 + offset
        dd.polygon([(dx, div_y - 3), (dx + 3, div_y), (dx, div_y + 3), (dx - 3, div_y)], fill=(255, 236, 182, 230))
    for offset in (-170, 170):
        dx = W // 2 + offset
        dd.polygon([(dx, div_y - 2), (dx + 2, div_y), (dx, div_y + 2), (dx - 2, div_y)], fill=(235, 198, 125, 165))

    # 中心双层菱形四芒星徽
    cx, cy = W // 2, div_y
    dd.polygon([(cx, cy - 13), (cx + 13, cy), (cx, cy + 13), (cx - 13, cy)], outline=(238, 200, 124, 230))
    draw_four_point_star(dd, cx, cy, 11, 11, (255, 245, 212, 245))
    div_glow = div_layer.filter(ImageFilter.GaussianBlur(2.5))
    canvas = Image.alpha_composite(canvas, div_glow)
    canvas = Image.alpha_composite(canvas, div_layer)

    # 4. 副标题第一行：S P L A T B L A D E
    sub1_chars = list("SPLATBLADE")
    sub1_mask, _ = draw_spaced_text_mask((W, H), sub1_chars, font_sub1, W // 2, 326, spacing=20)
    sub1_shadow_a = ImageChops.offset(sub1_mask, 0, 3).filter(ImageFilter.GaussianBlur(5))
    sub1_shadow = Image.new("RGBA", (W, H), (5, 7, 20, 235))
    sub1_shadow.putalpha(sub1_shadow_a)
    sub1_rim = ImageChops.subtract(sub1_mask.filter(ImageFilter.MaxFilter(3)), sub1_mask)
    sub1_rim_layer = Image.new("RGBA", (W, H), (44, 30, 16, 170))
    sub1_rim_layer.putalpha(sub1_rim)
    sub1_fill = Image.new("RGBA", (W, H), (250, 231, 182, 255))
    sub1_fill.putalpha(sub1_mask)
    canvas = Image.alpha_composite(canvas, sub1_shadow)
    canvas = Image.alpha_composite(canvas, sub1_rim_layer)
    canvas = Image.alpha_composite(canvas, sub1_fill)

    # 5. 副标题第二行：C H R O N I C L E S   O F   A E T H E L A N
    sub2_chars = list("CHRONICLES   OF   AETHELAN")
    sub2_mask, _ = draw_spaced_text_mask((W, H), sub2_chars, font_sub2, W // 2, 366, spacing=7)
    sub2_shadow_a = ImageChops.offset(sub2_mask, 0, 2).filter(ImageFilter.GaussianBlur(4))
    sub2_shadow = Image.new("RGBA", (W, H), (5, 7, 20, 220))
    sub2_shadow.putalpha(sub2_shadow_a)
    sub2_fill = Image.new("RGBA", (W, H), (222, 194, 138, 240))
    sub2_fill.putalpha(sub2_mask)
    canvas = Image.alpha_composite(canvas, sub2_shadow)
    canvas = Image.alpha_composite(canvas, sub2_fill)

    canvas.save(OUT_PATH, "PNG", optimize=True)
    print(f"Saved {OUT_PATH} ({canvas.size})")


if __name__ == "__main__":
    build_logo()
