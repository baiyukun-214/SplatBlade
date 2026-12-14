#!/usr/bin/env python3
"""Draw a repeatable, tileable stone mask. RGB = bedding, shattered quartz, wear."""
from pathlib import Path
import math
import random
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[1] / "splatblade_godot/assets/textures/rift_breccia.png"
SIZE = 768
rng = random.Random(231773)


def clouds(nx, ny):
    # Surround the sampled region with the opposite edge before interpolation.
    pixels = [rng.randrange(256) for _ in range(nx * ny)]
    tile = Image.new("L", (nx + 4, ny + 4))
    tile.putdata([pixels[(x-2) % nx + ((y-2) % ny)*nx]
                  for y in range(ny + 4) for x in range(nx + 4)])
    return tile.resize((SIZE, SIZE), Image.Resampling.BICUBIC, box=(2, 2, nx+2, ny+2))


def split(pen, x, y, heading, count, width, strength):
    path = [(x, y)]
    for i in range(count):
        angle = heading + rng.uniform(-.62,.62)
        radius = rng.uniform(2,11)
        x += radius * math.cos(angle)
        y += radius * math.sin(angle)
        path.append((x, y))
        if width > 1 and rng.random() < .12:
            split(pen, x, y, heading + rng.choice([-.89, .89]), 9, 1, 180)
    for a in (-SIZE, 0, SIZE):
        for b in (-SIZE, 0, SIZE):
            pen.line([(round(x+a), round(y+b)) for x, y in path], strength, width)


def generate():
    seams = Image.new("L", (SIZE, SIZE))
    pen = ImageDraw.Draw(seams)
    for i in range(30):
        split(pen, rng.randrange(SIZE), rng.randrange(SIZE),
              rng.choice([-.42, -1.31, .86]), rng.randint(10,43), rng.choice([1,2,3]), 255)
    for _ in range(1600):
        x,y = rng.randrange(SIZE),rng.randrange(SIZE)
        pen.ellipse((x,y,x+rng.choice([0,1,1,2]),y+1),rng.randrange(78,196))
    seam = Image.blend(seams, seams.filter(ImageFilter.GaussianBlur(2.2)), .35)
    grain = Image.blend(clouds(17, 9), clouds(48, 80), .42)
    grain = Image.blend(grain, clouds(440, 510), .29)
    wear = Image.blend(clouds(6, 8), clouds(28, 36), .37)
    wear = Image.blend(wear, clouds(148, 120), .20)
    Image.merge("RGB", (grain, seam, wear)).save(OUT)


if __name__ == "__main__":
    generate()
