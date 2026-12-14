"""Original print for the Red Iron folio and its brass lamp token. Uses Pillow."""
from pathlib import Path
from random import Random
from math import pi, sin, cos
from PIL import Image, ImageDraw, ImageFilter, ImageChops

ROOT = Path(__file__).resolve().parents[1] / "splatblade_godot/assets"
r = Random(910)
ink, slate, mist, gold, yellow = "#0b202a", "#214250", "#789386", "#ec9f54", "#ffeabd"
w, h = 640, 860
im = Image.new("RGB", (w, h), ink)
d = ImageDraw.Draw(im)


def lamp(draw, cx, cy, s, cord=0):
    def poly(coords, col):
        draw.polygon([(cx+x*s, cy+y*s) for x,y in coords], col)
    def line(coords, col, width):
        draw.line([(cx+x*s, cy+y*s) for x,y in coords], col, max(1, round(width*s)))
    if cord:
        draw.line((cx, cord, cx, cy-51*s), ink, max(1, round(4*s)))
    draw.ellipse((cx-14*s, cy-56*s, cx+14*s, cy-26*s), outline=ink, width=max(1, round(6*s)))
    draw.ellipse((cx-13*s, cy-56*s, cx+13*s, cy-28*s), outline=gold, width=max(1, round(2*s)))
    poly([(-30,-22),(30,-22),(24,33),(-24,33)],ink)
    poly([(-24,-19),(24,-19),(18,28),(-18,28)],"#d45426")
    poly([(-20,-15),(16,-15),(12,25),(-10,25)],"#ffac39")
    poly([(0,-18),(5,-1),(17,5),(5,9),(0,25),(-5,9),(-17,5),(-5,-1)],yellow)
    for side in [-1,1]:
        line([(side*27,-19),(side*21,30)],gold,2)
        line([(side*21,-19),(side*17,29)],ink,3)
    poly([(-38,-17),(-30,-26),(-10,-38),(10,-38),(30,-26),(38,-17)],ink)
    poly([(-33,-21),(-10,-35),(6,-35),(-12,-21)],gold)
    for y, size in [(-18,36),(32,28),(39,30),(-37,12)]:
        line([(-size,y),(size,y)],ink,7)
        line([(-size+2,y-2),(size-2,y-2)],gold,2)
    poly([(-9,42),(9,42),(0,54)],gold)


def star(x,y,k):
    d.polygon([(x+cos(i*pi/4)*k*(.23 if i%2 else 1),
                y+sin(i*pi/4)*k*(.23 if i%2 else 1)) for i in range(8)],yellow)


for y in range(h):
    t = min(y/458, 1)
    d.line((0,y,w,y),tuple(round(a+t*(b-a)) for a,b in zip((13,38,56),(241,166,89))))
for i in range(100):
    star(r.randrange(w),r.randrange(310),r.choice([1,2,2,3,5,8]))
for rad in [105,123,129,153]:
    d.ellipse((246-rad,252-rad,246+rad,252+rad),fill=yellow if rad==105 else None,outline=gold,width=2)
for i in range(72):
    a = pi*i/36
    d.line([(246+cos(a)*t,252+sin(a)*t) for t in (133,150 if i%6==0 else 139)],gold,2)
for i in range(65):
    x,y = r.randrange(w),r.randrange(115,380)
    d.line((x,y,x+r.randrange(6,110),y), "#ecc498", 1)
for layer,col in enumerate([mist,"#577978","#375568",slate]):
    x = -60
    while x < w:
        height = r.randrange(130,245)
        x += r.randrange(65,145)
        y = 480+layer*48-height
        d.polygon([(x-190,550+layer*45),(x-54,y+52),(x-18,y+28),(x,y),(x+130,y+142),(x+210,650)],col)
        d.polygon([(x-54,y+52),(x-18,y+28),(x,y),(x-14,y+42),(x-97,y+138)],"#d7c697" if layer==0 else "#608183")
        for i in range(13):
            a = r.randrange(7,86)
            d.line((x-a,y+a,x-a-r.randrange(16,53),y+a+55),col,3)
for i in range(19):
    x = r.randrange(650)
    y = r.randrange(420,560)
    width = r.randrange(46,125)
    d.rectangle((x,y,x+width,650),slate)
    d.polygon([(x-10,y),(x+width//2,y-width*.54),(x+width+10,y)],ink)
    for j in range(4):
        d.rectangle((x+7+j*15,y+12,x+13+j*15,y+r.randrange(19,32)),gold if r.random()<.72 else ink)
    d.line((x+5,y+1,x+width,y+1),mist,2)
# The tower and cableway span the lower skyline.
for x, y, k in [(108,373,1.2),(350,406,.78)]:
    for a,b in [(0,80),(80,0),(0,0),(80,80)]:
        d.line((x+a*k,y,x+b*k,y+260),ink,round(k*10))
    for i in range(6):
        d.line((x-15,y+i*43,x+80*k+15,y+i*43),ink,7)
    d.rectangle((x-5,y-36,x+80*k+5,y),ink)
    d.polygon([(x-17,y-36),(x+40*k,y-81),(x+80*k+17,y-36)],ink)
    for i in range(4):
        d.rectangle((x+5+i*18*k,y-27,x+14+i*18*k,y-8),gold)
for y in [0,5,32]:
    d.line((0,415+y,162,356+y,386,393+y,640,309+y),ink,2)
for i in range(12):
    x = r.randrange(640)
    y = r.randrange(516,612)
    for j in range(14):
        s = j*3
        d.polygon([(x,y+s-17),(x-s,y+s+22),(x+s,y+s+22)],ink)
d.rectangle((0,605,640,860),ink)
for i in range(280):
    x = r.randrange(460)
    y = r.randrange(610,800)
    d.line((x,y,x+r.randrange(3,55),y),r.choice([slate,slate,"#405558"]),1)
# A covered lookout in the foreground.
d.polygon([(0,0),(640,0),(640,156),(550,111),(40,31),(0,134)],ink)
d.polygon([(640,0),(640,860),(555,860),(571,229),(455,65)],ink)
for x in [573,586,603,632]:
    d.line((x,77,x-14,798),slate,4)
for x in [0,67,425,570]:
    d.line((x,656,x,868),ink,27)
d.line((0,663,640,663),gold,5)
d.line((0,678,640,678),ink,25)
d.line((0,695,640,695),slate,3)
glow = Image.new("L", im.size)
ImageDraw.Draw(glow).ellipse((366,160,581,397),255)
im = Image.composite(Image.new("RGB",im.size,"#ffb442"),im,glow.filter(ImageFilter.GaussianBlur(55)))
d = ImageDraw.Draw(im)
lamp(d,475,264,2.13,66)
lamp(d,84,131,.69,30)
for i in range(65):
    star(r.randint(318,580),r.randint(178,690),r.choice([1,2,3,6]))
for x in range(22,640,62):
    d.ellipse((x,794,x+10,804),gold)
for j in [12,20]:
    d.rectangle((j,j,639-j,859-j),None,gold,1)
noise = Image.frombytes("L",im.size,bytes(round(r.gauss(125,13)) for _ in range(w*h)))
im = ImageChops.add(im,noise.convert("RGB"),offset=-125)
im.save(ROOT/"ui/lamplight.png")
icon = Image.new("RGBA",(288,288))
lamp(ImageDraw.Draw(icon),144,146,2.4)
icon.resize((144,144), Image.Resampling.LANCZOS).save(ROOT/"icons/tenth_light.png")
