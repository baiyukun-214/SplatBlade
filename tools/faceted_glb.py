"""Sculpted smooth/creased rigid parts with local pivots and linear vertex colours for Godot."""
import json
import math
import struct
from collections import defaultdict
from math import cos, pi, sin, tau


def add(a, b):
    return tuple(x + y for x, y in zip(a, b))


def sub(a, b):
    return tuple(x - y for x, y in zip(a, b))


def scale(a, k):
    return tuple(x * k for x in a)


def lerp(a, b, t):
    return add(a, scale(sub(b, a), t))


def dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def norm(a):
    return scale(a, 1.0 / max(1e-9, math.sqrt(dot(a, a))))


def cross(a, b):
    x, y, z = a
    i, j, k = b
    return y * k - z * j, z * i - x * k, x * j - y * i


def linear(s):
    return tuple((v / 255.0) ** 2.2 for v in bytes.fromhex(s))


def _catmull(p0, p1, p2, p3, t):
    t2 = t * t
    t3 = t2 * t
    out = []
    for a, b, c, d in zip(p0, p1, p2, p3):
        v = 0.5 * ((2.0 * b) + (-a + c) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t2 + (-a + 3.0 * b - 3.0 * c + d) * t3)
        out.append(v)
    return tuple(out)


class Joint:
    def __init__(self, palette, pieces, name, pivot, parent):
        self.name = name
        self.pivot = pivot
        self.parent = parent
        self.positions = []
        self.colors = []
        self.normals = []
        self.uv = []
        self.indices = []
        self._raw_tris = []  # list of (a, b, c, tone, weights, smooth_group)
        self._next_group = 1
        self.palette = palette
        pieces.append(self)

    def _new_group(self):
        g = self._next_group
        self._next_group += 1
        return g

    def tri(self, a, b, c, tone, weights=(0.0, 0.0, 0.0), smooth_group=0):
        fn = cross(sub(b, a), sub(c, a))
        area2 = math.sqrt(dot(fn, fn))
        if area2 < 1e-8:
            return
        self._raw_tris.append((a, b, c, tone, weights, smooth_group, fn, scale(fn, 1.0 / area2)))

    def finalize(self, smooth_deg=54.0):
        """Bake angle-threshold area-weighted smooth normals so curved surfaces look sculpted
        while crisp armor bevels retain sharp highlights."""
        self.positions.clear()
        self.colors.clear()
        self.normals.clear()
        self.uv.clear()
        self.indices.clear()
        cos_thresh = math.cos(math.radians(smooth_deg))

        def qpos(p):
            return (round(p[0], 4), round(p[1], 4), round(p[2], 4))

        # Gather face normals at each quantized (pos, group)
        buckets = defaultdict(list)
        for idx, (_, _, _, tone, _, grp, fn_area, fn_unit) in enumerate(self._raw_tris):
            a, b, c = self._raw_tris[idx][0], self._raw_tris[idx][1], self._raw_tris[idx][2]
            for p in (a, b, c):
                buckets[(qpos(p), grp)].append((fn_area, fn_unit, tone))

        verts = {}
        for a, b, c, tone, weights, grp, fn_area, fn_unit in self._raw_tris:
            col = linear(self.palette[tone])
            for p, w in zip((a, b, c), weights):
                qp = qpos(p)
                if grp == 0:
                    # Cloth/free tris also smooth within group 0 when angle < smooth_deg
                    acc = [0.0, 0.0, 0.0]
                    for fa, fu, _t in buckets[(qp, 0)]:
                        if dot(fu, fn_unit) >= cos_thresh:
                            acc[0] += fa[0]
                            acc[1] += fa[1]
                            acc[2] += fa[2]
                    n = norm(tuple(acc)) if (acc[0] * acc[0] + acc[1] * acc[1] + acc[2] * acc[2]) > 1e-12 else fn_unit
                else:
                    acc = [0.0, 0.0, 0.0]
                    for fa, fu, _t in buckets[(qp, grp)]:
                        if dot(fu, fn_unit) >= cos_thresh:
                            acc[0] += fa[0]
                            acc[1] += fa[1]
                            acc[2] += fa[2]
                    n = norm(tuple(acc)) if (acc[0] * acc[0] + acc[1] * acc[1] + acc[2] * acc[2]) > 1e-12 else fn_unit
                key = (qp, tone, (round(n[0], 3), round(n[1], 3), round(n[2], 3)), round(w, 4))
                vid = verts.get(key)
                if vid is None:
                    vid = len(self.positions)
                    verts[key] = vid
                    self.positions.append(sub(p, self.pivot))
                    self.colors.append(col)
                    self.normals.append(n)
                    self.uv.append((tone / 16.0, w))
                self.indices.append(vid)

    def tube(self, points, radii, tone, sides=10, guide=(1, 0, 0), subdiv=2):
        """Smoothly subdivided curved tube with parallel-transported cross sections."""
        eff_sides = max(int(sides * 1.6), 12) if sides <= 14 else sides
        pts = list(points)
        rads = [r if isinstance(r, tuple) else (r, r) for r in radii]
        tones = [tone] * max(1, len(pts) - 1) if isinstance(tone, int) else list(tone)

        # Subdivide polyline with gentle Catmull-Rom smoothing when len >= 3
        if subdiv > 1 and len(pts) >= 3:
            new_pts = []
            new_rads = []
            new_tones = []
            n_seg = len(pts) - 1
            for s in range(n_seg):
                p0 = pts[max(0, s - 1)]
                p1 = pts[s]
                p2 = pts[s + 1]
                p3 = pts[min(n_seg, s + 2)]
                r1 = rads[s]
                r2 = rads[s + 1]
                t_val = tones[min(s, len(tones) - 1)]
                steps = subdiv if s < n_seg - 1 else subdiv
                for k in range(steps):
                    u = k / float(steps)
                    new_pts.append(_catmull(p0, p1, p2, p3, u))
                    new_rads.append((r1[0] + (r2[0] - r1[0]) * u, r1[1] + (r2[1] - r1[1]) * u))
                    new_tones.append(t_val)
            new_pts.append(pts[-1])
            new_rads.append(rads[-1])
            pts, rads, tones = new_pts, new_rads, new_tones

        grp = self._new_group()
        prev = None
        g_vec = guide
        for j, p in enumerate(pts):
            t = norm(sub(pts[min(len(pts) - 1, j + 1)], pts[max(0, j - 1)]))
            if abs(dot(g_vec, t)) > 0.985:
                g_vec = (0, 1, 0) if abs(t[1]) < 0.9 else (0, 0, 1)
            minor = norm(cross(t, g_vec))
            g_vec = norm(cross(minor, t))
            rx, ry = rads[j]
            ring = [
                add(p, add(scale(g_vec, rx * cos(tau * i / eff_sides)),
                           scale(minor, ry * sin(tau * i / eff_sides))))
                for i in range(eff_sides)
            ]
            mat = tones[min(max(0, j - 1), len(tones) - 1)]
            for i in range(eff_sides):
                a, b = ring[i - 1], ring[i]
                if prev is not None:
                    self.tri(prev[i - 1], prev[i], a, mat, smooth_group=grp)
                    self.tri(a, prev[i], b, mat, smooth_group=grp)
                else:
                    self.tri(p, b, a, mat, smooth_group=grp)
                if j == len(pts) - 1:
                    self.tri(p, a, b, mat, smooth_group=grp)
            prev = ring

    def stone(self, p, size, tone, sides=12):
        """Smooth sculpted ovoid/gemstone using 9-ring cosine latitude profile."""
        x, y, z = size
        eff_sides = max(int(sides * 1.8), 16)
        rings = 8
        pts = []
        rads = []
        for i in range(rings + 1):
            theta = -0.5 * pi + pi * (i / float(rings))
            cy = sin(theta)
            cr = max(0.06, cos(theta))
            pts.append(add(p, (0.0, cy * y, 0.0)))
            rads.append((x * cr, z * cr))
        if isinstance(tone, (list, tuple)):
            t_list = [tone[min(int((i / float(rings)) * len(tone)), len(tone) - 1)] for i in range(rings)]
        else:
            t_list = tone
        self.tube(pts, rads, t_list, eff_sides, subdiv=1)

    def plate(self, a, b, width, rise, tone, face=(0, 0, 1), trim=None):
        """Sculpted beveled armor plate / feather vane with curved contour and raised spine."""
        axis = sub(b, a)
        w_dir = norm(cross(face, axis))
        f_dir = norm(face)
        # 10-point sleek tapered almond/shield contour
        contour = [
            (0.00,  0.00),
            (0.14,  0.62),
            (0.34,  1.00),
            (0.58,  0.90),
            (0.80,  0.54),
            (1.00,  0.00),
            (0.80, -0.54),
            (0.58, -0.90),
            (0.34, -1.00),
            (0.14, -0.62),
        ]
        outer_ring = [add(lerp(a, b, u), scale(w_dir, width * s)) for u, s in contour]
        # Inner raised bevel crest gives crisp sculpted thickness and specular ridge
        inner_ring = [
            add(add(lerp(a, b, 0.08 + u * 0.80), scale(w_dir, width * s * 0.52)), scale(f_dir, rise * 0.72))
            for u, s in contour
        ]
        spine_top = add(lerp(a, b, 0.30), scale(f_dir, rise * 1.05))
        spine_mid = add(lerp(a, b, 0.56), scale(f_dir, rise * 0.92))
        back_ctr = add(lerp(a, b, 0.44), scale(f_dir, -rise * 0.24))

        grp_front = self._new_group()
        grp_back = self._new_group()
        n = len(outer_ring)
        for i in range(n):
            o0, o1 = outer_ring[i - 1], outer_ring[i]
            n0, n1 = inner_ring[i - 1], inner_ring[i]
            # Bevel rim between outer & inner ridge
            self.tri(o0, n0, n1, tone, smooth_group=grp_front)
            self.tri(o0, n1, o1, tone, smooth_group=grp_front)
            # Crown dome to dual-point sculpted spine
            apex = spine_top if i in (0, 1, 2, 8, 9) else spine_mid
            self.tri(apex, n1, n0, tone, smooth_group=grp_front)
            # Clean backing
            self.tri(back_ctr, o0, o1, tone, smooth_group=grp_back)
        # Stitch dual spine center cleanly
        self.tri(spine_top, inner_ring[2], spine_mid, tone, smooth_group=grp_front)
        self.tri(spine_top, spine_mid, inner_ring[8], tone, smooth_group=grp_front)

        if trim is not None:
            self.tube([outer_ring[2], outer_ring[3], outer_ring[4], outer_ring[5],
                       outer_ring[6], outer_ring[7], outer_ring[8]],
                      [0.015, 0.018, 0.020, 0.022, 0.020, 0.018, 0.015], trim, sides=8, subdiv=1)


def write_glb(target, joints, generator):
    for piece in joints:
        piece.finalize()

    doc = dict(
        asset=dict(version="2.0", generator=generator),
        scene=0,
        scenes=[dict(nodes=[0])],
        nodes=[],
        meshes=[],
        buffers=[],
        bufferViews=[],
        accessors=[],
        materials=[dict(name='Starlight', doubleSided=True)],
    )
    blob = bytearray()

    def stream(values, dims, integer=False):
        assert len(values) > 0
        fmt = '<' + str(dims) + ('I' if integer else 'f')
        data = b''.join(struct.pack(fmt, *v) for v in values)
        view = dict(buffer=0, byteOffset=len(blob), byteLength=len(data),
                    target=34963 if integer else 34962)
        doc['bufferViews'].append(view)
        blob.extend(data)
        access = dict(
            bufferView=len(doc['bufferViews']) - 1,
            count=len(values),
            componentType=5125 if integer else 5126,
            type='SCALAR' if integer else 'VEC' + str(dims),
        )
        if dims == 3:
            access.update(min=list(map(min, zip(*values))), max=list(map(max, zip(*values))))
        doc['accessors'].append(access)
        return len(doc['accessors']) - 1

    for j, piece in enumerate(joints):
        parent = piece.parent
        pivot = sub(piece.pivot, parent.pivot) if parent else piece.pivot
        node = dict(name=piece.name, translation=pivot, mesh=j)
        doc['nodes'].append(node)
        if parent:
            doc['nodes'][joints.index(parent)].setdefault('children', []).append(j)
        attrs = dict(
            POSITION=stream(piece.positions, 3),
            NORMAL=stream(piece.normals, 3),
            COLOR_0=stream(piece.colors, 3),
            TEXCOORD_0=stream(piece.uv, 2),
        )
        prim = dict(attributes=attrs, indices=stream([(i,) for i in piece.indices], 1, True), material=0)
        doc['meshes'].append(dict(name=piece.name, primitives=[prim]))
    doc['buffers'].append(dict(byteLength=len(blob)))
    payload = json.dumps(doc, separators=(',', ':')).encode()
    payload += b' ' * (-len(payload) % 4)
    target.write_bytes(
        struct.pack('<4sIII4s', b'glTF', 2, len(payload) + len(blob) + 28, len(payload), b'JSON')
        + payload
        + struct.pack('<I4s', len(blob), b'BIN\x00')
        + blob
    )
    print(target.name, len(joints), 'parts', sum(len(p.indices) // 3 for p in joints), 'triangles')
