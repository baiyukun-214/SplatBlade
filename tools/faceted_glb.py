"""Faceted rigid parts with local pivots and linear vertex colours for Godot."""
import json
import math
import struct
from math import cos, sin, tau


def add(a, b):
    return tuple(x+y for x, y in zip(a, b))


def sub(a, b):
    return tuple(x-y for x, y in zip(a, b))


def scale(a, k):
    return tuple(x*k for x in a)


def lerp(a, b, t):
    return add(a, scale(sub(b, a), t))


def dot(a, b):
    return sum(x*y for x, y in zip(a, b))


def norm(a):
    return scale(a, 1 / max(1e-9, math.sqrt(dot(a, a))))


def cross(a, b):
    x, y, z = a
    i, j, k = b
    return y*k-z*j, z*i-x*k, x*j-y*i


def linear(s):
    return tuple((v / 255.)**2.2 for v in bytes.fromhex(s))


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
        self.verts = {}
        self.palette = palette
        pieces.append(self)

    def tri(self, a, b, c, tone, weights=(0., 0., 0.)):
        n = norm(cross(sub(b, a), sub(c, a)))
        if dot(n, n) < .98:
            return
        for p, w in zip([a, b, c], weights):
            key = (p, tone, tuple(round(v, 3) for v in n), w)
            if key not in self.verts:
                self.verts[key] = len(self.positions)
                self.positions.append(sub(p, self.pivot))
                self.colors.append(linear(self.palette[tone]))
                self.normals.append(n)
                self.uv.append((tone/16, w))
            self.indices.append(self.verts[key])

    def tube(self, points, radii, tone, sides=8, guide=(1, 0, 0)):
        # Parallel transport the ring axes along the centreline.
        prev = None
        for j, p in enumerate(points):
            t = norm(sub(points[min(len(points)-1, j+1)], points[max(0, j-1)]))
            if abs(dot(guide, t)) > .985:
                guide = (0, 1, 0) if abs(t[1]) < .9 else (0, 0, 1)
            minor = norm(cross(t, guide))
            guide = norm(cross(minor, t))
            r = radii[j]
            x, y = r if isinstance(r, tuple) else (r, r)
            ring = [add(p, add(scale(guide, x*cos(tau*i/sides)),
                               scale(minor, y*sin(tau*i/sides)))) for i in range(sides)]
            mat = tone if isinstance(tone, int) else tone[max(0, j-1)]
            for i in range(sides):
                a, b = ring[i-1], ring[i]
                if prev:
                    self.tri(prev[i-1], prev[i], a, mat)
                    self.tri(a, prev[i], b, mat)
                else:
                    self.tri(p, b, a, mat)
                if j == len(points)-1:
                    self.tri(p, a, b, mat)
            prev = ring

    def stone(self, p, size, tone, sides=9):
        x, y, z = size
        self.tube([add(p, (0, k*y, 0)) for k in [-1, -.62, 0, .62, 1]],
                  [(x*k, z*k) for k in [.14, .8, 1, .8, .14]], tone, sides)

    def plate(self, a, b, width, rise, tone, face=(0, 0, 1), trim=None):
        # A creased shield with a raised keel and bevel on either side.
        axis = sub(b, a)
        w = scale(norm(cross(face, axis)), width)
        p = lerp(a, b, .35)
        c = add(lerp(a, b, .47), scale(face, rise))
        ring = [a, add(p, w), add(lerp(a, b, .69), scale(w, .81)), b,
                sub(lerp(a, b, .69), scale(w, .81)), sub(p, w)]
        for i in range(6):
            self.tri(c, ring[i], ring[i-1], tone)
            self.tri(p, ring[i-1], ring[i], tone)
        if trim is not None:
            self.tube([ring[2], b, ring[4]], [.017, .024, .017], trim, 5)


def write_glb(target, joints, generator):
    doc = dict(asset=dict(version="2.0",generator=generator),
               scene=0, scenes=[dict(nodes=[0])], nodes=[], meshes=[],
               buffers=[], bufferViews=[], accessors=[],
               materials=[dict(name='Starlight',doubleSided=True)])
    blob = bytearray()

    def stream(values, dims, integer=False):
        assert len(values)>0
        fmt = '<'+str(dims)+('I' if integer else 'f')
        data = b''.join(struct.pack(fmt,*v) for v in values)
        view = dict(buffer=0,byteOffset=len(blob),byteLength=len(data),
                    target=34963 if integer else 34962)
        doc['bufferViews'].append(view)
        blob.extend(data)
        access = dict(bufferView=len(doc['bufferViews'])-1,
                      count=len(values),componentType=5125 if integer else 5126,
                      type='SCALAR' if integer else 'VEC'+str(dims))
        if dims==3:
            access.update(min=list(map(min,zip(*values))),max=list(map(max,zip(*values))))
        doc['accessors'].append(access)
        return len(doc['accessors'])-1

    for j, piece in enumerate(joints):
        parent = piece.parent
        pivot = sub(piece.pivot,parent.pivot) if parent else piece.pivot
        node = dict(name=piece.name,translation=pivot,mesh=j)
        doc['nodes'].append(node)
        if parent:
            doc['nodes'][joints.index(parent)].setdefault('children',[]).append(j)
        attrs = dict(POSITION=stream(piece.positions,3),NORMAL=stream(piece.normals,3),
                     COLOR_0=stream(piece.colors,3),TEXCOORD_0=stream(piece.uv,2))
        prim = dict(attributes=attrs,indices=stream([(i,) for i in piece.indices],1,True),
                    material=0)
        doc['meshes'].append(dict(name=piece.name,primitives=[prim]))
    doc['buffers'].append(dict(byteLength=len(blob)))
    payload = json.dumps(doc,separators=(',',':')).encode()
    payload += b' '*(-len(payload)%4)
    target.write_bytes(struct.pack('<4sIII4s',b'glTF',2,len(payload)+len(blob)+28,
                                   len(payload),b'JSON')+payload+
                       struct.pack('<I4s',len(blob),b'BIN\x00')+blob)
    print(target.name,len(joints),'parts',sum(len(p.indices)//3 for p in joints),'triangles')
