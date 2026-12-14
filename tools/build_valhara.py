"""Build the articulated Valhara glTF. Python 3 standard library only.

Units are metres, +Y up, +Z towards the altar steps. Geometry is authored
in the rest pose and rebased at the joints on export. UV.x is the material
channel and UV.y the free-membrane weight used in valhara.gdshader.
"""
from math import sin, cos, pi, tau
from pathlib import Path
from faceted_glb import Joint as Part, add, sub, scale, lerp, dot, norm, cross, write_glb

# Individually cast facets and hammered trim, with a smaller ambient value
# for the undersides. Values are linear, as required by glTF vertex colours.
INK, BLUE, SLATE, EDGE, BLACK, BRASS, GOLD, BONE, EYE, FIRE, SKY, VEIN, DARK = range(13)
colors = ['14132c','27335b','415688','6889a9','0b1022','915131',
          'cc914d','ecc896','ff6c17','acfcff','223976','45c7ed','162244','2d7ca6']


joints = []


def Joint(name, pivot=(0, 0, 0), parent=None):
    return Part(colors, joints, name, pivot, parent)


body = Joint('Heart')
body.tube([(0,-.58,-1.65),(0,-.42,-1.23),(0,-.23,-.75),(0,-.05,-.25),
           (0,.04,.22),(0,.12,.53),(0,.19,.76)],
          [.26,(.52,.42),(.6,.54),(.73,.66),(.76,.75),(.62,.66),(.4,.43)],
          [INK, DARK, BLUE, BLUE, BLUE, DARK], 14)
neck = Joint('Throat', (0,.3,.3), body)
neck.tube([(0,.12,.36),(0,.48,.54),(0,.97,.39),(0,1.27,.43),(0,1.55,.68),(0,1.67,.91)],
          [.51,.477,.39,.33,.315,.255], BLUE, 12)
for j in range(6):
    y = .31+j*.213
    z = [.96,.943,.84,.778,.782,.88][j]
    neck.plate((0,y+.208,z-.059),(0,y-.15,z+.032),.402-.025*j,.108,SLATE if j%2 else BLUE,trim=GOLD)
    # Inlaid spine and overlapping throat lamellae follow the live throat.
    neck.plate((0,y+.163,z+.08),(0,y-.106,z+.16),.088,.038,BRASS,trim=GOLD)
    for side in [-1,1]:
        for k in range(3):
            x = .136+.095*k-.007*j
            neck.plate((side*x,y+.227,z+.039-.05*k),
                       (side*(x+.082),y-.019,z+.064-.055*k),.074,.046,
                       BLUE if (j+k)%2 else SLATE,(side*.36,.18,.94),EDGE)
    neck.tube([(0,y,.069),(0,y+.07,-.22),(0,y+.23,-.48)],
              [.122,.094,.005], [SLATE,GOLD], 6)
    for s in [-1, 1]:
        for k in range(2):
            face = (s*(.77+.19*k),.05,.57-.64*k)
            x = s*(.358-.019*j+.046*k)
            neck.plate((x,y+.17,z-.148-.181*k),(x+s*.115,y-.13,z-.486-.225*k),.164,.083,
                       SLATE if k==0 else BLUE,face,EDGE if j%2==0 else None)

for s in [-1,1]:
    body.stone((s*.553,.122,.345),(.362,.444,.473),BLUE)
    for j in range(3):
        body.plate((s*(.78-.09*j),.55-.175*j,.52),
                   (s*.03,-.08-.164*j,.958-.074*j),.262,.166,SLATE if j==0 else BLUE,trim=GOLD)
    for j in range(5):
        body.plate((s*.31,-.18-.059*j,.216-.303*j),
                   (s*.682,-.56-.045*j,-.25-.31*j),.245,.173,SLATE,(s,.2,0),BRASS)
    body.plate((s*.51,.38,.55),(s*1.02,.933,.01),.29,.15,GOLD,(s*.42,.76,.37))
for j in range(5):
    body.plate((0,.014-j*.18,.93-j*.182),(0,-.31-j*.147,.962-j*.229),
               .442-.038*j,.113,BRASS,trim=GOLD)
# The same eight-point star as the floor seal.
for radius, tone, z in [(.414,GOLD,.986),(.318,INK,1.013),(.23,FIRE,1.041)]:
    for i in range(16):
        def star(k):
            a = tau*k/16
            r = radius * (.44 if k%2 else (.69 if k%4 else 1.))
            return (cos(a)*r,.038+sin(a)*r,z)
        body.tri((0,.038,z+.134),star(i),star(i+1),tone)

head = Joint('Crown',(0,1.57,.672),neck)
head.tube([(0,1.71,.47),(0,1.78,.78),(0,1.75,1.02),(0,1.653,1.28),
           (0,1.578,1.51),(0,1.59,1.69),(0,1.54,1.795)],
          [(.18,.19),(.427,.36),(.423,.309),(.29,.19),(.236,.125),(.202,.127),(.112,.048)],
          [BLUE,SLATE,BLUE,SLATE,BLUE,SLATE],12)
# Overlapping nasal scutes and a beaked tip avoid a single flat front plate.
head.plate((0,2.08,.778),(0,1.69,1.528),.158,.09,BRASS,(0,1,.24),GOLD)
head.plate((0,1.879,1.273),(0,1.707,1.693),.122,.092,SLATE,(0,1,.28),GOLD)
head.plate((0,1.798,1.506),(0,1.59,1.87),.089,.073,GOLD,(0,.86,.42))
head.tube([(0,1.641,1.695),(0,1.598,1.818),(0,1.5,1.896),(0,1.415,1.874)],
          [(.113,.064),(.101,.076),(.054,.045),.003],[BRASS,GOLD,BONE],7)
head.plate((0,2.143,.907),(0,1.951,1.281),.097,.116,GOLD,(0,.7,.7))
head.stone((0,2.065,1.197),(.061,.079,.062),FIRE,6)
head.plate((0,2.05,.82),(0,1.84,1.36),.129,.087,VEIN,(0,1,.44))
head.tube([(0,2.,.87),(0,2.25,.684),(0,2.478,.49)],[.153,.098,.003], [BRASS,BONE],7)
jaw = Joint('Jaw',(0,1.51,.914),head)
jaw.tube([(0,1.471,.91),(0,1.351,1.2),(0,1.343,1.557),(0,1.386,1.755)],
         [(.312,.13),(.271,.082),(.224,.073),(.15,.061)],BLUE,9)
jaw.tube([(0,1.423,1.046),(0,1.415,1.44),(0,1.43,1.68)],
         [(.232,.055),(.19,.04),(.13,.013)],DARK,8)
jaw.plate((0,1.325,1.7),(0,1.092,1.388),.108,.086,GOLD,(0,-1,0))
for s in [-1,1]:
    def h(x,y,z):
        return s*x,y,z
    # Orbital socket, slanted luminous slit, overhanging brow.
    head.tube([h(.403,1.86,.94),h(.365,1.795,1.16),h(.287,1.76,1.33)],
              [.054,.114,.015],BLACK,8)
    head.tube([h(.418,1.831,1.036),h(.392,1.79,1.176),h(.301,1.774,1.31)],
              [.016,.067,.004],EYE,8)
    head.tube([h(.427,1.826,1.1),h(.412,1.809,1.167),h(.345,1.78,1.249)],
              [.005,.029,.001],FIRE,6)
    head.plate(h(.493,2.033,.707),h(.246,1.795,1.396),.132,.115,GOLD,(s*.62,.77,.13))
    # Put the canthus and segmented iris proud of the orbital plate.
    head.tube([h(.493,1.858,.979),h(.462,1.799,1.189),h(.312,1.726,1.405)],
              [.026,.105,.014],INK,9)
    head.tube([h(.519,1.852,1.027),h(.49,1.796,1.23),h(.31,1.736,1.403)],
              [.011,.084,.009],EYE,9)
    head.stone(h(.535,1.801,1.215),(.038,.052,.025),BLACK,6)
    head.stone(h(.553,1.819,1.242),(.014,.018,.015),FIRE,6)
    head.tube([h(.529,1.912,.901),h(.461,1.874,1.19),h(.313,1.788,1.377)],
              [.021,.039,.007],GOLD,7)
    for j in range(3):
        head.plate(h(.265,1.67-.071*j,1.328),h(.703+j*.044,1.59-.177*j,.714),
                   .107,.102,BLUE if j%2==0 else SLATE,(s*.74,.31,.57),GOLD)
    # Paired nares and a ridged lip above the two curved canines.
    head.stone(h(.159,1.651,1.708),(.06,.049,.07),INK,7)
    head.tube([h(.19,1.665,1.627),h(.185,1.703,1.707),h(.126,1.65,1.793)],
              [.006,.027,.009],GOLD,6)
    head.tube([h(.299,1.596,1.206),h(.253,1.516,1.49),h(.204,1.493,1.691),h(.076,1.51,1.827)],
              [.038,.043,.028,.007],[SLATE,EDGE,GOLD],7)
    head.tube([h(.211,1.515,1.608),h(.209,1.432,1.643),h(.194,1.311,1.621),h(.158,1.263,1.586)],
              [.052,.041,.022,.003],[GOLD,BONE,BONE],7)
    head.plate(h(.31,1.786,1.37),h(.663,2.018,.806),.066,.055,BRASS,(s*.68,.5,.3),GOLD)
    for j in range(3):
        head.plate(h(.24-j*.021,1.664,1.42+j*.073),h(.38-j*.032,1.604,1.193+j*.084),
                   .055,.034,SLATE if j==0 else BLUE,(s*.79,.39,.43),EDGE)
    # Sweep the horns back in three ranks, with stepped ferrules at the roots.
    for j in range(3):
        a = h(.239+j*.068,1.978-j*.169,.868-j*.026)
        b = h(.416+j*.123,2.106-j*.187,.452)
        c = h(.672+j*.103,2.287-j*.212,.097)
        d = h(.796+j*.098,2.598-j*.347,-.18+j*.03)
        e = h(.739+j*.193,2.862-j*.401,-.332+j*.03)
        r = .181-j*.031
        head.tube([a,lerp(a,b,.76),b,lerp(b,c,.4),c,d,e],
                  [r,r*.91,r*.986,r*.791,r*.638,r*.371,.003],
                  [BRASS, GOLD, BONE, GOLD, GOLD, BONE],8)
        for t in [.14,.66]:
            head.tube([lerp(b,c,t),lerp(b,c,t+.083)],[r*(1.-t*.368),r*(1.-t*.367)],BRASS,8)
    for j in range(3):
        head.plate(h(.289,1.821-.112*j,1.146),h(.677+.059*j,1.81-.207*j,.309),
                   .153,.119,SLATE,(s,.24,.26),GOLD)
    for i in range(6):
        z = 1.116+.109*i
        x = .248-i*.016
        head.tube([h(x,1.536,z),h(x,1.467,z+.01),h(x,1.417-.089*(i in [1,4]),z-.022)],
                  [.043,.032,.002], BONE,5)
        jaw.tube([h(x,1.382,z-.061),h(x,1.47,z-.049)],[.031,.002],BONE,5)

for side, name in [(-1,'L'), (1,'R')]:
    def v(x, y, z):
        return (side*x, y, z)

    # Pivot the cheek fans independently of the jaw and sweep the tips back.
    ear = v(.318, 1.659, .661)
    frill = Joint('Frill'+name, ear, head)
    ends = [v(.81,2.57,-.31),v(1.077,2.283,-.369),v(1.226,1.865,-.369),
            v(1.162,1.43,-.264),v(.948,1.048,-.057),v(.614,.829,.128)]
    def tine(j,t):
        middle=add(lerp(ear,ends[j],.51),v(.041,.02,-.163))
        return lerp(lerp(ear,middle,t),lerp(middle,ends[j],t),t)

    for i,tip in enumerate(ends):
        frill.tube([tine(i,k/6.) for k in range(7)],
                   [.085,.08,.066,.058,.045,.029,.003],[BLUE,SLATE,SLATE,GOLD,GOLD,BONE],6)
        frill.stone(tine(i,.807),(.046,.049,.043),VEIN,6)
        if i==0:
            continue
        def vane(t,w):
            p=lerp(tine(i-1,t),tine(i,t),w)
            return lerp(p,ear,.216*sin(w*pi)*t*t)
        for j in range(5):
            for k in range(6):
                a,b,c,d=[vane(.23+.131*r,u/6.) for r,u in
                           [(j,k),(j+1,k),(j+1,k+1),(j,k+1)]]
                frill.tri(a,b,c,13)
                frill.tri(c,d,a,13)
                if j==4:
                    frill.tube([b,c],[.017,.017],GOLD,4)
    root=v(.214,1.539,1.625)
    barb=Joint('Barbel'+name,root,head)
    curl=[root,v(.36,1.518,1.708),v(.468,1.411,1.79),
          v(.505,1.291,1.837),v(.632,1.19,1.897),v(.79,1.214,1.916),v(.88,1.344,1.875)]
    barb.tube(curl,[.039,.032,.026,.024,.021,.012,.002],[BRASS,GOLD,GOLD,BONE,BONE,FIRE],6)
    barb.stone(curl[-2],(.032,.045,.034),FIRE,5)
    # Overlapping diamond gorget under the cheek and along the flanks.
    for j in range(5):
        for i in range(3):
            p=v(.584+.076*i-.032*j,.14-.151*j+.044*i,.544-.237*i-.091*j)
            body.plate(p,add(p,v(.035,-.284,-.114)),.133,.095,
                       [SLATE,BLUE,DARK][(i+j)%3],v(.86,.08,.496),BRASS if i==0 else EDGE)
        p=v(.16,1.994-.053*j,1.025+.104*j)
        head.plate(p,add(p,v(.112,-.111,.071)),.078,.036,GOLD if j==0 else SLATE,
                   v(.65,.82,.07),BONE if j==0 else EDGE)
    # Weight borne by a folded hind leg, long hooked claws in front.
    for hind in (False, True):
        root = v(.38,-.38,-.835) if hind else v(.59,.02,.46)
        limb = Joint(('Hock' if hind else 'Arm')+name,root,body)
        elbow = v(.885,-.92,-.51) if hind else v(1.056,-.396,.366)
        wrist = v(.792,-1.46,-1.09) if hind else v(1.173,-.776,1.026)
        hand = v(.991,-1.82,-.781) if hind else v(1.278,-.983,1.31)
        limb.tube([root,lerp(root,elbow,.5),elbow,lerp(elbow,wrist,.44),wrist,hand],
                  [.33,.373 if hind else .296,.198,.242,.132,.171],BLUE,9)
        for i in range(3):
            p = lerp(root,elbow,i*.29+.13)
            limb.plate(add(p,v(-.146,.176,.21)),add(p,v(.368,.12,.148)),
                       .209,.174,SLATE,v(.34,.42,.85),GOLD)
        limb.tube([elbow,add(elbow,v(.245,.118,-.1)),add(elbow,v(.394,.25,-.241))],
                  [.146,.089,.004],[GOLD,BONE],7)
        limb.tube([lerp(elbow,wrist,k) for k in [.16,.23,.7,.82]],
                  [.247,.273,.209,.226],[GOLD,SLATE,BRASS],8)
        limb.stone(hand,(.24,.146,.247),DARK,8)
        for j in range(-1,3):
            a = add(hand,v((j-.6)*.095,0,.061))
            b = add(hand,v((j-.57)*.192,-.064,.28-abs(j-.4)*.062))
            c = add(hand,v((j-.57)*.207,-.215,.33))
            tip = add(hand,v((j-.57)*.178,-.316,.226))
            limb.tube([a,b,c,tip],[.091,.084,.046,.003],[BLUE,GOLD,BONE],6)

        for j in range(4):
            a = lerp(elbow,wrist,.27+j*.159)
            for k in [-1,0,1]:
                c = add(a,v(.085*k,.103,.19-abs(k)*.048))
                limb.plate(c,add(c,v(.059*k,-.172,.11)),.082,.045,
                           SLATE if j%2 else BLUE,v(.45,.47,.72),EDGE)
    # The upper arm and sails hinge separately around a common wrist.
    shoulder = v(.458,.34,-.196)
    elbow = v(1.27,.704,-.62)
    wrist = v(1.96,1.96,-.25)
    spar = Joint('Spar'+name,shoulder,body)
    spar.tube([shoulder,elbow,lerp(elbow,wrist,.56),wrist],[.26,.192,.172,.235],BLUE,10)
    spar.tube([add(p,(0,.067,.166)) for p in [shoulder,elbow,wrist]],
              [.05,.076,.052],GOLD,6)
    for i in range(4):
        p = lerp(elbow,wrist,i*.21+.21)
        spar.tube([p,add(p,v(-.196,.19,-.019)),add(p,v(-.252,.355,-.045))],
                  [.138,.084,.005],[SLATE,GOLD],7)
    fan = Joint('Sail'+name,wrist,spar)
    fan.stone(wrist,(.257,.244,.239),SLATE)
    fan.tube([wrist,add(wrist,v(-.102,.326,.117)),add(wrist,v(.014,.652,.076))],
             [.147,.082,.006],GOLD)
    fan.stone(add(wrist,v(.024,0,.208)),(.133,.153,.074),GOLD,6)
    fan.stone(add(wrist,v(.024,0,.249)),(.085,.112,.062),FIRE,6)
    tips = [v(4.65,2.46,-1.12),v(4.51,.82,-1.37),v(3.84,-.337,-1.747),
            v(2.82,-.985,-1.81),v(1.893,-.637,-1.53),v(.61,-.046,-.762)]
    mids = [v(3.51,2.81,-.538),v(4.025,1.842,-.66),v(3.666,1.13,-.96),
            v(2.865,.613,-.987),v(1.927,.569,-.928),elbow]

    def ray(j,t):
        return lerp(lerp(wrist,mids[j],t),lerp(mids[j],tips[j],t),t)

    for j in range(len(tips)):
        fan.tube([ray(j,i/10.) for i in range(11)],
                 [(.172 if j==0 else .126)*(1.-.72*i/10.) for i in range(11)], BLUE,7)
        fan.tube([add(ray(j,i/10.),(0,0,.121-.089*i/10.)) for i in range(11)],
                 [.026 if j==0 else .016]*11, GOLD if j==0 else EDGE,5)
        # Scutes catch the light along each wing finger.
        for n in range(5 if j==0 else 3):
            t=.08+.139*n
            p=add(ray(j,t),v(0.,.012,.097 if j==0 else .078))
            q=add(ray(j,t+.182),v(.016,.04,.101 if j==0 else .078))
            fan.plate(p,q,.108 if j==0 else .079,.064,SLATE if n%2 else BLUE,(0,0,1),GOLD)
        if j==0:
            for n in range(7):
                a=ray(0,.11+n*.126)
                fan.tube([a,add(a,v(.074,.195,.01)),add(a,v(.177,.322-.018*n,.0))],
                         [.107,.064,.002],[SLATE,GOLD],6)
        if j==len(tips)-1:
            continue
        fan.tube([ray(j,.902),tips[j],add(tips[j],v(.124,-.246,-.08))],
                 [.088,.063,.003],[GOLD,BONE],7)
        # A high catenary trailing edge between digits, split into curved facets.
        def sail(u,t):
            w = sin(u*pi)
            p = lerp(ray(j,t),ray(j+1,t),u)
            bend = scale(norm(sub(wrist,p)),.402*t**4*w)
            return add(p,add(bend,(0,0,-.155*w*sin(t*pi)))),w*t

        for i in range(10):
            for k in range(8):
                a,b,c,d = [sail(u/8.,t/10.) for u,t in
                           [(k,i),(k+1,i),(k+1,i+1),(k,i+1)]]
                for x,y,z in [(a,b,c),(c,d,a)]:
                    fan.tri(x[0],y[0],z[0],SKY,(x[1],y[1],z[1]))
                if i==9:
                    fan.tube([d[0],c[0]],[.021,.021],VEIN,5)

# Curved tail with a forked fin. Each successive pivot inherits the last.
base = body
path = [(0,-.56,-1.47),(-.412,-.78,-1.95),(-1.11,-.987,-2.26),
        (-1.891,-1.16,-2.22),(-2.446,-1.276,-1.771),(-2.5,-1.424,-.926),
        (-2.067,-1.58,-.32),(-1.47,-1.565,.124)]
for j in range(3):
    pts = path[2*j:2*j+4]
    seg = Joint('Tail'+str(j),pts[0],base)
    thick = .339-.078*j
    seg.tube(pts,[thick,thick-.04,thick-.084,thick-.139],BLUE,10)
    for i in range(4):
        a = lerp(pts[i//2],pts[i//2+1],(i%2)*.5)
        b = add(lerp(pts[i//2],pts[i//2+1],.38+(i%2)*.5),
                (0,thick+.224-.037*i,0))
        seg.tube([a,b],[thick*.44,.001],GOLD if i%2 else SLATE,6)
    base = seg
for sign in [-1,1]:
    base.plate(path[-2],add(path[-1],(.421,sign*.244,.365)),.144,.113,
               GOLD,(0,0,1),BONE)
base.tube([path[-1],add(path[-1],(.558,0,.335))],[.133,.002],VEIN,7)


def export(target):
    write_glb(target, joints, "SplatBlade Valhara")


if __name__=='__main__':
    export(Path(__file__).resolve().parents[1]/'splatblade_godot/assets/props/valhara.glb')
