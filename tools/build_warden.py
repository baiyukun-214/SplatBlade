"""Build the watchtower's keeper in metres. Forward is +Z. Run with Python 3."""
from math import cos, sin, tau
from pathlib import Path
from faceted_glb import Joint, add, lerp, write_glb

VOID, MAIL, DEEP, STEEL, SILVER, EDGE, GLASS, LIT, CLOAK, LINING, GILT, IRIS = range(12)
palette = ['050b20','192438','263958','465e82','92b6cc','d6eff4',
           '56bbdf','b1ffff','271f4e','553f82','d2a76c','aabfff']
parts = []


def limb(name, pivot=(0, 0, 0), parent=None):
    return Joint(palette, parts, name, pivot, parent)


def shard(piece, a, b, size, tint=GLASS):
    piece.tube([a, lerp(a,b,.28), lerp(a,b,.61), b],
               [size*.8, size, size*.61, .001], [STEEL, tint, tint], 5)
    piece.plate(add(a,(0,0,size*.88)), b, size*.31, size*.34, LIT)


def seal(piece, at, r, count):
    for k in range(count):
        angle = tau*k/count
        p = lambda v: add(at, (cos(angle)*v, sin(angle)*v, .004))
        piece.tube([p(r*.76),p(r*1.07)],[.009,.008], GILT, 4)
    for rad, tone in [(r, SILVER), (r*.71, GILT)]:
        piece.tube([add(at, (cos(j*tau/24)*rad,sin(j*tau/24)*rad,0))
                    for j in range(25)], [.012]*25, tone, 5, (0,0,1))
    piece.stone(at,(r*.48,r*.63,r*.39), LIT, 6)


hips = limb("Foundation")
hips.tube([(0,.73,0),(0,.86,0),(0,1.04,0)],[(.225,.151),(.286,.179),(.259,.155)],MAIL,12)
for y,m in [(.878,DEEP),(.92,GILT),(.946,STEEL)]:
    hips.tube([(0,y,0),(0,y+.034,0)],[(.297,.192),(.299,.198)],m,14)
hips.plate((0,.94,.205),(0,.36,.241),.132,.038,CLOAK,trim=GILT)
hips.plate((0,.84,.246),(0,.48,.27),.071,.025,LINING)
seal(hips,(0,.92,.209),.075,8)
bust = limb("Cuirass",(0,.956,0),hips)
bust.tube([(0,.955,0),(0,1.1,0),(0,1.33,0),(0,1.51,0),(0,1.576,0)],
          [(.233,.147),(.252,.165),(.39,.21),(.41,.225),(.213,.165)],
          [MAIL,DEEP,STEEL,MAIL],14)
for i in range(3):
    y = 1.035+i*.092
    r = .258+i*.029
    bust.tube([(0,y-.043,0),(0,y+.032,0),(0,y+.067,0)],
              [(r,.181+i*.01),(r+.031,.21+i*.01),(r-.009,.185+i*.01)],
              [DEEP,STEEL],12)
bust.plate((0,1.59,.205),(0,1.09,.223),.304,.106,SILVER,trim=EDGE)
bust.plate((0,1.56,.298),(0,1.166,.302),.136,.04,DEEP,trim=GILT)
seal(bust,(0,1.387,.35),.112,12)
for i in range(3):
    h=1.53+i*.04
    bust.tube([(0,h,0),(0,h+.078,0)],[(.38-i*.035,.246),(.31-i*.028,.242)],CLOAK if i!=1 else LINING,14)
head = limb("Visor",(0,1.605,.021),bust)
head.tube([(0,1.61,.038),(0,1.72,.042),(0,1.965,.023),(0,2.061,0),(0,2.136,0)],
          [(.127,.144),(.188,.185),(.224,.214),(.194,.181),(.085,.097)],
          [MAIL,VOID,STEEL,SILVER],12)
head.plate((0,2.163,.13),(0,1.875,.286),.175,.038,SILVER)
head.plate((0,1.9,.276),(0,1.591,.217),.039,.041,EDGE)
head.plate((0,2.386,.104),(0,1.962,.267),.046,.043,LIT)
for s,label in [(-1,"L"),(1,"R")]:
    def v(x,y,z):
        return s*x,y,z
    # Eye slits are inset behind the swept brow and the tall cheek plates.
    head.plate(v(.009,1.869,.273),v(.194,1.945,.169),.045,.018,VOID)
    head.plate(v(.027,1.875,.292),v(.175,1.937,.206),.023,.008,IRIS)
    head.plate(v(.004,1.926,.288),v(.243,2.039,.13),.062,.036,STEEL)
    head.tube([v(.017,1.908,.287),v(.142,1.955,.226),v(.219,2.023,.139)],
              [.009,.015,.003],EDGE,5)
    head.plate(v(.207,1.956,.139),v(.062,1.621,.216),.083,.034,STEEL)
    for j in range(4):
        head.tube([v(.034+j*.039,1.848+j*.017,.26-j*.021),
                   v(.03+j*.041,1.624+j*.025,.208-j*.014)],
                  [.014,.01], SILVER if j!=3 else EDGE, 5)
    for i in range(2):
        head.tube([v(.144,1.974,.085-i*.15),v(.196+i*.027,2.083,.072-i*.172),
                   v(.168+i*.12,2.191,.048-i*.184),v(.2+i*.139,2.275-i*.026,-.01-i*.19)],
                  [.087,.068,.037,.001],[DEEP,SILVER,EDGE],6)
    head.plate(v(.21,2.045,.085),v(.201,1.707,.099),.069,.052,SILVER,(s*.77,0,.49))
    head.stone(v(.219,1.924,.061),(.043,.086,.046),GLASS,6)
    bust.plate(v(.416,1.539,.043),v(.059,1.192,.249),.143,.068,STEEL,trim=SILVER)
    bust.plate(v(.4,1.532,.154),v(.146,1.327,.266),.062,.02,SILVER)
    for j in range(3):
        bust.tube([v(.168+j*.033,1.364+j*.023,.288),v(.291+j*.021,1.477+j*.018,.228)],
                  [.009,.006],GILT if j==1 else DEEP,5)
    # Upper arm, elbow and curled digits. Both elbows can open independently.
    shoulder = limb("Shoulder"+label,v(.376,1.458,0),bust)
    elbow = v(.525,1.083,.025)
    wrist = v(.548,.855,.312)
    shoulder.tube([v(.399,1.464,0),elbow],[.133,.111],MAIL,10)
    shoulder.stone(v(.458,1.481,.012),(.23,.188,.24),STEEL)
    for i in range(3):
        y=1.344+i*.103
        x=.491-i*.015
        shoulder.tube([v(x,y,0),v(x,y+.047,0),v(x-.046,y+.146,0)],
                      [(.236,.195),(.231,.211),(.17,.149)],[SILVER if i!=2 else EDGE,DEEP if i==0 else STEEL],10)
    shoulder.plate(v(.432,1.697,.135),v(.537,1.296,.204),.164,.099,SILVER,trim=EDGE)
    shoulder.plate(v(.465,1.598,.247),v(.517,1.393,.274),.068,.037,GLASS)
    shoulder.plate(v(.457,1.636,.231),v(.524,1.348,.251),.094,.041,DEEP)
    shoulder.plate(v(.463,1.613,.266),v(.522,1.38,.28),.05,.034,GLASS)
    for y in [1.418,1.47,1.522]:
        shoulder.stone(v(.592,y,.226),(.016,.017,.013),GILT,6)
    for k in range(3):
        shard(shoulder,v(.408+k*.095,1.59-k*.057,-.129+k*.069),
              v(.538+k*.167,1.977-k*.101,-.236+k*.059),.108-k*.013)
    arm=limb("Gauntlet"+label,elbow,shoulder)
    arm.stone(elbow,(.132,.132,.137),MAIL)
    arm.tube([elbow,lerp(elbow,wrist,.19),lerp(elbow,wrist,.84),wrist],
             [.151,.175,.105,.108],[SILVER,DEEP,SILVER],10)
    arm.plate(v(.579,1.219,.112),v(.566,.876,.384),.135,.086,STEEL,trim=EDGE)
    shard(arm,v(.611,1.03,.223),v(.827,1.299,.023),.067)
    palm=limb("Hand"+label,wrist,arm)
    palm.stone(v(.547,.779,.378),(.101,.105,.113),MAIL)
    for j in range(4):
        x=.481+j*.043
        palm.tube([v(x,.802,.41),v(x,.744,.469),v(x,.684,.46),v(x,.671,.406)],
                  [.032,.032,.029,.02],[SILVER,STEEL,DEEP],6)
    palm.tube([v(.475,.811,.369),v(.416,.743,.421),v(.434,.699,.457)],[.041,.04,.014],STEEL,6)
    # Wide staggered stance. Feet, knee hinges, thigh and hip skirts.
    h=v(.162,.842,0)
    k=v(.274,.461,.139)
    a=v(.32,.133,.02)
    thigh=limb("Thigh"+label,h,hips)
    shin=limb("Greave"+label,k,thigh)
    foot=limb("Foot"+label,a,shin)
    thigh.tube([h,k],[.162,.114],MAIL,10)
    thigh.plate(v(.231,.849,.161),v(.265,.469,.24),.122,.035,STEEL)
    for i in range(3):
        thigh.plate(v(.201,.982-i*.102,.101),v(.449+i*.023,.746-i*.104,.146),
                    .108,.061,STEEL if i!=1 else DEEP,trim=SILVER)
    shin.tube([k,lerp(k,a,.23),a],[.105,.134,.081],[DEEP,STEEL],9)
    shin.stone(k,(.131,.113,.119),DEEP)
    shin.plate(v(.272,.596,.194),v(.277,.337,.219),.122,.08,SILVER,trim=EDGE)
    shin.plate(v(.298,.404,.201),v(.329,.083,.126),.098,.067,STEEL,trim=SILVER)
    shin.plate(v(.272,.547,.261),v(.277,.368,.266),.054,.042,STEEL)
    foot.stone(v(.338,.094,.129),(.132,.097,.208),[DEEP,MAIL,STEEL,DEEP],10)
    for i in range(3):
        foot.plate(v(.341,.195-i*.021,.059+i*.064),v(.347,.104-i*.011,.247+i*.054),.114,.037,STEEL,trim=SILVER)
    # Pleated split cloak. UV.y pins the top of the fabric to the collar.
    cape=limb("Mantle"+label,v(.25,1.535,-.161),bust)
    def cloth(u,t):
        return v(.029+u*.357+t*(.071+.451*u),
                 1.552-t*(1.375-.17*u+.136*cos(5.5*u)),
                 -.134-.49*t-.108*sin(u*12.5)*(.27+.71*t))
    for i in range(17):
        for j in range(9):
            u,w=i/17,(i+1)/17
            t,b=j/9,(j+1)/9
            p,q,r,f=cloth(u,t),cloth(w,t),cloth(u,b),cloth(w,b)
            tone=LINING if i in (0,15,16) or j==8 else CLOAK
            cape.tri(p,q,r,tone,(t,t,b))
            cape.tri(q,f,r,tone,(t,b,b))

if __name__ == '__main__':
    write_glb(Path(__file__).resolve().parents[1]/'splatblade_godot/assets/props/frost_warden.glb',
              parts, 'SplatBlade Frost Warden')
