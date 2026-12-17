// Shape construction for the yard props on top of the third batch's Shell: boards with chamfered edges that can
// be bent, profiles revolved about an axis (wheels, hubs, rings), rods swept along a path (reins, pokers, spokes)
// and faceted lumps with cupped facets (ore and coal). Every helper writes corners with texture coordinates in
// metres inside named patches; the build resolves them against the atlas.
import { TAU } from '../red-iron-forge-props/mesh.mjs';
import { convexHull, cross, dot, norm, sub } from './solid.mjs';
import { hash } from '../red-iron-forge-props/atlas.mjs';

// What a Shell holds, as a plain triangle mesh (points and triangles) that the overlap and contact questions in
// solid.mjs can be asked of; the texture coordinates are left out.
export function shellMesh(shell) {
  const tris = [];
  for (let f = 0; f < shell.faces.length / 12; f++) tris.push(shell.faces[f * 12], shell.faces[f * 12 + 4], shell.faces[f * 12 + 8]);
  return { points: Float64Array.from(shell.xyz), tris: Uint32Array.from(tris) };
}
// Moves every point of a shell.
export function moveShell(shell, by) {
  for (let i = 0; i < shell.xyz.length; i += 3) (shell.xyz[i] += by[0]), (shell.xyz[i + 1] += by[1]), (shell.xyz[i + 2] += by[2]);
  return shell;
}
// A closed loft through rings of the same point count: rings [[x, y, z], ...] each, the first and the last
// closed by a fan. u runs along the loft (metres), v along each ring (metres from its first point).
export function loft(shell, { rings, patch, caps = [null, null], uShift = 0, along = null }) {
  const rows = rings.map((ring, r) => {
    const v = [0];
    for (let i = 1; i <= ring.length; i++) v.push(v[i - 1] + Math.hypot(...sub(ring[i % ring.length], ring[i - 1])));
    const row = ring.map((p, i) => shell.corner(p[0], p[1], p[2], typeof patch === 'function' ? patch(r, i) : patch, (along ? along[r] : r) + uShift, v[i]));
    row.push(shell.corner(ring[0][0], ring[0][1], ring[0][2], typeof patch === 'function' ? patch(r, 0) : patch, (along ? along[r] : r) + uShift, v[ring.length]));
    return row;
  });
  shell.strip(rows);
  caps.forEach((cap, end) => {
    if (!cap) return;
    const ring = end ? rows[rows.length - 1] : rows[0].slice().reverse(), last = end ? rings.length - 1 : 0;
    const centre = rings[last].reduce((sum, p) => [sum[0] + p[0] / rings[last].length, sum[1] + p[1] / rings[last].length, sum[2] + p[2] / rings[last].length], [0, 0, 0]);
    shell.fan(ring, cap, centre, () => [0.01, 0.01]);
  });
  return shell;
}

// A frame: an origin and three unit vectors at right angles. u runs along a piece, v across its face, w through it.
export function frame(origin, u, v) {
  const U = norm(u), k = dot(v, U);
  const V = norm([v[0] - U[0] * k, v[1] - U[1] * k, v[2] - U[2] * k]);
  return { origin, u: U, v: V, w: cross(U, V) };
}
export const local = (f, a, b, c) => [f.origin[0] + f.u[0] * a + f.v[0] * b + f.w[0] * c, f.origin[1] + f.u[1] * a + f.v[1] * b + f.w[1] * c, f.origin[2] + f.u[2] * a + f.v[2] * b + f.w[2] * c];
export const rotateY = (v, yaw) => [v[0] * Math.cos(yaw) - v[2] * Math.sin(yaw), v[1], v[0] * Math.sin(yaw) + v[2] * Math.cos(yaw)];

// A board: `length` along u, `width` along v and `thick` along w of the frame, its four long edges chamfered.
// `warp(a, b, c)` may bend it in its own coordinates. The outer face (+w), the inner face (−w), the two long
// edges and the two ends take their patches from `patches`; the chamfers continue the face beside them.
// The section of a board in its (across, through) plane, going round once: the faces and edges with a chamfer
// between each. Texture v is measured from the same side on every part (across on the faces, from the inner face
// on the edges); each chamfer carries the patch of the part before it, so that no triangle spans two patches.
export function boardOutline(Wd, T, chamfer, across) {
  const hw = Wd / 2, ht = T / 2, c0 = Math.min(chamfer, hw * 0.6, ht * 0.6);
  const pt = (b, c, tag) => ({ b, c, tag, v: tag === 'outer' || tag === 'inner' ? b + hw : c + ht });
  const outline = [];
  // the whole of the outer face at full thickness, then its chamfer down to the edge
  for (let k = 0; k <= across; k++) outline.push(pt(-hw + c0 + ((Wd - 2 * c0) * k) / across, ht, 'outer'));
  outline.push(pt(hw, ht - c0, 'outer'), pt(hw, ht - c0, 'edgeB'), pt(hw, 0, 'edgeB'), pt(hw, -ht + c0, 'edgeB'));
  outline.push(pt(hw - c0, -ht, 'edgeB'), pt(hw - c0, -ht, 'inner'));
  for (let k = 1; k < across; k++) outline.push(pt(hw - c0 - ((Wd - 2 * c0) * k) / across, -ht, 'inner'));
  outline.push(pt(-hw + c0, -ht, 'inner'), pt(-hw, -ht + c0, 'inner'), pt(-hw, -ht + c0, 'edgeA'), pt(-hw, 0, 'edgeA'), pt(-hw, ht - c0, 'edgeA'));
  outline.push(pt(-hw + c0, ht, 'edgeA')); // the chamfer back up to the first point
  return outline;
}

export function slab(shell, { length: L, width: Wd, thick: T, at: f, chamfer: ch = 0.0025, along = 1, across = 2, warp = null, patches, shift = 0, vShift = 0 }) {
  // shift: where along the board its texture starts (metres), the same everywhere or per face; vShift: the same
  // across it, which picks the board's row out of a bank of boards
  const du = (tag) => (typeof shift === 'number' ? shift : shift[tag] ?? 0);
  const hw = Wd / 2, ht = T / 2;
  const outline = boardOutline(Wd, T, ch, across);
  // a face's patch: a name, or { name, u, vShift } of its own
  const spec = (tag) => {
    const s = patches[tag] ?? patches.outer;
    return typeof s === 'string' ? { name: s } : s;
  };
  const corner = (a, p) => {
    const [x, y, z] = warp ? warp(a, p.b, p.c, p.tag) : [a, p.b, p.c], sp = spec(p.tag);
    return shell.corner(...local(f, x, y, z), sp.name, a + L / 2 + du(p.tag) + (sp.u ?? 0), p.v + (sp.vShift ?? vShift));
  };
  const rows = Array.from({ length: along + 1 }, (_, r) => -L / 2 + (L * r) / along).map((a) => outline.map((p) => corner(a, p)));
  shell.strip(rows);
  // the ends: one corner per outline position, fanned from the centre
  for (const [which, a] of [[0, -L / 2], [outline.length - 1, L / 2]]) {
    const seen = new Set(), ring = [];
    const walk = which === 0 ? outline : outline.slice(0, -1).reverse();
    for (const p of walk) {
      const key = p.b + ',' + p.c;
      if (seen.has(key)) continue;
      seen.add(key);
      const [x, y, z] = warp ? warp(a, p.b, p.c, 'end') : [a, p.b, p.c];
      ring.push(shell.corner(...local(f, x, y, z), spec('end').name, p.b + hw + du('end') + (spec('end').u ?? 0), p.c + ht + (spec('end').vShift ?? vShift)));
    }
    shell.fan(ring, spec('end').name, local(f, ...(warp ? warp(a, 0, 0, 'end') : [a, 0, 0])), () => [hw + du('end') + (spec('end').u ?? 0), ht + (spec('end').vShift ?? vShift)]);
  }
  return shell;
}

// A leaning post: the same chamfered section, lofted from `foot` to `top` and cut flat at both (the foot
// stands on the ground, the top meets a beam). `along` is the section's across direction and runs level; the
// lean lies in the plane at right angles to it. The outer face is the +through side.
export function post(shell, { foot, top, along, width: Wd, thick: T, chamfer: ch = 0.004, across = 2, patches, rows = 3 }) {
  const outline = boardOutline(Wd, T, ch, across), hw = Wd / 2, ht = T / 2;
  const d = norm(sub(top, foot)), Ld = Math.hypot(...sub(top, foot)), e1 = norm(along), e2 = cross(d, e1);
  const place = (t, p) => {
    let x = foot[0] + (top[0] - foot[0]) * t + e1[0] * p.b + e2[0] * p.c, y = foot[1] + (top[1] - foot[1]) * t + e1[1] * p.b + e2[1] * p.c, z = foot[2] + (top[2] - foot[2]) * t + e1[2] * p.b + e2[2] * p.c;
    if (t === 0 || t === 1) {
      // slide the end along the axis until it lies level
      const lift = ((t === 0 ? foot[1] : top[1]) - y) / d[1];
      (x += d[0] * lift), (y += d[1] * lift), (z += d[2] * lift);
    }
    return [x, y, z];
  };
  const grid = Array.from({ length: rows + 1 }, (_, r) => r / rows).map((t) => outline.map((p) => shell.corner(...place(t, p), patches[p.tag] ?? patches.outer, t * Ld, p.v)));
  shell.strip(grid);
  for (const [t, centre] of [[0, foot], [1, top]]) {
    const seen = new Set(), ring = [];
    const walk = t === 0 ? outline : outline.slice(0, -1).reverse();
    for (const p of walk) {
      const key = p.b + ',' + p.c;
      if (seen.has(key)) continue;
      seen.add(key);
      ring.push(shell.corner(...place(t, p), patches.end ?? patches.outer, p.b + hw, p.c + ht));
    }
    shell.fan(ring, patches.end ?? patches.outer, centre, () => [hw, ht]);
  }
  return shell;
}

// Revolves a closed profile [[radius, axial], ...] about the w axis of the frame; angle is measured from u
// towards v and `phase` puts the first vertex there. u runs along the circumference and wraps after `period`
// metres (the paint repeats over that length), v along the profile.
export function revolve(shell, { profile, at: f, segments = 32, phase = 0, patch, period = null, vShift = 0 }) {
  const n = profile.length, v = [vShift];
  for (let i = 1; i <= n; i++) v.push(v[i - 1] + Math.hypot(profile[i % n][0] - profile[i - 1][0], profile[i % n][1] - profile[i - 1][1]));
  const circ = (period ?? Math.PI * 2 * Math.max(...profile.map((p) => p[0]))) / segments;
  const rows = [];
  for (let i = 0; i <= n; i++) {
    const row = [];
    for (let j = 0; j <= segments; j++) {
      const a = phase + (TAU * j) / segments;
      row.push(shell.corner(...local(f, profile[i % n][0] * Math.cos(a), profile[i % n][0] * Math.sin(a), profile[i % n][1]), patch, j * circ, v[i]));
    }
    rows.push(row);
  }
  shell.strip(rows);
  return { profileLength: v[n], circumference: period ?? circ * segments };
}

// Sweeps a polygon along a polyline of world points. `section(t)` gives the half sizes [across, along `up`] of the
// section, t running from 0 to 1 along the path. The ring starts at `up`; u is the distance along the path.
export function tube(shell, { path, section, up, sides = 8, patch, caps = [null, null], uShift = 0, phase = 0 }) {
  const n = path.length, dist = [0];
  for (let i = 1; i < n; i++) dist.push(dist[i - 1] + Math.hypot(...sub(path[i], path[i - 1])));
  const total = dist[n - 1], rings = [];
  for (let i = 0; i < n; i++) {
    const t0 = Math.max(0, i - 1), t1 = Math.min(n - 1, i + 1);
    const tangent = norm(sub(path[t1], path[t0]));
    const k = dot(up, tangent), n1 = norm([up[0] - tangent[0] * k, up[1] - tangent[1] * k, up[2] - tangent[2] * k]);
    const n2 = cross(tangent, n1);
    const t = total > 0 ? dist[i] / total : 0, [rw, rh] = section(t);
    const row = [];
    for (let j = 0; j <= sides; j++) {
      const a = phase + (TAU * j) / sides;
      row.push(shell.corner(path[i][0] + n1[0] * rh * Math.cos(a) + n2[0] * rw * Math.sin(a), path[i][1] + n1[1] * rh * Math.cos(a) + n2[1] * rw * Math.sin(a), path[i][2] + n1[2] * rh * Math.cos(a) + n2[2] * rw * Math.sin(a), patch, dist[i] + uShift, ((a - phase) / TAU) * Math.PI * (rw + rh)));
    }
    rings.push(row);
  }
  shell.strip(rings);
  caps.forEach((cap, end) => {
    if (!cap) return;
    const ring = end ? rings[n - 1] : rings[0].slice().reverse();
    shell.fan(ring, cap.patch, path[end ? n - 1 : 0], () => [cap.u ?? 0.01, cap.v ?? 0.01]);
  });
  return { length: total };
}

// Points of a lump: `count` directions spread over a sphere with a little jitter, each at a radius of its own,
// and up to `facets` of them pulled flat onto their own planes, so that the hull gets large faces between the
// rounder parts (a broken lump shows a few big fracture faces and rounded, duller remains).
export function lumpPoints({ size, seed, count = 26, facets = 3, flatness = 0.92, roundness = 0.3 }) {
  const pts = [];
  const golden = Math.PI * (3 - Math.sqrt(5));
  for (let i = 0; i < count; i++) {
    const y = 1 - (2 * (i + 0.5)) / count, r = Math.sqrt(Math.max(0, 1 - y * y)), a = i * golden + 0.5 * (hash(i, 0, seed) - 0.5);
    const rad = 1 - roundness * hash(i, 1, seed);
    pts.push([r * Math.cos(a), y, r * Math.sin(a)].map((v) => v * rad));
  }
  for (let k = 0; k < facets; k++) {
    const y = 1 - 2 * (hash(k, 2, seed) * 0.86 + 0.07), r = Math.sqrt(1 - y * y), a = TAU * hash(k, 3, seed);
    const d = norm([r * Math.cos(a), y, r * Math.sin(a)]);
    const plane = flatness * (1 + 0.03 * (hash(k, 4, seed) - 0.5)); // one height for the whole face, so that it ends up flat
    for (const p of pts) {
      const s = dot(p, d);
      if (s > 0.7) for (let c = 0; c < 3; c++) p[c] += (plane - s) * d[c];
    }
  }
  // tilt a little, so that no face of the hull lines up with the world by habit
  const tilt = (hash(0, 5, seed) - 0.5) * 0.5, roll = (hash(1, 5, seed) - 0.5) * 0.5;
  const out = [];
  for (const p of pts) {
    let [x, y, z] = p;
    [y, z] = [y * Math.cos(tilt) - z * Math.sin(tilt), y * Math.sin(tilt) + z * Math.cos(tilt)];
    [x, z] = [x * Math.cos(roll) + z * Math.sin(roll), -x * Math.sin(roll) + z * Math.cos(roll)];
    out.push((x * size[0]) / 2, (y * size[1]) / 2, (z * size[2]) / 2);
  }
  return Float64Array.from(out);
}

// Turns v about the unit axis k by theta (Rodrigues).
export function rotate(v, k, theta) {
  const c = Math.cos(theta), s = Math.sin(theta), kv = cross(k, v), kd = dot(k, v);
  return [v[0] * c + kv[0] * s + k[0] * kd * (1 - c), v[1] * c + kv[1] * s + k[1] * kd * (1 - c), v[2] * c + kv[2] * s + k[2] * kd * (1 - c)];
}

// Turns the points so that the largest flat face of their hull looks the given way, then rolls them about that
// direction: a lump is placed with a fracture face towards the front.
export function faceTowards(points, towards, roll = 0) {
  const hull = convexHull(points);
  const P = (i) => [points[i * 3], points[i * 3 + 1], points[i * 3 + 2]];
  // flat faces: hull triangles grouped by the plane they lie in
  const groups = new Map();
  for (const [a, b, c] of hull.faces) {
    const n = norm(cross(sub(P(b), P(a)), sub(P(c), P(a)))), d = dot(n, P(a));
    const key = n.map((v) => Math.round(v * 1e4)).join(',') + '|' + Math.round(d * 1e4);
    if (!groups.has(key)) groups.set(key, { n, area: 0 });
    groups.get(key).area += Math.hypot(...cross(sub(P(b), P(a)), sub(P(c), P(a)))) / 2;
  }
  const biggest = [...groups.values()].sort((x, y) => y.area - x.area)[0];
  if (!biggest) return points;
  const n = biggest.n, t = norm(towards), axis = cross(n, t), s = Math.hypot(...axis), c0 = dot(n, t);
  const turn = (v) => {
    if (s > 1e-9) return rotate(v, [axis[0] / s, axis[1] / s, axis[2] / s], Math.atan2(s, c0));
    if (c0 > 0) return v;
    // the face looks exactly the other way: turn it round about an axis at right angles to it
    const k = norm(cross(n, Math.abs(n[1]) < 0.9 ? [0, 1, 0] : [1, 0, 0]));
    return rotate(v, k, Math.PI);
  };
  const side = norm(cross(t, Math.abs(t[1]) < 0.9 ? [0, 1, 0] : [1, 0, 0]));
  const out = new Float64Array(points.length);
  for (let i = 0; i < points.length; i += 3) {
    const p = roll ? rotate(turn([points[i], points[i + 1], points[i + 2]]), side, roll) : turn([points[i], points[i + 1], points[i + 2]]);
    (out[i] = p[0]), (out[i + 1] = p[1]), (out[i + 2] = p[2]);
  }
  return out;
}

// A 3-D value noise in [0, 1], for warping lumps.
export function noise3(x, y, z, seed = 0) {
  const ix = Math.floor(x), iy = Math.floor(y), iz = Math.floor(z), fx = x - ix, fy = y - iy, fz = z - iz;
  const sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy), sz = fz * fz * (3 - 2 * fz);
  const h = (a, b, c) => hash(a, b, seed * 1013 + c);
  const L = (a, b, t) => a + (b - a) * t;
  const c00 = L(h(ix, iy, iz), h(ix + 1, iy, iz), sx), c10 = L(h(ix, iy + 1, iz), h(ix + 1, iy + 1, iz), sx);
  const c01 = L(h(ix, iy, iz + 1), h(ix + 1, iy, iz + 1), sx), c11 = L(h(ix, iy + 1, iz + 1), h(ix + 1, iy + 1, iz + 1), sx);
  return L(L(c00, c10, sy), L(c01, c11, sy), sz);
}

// The hull of the points as a triangle mesh whose faces are subdivided `divide` times and warped a little: the
// faces stay flat at their corners, their middles ripple with `rough` and some of them cup inwards by up to
// `cup`, as fractured surfaces do. Hull triangles that lie in one plane make up one face, so that a flat
// fracture is one face with one set of markings. Returns the points, the triangles and, per face, its normal and
// its triangles (for texture coordinates).
export function facetMesh(points, { divide = 2, rough = 0.03, cup = 0, cupShare = 0.5, seed = 0, scale = 14 }) {
  const hull = convexHull(points);
  const out = [...points], tris = [], faces = [];
  const at = (i) => [points[i * 3], points[i * 3 + 1], points[i * 3 + 2]];
  const centre = [0, 1, 2].map((k) => hull.verts.reduce((s, i) => s + points[i * 3 + k], 0) / hull.verts.length);
  const groups = new Map();
  for (const [a, b, c] of hull.faces) {
    const pa = at(a), pb = at(b), pc = at(c);
    const n = norm(cross(sub(pb, pa), sub(pc, pa))), d = dot(n, pa);
    const key = n.map((v) => Math.round(v * 1e5)).join(',') + '|' + Math.round(d * 1e5);
    if (!groups.has(key)) groups.set(key, { n, area: 0, tris: [] });
    const g = groups.get(key);
    (g.area += Math.hypot(...cross(sub(pb, pa), sub(pc, pa))) / 2), g.tris.push([a, b, c]);
  }
  let index = 0;
  for (const g of groups.values()) {
    const n = g.n, depth = cup > 0 && g.area > 0.004 && hash(index, 7, seed) < cupShare ? cup * (0.55 + 0.45 * hash(index, 8, seed)) : 0;
    const mine = [];
    for (const [a, b, c] of g.tris) {
      const A = at(a), B = at(b), C = at(c), grid = new Map();
      const P = (i, j) => {
        const key = i + ',' + j;
        if (grid.has(key)) return grid.get(key);
        const k = divide - i - j, w = [0, 1, 2].map((q) => (A[q] * i + B[q] * j + C[q] * k) / divide);
        const corner = (i === divide) + (j === divide) + (k === divide) > 0;
        if (!corner) {
          // only inwards: the hull's corners stay the outermost points, so that a lump is its hull for the overlap tests
          const f = 1 - rough * noise3(w[0] * scale + 31, w[1] * scale + 7, w[2] * scale + 3, seed);
          for (let q = 0; q < 3; q++) w[q] = centre[q] + (w[q] - centre[q]) * f;
          if (depth && i > 0 && j > 0 && k > 0) for (let q = 0; q < 3; q++) w[q] -= n[q] * depth * ((27 * i * j * k) / divide ** 3);
        }
        const id = out.length / 3;
        out.push(...w);
        grid.set(key, id);
        return id;
      };
      for (let i = 0; i < divide; i++)
        for (let j = 0; i + j < divide; j++) {
          mine.push(tris.length / 3);
          tris.push(P(i, j), P(i + 1, j), P(i, j + 1));
          if (i + j < divide - 1) (mine.push(tris.length / 3), tris.push(P(i + 1, j), P(i + 1, j + 1), P(i, j + 1)));
        }
    }
    faces.push({ n, tris: mine, area: g.area });
    index++;
  }
  return { points: Float64Array.from(out), tris: Uint32Array.from(tris), faces, hull };
}

// Adds a faceted mesh to a shell. Every face takes a flat projection along its own normal. With `fit` the lump's
// whole projection is moved so that it starts at `offset`, in metres (each lump at its own place in the patch, so
// that no two show the same markings); `swap` and `flip` vary it further. Returns the face count.
export function addFacets(shell, mesh, { patch, offset = [0, 0], swap = false, flip = false, fit = true, byAxis = null }) {
  const P = (i) => [mesh.points[i * 3], mesh.points[i * 3 + 1], mesh.points[i * 3 + 2]];
  // two in-plane directions per dominant axis: for a face mostly up or down, x and z
  const axes = [[[0, 0, 1], [0, 1, 0]], [[1, 0, 0], [0, 0, 1]], [[1, 0, 0], [0, 1, 0]]];
  const range = axes.map(() => [Infinity, -Infinity, Infinity, -Infinity]);
  for (let i = 0; i < mesh.points.length / 3; i++) (shell.point(P(i)[0], P(i)[1], P(i)[2]), void 0);
  for (let i = 0; i < mesh.points.length / 3; i++) {
    const p = P(i);
    axes.forEach(([A, B], k) => {
      const a = dot(p, A), b = dot(p, B);
      (range[k][0] = Math.min(range[k][0], a)), (range[k][1] = Math.max(range[k][1], a)), (range[k][2] = Math.min(range[k][2], b)), (range[k][3] = Math.max(range[k][3], b));
    });
  }
  for (const face of mesh.faces) {
    // the face is projected along the axis its normal points along most
    const n = face.n, dominant = [Math.abs(n[0]), Math.abs(n[1]), Math.abs(n[2])].indexOf(Math.max(...[Math.abs(n[0]), Math.abs(n[1]), Math.abs(n[2])]));
    // with `byAxis` the faces looking along x, y and z are each moved into their own part of the patch, so that
    // the paint can treat them differently (dust on what faces up, for instance)
    const [A, B] = axes[dominant], [a0, a1, b0] = range[dominant], shift = byAxis ? byAxis[dominant] : 0;
    const uv = (i) => {
      const p = P(i), first = fit ? (flip ? a1 - dot(p, A) : dot(p, A) - a0) : flip ? offset[0] - dot(p, A) : offset[0] + dot(p, A), second = fit ? dot(p, B) - b0 : dot(p, B);
      return swap ? [offset[0] + second, offset[1] + first + shift] : [offset[0] + first + shift, offset[1] + second];
    };
    for (const t of face.tris) {
      const a = uv(mesh.tris[t * 3]), b = uv(mesh.tris[t * 3 + 1]), c = uv(mesh.tris[t * 3 + 2]);
      shell.tri(shell.at(mesh.tris[t * 3], patch, ...a), shell.at(mesh.tris[t * 3 + 1], patch, ...b), shell.at(mesh.tris[t * 3 + 2], patch, ...c));
    }
  }
  return mesh.faces.length;
}

// Moves, turns (about Y) and tilts a flat list of points about a pivot, giving a new flat list.
export function placed(points, { move = [0, 0, 0], yaw = 0, pivot = [0, 0, 0] }) {
  const c = Math.cos(yaw), s = Math.sin(yaw), out = new Float64Array(points.length);
  for (let i = 0; i < points.length; i += 3) {
    const x = points[i] - pivot[0], z = points[i + 2] - pivot[2];
    (out[i] = pivot[0] + x * c - z * s + move[0]), (out[i + 1] = points[i + 1] + move[1]), (out[i + 2] = pivot[2] + x * s + z * c + move[2]);
  }
  return out;
}

// A flat outline in a plane: corners [[a, b], ...] in order with each corner rounded by its radius, the straight
// parts cut into so many pieces (one count per edge, from each corner to the next). Closed: the last point is
// not the first. `marks` says which outline points belong to each corner's arc.
export function roundedOutline(corners, radii, arcSegments, edgeSegments = null) {
  const n = corners.length, pts = [], marks = [];
  const len = (a, b) => Math.hypot(b[0] - a[0], b[1] - a[1]);
  const clamp01 = (x) => Math.min(1, Math.max(-1, x));
  // tangent points and centres first, since an edge runs from one corner's tangent point to the next one's
  const geo = corners.map((c, i) => {
    const p = corners[(i - 1 + n) % n], nx = corners[(i + 1) % n];
    const toP = [(p[0] - c[0]) / len(p, c), (p[1] - c[1]) / len(p, c)], toN = [(nx[0] - c[0]) / len(c, nx), (nx[1] - c[1]) / len(c, nx)];
    const half = Math.acos(clamp01(toP[0] * toN[0] + toP[1] * toN[1])) / 2;
    const t = radii[i] > 0 ? Math.min(radii[i] / Math.tan(half), (len(p, c) * 0.45) / 1, (len(c, nx) * 0.45) / 1) : 0;
    const r = t * Math.tan(half);
    const bis = [toP[0] + toN[0], toP[1] + toN[1]], bl = Math.hypot(bis[0], bis[1]) || 1;
    return { A: [c[0] + toP[0] * t, c[1] + toP[1] * t], B: [c[0] + toN[0] * t, c[1] + toN[1] * t], C: [c[0] + (bis[0] / bl) * (r / Math.sin(half)), c[1] + (bis[1] / bl) * (r / Math.sin(half))], r };
  });
  for (let i = 0; i < n; i++) {
    const g = geo[i], next = geo[(i + 1) % n], start = pts.length;
    if (g.r > 1e-7) {
      let a0 = Math.atan2(g.A[1] - g.C[1], g.A[0] - g.C[0]), a1 = Math.atan2(g.B[1] - g.C[1], g.B[0] - g.C[0]);
      if (a1 - a0 > Math.PI) a1 -= TAU;
      if (a1 - a0 < -Math.PI) a1 += TAU;
      for (let k = 0; k <= arcSegments[i]; k++) pts.push([g.C[0] + g.r * Math.cos(a0 + ((a1 - a0) * k) / arcSegments[i]), g.C[1] + g.r * Math.sin(a0 + ((a1 - a0) * k) / arcSegments[i])]);
    } else pts.push([corners[i][0], corners[i][1]]);
    marks.push({ first: start, last: pts.length - 1 });
    const count = edgeSegments ? edgeSegments[i] : 1;
    for (let k = 1; k < count; k++) pts.push([g.B[0] + (next.A[0] - g.B[0]) * (k / count), g.B[1] + (next.A[1] - g.B[1]) * (k / count)]);
  }
  return { points: pts, marks };
}
