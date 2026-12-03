// Dawnstar Citadel Plaza (晨星王都广场): a spacious 19m royal stone citadel
// with crenellated battlements, north royal steps & expedition arch, west
// royal smithy terrace, east knights' training yard, and central crest plaza.
//
// Baked once to public/models/kingdom.dio so the Hub feels like a true grand
// kingdom capital rather than a reskinned combat island.

import { box, cyl, ellipsoid, shape, yawed, type Vec3 } from './sdf';
import { hash3, mix, ridge3, snoise3, sstep, vnoise3, type Rng } from './noise';
import { hexToRgb, type Rgb } from '../palette';
import { FREE_KIND, type ArenaScene, type FreeSplat, type Obstacle, type Paint } from './arena';

export const KINGDOM = {
  /** Outer radius of the citadel plaza slab (19m -> ~38m across!). */
  radius: 19,
  /** Walkable plaza radius inside the battlements. */
  playRadius: 15.6,
} as const;

const TAU = Math.PI * 2;
const R = KINGDOM.radius;
const D = 1.6;

const M = {
  floor: 0,
  sand: 1,
  wall: 2,
  under: 3,
  gold: 4,
  timber: 5,
} as const;

const C = {
  stone: hexToRgb('#636877'),
  stoneDark: hexToRgb('#454956'),
  stoneLight: hexToRgb('#8b909c'),
  stoneBright: hexToRgb('#b9bdc4'),
  rock0: hexToRgb('#2c2327'),
  rock1: hexToRgb('#44363a'),
  rock2: hexToRgb('#604d4e'),
  sand: hexToRgb('#9d8662'),
  sandDark: hexToRgb('#6e5c45'),
  mossDark: hexToRgb('#22331f'),
  moss: hexToRgb('#3c5a2c'),
  mossLight: hexToRgb('#649140'),
  goldDark: hexToRgb('#5c3f1a'),
  gold: hexToRgb('#a97a2a'),
  goldBright: hexToRgb('#ecc453'),
  crimson: hexToRgb('#8e2130'),
  wood: hexToRgb('#4a3528'),
};

type Quat = [number, number, number, number];
const quatFromTo = (a: Vec3, b: Vec3): Quat => {
  const d = a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  if (d < -0.9999) return [1, 0, 0, 0];
  const q = [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0], 1 + d];
  const l = Math.hypot(...q);
  return [q[0] / l, q[1] / l, q[2] / l, q[3] / l];
};

/** Collision obstacles in the Kingdom Plaza (brazier, north arch pillars, smithy forge). */
export const KINGDOM_OBSTACLES: readonly Obstacle[] = [
  { x: 0, z: 0, r: 1.15 },         // central royal brazier
  { x: -3.4, z: -12.4, r: 0.95 },  // north gate left pillar
  { x: 3.4, z: -12.4, r: 0.95 },   // north gate right pillar
  { x: -11.4, z: -1.5, r: 1.55 },  // west royal forge hearth
];

export function buildKingdom(rnd: Rng): ArenaScene {
  const s = shape();
  const seed = rnd() * 40;

  // ---- 1. Wide flat citadel foundation slab (19m radius) --------------------
  const rr = 0.25;
  s.add((x, y, z) => {
    const r = Math.hypot(x, z);
    const dx = r - R + rr;
    const dy = Math.abs(y - -D / 2) - D / 2 + rr;
    return Math.hypot(Math.max(dx, 0), Math.max(dy, 0)) + Math.min(Math.max(dx, dy), 0) - rr;
  }, M.floor);

  // ---- 2. Deep masonry & cliff base underneath ------------------------------
  const base = ellipsoid(0, -D, 0, R * 0.96, R * 0.42, R * 0.96);
  const rough = (x: number, y: number, z: number): number =>
    -0.55 * ridge3(x * 0.16 + seed, y * 0.16, z * 0.16) - 0.16 * snoise3(x * 0.55, y * 0.55, z * 0.55);
  s.add((x, y, z) => Math.max(base(x, y, z) + rough(x, y, z), y + D * 0.65), M.under, 0.35);

  // ---- 3. Perimeter crenellated castle battlements (low walls + merlons) ----
  let top = 1.0;
  const wallR = 17.2;
  const wallSegs = 28;
  for (let i = 0; i < wallSegs; i++) {
    const deg = (i / wallSegs) * 360;
    // Leave open vista at South (90 deg) and North gate (270 deg)
    if (Math.abs(deg - 90) < 22 || Math.abs(deg - 270) < 24) continue;
    const a = (deg * Math.PI) / 180;
    const x = Math.cos(a) * wallR;
    const z = Math.sin(a) * wallR;
    const yaw = -a;
    const isMerlon = i % 2 === 0;
    const h = isMerlon ? 1.55 : 1.05;
    s.bound(x, h / 2, z, 2.8);
    s.add(yawed(x, h / 2, z, yaw, box(0, 0, 0, 0.55, h / 2, 1.85, 0.06)), M.wall);
    s.bound();
    top = Math.max(top, h);
  }

  // Four corner watchtower buttress pillars
  for (const deg of [42, 138, 222, 318]) {
    const a = (deg * Math.PI) / 180;
    const x = Math.cos(a) * (wallR - 0.3);
    const z = Math.sin(a) * (wallR - 0.3);
    const h = 4.2;
    s.bound(x, h / 2, z, h / 2 + 1.8);
    s.add(box(x, h / 2, z, 1.15, h / 2, 1.15, 0.08), M.wall);
    s.add(box(x, h + 0.18, z, 1.32, 0.18, 1.32, 0.05), M.wall);
    s.bound();
    top = Math.max(top, h + 0.5);
  }

  // ---- 4. North Royal Expedition Archway & Low Dais (z = -12.4) -------------
  s.bound(0, 0.2, -12.4, 5.5);
  s.add(box(0, 0.12, -12.4, 4.4, 0.12, 2.3, 0.05), M.wall);
  s.bound();

  const archH = 5.6;
  for (const sx of [-3.4, 3.4]) {
    s.bound(sx, archH / 2, -12.4, archH / 2 + 1.5);
    s.add(box(sx, 0.3, -12.4, 0.95, 0.3, 0.95, 0.06), M.wall);
    s.add(cyl(sx, archH / 2, -12.4, 0.62, archH / 2, 0.04), M.wall);
    s.add(box(sx, archH + 0.2, -12.4, 0.92, 0.22, 0.92, 0.05), M.gold);
    s.bound();
  }
  // Royal arch lintel beam
  s.bound(0, archH + 0.65, -12.4, 5.0);
  s.add(box(0, archH + 0.65, -12.4, 4.2, 0.42, 0.62, 0.06), M.wall);
  s.add(box(0, archH + 1.12, -12.4, 2.1, 0.22, 0.48, 0.05), M.gold);
  s.bound();
  top = Math.max(top, archH + 1.6);

  // ---- 5. West Royal Smithy Hearth (x = -11.4, z = -1.5) --------------------
  s.bound(-11.4, 1.4, -1.5, 3.4);
  s.add(box(-11.4, 0.65, -1.5, 1.35, 0.65, 1.45, 0.08), M.wall);
  s.add(box(-11.8, 1.95, -1.5, 0.72, 1.15, 0.85, 0.08), M.wall); // chimney stack
  s.bound();

  // ---- 6. Central Royal Brazier Pedestal (0, 0, 0) --------------------------
  s.bound(0, 0.4, 0, 1.8);
  s.add(cyl(0, 0.22, 0, 1.08, 0.22, 0.06), M.wall);
  s.add(cyl(0, 0.46, 0, 0.78, 0.08, 0.03), M.gold);
  s.bound();

  // ---- 7. East Knights' Training Yard Timber Posts (around x = 10.2, z = -1.5)
  for (const [px, pz] of [
    [6.6, -4.4],
    [13.6, -4.4],
    [6.6, 1.4],
    [13.6, 1.4],
  ]) {
    s.bound(px, 0.65, pz, 1.2);
    s.add(cyl(px, 0.6, pz, 0.14, 0.6, 0.03), M.timber);
    s.bound();
  }

  // ---- Colouring ------------------------------------------------------------
  const scale = (c: Rgb, k: number): Rgb => [c[0] * k, c[1] * k, c[2] * k];
  const blend = (a: Rgb, b: Rgb, t: number): Rgb => [mix(a[0], b[0], t), mix(a[1], b[1], t), mix(a[2], b[2], t)];
  const strata = (y: number, x: number, z: number, w = 1.4): number =>
    (Math.floor(y * w + 0.4 * vnoise3(x * 0.4, 0, z * 0.4)) & 1) ? 0.88 : 1.04;

  const plazaFloor = (x: number, z: number): Rgb => {
    const r = Math.hypot(x, z);
    const a = (Math.atan2(z, x) + TAU) % TAU;

    // East Training Yard sandy sparring ground (circle centered at x=10.2, z=-1.5)
    const trDist = Math.hypot(x - 10.2, z + 1.5);
    if (trDist < 3.55) {
      const n = vnoise3(x * 2.2, 4, z * 2.2);
      const edge = sstep(3.15, 3.55, trDist);
      const sandCol = blend(C.sandDark, C.sand, 0.35 + 0.55 * n);
      return edge > 0.5 ? C.stoneDark : sandCol;
    }

    // Central Dawnstar Royal Crest (gold star ring)
    if (r < 2.65) {
      if (Math.abs(r - 2.45) < 0.14) return C.gold;
      const spoke = r > 1.15 && Math.abs(Math.sin(a * 4)) < 0.06;
      return spoke ? C.gold : scale(C.stoneDark, 0.92 + 0.12 * vnoise3(x * 2.5, 1, z * 2.5));
    }

    // Royal crimson-trimmed stone carpet running North-South (|x| < 1.85)
    if (Math.abs(x) < 1.85 && z < 11.5 && z > -11.5 && r > 2.65) {
      if (Math.abs(Math.abs(x) - 1.68) < 0.12) return C.goldDark;
      if (Math.abs(x) < 1.25) {
        const checker = ((Math.floor(x * 1.1) + Math.floor(z * 1.1)) & 1) ? 0.94 : 1.04;
        return scale(C.stoneLight, checker);
      }
    }

    // Grand concentric royal flagstones
    const w = 1.65;
    const ring = Math.floor((r - 2.65) / w);
    const fr = (r - 2.65) / w - ring;
    const around = Math.max(10, Math.round((TAU * (2.65 + (ring + 0.5) * w)) / 1.9));
    const u = (a / TAU) * around + (ring & 1) * 0.5;
    const seg = Math.floor(u);
    const fu = u - seg;
    const joint = fr < 0.05 / w || fu < (0.05 * around) / TAU;
    let c = scale(C.stone, 0.9 + 0.18 * hash3(ring, seg, 11));
    if (Math.abs(r - 9.2) < 0.09) c = C.goldDark;
    if (joint) c = scale(c, 0.62);
    // Subtle moss near outer rim only
    const damp = vnoise3(x * 0.9, 3, z * 0.9);
    const m = 0.65 * sstep(14.5, 17.5, r) * sstep(0.55, 0.7, damp);
    return m > 0 ? blend(c, C.mossDark, m) : c;
  };

  const paint: Paint = (m, x, y, z, n) => {
    if (m === M.under) {
      const t = 0.3 + 0.7 * vnoise3(x * 0.35 + seed, y * 0.35, z * 0.35);
      return { c: scale(blend(C.rock1, C.rock2, t), strata(y, x, z) * (1 - 0.3 * sstep(-1.5, -8.0, y))) };
    }
    if (m === M.gold) {
      return { c: scale(C.gold, 0.9 + 0.2 * vnoise3(x * 4, y * 4, z * 4)) };
    }
    if (m === M.timber) {
      return { c: scale(C.wood, 0.9 + 0.2 * vnoise3(x * 6, y * 2, z * 6)) };
    }
    if (m === M.wall) {
      let k = (0.92 + 0.16 * vnoise3(x * 3, y * 2, z * 3)) * strata(y, x, z, 1.2);
      if ((Math.abs(y) % 0.85) < 0.04) k *= 0.75;
      return { c: scale(n[1] > 0.6 ? C.stoneBright : C.stoneLight, k) };
    }
    if (n[1] > 0.72) return { c: plazaFloor(x, z) };
    const t = 0.3 + 0.7 * vnoise3(x * 1.2, y * 1.2, z * 1.2);
    return { c: scale(blend(C.rock0, C.rock1, t), strata(y, x, z, 1.8)) };
  };

  // ---- Grass tufts tucked along the outer citadel rim -----------------------
  const free: FreeSplat[] = [];
  const UP: Vec3 = [0, 1, 0];
  const grass: [Rgb, Rgb][] = [
    [C.moss, C.mossLight],
    [C.mossDark, C.moss],
  ];
  for (let placed = 0, tries = 0; placed < 240 && tries < 240 * 30; tries++) {
    const a = rnd() * TAU;
    const r = 15.6 + rnd() * 2.4;
    const x = Math.cos(a) * r;
    const z = Math.sin(a) * r;
    if (vnoise3(x * 0.7, 8, z * 0.7) < 0.52) continue;
    if (s.dist(x, 0.12, z) < 0.08) continue;
    const h = 0.26 + rnd() * 0.32;
    const w = 0.032;
    const lean = 0.2 + rnd() * 0.3;
    const la = rnd() * TAU;
    const l = Math.hypot(Math.cos(la) * lean, 1, Math.sin(la) * lean);
    const d: Vec3 = [(Math.cos(la) * lean) / l, 1 / l, (Math.sin(la) * lean) / l];
    const q = quatFromTo(UP, d);
    const [dark, light] = grass[Math.floor(rnd() * grass.length)];
    free.push({ p: [x + d[0] * h * 0.25, h * 0.22, z + d[2] * h * 0.25], s: [w, h * 0.32, w], q, rgb: [...dark], kind: FREE_KIND.sway, opacity: 1 });
    free.push({ p: [x + d[0] * h * 0.7, h * 0.62, z + d[2] * h * 0.7], s: [w * 0.85, h * 0.32, w * 0.85], q, rgb: [...light], kind: FREE_KIND.sway, opacity: 1 });
    placed++;
  }

  return {
    shape: s,
    paint,
    free,
    top: top + 0.4,
    bottom: -D - R * 0.42 - 0.6,
  };
}
