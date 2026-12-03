// A tiny signed-distance-field toolkit: primitives, a shape builder with
// per-primitive materials, and a sampler that turns a shape's surface into
// oriented surfels (position + normal) on a regular grid.
//
// It is evaluated millions of times per bake, so the primitives avoid
// Math.hypot and the builder culls bounded parts with squared distances.

export type DistFn = (x: number, y: number, z: number) => number;
export type Vec3 = readonly [number, number, number];

const len = (x: number, y: number, z: number): number => Math.sqrt(x * x + y * y + z * z);
const len2 = (x: number, y: number): number => Math.sqrt(x * x + y * y);

export const sphere = (cx: number, cy: number, cz: number, r: number): DistFn => (x, y, z) => len(x - cx, y - cy, z - cz) - r;

export const ellipsoid = (cx: number, cy: number, cz: number, rx: number, ry: number, rz: number): DistFn => (x, y, z) => {
  const px = x - cx, py = y - cy, pz = z - cz;
  const k0 = len(px / rx, py / ry, pz / rz);
  const k1 = len(px / (rx * rx), py / (ry * ry), pz / (rz * rz));
  return k1 < 1e-9 ? -Math.min(rx, ry, rz) : (k0 * (k0 - 1)) / k1;
};

/** Capsule whose radius goes from r1 at a to r2 at b. */
export const cone = (a: Vec3, b: Vec3, r1: number, r2: number): DistFn => {
  const bx = b[0] - a[0], by = b[1] - a[1], bz = b[2] - a[2];
  const bb = bx * bx + by * by + bz * bz;
  return (x, y, z) => {
    const px = x - a[0], py = y - a[1], pz = z - a[2];
    let t = (px * bx + py * by + pz * bz) / bb;
    t = t < 0 ? 0 : t > 1 ? 1 : t;
    return len(px - bx * t, py - by * t, pz - bz * t) - (r1 + (r2 - r1) * t);
  };
};

/** Adds g(x, y, z) to a shape's distance, for rough surfaces. */
export const displace = (f: DistFn, g: DistFn): DistFn => (x, y, z) => f(x, y, z) + g(x, y, z);

/** Rounded box: centre, half sizes, corner radius. */
export const box = (cx: number, cy: number, cz: number, hx: number, hy: number, hz: number, r = 0): DistFn => (x, y, z) => {
  const qx = Math.abs(x - cx) - hx + r, qy = Math.abs(y - cy) - hy + r, qz = Math.abs(z - cz) - hz + r;
  const ox = Math.max(qx, 0), oy = Math.max(qy, 0), oz = Math.max(qz, 0);
  const mx = Math.max(qx, qy, qz);
  return len(ox, oy, oz) + Math.min(mx, 0) - r;
};

/** Upright capped cylinder: centre, radius, half height, edge radius. */
export const cyl = (cx: number, cy: number, cz: number, radius: number, halfH: number, r = 0): DistFn => (x, y, z) => {
  const dx = len2(x - cx, z - cz) - radius + r, dy = Math.abs(y - cy) - halfH + r;
  return len2(Math.max(dx, 0), Math.max(dy, 0)) + Math.min(Math.max(dx, dy), 0) - r;
};

/** Evaluates f at the query point rotated about the y axis through (cx, cy, cz). */
export const yawed = (cx: number, _cy: number, cz: number, yaw: number, f: DistFn): DistFn => {
  const c = Math.cos(yaw), s = Math.sin(yaw);
  return (x, y, z) => {
    const px = x - cx, pz = z - cz;
    return f(cx + c * px + s * pz, y, cz - s * px + c * pz);
  };
};

const smin = (a: number, b: number, k: number) => {
  if (k <= 0) return a < b ? a : b;
  const h = Math.max(k - Math.abs(a - b), 0) / k;
  return Math.min(a, b) - h * h * k * 0.25;
};

/** A bounding sphere for culling: centre x, y, z and radius. */
type Bound = [number, number, number, number];

interface Part { f: DistFn; mat: number; k: number; b: Bound | null }

export interface Shape {
  /** bound(cx, cy, cz, r): bounding sphere for the primitives added next. */
  bound(cx?: number, cy?: number, cz?: number, r?: number): Shape;
  /** Unions a shape; blend rounds the join with what is already there. */
  add(f: DistFn, mat?: number, k?: number): Shape;
  /** Carves a shape out; the carved surface gets that material. */
  sub(f: DistFn, mat?: number): Shape;
  dist(x: number, y: number, z: number): number;
  mat(x: number, y: number, z: number): number;
}

export function shape(): Shape {
  const adds: Part[] = [], subs: Part[] = [];
  let bound: Bound | null = null;
  // true when the point is further than reach from the bounding sphere
  const beyond = (b: Bound, x: number, y: number, z: number, reach: number): boolean => {
    if (reach < 0) return false;
    const dx = x - b[0], dy = y - b[1], dz = z - b[2];
    return dx * dx + dy * dy + dz * dz > reach * reach;
  };
  const api: Shape = {
    bound(cx, cy, cz, r) { bound = cx === undefined ? null : [cx as number, cy as number, cz as number, r as number]; return api; },
    add(f, mat = 0, k = 0) { adds.push({ f, mat, k, b: bound }); return api; },
    sub(f, mat = 0) { subs.push({ f, mat, b: bound, k: 0 }); return api; },
    dist(x, y, z) {
      let d = 1e9;
      for (let i = 0; i < adds.length; i++) {
        const a = adds[i];
        if (a.b && beyond(a.b, x, y, z, d + a.k + a.b[3])) continue;
        d = smin(d, a.f(x, y, z), a.k);
      }
      for (let i = 0; i < subs.length; i++) {
        const u = subs[i];
        if (u.b && beyond(u.b, x, y, z, 0.05 + u.b[3])) continue;
        const s = -u.f(x, y, z);
        if (s > d) d = s;
      }
      return d;
    },
    mat(x, y, z) {
      let best = 1e9, m = 0;
      for (const a of adds) {
        if (a.b && beyond(a.b, x, y, z, best + a.b[3])) continue;
        const d = a.f(x, y, z);
        if (d < best) { best = d; m = a.mat; }
      }
      for (const s of subs) {
        if (s.b && beyond(s.b, x, y, z, 0.05 + s.b[3])) continue;
        if (-s.f(x, y, z) > best - 1e-3) return s.mat;
      }
      return m;
    },
  };
  return api;
}

export interface SampleOptions {
  ao?: boolean;
  refine?: boolean;
  /**
   * How far out along the normal, in multiples of h, the sampler looks for
   * nearby geometry when estimating ambient occlusion. Short probes (the
   * default, for models) pick up surface roughness as occlusion; a baked
   * world with fine relief reads cleaner with longer ones.
   */
  aoProbes?: readonly number[];
}

/** Oriented surfels: position, unit normal, ambient occlusion, material. */
export interface Sampled {
  count: number;
  position: Float32Array;
  normal: Float32Array;
  ao: Float32Array;
  mat: Uint8Array;
}

/**
 * Samples the zero level set of `sh` on a grid of spacing h inside
 * [min, max]. Each cell the surface passes through yields one surfel,
 * nudged onto the surface. `ao` and `refine` can be switched off for
 * speed when the result is lit every frame anyway.
 */
export function sampleSurface(sh: Shape, min: Vec3, max: Vec3, h: number, { ao = true, refine = true, aoProbes = [2, 5, 10] }: SampleOptions = {}): Sampled {
  const p: number[] = [], n: number[] = [], occ: number[] = [], mat: number[] = [];
  const B = 4, bh = B * h;
  const e = h * 0.5;
  const gx = [0, 0, 0];
  const grad = (x: number, y: number, z: number): number => {
    gx[0] = sh.dist(x + e, y, z) - sh.dist(x - e, y, z);
    gx[1] = sh.dist(x, y + e, z) - sh.dist(x, y - e, z);
    gx[2] = sh.dist(x, y, z + e) - sh.dist(x, y, z - e);
    return len(gx[0], gx[1], gx[2]) / (2 * e) || 1;
  };
  for (let bz = min[2]; bz < max[2]; bz += bh)
    for (let by = min[1]; by < max[1]; by += bh)
      for (let bx = min[0]; bx < max[0]; bx += bh) {
        // skip blocks that are clearly far from the surface
        if (Math.abs(sh.dist(bx + bh / 2, by + bh / 2, bz + bh / 2)) > bh * 1.6) continue;
        for (let k = 0; k < B; k++)
          for (let j = 0; j < B; j++)
            for (let i = 0; i < B; i++) {
              let x = bx + (i + 0.5) * h, y = by + (j + 0.5) * h, z = bz + (k + 0.5) * h;
              let d = sh.dist(x, y, z);
              if (Math.abs(d) > h * 1.2) continue;
              let gl = grad(x, y, z);
              if (Math.abs(d) / gl > h * 0.6) continue;
              // Newton steps onto the surface
              for (let it = 0; it < (refine ? 2 : 0); it++) {
                const s = d / (gl * gl) / (2 * e);
                x -= gx[0] * s; y -= gx[1] * s; z -= gx[2] * s;
                d = sh.dist(x, y, z);
                gl = grad(x, y, z);
              }
              const inv = 1 / (gl * 2 * e);
              const nx = gx[0] * inv, ny = gx[1] * inv, nz = gx[2] * inv;
              // how much closer the surface is than it should be when stepping out along the normal
              let o = 0;
              if (ao) for (const s of aoProbes) {
                const dd = sh.dist(x + nx * s * h, y + ny * s * h, z + nz * s * h);
                o += Math.max(0, 1 - dd / (s * h));
              }
              p.push(x, y, z);
              n.push(nx, ny, nz);
              occ.push(ao ? Math.max(0, 1 - o / (0.733 * aoProbes.length)) : 1);
              mat.push(sh.mat(x, y, z));
            }
      }
  return {
    count: mat.length,
    position: new Float32Array(p),
    normal: new Float32Array(n),
    ao: new Float32Array(occ),
    mat: new Uint8Array(mat),
  };
}
