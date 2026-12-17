// Solids. The builder drops each loose piece (an ore chunk, a lump of coal, an ingot) onto what is under it, and
// the verifier asks the same questions of the exported triangles: which closed shells a mesh is made of, whether
// two of them interpenetrate, how far one has to be moved along Y to clear or to reach another, and whether a
// ray hits anything. A shell is treated as its convex hull for the overlap questions; the true surface is asked
// separately where it matters (how close two pieces really are).
const EPS = 1e-9;

const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const norm = (a) => {
  const l = Math.hypot(a[0], a[1], a[2]) || 1;
  return [a[0] / l, a[1] / l, a[2] / l];
};

// ---- convex hull (quickhull). points: flat x, y, z. Returns { verts: [point indices], faces: [[a, b, c] point
// indices, counter-clockwise seen from outside] } or null when the points do not span a volume.
export function convexHull(points, eps = 1e-7) {
  const n = points.length / 3;
  const P = (i) => [points[i * 3], points[i * 3 + 1], points[i * 3 + 2]];
  let i0 = 0, i1 = 0;
  for (let i = 1; i < n; i++) {
    if (points[i * 3] < points[i0 * 3]) i0 = i;
    if (points[i * 3] > points[i1 * 3]) i1 = i;
  }
  if (i0 === i1) return null;
  const lineDist = (i) => Math.hypot(...cross(sub(P(i), P(i0)), sub(P(i1), P(i0)))) / Math.hypot(...sub(P(i1), P(i0)));
  let i2 = -1, best = eps;
  for (let i = 0; i < n; i++) {
    const d = i === i0 || i === i1 ? 0 : lineDist(i);
    if (d > best) (best = d), (i2 = i);
  }
  if (i2 < 0) return null;
  const n012 = norm(cross(sub(P(i1), P(i0)), sub(P(i2), P(i0))));
  const planeDist = (i) => dot(sub(P(i), P(i0)), n012);
  let i3 = -1;
  best = eps;
  for (let i = 0; i < n; i++) {
    const d = i === i0 || i === i1 || i === i2 ? 0 : Math.abs(planeDist(i));
    if (d > best) (best = d), (i3 = i);
  }
  if (i3 < 0) return null;
  const faces = []; // { a, b, c, n, d, outside, alive }
  const edgeFaces = new Map(); // 'i,j' (i < j) → [face indexes]
  const edgeKey = (a, b) => (a < b ? a + ',' + b : b + ',' + a);
  // the centre of the first tetrahedron stays inside the hull for good: every face is turned away from it
  const interior = [0, 1, 2].map((k) => (P(i0)[k] + P(i1)[k] + P(i2)[k] + P(i3)[k]) / 4);
  const addFace = (a, b, c) => {
    let nn = norm(cross(sub(P(b), P(a)), sub(P(c), P(a))));
    let d = dot(nn, P(a));
    if (dot(nn, interior) - d > 0) {
      [b, c] = [c, b];
      nn = [-nn[0], -nn[1], -nn[2]];
      d = -d;
    }
    const f = { a, b, c, n: nn, d, outside: [], alive: true };
    faces.push(f);
    for (const [u, v] of [[a, b], [b, c], [c, a]]) {
      const key = edgeKey(u, v);
      if (!edgeFaces.has(key)) edgeFaces.set(key, []);
      edgeFaces.get(key).push(faces.length - 1);
    }
    return f;
  };
  addFace(i0, i1, i2);
  addFace(i0, i1, i3);
  addFace(i0, i2, i3);
  addFace(i1, i2, i3);
  const inTetra = new Set([i0, i1, i2, i3]);
  const dist = (f, i) => f.n[0] * points[i * 3] + f.n[1] * points[i * 3 + 1] + f.n[2] * points[i * 3 + 2] - f.d;
  for (let i = 0; i < n; i++) {
    if (inTetra.has(i)) continue;
    let f = null, bestD = eps;
    for (const face of faces) {
      const dd = dist(face, i);
      if (dd > bestD) (bestD = dd), (f = face);
    }
    if (f) f.outside.push(i);
  }
  for (let guard = 0; guard < 4 * n + 16; guard++) {
    let fi = -1, bestD = eps;
    for (let k = 0; k < faces.length; k++) {
      const f = faces[k];
      if (!f.alive || !f.outside.length) continue;
      for (const i of f.outside) {
        const dd = dist(f, i);
        if (dd > bestD) (bestD = dd), (fi = k);
      }
    }
    if (fi < 0) break;
    const pivot = faces[fi].outside.reduce((m, i) => (dist(faces[fi], i) > dist(faces[fi], m) ? i : m));
    // every face that sees the pivot, walking across shared edges
    const visible = new Set([fi]);
    const stack = [fi];
    while (stack.length) {
      const k = stack.pop(), f = faces[k];
      for (const [u, v] of [[f.a, f.b], [f.b, f.c], [f.c, f.a]]) {
        for (const other of edgeFaces.get(edgeKey(u, v))) if (faces[other].alive && !visible.has(other) && dist(faces[other], pivot) > eps) (visible.add(other), stack.push(other));
      }
    }
    const orphans = new Set();
    const horizon = [];
    for (const k of visible) {
      const f = faces[k];
      for (const i of f.outside) orphans.add(i);
      f.alive = false;
      f.outside = [];
      for (const [u, v] of [[f.a, f.b], [f.b, f.c], [f.c, f.a]]) {
        const list = edgeFaces.get(edgeKey(u, v));
        const outside = list.filter((o) => !visible.has(o));
        if (outside.length) horizon.push([u, v]);
        edgeFaces.set(edgeKey(u, v), list.filter((o) => o !== k));
      }
    }
    orphans.delete(pivot);
    const fresh = horizon.map(([u, v]) => addFace(u, v, pivot));
    for (const i of orphans) {
      let f = null, bestD = eps;
      for (const face of fresh) {
        const dd = dist(face, i);
        if (dd > bestD) (bestD = dd), (f = face);
      }
      if (f) f.outside.push(i);
    }
  }
  const alive = faces.filter((f) => f.alive);
  const verts = [...new Set(alive.flatMap((f) => [f.a, f.b, f.c]))].sort((a, b) => a - b);
  return { verts, faces: alive.map((f) => [f.a, f.b, f.c]) };
}

// A closed shell with its hull, planes, edges and bounds.
export function makePiece(points, tris, name = '') {
  const hull = convexHull(points);
  const piece = { name, points, tris, hull, planes: [], dirs: [], min: [Infinity, Infinity, Infinity], max: [-Infinity, -Infinity, -Infinity] };
  if (!hull) return piece;
  const at = (i) => [points[i * 3], points[i * 3 + 1], points[i * 3 + 2]];
  const seen = new Set();
  for (const [a, b, c] of hull.faces) {
    const pa = at(a), pb = at(b), pc = at(c);
    const nn = norm(cross(sub(pb, pa), sub(pc, pa)));
    const d = dot(nn, pa);
    const key = nn.map((v) => Math.round(v * 1e5)).join(',') + '|' + Math.round(d * 1e5);
    if (!seen.has(key)) (seen.add(key), piece.planes.push({ n: nn, d }));
    for (const [u, v] of [[a, b], [b, c], [c, a]]) {
      const dir = norm(sub(at(v), at(u)));
      if (!piece.dirs.some((o) => Math.abs(dot(o, dir)) > 0.9995)) piece.dirs.push(dir);
    }
  }
  for (const i of hull.verts)
    for (let k = 0; k < 3; k++) (piece.min[k] = Math.min(piece.min[k], points[i * 3 + k])), (piece.max[k] = Math.max(piece.max[k], points[i * 3 + k]));
  piece.centre = [0, 1, 2].map((k) => (piece.min[k] + piece.max[k]) / 2);
  piece.size = [0, 1, 2].map((k) => piece.max[k] - piece.min[k]);
  return piece;
}

// The closed shells of a triangle soup: corners that share a position are the same point, and triangles that
// share an edge belong to one shell.
export function components(pos, idx, { names = [] } = {}) {
  const map = new Map(), id = new Int32Array(pos.length / 3), pts = [];
  for (let i = 0; i < pos.length / 3; i++) {
    const key = pos[i * 3] + ',' + pos[i * 3 + 1] + ',' + pos[i * 3 + 2];
    let k = map.get(key);
    if (k === undefined) (k = pts.length / 3), map.set(key, k), pts.push(pos[i * 3], pos[i * 3 + 1], pos[i * 3 + 2]);
    id[i] = k;
  }
  const tris = [], owner = [];
  const edges = new Map();
  for (let t = 0; t < idx.length / 3; t++) {
    const a = id[idx[t * 3]], b = id[idx[t * 3 + 1]], c = id[idx[t * 3 + 2]];
    if (a === b || b === c || a === c) continue;
    const f = tris.length / 3;
    tris.push(a, b, c);
    owner.push(-1);
    for (const [u, v] of [[a, b], [b, c], [c, a]]) {
      const key = u < v ? u + ',' + v : v + ',' + u;
      if (!edges.has(key)) edges.set(key, []);
      edges.get(key).push(f);
    }
  }
  const T = Int32Array.from(tris);
  let count = 0;
  for (let f = 0; f < owner.length; f++) {
    if (owner[f] >= 0) continue;
    const label = count++;
    owner[f] = label;
    const stack = [f];
    while (stack.length) {
      const g = stack.pop();
      for (let k = 0; k < 3; k++) {
        const u = T[g * 3 + k], v = T[g * 3 + ((k + 1) % 3)];
        for (const other of edges.get(u < v ? u + ',' + v : v + ',' + u)) if (owner[other] < 0) ((owner[other] = label), stack.push(other));
      }
    }
  }
  const out = [];
  for (let label = 0; label < count; label++) {
    const used = new Map(), points = [];
    const mine = [];
    for (let f = 0; f < owner.length; f++) {
      if (owner[f] !== label) continue;
      const tri = [];
      for (let k = 0; k < 3; k++) {
        const p = T[f * 3 + k];
        if (!used.has(p)) (used.set(p, points.length / 3), points.push(pts[p * 3], pts[p * 3 + 1], pts[p * 3 + 2]));
        tri.push(used.get(p));
      }
      mine.push(...tri);
    }
    out.push(makePiece(Float64Array.from(points), Uint32Array.from(mine), names[label] ?? 'shell' + label));
  }
  return out;
}

// ---- overlap of two convex hulls (separating axis test with face normals and edge cross products)
function axesOf(a, b) {
  const axes = a.planes.map((p) => p.n).concat(b.planes.map((p) => p.n));
  for (const da of a.dirs)
    for (const db of b.dirs) {
      const c = cross(da, db);
      const l = Math.hypot(c[0], c[1], c[2]);
      if (l > 1e-4) axes.push([c[0] / l, c[1] / l, c[2] / l]);
    }
  return axes;
}
function range(piece, axis, lift) {
  let lo = Infinity, hi = -Infinity;
  for (const i of piece.hull.verts) {
    const v = axis[0] * piece.points[i * 3] + axis[1] * (piece.points[i * 3 + 1] + lift) + axis[2] * piece.points[i * 3 + 2];
    if (v < lo) lo = v;
    if (v > hi) hi = v;
  }
  return [lo, hi];
}
// The smallest overlap along any axis: positive when the hulls interpenetrate, zero when they touch, negative
// (the gap) when they are apart. `lift` raises the first hull along Y.
export function overlap(a, b, lift = 0) {
  // boxes apart on some axis: separated by at least the gap on that axis, which is all the caller needs to know
  const boxGaps = [b.min[0] - a.max[0], a.min[0] - b.max[0], b.min[2] - a.max[2], a.min[2] - b.max[2], b.min[1] - a.max[1] - lift, a.min[1] + lift - b.max[1]];
  const apart = Math.max(...boxGaps);
  if (apart > 0) return -apart;
  if (!a.axesCache || a.axesCache.b !== b) a.axesCache = { b, axes: axesOf(a, b) };
  let best = Infinity;
  for (const axis of a.axesCache.axes) {
    const [alo, ahi] = range(a, axis, lift), [blo, bhi] = range(b, axis, 0);
    const o = Math.min(ahi, bhi) - Math.max(alo, blo);
    if (o < best) best = o;
    if (best < 0) break;
  }
  return best;
}

// How far apart two pieces are along Y: negative when they interpenetrate (that is how far the first must be
// lifted to clear the second), positive when they are apart (how far it would have to come down to touch), never
// more than `limit` in either direction.
export function verticalClearance(a, b, limit = 0.06) {
  const boxGap = Math.max(b.min[1] - a.max[1], a.min[1] - b.max[1]);
  if (boxGap > limit) return boxGap;
  if (overlap(a, b) >= 0) {
    // least lift that clears
    let lo = 0, hi = limit;
    if (overlap(a, b, hi) >= 0) return -limit;
    for (let it = 0; it < 18; it++) {
      const mid = (lo + hi) / 2;
      if (overlap(a, b, mid) >= 0) lo = mid;
      else hi = mid;
    }
    return -hi;
  }
  // separated: the least lift of the second that brings it up to the first
  let lo = 0, hi = limit;
  if (overlap(b, a, hi) < 0) return hi;
  for (let it = 0; it < 18; it++) {
    const mid = (lo + hi) / 2;
    if (overlap(b, a, mid) >= 0) hi = mid;
    else lo = mid;
  }
  return hi;
}

// The height at which a piece set down over `supports` first touches one of them or the floor. The piece is
// given in place as far as x and z go (its own y is kept), and is lifted as a whole; the result is the lift at
// which it just fails to overlap anything, so that at that height it rests with a gap of well under a millimetre.
export function dropHeight(piece, supports, { start = 1.2, floor = 0, step = 0.04 } = {}) {
  const near = supports.filter((s) => s.max[0] > piece.min[0] - 0.01 && s.min[0] < piece.max[0] + 0.01 && s.max[2] > piece.min[2] - 0.01 && s.min[2] < piece.max[2] + 0.01);
  const blocked = (lift) => piece.min[1] + lift < floor || near.some((s) => overlap(piece, s, lift) >= 0);
  let hi = start - piece.min[1];
  if (blocked(hi)) return null;
  let lo = hi - step, guard = 0;
  while (!blocked(lo) && guard++ < 500) (hi = lo), (lo -= step);
  if (guard >= 500) return null;
  for (let it = 0; it < 20; it++) {
    const mid = (lo + hi) / 2;
    if (blocked(mid)) lo = mid;
    else hi = mid;
  }
  return (lo + hi) / 2;
}

// A piece set down where it touches: the piece of the points (in place as far as x and z go, at their own y)
// raised by the lift dropHeight() finds, so that its hull is where it will be drawn. Returns null when there is
// nothing for it to land on within reach.
export function settle(points, tris, name, supports, options) {
  const probe = makePiece(points, tris, name);
  const lift = dropHeight(probe, supports, options);
  if (lift === null) return null;
  if (Math.abs(lift) < 1e-12) return probe;
  const lifted = new Float64Array(points.length);
  for (let i = 1; i < lifted.length; i += 3) lifted[i] = points[i] + lift;
  for (let i = 0; i < lifted.length; i += 3) (lifted[i] = points[i]), (lifted[i + 2] = points[i + 2]);
  return makePiece(lifted, tris, name);
}

// The height at which a piece set down over `supports` first touches one of them or the floor, judged by the
// surfaces themselves and not by their hulls: the hull of a faceted lump is larger than the lump, and set down
// by its hull the lump would hang in the air over its neighbours. The lift is the least at which nothing meets.
export function dropToTouch(piece, supports, { start = 1.2, floor = 0, step = 0.02, reach = 0.012 } = {}) {
  const near = supports.filter((s) => s.max[0] > piece.min[0] - reach && s.min[0] < piece.max[0] + reach && s.max[2] > piece.min[2] - reach && s.min[2] < piece.max[2] + reach);
  const cache = new Map();
  // the lifted piece at each height asked for, made once
  const at = (lift) => {
    const key = Math.round(lift * 1e12);
    if (!cache.has(key)) cache.set(key, liftedPiece(piece, lift));
    return cache.get(key);
  };
  const blocked = (lift) => piece.min[1] + lift < floor || near.some((s) => overlap(at(lift), s) >= 0 && meshesIntersect(at(lift), s) > 0);
  // the hulls come down first: by its hull the piece never rests lower than by its surface, and mostly within a
  // few centimetres of it
  const byHull = dropHeight(piece, supports, { start, floor, step });
  let hi = byHull === null ? start - piece.min[1] : byHull;
  // by its hull it may sit a hair below the floor or inside a support: lift it clear by micrometres
  for (let nudge = 0; blocked(hi) && nudge < 64; nudge++) hi += 1e-6;
  if (blocked(hi)) return null;
  let lo = hi - 0.004, guard = 0;
  while (!blocked(lo) && guard++ < 500) (hi = lo), (lo -= 0.004);
  if (guard >= 500) return null;
  for (let it = 0; it < 26; it++) {
    const mid = (lo + hi) / 2;
    if (blocked(mid)) lo = mid;
    else hi = mid;
  }
  return hi;
}

// A piece set down where its surface touches: the piece of the points (in place as far as x and z go, at their
// own y) raised by the lift dropToTouch() finds. Returns null when nothing is met within reach.
export function settleTouch(points, tris, name, supports, options) {
  const probe = makePiece(points, tris, name);
  const lift = dropToTouch(probe, supports, options);
  if (lift === null) return null;
  return Math.abs(lift) < 1e-12 ? probe : liftedPiece(probe, lift);
}

// The other way round for something that hangs: the piece is brought up from `from` until it just touches a
// support above it, and stays there with a gap of well under a millimetre. Returns null when nothing is met.
export function raiseHeight(piece, supports, { from = -0.3, step = 0.04 } = {}) {
  const near = supports.filter((s) => s.max[0] > piece.min[0] - 0.01 && s.min[0] < piece.max[0] + 0.01 && s.max[2] > piece.min[2] - 0.01 && s.min[2] < piece.max[2] + 0.01);
  const touches = (lift) => near.some((s) => overlap(piece, s, lift) >= 0);
  let lo = from - piece.min[1];
  if (touches(lo)) return null;
  let hi = lo, guard = 0;
  do (hi = lo), (lo += step);
  while (!touches(lo) && guard++ < 500);
  if (guard >= 500) return null;
  for (let it = 0; it < 20; it++) {
    const mid = (lo + hi) / 2;
    if (touches(mid)) lo = mid;
    else hi = mid;
  }
  return (lo + hi) / 2;
}

// Hangs the piece (points in place as far as x and z go) under the first thing it meets above `from`.
export function hang(points, tris, name, supports, options) {
  const probe = makePiece(points, tris, name);
  const lift = raiseHeight(probe, supports, options);
  if (lift === null) return null;
  if (Math.abs(lift) < 1e-12) return probe;
  const lifted = new Float64Array(points.length);
  for (let i = 0; i < lifted.length; i += 3) (lifted[i] = points[i]), (lifted[i + 1] = points[i + 1] + lift), (lifted[i + 2] = points[i + 2]);
  return makePiece(lifted, tris, name);
}

// The least lift (along +Y, at most `limit`) after which the first hull no longer touches or overlaps the second;
// null when they do not meet to begin with, or still do after the limit. This is how far something caught on
// another has to come up before it only touches it: a pair of tongs settling with its reins over a peg.
export function liftToClear(a, b, limit = 0.3) {
  if (overlap(a, b) < 0) return null;
  const clearance = verticalClearance(a, b, limit);
  return clearance < 0 ? -clearance : null;
}

// A piece moved along Y in place, as a new piece (after dropHeight() or raiseHeight() said how far).
export function liftedPiece(piece, lift) {
  if (Math.abs(lift) < 1e-12) return piece;
  const points = new Float64Array(piece.points.length);
  for (let i = 0; i < points.length; i += 3) (points[i] = piece.points[i]), (points[i + 1] = piece.points[i + 1] + lift), (points[i + 2] = piece.points[i + 2]);
  return makePiece(points, piece.tris, piece.name);
}

// ---- true intersections of two triangle meshes (whatever their shape): an edge of one crossing a face of the
// other, or a corner of one inside the other. Only pairs whose boxes overlap are worth asking.
function pointInside(piece, p) {
  // parity of the hits of a ray in an unlikely direction
  const dir = norm([0.3137, 0.6711, 0.6741]);
  let inside = false;
  for (let t = 0; t < piece.tris.length / 3; t++) {
    const a = [piece.points[piece.tris[t * 3] * 3], piece.points[piece.tris[t * 3] * 3 + 1], piece.points[piece.tris[t * 3] * 3 + 2]], b = [piece.points[piece.tris[t * 3 + 1] * 3], piece.points[piece.tris[t * 3 + 1] * 3 + 1], piece.points[piece.tris[t * 3 + 1] * 3 + 2]], c = [piece.points[piece.tris[t * 3 + 2] * 3], piece.points[piece.tris[t * 3 + 2] * 3 + 1], piece.points[piece.tris[t * 3 + 2] * 3 + 2]];
    const e1 = sub(b, a), e2 = sub(c, a), h = cross(dir, e2), det = dot(e1, h);
    if (Math.abs(det) < 1e-14) continue;
    const f = 1 / det, s = sub(p, a), u = f * dot(s, h);
    if (u < 0 || u > 1) continue;
    const q = cross(s, e1), v = f * dot(dir, q);
    if (v < 0 || u + v > 1) continue;
    if (f * dot(e2, q) > 1e-9) inside = !inside;
  }
  return inside;
}
const edgesOf = (piece) => {
  const set = new Set(), out = [];
  for (let t = 0; t < piece.tris.length / 3; t++)
    for (let k = 0; k < 3; k++) {
      const u = piece.tris[t * 3 + k], v = piece.tris[t * 3 + ((k + 1) % 3)], key = u < v ? u + ',' + v : v + ',' + u;
      if (!set.has(key)) (set.add(key), out.push([u, v]));
    }
  return out;
};
// Returns the number of crossings found (0 when the surfaces do not meet and neither holds a corner of the other).
export function meshesIntersect(a, b) {
  if (a.max[0] < b.min[0] || b.max[0] < a.min[0] || a.max[1] < b.min[1] || b.max[1] < a.min[1] || a.max[2] < b.min[2] || b.max[2] < a.min[2]) return 0;
  const P = (piece, i) => [piece.points[i * 3], piece.points[i * 3 + 1], piece.points[i * 3 + 2]];
  let crossings = 0;
  const edgesA = edgesOf(a), edgesB = edgesOf(b);
  // the box of every triangle, made once per piece: an edge is only tried against the triangles whose box it enters
  const boxesOf = (piece) => {
    if (!piece.boxes) {
      piece.boxes = new Float64Array((piece.tris.length / 3) * 6);
      for (let t = 0; t < piece.tris.length / 3; t++)
        for (let k = 0; k < 3; k++) {
          const p = P(piece, piece.tris[t * 3 + k]);
          for (let c = 0; c < 3; c++) {
            const lo = t * 6 + c, hi = lo + 3;
            if (k === 0 || p[c] < piece.boxes[lo]) piece.boxes[lo] = p[c];
            if (k === 0 || p[c] > piece.boxes[hi]) piece.boxes[hi] = p[c];
          }
        }
    }
    return piece.boxes;
  };
  const count = (piece, edges, other) => {
    const boxes = boxesOf(piece);
    for (const [u, v] of edges) {
      const p = P(other, u), q = P(other, v), d = sub(q, p);
      const lo = [Math.min(p[0], q[0]) - 1e-9, Math.min(p[1], q[1]) - 1e-9, Math.min(p[2], q[2]) - 1e-9], hi = [Math.max(p[0], q[0]) + 1e-9, Math.max(p[1], q[1]) + 1e-9, Math.max(p[2], q[2]) + 1e-9];
      for (let t = 0; t < piece.tris.length / 3; t++) {
        if (boxes[t * 6] > hi[0] || boxes[t * 6 + 3] < lo[0] || boxes[t * 6 + 1] > hi[1] || boxes[t * 6 + 4] < lo[1] || boxes[t * 6 + 2] > hi[2] || boxes[t * 6 + 5] < lo[2]) continue;
        const a0 = P(piece, piece.tris[t * 3]), b0 = P(piece, piece.tris[t * 3 + 1]), c0 = P(piece, piece.tris[t * 3 + 2]);
        const e1 = sub(b0, a0), e2 = sub(c0, a0), h = cross(d, e2), det = dot(e1, h);
        if (Math.abs(det) < 1e-14) continue;
        const f = 1 / det, s = sub(p, a0), u1 = f * dot(s, h);
        if (u1 < -1e-9 || u1 > 1 + 1e-9) continue;
        const qq = cross(s, e1), v1 = f * dot(d, qq);
        if (v1 < -1e-9 || u1 + v1 > 1 + 1e-9) continue;
        const dist = f * dot(e2, qq);
        if (dist > 1e-6 && dist < 1 - 1e-6) crossings++;
      }
    }
  };
  count(a, edgesB, b);
  count(b, edgesA, a);
  if (!crossings) for (let i = 0; i < a.points.length / 3 && !crossings; i++) if (pointInside(b, P(a, i))) crossings++;
  if (!crossings) for (let i = 0; i < b.points.length / 3 && !crossings; i++) if (pointInside(a, P(b, i))) crossings++;
  return crossings;
}

// ---- distances on the true surface
function pointTriangle(p, a, b, c) {
  const ab = sub(b, a), ac = sub(c, a), ap = sub(p, a);
  const d1 = dot(ab, ap), d2 = dot(ac, ap);
  if (d1 <= 0 && d2 <= 0) return Math.hypot(...ap);
  const bp = sub(p, b);
  const d3 = dot(ab, bp), d4 = dot(ac, bp);
  if (d3 >= 0 && d4 <= d3) return Math.hypot(...bp);
  const vc = d1 * d4 - d3 * d2;
  if (vc <= 0 && d1 >= 0 && d3 <= 0) return Math.hypot(...sub(p, [a[0] + ab[0] * (d1 / (d1 - d3)), a[1] + ab[1] * (d1 / (d1 - d3)), a[2] + ab[2] * (d1 / (d1 - d3))]));
  const cp = sub(p, c);
  const d5 = dot(ab, cp), d6 = dot(ac, cp);
  if (d6 >= 0 && d5 <= d6) return Math.hypot(...cp);
  const vb = d5 * d2 - d1 * d6;
  if (vb <= 0 && d2 >= 0 && d6 <= 0) return Math.hypot(...sub(p, [a[0] + ac[0] * (d2 / (d2 - d6)), a[1] + ac[1] * (d2 / (d2 - d6)), a[2] + ac[2] * (d2 / (d2 - d6))]));
  const va = d3 * d6 - d5 * d4;
  if (va <= 0 && d4 - d3 >= 0 && d5 - d6 >= 0) return Math.hypot(...sub(p, [b[0] + (c[0] - b[0]) * ((d4 - d3) / (d4 - d3 + d5 - d6)), b[1] + (c[1] - b[1]) * ((d4 - d3) / (d4 - d3 + d5 - d6)), b[2] + (c[2] - b[2]) * ((d4 - d3) / (d4 - d3 + d5 - d6))]));
  const denom = 1 / (va + vb + vc);
  const v = vb * denom, w = vc * denom;
  return Math.hypot(p[0] - a[0] - ab[0] * v - ac[0] * w, p[1] - a[1] - ab[1] * v - ac[1] * w, p[2] - a[2] - ab[2] * v - ac[2] * w);
}
function segmentSegment(p1, q1, p2, q2) {
  const d1 = sub(q1, p1), d2 = sub(q2, p2), r = sub(p1, p2);
  const a = dot(d1, d1), e = dot(d2, d2), f = dot(d2, r);
  let s, t;
  if (a <= EPS && e <= EPS) return Math.hypot(...r);
  if (a <= EPS) (s = 0), (t = Math.max(0, Math.min(1, f / e)));
  else {
    const c = dot(d1, r);
    if (e <= EPS) (t = 0), (s = Math.max(0, Math.min(1, -c / a)));
    else {
      const b = dot(d1, d2), denom = a * e - b * b;
      s = denom > EPS ? Math.max(0, Math.min(1, (b * f - c * e) / denom)) : 0;
      t = (b * s + f) / e;
      if (t < 0) (t = 0), (s = Math.max(0, Math.min(1, -c / a)));
      else if (t > 1) (t = 1), (s = Math.max(0, Math.min(1, (b - c) / a)));
    }
  }
  return Math.hypot(r[0] + d1[0] * s - d2[0] * t, r[1] + d1[1] * s - d2[1] * t, r[2] + d1[2] * s - d2[2] * t);
}
// The distance between the triangle surfaces of two pieces (not of their hulls): the nearest corner to a
// triangle of the other, or the nearest pair of edges.
export function surfaceGap(a, b) {
  const A = (i) => [a.points[i * 3], a.points[i * 3 + 1], a.points[i * 3 + 2]], B = (i) => [b.points[i * 3], b.points[i * 3 + 1], b.points[i * 3 + 2]];
  let best = Infinity;
  for (let t = 0; t < b.tris.length / 3; t++)
    for (let i = 0; i < a.points.length / 3; i++) {
      const d = pointTriangle(A(i), B(b.tris[t * 3]), B(b.tris[t * 3 + 1]), B(b.tris[t * 3 + 2]));
      if (d < best) best = d;
    }
  for (let t = 0; t < a.tris.length / 3; t++)
    for (let i = 0; i < b.points.length / 3; i++) {
      const d = pointTriangle(B(i), A(a.tris[t * 3]), A(a.tris[t * 3 + 1]), A(a.tris[t * 3 + 2]));
      if (d < best) best = d;
    }
  if (best > 0.02) return best;
  // edges only matter when the surfaces are close: a crossing pair of edges whose ends are further away
  const edges = (p) => {
    const set = new Set(), out = [];
    for (let t = 0; t < p.tris.length / 3; t++)
      for (let k = 0; k < 3; k++) {
        const u = p.tris[t * 3 + k], v = p.tris[t * 3 + ((k + 1) % 3)], key = u < v ? u + ',' + v : v + ',' + u;
        if (!set.has(key)) set.add(key), out.push([u, v]);
      }
    return out;
  };
  const ea = edges(a), eb = edges(b);
  for (const [u1, v1] of ea)
    for (const [u2, v2] of eb) {
      const d = segmentSegment(A(u1), A(v1), B(u2), B(v2));
      if (d < best) best = d;
    }
  return best;
}
// Distance from a point to the triangles of a piece.
export function distanceToSurface(piece, p) {
  let best = Infinity;
  for (let t = 0; t < piece.tris.length / 3; t++) {
    const d = pointTriangle(p, [piece.points[piece.tris[t * 3] * 3], piece.points[piece.tris[t * 3] * 3 + 1], piece.points[piece.tris[t * 3] * 3 + 2]], [piece.points[piece.tris[t * 3 + 1] * 3], piece.points[piece.tris[t * 3 + 1] * 3 + 1], piece.points[piece.tris[t * 3 + 1] * 3 + 2]], [piece.points[piece.tris[t * 3 + 2] * 3], piece.points[piece.tris[t * 3 + 2] * 3 + 1], piece.points[piece.tris[t * 3 + 2] * 3 + 2]]);
    if (d < best) best = d;
  }
  return best;
}

// ---- rays. Every intersection of a ray with the triangles, nearest first, with the facing side of the triangle.
export function rayHits(pos, idx, origin, dir, { both = true } = {}) {
  const hits = [];
  for (let t = 0; t < idx.length / 3; t++) {
    const a = [pos[idx[t * 3] * 3], pos[idx[t * 3] * 3 + 1], pos[idx[t * 3] * 3 + 2]], b = [pos[idx[t * 3 + 1] * 3], pos[idx[t * 3 + 1] * 3 + 1], pos[idx[t * 3 + 1] * 3 + 2]], c = [pos[idx[t * 3 + 2] * 3], pos[idx[t * 3 + 2] * 3 + 1], pos[idx[t * 3 + 2] * 3 + 2]];
    const e1 = sub(b, a), e2 = sub(c, a), h = cross(dir, e2), det = dot(e1, h);
    if (Math.abs(det) < 1e-12) continue;
    const f = 1 / det, s = sub(origin, a), u = f * dot(s, h);
    if (u < -1e-9 || u > 1 + 1e-9) continue;
    const q = cross(s, e1), v = f * dot(dir, q);
    if (v < -1e-9 || u + v > 1 + 1e-9) continue;
    const d = f * dot(e2, q);
    if (d < 1e-7) continue;
    const nn = norm(cross(e1, e2));
    if (!both && dot(nn, dir) > 0) continue;
    hits.push({ t: d, u, v, side: dot(nn, dir) < 0 ? 1 : -1, n: nn });
  }
  return hits.sort((x, y) => x.t - y.t);
}
export { sub, cross, dot, norm };
// For the verifier: whether a point lies inside a closed piece, and the edges of its surface.
export { pointInside, edgesOf };
