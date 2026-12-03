// The arena: a circular ruined court on a floating island.
//
// Everything here is a signed-distance shape with a material number, plus a
// paint function that turns material, position and normal into a colour.
// tools/bake-arena.ts samples it into surfels, bakes the light and writes
// public/models/arena.dio; the game only ever loads that file. The constants
// at the top are also the game's collision data, so they live here, next to
// the geometry they describe.
//
// Units are metres. y = 0 is the court floor at the centre, +y is up, the
// camera looks down the -z axis from the +z side.

import { box, cone, cyl, displace, ellipsoid, shape, sphere, yawed, type Shape, type Vec3 } from './sdf';
import { hash3, mix, ridge3, snoise3, sstep, vnoise3, type Rng } from './noise';
import { hexToRgb, type Rgb } from '../palette';

export interface Obstacle { x: number; z: number; r: number }

export const ARENA = {
  /** Outer radius of the court's top slab (expanded to 13.5m for spacious epic Boss battles). */
  radius: 13.5,
  /** The hero cannot walk past this radius; rubble starts outside it. */
  playRadius: 11.1,
} as const;

// The layout below is written for a 9 m island and scaled at the end to the
// radius above, so the proportions stay as authored.
const DESIGN_RADIUS = 9;
const K = ARENA.radius / DESIGN_RADIUS;
const TAU = Math.PI * 2;
const R = DESIGN_RADIUS;
const D = 1.1; // slab thickness

const M = { floor: 0, pillar: 1, under: 2, rubble: 3, block: 4 } as const;

const C = {
  stone: hexToRgb('#636877'),
  stoneDark: hexToRgb('#454956'),
  stoneLight: hexToRgb('#8b909c'),
  rock0: hexToRgb('#2c2327'),
  rock1: hexToRgb('#44363a'),
  rock2: hexToRgb('#604d4e'),
  mossDark: hexToRgb('#22331f'),
  moss: hexToRgb('#3c5a2c'),
  mossLight: hexToRgb('#649140'),
  goldDark: hexToRgb('#5c3f1a'),
  gold: hexToRgb('#a97a2a'),
};

/** How free splats are drawn; mirrors the layout in world/format.ts. */
export const FREE_KIND = { lit: 0, emissive: 1, sway: 2, glow: 3 } as const;

export interface Painted { c: Rgb; emissive?: boolean; leaf?: boolean }
export type Paint = (mat: number, x: number, y: number, z: number, n: Vec3) => Painted;

/** position, scale, quaternion (x, y, z, w), rgb, kind, opacity */
export interface FreeSplat { p: Vec3; s: Vec3; q: Quat; rgb: Rgb; kind: number; opacity: number }

export interface ArenaScene {
  shape: Shape;
  paint: Paint;
  free: FreeSplat[];
  top: number;
  bottom: number;
}

type Quat = [number, number, number, number];

const quatFromTo = (a: Vec3, b: Vec3): Quat => {
  const d = a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  if (d < -0.9999) return [1, 0, 0, 0];
  const q = [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0], 1 + d];
  const l = Math.hypot(...q);
  return [q[0] / l, q[1] / l, q[2] / l, q[3] / l];
};

const PILLAR_ANGLES = [45, 135, 225, 315];
const PILLAR_RING = 6.3; // design units
const at = (deg: number, ring: number): { x: number; z: number } => {
  const a = (deg * Math.PI) / 180;
  return { x: Math.cos(a) * ring, z: Math.sin(a) * ring };
};

/** Pillar positions in metres, for collision; the radius covers the plinth. */
export const PILLARS: readonly Obstacle[] = PILLAR_ANGLES.map((deg) => ({ ...at(deg, PILLAR_RING * K), r: 0.82 * K }));

const scale3 = (v: Vec3, k: number): Vec3 => [v[0] * k, v[1] * k, v[2] * k];

/** Scales a finished shape by k about the origin; it cannot be added to afterwards. */
function scaled(s: Shape, k: number): Shape {
  const closed = (): never => { throw new Error('the arena is already scaled; build it before scaling'); };
  return {
    bound: closed, add: closed, sub: closed,
    dist: (x, y, z) => k * s.dist(x / k, y / k, z / k),
    mat: (x, y, z) => s.mat(x / k, y / k, z / k),
  };
}

export function buildArena(rnd: Rng): ArenaScene {
  const s = shape();
  const seed = rnd() * 40;

  // ---- ground height: flat court, a worn and slightly raised rim ----------
  const ground = (x: number, z: number): number => {
    const r = Math.hypot(x, z);
    return sstep(7.0, 8.4, r) * (0.22 * sstep(8.0, R + 0.6, r) + 0.05 * snoise3(x * 1.1 + seed, 11, z * 1.1))
      + 0.012 * snoise3(x * 3, 5, z * 3) * sstep(6.0, 7.6, r);
  };
  const rim = (a: number): number => R * (1 + 0.045 * snoise3(Math.cos(a) * 2.3 + seed, Math.sin(a) * 2.3 + seed, 3));

  // ---- the top slab ---------------------------------------------------------
  const rr = 0.22;
  s.add((x, y, z) => {
    const g = ground(x, z);
    const dx = Math.hypot(x, z) - rim(Math.atan2(z, x)) + rr;
    const dy = Math.abs(y - (g - D / 2)) - D / 2 + rr;
    const d = Math.hypot(Math.max(dx, 0), Math.max(dy, 0)) + Math.min(Math.max(dx, dy), 0) - rr;
    // the court itself is dead flat: relief finer than a pixel only bakes
    // into noise. The cliff and the underside are rough.
    return d - 0.05 * sstep(0, -0.2, y - g) * snoise3(x * 2.2, y * 2.2, z * 2.2);
  }, M.floor);

  // ---- the rock mass hanging under it ---------------------------------------
  const base = ellipsoid(0, -D, 0, R * 0.96, R * 0.7, R * 0.96);
  const rough = (x: number, y: number, z: number): number => -0.5 * ridge3(x * 0.24 + seed, y * 0.24, z * 0.24) - 0.14 * snoise3(x * 0.8, y * 0.8, z * 0.8) - 0.05 * snoise3(x * 2.4, y * 2.4, z * 2.4);
  const fine = (x: number, y: number, z: number): number => -0.06 * snoise3(x * 3.2 + seed, y * 3.2, z * 3.2) - 0.025 * snoise3(x * 8, y * 8, z * 8);
  s.add((x, y, z) => Math.max(base(x, y, z) + rough(x, y, z), y + D * 0.72), M.under, 0.3);

  // hanging spikes
  for (let i = 0; i < 9; i++) {
    const a = rnd() * TAU, r = Math.sqrt(rnd()) * 0.62 * R, x = Math.cos(a) * r, z = Math.sin(a) * r;
    const y0 = -D - R * 0.7 * Math.sqrt(Math.max(0, 1 - (r / (R * 0.96)) ** 2)) + 0.5, len = (0.14 + rnd() * 0.3) * R;
    s.bound(x, y0 - len / 2, z, len / 2 + 1.2);
    s.add(displace(cone([x, y0 + 0.6, z], [x + (rnd() - 0.5) * 0.8, y0 - len, z + (rnd() - 0.5) * 0.8], 0.5 + rnd() * 0.5, 0.03), rough), M.under, 0.3);
  }
  s.bound();

  // ---- pillars --------------------------------------------------------------
  let top = 0.5;
  const pillar = (x: number, z: number, h: number, broken: boolean): number => {
    s.bound(x, h / 2, z, h / 2 + 1.3);
    s.add(box(x, 0.17, z, 0.8, 0.2, 0.8, 0.05), M.pillar);
    s.add(box(x, 0.42, z, 0.62, 0.07, 0.62, 0.03), M.pillar);
    // fluted shaft, a little weathered
    const flutes = (px: number, py: number, pz: number): number => 0.02 * Math.cos(Math.atan2(pz - z, px - x) * 16) - 0.004 * snoise3(px * 3, py * 3, pz * 3);
    s.add(displace(cyl(x, (0.5 + h) / 2, z, 0.44, (h - 0.5) / 2, 0.02), flutes), M.pillar);
    if (broken) {
      // a slanted, jagged break: two bites out of the top
      s.sub(sphere(x + 0.3, h + 0.45, z - 0.05, 0.66), M.rubble);
      s.sub(sphere(x - 0.36, h + 0.2, z + 0.32, 0.42), M.rubble);
    } else {
      s.add(box(x, h + 0.14, z, 0.58, 0.14, 0.58, 0.03), M.pillar);
      s.add(box(x, h + 0.36, z, 0.66, 0.1, 0.66, 0.03), M.pillar);
    }
    s.bound();
    top = Math.max(top, h + (broken ? 0.3 : 0.5));
    return h;
  };
  const [p1, p2, p3, p4] = PILLAR_ANGLES.map((deg) => at(deg, PILLAR_RING));
  pillar(p1.x, p1.z, 1.9, true);
  pillar(p2.x, p2.z, 2.9, true);
  const back = pillar(p3.x, p3.z, 5.4, false);
  pillar(p4.x, p4.z, back, false);
  // the lintel that once joined the two back pillars, broken in the middle
  const lintel = (from: number, to: number): void => {
    const y = back + 0.46 + 0.28, len = Math.abs(to - from), cx = (from + to) / 2;
    s.bound(cx, y, p3.z, len / 2 + 0.8);
    s.add(box(cx, y, p3.z, len / 2, 0.28, 0.4, 0.04), M.pillar);
    s.sub(sphere(to, y + 0.1, p3.z + (rnd() - 0.5) * 0.3, 0.55), M.rubble);
    s.sub(sphere(to + Math.sign(from - to) * 0.3, y - 0.32, p3.z, 0.3), M.rubble);
    s.bound();
    top = Math.max(top, y + 0.3);
  };
  lintel(p3.x, p3.x + 2.3);
  lintel(p4.x, p4.x - 1.8);

  // ---- rubble along the rim -------------------------------------------------
  for (let i = 0; i < 34; i++) {
    const a = rnd() * TAU, r = 7.35 + rnd() * 1.25, x = Math.cos(a) * r, z = Math.sin(a) * r;
    const q = 0.16 + rnd() * rnd() * 0.5, y = ground(x, z);
    s.bound(x, y + q * 0.4, z, q * 2.2);
    if (rnd() < 0.45) {
      // a block of masonry, turned on the floor
      s.add(displace(yawed(x, y + q * 0.42, z, rnd() * Math.PI, box(0, 0, 0, q * 1.15, q * 0.62, q * 0.85, q * 0.2)), fine), M.block, 0.03);
    } else {
      // a broken chunk of rock
      s.add(displace(yawed(x, y + q * 0.4, z, rnd() * Math.PI, ellipsoid(0, 0, 0, q * 1.2, q * 0.85, q)), (px, py, pz) => fine(px, py, pz) - 0.25 * q * snoise3(px * 5 + seed, py * 5, pz * 5)), M.rubble, 0.03);
    }
    s.bound();
  }
  // fallen drums and a capital, lying just outside the court
  const lying = (a: number, r: number, len: number, rad: number, mat: number, yaw: number): void => {
    const x = Math.cos(a) * r, z = Math.sin(a) * r, y = ground(x, z) + rad * 0.92;
    s.bound(x, y, z, len / 2 + rad + 0.2);
    const along = yawed(x, y, z, yaw, (_px, py, pz) => Math.hypot(py - y, pz - z) - rad);
    s.add((px, py, pz) => Math.max(along(px, py, pz), Math.abs(px - x) - len / 2 - (px > x ? 0.06 * snoise3(px * 9, py * 9, pz * 9) : 0)), mat);
    s.bound();
  };
  lying(1.72, 7.7, 1.25, 0.44, M.pillar, 0.5);
  lying(4.45, 7.6, 0.95, 0.44, M.pillar, 2.2);
  lying(0.37, 7.85, 0.6, 0.62, M.block, 1.1);
  lying(3.3, 7.9, 0.55, 0.6, M.block, 0.2);

  // ---- loose rocks drifting around the island ---------------------------------
  for (let i = 0; i < 11; i++) {
    const a = rnd() * TAU, r = R + 1.3 + rnd() * 3.8, x = Math.cos(a) * r, z = Math.sin(a) * r, y = -3.6 + rnd() * 5.2, q = 0.2 + rnd() * 0.5;
    s.bound(x, y, z, q * 2.2);
    s.add(displace(yawed(x, y, z, rnd() * Math.PI, ellipsoid(x, y, z, q * 1.25, q * 0.9, q)), (px, py, pz) => fine(px, py, pz) * 2 - 0.3 * q * snoise3(px * 3.5 + seed, py * 3.5, pz * 3.5)), M.under);
    s.bound();
  }

  // ---- colour ------------------------------------------------------------------
  const scale = (c: Rgb, k: number): Rgb => [c[0] * k, c[1] * k, c[2] * k];
  const blend = (a: Rgb, b: Rgb, t: number): Rgb => [mix(a[0], b[0], t), mix(a[1], b[1], t), mix(a[2], b[2], t)];
  const strata = (y: number, x: number, z: number, w = 1.6): number => ((Math.floor(y * w + 0.5 * vnoise3(x * 0.5, 0, z * 0.5)) & 1) ? 0.85 : 1.04);

  const flagstones = (x: number, z: number): Rgb => {
    const r = Math.hypot(x, z), a = (Math.atan2(z, x) + TAU) % TAU;
    // the innermost court is one dark disc with a worn gold ring and ticks
    if (r < 1.2) {
      const tick = r > 0.35 && Math.abs(Math.sin(a * 4)) < 0.07 && vnoise3(x * 4, 9, z * 4) > 0.3;
      return tick ? C.gold : scale(C.stoneDark, 0.94 + 0.12 * vnoise3(x * 3, 1, z * 3));
    }
    if (r < 1.32) return vnoise3(x * 3, 2, z * 3) > 0.4 ? C.gold : C.goldDark;
    // radial-concentric courses, staggered ring to ring
    const w = 1.42, ring = Math.floor((r - 1.32) / w), fr = (r - 1.32) / w - ring;
    // one stone count per ring (taken at its middle radius), or a ring's
    // stones would be sliced into slivers that each draw a different tone
    const around = Math.max(6, Math.round((TAU * (1.32 + (ring + 0.5) * w)) / 1.75));
    const u = (a / TAU) * around + (ring & 1) * 0.5, seg = Math.floor(u), fu = u - seg;
    const joint = (fr < 0.05 / w) || (r > 1.9 && fu < 0.05 * around / TAU);
    let c = scale(C.stone, 0.9 + 0.2 * hash3(ring, seg, 7));
    // a second, thinner inlay ring
    if (Math.abs(r - 4.9) < 0.05 && vnoise3(x * 2.5, 4, z * 2.5) > 0.35) c = C.goldDark;
    if (joint) c = scale(c, 0.56);
    // moss in a few damp patches, greener joints where it is damp, more of it towards the rim
    const damp = vnoise3(x * 1.25, 3, z * 1.25), fine = vnoise3(x * 4, 5, z * 4);
    if (joint && damp > 0.5) c = blend(c, C.mossDark, 0.5 + 0.5 * fine);
    const m = Math.max(sstep(0.7, 0.78, damp), 0.85 * sstep(6.6, 8.6, r) * sstep(0.54, 0.66, damp)) * (0.6 + 0.4 * fine);
    return m > 0 ? blend(c, C.mossDark, m) : c;
  };

  const paint: Paint = (m, x, y, z, n) => {
    if (m === M.under) {
      const t = 0.3 + 0.7 * vnoise3(x * 0.5 + seed, y * 0.5, z * 0.5);
      return { c: scale(blend(C.rock1, C.rock2, t), strata(y, x, z) * (1 - 0.35 * sstep(-1.2, -7.5, y))) };
    }
    if (m === M.rubble) {
      const t = vnoise3(x * 3, y * 3, z * 3);
      return { c: scale(blend(C.rock1, C.rock2, t), 0.9 + 0.2 * vnoise3(x * 9, y * 9, z * 9)) };
    }
    if (m === M.block) {
      const c = scale(C.stoneDark, 0.95 + 0.14 * vnoise3(x * 6, y * 6, z * 6));
      return { c: n[1] > 0.5 ? blend(c, C.mossDark, 0.6 * sstep(0.5, 0.95, n[1])) : c };
    }
    if (m === M.pillar) {
      let k = (0.92 + 0.16 * vnoise3(x * 6, y * 1.8, z * 6)) * strata(y, x, z, 0.9);
      if (((y - 0.5) / 1.15) % 1 < 0.03) k *= 0.7; // joints between drums
      let c = scale(C.stoneLight, k);
      if (n[1] > 0.45) c = blend(c, C.mossDark, 0.7 * sstep(0.55, 0.95, n[1]));
      return { c };
    }
    // the slab: flagstones on top, stratified cliff on the sides and below
    if (n[1] > 0.72) return { c: flagstones(x, z) };
    const t = 0.3 + 0.7 * vnoise3(x * 1.5, y * 1.5, z * 1.5);
    return { c: scale(blend(C.rock0, C.rock1, t), strata(y, x, z, 2.1) * (0.9 + 0.2 * vnoise3(x * 7, y * 7, z * 7))) };
  };

  // ---- free splats: tufts of dry grass in the cracks near the rim -------------
  const free: FreeSplat[] = [];
  const UP: Vec3 = [0, 1, 0];
  const grass: [Rgb, Rgb][] = [[C.moss, C.mossLight], [C.goldDark, C.gold], [C.mossDark, C.moss]];
  for (let placed = 0, tries = 0; placed < 300 && tries < 300 * 40; tries++) {
    const a = rnd() * TAU, r = 6.4 + Math.sqrt(rnd()) * 2.1, x = Math.cos(a) * r, z = Math.sin(a) * r, y = ground(x, z);
    if (vnoise3(x * 0.9, 8, z * 0.9) < 0.53) continue; // in patches, not everywhere
    if (s.dist(x, y + 0.1, z) < 0.07) continue; // something solid stands here
    const h = 0.22 + rnd() * 0.3, w = 0.026, lean = 0.2 + rnd() * 0.35, la = rnd() * TAU;
    const l = Math.hypot(Math.cos(la) * lean, 1, Math.sin(la) * lean);
    const d: Vec3 = [(Math.cos(la) * lean) / l, 1 / l, (Math.sin(la) * lean) / l];
    const q = quatFromTo(UP, d), [dark, light] = grass[Math.floor(rnd() * grass.length)];
    // a blade is two stretched splats: a dark lower half and a lighter tip
    free.push({ p: [x + d[0] * h * 0.25, y + h * 0.22, z + d[2] * h * 0.25], s: [w, h * 0.3, w], q, rgb: [dark[0], dark[1], dark[2]], kind: FREE_KIND.sway, opacity: 1 });
    free.push({ p: [x + d[0] * h * 0.7, y + h * 0.62, z + d[2] * h * 0.7], s: [w * 0.85, h * 0.3, w * 0.85], q, rgb: [light[0], light[1], light[2]], kind: FREE_KIND.sway, opacity: 1 });
    placed++;
  }

  return {
    shape: scaled(s, K),
    // paint works in design units, the same coordinates the shapes were built in
    paint: (m, x, y, z, n) => paint(m, x / K, y / K, z / K, n),
    free: free.map((f) => ({ ...f, p: scale3(f.p, K), s: scale3(f.s, K) })),
    top: (top + 0.3) * K,
    bottom: (-D - R * 0.7 - 0.6) * K,
  };
}
