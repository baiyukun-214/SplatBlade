#!/usr/bin/env python3
"""Build extra pixel poses from the current party art. Requires Pillow.

Coordinates are in the original transparent cells. Each bone is drawn separately,
with hard sprite edges. The boot contact strip is shared by all frames.
"""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1] / "splatblade_godot/assets/sprites"


def read(hero, suffix=""):
    image = Image.open(ROOT / f"hero_{hero}{suffix}.png").convert("RGBA")
    return image.crop((0, 0, image.height, image.height))


def export(hero, animation, frames):
    n = frames[0].height
    strip = Image.new("RGBA", (n * len(frames), n))
    for index, frame in enumerate(frames):
        strip.paste(frame, (n * index, 0))
        assert frame.getbbox()[3] == frames[0].getbbox()[3], (hero, index)
    strip.save(ROOT / f"hero_{hero}_{animation}.png", optimize=True)


def take(layer, outline):
    mask = Image.new("L", layer.size)
    ImageDraw.Draw(mask).polygon(outline, 255)
    part = Image.new("RGBA", layer.size)
    part.paste(layer, mask=mask)
    layer.paste((0, 0, 0, 0), mask=mask)
    return part


def pose(cell, bone, pivot, angle, dx=0, dy=0):
    cell.alpha_composite(bone.rotate(angle, Image.Resampling.NEAREST, center=pivot,
                                     translate=(dx, dy)))


# neck y, hip y, boot anchor, shoulder pivot, tip path around the held prop
BODY = {
    "ash": (131, 198, 214, (106, 155), [(87, 155), (110, 150), (125, 162),
        (140, 160), (151, 105), (230, 100), (234, 190), (147, 190),
        (124, 196), (100, 178)]),
    "lyra": (147, 194, 220, (136, 165), [(129, 169), (144, 167), (151, 160),
        (145, 100), (142, 60), (232, 60), (226, 252), (140, 252),
        (140, 222), (144, 185), (128, 180)]),
    "mia": (146, 197, 225, (143, 162), [(138, 155), (148, 148), (151, 124),
        (206, 124), (206, 200), (157, 200), (155, 171), (138, 170)]),
}
EYES = {
    "ash": [(109, 115, 6), (127, 114, 3)],
    "lyra": [(109, 130, 5), (127, 130, 4)],
    "mia": [(120, 126, 4), (137, 126, 3)],
}


def reaction(hero):
    body = read(hero, "_combat_idle")
    neck, hip, knee, shoulder, contour = BODY[hero]
    prop = take(body, contour)
    head = take(body, [(0, 0), (255, 0), (255, neck), (94, neck), (0, neck - 6)])
    feet = take(body, [(0, knee), (255, knee), (255, 255), (0, 255)])
    if hero != "ash":
        # The cape continues below the belt. Keep its tips with the moving hem.
        hem = take(feet, [(139 if hero == "lyra" else 151, knee), (255, knee),
                          (255, 255), (139 if hero == "lyra" else 151, 255)])
        if hero == 'mia':
            body.alpha_composite(hem)
    closed = head.copy()
    pen = ImageDraw.Draw(closed)
    for x, y, width in EYES[hero]:
        pen.rectangle((x-width, y-4, x+width, y+5), "#edc899")
        side = 1 if x < 125 else -1
        pen.line([(x-width, y-2*side), (x+width, y+2*side)], "#382937", 3)
        pen.line([(x-width, y+3), (x+width, y+3)], "#ca875e", 1)
    # Stagger, brace, follow-through and recovery. The arms lead the face
    # on impact. Pendulum lantern motion trails the recovery.
    swing = {"ash": (17, 32, 19, -6, 0), "lyra": (-4, -10, -5, 5, 0),
             "mia": (14, 21, 7, -5, 0)}[hero]
    result = []
    for i, (torso, nod, sink) in enumerate([(6, 13, 1), (12, 18, 4),
                                            (9, -2, 6), (-2, -7, 3), (0, 0, 0)]):
        cell = feet.copy()
        # Behind the moving layers, paint the previously occluded part of
        # the tunic and the inside of the collar.
        pen = ImageDraw.Draw(cell)
        shift = round(-torso * 1.16)
        shade = {"ash":"#242437", "lyra":"#382c47", "mia":"#422e28"}[hero]
        pen.polygon([(95+shift,neck-4+sink), (132+shift,neck-4+sink),
                     (153+shift,171+sink), (128,hip), (99,hip),
                     (88+shift,171+sink)], shade)
        pose(cell, body, (111, hip), torso, 0, sink)
        pose(cell, closed if i in (0, 1, 2) else head,
             (114, neck), nod, shift, sink+2)
        # Keep the staff ferrule clear of the ground.
        pose(cell, prop, shoulder, swing[i], round(shift*.62), -3 if hero == "lyra" else sink+1)
        if i == 4:
            cell = read(hero, "_combat_idle")
        result.append(cell)
    return result


def rest(hero):
    body = read(hero)
    n = body.height
    if hero == "luna":
        foot, chest, brow = 57, 40, 30
        accent = take(body, [(50, 22), (65, 22), (65, 40), (51, 38)])
        joint = (55, 38)
    else:
        foot, chest, brow = 96, 65, 51
        accent = take(body, [(86, 50), (114, 50), (114, 100), (88, 100), (81, 94), (78, 78)])
        joint = (88, 68)
    boots = take(body, [(0, foot), (n, foot), (n, n), (0, n)])
    head = take(body, [(0, 0), (n, 0), (n, brow), (0, brow)])
    result = []
    for i, (rise, tilt, accent_tilt) in enumerate([(0, 0, 0), (0, 0, 1),
            (-1, 0, 2), (-1, -1, 3), (-1, -1, 2), (0, 0, 0), (0, 1, -1),
            (1, 2, -2), (1, 1, -2), (0, 0, -1)]):
        cell = boots.copy()
        # Carry the hem over the leg join without moving the soles.
        if rise < 0:
            cell.paste(body.crop((0, foot-3, n, foot)), (0, foot-3))
        pose(cell, body, (n//2, chest), 0, 0, rise)
        pose(cell, head, (n//2, brow), tilt, 0, rise)
        pose(cell, accent, joint, (3 if hero == "luna" else 1)*accent_tilt, 0, rise)
        if hero == "luna" and i in (3, 4, 5, 6):
            bird = ImageDraw.Draw(cell)
            x, y = 56, 30 + rise
            bird.line([(x-2,y), (x+1,y)], "#8394ab", 2)
            bird.point((x+1,y), "#162743")
        if i == 7:
            pen = ImageDraw.Draw(cell)
            for x in ([42, 47] if hero == "luna" else [58, 69]):
                y, r = (25, 1) if hero == "luna" else (32, 2)
                pen.rectangle((x-r,y-1,x+r,y+1), "#d59870")
                pen.line((x-r,y,x+r,y), "#3d2533", 1)
        result.append(cell)
    return result


def guard():
    body = read("baldo")
    shield = take(body, [(86, 50), (114, 50), (114, 100), (88, 100), (81, 94), (78, 78)])
    boots = take(body, [(0, 96), (127, 96), (127, 127), (0, 127)])
    head = take(body, [(35, 0), (85, 0), (79, 41), (72, 45), (71, 55),
                       (56, 56), (49, 49), (45, 41), (36, 39)])
    frames = []
    for roll, drop, arm, lift in [(3, 1, 12, 11), (7, 3, 19, 19), (4, 4, 11, 12), (1, 2, 5, 6), (0, 0, 0, 0)]:
        cell = boots.copy()
        pen = ImageDraw.Draw(cell)
        pen.ellipse((39, 38, 76, 61), "#392627")
        pose(cell, body, (57, 91), roll, 0, drop)
        pose(cell, head, (59, 51), -roll, -round(roll*.68), drop)
        pen.line([(76, 59), (85, 68-lift)], "#211d22", 12)
        pen.line([(76, 57), (85, 66-lift)], "#735044", 7)
        pose(cell, shield, (91, 70), arm, 0, -lift)
        if lift > 10:
            pen.line([(97, 55-lift), (104, 68-lift)], "#fff1b7", 2)
            pen.line([(99, 59-lift), (106, 55-lift)], "#fff1b7", 1)
        frames.append(cell if roll else read("baldo"))
    return frames


if __name__ == "__main__":
    export("baldo", "recoil", guard())
    for name in BODY:
        export(name, "recoil", reaction(name))
    for name in ("baldo", "luna"):
        export(name, "combat_idle", rest(name))
