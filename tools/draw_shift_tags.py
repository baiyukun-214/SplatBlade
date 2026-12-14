"""Draw the two faces of a Red Iron shift token in relief."""
from math import pi, cos, sin
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1] / "splatblade_godot/assets/icons"


def mint(hot):
    image = Image.new("RGBA", (512, 512))
    draw = ImageDraw.Draw(image)
    pale, bright, deep = ("#ffe6ad", "#ff9e37", "#70261e") if hot else ("#dbffff", "#58e5ec", "#0f4854")

    def polar(angle, r):
        return 256 + r*cos(angle), 283 + r*sin(angle)

    def rim(r, color, y=283):
        draw.ellipse((256-r, y-r, 256+r, y+r), fill=color)

    for r, color in [(62, "#482837"), (54, "#ffde83"), (42, "#ad5622"), (29, "#00000000")]:
        rim(r, color, 76)
    for i in range(16):
        a = pi*i/8
        draw.polygon([polar(a-.16,171), polar(a-.088,211), polar(a+.088,211), polar(a+.16,171)], "#81401b")
        draw.line([polar(a-.144,180), polar(a-.072,206), polar(a+.074,206)], "#f9c46b", 10)
    for radius, tone in [(194, "#422332"), (187, "#fbd680"), (181, "#985426"), (169, "#482434"),
                         (160, "#cf8732"), (153, "#ffe192"), (144, "#0d202a"), (134, deep)]:
        rim(radius, tone)
    for i in range(32):
        a = pi*i/16
        draw.line([polar(a,164), polar(a,179)], "#ffd382" if i%2 else "#7d3421", 7)
    for sign in [-1, 1]:
        for i in range(3):
            y = 220+i*56
            start = 256+sign*(91-abs(i-1)*14), y+17*(1 if hot else -1)
            peak = 256, y-25*(1 if hot else -1)
            for offset, width, ink in [(9, 36, "#281422"), (4, 32, bright), (-3, 21, pale)]:
                draw.line([(x, v+offset) for x, v in [start, peak]], ink, width)
        x = 256 + sign*115
        draw.polygon([(x-12,283),(x,257),(x+12,283),(x,309)],pale)
    image.resize((192,192),Image.Resampling.LANCZOS).save(ROOT / ("shift_ember.png" if hot else "shift_haven.png"))


if __name__ == "__main__":
    for face in [False, True]:
        mint(face)
