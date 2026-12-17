// Offline preview renderer. It loads a GLB through glb.mjs's reader, so the pictures show the exported file and
// not the mesh in memory, and rasterises it in software: a z-buffer at supersampled resolution, per-sample
// shading with a hemisphere light, directional or point lights with shadow maps, a small specular, then a box
// filter down to the output size. It is a stand-in for looking at the models, not an image of the game.
import { readGlb } from './glb.mjs';
import { clamp } from './atlas.mjs';

// ---- colour
const toLinear = new Float32Array(256);
for (let i = 0; i < 256; i++) toLinear[i] = ((i / 255 + 0.055) / 1.055) ** 2.4;
const encode = (c) => (c <= 0.0031308 ? 12.92 * c : 1.055 * Math.pow(c, 1 / 2.4) - 0.055);
// Filmic-ish curve: keeps the highlights from clipping flat.
export const tonemap = (c) => {
  const x = c * 1.0;
  return (x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14);
};

// A texture with a chain of box-filtered mips, held as linear RGB floats.
class Texture {
  constructor(pixels, width, height, channels) {
    this.levels = [];
    let w = width, h = height, data = new Float32Array(w * h * 3);
    for (let i = 0; i < w * h; i++) {
      data[i * 3] = toLinear[pixels[i * channels]];
      data[i * 3 + 1] = toLinear[pixels[i * channels + 1]];
      data[i * 3 + 2] = toLinear[pixels[i * channels + 2]];
    }
    for (;;) {
      this.levels.push({ w, h, data });
      if (w === 1 && h === 1) break;
      const nw = Math.max(1, w >> 1), nh = Math.max(1, h >> 1), next = new Float32Array(nw * nh * 3);
      for (let y = 0; y < nh; y++)
        for (let x = 0; x < nw; x++) {
          const x0 = x * 2, y0 = y * 2, x1 = Math.min(w - 1, x0 + 1), y1 = Math.min(h - 1, y0 + 1);
          for (let c = 0; c < 3; c++) next[(y * nw + x) * 3 + c] = 0.25 * (data[(y0 * w + x0) * 3 + c] + data[(y0 * w + x1) * 3 + c] + data[(y1 * w + x0) * 3 + c] + data[(y1 * w + x1) * 3 + c]);
        }
      (w = nw), (h = nh), (data = next);
    }
  }
  // Bilinear from the mip for `lod`; u, v in glTF convention (v down the image).
  sample(u, v, lod, out) {
    const level = this.levels[Math.min(this.levels.length - 1, lod | 0)];
    const { w, h, data } = level;
    const x = (u - Math.floor(u)) * w - 0.5, y = (v - Math.floor(v)) * h - 0.5;
    const x0 = Math.floor(x), y0 = Math.floor(y);
    const fx = x - x0, fy = y - y0;
    const xa = ((x0 % w) + w) % w, xb = (x0 + 1) % w, ya = ((y0 % h) + h) % h, yb = (y0 + 1) % h;
    const i00 = (ya * w + xa) * 3, i10 = (ya * w + xb) * 3, i01 = (yb * w + xa) * 3, i11 = (yb * w + xb) * 3;
    for (let c = 0; c < 3; c++) out[c] = (data[i00 + c] * (1 - fx) + data[i10 + c] * fx) * (1 - fy) + (data[i01 + c] * (1 - fx) + data[i11 + c] * fx) * fy;
    return out;
  }
}

// ---- small matrix helpers (column-major 4x4 as flat arrays)
const normalize = (v) => {
  const l = Math.hypot(v[0], v[1], v[2]) || 1;
  return [v[0] / l, v[1] / l, v[2] / l];
};
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
// A view matrix looking from `eye` at `target` with world up; returns { basis rows r, u, f } and the eye.
function lookBasis(eye, target) {
  const f = normalize(sub(target, eye));
  let r = normalize(cross(f, [0, 1, 0]));
  if (!Number.isFinite(r[0])) r = [1, 0, 0];
  const u = cross(r, f);
  return { r, u, f, eye };
}
const viewOf = (b, p) => [dot(sub(p, b.eye), b.r), dot(sub(p, b.eye), b.u), dot(sub(p, b.eye), b.f)];
// Pixel coordinates in a `width` × `height` frame, and 1/depth, of a camera-space point: the map of render().
const pixel = (v, tan, width, height) => [((v[0] / v[2]) / (tan * (width / height)) * 0.5 + 0.5) * width, (0.5 - (v[1] / v[2]) / tan * 0.5) * height, 1 / v[2]];

// Loads one GLB into drawable primitives (world space). Supports the glTF node transforms, which the props
// are specified not to use.
export async function loadProp(file, { name = null } = {}) {
  const glb = await readGlb(file);
  const textures = glb.images.map((image) => new Texture(image.pixels, image.width, image.height, image.channels));
  const nodes = glb.json.nodes ?? [];
  const world = (index) => {
    const chain = [];
    const parentOf = new Map();
    nodes.forEach((node, i) => (node.children ?? []).forEach((c) => parentOf.set(c, i)));
    for (let n = index; n !== undefined; n = parentOf.get(n)) chain.unshift(n);
    let m = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1];
    for (const n of chain) {
      const node = nodes[n];
      let t = node.matrix ?? null;
      if (!t) {
        const [tx, ty, tz] = node.translation ?? [0, 0, 0];
        const [qx, qy, qz, qw] = node.rotation ?? [0, 0, 0, 1];
        const [sx, sy, sz] = node.scale ?? [1, 1, 1];
        const r = [
          [1 - 2 * (qy * qy + qz * qz), 2 * (qx * qy - qz * qw), 2 * (qx * qz + qy * qw)],
          [2 * (qx * qy + qz * qw), 1 - 2 * (qx * qx + qz * qz), 2 * (qy * qz - qx * qw)],
          [2 * (qx * qz - qy * qw), 2 * (qy * qz + qx * qw), 1 - 2 * (qx * qx + qy * qy)],
        ];
        t = [r[0][0] * sx, r[1][0] * sx, r[2][0] * sx, 0, r[0][1] * sy, r[1][1] * sy, r[2][1] * sy, 0, r[0][2] * sz, r[1][2] * sz, r[2][2] * sz, 0, tx, ty, tz, 1];
      }
      const o = new Array(16);
      for (let c = 0; c < 4; c++)
        for (let rI = 0; rI < 4; rI++) o[c * 4 + rI] = m[rI] * t[c * 4] + m[4 + rI] * t[c * 4 + 1] + m[8 + rI] * t[c * 4 + 2] + m[12 + rI] * t[c * 4 + 3];
      m = o;
    }
    return m;
  };
  const apply = (m, p) => [m[0] * p[0] + m[4] * p[1] + m[8] * p[2] + m[12], m[1] * p[0] + m[5] * p[1] + m[9] * p[2] + m[13], m[2] * p[0] + m[6] * p[1] + m[10] * p[2] + m[14]];
  const primitives = [];
  (glb.json.scenes?.[glb.json.scene ?? 0]?.nodes ?? nodes.map((_, i) => i)).forEach((root) => {
    const walk = (n) => {
      const node = nodes[n];
      if (node.mesh !== undefined) {
        const m = world(n);
        const mesh = glb.meshes[node.mesh];
        for (const prim of mesh.primitives) {
          const mat = glb.json.materials?.[prim.material] ?? {};
          const pbr = mat.pbrMetallicRoughness ?? {};
          const pos = new Float32Array(prim.pos.data.length), nor = new Float32Array(prim.nor.data.length);
          for (let i = 0; i < pos.length; i += 3) {
            [pos[i], pos[i + 1], pos[i + 2]] = apply(m, [prim.pos.data[i], prim.pos.data[i + 1], prim.pos.data[i + 2]]);
            const v = [m[0] * prim.nor.data[i] + m[4] * prim.nor.data[i + 1] + m[8] * prim.nor.data[i + 2], m[1] * prim.nor.data[i] + m[5] * prim.nor.data[i + 1] + m[9] * prim.nor.data[i + 2], m[2] * prim.nor.data[i] + m[6] * prim.nor.data[i + 1] + m[10] * prim.nor.data[i + 2]];
            [nor[i], nor[i + 1], nor[i + 2]] = normalize(v);
          }
          primitives.push({
            name: name ?? mesh.name,
            pos,
            nor,
            uv: prim.uv ? Float32Array.from(prim.uv.data) : null,
            idx: prim.idx ? prim.idx.data : null,
            base: textures[pbr.baseColorTexture?.index ?? -1] ?? null,
            mr: textures[pbr.metallicRoughnessTexture?.index ?? -1] ?? null,
            factor: pbr.baseColorFactor ?? [1, 1, 1],
            metallic: pbr.metallicFactor ?? 1,
            roughness: pbr.roughnessFactor ?? 1,
            specular: mat.extensions?.KHR_materials_specular?.specularFactor ?? 0.5,
            doubleSided: mat.doubleSided ?? false,
            emissive: mat.emissiveFactor ?? null,
            alpha: pbr.baseColorFactor?.[3] ?? 1,
          });
        }
      }
      for (const c of node.children ?? []) walk(c);
    };
    walk(root);
  });
  return { file: glb.file, primitives, glb };
}

// A plain-coloured box as a stand-in (for the forge around the props in the small previews).
export function box(cx, cy, cz, sx, sy, sz, colour, extra = {}) {
  const hx = sx / 2, hy = sy / 2, hz = sz / 2;
  const faces = [
    [[1, 0, 0], [hx, -hy, -hz], [hx, hy, -hz], [hx, hy, hz], [hx, -hy, hz]],
    [[-1, 0, 0], [-hx, -hy, hz], [-hx, hy, hz], [-hx, hy, -hz], [-hx, -hy, -hz]],
    [[0, 1, 0], [-hx, hy, -hz], [-hx, hy, hz], [hx, hy, hz], [hx, hy, -hz]],
    [[0, -1, 0], [-hx, -hy, hz], [-hx, -hy, -hz], [hx, -hy, -hz], [hx, -hy, hz]],
    [[0, 0, 1], [-hx, -hy, hz], [hx, -hy, hz], [hx, hy, hz], [-hx, hy, hz]],
    [[0, 0, -1], [hx, -hy, -hz], [-hx, -hy, -hz], [-hx, hy, -hz], [hx, hy, -hz]],
  ];
  const pos = [], nor = [], idx = [];
  for (const [n, ...quad] of faces) {
    const base = pos.length / 3;
    for (const [x, y, z] of quad) {
      pos.push(cx + x, cy + y, cz + z);
      nor.push(...n);
    }
    idx.push(base, base + 1, base + 2, base, base + 2, base + 3);
  }
  return { name: 'standin', pos: new Float32Array(pos), nor: new Float32Array(nor), uv: null, idx: new Uint16Array(idx), base: null, mr: null, factor: colour, metallic: 0, roughness: 0.9, specular: 0.3, doubleSided: false, ...extra };
}
// A vertical cylinder stand-in.
export function cylinder(cx, cy, cz, radius, height, colour, segments = 24, extra = {}) {
  const pos = [], nor = [], idx = [];
  for (let i = 0; i <= segments; i++) {
    const a = (i / segments) * Math.PI * 2, x = Math.cos(a), z = Math.sin(a);
    pos.push(cx + x * radius, cy, cz + z * radius, cx + x * radius, cy + height, cz + z * radius);
    nor.push(x, 0, z, x, 0, z);
  }
  for (let i = 0; i < segments; i++) idx.push(i * 2, i * 2 + 2, i * 2 + 3, i * 2, i * 2 + 3, i * 2 + 1);
  const top = pos.length / 3;
  pos.push(cx, cy + height, cz);
  nor.push(0, 1, 0);
  for (let i = 0; i <= segments; i++) {
    pos.push(...pos.slice((i * 2 + 1) * 3, (i * 2 + 1) * 3 + 3));
    nor.push(0, 1, 0);
  }
  for (let i = 0; i < segments; i++) idx.push(top, top + 1 + i + 1, top + 1 + i);
  return { name: 'standin', pos: new Float32Array(pos), nor: new Float32Array(nor), uv: null, idx: new Uint16Array(idx), base: null, mr: null, factor: colour, metallic: 0, roughness: 0.9, specular: 0.3, doubleSided: false, ...extra };
}

const ATTRS = 8; // world x, y, z; normal x, y, z; u, v

// One triangle to draw: three vertex arrays (clipped ones are fresh) and the offset of each vertex in its array.

// The rasteriser. A vertex is [sx, sy, 1/w, attributes / w...]; front faces come out with a negative area in the
// y-down screen and are the ones kept when `cull` is set. The fragment gets the screen-space barycentrics.
function rasterTriangle(va, A, vb, B, vc, C, stride, width, height, depth, cull, fragment, write = true, guard = null) {
  const ax = va[A], ay = va[A + 1], bx = vb[B], by = vb[B + 1], cx = vc[C], cy = vc[C + 1];
  const area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay);
  if (cull ? area >= -1e-12 : Math.abs(area) < 1e-12) return;
  const x0 = Math.max(0, Math.floor(Math.min(ax, bx, cx))), x1 = Math.min(width - 1, Math.ceil(Math.max(ax, bx, cx)));
  const y0 = Math.max(0, Math.floor(Math.min(ay, by, cy))), y1 = Math.min(height - 1, Math.ceil(Math.max(ay, by, cy)));
  if (x0 > x1 || y0 > y1) return;
  // Edge values e = -E so that inside is e >= 0; each steps by its slope as the sample moves. The value on the
  // edge from vertex i to vertex j is the weight of the third vertex, hence the order l2, l0, l1 below.
  const e12x = by - ay, e20x = cy - by, e01x = ay - cy;
  const e12y = ax - bx, e20y = bx - cx, e01y = cx - ax;
  let e0 = e12x * (x0 + 0.5 - ax) + e12y * (y0 + 0.5 - ay);
  let e1 = e20x * (x0 + 0.5 - bx) + e20y * (y0 + 0.5 - by);
  let e2 = e01x * (x0 + 0.5 - cx) + e01y * (y0 + 0.5 - cy);
  const inv = 1 / -area;
  for (let y = y0; y <= y1; y++) {
    let w0 = e0, w1 = e1, w2 = e2;
    for (let x = x0; x <= x1; x++) {
      if (w0 >= 0 && w1 >= 0 && w2 >= 0) {
        const l2 = w0 * inv, l0 = w1 * inv, l1 = w2 * inv;
        const iw = l0 * va[A + 2] + l1 * vb[B + 2] + l2 * vc[C + 2];
        const i = y * width + x;
        // `depth` is tested and, when `write` is set, kept. `guard` is a buffer a translucent pass keeps for itself:
        // a sample that lies on an edge two of its triangles share is blended once, not twice.
        if ((depth === null || iw > depth[i]) && (guard === null || iw > guard[i])) {
          if (depth !== null && write) depth[i] = iw;
          if (guard !== null) guard[i] = iw;
          fragment(i, l0, l1, l2);
        }
      }
      w0 += e12x;
      w1 += e20x;
      w2 += e01x;
    }
    e0 += e12y;
    e1 += e20y;
    e2 += e01y;
  }
}

// Puts world positions on a screen with a near-plane clip. `map(v)` takes camera-space coordinates to
// [sx, sy, 1/w]; `attrs(source, iw, verts, o)` writes the attributes of a vertex divided by w, where source is the
// vertex index or, for a clipped vertex, { p, n, t }. The plain u and v follow the perspective attributes. Returns
// triangles as [vertexArray, offset] × 3, clipped triangles owning a fresh array.
function project(pos, nor, uv, idx, basis, map, attrs, near = 0.02) {
  const n = pos.length / 3;
  const stride = 3 + ATTRS + 2;
  const view = new Float64Array(n * 3), verts = new Float64Array(n * stride);
  for (let i = 0; i < n; i++) {
    const v = viewOf(basis, [pos[i * 3], pos[i * 3 + 1], pos[i * 3 + 2]]);
    view.set(v, i * 3);
    verts.set(map(v), i * stride);
    attrs(i, verts[i * stride + 2], verts, i * stride + 3);
    verts[i * stride + 11] = uv ? uv[i * 2] : 0;
    verts[i * stride + 12] = uv ? uv[i * 2 + 1] : 0;
  }
  const triangles = [];
  const count = idx ? idx.length : n;
  const order = [];
  for (let t = 0; t < count; t += 3) order.push(idx ? [idx[t], idx[t + 1], idx[t + 2]] : [t, t + 1, t + 2]);
  for (const [a, b, c] of order) {
    const inside = [a, b, c].filter((i) => view[i * 3 + 2] >= near).length;
    if (inside === 3) triangles.push([verts, a * stride, verts, b * stride, verts, c * stride]);
    if (inside === 0 || inside === 3) continue;
    const ring = [a, b, c].map((i) => ({ p: [pos[i * 3], pos[i * 3 + 1], pos[i * 3 + 2]], v: [view[i * 3], view[i * 3 + 1], view[i * 3 + 2]], n: [nor[i * 3], nor[i * 3 + 1], nor[i * 3 + 2]], t: uv ? [uv[i * 2], uv[i * 2 + 1]] : [0, 0] }));
    const out = [];
    for (let k = 0; k < 3; k++) {
      const cur = ring[k], nxt = ring[(k + 1) % 3];
      if (cur.v[2] >= near) out.push(cur);
      if (cur.v[2] >= near !== nxt.v[2] >= near) {
        const s = (near - cur.v[2]) / (nxt.v[2] - cur.v[2]);
        out.push({ p: cur.p.map((x, i) => x + (nxt.p[i] - x) * s), v: cur.v.map((x, i) => x + (nxt.v[i] - x) * s), n: cur.n.map((x, i) => x + (nxt.n[i] - x) * s), t: cur.t.map((x, i) => x + (nxt.t[i] - x) * s) });
      }
    }
    for (let k = 1; k + 1 < out.length; k++) {
      const fresh = new Float64Array(3 * stride);
      [out[0], out[k], out[k + 1]].forEach((c, vi) => {
        fresh.set(map(c.v), vi * stride);
        attrs(c, fresh[vi * stride + 2], fresh, vi * stride + 3);
        fresh[vi * stride + 11] = c.t[0];
        fresh[vi * stride + 12] = c.t[1];
      });
      triangles.push([fresh, 0, fresh, stride, fresh, 2 * stride]);
    }
  }
  return triangles;
}

export class Renderer {
  constructor({ width, height, ss = 3, fov = 30, exposure = 1 }) {
    this.width = width;
    this.height = height;
    this.ss = ss;
    this.fov = (fov * Math.PI) / 180;
    this.exposure = exposure;
    this.primitives = [];
    this.overlays = []; // translucent stand-ins such as the suggested water plane, drawn after everything
  }
  camera({ target = [0, 0, 0], yaw = 0, pitch = 30, distance = 2 } = {}) {
    const y = (yaw * Math.PI) / 180, p = (pitch * Math.PI) / 180;
    const eye = [target[0] + Math.sin(y) * Math.cos(p) * distance, target[1] + Math.sin(p) * distance, target[2] + Math.cos(y) * Math.cos(p) * distance];
    this.view = lookBasis(eye, target);
    return this;
  }
  // Where a world point lands in the output frame, in pixels; null when it is behind the camera.
  screen(p) {
    const v = viewOf(this.view, p);
    if (v[2] <= 0.02) return null;
    return pixel(v, Math.tan(this.fov / 2), this.width, this.height).slice(0, 2);
  }
  add(...prims) {
    this.primitives.push(...prims.filter(Boolean));
    return this;
  }
  overlay(...prims) {
    this.overlays.push(...prims.filter(Boolean));
    return this;
  }
  // Bounds of what casts: a floor only receives, and must not stretch the shadow frames.
  bounds() {
    const b = [
      [Infinity, Infinity, Infinity],
      [-Infinity, -Infinity, -Infinity],
    ];
    for (const prim of [...this.primitives, ...this.overlays]) {
      if (prim.noShadow) continue;
      for (let i = 0; i < prim.pos.length; i += 3) for (let k = 0; k < 3; k++) (b[0][k] = Math.min(b[0][k], prim.pos[i + k])), (b[1][k] = Math.max(b[1][k], prim.pos[i + k]));
    }
    return b;
  }

  // Depth of the nearest surface seen from a light. Directional lights get an orthographic frame around the
  // scene; a point light a perspective one from the light towards its target.
  shadowMap(light, bounds, size) {
    const [min, max] = bounds;
    const centre = [(min[0] + max[0]) / 2, (min[1] + max[1]) / 2, (min[2] + max[2]) / 2];
    const point = Boolean(light.point);
    const basis = point ? lookBasis(light.dir, light.target) : lookBasis([centre[0] - light.dir[0] * 10, centre[1] - light.dir[1] * 10, centre[2] - light.dir[2] * 10], centre);
    const tan = point ? Math.tan((light.fov * Math.PI) / 360) : 1;
    const ortho = point ? 1 : Math.max(max[0] - min[0], max[1] - min[1], max[2] - min[2]) * 0.62 + 0.08;
    // the third component is 1/depth in both frames: the rasteriser keeps the largest, i.e. the nearest
    const map = (v) => (point ? [((v[0] / v[2]) / tan * 0.5 + 0.5) * size, (0.5 - (v[1] / v[2]) / tan * 0.5) * size, 1 / v[2]] : [(v[0] / ortho) * 0.5 * size + 0.5 * size, (0.5 - (v[1] / ortho) * 0.5) * size, 1 / v[2]]);
    const depth = new Float32Array(size * size);
    const attrs = () => {};
    for (const prim of [...this.primitives, ...this.overlays]) {
      if (prim.noShadow) continue;
      for (const [va, A, vb, B, vc, C] of project(prim.pos, prim.nor, prim.uv, prim.idx, basis, map, attrs)) rasterTriangle(va, A, vb, B, vc, C, 3 + ATTRS + 2, size, size, depth, false, () => {});
    }
    // distances along the light's view, with infinity where nothing is
    for (let i = 0; i < depth.length; i++) depth[i] = depth[i] > 0 ? 1 / depth[i] : Infinity;
    return { basis, tan, ortho, size, depth, point };
  }

  // Fraction of the 3 × 3 neighbourhood around a point that the light reaches.
  static reach(map, x, y, z, radius, bias = 0.004) {
    const v = viewOf(map.basis, [x, y, z]);
    let sx, sy, step;
    if (map.point) {
      if (v[2] <= 0.02) return 1;
      sx = ((v[0] / v[2]) / map.tan * 0.5 + 0.5) * map.size;
      sy = (0.5 - (v[1] / v[2]) / map.tan * 0.5) * map.size;
      step = Math.max(1, (radius * map.size) / (2 * map.tan * v[2]));
    } else {
      sx = (v[0] / map.ortho) * 0.5 * map.size + 0.5 * map.size;
      sy = (0.5 - (v[1] / map.ortho * 0.5)) * map.size;
      step = Math.max(1, (radius * map.size) / (2 * map.ortho));
    }
    let lit = 0;
    for (let dy = -1; dy <= 1; dy++)
      for (let dx = -1; dx <= 1; dx++) {
        const px = Math.min(map.size - 1, Math.max(0, Math.round(sx + dx * step))), py = Math.min(map.size - 1, Math.max(0, Math.round(sy + dy * step)));
        if (map.depth[py * map.size + px] >= v[2] - bias) lit++;
      }
    return lit / 9;
  }

  // Renders and returns { data: linear RGB floats (width × height × 3), width, height, cover }, where cover
  // holds, per pixel, the `tag` of the primitive drawn there last (0 for none).
  render({ lights = [], sky = [0.6, 0.64, 0.7], ground = [0.3, 0.26, 0.22], background = [0.05, 0.05, 0.06], shadows = true, shadowSize = 1024, occlusion = true } = {}) {
    const { width, height, ss } = this;
    const W = width * ss, H = height * ss;
    const tan = Math.tan(this.fov / 2);
    const bounds = this.bounds();
    if (shadows) for (const light of lights) if (light.shadow) light.map = this.shadowMap(light, bounds, light.shadowSize ?? shadowSize);
    const skyMap = shadows && occlusion ? this.shadowMap({ dir: [0, 1, 0] }, bounds, 512) : null;
    const colour = new Float32Array(W * H * 3);
    for (let i = 0; i < W * H; i++) (colour[i * 3] = background[0]), (colour[i * 3 + 1] = background[1]), (colour[i * 3 + 2] = background[2]);
    const depth = new Float32Array(W * H);
    // A primitive with a `tag` marks the samples it covers; `cover` says which tag is on each output pixel.
    const tags = new Uint8Array(W * H), overlayDepth = new Float32Array(W * H);
    const map = (v) => pixel(v, tan, W, H);
    const attrsOf = (prim) => (i, iw, verts, o) => {
      const index = typeof i === 'number', p = index ? [prim.pos[i * 3], prim.pos[i * 3 + 1], prim.pos[i * 3 + 2]] : i.p, n = index ? [prim.nor[i * 3], prim.nor[i * 3 + 1], prim.nor[i * 3 + 2]] : i.n, t = index ? (prim.uv ? [prim.uv[i * 2], prim.uv[i * 2 + 1]] : [0, 0]) : i.t;
      verts[o] = p[0] * iw;
      verts[o + 1] = p[1] * iw;
      verts[o + 2] = p[2] * iw;
      verts[o + 3] = n[0] * iw;
      verts[o + 4] = n[1] * iw;
      verts[o + 5] = n[2] * iw;
      verts[o + 6] = t[0] * iw;
      verts[o + 7] = t[1] * iw;
    };
    const V = this.view.f.map((v) => -v);
    const albedo = [0, 0, 0], mrs = [0, 0, 0], out = [0, 0, 0];
    const pass = (list, writeDepth) => {
      for (const prim of list) {
        const triangles = project(prim.pos, prim.nor, prim.uv, prim.idx, this.view, map, attrsOf(prim));
        for (const [va, A, vb, B, vc, C] of triangles) {
          // texture level of detail from the affine uv slope on screen
          let lod = 0;
          if (prim.base) {
            const d = (vb[B] - va[A]) * (vc[C + 1] - va[A + 1]) - (vc[C] - va[A]) * (vb[B + 1] - va[A + 1]) || 1;
            const size = prim.base.levels[0].w;
            const at = (arr, o, k) => arr[o + k];
            const slope = Math.max(
              Math.hypot(((at(vb, B, 11) - at(va, A, 11)) * (vc[C + 1] - va[A + 1]) - (at(vc, C, 11) - at(va, A, 11)) * (vb[B + 1] - va[A + 1])) / d, ((vc[C] - va[A]) * (at(vb, B, 11) - at(va, A, 11)) - (vb[B] - va[A]) * (at(vc, C, 11) - at(va, A, 11))) / d),
              Math.hypot(((at(vb, B, 12) - at(va, A, 12)) * (vc[C + 1] - va[A + 1]) - (at(vc, C, 12) - at(va, A, 12)) * (vb[B + 1] - va[A + 1])) / d, ((vc[C] - va[A]) * (at(vb, B, 12) - at(va, A, 12)) - (vb[B] - va[A]) * (at(vc, C, 12) - at(va, A, 12))) / d),
            );
            lod = Math.max(0, Math.log2(slope * size * ss) - 0.5);
          }
          rasterTriangle(va, A, vb, B, vc, C, 3 + ATTRS + 2, W, H, depth, !prim.doubleSided, (i, l0, l1, l2) => {
            if (prim.tag) tags[i] = prim.tag;
            const w = 1 / (l0 * va[A + 2] + l1 * vb[B + 2] + l2 * vc[C + 2]);
            const px = (l0 * va[A + 3] + l1 * vb[B + 3] + l2 * vc[C + 3]) * w;
            const py = (l0 * va[A + 4] + l1 * vb[B + 4] + l2 * vc[C + 4]) * w;
            const pz = (l0 * va[A + 5] + l1 * vb[B + 5] + l2 * vc[C + 5]) * w;
            let nx = (l0 * va[A + 6] + l1 * vb[B + 6] + l2 * vc[C + 6]) * w;
            let ny = (l0 * va[A + 7] + l1 * vb[B + 7] + l2 * vc[C + 7]) * w;
            let nz = (l0 * va[A + 8] + l1 * vb[B + 8] + l2 * vc[C + 8]) * w;
            const nl = Math.hypot(nx, ny, nz) || 1;
            nx /= nl;
            ny /= nl;
            nz /= nl;
            if (prim.base) prim.base.sample((l0 * va[A + 9] + l1 * vb[B + 9] + l2 * vc[C + 9]) * w, (l0 * va[A + 10] + l1 * vb[B + 10] + l2 * vc[C + 10]) * w, lod, albedo);
            else albedo[0] = albedo[1] = albedo[2] = 1;
            albedo[0] *= toLinear[Math.round(clamp(prim.factor[0], 0, 1) * 255)];
            albedo[1] *= toLinear[Math.round(clamp(prim.factor[1], 0, 1) * 255)];
            albedo[2] *= toLinear[Math.round(clamp(prim.factor[2], 0, 1) * 255)];
            let rough = prim.roughness, metal = prim.metallic;
            if (prim.mr) {
              prim.mr.sample((l0 * va[A + 9] + l1 * vb[B + 9] + l2 * vc[C + 9]) * w, (l0 * va[A + 10] + l1 * vb[B + 10] + l2 * vc[C + 10]) * w, lod, mrs);
              rough = clamp(mrs[1] * prim.roughness, 0.05, 1);
              metal = clamp(mrs[2] * prim.metallic, 0, 1);
            }
            this.shade(out, px, py, pz, nx, ny, nz, albedo, rough, metal, prim, lights, skyMap, sky, ground, V);
            const a = writeDepth ? 1 : prim.alpha ?? 0.5;
            colour[i * 3] += (out[0] - colour[i * 3]) * a;
            colour[i * 3 + 1] += (out[1] - colour[i * 3 + 1]) * a;
            colour[i * 3 + 2] += (out[2] - colour[i * 3 + 2]) * a;
          }, writeDepth, writeDepth ? null : overlayDepth);
        }
      }
    };
    pass(this.primitives, true);
    pass(this.overlays, false);
    // the tag of the middle sample of each output pixel, or 0 where nothing tagged was drawn
    const cover = new Uint8Array(width * height);
    const middle = (ss >> 1) * W + (ss >> 1);
    for (let y = 0; y < height; y++) for (let x = 0; x < width; x++) cover[y * width + x] = tags[y * ss * W + x * ss + middle];
    return { data: colour, width, height, ss, cover };
  }

  // One lit sample. Emissive stand-ins skip the lights; the rest is Lambert with a hemisphere ambient, a
  // shadowed key light and a small Blinn-Phong highlight scaled by roughness and the material's specular.
  shade(out, px, py, pz, nx, ny, nz, albedo, rough, metal, prim, lights, skyMap, sky, ground, V) {
    if (prim.emissive) {
      // given as sRGB-encoded values that may exceed 1: a stand-in fire is brighter than white
      for (let c = 0; c < 3; c++) out[c] = prim.emissive[c] <= 0.04045 ? prim.emissive[c] / 12.92 : ((prim.emissive[c] + 0.055) / 1.055) ** 2.4;
      return;
    }
    const up = ny * 0.5 + 0.5;
    let open = 1;
    // sky visibility, felt mostly by upward faces and looked up a little off the surface so walls do not shade themselves
    const skyWeight = clamp(up * 0.7 + 0.3 * ny * ny + 0.3);
    if (skyMap) open = 1 - skyWeight * (1 - Renderer.reach(skyMap, px + nx * 0.012, py + ny * 0.012 + 0.004, pz + nz * 0.012, 0.03));
    let r = albedo[0] * (ground[0] + (sky[0] - ground[0]) * up) * open;
    let g = albedo[1] * (ground[1] + (sky[1] - ground[1]) * up) * open;
    let b = albedo[2] * (ground[2] + (sky[2] - ground[2]) * up) * open;
    const diffuse = 1 - metal;
    const dielectric = 0.08 * prim.specular * (1 - metal); // the extension's specularFactor scales the 0.04 of a dielectric
    const F0 = [dielectric + albedo[0] * metal, dielectric + albedo[1] * metal, dielectric + albedo[2] * metal];
    const shininess = Math.min(2048, 2 / (rough * rough * rough * rough + 1e-4) - 2);
    for (const light of lights) {
      let L, falloff = 1;
      if (light.point) {
        L = [light.dir[0] - px, light.dir[1] - py, light.dir[2] - pz];
        const dist = Math.hypot(L[0], L[1], L[2]);
        L = L.map((v) => v / (dist || 1));
        falloff = 1 / (1 + dist * dist * (light.attenuation ?? 0.25));
      } else L = light.dir;
      const ndl = nx * L[0] + ny * L[1] + nz * L[2];
      if (ndl <= 0) continue;
      let lit = 1;
      // a slope facing away from the light needs more leeway against its own shadow (bark would otherwise freckle):
      // the last term grows with the slope, 1 / cos of the light's angle to the surface
      if (light.map) lit = Renderer.reach(light.map, px + nx * 0.004, py + ny * 0.004, pz + nz * 0.004, light.radius ?? 0.012, 0.003 + 0.02 * (1 - ndl) + 0.012 * (Math.sqrt(1 - ndl * ndl) / ndl));
      const e = light.energy * falloff * ndl * lit;
      r += albedo[0] * diffuse * light.colour[0] * e;
      g += albedo[1] * diffuse * light.colour[1] * e;
      b += albedo[2] * diffuse * light.colour[2] * e;
      const hx = L[0] + V[0], hy = L[1] + V[1], hz = L[2] + V[2];
      const hl = Math.hypot(hx, hy, hz) || 1;
      const ndh = Math.max(0, (nx * hx + ny * hy + nz * hz) / hl);
      const spec = 0.5 * ((shininess + 8) / (8 * Math.PI)) * Math.pow(ndh, shininess) * e * Math.PI;
      r += F0[0] * light.colour[0] * spec;
      g += F0[1] * light.colour[1] * spec;
      b += F0[2] * light.colour[2] * spec;
    }
    // a little of the sky reflected on the glossy parts
    const gloss = (1 - rough) * (1 - rough) * open;
    r += F0[0] * sky[0] * gloss * up;
    g += F0[1] * sky[1] * gloss * up;
    b += F0[2] * sky[2] * gloss * up;
    out[0] = r * this.exposure;
    out[1] = g * this.exposure;
    out[2] = b * this.exposure;
  }
}

// Downsamples the supersampled linear buffer with a box filter, applies the tone curve and writes sRGB bytes.
export function toSrgb(image) {
  const { data, width, height, ss } = image;
  const out = Buffer.alloc(width * height * 3);
  const n = ss * ss;
  for (let y = 0; y < height; y++)
    for (let x = 0; x < width; x++) {
      let r = 0, g = 0, b = 0;
      for (let dy = 0; dy < ss; dy++)
        for (let dx = 0; dx < ss; dx++) {
          const i = ((y * ss + dy) * width * ss + x * ss + dx) * 3;
          r += data[i];
          g += data[i + 1];
          b += data[i + 2];
        }
      const o = (y * width + x) * 3;
      out[o] = Math.round(clamp(encode(tonemap(r / n)), 0, 1) * 255);
      out[o + 1] = Math.round(clamp(encode(tonemap(g / n)), 0, 1) * 255);
      out[o + 2] = Math.round(clamp(encode(tonemap(b / n)), 0, 1) * 255);
    }
  return out;
}
