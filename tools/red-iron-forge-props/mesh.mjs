// Surface construction for the props. A prop is a few closed shells (the anvil body, the horn, the pedestal, the
// stump's sectors, the hoops); each shell is built from strips of quads whose corners carry a texture coordinate
// (patch, u, v) in metres. finish() then welds coincident corners, drops degenerate triangles, makes the winding
// consistent and outward, computes crease-aware normals and reports anything left open or non-manifold.
const TAU = Math.PI * 2;

export class Shell {
  constructor(name) {
    this.name = name;
    this.xyz = []; // flat x, y, z
    this.faces = []; // flat corners: point, patch, u, v × 3 per triangle
  }
  point(x, y, z) {
    this.xyz.push(x, y, z);
    return this.xyz.length / 3 - 1;
  }
  // A corner at an existing point.
  at(p, patch, u, v) {
    return [p, patch, u, v];
  }
  // A new point with its texture coordinate.
  corner(x, y, z, patch, u, v) {
    return [this.point(x, y, z), patch, u, v];
  }
  tri(a, b, c) {
    this.faces.push(...a, ...b, ...c);
  }
  quad(a, b, c, d) {
    this.tri(a, b, c);
    this.tri(a, c, d);
  }
  // Quads between consecutive rows of corners; a closed row wraps from its last corner to its first.
  strip(rows, closed = false) {
    const n = rows[0].length;
    for (let r = 0; r + 1 < rows.length; r++)
      for (let j = 0; j < (closed ? n : n - 1); j++) this.quad(rows[r][j], rows[r][(j + 1) % n], rows[r + 1][(j + 1) % n], rows[r + 1][j]);
  }
  // A flat polygon (corners in order around it) closed by a fan from a new centre point.
  fan(corners, patch, centre, uv) {
    const c = this.corner(...centre, patch, ...(uv ? uv(centre[0], centre[1], centre[2]) : [0, 0]));
    for (let j = 0; j < corners.length; j++) this.tri(c, corners[j], corners[(j + 1) % corners.length]);
    return c;
  }
}

// A polygon of a loft's section as a list of [a, b] in the section's own plane. The sides are straight and the four
// corners are arcs of `segs` segments; each side has `sides` segments, the top and bottom their own counts.
export function roundedRectSegments(hw, hh, r, segs, sides, top, bottom) {
  const out = {};
  const line = (x0, y0, x1, y1, n) => Array.from({ length: n + 1 }, (_, k) => [x0 + ((x1 - x0) * k) / n, y0 + ((y1 - y0) * k) / n]);
  const arc = (cx, cy, a0, a1) => Array.from({ length: segs + 1 }, (_, k) => [cx + r * Math.cos(a0 + ((a1 - a0) * k) / segs), cy + r * Math.sin(a0 + ((a1 - a0) * k) / segs)]);
  out.top = line(-hw + r, hh, hw - r, hh, top);
  out.TR = arc(hw - r, hh - r, Math.PI / 2, 0);
  out.right = line(hw, hh - r, hw, -hh + r, sides);
  out.BR = arc(hw - r, -hh + r, 0, -Math.PI / 2);
  out.bottom = line(hw - r, -hh, -hw + r, -hh, bottom);
  out.BL = arc(-hw + r, -hh + r, -Math.PI / 2, -Math.PI);
  out.left = line(-hw, -hh + r, -hw, hh - r, sides);
  out.TL = arc(-hw + r, hh - r, Math.PI, Math.PI / 2);
  return out;
}
// The same with the top side split at explicit x positions (for the holes cut into the anvil face).
export function rectTopAt(segments, xs) {
  return xs.map((x) => [x, segments.top[0][1]]);
}
// Concatenates segments, dropping each segment's first point when it repeats the previous one's last.
export function join(...segments) {
  const out = [];
  for (const seg of segments) for (const p of seg) {
    const last = out[out.length - 1];
    if (!last || Math.hypot(last[0] - p[0], last[1] - p[1]) > 1e-9) out.push(p);
  }
  return out;
}
export const reversed = (seg) => [...seg].reverse();

// A closed plan outline around a centre, turned into 3D points: (a, b) → x = cx + a, y, z = cz + b.
export function planRing(outline, y, cx = 0, cz = 0) {
  return outline.map(([a, b]) => [cx + a, y, cz + b]);
}

const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];

function finishShell(shell, creaseDeg, out, seen) {
  const src = shell.xyz, raw = shell.faces, weld = [];
  // 1. weld corners that fall on the same point (within a micron, looked up through a grid of micron cells)
  const grid = new Map(), points = [];
  const cellKey = (ci, cj, ck) => ci + ',' + cj + ',' + ck;
  for (let p = 0; p < src.length / 3; p++) {
    const x = src[p * 3], y = src[p * 3 + 1], z = src[p * 3 + 2];
    let found = -1;
    const ci = Math.floor(x * 1e6), cj = Math.floor(y * 1e6), ck = Math.floor(z * 1e6);
    search: for (let di = -1; di <= 1; di++)
      for (let dj = -1; dj <= 1; dj++)
        for (let dk = -1; dk <= 1; dk++) {
          for (const q of grid.get(cellKey(ci + di, cj + dj, ck + dk)) ?? [])
            if (Math.abs(points[q * 3] - x) <= 1e-6 && Math.abs(points[q * 3 + 1] - y) <= 1e-6 && Math.abs(points[q * 3 + 2] - z) <= 1e-6) {
              found = q;
              break search;
            }
        }
    if (found < 0) {
      found = points.length / 3;
      points.push(x, y, z);
      const key = cellKey(ci, cj, ck);
      if (!grid.has(key)) grid.set(key, []);
      grid.get(key).push(found);
    }
    weld.push(found);
  }
  // 2. triangles without repeated points and with an area
  const T = [], cornerOf = []; // cornerOf: the face's corners (patch, u, v) as given
  const P = (i) => [points[i * 3], points[i * 3 + 1], points[i * 3 + 2]];
  for (let f = 0; f < raw.length / 12; f++) {
    const a = weld[raw[f * 12]], b = weld[raw[f * 12 + 4]], c = weld[raw[f * 12 + 8]];
    if (a === b || b === c || a === c) continue;
    const [pa, pb, pc] = [P(a), P(b), P(c)];
    const cr = cross(sub(pb, pa), sub(pc, pa));
    if (dot(cr, cr) < 1e-22) continue;
    T.push(a, b, c);
    cornerOf.push([raw.slice(f * 12 + 1, f * 12 + 4), raw.slice(f * 12 + 5, f * 12 + 8), raw.slice(f * 12 + 9, f * 12 + 12)]);
  }
  const nf = T.length / 3, np = points.length / 3;
  // 3. edges: each must be shared by two triangles that walk it in opposite directions
  const edges = new Map();
  const edgeKey = (a, b) => (a < b ? a * np + b : b * np + a);
  for (let f = 0; f < nf; f++)
    for (let k = 0; k < 3; k++) {
      const a = T[f * 3 + k], b = T[f * 3 + ((k + 1) % 3)];
      const key = edgeKey(a, b);
      if (!edges.has(key)) edges.set(key, []);
      edges.get(key).push({ f, forward: a < b });
    }
  let open = 0, nonManifold = 0;
  for (const list of edges.values()) {
    if (list.length === 1) open++;
    else if (list.length > 2) nonManifold++;
  }
  // 4. one consistent winding per connected piece, then outward by the signed volume
  const flip = new Uint8Array(nf), seenFace = new Uint8Array(nf), component = new Int32Array(nf);
  let components = 0;
  const stack = [];
  for (let f = 0; f < nf; f++) {
    if (seenFace[f]) continue;
    const id = components++;
    seenFace[f] = 1;
    component[f] = id;
    stack.length = 0;
    stack.push(f);
    while (stack.length) {
      const g = stack.pop();
      for (let k = 0; k < 3; k++) {
        const a = T[g * 3 + k], b = T[g * 3 + ((k + 1) % 3)];
        const mine = edges.get(edgeKey(a, b)).find((e) => e.f === g);
        for (const other of edges.get(edgeKey(a, b))) {
          if (other.f === g || seenFace[other.f]) continue;
          // consistent neighbours traverse the shared edge in opposite directions
          const forward = flip[g] ? !mine.forward : mine.forward;
          flip[other.f] = forward === other.forward ? 1 : 0;
          seenFace[other.f] = 1;
          component[other.f] = id;
          stack.push(other.f);
        }
      }
    }
  }
  const volume = new Float64Array(components);
  for (let f = 0; f < nf; f++) {
    const [a, b, c] = flip[f] ? [T[f * 3], T[f * 3 + 2], T[f * 3 + 1]] : [T[f * 3], T[f * 3 + 1], T[f * 3 + 2]];
    volume[component[f]] += dot(P(a), cross(P(b), P(c))) / 6;
  }
  const inward = Array.from(volume, (v) => v < 0);
  if (inward.some(Boolean)) for (let f = 0; f < nf; f++) if (inward[component[f]]) flip[f] ^= 1;
  // apply the flips to the triangles themselves, so that points, normals and texture coordinates stay matched
  for (let f = 0; f < nf; f++)
    if (flip[f]) {
      const t = T[f * 3 + 1], c = cornerOf[f][1];
      T[f * 3 + 1] = T[f * 3 + 2];
      T[f * 3 + 2] = t;
      cornerOf[f][1] = cornerOf[f][2];
      cornerOf[f][2] = c;
    }
  // 5. face normals and the faces around each point
  const fn = new Float64Array(nf * 3), area = new Float64Array(nf), around = Array.from({ length: np }, () => []);
  for (let f = 0; f < nf; f++) {
    const a = T[f * 3], b = T[f * 3 + 1], c = T[f * 3 + 2];
    const cr = cross(sub(P(b), P(a)), sub(P(c), P(a)));
    const len = Math.hypot(cr[0], cr[1], cr[2]);
    fn[f * 3] = cr[0] / len;
    fn[f * 3 + 1] = cr[1] / len;
    fn[f * 3 + 2] = cr[2] / len;
    area[f] = len / 2;
    for (let k = 0; k < 3; k++) around[T[f * 3 + k]].push(f);
  }
  // after the flips every edge must be walked once in each direction; anything else is a torn surface
  let torn = 0;
  for (const list of edges.values())
    if (list.length === 2) {
      const [e0, e1] = list;
      if ((flip[e0.f] ? !e0.forward : e0.forward) === (flip[e1.f] ? !e1.forward : e1.forward)) torn++;
    }
  const cosCrease = Math.cos((creaseDeg * Math.PI) / 180);
  // 6. smoothing groups: at every point the faces around it are joined while consecutive ones turn by less than
  // the crease angle, and each group gets one area-weighted normal, so a face's corners agree with its neighbours'
  const groupNormal = new Map(); // face × corner → normal
  for (let p = 0; p < np; p++) {
    const faces = around[p];
    const parent = faces.map((_, i) => i);
    const find = (i) => (parent[i] === i ? i : ((parent[i] = find(parent[i])), parent[i]));
    for (let i = 0; i < faces.length; i++)
      for (let j = i + 1; j < faces.length; j++)
        if (fn[faces[i] * 3] * fn[faces[j] * 3] + fn[faces[i] * 3 + 1] * fn[faces[j] * 3 + 1] + fn[faces[i] * 3 + 2] * fn[faces[j] * 3 + 2] >= cosCrease) parent[find(i)] = find(j);
    const sums = new Map();
    for (let i = 0; i < faces.length; i++) {
      const root = find(i);
      if (!sums.has(root)) sums.set(root, [0, 0, 0]);
      const sum = sums.get(root), g = faces[i];
      sum[0] += fn[g * 3] * area[g];
      sum[1] += fn[g * 3 + 1] * area[g];
      sum[2] += fn[g * 3 + 2] * area[g];
    }
    for (let i = 0; i < faces.length; i++) {
      const g = faces[i];
      groupNormal.set(g * 3 + (T[g * 3] === p ? 0 : T[g * 3 + 1] === p ? 1 : 2), sums.get(find(i)));
    }
  }
  // export vertices, shared when position, normal and texture coordinate all agree
  for (let f = 0; f < nf; f++) {
    for (let k = 0; k < 3; k++) {
      const p = T[f * 3 + k];
      const [patch, u, v] = cornerOf[f][k];
      let [nx, ny, nz] = groupNormal.get(f * 3 + k);
      const len = Math.hypot(nx, ny, nz) || 1;
      nx /= len;
      ny /= len;
      nz /= len;
      const x = points[p * 3], y = points[p * 3 + 1], z = points[p * 3 + 2];
      const key = [x, y, z, nx, ny, nz, patch, u, v].map((t) => Math.round(t * 1e5)).join(',');
      let index = seen.get(key);
      if (index === undefined) {
        index = out.pos.length / 3;
        seen.set(key, index);
        out.pos.push(x, y, z);
        out.nor.push(nx, ny, nz);
        out.uv.push(patch, u, v);
      }
      out.idx.push(index);
    }
  }
  out.shells.push({ name: shell.name, triangles: nf, points: np, components, open, nonManifold, torn, volume: Math.abs(volume.reduce((s, v) => s + v, 0)) });
}

// All shells of one prop into export arrays: pos and nor (flat metres, typed), idx, and uv as a plain flat list of
// [patch name, u, v] per vertex that the build resolves against its atlas.
export function finish(shells, { creaseDeg = 50 } = {}) {
  const out = { pos: [], nor: [], uv: [], idx: [], shells: [] };
  const seen = new Map();
  for (const shell of shells) finishShell(shell, creaseDeg, out, seen);
  out.pos = new Float32Array(out.pos);
  out.nor = new Float32Array(out.nor);
  out.idx = out.pos.length / 3 > 65535 ? new Uint32Array(out.idx) : new Uint16Array(out.idx);
  out.vertices = out.pos.length / 3;
  out.triangles = out.idx.length / 3;
  out.open = out.shells.reduce((s, sh) => s + sh.open, 0);
  out.nonManifold = out.shells.reduce((s, sh) => s + sh.nonManifold, 0);
  out.torn = out.shells.reduce((s, sh) => s + sh.torn, 0);
  out.components = out.shells.reduce((s, sh) => s + sh.components, 0);
  return out;
}

// Bounds of the export positions.
export function bounds(pos) {
  const min = [Infinity, Infinity, Infinity], max = [-Infinity, -Infinity, -Infinity];
  for (let i = 0; i < pos.length; i += 3)
    for (let k = 0; k < 3; k++) {
      min[k] = Math.min(min[k], pos[i + k]);
      max[k] = Math.max(max[k], pos[i + k]);
    }
  return { min, max, size: max.map((v, k) => v - min[k]) };
}

export { TAU, sub, cross, dot };
