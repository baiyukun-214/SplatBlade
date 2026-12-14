#!/usr/bin/env python3
"""Rebuild Luna's 80 px action cells from her painted idle palette. Requires Pillow."""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1] / "splatblade_godot/assets/sprites"
BASE = Image.open(ROOT / "hero_luna.png").convert("RGBA")
assert BASE.size == (80, 80)
INK, NAVY, PINE, BRASS = "#151421", "#1d2c40", "#235162", "#b69777"


def part(box):
    layer = Image.new("RGBA", BASE.size)
    layer.paste(BASE.crop(box), box[:2])
    return layer


def limb(pen, path, shade, light):
    pen.line(path, INK, 8, "curve")
    pen.line(path, shade, 6, "curve")
    pen.line([(x - 1, y) for x, y in path], light, 2, "curve")


def boot(cell, x, lift, near):
    pen = ImageDraw.Draw(cell)
    hip = 46 if near else 38
    y = 73 - lift
    knee = (round((hip + x) * .5) + lift, y - 9)
    limb(pen, [(hip, 55), knee, (x, y)], "#392328" if near else "#281a24", "#674339" if near else "#463039")
    pen.line([(knee[0]-3, knee[1]), (knee[0]+3, knee[1]-1)], BRASS, 2)
    pen.polygon([(x-4,y-2), (x+2,y-2), (x+6,y+1), (x+6,y+3), (x-4,y+3)], INK)
    pen.line((x-2,y+1,x+4,y+1), "#58312a" if near else "#382529", 2)
    pen.point((x+3,y), BRASS)


def stride(i):
    # Foot placement, swing knee lift, opposing hand and cloak follow-through.
    cycle = [(31,0), (36,0), (41,0), (46,0), (51,0), (47,3), (40,5), (32,3)]
    bob = (0,0,-1,-1)[i % 4]
    swing = (-3,-2,0,2,3,2,0,-2)[i]
    cell = Image.new("RGBA", BASE.size)
    pen = ImageDraw.Draw(cell)
    hem = 63 + bob
    pen.polygon([(34,35),(54,38),(60,hem),(47,hem-3),(35,hem),(23,hem+2),(28,47)], INK)
    pen.polygon([(34,36),(51,38),(56,hem-3),(36,hem-3),(25,hem),(30,47)], NAVY)
    pen.line([(27,hem-2),(31,48),(36,41)], PINE, 2)
    boot(cell, *cycle[(i+4) % 8], False)
    boot(cell, *cycle[i], True)
    cell.alpha_composite(part((24, 9, 60, 42)), (1, bob))
    cell.alpha_composite(part((30, 41, 51, 60)), (0, bob))
    limb(pen, [(35,41+bob),(28,45+bob),(22-swing,44+bob)], NAVY, "#633f36")
    cell.alpha_composite(part((15, 12, 24, 50)), (-swing, bob))
    cell.alpha_composite(part((15, 50, 26, 64)), (-swing, bob))
    cell.alpha_composite(part((23, 64, 30, 76)), (-swing, bob))
    limb(pen, [(54,41+bob),(54+swing,47+bob),(51+swing*2,52+bob)], "#482922", "#88533b")
    cell.alpha_composite(part((51,51,56,58)), (swing*2,bob))
    return cell


def loose(i):
    if i in (0,7):
        return BASE
    cell = BASE.copy()
    pen = ImageDraw.Draw(cell)
    # Clear the relaxed arm and bow, then redraw the mantle behind the shoulders.
    for box in [(0,0,24,79), (23,35,27,62), (23,40,29,47), (23,63,29,79)]:
        pen.rectangle(box, (0,0,0,0))
    pen.polygon([(28,45),(35,45),(31,57),(27,65),(26,63)], NAVY)
    pen.polygon([(50,42),(57,42),(56,56),(49,56)], PINE)
    hand_x, hand_y, notch = [(60,44,50),(64,39,50),(67,35,41),(67,35,38),(69,34,66),(65,37,62),(60,42,57)][i-1]
    limb(pen, [(48,40),(54,hand_y+2),(hand_x,hand_y)], NAVY, "#457481")
    # Recurved tips, braided string and the frost nock.
    curve = [(hand_x+dx,hand_y+dy) for dx,dy in [(-4,-28),(0,-23),(0,-19),(4,-11),(0,0),(4,11),(0,19),(0,23),(-4,28)]]
    pen.line(curve, INK, 4)
    pen.line(curve, "#639ebb", 2)
    pen.line(curve[1:4], "#d4faff", 1)
    pen.line([curve[0],(notch,hand_y),curve[-1]], "#a1c8d9",1)
    pen.rectangle((hand_x-2,hand_y-2,hand_x+2,hand_y+3), "#8d4e34")
    elbow = max(26, min(42,notch-12))
    wrist = notch if i<=4 else 34
    limb(pen, [(37,39),(elbow,hand_y+4),(wrist,hand_y)], "#45262b", "#98593c")
    if i <= 4:
        pen.line((notch,hand_y-1,76,hand_y-1), "#4c9bc5", 3)
        pen.line((notch,hand_y-2,76,hand_y-2), "#e6ffff")
        pen.polygon([(78,hand_y-1),(72,hand_y-5),(73,hand_y+2)], "#bcfaff")
    if i in (3,4,5):
        for x,y in [(72,27),(58,42),(76,40),(61,28)]:
            pen.line((x-2,y,x+2,y), "#83e4fa")
            pen.line((x,y-3,x,y+3), "#e7ffff")
    return cell


def flinch(i):
    cell = part((0,57,80,80))
    cell.alpha_composite(part((0,8,80,58)), ([-2,-4,-1][i], [1,3,1][i]))
    return cell


def sheet(name, poses):
    strip = Image.new("RGBA", (80*len(poses),80))
    for i,pose in enumerate(poses):
        strip.alpha_composite(pose, (i*80,0))
    strip.save(ROOT / ("hero_luna_" + name + ".png"))


if __name__ == "__main__":
    sheet("walk", [stride(i) for i in range(8)])
    sheet("attack", [loose(i) for i in range(8)])
    sheet("hurt", [flinch(i) for i in range(3)])
