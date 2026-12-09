#!/usr/bin/env python3
"""
为《碎星远征》标题页主视觉生成专属分层灰度深度图（Depth Map）。
输出：splatblade_godot/assets/textures/title_key_art_depth.png (1024x576, 8-bit L)
规则：0 = 极远星空，255 = 极近前景残碑/断崖。
"""
from __future__ import annotations

import os
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_PATH = os.path.join(ROOT, "splatblade_godot", "assets", "textures", "title_key_art_depth.png")

W, H = 1024, 576


def px(u: float, v: float) -> tuple[float, float]:
    return (u * W, v * H)


def draw_soft_ellipse(
    img: Image.Image,
    u: float,
    v: float,
    ru: float,
    rv: float,
    val: int,
    blur_r: float,
) -> None:
    layer = Image.new("L", (W, H), 0)
    mask = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(mask)
    x0, y0 = px(u - ru, v - rv)
    x1, y1 = px(u + ru, v + rv)
    d.ellipse([x0, y0, x1, y1], fill=255)
    if blur_r > 0:
        mask = mask.filter(ImageFilter.GaussianBlur(blur_r))
    # 用 Image.composite 按最大值/羽化叠加（避免低值覆盖高值前景）
    fill_img = Image.new("L", (W, H), val)
    blended = Image.composite(fill_img, img, mask)
    # 仅保留更近的深度 (max)
    px_old = img.load()
    px_new = blended.load()
    for y in range(H):
        for x in range(W):
            if px_new[x, y] > px_old[x, y]:
                px_old[x, y] = px_new[x, y]


def draw_soft_poly(
    img: Image.Image,
    pts_uv: list[tuple[float, float]],
    val: int,
    blur_r: float,
) -> None:
    mask = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(mask)
    d.polygon([px(u, v) for (u, v) in pts_uv], fill=255)
    if blur_r > 0:
        mask = mask.filter(ImageFilter.GaussianBlur(blur_r))
    fill_img = Image.new("L", (W, H), val)
    blended = Image.composite(fill_img, img, mask)
    px_old = img.load()
    px_new = blended.load()
    for y in range(H):
        for x in range(W):
            if px_new[x, y] > px_old[x, y]:
                px_old[x, y] = px_new[x, y]


def build_depth_map() -> None:
    # 1. 基底天穹 -> 地平线 -> 河谷 -> 断崖底边垂直深度梯度
    depth = Image.new("L", (W, H), 20)
    d_px = depth.load()
    anchors = [
        (0.00, 20),
        (0.32, 48),
        (0.48, 86),
        (0.62, 132),
        (0.72, 165),
        (0.86, 214),
        (1.00, 242),
    ]

    def sample_grad(v: float) -> int:
        for i in range(len(anchors) - 1):
            v0, z0 = anchors[i]
            v1, z1 = anchors[i + 1]
            if v <= v1:
                t = (v - v0) / max(1e-5, v1 - v0)
                return int(z0 + (z1 - z0) * t)
        return anchors[-1][1]

    for y in range(H):
        zv = sample_grad(y / float(H - 1))
        for x in range(W):
            d_px[x, y] = zv

    # 2. 远景堕落星神魔 (左上): 日蚀(52) -> 六翼(64) -> 躯干兜帽(74)
    draw_soft_ellipse(depth, 0.212, 0.115, 0.10, 0.10, 52, 14)
    draw_soft_ellipse(depth, 0.130, 0.230, 0.13, 0.17, 64, 14)
    draw_soft_ellipse(depth, 0.315, 0.230, 0.11, 0.16, 64, 14)
    draw_soft_ellipse(depth, 0.228, 0.265, 0.06, 0.15, 74, 10)

    # 3. 远景破碎圣骸 (右上)
    draw_soft_ellipse(depth, 0.735, 0.205, 0.11, 0.14, 84, 12)

    # 4. 悬飞苍穹星龙 (右上): 明显浮在圣骸与雪峰之前 (116)
    draw_soft_ellipse(depth, 0.885, 0.210, 0.085, 0.11, 116, 10)

    # 5. 中景核心地标
    # 晨星王都白石圣城及山基 (128~144)
    draw_soft_poly(
        depth,
        [(0.63, 0.56), (0.66, 0.34), (0.74, 0.22), (0.83, 0.34), (0.91, 0.55)],
        134,
        14,
    )
    # 右侧极光雪峰与冰湖边缘 (126~148)
    draw_soft_poly(
        depth,
        [(0.86, 0.56), (0.94, 0.34), (1.00, 0.36), (1.00, 0.68), (0.82, 0.68)],
        140,
        14,
    )
    # 左侧红铁熔炉要塞、高架桥与熔岩断崖 (142~174)
    draw_soft_poly(
        depth,
        [(0.00, 0.36), (0.14, 0.39), (0.28, 0.54), (0.26, 0.75), (0.00, 0.78)],
        162,
        14,
    )
    # 中央边境石拱桥 (148)
    draw_soft_ellipse(depth, 0.495, 0.605, 0.11, 0.045, 148, 10)

    # 6. 前景观星断崖地面多边形 (206~234)
    draw_soft_poly(
        depth,
        [
            (0.00, 0.82),
            (0.24, 0.76),
            (0.50, 0.71),
            (0.76, 0.74),
            (1.00, 0.78),
            (1.00, 1.00),
            (0.00, 1.00),
        ],
        214,
        14,
    )

    # 7. 前景 7 人英雄旅团 + 篝火 + 武器/战旗平滑包络
    # 巴尔多
    draw_soft_ellipse(depth, 0.265, 0.775, 0.048, 0.105, 222, 8)
    # 艾什
    draw_soft_ellipse(depth, 0.370, 0.795, 0.048, 0.105, 226, 8)
    # 莱拉 + 举起蓝杖
    draw_soft_ellipse(depth, 0.455, 0.725, 0.042, 0.095, 212, 8)
    draw_soft_ellipse(depth, 0.480, 0.615, 0.024, 0.055, 210, 7)
    # 篝火
    draw_soft_ellipse(depth, 0.500, 0.775, 0.050, 0.075, 222, 8)
    # 米娅 + 白杖
    draw_soft_ellipse(depth, 0.585, 0.770, 0.042, 0.098, 220, 8)
    draw_soft_ellipse(depth, 0.555, 0.700, 0.022, 0.055, 218, 7)
    # 雷恩 + 战旗
    draw_soft_ellipse(depth, 0.655, 0.720, 0.044, 0.105, 215, 8)
    draw_soft_ellipse(depth, 0.728, 0.630, 0.042, 0.068, 212, 8)
    # 露娜 + 雪鸮
    draw_soft_ellipse(depth, 0.758, 0.778, 0.042, 0.102, 224, 8)
    # 科文
    draw_soft_ellipse(depth, 0.848, 0.762, 0.046, 0.102, 226, 8)

    # 8. 极近前景左右古石残碑与补给木箱 (246~248)
    draw_soft_poly(
        depth,
        [(0.00, 0.66), (0.14, 0.66), (0.24, 0.86), (0.24, 1.00), (0.00, 1.00)],
        246,
        10,
    )
    draw_soft_poly(
        depth,
        [(0.87, 0.58), (1.00, 0.56), (1.00, 1.00), (0.85, 1.00)],
        248,
        10,
    )

    # 9. 全局适度高斯平滑，消除所有阶跃边，保证 POM 视差丝滑不撕裂
    depth = depth.filter(ImageFilter.GaussianBlur(9))
    depth.save(OUT_PATH, "PNG", optimize=True)
    print(f"Saved depth map: {OUT_PATH} ({depth.size})")


if __name__ == "__main__":
    build_depth_map()
