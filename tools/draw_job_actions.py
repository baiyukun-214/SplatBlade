#!/usr/bin/env python3
"""Draw the six battle cells of each path. Pillow is only needed at authoring time.

The same silhouettes serve parent and advanced skills. Use the party
field sprites for the face, boots, cloth and armour, and draw the
articulated sleeves, hands, capes, bows, ward plates and spellwork in pixel ink.
The larger transparent margins are horizontal only. The soles stay at the
original height in the battle billboard throughout all six poses.
"""
from functools import lru_cache
from math import cos, sin, radians
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1] / "splatblade_godot/assets/sprites"
SIZE = 208, 128
OFFSET = (SIZE[0]-128)//2
INK = '#171423'
GOLD = '#e8b566'
PEARL = '#fff3c6'
WHITE = '#fcffff'
FROST = '#8cdded'
NEAR = Image.Resampling.NEAREST

# Head, tunic, boot line and the two boot outlines. Masks exclude the original
# hand props. The owl stays on Luna's shoulder when she raises her drawing arm.
CUTS = {
    'ash': ([(39,29),(82,29),(82,59),(69,68),(47,63),(38,56)],
            [(45,60),(68,61),(74,83),(70,99),(43,100),(40,75)],
            99, [(40,56),(58,69)]),
    'lyra': ([(31,36),(68,36),(71,68),(65,79),(48,78),(33,71)],
             [(43,74),(65,74),(70,99),(71,114),(38,114),(46,90),(39,83)],
             113, [(46,57),(58,64)]),
    'mia': ([(40,38),(78,38),(78,68),(68,76),(47,72),(40,65)],
            [(48,70),(72,70),(76,84),(83,103),(79,109),(40,108),(49,90),(42,80)],
            104, [(45,61),(62,75)]),
    'baldo': ([(37,3),(85,3),(82,41),(74,54),(54,50),(38,34)],
              [(36,36),(74,39),(89,55),(81,76),(88,101),(74,105),(33,102),(47,68),(28,56)],
              102, [(34,49),(63,89)]),
    'luna': ([(44,9),(77,9),(84,34),(94,35),(101,64),(73,59),(50,57),(37,48),(39,37),(43,34)],
             [(48,51),(79,49),(91,65),(84,77),(98,98),(38,99),(49,78),(40,65)],
             96, [(48,64),(66,86)])
}
PATHS = dict(ash=('gale','ember'),lyra=('chain','brand'),mia=('rescue','ward'),
             baldo=('breach','rally'),luna=('snipe','bind'))
# (weight shift, compression, head inclination). Cell 3 is the release.
STANCES = {
    'gale': [(0,0,0),(-4,3,4),(-6,6,7),(10,4,-11),(7,6,-7),(1,1,-2)],
    'ember': [(0,0,0),(2,4,-1),(-2,7,6),(5,1,-3),(3,3,-4),(0,1,-2)],
    'chain': [(0,0,0),(-3,3,6),(-5,1,9),(6,4,-8),(5,3,-7),(1,1,-3)],
    'brand': [(0,1,0),(-2,4,-4),(-3,-2,10),(1,-3,12),(2,-1,6),(0,0,1)],
    'rescue': [(0,0,0),(3,3,-6),(1,4,-2),(7,2,-10),(5,3,-7),(2,0,-2)],
    'ward': [(0,0,0),(-2,4,-9),(-3,0,7),(0,-2,11),(0,-1,6),(0,1,2)],
    'breach': [(0,0,0),(-3,0,4),(-6,0,9),(11,10,-11),(9,8,-8),(2,2,-3)],
    'rally': [(0,1,0),(-4,4,4),(-5,6,6),(6,7,-6),(5,5,-6),(2,2,-1)],
    'snipe': [(0,0,0),(-3,2,4),(-5,3,3),(1,2,-3),(2,3,-4),(0,1,-1)],
    'bind': [(0,0,0),(2,5,-6),(-1,8,-8),(7,8,-12),(4,7,-7),(1,2,-3)]
}

def add(p, x, y):
    return p[0]+x,p[1]+y

def pt(p):
    return round(p[0])+OFFSET,round(p[1])

def local(center, angle):
    c,s=cos(radians(angle)),sin(radians(angle))
    return lambda x,y: add(center, x*c-y*s, x*s+y*c)

@lru_cache(None)
def parts(hero):
    raw=Image.open(ROOT/f'hero_{hero}.png').convert('RGBA').resize((128,128), NEAR)
    def mask(outline):
        alpha=Image.new('L',raw.size)
        ImageDraw.Draw(alpha).polygon(outline,255)
        cell=Image.new('RGBA',raw.size)
        cell.paste(raw,mask=alpha)
        return cell
    head,body,knee,boots=CUTS[hero]
    return (mask(head),mask(body),[mask([(l,knee),(r,knee),(r,127),(l,127)]) for l,r in boots])

class Pose:
    def __init__(self, hero, path, frame):
        self.im=Image.new('RGBA',SIZE)
        self.pen=ImageDraw.Draw(self.im)
        self.hero,self.path,self.frame=hero,path,frame
        self.dx,self.dy,self.tilt=STANCES[path][frame]
        self.cast=frame in (2,3)
        self.release=frame==3
        self.warm=path in ('ember','rescue','breach','rally','snipe')
        self.light=PEARL if self.warm else '#c3fffc'

    def line(self, points, tint, width=1):
        self.pen.line([pt(p) for p in points],tint,width,joint='curve')

    def poly(self, points, tint, edge=None):
        self.pen.polygon([pt(p) for p in points],tint,edge)

    def disk(self, p, radius, tint, edge=None):
        x,y=pt(p)
        self.pen.ellipse((x-radius,y-radius,x+radius,y+radius),tint,edge)

    def glint(self, p, r, tint):
        self.poly([add(p,x*r,y*r) for x,y in [(0,-1),(.2,-.2),(.79,0),(.2,.2),(0,1),(-.2,.2),(-.79,0),(-.2,-.2)]],tint)
        self.disk(p,1,WHITE)

    def body(self):
        h=self.hero
        dx,dy=self.dx,self.dy
        head,chest,feet=parts(h)
        shift=[0,1,3,6,4,1][self.frame] if h not in ('lyra','mia') else 0
        for foot,x in zip(feet,(-shift,shift)):
            self.im.alpha_composite(foot,(OFFSET+x,0))
        # A distinct triangular mantle follows the torso one beat late.
        if h!='baldo':
            shoulder=(51+dx, (57 if h=='luna' else 69)+dy)
            length=[20,24,28,45,49,30][self.frame]
            fall=[40,35,31,15,13,30][self.frame] if h!='luna' else [45,41,38,25,24,39][self.frame]
            outer,inner,border={
                'ash':('#252744','#484069',GOLD) if self.path=='gale' else ('#451d30','#873e38','#f9b653'),
                'lyra':('#282245','#4f4387','#bd91ec'),
                'mia':('#492539','#804451',GOLD),'luna':('#122237','#21516a','#9ae7e9')}[h]
            at=lambda x,y:add(shoulder,x,y)
            tail=at(-length,fall)
            self.poly([at(0,-3),at(18,12),at(6,32),add(tail,10,1),add(tail,6,-5),tail,add(tail,2,-12),at(-8,12)],outer,INK)
            self.poly([at(1,1),add(tail,3,-7),add(tail,10,-5),at(-5,18)],inner)
            self.line([at(-1,0),add(tail,4,-11),add(tail,1,-2)],border,2)
        self.im.alpha_composite(chest,(OFFSET+round(dx*.5),dy))
        # Replace the crossed hands from the resting poses with their belts.
        if h in ('ash','baldo','luna'):
            at=lambda x,y:(x+round(dx*.5),y+dy)
            if h=='baldo':
                self.poly([at(44,75),at(77,75),at(81,98),at(38,101)],'#633728',INK)
                self.poly([at(49,79),at(73,79),at(75,94),at(45,98)],'#96583c')
                self.line([at(50,82),at(47,97)],'#cc824e',2)
                self.line([at(69,83),at(68,96)],'#74402b',3)
            elif h=='ash':
                self.poly([at(52,76),at(72,74),at(73,94),at(53,96)],'#29263d',INK)
                self.line([at(54,77),at(70,92)],'#945a38',4)
            else:
                self.poly([at(83,72),at(91,75),at(99,97),at(82,95)],'#153446')
                self.line([at(83,79),at(91,96)],'#387188',3)
            left,right,level={'ash':(47,73,90),'baldo':(41,78,76),'luna':(48,84,77)}[h]
            self.line([at(left,level),at(right,level)],INK,7)
            self.line([at(left,level),at(right,level)],'#7b4533',4)
            self.disk(at((left+right)//2,level),4,GOLD,INK)
            self.disk(at((left+right)//2,level),2,INK)
        neck={'ash':65,'lyra':75,'mia':73,'baldo':46,'luna':53}[h]
        self.im.alpha_composite(head.rotate(self.tilt,NEAR,center=(58,neck)),(OFFSET+dx,dy))
        if h!='baldo':
            self.line([(44+dx,neck+1+dy),(53+dx,neck+5+dy),(66+dx,neck+4+dy)],INK,4)
            self.line([(44+dx,neck+1+dy),(53+dx,neck+5+dy),(66+dx,neck+4+dy)],GOLD,1)
            self.disk((60+dx,neck+5+dy),3,'#934643' if self.warm else '#3394ba',GOLD)

    def arm(self, root, elbow, hand, heavy=False):
        # Separate shadow, facing plane, piping and wrist. Bent sleeve and
        # gauntlet overlap so that no background appears inside the elbow.
        a,b,c={'ash':('#252537','#43465a','#afb8cf'),'lyra':('#292041','#595083','#c5afec'),
               'mia':('#836345','#dec6a1','#ffefca'),'baldo':('#43302c','#896056','#cab3a1'),
               'luna':('#192035','#244864','#76b6bb')}[self.hero]
        w=13 if heavy else 9 if self.hero=='ash' else 7
        for p,q in [(root,elbow),(elbow,hand)]:
            self.line([p,q],INK,w+3)
            self.disk(p,w//2+1,INK)
        for p,q in [(root,elbow),(elbow,hand)]:
            self.line([p,q],a,w+1)
            self.disk(p,w//2,a)
            self.line([add(p,0,-1),add(q,0,-1)],b,w-2)
            self.line([add(p,0,-w//3),add(q,0,-w//3)],c,2)
        self.disk(elbow,w//2,b,a)
        self.line([add(elbow,-w//3,-2),add(elbow,2,-w//3)],GOLD,2)
        if heavy or self.hero=='ash':
            for n in (.55,.73):
                sx=elbow[0]+(hand[0]-elbow[0])*n
                sy=elbow[1]+(hand[1]-elbow[1])*n
                u,v=hand[1]-elbow[1],elbow[0]-hand[0]
                length=max(1,(u*u+v*v)**.5)
                u,v=u*w/(2*length),v*w/(2*length)
                self.line([(sx-u,sy-v),(sx+u,sy+v)],INK,4)
                self.line([(sx-u,sy-v),(sx+u,sy+v)],GOLD,2)
        self.hand(hand,heavy)

    def hand(self,p,heavy=False):
        r=6 if heavy else 4
        bare=self.hero in ('mia','lyra')
        self.disk(p,r+1,INK)
        self.disk(p,r,'#d59672' if bare else '#774634')
        self.line([add(p,-r+1,-2),add(p,1,-r+1),add(p,r-1,-1)],PEARL if bare else '#db9860',2)
        self.line([add(p,-2,2),add(p,2,2)],'#904e42' if bare else '#381e24',2)

    def ash(self):
        gale=self.path=='gale'
        x,y,angle=([(72,85,-40),(46,79,-114),(35,72,-138),(96,77,-6),(97,87,17),(76,84,-26)] if gale else
                   [(73,86,-41),(78,87,-66),(78,92,-77),(87,70,-67),(89,80,-51),(77,87,-45)])[self.frame]
        sword=local((x,y),angle)
        if gale and self.frame in (1,2):
            self.blade(sword,gale)
        self.body()
        self.arm((48+self.dx,73+self.dy),(43+self.dx+(17 if x>76 else 0),85+self.dy),(x,y))
        if not (gale and self.frame in (1,2)):
            self.blade(sword,gale)
        self.hand((x,y))
        if not gale:
            self.hand(sword(-7,2))
        if self.cast:
            self.glint(sword(47,0),6,self.light)

    def blade(self,p,gale):
        edge='#51bded' if gale else '#ff8146'
        pts=lambda values:[p(x,y) for x,y in values]
        self.line(pts([(-13,0),(17,0)]),INK,7)
        self.line(pts([(-12,0),(11,0)]),'#986743',4)
        self.disk(p(-12,0),3,GOLD,INK)
        self.poly(pts([(7,-6),(47,-4),(61,0),(45,4),(7,5)]),'#526b89',INK)
        self.poly(pts([(9,-4),(45,-3),(59,0),(9,0)]),self.light if self.cast else '#e1e6dc')
        self.line(pts([(10,4),(46,3),(59,0)]),edge if self.cast else '#9fb0c1',2)
        self.poly(pts([(12,-13),(11,-4),(15,0),(11,4),(12,13),(6,9),(6,-9)]),GOLD,INK)
        self.disk(p(10,0),3,edge,INK)
        self.disk(p(10,0),1,WHITE)

    def lyra(self):
        self.body()
        sky=self.path=='brand'
        x,y,angle=([(81,86,-80),(83,81,-69),(90,64,-87),(91,62,-94),(89,71,-86),(83,84,-77)] if sky else
                   [(79,86,-76),(83,77,-66),(86,76,-50),(95,82,-17),(91,86,-27),(82,86,-63)])[self.frame]
        staff=local((x,y),angle)
        self.arm((48+self.dx,81+self.dy),(45+self.dx,89+self.dy),(42+self.dx,97+self.dy))
        self.arm((66+self.dx,80+self.dy),(77+self.dx,87+self.dy),(x,y))
        self.line([staff(-32,0),staff(42,0)],INK,6)
        self.line([staff(-32,0),staff(42,0)],'#926436',4)
        self.line([staff(-30,-1),staff(41,-1)],GOLD,1)
        for i in (-29,16,33):self.disk(staff(i,0),4,'#956335',INK)
        accent='#c7a0ff' if sky else '#5cebe5'
        for i in (-1,1):
            self.line([staff(30,0),staff(39,i*9),staff(51,i*11),staff(47,i*6)],INK,5)
            self.line([staff(30,0),staff(39,i*9),staff(51,i*11),staff(47,i*6)],GOLD,3)
            self.disk(staff(44,11*i),2,PEARL)
        core=staff(43,0)
        self.disk(core,7,'#29294c',INK)
        self.poly([staff(35,0),staff(43,-5),staff(53,0),staff(43,5)],accent)
        self.hand((x,y))
        self.glint(core,10 if self.cast else 4,WHITE)
        if self.cast:
            if sky:
                for i in range(5):
                    self.disk(local(core,i*72+self.frame*20)(15,0),2,accent)
            else:
                for i in (-1,1):
                    self.line([staff(46,i*5),staff(56,i*12),staff(57,i*7),staff(67,i*11)],accent,2)

    def mia(self):
        self.body()
        ward=self.path=='ward'
        x,y=([(87,74),(84,72),(86,61),(88,48),(89,59),(87,70)] if ward else
             [(87,74),(82,80),(90,78),(104,72),(100,77),(91,76)])[self.frame]
        palm=([(44,98),(55,92),(44,80),(32,69),(34,80),(46,96)] if ward else
              [(44,98),(58,94),(65,93),(82,90),(78,94),(54,96)])[self.frame]
        self.arm((48+self.dx,82+self.dy),(46+self.dx,88+self.dy),palm)
        self.arm((73+self.dx,79+self.dy),(81+self.dx,78+self.dy),(x,y))
        at=lambda a,b:(x+a,y+b)
        light='#89f2e0' if ward else '#ffbf44'
        self.line([at(-5,13),at(-6,4),at(0,0),at(6,4),at(5,13)],INK,4)
        self.line([at(-5,13),at(-6,4),at(0,0),at(6,4),at(5,13)],GOLD,2)
        self.hand((x,y))
        self.poly([at(-10,14),at(0,8),at(10,14),at(8,29),at(0,34),at(-8,29)],'#563334',INK)
        self.poly([at(-8,15),at(8,15),at(6,28),at(-6,28)],light)
        self.poly([at(-4,15),at(3,15),at(4,28),at(-5,28)],PEARL)
        for i in (13,30): self.line([at(-8,i),at(8,i)],GOLD,2)
        self.glint(at(0,22),10 if self.cast else 4,WHITE)
        if self.cast:
            for j in range(3):
                loc=add(palm,j*6-7,-8-j*6) if ward else at(12+j*6,22-j*6)
                self.glint(loc,3+j,light)

    def baldo(self):
        self.body()
        guard=self.path=='rally'
        if guard:
            x,y,w=[(92,77,16),(87,72,19),(83,69,23),(103,74,26),(99,75,24),(92,76,18)][self.frame]
            self.arm((73+self.dx,61+self.dy),(81+self.dx,76+self.dy),(x,y),True)
            at=lambda a,b:(x+round(w*a),y+b)
            shape=[(-1,-18),(0,-31),(1,-19),(.92,12),(.57,23),(0,33),(-.63,22),(-.96,8)]
            for size,tint in [(1.,'#9a5a37'),(.91,GOLD),(.83,'#323245'),(.69,'#505c72')]:
                self.poly([at(a*size,b*size) for a,b in shape],tint,INK)
            self.poly([at(0,-22),at(.65,-12),at(.55,11),at(0,23)],'#33293b')
            for j in (-1,1):
                self.line([at(.78*j,-11),at(.34*j,-4),at(.54*j,6),at(.08*j,14)],GOLD,3)
                for b in (-12,11): self.disk(at(.8*j,b),2,PEARL,INK)
            self.disk((x,y),10,'#85382e',GOLD)
            self.glint((x,y),12,PEARL if self.cast else GOLD)
            self.arm((39+self.dx,58+self.dy),(39+self.dx,76+self.dy),(x-w,83),True)
        else:
            x,y,angle=[(35,82,22),(24,64,-118),(29,49,-147),(91,85,16),(83,85,6),(48,78,15)][self.frame]
            p=local((x,y),angle)
            self.arm((40+self.dx,55+self.dy),(27+self.dx,68+self.dy),(x,y),True)
            self.line([p(-16,0),p(42,0)],INK,10)
            self.line([p(-16,0),p(42,0)],'#8d4839',6)
            self.line([p(-16,-2),p(42,-2)],GOLD,2)
            self.hand((x,y),True)
            for a,b,tint in [(14,18,'#69312b'),(12,16,'#be5b38'),(10,12,'#693738'),(6,10,'#b04c25')]:
                self.poly([p(42+i*a,j*b) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]],tint,INK)
            for i in [-1,1]:
                self.line([p(31,i*15),p(52,i*15)],PEARL if self.cast else GOLD,3)
            self.glint(p(42,0),8,PEARL if self.cast else GOLD)

    def luna(self):
        self.body()
        snow=self.path=='bind'
        x,y,a,draw=([(85,73,14,8),(94,75,21,24),(99,80,23,39),(112,82,19,5),(109,81,15,7),(88,76,9,9)] if snow else
                    [(86,74,2,10),(95,68,-3,27),(103,62,-4,51),(106,63,-2,7),(105,67,-4,8),(88,73,0,10)])[self.frame]
        p=local((x,y),a)
        light='#97e7ff' if snow else '#ffd27b'
        span=35 if snow else 41
        self.arm((74+self.dx,65+self.dy),p(-14,2),(x,y))
        wrist=p(-draw,0)
        self.arm((52+self.dx,67+self.dy),add(wrist,-20 if self.cast else -16,4),wrist)
        for i in [-1,1]:
            tip=p(-14,i*span)
            self.line([tip,wrist],FROST if self.cast else '#89aebf',1)
            curve=[p(0,0),p(7,15*i),p(0,32*i),tip,p(-13,i*(span+5))]
            self.line(curve,INK,7)
            self.line(curve,'#326092',4)
            self.line(curve,light,2)
            self.poly([p(5,i*12),p(13,i*24),p(4,i*19),p(0,i*12)],light,INK)
            self.disk(p(0,32*i),2,WHITE)
        self.hand((x,y))
        if self.frame<3:
            self.line([wrist,p(25,0)],INK,5)
            self.line([wrist,p(25,0)],light,3)
            self.line([wrist,p(27,0)],WHITE)
            self.poly([p(19,-5),p(31,0),p(19,5),p(21,0)],light,INK)
            if self.cast:self.glint(p(24,0),7,WHITE)
        elif self.release:
            for i in [-1,1]:
                self.glint(p(13,i*10),6,light)


def sheet(hero,path):
    strip=Image.new('RGBA',(SIZE[0]*6,SIZE[1]))
    for i in range(6):
        pose=Pose(hero,path,i)
        getattr(pose,hero)()
        strip.paste(pose.im,(SIZE[0]*i,0))
    return strip


if __name__=='__main__':
    for owner,paths in PATHS.items():
        for job in paths:
            sheet(owner,job).save(ROOT/f'hero_{owner}_job_{job}.png',optimize=True)
