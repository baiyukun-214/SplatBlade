"""Build the refined articulated Valhara glTF. Python 3 standard library only.

Aligned with the opening myth dragons CG (silhouettes, swept wings, S-curved neck,
annulated horns) and Valhara's dialogue portrait (obsidian-slate scales, antique
burnished gold ventral plates & pauldrons, starlight chest core, constellation wings).

Units are metres, +Y up, +Z towards the altar steps. Geometry is authored in rest
pose and rebased at each joint pivot on export. Keeps the exact 19-part hierarchy
expected by AstralDragon3D.gd and valhara_verify.gd.
UV.x stores the material ID rounded to sixteenths. For the sail the fractional
part within this channel measures distance between fingers. UV.y is wrist to tip.
"""
from math import sin, cos, pi, tau, sqrt
from pathlib import Path
if __package__:
    from .faceted_glb import Joint as BasePart, add, sub, scale, lerp, dot, norm, cross, write_glb
else:
    from faceted_glb import Joint as BasePart, add, sub, scale, lerp, dot, norm, cross, write_glb

# 16 material channels aligned with the opening myth dragons CG (starlight silver-white
# scales, cool moonlit ice-blue shadows, pearl-ivory ventral plates, prismatic wings):
#   0 OBSIDIAN     : deep cool slate-blue shadow & under-scale recess
#   1 UNDER_DARK   : shadowy blue-grey underbelly & inner jaw cavity
#   2 SCALE_DARK   : cool moonlit silver-blue mid-shadow dragon scales
#   3 SCALE_MID    : starlight silver-white primary dragon scales (CG match!)
#   4 SILVER_SCALE : bright pearl-silver highlight scales & cheek ridges
#   5 SILVER_FROST : luminous ice-white dorsal crests & wing-arm sheen
#   6 BRONZE       : cool platinum-grey / muted pale silver-champagne horn roots
#   7 GOLD         : pearlescent ivory-silver ventral plates & refined horn body
#   8 GOLD_BRIGHT  : radiant white-gold starlight trim & chest core filigree
#   9 IVORY_GOLD   : pure glacial ivory-white horn tips, fangs & claws
#  10 WING_MEMB    : pearlescent prismatic starlight wing membrane (CG match!)
#  11 PUPIL        : deep indigo-black eye socket / sharp slit pupil
#  12 FRILL_MEMB   : translucent ice-cyan & pearl-silver crest/tail fin
#  13 EYE_GLOW     : luminous pale star-gold / ice-amber dragon gaze
#  14 STAR_VEIN    : radiant starlight ice-cyan breath maw & wing rim glow
#  15 STAR_CORE    : blinding pure-white starlight chest heart & brow gem
(
    OBSIDIAN, UNDER_DARK, SCALE_DARK, SCALE_MID, SILVER_SCALE, SILVER_FROST,
    BRONZE, GOLD, GOLD_BRIGHT, IVORY_GOLD,
    WING_MEMB, PUPIL, FRILL_MEMB, EYE_GLOW, STAR_VEIN, STAR_CORE,
) = range(16)

COLORS = [
    '17243c',  # 0 OBSIDIAN     -> deep moonlit steel-blue shadow
    '1c2536',  # 1 UNDER_DARK   -> cool slate underside
    '405570',  # 2 SCALE_DARK   -> cool moonlit blue-silver shadow scales
    '738fa8',  # 3 SCALE_MID    -> starlight silver-white primary scales (CG main!)
    'adc2ce',  # 4 SILVER_SCALE -> bright pearl-silver highlights
    'dae8ee',  # 5 SILVER_FROST -> luminous frosted white crests
    '584d52',  # 6 BRONZE       -> muted antique platinum-champagne horn roots
    'c7ae89',  # 7 GOLD         -> warm pearlescent ivory ventral scutes & horns
    'e6d5b7',  # 8 GOLD_BRIGHT  -> pale champagne-ivory accent trim
    'f2f0e6',  # 9 IVORY_GOLD   -> glacial warm ivory horn tips, claws & fangs
    '7fa6cf',  # 10 WING_MEMB   -> iridescent silver-blue wing membrane base
    '0d1322',  # 11 PUPIL
    '93c3e4',  # 12 FRILL_MEMB  -> crystal silver-cyan fins
    'ffd970',  # 13 EYE_GLOW    -> radiant starlight pale-gold eye
    '7ce4ff',  # 14 STAR_VEIN   -> ice-cyan astral breath & wing edge light
    'ffffff',  # 15 STAR_CORE   -> pure starlight core
]


def _linear(hex_str):
    return tuple((v / 255.0) ** 2.2 for v in bytes.fromhex(hex_str))


def _lerp_rgb(c1, c2, t):
    return (
        c1[0] + (c2[0] - c1[0]) * t,
        c1[1] + (c2[1] - c1[1]) * t,
        c1[2] + (c2[2] - c1[2]) * t,
    )


def _catmull(pts, samples_per_seg):
    """Interpolate a smooth open Catmull-Rom curve through control points."""
    n = len(pts)
    if n < 2:
        return list(pts)
    out = []
    for i in range(n - 1):
        p0 = pts[max(0, i - 1)]
        p1 = pts[i]
        p2 = pts[i + 1]
        p3 = pts[min(n - 1, i + 2)]
        steps = samples_per_seg if i < n - 2 else samples_per_seg + 1
        for s in range(steps):
            t = s / float(samples_per_seg)
            t2 = t * t
            t3 = t2 * t
            pt = tuple(
                0.5 * (
                    (2.0 * p1[k])
                    + (-p0[k] + p2[k]) * t
                    + (2.0 * p0[k] - 5.0 * p1[k] + 4.0 * p2[k] - p3[k]) * t2
                    + (-p0[k] + 3.0 * p1[k] - 3.0 * p2[k] + p3[k]) * t3
                )
                for k in range(3)
            )
            out.append(pt)
    return out


def _sample_scalar(values, u):
    """Linearly interpolate a scalar or 2-tuple list over u in [0, 1]."""
    n = len(values)
    if n == 1:
        return values[0]
    pos = max(0.0, min(1.0, u)) * (n - 1)
    i = min(n - 2, int(pos))
    f = pos - i
    a, b = values[i], values[i + 1]
    if isinstance(a, tuple) or isinstance(b, tuple):
        ax, ay = a if isinstance(a, tuple) else (a, a)
        bx, by = b if isinstance(b, tuple) else (b, b)
        return (ax + (bx - ax) * f, ay + (by - ay) * f)
    return a + (b - a) * f


def _bezier(p0, p1, p2, t):
    return lerp(lerp(p0, p1, t), lerp(p1, p2, t), t)


def _cubic(p0, p1, p2, p3, t):
    u = 1.0 - t
    return tuple(
        u*u*u*p0[k] + 3*u*u*t*p1[k] + 3*u*t*t*p2[k] + t*t*t*p3[k]
        for k in range(3)
    )


class SculptJoint(BasePart):
    """Extends faceted_glb.Joint with smooth-shaded organic lofts, horns, scutes, and membranes."""

    def finalize(self, smooth_deg=54.0):
        # add_smooth_mesh already builds indexed normals. The base-class
        # implementation would replace them with the empty faceted stream.
        if self._raw_tris:
            raise ValueError(f"{self.name} mixes smooth and faceted streams")
        n = len(self.positions)
        if not n or not self.indices or not (n == len(self.colors) == len(self.normals) == len(self.uv)):
            raise ValueError(f"Incomplete vertex attributes for {self.name}")
        if len(self.indices) % 3 or min(self.indices) < 0 or max(self.indices) >= n:
            raise ValueError(f"Bad triangle indices for {self.name}")

    def add_smooth_mesh(self, positions, colors_rgb, uvs, tris):
        """Append a triangle mesh with area-weighted smooth vertex normals."""
        vcount = len(positions)
        if vcount == 0 or not tris:
            return
        acc = [[0.0, 0.0, 0.0] for _ in range(vcount)]
        valid = []
        for a, b, c in tris:
            fn = cross(sub(positions[b], positions[a]), sub(positions[c], positions[a]))
            if dot(fn, fn) < 1e-12:
                continue
            valid.append((a, b, c))
            for idx in (a, b, c):
                acc[idx][0] += fn[0]
                acc[idx][1] += fn[1]
                acc[idx][2] += fn[2]
        base = len(self.positions)
        for i in range(vcount):
            n = norm(tuple(acc[i]))
            if dot(n, n) < 0.5:
                n = (0.0, 1.0, 0.0)
            self.positions.append(sub(positions[i], self.pivot))
            self.colors.append(colors_rgb[i])
            self.normals.append(n)
            self.uv.append(uvs[i])
        for a, b, c in valid:
            self.indices.extend([base + a, base + b, base + c])

    def smooth_loft(
        self,
        points,
        radii,
        tone,
        sides=16,
        guide=(1.0, 0.0, 0.0),
        shape_fn=None,
        color_fn=None,
        tone_fn=None,
        uv_y_fn=None,
        cap_start=True,
        cap_end=True,
        subdivide=1,
    ):
        """Sweep a customizable cross-section along a curve with smooth vertex normals.

        shape_fn(theta, u, rx, ry) -> (dx, dy) in local (guide, minor) plane.
        """
        pts = _catmull(points, subdivide) if subdivide > 1 and len(points) >= 3 else list(points)
        m = len(pts)
        if m < 2:
            return

        # Compute stable parallel-transport frames
        frames = []
        g = norm(guide)
        for j, p in enumerate(pts):
            t = norm(sub(pts[min(m - 1, j + 1)], pts[max(0, j - 1)]))
            if abs(dot(g, t)) > 0.985:
                g = (0.0, 1.0, 0.0) if abs(t[1]) < 0.88 else (0.0, 0.0, 1.0)
            minor = norm(cross(t, g))
            g = norm(cross(minor, t))
            frames.append((p, g, minor, t))

        verts = []
        cols = []
        uvs = []
        tris = []

        for j, (p, right, up, _tang) in enumerate(frames):
            u = j / float(m - 1)
            r = _sample_scalar(radii, u)
            rx, ry = r if isinstance(r, tuple) else (r, r)
            for i in range(sides):
                theta = tau * i / float(sides)
                if shape_fn is not None:
                    lx, ly = shape_fn(theta, u, rx, ry)
                else:
                    lx, ly = rx * cos(theta), ry * sin(theta)
                pos = add(p, add(scale(right, lx), scale(up, ly)))
                ch = tone_fn(theta, u) if tone_fn is not None else (
                    tone if isinstance(tone, int) else tone[min(len(tone) - 1, int(u * len(tone)))]
                )
                rgb = color_fn(theta, u, ch) if color_fn is not None else _linear(COLORS[ch])
                uvy = uv_y_fn(theta, u) if uv_y_fn is not None else 0.0
                verts.append(pos)
                cols.append(rgb)
                uvs.append((ch / 16.0, uvy))

        for j in range(m - 1):
            r0 = j * sides
            r1 = (j + 1) * sides
            for i in range(sides):
                inext = (i + 1) % sides
                a = r0 + i
                b = r0 + inext
                c = r1 + i
                d = r1 + inext
                tris.append((a, b, c))
                tris.append((c, b, d))

        if cap_start:
            c_idx = len(verts)
            ch0 = tone_fn(0.0, 0.0) if tone_fn else (tone if isinstance(tone, int) else tone[0])
            verts.append(pts[0])
            cols.append(color_fn(0.0, 0.0, ch0) if color_fn else _linear(COLORS[ch0]))
            uvs.append((ch0 / 16.0, 0.0))
            for i in range(sides):
                inext = (i + 1) % sides
                tris.append((c_idx, inext, i))

        if cap_end:
            c_idx = len(verts)
            ch1 = tone_fn(0.0, 1.0) if tone_fn else (tone if isinstance(tone, int) else tone[-1])
            verts.append(pts[-1])
            cols.append(color_fn(0.0, 1.0, ch1) if color_fn else _linear(COLORS[ch1]))
            uvs.append((ch1 / 16.0, 0.0))
            last = (m - 1) * sides
            for i in range(sides):
                inext = (i + 1) % sides
                tris.append((c_idx, last + i, last + inext))

        self.add_smooth_mesh(verts, cols, uvs, tris)

    def smooth_horn(self, points, base_r, tip_r=0.004, sides=14, rings=11, ridge_amp=0.085,
                    root_tone=BRONZE, body_tone=GOLD, tip_tone=IVORY_GOLD, subdivide=4):
        """Sculpt an annulated dragon horn with ringed bone ridges and bronze->gold->ivory gradient."""
        pts = _catmull(points, subdivide)
        n = len(pts)
        radii = []
        for j in range(n):
            u = j / float(n - 1)
            taper = (1.0 - u) ** 0.78
            # Pronounced annulated ridges on the basal 82% of the horn
            ridge = 1.0 + ridge_amp * sin(u * rings * tau) * max(0.0, 1.0 - u * 1.15)
            # Slightly flared collar at base
            collar = 1.12 if u < 0.08 else 1.0
            r = max(tip_r, (base_r * taper + tip_r * u) * ridge * collar)
            radii.append((r * 0.92, r * 1.06))

        c_root = _linear(COLORS[root_tone])
        c_body = _linear(COLORS[body_tone])
        c_tip = _linear(COLORS[tip_tone])

        def horn_tone(_theta, u):
            if u < 0.16:
                return root_tone
            if u > 0.78:
                return tip_tone
            return body_tone

        def horn_color(theta, u, _ch):
            # Subtle ridge darkening in grooves for crisp sculpted rings
            groove = 1.0 - (0.44 if rings >= 6 else 0.12) * (0.5 - 0.5 * sin(u * rings * tau)) ** 2
            flute = 0.95 + 0.05 * cos(theta * 4.0)
            if u < 0.25:
                base = _lerp_rgb(c_root, c_body, u / 0.25)
            elif u < 0.72:
                base = c_body
            else:
                base = _lerp_rgb(c_body, c_tip, (u - 0.72) / 0.28)
            k = groove * flute
            return (base[0] * k, base[1] * k, base[2] * k)

        self.smooth_loft(pts, radii, body_tone, sides=sides, tone_fn=horn_tone, color_fn=horn_color)

    def smooth_spike(self, points, base_r, tone_base=SCALE_MID, tone_tip=SILVER_FROST,
                     sides=10, flat_ratio=0.58, subdivide=3):
        """Swept, blade-edged dorsal or cheek spine with smooth normals."""
        pts = _catmull(points, subdivide) if len(points) >= 3 else list(points)
        n = len(pts)
        radii = [(max(0.003, base_r * ((1.0 - j / float(n - 1)) ** 0.82) * flat_ratio),
                  max(0.003, base_r * ((1.0 - j / float(n - 1)) ** 0.82)))
                 for j in range(n)]
        cb = _linear(COLORS[tone_base])
        ct = _linear(COLORS[tone_tip])

        def shape(theta, _u, rx, ry):
            # Pinched leading/trailing keel for blade-like spine silhouette
            c, s = cos(theta), sin(theta)
            return rx * (c * (0.78 + 0.22 * abs(c))), ry * s

        def col(_theta, u, _ch):
            return _lerp_rgb(cb, ct, u ** 0.75)

        def ch(_theta, u):
            return tone_tip if u > 0.58 else tone_base

        self.smooth_loft(pts, radii, tone_base, sides=sides, shape_fn=shape, tone_fn=ch, color_fn=col)

    def curved_scute(self, top, bot, width, thickness, tone, face=(0.0, 0.0, 1.0),
                     trim_tone=None, arch=0.14):
        """Overlapping curved ventral scute or armored plate with beveled thickness."""
        axis = sub(bot, top)
        f = norm(face)
        wdir = norm(cross(f, axis))
        f = norm(cross(axis, wdir))  # orthogonal outward normal

        # Build a 3x5 smooth curved shell (front & back)
        rows = 4
        cols_n = 5
        front_verts = []
        back_verts = []
        base_rgb = _linear(COLORS[tone])
        dark_rgb = scale(base_rgb, 0.72)

        for r in range(rows):
            v = r / float(rows - 1)
            # Taper bottom tip into a regal V-chevron (portrait throat plates)
            w_scale = sin(pi * (0.18 + 0.68 * v)) if v < 0.72 else (1.0 - (v - 0.72) / 0.28) * 0.78 + 0.16
            bulge = sin(v * pi) * thickness
            # Slight downward overlap kick at bottom edge
            kick = 0.35 * thickness * (v * v)
            center = lerp(top, bot, v)
            for c in range(cols_n):
                u = (c / float(cols_n - 1)) * 2.0 - 1.0  # -1..1
                # Arch wraps around throat/chest smoothly
                wrap_back = -arch * width * (u * u)
                keel = (1.0 - abs(u)) * thickness * 0.42
                offset_w = scale(wdir, u * width * w_scale)
                p_front = add(add(center, offset_w), scale(f, wrap_back + bulge + keel + kick))
                p_back = add(add(center, offset_w), scale(f, wrap_back - thickness * 0.35))
                front_verts.append(p_front)
                back_verts.append(p_back)

        verts = front_verts + back_verts
        v_colors = []
        v_uvs = []
        total_f = rows * cols_n
        for r in range(rows):
            v = r / float(rows - 1)
            shade = (0.45, 0.91, 1.0, 0.67)[r]  # cast shadow under each overlapping scute
            rgb = (base_rgb[0] * shade, base_rgb[1] * shade, base_rgb[2] * shade)
            for _c in range(cols_n):
                v_colors.append(rgb)
                v_uvs.append((tone / 16.0, 0.0))
        for _ in range(total_f):
            v_colors.append(dark_rgb)
            v_uvs.append((tone / 16.0, 0.0))

        tris = []
        for r in range(rows - 1):
            for c in range(cols_n - 1):
                i0 = r * cols_n + c
                i1 = i0 + 1
                i2 = i0 + cols_n
                i3 = i2 + 1
                tris.append((i0, i2, i1))
                tris.append((i1, i2, i3))
                # Back side
                b0, b1, b2, b3 = total_f + i0, total_f + i1, total_f + i2, total_f + i3
                tris.append((b0, b1, b2))
                tris.append((b1, b3, b2))

        # Stitch perimeter rim so plates look thick and forged
        for c in range(cols_n - 1):
            # Bottom edge
            f0 = (rows - 1) * cols_n + c
            f1 = f0 + 1
            tris.append((f0, total_f + f0, f1))
            tris.append((f1, total_f + f0, total_f + f1))
        for r in range(rows - 1):
            # Left & right edges
            fl0, fl1 = r * cols_n, (r + 1) * cols_n
            tris.append((fl0, total_f + fl0, fl1))
            tris.append((fl1, total_f + fl0, total_f + fl1))
            fr0, fr1 = r * cols_n + cols_n - 1, (r + 1) * cols_n + cols_n - 1
            tris.append((fr0, fr1, total_f + fr0))
            tris.append((fr1, total_f + fr1, total_f + fr0))

        self.add_smooth_mesh(verts, v_colors, v_uvs, tris)

        if trim_tone is not None:
            rim_pts = [front_verts[(rows - 1) * cols_n + c] for c in range(cols_n)]
            self.smooth_loft(rim_pts, [thickness * 0.26] * cols_n, trim_tone, sides=6)

    def smooth_sphere(self, center, radii, tone, segs=14, rings=10, color_rgb=None, uv_y=0.0):
        """Smooth UV-sphere ellipsoid for eyeballs, star core, joints, and musculature."""
        rx, ry, rz = radii
        rgb = color_rgb if color_rgb is not None else _linear(COLORS[tone])
        verts = []
        cols = []
        uvs = []
        tris = []
        for r in range(rings + 1):
            phi = pi * r / float(rings)
            sp = sin(phi)
            cp = cos(phi)
            for s in range(segs):
                theta = tau * s / float(segs)
                pos = (
                    center[0] + rx * sp * cos(theta),
                    center[1] + ry * cp,
                    center[2] + rz * sp * sin(theta),
                )
                verts.append(pos)
                cols.append(rgb)
                uvs.append((tone / 16.0, uv_y))
        for r in range(rings):
            for s in range(segs):
                sn = (s + 1) % segs
                a = r * segs + s
                b = r * segs + sn
                c = (r + 1) * segs + s
                d = (r + 1) * segs + sn
                if r > 0:
                    tris.append((a, b, c))
                if r < rings - 1:
                    tris.append((b, d, c))
        self.add_smooth_mesh(verts, cols, uvs, tris)


joints = []


def Joint(name, pivot=(0.0, 0.0, 0.0), parent=None):
    return SculptJoint(COLORS, joints, name, pivot, parent)


# ==============================================================================
# 1. HEART (TORSO, BREASTPLATE, PAULDRONS, STAR CORE & VENTRAL PLATES)
# ==============================================================================
body = Joint('Heart')

# Athletic, tapered mythic dragon torso (broad chest, lean waist, arched spine)
torso_pts = [
    (0.0, -0.56, -1.58),
    (0.0, -0.44, -1.16),
    (0.0, -0.26, -0.68),
    (0.0, -0.06, -0.20),
    (0.0,  0.08,  0.25),
    (0.0,  0.18,  0.58),
    (0.0,  0.24,  0.76),
]
torso_radii = [
    (0.24, 0.24),
    (0.42, 0.36),
    (0.52, 0.46),
    (0.68, 0.62),
    (0.75, 0.72),
    (0.62, 0.62),
    (0.38, 0.40),
]

def torso_shape(theta, u, rx, ry):
    # Subtle dorsal ridge crest (+Y -> minor axis) and slightly flattened belly
    c, s = cos(theta), sin(theta)
    # In parallel transport with guide=(1,0,0), minor is roughly +Y
    ridge = 1.0 + 0.10 * max(0.0, s) ** 4
    chest_fill = 1.0 + 0.08 * sin(u * pi) * max(0.0, -s)
    return rx * c, ry * s * ridge * chest_fill

c_obs = _linear(COLORS[OBSIDIAN])
c_sd = _linear(COLORS[SCALE_DARK])
c_sm = _linear(COLORS[SCALE_MID])
c_sf = _linear(COLORS[SILVER_SCALE])

def torso_tone(theta, u):
    s = sin(theta)
    if s > 0.60:
        return SILVER_SCALE
    if s < -0.58:
        return SCALE_DARK
    return SCALE_MID if u > 0.18 else SCALE_DARK

def torso_color(theta, u, _ch):
    s = sin(theta)
    t = 0.5 + 0.5 * s
    base = _lerp_rgb(c_sd, c_sm, min(1.0, t * 1.35))
    if t > 0.62:
        base = _lerp_rgb(base, c_sf, (t - 0.62) / 0.38)
    return base

body.smooth_loft(
    torso_pts, torso_radii, SCALE_MID,
    sides=20, shape_fn=torso_shape, tone_fn=torso_tone, color_fn=torso_color, subdivide=3,
)

# Overlapping pearl-ivory mythic dragon ventral chest & belly plates (CG organic scutes)
for j in range(7):
    y_top = 0.18 - j * 0.155
    z_top = 0.88 - j * 0.175
    y_bot = y_top - 0.215
    z_bot = z_top - 0.165
    w = 0.43 - 0.032 * j
    body.curved_scute(
        (0.0, y_top, z_top),
        (0.0, y_bot, z_bot),
        w, 0.056, GOLD if j % 2 == 0 else GOLD_BRIGHT,
        face=(0.0, -0.38, 0.92),
        trim_tone=None,
        arch=0.30,
    )

# Sculpted organic silver-white mythic dragon shoulders, ribs & subtle astral chest filigree
for s in (-1, 1):
    # Lean muscular silver dragon shoulder (replaces bulky medieval gold pauldron)
    body.smooth_sphere((s * 0.54, 0.16, 0.34), (0.33, 0.37, 0.42), SCALE_MID, segs=14, rings=10)
    # Layered organic silver shoulder scales hugging the deltoid
    for j in range(3):
        body.curved_scute(
            (s * (0.44 + 0.10 * j), 0.44 - 0.10 * j, 0.52 - 0.06 * j),
            (s * (0.72 + 0.06 * j), 0.14 - 0.10 * j, 0.34 - 0.08 * j),
            0.18, 0.048, SILVER_SCALE if j == 0 else SCALE_MID,
            face=(s * 0.72, 0.48, 0.48),
            arch=0.20,
        )
    # Sleek backward-swept silver shoulder blade spine (matches CG wing-shoulder crest)
    body.smooth_spike(
        [(s * 0.62, 0.36, 0.32), (s * 0.82, 0.56, 0.12), (s * 0.94, 0.78, -0.10)],
        0.072, tone_base=SCALE_MID, tone_tip=SILVER_FROST, sides=10,
    )
    # Side rib scale plates
    for j in range(4):
        body.curved_scute(
            (s * (0.48 - 0.03 * j), -0.04 - 0.09 * j, 0.12 - 0.30 * j),
            (s * (0.64 - 0.04 * j), -0.34 - 0.08 * j, -0.14 - 0.28 * j),
            0.18, 0.052, SILVER_SCALE if j % 2 == 0 else SCALE_MID,
            face=(s * 0.92, 0.10, 0.22),
            arch=0.14,
        )

# Delicate recessed starlight chest heart (preserves "胸口那盏灯" story motif without chunky armor)
body.smooth_sphere((0.0, 0.08, 0.93), (0.24, 0.24, 0.06), SCALE_DARK, segs=16, rings=8)
for radius, tone, z, depth in [
    (0.32, SILVER_FROST, 0.955, 0.048),
    (0.24, STAR_VEIN,    0.985, 0.060),
    (0.16, STAR_CORE,    1.008, 0.074),
]:
    for i in range(16):
        def star_pt(k):
            a = tau * k / 16.0
            r = radius * (0.34 if k % 2 else (0.72 if k % 4 else 1.0))
            return (cos(a) * r, 0.08 + sin(a) * r, z)
        # Keep separate vertices on each facet to preserve the cut of the gem.
        body.add_smooth_mesh([(0.0, 0.08, z + depth), star_pt(i), star_pt(i + 1)],
                             [_linear(COLORS[tone])] * 3, [(tone / 16.0, 0.0)] * 3,
                             [(0, 1, 2)])
body.smooth_sphere((0.0, 0.08, 1.02), (0.095, 0.095, 0.065), STAR_CORE, segs=12, rings=8)

# Back dorsal ridge spines along torso
for j in range(5):
    t = j / 4.0
    p0 = lerp((0.0, 0.48, 0.24), (0.0, -0.26, -1.26), t)
    h_sp = 0.42 - 0.10 * t
    body.smooth_spike(
        [p0, add(p0, (0.0, h_sp * 0.55, -h_sp * 0.48)), add(p0, (0.0, h_sp, -h_sp * 1.15))],
        0.082 - 0.014 * t, tone_base=SCALE_MID, tone_tip=SILVER_FROST,
    )

# ==============================================================================
# 2. THROAT (ELEGANT S-CURVED NECK, GOLD VENTRAL LAMELLAE & DORSAL CREST)
# ==============================================================================
neck = Joint('Throat', (0.0, 0.30, 0.30), body)

# Mythic S-curve neck rising proudly and arcing forward to the skull
neck_pts = [
    (0.0, 0.14, 0.38),
    (0.0, 0.46, 0.51),
    (0.0, 0.82, 0.56),
    (0.0, 1.16, 0.76),
    (0.0, 1.43, 1.04),
    (0.0, 1.57, 1.39),
]
neck_radii = [
    (0.46, 0.44),
    (0.42, 0.40),
    (0.35, 0.34),
    (0.30, 0.30),
    (0.27, 0.27),
    (0.22, 0.23),
]

def neck_shape(theta, u, rx, ry):
    # Sleek muscular neck: slight dorsal crest, broader ventral plate seat
    c, s = cos(theta), sin(theta)
    dorsal = 1.0 + 0.08 * max(0.0, -s) ** 3
    return rx * c * 0.96, ry * s * dorsal

def neck_tone(theta, u):
    return SILVER_SCALE if abs(cos(theta)) < 0.48 else SCALE_MID

def neck_color(theta, u, _ch):
    t = 0.25 + 0.60 * (1.0 - abs(cos(theta)))
    return _lerp_rgb(c_sm, c_sf, t * (0.55 + 0.45 * u))

neck.smooth_loft(
    neck_pts, neck_radii, SCALE_MID,
    sides=18, shape_fn=neck_shape, tone_fn=neck_tone, color_fn=neck_color, subdivide=3,
)

# 8 overlapping pearl-silver throat ventral scutes (matches CG dragon's pale gleaming throat)
neck_curve = _catmull(neck_pts, 4)
scute_count = 8
for j in range(scute_count):
    u0 = 0.06 + j * 0.110
    u1 = min(0.97, u0 + 0.155)
    idx0 = min(len(neck_curve) - 1, int(u0 * (len(neck_curve) - 1)))
    idx1 = min(len(neck_curve) - 1, int(u1 * (len(neck_curve) - 1)))
    p_bot = neck_curve[idx0]
    p_top = neck_curve[idx1]
    r_mid = _sample_scalar(neck_radii, (u0 + u1) * 0.5)[0]
    p_top_f = add(p_top, (0.0, -0.02, r_mid * 0.92))
    p_bot_f = add(p_bot, (0.0, -0.06, r_mid * 1.07))
    neck.curved_scute(
        p_top_f, p_bot_f,
        r_mid * 1.08, 0.052,
        GOLD if j % 2 == 0 else GOLD_BRIGHT,
        face=(0.0, -0.15, 0.98),
        trim_tone=None,
        arch=0.38,
    )

# Side layered starlight silver-blue neck scales
for j in range(6):
    u = 0.14 + j * 0.135
    idx = min(len(neck_curve) - 1, int(u * (len(neck_curve) - 1)))
    p = neck_curve[idx]
    r_mid = _sample_scalar(neck_radii, u)[0]
    for s in (-1, 1):
        for k in range(2):
            ang = 0.55 + 0.45 * k
            p_a = add(p, (s * r_mid * sin(ang), 0.12, r_mid * cos(ang) * 0.72 - 0.14 * k))
            p_b = add(p, (s * (r_mid * sin(ang) + 0.07), -0.14, r_mid * cos(ang) * 0.50 - 0.24 * k))
            neck.curved_scute(
                p_a, p_b, 0.115, 0.036,
                SCALE_MID if k == 0 else SCALE_DARK,
                face=(s * (0.82 + 0.14 * k), 0.12, 0.48 - 0.52 * k),
                arch=0.14,
            )

# Swept dorsal crest spines down the back of the neck (aligned with portrait & myth CG)
for j in range(7):
    u = 0.12 + j * 0.128
    idx = min(len(neck_curve) - 1, int(u * (len(neck_curve) - 1)))
    p = neck_curve[idx]
    r_mid = _sample_scalar(neck_radii, u)[0]
    root_p = add(p, (0.0, 0.02, -r_mid * 0.82))
    length = 0.39 + 0.10 * sin(u * pi)
    neck.smooth_spike(
        [
            root_p,
            add(root_p, (0.0, length * 0.25, -length * 0.58)),
            add(root_p, (0.0, length * 0.52, -length * 1.18)),
        ],
        0.107 - 0.021 * abs(u - 0.5),
        tone_base=SCALE_DARK, tone_tip=SILVER_FROST,
    )

# ==============================================================================
# 3. CROWN (REGAL ANGULAR DRAGON SKULL, NASAL HORN, ANNULATED CROWN HORNS)
# ==============================================================================
head = Joint('Crown', (0.0, 1.57, 0.672), neck)

# Lean, noble, elongated dragon cranium & tapered muzzle (replaces stubby boxy snout)
skull_pts = [
    (0.0, 1.72, 0.52),   # occiput
    (0.0, 1.80, 0.78),   # cranium crown
    (0.0, 1.78, 1.05),   # brow bridge
    (0.0, 1.67, 1.34),   # mid snout
    (0.0, 1.60, 1.62),   # upper snout
    (0.0, 1.57, 1.86),   # nose bridge
    (0.0, 1.51, 1.98),   # beaked snout tip
]
skull_radii = [
    (0.22, 0.21),
    (0.39, 0.32),
    (0.37, 0.28),
    (0.27, 0.18),
    (0.19, 0.14),
    (0.14, 0.115),
    (0.065, 0.055),
]

def skull_shape(theta, u, rx, ry):
    # Chiseled reptilian skull: flat strong brow ridge, narrow nasal bridge, flat upper palate
    c, s = cos(theta), sin(theta)
    # In this loft along +Z with guide=(1,0,0), minor is roughly -Y or +Y; check sign:
    # t ≈ (0,0,1), g = (1,0,0) -> minor = cross(t, g) = (0, 1, 0) (+Y!)
    if s > 0.0:
        # Sharp dorsal nasal bridge ridge along snout
        pinch = 1.0 - 0.22 * (s ** 2) * min(1.0, u * 1.4)
        crest = 1.0 + 0.14 * (s ** 4)
        return rx * c * pinch, ry * s * crest
    else:
        # Flat tucked upper palate for clean jaw articulation
        return rx * c * 0.94, ry * s * 0.72

def skull_tone(theta, u):
    s = sin(theta)
    if s < -0.65 and u > 0.35:
        return UNDER_DARK
    if s > 0.45:
        return SILVER_SCALE
    return SCALE_MID

def skull_color(theta, u, _ch):
    s = sin(theta)
    if s < -0.65 and u > 0.35:
        return _linear(COLORS[UNDER_DARK])
    t = max(0.0, s)
    return _lerp_rgb(c_sm, c_sf, t * 0.78 + u * 0.15)

head.smooth_loft(
    skull_pts, skull_radii, SCALE_MID,
    sides=18, shape_fn=skull_shape, tone_fn=skull_tone, color_fn=skull_color, subdivide=3,
)

# Sculpted layered nasal bridge ridge & portrait's signature upward nasal horn!
head.curved_scute(
    (0.0, 2.04, 0.96), (0.0, 1.78, 1.46),
    0.115, 0.055, SCALE_MID, face=(0.0, 0.92, 0.38), trim_tone=SILVER_SCALE, arch=0.22,
)
head.curved_scute(
    (0.0, 1.82, 1.40), (0.0, 1.66, 1.82),
    0.088, 0.045, SCALE_DARK, face=(0.0, 0.94, 0.34), trim_tone=BRONZE, arch=0.20,
)
# Portrait nasal tip horn (curved golden-ivory blade on nose tip)
head.smooth_horn(
    [(0.0, 1.64, 1.78), (0.0, 1.75, 1.89), (0.0, 1.88, 1.94)],
    0.056, tip_r=0.004, sides=10, rings=4, ridge_amp=0.05,
    root_tone=BRONZE, body_tone=GOLD, tip_tone=IVORY_GOLD, subdivide=3,
)
# Beaked upper snout tip hook
head.smooth_loft(
    [(0.0, 1.56, 1.88), (0.0, 1.51, 1.98), (0.0, 1.43, 1.99)],
    [(0.068, 0.052), (0.048, 0.040), (0.010, 0.010)], SCALE_MID, sides=10,
)
# Central golden crown crest spines between the brow ridges (portrait detail!)
for j, (y0, z0, h0) in enumerate([
    (2.05, 1.12, 0.16),
    (2.09, 0.92, 0.24),
    (2.05, 0.72, 0.28),
]):
    head.smooth_spike(
        [(0.0, y0, z0), (0.0, y0 + h0 * 0.68, z0 - h0 * 0.42), (0.0, y0 + h0, z0 - h0 * 0.92)],
        0.042 + 0.008 * j, tone_base=BRONZE, tone_tip=GOLD_BRIGHT, sides=8,
    )
# Subtle glowing forehead astral gem
head.smooth_sphere((0.0, 2.02, 1.19), (0.036, 0.048, 0.036), STAR_CORE, segs=10, rings=8)

# Inner roof of mouth with faint star-breath cyan luminescence (portrait blue-glowing maw)
head.smooth_loft(
    [(0.0, 1.56, 1.06), (0.0, 1.52, 1.44), (0.0, 1.51, 1.78)],
    [(0.16, 0.035), (0.13, 0.025), (0.075, 0.015)], STAR_VEIN, sides=10,
)

# ==============================================================================
# 4. JAW (LEAN ANGULAR LOWER JAW, CHIN SPIKES & LUMINOUS BREATH TONGUE)
# ==============================================================================
jaw = Joint('Jaw', (0.0, 1.51, 0.914), head)

jaw_pts = [
    (0.0, 1.48, 0.90),
    (0.0, 1.38, 1.24),
    (0.0, 1.37, 1.60),
    (0.0, 1.42, 1.88),
]
jaw_radii = [
    (0.24, 0.115),
    (0.19, 0.088),
    (0.145, 0.068),
    (0.072, 0.044),
]
jaw.smooth_loft(jaw_pts, jaw_radii, SCALE_MID, sides=14, subdivide=3)

# Luminous ice-cyan tongue / inner breath throat (visible when roaring & exhaling)
jaw.smooth_loft(
    [(0.0, 1.44, 1.06), (0.0, 1.43, 1.42), (0.0, 1.44, 1.72)],
    [(0.15, 0.042), (0.11, 0.032), (0.052, 0.018)], STAR_VEIN, sides=10, subdivide=2,
)
# Chin golden armored keel & portrait chin spikes!
jaw.curved_scute(
    (0.0, 1.36, 1.82), (0.0, 1.27, 1.22),
    0.11, 0.042, GOLD, face=(0.0, -0.94, 0.34), arch=0.22,
)
for j, (y0, z0, dy, dz, r0) in enumerate([
    (1.36, 1.82, -0.14, 0.04, 0.034),
    (1.33, 1.62, -0.15, -0.04, 0.036),
    (1.32, 1.40, -0.13, -0.07, 0.032),
]):
    jaw.smooth_spike(
        [(0.0, y0, z0), (0.0, y0 + dy * 0.55, z0 + dz * 0.5), (0.0, y0 + dy, z0 + dz)],
        r0, tone_base=BRONZE, tone_tip=GOLD_BRIGHT, sides=8,
    )

# Bilateral facial anatomy: fierce hooded eyes, cheekbones, nostrils, fangs, & regal horns
for s in (-1, 1):
    def h(x, y, z):
        return (s * x, y, z)

    # Deep, angled orbital mask tapers toward the beak. The lower rim
    # separates the eye from the cheek armour at tactical camera scale.
    head.smooth_loft(
        [h(0.31,1.86,0.75), h(0.365,1.86,1.04), h(0.325,1.81,1.21),
         h(0.244,1.755,1.40), h(0.151,1.685,1.65)],
        [(0.036,0.075),(0.049,0.116),(0.053,0.090),(0.031,0.043),(0.014,0.019)],
        OBSIDIAN, sides=10, subdivide=2,
    )
    for k in range(3):
        root = h(0.345-0.018*k,1.78+0.075*k,1.002-0.047*k)
        head.smooth_spike(
            [root,add(root,h(0.09,0.037,-0.22)),add(root,h(0.18,0.10+0.025*k,-0.58))],
            0.115, tone_base=SCALE_DARK, tone_tip=SILVER_SCALE, sides=8,
        )
    # Heavy sculpted overhanging brow ridge (raised slightly so fiery golden eye gleams clearly)
    head.smooth_loft(
        [h(0.36, 2.015, 0.78), h(0.355, 1.965, 1.06), h(0.285, 1.90, 1.28), h(0.18, 1.805, 1.44)],
        [(0.066, 0.052), (0.074, 0.060), (0.060, 0.048), (0.030, 0.026)],
        SCALE_MID, sides=12, subdivide=3,
    )
    # Small gold brow-crest thorns along upper orbital ridge (portrait detail)
    for k, (bx, by, bz) in enumerate([(0.34, 2.01, 1.02), (0.31, 1.98, 1.16)]):
        head.smooth_spike(
            [h(bx, by, bz), h(bx + 0.055, by + 0.065, bz - 0.08), h(bx + 0.10, by + 0.12, bz - 0.15)],
            0.034 - 0.005 * k, tone_base=BRONZE, tone_tip=GOLD_BRIGHT, sides=7,
        )
    # Dark orbital recess
    head.smooth_sphere(h(0.336, 1.833, 1.135), (0.081, 0.079, 0.136), PUPIL, segs=12, rings=8)
    # Fierce almond-shaped incandescent golden eye (crisp & visible at both close-up and tactics range)
    head.smooth_loft(
        [h(0.408, 1.878, 1.012), h(0.395, 1.835, 1.157), h(0.292, 1.786, 1.320)],
        [(0.015, 0.022), (0.046, 0.056), (0.012, 0.018)],
        EYE_GLOW, sides=12, subdivide=2,
    )
    # Vertical dark slit pupil + bright fiery center gleam
    head.smooth_sphere(h(0.443, 1.836, 1.150), (0.014, 0.048, 0.019), PUPIL, segs=8, rings=6)
    head.smooth_sphere(h(0.454, 1.853, 1.169), (0.009, 0.013, 0.011), STAR_CORE, segs=8, rings=6)

    # Lower cheekbone ridge framing the eye cleanly
    head.smooth_loft(
        [h(0.24, 1.72, 1.36), h(0.38, 1.73, 1.12), h(0.42, 1.70, 0.80)],
        [(0.038, 0.036), (0.062, 0.052), (0.070, 0.058)],
        SCALE_DARK, sides=10, subdivide=2,
    )

    # Sculpted nostril wing & flared ridge near snout tip
    head.smooth_sphere(h(0.115, 1.615, 1.805), (0.036, 0.028, 0.046), PUPIL, segs=8, rings=6)
    head.smooth_loft(
        [h(0.142, 1.635, 1.725), h(0.140, 1.658, 1.812), h(0.092, 1.615, 1.895)],
        [0.016, 0.026, 0.012], SCALE_MID, sides=8,
    )

    # Upper lip scale rim & sharp curved fangs
    head.smooth_loft(
        [h(0.24, 1.56, 1.18), h(0.195, 1.52, 1.52), h(0.145, 1.51, 1.78), h(0.055, 1.52, 1.92)],
        [0.032, 0.030, 0.024, 0.012], SCALE_MID, sides=8, subdivide=2,
    )
    # Prominent curved upper canine fang
    head.smooth_horn(
        [h(0.142, 1.518, 1.72), h(0.138, 1.445, 1.735), h(0.126, 1.365, 1.70)],
        0.028, tip_r=0.002, sides=8, rings=1, ridge_amp=0.0,
        root_tone=BRONZE, body_tone=IVORY_GOLD, tip_tone=IVORY_GOLD, subdivide=2,
    )
    # Natural varied upper & lower fangs (no picket-fence zipper look)
    for i, (z_off, x_w, len_u, len_l) in enumerate([
        (1.22, 0.195, 0.052, 0.040),
        (1.36, 0.180, 0.072, 0.050),
        (1.50, 0.162, 0.048, 0.038),
        (1.63, 0.146, 0.062, 0.044),
        (1.80, 0.118, 0.055, 0.036),
    ]):
        head.smooth_loft(
            [h(x_w, 1.535, z_off), h(x_w, 1.535 - len_u * 0.5, z_off + 0.004), h(x_w * 0.95, 1.535 - len_u, z_off - 0.010)],
            [0.019, 0.012, 0.002], IVORY_GOLD, sides=6,
        )
        jaw.smooth_loft(
            [h(x_w * 0.90, 1.402, z_off - 0.035), h(x_w * 0.88, 1.402 + len_l, z_off - 0.025)],
            [0.015, 0.002], IVORY_GOLD, sides=6,
        )

    # --- REGAL ANNULATED CROWN HORNS (thick sculptural rings, balanced mythic proportion!) ---
    # Primary grand crown horn: robust ringed base -> sweeps back/out -> proud upward curl!
    head.smooth_horn(
        [
            h(0.20, 1.98, 0.86),
            h(0.32, 2.12, 0.49),
            h(0.47, 2.26, 0.04),
            h(0.59, 2.43, -0.39),
            h(0.63, 2.69, -0.69),
        ],
        base_r=0.165, tip_r=0.005, sides=13, rings=7, ridge_amp=0.165,
        root_tone=BRONZE, body_tone=GOLD, tip_tone=IVORY_GOLD, subdivide=7,
    )
    # Secondary temple crown horn: sweeps cleanly below & behind primary horn with upward tip
    head.smooth_horn(
        [
            h(0.29, 1.82, 0.80),
            h(0.48, 1.92, 0.40),
            h(0.68, 1.99, -0.02),
            h(0.84, 2.08, -0.34),
            h(0.96, 2.23, -0.58),
        ],
        base_r=0.122, tip_r=0.005, sides=10, rings=6, ridge_amp=0.115,
        root_tone=BRONZE, body_tone=GOLD, tip_tone=IVORY_GOLD, subdivide=7,
    )

# ==============================================================================
# 5. BILATERAL ARTICULATED PARTS: FRILL (CHEEK HORNS), BARBEL (JAW SPURS),
#    LIMBS (ARMS/HOCKS), & GRAND MYTHIC STARLIGHT WINGS (SPAR/SAIL)
# ==============================================================================
for side, suffix in ((-1, 'L'), (1, 'R')):
    def v(x, y, z):
        return (side * x, y, z)

    # --- FrillL / FrillR: Thick swept-back curved cheek horns (matches portrait cheek crest!) ---
    ear = v(0.30, 1.66, 0.74)
    frill = Joint('Frill' + suffix, ear, head)
    cheek_specs = [
        # (ctrl1, tip_pos, base_r, tone_root, tone_tip)
        (v(0.50, 1.68, 0.44), v(0.74, 1.74, 0.04), 0.082, BRONZE, GOLD_BRIGHT),
        (v(0.48, 1.54, 0.50), v(0.68, 1.50, 0.14), 0.068, BRONZE, GOLD),
        (v(0.42, 1.44, 0.58), v(0.56, 1.32, 0.28), 0.056, SCALE_MID, SILVER_FROST),
    ]
    for mid_p, tip_p, br, tr, tt in cheek_specs:
        frill.smooth_horn(
            [ear, mid_p, tip_p],
            base_r=br, tip_r=0.004, sides=12, rings=6, ridge_amp=0.085,
            root_tone=tr, body_tone=GOLD if tr == BRONZE else SCALE_MID, tip_tone=tt, subdivide=3,
        )

    # --- BarbelL / BarbelR: Rear-jaw gilded spurs (replaces stiff wire whiskers!) ---
    jaw_root = v(0.23, 1.44, 0.96)
    barb = Joint('Barbel' + suffix, jaw_root, head)
    barb.smooth_horn(
        [jaw_root, v(0.36, 1.38, 0.78), v(0.46, 1.30, 0.54)],
        base_r=0.042, tip_r=0.003, sides=8, rings=4, ridge_amp=0.04,
        root_tone=BRONZE, body_tone=GOLD, tip_tone=IVORY_GOLD, subdivide=2,
    )
    barb.smooth_spike(
        [add(jaw_root, v(0.0, -0.03, 0.12)), v(0.31, 1.35, 0.96), v(0.38, 1.26, 0.76)],
        0.028, tone_base=BRONZE, tone_tip=GOLD_BRIGHT, sides=7,
    )

    # --- ArmL/R & HockL/R: Sculpted muscular limbs, gilded vambraces & hooked claws ---
    for hind in (False, True):
        root = v(0.38, -0.36, -0.82) if hind else v(0.56, 0.04, 0.44)
        limb = Joint(('Hock' if hind else 'Arm') + suffix, root, body)
        elbow = v(0.84, -0.88, -0.52) if hind else v(0.85, -0.43, 0.32)
        wrist = v(0.76, -1.42, -1.04) if hind else v(0.91, -0.70, 1.06)
        hand = v(0.94, -1.76, -0.74) if hind else v(0.96, -0.86, 1.32)

        limb.smooth_loft(
            [root, lerp(root, elbow, 0.48), elbow, lerp(elbow, wrist, 0.48), wrist, hand],
            [
                (0.30, 0.28),
                (0.34, 0.30) if hind else (0.27, 0.25),
                (0.18, 0.17),
                (0.21, 0.19),
                (0.13, 0.12),
                (0.16, 0.12),
            ],
            SCALE_MID, sides=14, subdivide=3,
            tone_fn=lambda th, u: SILVER_SCALE if sin(th) > 0.35 else SCALE_MID,
        )
        # Organic overlapping silver-scale ridge along forearm/hock (replaces heavy gold cuffs)
        for j_sc in range(3):
            p_sc = lerp(elbow, wrist, 0.22 + j_sc * 0.24)
            q_sc = lerp(elbow, wrist, 0.42 + j_sc * 0.24)
            limb.curved_scute(
                add(p_sc, v(0.02, 0.08, 0.10)),
                add(q_sc, v(0.04, -0.02, 0.12)),
                0.12, 0.032, SILVER_SCALE if j_sc % 2 == 0 else SILVER_FROST,
                face=v(0.45, 0.45, 0.76), arch=0.20,
            )
        # Sharp elbow / hock spur
        limb.smooth_horn(
            [elbow, add(elbow, v(0.18, 0.10, -0.10)), add(elbow, v(0.34, 0.24, -0.24))],
            0.082, tip_r=0.004, sides=10, rings=3, ridge_amp=0.04,
            root_tone=SCALE_MID, body_tone=SILVER_SCALE, tip_tone=IVORY_GOLD, subdivide=2,
        )
        # Muscular palm & 4 hooked dragon talons
        limb.smooth_sphere(hand, (0.20, 0.12, 0.21), SCALE_MID, segs=12, rings=8)
        for j in range(-1, 3):
            a = add(hand, v((j - 0.55) * 0.088, 0.0, 0.055))
            b = add(hand, v((j - 0.55) * 0.175, -0.055, 0.26 - abs(j - 0.4) * 0.055))
            c = add(hand, v((j - 0.55) * 0.188, -0.20, 0.31))
            tip = add(hand, v((j - 0.55) * 0.165, -0.305, 0.21))
            limb.smooth_horn(
                [a, b, c, tip],
                base_r=0.064, tip_r=0.003, sides=8, rings=2, ridge_amp=0.02,
                root_tone=SCALE_DARK, body_tone=BRONZE, tip_tone=IVORY_GOLD, subdivide=2,
            )

    # --- SparL / SparR: Grand wing humerus & forearm (swept mythic silver dragon arch) ---
    shoulder = v(0.44, 0.34, -0.16)
    elbow = v(1.43, 0.83, -0.50)
    wrist = v(1.94, 2.24, -0.17)
    spar = Joint('Spar' + suffix, shoulder, body)

    spar.smooth_loft(
        [shoulder, lerp(shoulder, elbow, 0.52), elbow, lerp(elbow, wrist, 0.52), wrist],
        [(0.24, 0.21), (0.20, 0.18), (0.17, 0.16), (0.155, 0.145), (0.21, 0.19)],
        SCALE_MID, sides=14, subdivide=3,
    )
    # Leading-edge frosted silver wing-bone ridge
    spar.smooth_loft(
        [add(p, (0.0, 0.06, 0.13)) for p in (shoulder, elbow, wrist)],
        [0.042, 0.054, 0.044], SILVER_FROST, sides=10, subdivide=3,
    )
    # Wing-arm dorsal spines
    for i in range(3):
        p = lerp(elbow, wrist, 0.28 + i * 0.26)
        spar.smooth_horn(
            [p, add(p, v(-0.14, 0.18, -0.02)), add(p, v(-0.20, 0.34, -0.06))],
            0.068 - 0.008 * i, tip_r=0.004, sides=8, rings=3, ridge_amp=0.04,
            root_tone=SCALE_MID, body_tone=SILVER_SCALE, tip_tone=IVORY_GOLD, subdivide=2,
        )

    # --- SailL / SailR: Sweeping grand mythic wings & iridescent pearlescent membrane ---
    fan = Joint('Sail' + suffix, wrist, spar)
    fan.smooth_sphere(wrist, (0.22, 0.21, 0.20), SILVER_SCALE, segs=12, rings=8)

    # Swept curved silver-ivory wing-thumb claw at wrist apex
    fan.smooth_horn(
        [
            wrist,
            add(wrist, v(-0.10, 0.34, 0.12)),
            add(wrist, v(-0.04, 0.68, 0.10)),
            add(wrist, v(0.10, 0.84, 0.02)),
        ],
        base_r=0.112, tip_r=0.004, sides=12, rings=6, ridge_amp=0.055,
        root_tone=BRONZE, body_tone=GOLD, tip_tone=IVORY_GOLD, subdivide=3,
    )
    # Subtle starlight prism node at wrist knuckle
    fan.smooth_sphere(add(wrist, v(0.03, 0.02, 0.18)), (0.09, 0.11, 0.055), SILVER_FROST, segs=10, rings=8)
    fan.smooth_sphere(add(wrist, v(0.03, 0.02, 0.21)), (0.055, 0.075, 0.042), STAR_CORE, segs=10, rings=8)

    # 6 sweeping wing-finger digits matching the wide dramatic span of the opening myth dragons
    tips = [
        v(4.84,  3.70, -1.46),
        v(5.12,  1.39, -1.55),
        v(4.42, -0.20, -1.84),
        v(3.05, -0.98, -1.95),
        v(1.98, -0.68, -1.52),
        v(0.64, -0.06, -0.74),
    ]
    mids = [
        v(3.84, 3.00, -0.56),
        v(4.24, 2.42, -0.82),
        v(3.90, 1.20, -0.96),
        v(3.02, 0.66, -0.98),
        v(2.04, 0.58, -0.90),
        elbow,
    ]

    def ray(j, t):
        return _bezier(wrist, mids[j], tips[j], t)

    for j in range(len(tips)):
        # Smooth, tapered starlight silver wing phalanges
        pts_j = [ray(j, i / 12.0) for i in range(13)]
        r_start = 0.124 if j == 0 else 0.092
        radii_j = [r_start * (1.0 - 0.76 * (i / 12.0)) for i in range(13)]
        fan.smooth_loft(pts_j, radii_j, SCALE_DARK, sides=10)

        # Delicate bright frosted-silver ridge highlight along each wing finger
        ridge_pts = [add(ray(j, i / 12.0), (0.0, 0.015, 0.088 - 0.065 * i / 12.0)) for i in range(13)]
        fan.smooth_loft(
            ridge_pts,
            [0.022 if j == 0 else 0.014] * 13,
            SILVER_FROST if j == 0 else SILVER_SCALE,
            sides=6,
        )

        # Delicate dorsal barbs along primary leading wing bone
        if j == 0:
            for n_sp in range(2):
                t_sp = 0.16 + n_sp * 0.18
                a_sp = ray(0, t_sp)
                fan.smooth_horn(
                    [a_sp, add(a_sp, v(0.05, 0.18, 0.02)), add(a_sp, v(0.15, 0.30 - 0.02 * n_sp, -0.02))],
                    base_r=0.062 - 0.006 * n_sp, tip_r=0.003, sides=8, rings=3, ridge_amp=0.03,
                    root_tone=SCALE_MID, body_tone=SILVER_SCALE, tip_tone=IVORY_GOLD, subdivide=2,
                )

        if j == len(tips) - 1:
            continue

        # Sharp curved talon at wing finger tip
        fan.smooth_horn(
            [ray(j, 0.90), tips[j], add(tips[j], v(0.14, -0.26, -0.08))],
            base_r=0.056, tip_r=0.003, sides=8, rings=2, ridge_amp=0.0,
            root_tone=SCALE_MID, body_tone=GOLD, tip_tone=IVORY_GOLD, subdivide=2,
        )

        # High-resolution smooth wing membrane between adjacent wing fingers
        # (replaces flat-shaded chunky triangles with silky smooth cosmic star-curtain!)
        NU = 10
        NT = 14
        m_verts = []
        m_cols = []
        m_uvs = []
        m_tris = []
        c_mem = _linear(COLORS[WING_MEMB])
        c_edge = _linear(COLORS[SILVER_FROST])

        def sail_pt(u, t):
            w = sin(u * pi)
            p = lerp(ray(j, t), ray(j + 1, t), u)
            # Graceful catenary scallop inward along trailing edge
            bend = scale(norm(sub(wrist, p)), (0.51 if j < 3 else 0.34) * (t ** 4.2) * w)
            billow = (0.0, 0.0, -0.23 * w * sin(t * pi))
            return add(p, add(bend, billow))

        for ti in range(NT + 1):
            t = ti / float(NT)
            for ui in range(NU + 1):
                u = ui / float(NU)
                pos = sail_pt(u, t)
                m_verts.append(pos)
                # Subtle luminosity gradient towards trailing membrane edge
                edge_tint = (t ** 2.2) * 0.22
                m_cols.append(_lerp_rgb(c_mem, c_edge, edge_tint))
                m_uvs.append(((WING_MEMB + (u - 0.5) * 0.80) / 16.0, t))

        stride = NU + 1
        for ti in range(NT):
            for ui in range(NU):
                a = ti * stride + ui
                b = a + 1
                c = a + stride
                d = c + 1
                if side > 0:
                    m_tris.append((a, b, c))
                    m_tris.append((c, b, d))
                else:
                    m_tris.append((a, c, b))
                    m_tris.append((c, d, b))

        fan.add_smooth_mesh(m_verts, m_cols, m_uvs, m_tris)

        # Delicate starlight trailing rim cord along wing edge
        edge_pts = [m_verts[NT * stride + ui] for ui in range(NU + 1)]
        fan.smooth_loft(edge_pts, [0.021] * (NU + 1), SILVER_FROST, sides=6,
                        uv_y_fn=lambda theta, u: sin(pi * u))

# ==============================================================================
# 6. TAIL (3 SEAMLESS ARTICULATED SEGMENTS + MYTHIC BLADE TAIL FIN)
# ==============================================================================
base = body
tail_path = [
    ( 0.00, -0.54, -1.45),
    (-0.42, -0.76, -1.96),
    (-1.14, -0.96, -2.28),
    (-1.92, -1.14, -2.22),
    (-2.48, -1.26, -1.76),
    (-2.54, -1.42, -0.90),
    (-2.08, -1.56, -0.28),
    (-1.42, -1.54,  0.18),
]

for j in range(3):
    pts = tail_path[2 * j : 2 * j + 4]
    seg = Joint('Tail' + str(j), pts[0], base)
    thick = 0.31 - 0.072 * j
    seg.smooth_loft(
        pts,
        [thick, thick - 0.036, thick - 0.076, max(0.045, thick - 0.125)],
        SCALE_MID, sides=14, subdivide=3,
        tone_fn=lambda th, _u: SILVER_SCALE if sin(th) > 0.35 else SCALE_MID,
    )
    # Swept dorsal ridge spines along each tail segment
    tcurve = _catmull(pts, 3)
    for i in range(4):
        idx = min(len(tcurve) - 2, int(((i + 0.5) / 4.0) * (len(tcurve) - 1)))
        a = tcurve[idx]
        tang = norm(sub(tcurve[idx + 1], tcurve[max(0, idx - 1)]))
        h_s = thick * 0.85 + 0.16 - 0.03 * j
        b = add(a, (-tang[0] * h_s * 0.45, h_s, -tang[2] * h_s * 0.45))
        seg.smooth_spike(
            [a, lerp(a, b, 0.55), b],
            thick * 0.28,
            tone_base=SCALE_MID if i % 2 == 0 else BRONZE,
            tone_tip=SILVER_FROST if i % 2 == 0 else GOLD,
            sides=7,
        )
    base = seg

# Sleek forked starlight tail fin blade (matches opening myth dragons' elegant tail blade)
tail_end = tail_path[-1]
tail_prev = tail_path[-2]
tail_dir = norm(sub(tail_end, tail_prev))
for sign in (-1, 1):
    fin_root = lerp(tail_prev, tail_end, 0.55)
    fin_mid = add(tail_end, (tail_dir[0] * 0.22, sign * 0.20, tail_dir[2] * 0.22))
    fin_tip = add(tail_end, (tail_dir[0] * 0.62, sign * 0.28, tail_dir[2] * 0.62))
    base.smooth_spike(
        [fin_root, fin_mid, fin_tip],
        0.095, tone_base=FRILL_MEMB, tone_tip=SILVER_FROST, sides=8, flat_ratio=0.35,
    )
base.smooth_horn(
    [tail_end, add(tail_end, scale(tail_dir, 0.36)), add(tail_end, scale(tail_dir, 0.72))],
    base_r=0.072, tip_r=0.003, sides=10, rings=4, ridge_amp=0.04,
    root_tone=GOLD, body_tone=STAR_VEIN, tip_tone=STAR_CORE, subdivide=2,
)


# Forward neck carriage in the prologue. Geometry is already relative
# to each joint, so this offset leaves the mouth socket and jaw axis intact.
for part in joints:
    if part.name in ("Crown", "Jaw", "BarbelL", "BarbelR", "FrillL", "FrillR"):
        part.pivot = add(part.pivot, (0.0, -0.12, 0.54))


def export(target):
    write_glb(target, joints, "SplatBlade Valhara")


if __name__ == '__main__':
    export(Path(__file__).resolve().parents[1] / 'splatblade_godot/assets/props/valhara.glb')
