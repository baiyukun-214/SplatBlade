"""Faceted companions to Valhara. Metres, +Z forward. Portraits use the same posed meshes."""
from math import cos, sin, tau
from pathlib import Path
from PIL import Image, ImageDraw
from faceted_glb import Joint, add, sub, lerp, dot, write_glb

ROOT = Path(__file__).resolve().parents[1]/'splatblade_godot/assets'
VOID, MAIL, SHADE, PLATE, SCALE, GOLD, CRYSTAL, LIGHT = range(8)


def create(bird):
    palette = ['080c22', '151731', '382452', '665095', 'c2d6ff', 'e5ae5c', '9476ff', 'c8eeff'] if bird else [
        '100b1a', '211930', '5a2230', '963931', 'ce8552', 'f3c576', 'ff6437', 'ffdd86']
    joints = []
    def piece(title, pivot, parent=None):
        return Joint(palette, joints, title, pivot, parent)

    body = piece("Heart", (0,.9,0) if bird else (0,.56,0))
    if bird:
        body.tube([(0,.38,-.15),(0,.82,0),(0,1.09,0),(0,1.21,0)],
                  [.028,(.27,.23),(.28,.26),.18], [SHADE,MAIL,PLATE], 10)
        for j in range(3):
            body.plate((0,1.07-j*.09,.234),(0,.62-j*.092,.123),.235-j*.021,.089,
                       [SCALE,PLATE,SHADE][j],trim=GOLD)
        body.stone((0,.94,.315),(.071,.142,.051),LIGHT,5)
        for k in range(-2,3):
            body.plate((k*.052,.77,-.09),(k*.17,.145+.06*abs(k),-.47),.083,.044,PLATE if k%2 else CRYSTAL,trim=SCALE)
        head=piece("Mask",(0,1.12,.06),body)
        head.stone((0,1.305,.116),(.28,.263,.232),[SHADE,MAIL,PLATE,SCALE])
        head.plate((0,1.365,.34),(0,1.075,.431),.077,.074,GOLD)
        head.plate((0,1.74,.056),(0,1.288,.36),.087,.053,CRYSTAL)
    else:
        body.tube([(0,.46,-.49),(0,.54,-.35),(0,.54,-.14),(0,.65,.24),(0,.71,.41)],
                  [(.12,.17),(.264,.24),(.19,.207),(.312,.322),(.16,.196)], [PLATE,SHADE,MAIL,PLATE],10)
        for j in range(5):
            body.plate((0,.87-j*.052,.35-j*.127),(0,1.09-j*.073,.039-j*.136),.17,.09,PLATE if j%2 else SHADE,face=(0,1,0),trim=GOLD)
        tail=piece("Tail",(0,.59,-.396),body)
        tail.tube([(0,.59,-.396),(0,.47,-.694),(.07,.46,-.903),(.21,.622,-1.01),(.27,.873,-1.14)],
                  [.105,.102,.084,.053,.004],[SHADE,PLATE,GOLD,CRYSTAL])
        head=piece("Mask",(0,.803,.291),body)
        head.stone((0,.923,.452),(.263,.261,.294),[VOID,MAIL,SHADE,PLATE])
        head.tube([(0,.919,.51),(0,.845,.731),(0,.85,.846)],[.186,(.141,.113),(.097,.062)],[SHADE,VOID])
        head.plate((0,1.199,.342),(0,.937,.818),.1,.075,PLATE,trim=GOLD)
        jaw=piece("Jaw",(0,.758,.496),head)
        jaw.tube([(0,.758,.496),(0,.715,.746),(0,.744,.823)],[.134,(.139,.062),(.079,.032)],[MAIL,PLATE])
    for label, sign in [('L',1),('R',-1)]:
        def p(x,y,z):
            return (x*sign,y,z)
        if bird:
            head.stone(p(.121,1.307,.31),(.118,.116,.065),VOID)
            head.stone(p(.127,1.313,.367),(.068,.047,.035),LIGHT,7)
            head.plate(p(.034,1.321,.391),p(.256,1.416,.364),.038,.033,GOLD)
            head.plate(p(.035,1.297,.37),p(.248,1.215,.308),.043,.024,SCALE)
            head.plate(p(.071,1.431,.32),p(.373,1.756,-.065),.061,.045,PLATE,trim=SCALE)
            head.stone(p(.126,1.316,.394),(.017,.048,.012),VOID,6)
            head.plate(p(.014,1.346,.394),p(.43,1.675,-.012),.084,.053,SCALE,trim=GOLD)
            head.plate(p(.086,1.313,.311),p(.305,1.002,.107),.089,.048,PLATE,trim=GOLD)
            wing=piece("Wing"+label,p(.216,1.016,.01),body)
            wing.tube([p(.216,1.016,.01),p(.498,1.29,.002),p(.88,1.36,-.18)],
                      [.117,.085,.023],[PLATE,GOLD])
            for j in range(6):
                a=p(.339+.082*j,1.145+.033*j,-.023*j)
                b=p(.409+.145*j,.55+.143*j,-.42)
                wing.plate(a,b,.101,.047,CRYSTAL if j%2==1 else PLATE,trim=SCALE)
                wing.plate(add(a,(0,.06,.036)),add(lerp(a,b,.57),(0,0,.077)),.079,.053,SCALE if j%2 else SHADE)
                wing.plate(add(a,(0,.026,.069)),add(lerp(a,b,.88),(0,0,.099)),.021,.019,GOLD if j%2==0 else LIGHT)
            wing.plate(p(.26,1.04,.06),p(.68,1.525,-.067),.103,.059,SCALE,trim=GOLD)
        else:
            head.stone(p(.181,.95,.66),(.06,.035,.059),LIGHT,6)
            head.plate(p(.07,.96,.758),p(.261,1.046,.609),.034,.042,VOID,face=p(.55,.1,.98))
            head.plate(p(.142,.887,.74),p(.35,.818,.49),.043,.048,SCALE,face=p(.53,.1,.98))
            head.plate(p(.14,.91,.722),p(.264,.967,.59),.024,.047,GOLD,face=p(.71,.11,.69))
            head.plate(p(.14,.89,.737),p(.245,1.033,.468),.053,.025,LIGHT,face=p(.73,.11,.64))
            head.plate(p(.102,1.016,.691),p(.43,1.246,.183),.097,.074,GOLD,face=p(.66,.51,.57))
            head.tube([p(.162,1.079,.435),p(.25,1.283,.213),p(.354,1.443,.061)],[.106,.071,.003],[GOLD,CRYSTAL],6)
            head.tube([p(.114,.828,.75),p(.118,.657,.751)],[.048,.001],GOLD,6)
            for j in range(3):
                head.plate(p(.215,1.016-.081*j,.548),p(.401,1.019-.147*j,.118),.083,.05,PLATE if j else CRYSTAL,face=p(.91,0,.38),trim=GOLD)
            for j in range(4):
                body.plate(p(.21,.854-j*.052,.291-j*.161),p(.34,.594-j*.053,-.096-j*.147),
                           .136,.062,PLATE if j%2==0 else SHADE,face=p(.95,.28,.0),trim=GOLD)
            for name,z in [('Fore',.274),('Hind',-.315)]:
                fore=z>0
                leg=piece(name+label,p(.22,.59,z),body)
                knee=p(.257,.298,z+(-.081 if fore else .083))
                leg.tube([p(.219,.633,z),knee,p(.265,.11,z+.01)],[.129,.086,.072],[SHADE,MAIL],7)
                leg.stone(p(.256,.51,z),(.153,.212,.154),[PLATE,SHADE,PLATE,GOLD],7)
                leg.plate(p(.265,.446,z+.12),p(.269,.142,z+.13),.104,.047,PLATE,trim=GOLD)
                leg.stone(p(.26,.082,z+.081),(.115,.082,.147),MAIL,7)
                for k in range(-1,2):
                    leg.tube([p(.26+.062*k,.107,z+.17),p(.26+.076*k,.036,z+.288)],[.041,.003],GOLD,5)
    return joints


def portrait(joints, bird, path):
    # Painter's order, supersampled in the same view as a turn medallion.
    theta=.21 if bird else .41
    scale=751 if bird else 619
    center=(0,1.27,.16) if bird else (0,.98,.435)
    faces=[]
    for piece in joints:
        if piece.name not in ['Mask','Jaw']: continue
        for i in range(0,len(piece.indices),3):
            tri=piece.indices[i:i+3]
            projected=[]
            for j in tri:
                x,y,z=sub(add(piece.pivot,piece.positions[j]),center)
                a=x*cos(theta)-z*sin(theta)
                b=z*cos(theta)+x*sin(theta)
                projected.append((384+a*scale,384-(y-b*.159)*scale,b+y*.159))
            shade=.56+.67*abs(dot(piece.normals[tri[0]],(-.35,.69,.63)))
            rgb=tuple(min(255,int(255*c**(1/2.2)*shade)) for c in piece.colors[tri[0]])
            faces.append((sum(v[2] for v in projected),[v[:2] for v in projected],rgb))
    img=Image.new('RGBA',(768,768))
    draw=ImageDraw.Draw(img)
    for _,triangle,color in sorted(faces):
        draw.polygon(triangle,fill=color)
    img.resize((256,256),Image.Resampling.LANCZOS).save(path)


if __name__=='__main__':
    for bird, name in enumerate(['rift_hound','rift_owl']):
        pieces=create(bird)
        write_glb(ROOT/'props'/(name+'.glb'),pieces,'SplatBlade '+name)
        portrait(pieces,bird,ROOT/'portraits'/('portrait_'+name+'.png'))
