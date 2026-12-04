// Dawnstar Citadel (晨星王都): a 50m x 50m walled royal capital set in
// rolling continental green highlands (no floating island cone!), featuring:
// - Continuous 50m stone battlements, 4 massive corner watchtowers, twin South Gate
//   towers & outward avenue, and East/West flank guard turrets
// - Central Morning-Star Fountain & Brazier Plaza
// - North Elevated Royal Dais with wide stone steps and grand Triumphal Arch
// - West Royal Smithy stone hearth & towering chimney
// - East Knights' Training Yard sandy sparring ring & stone curb
// - Outer continental meadows, tree-dotted hills & distant ridge silhouettes out to 58m

import { box, cyl, shape, yawed, type Vec3 } from './sdf';
import { hash3, mix, ridge3, sstep, vnoise3, type Rng } from './noise';
import { hexToRgb, type Rgb } from '../palette';
import { FREE_KIND, type ArenaScene, type FreeSplat, type Paint } from './arena';
import { KINGDOM, KINGDOM_LANDMARKS, KINGDOM_OBSTACLES, kingdomFloorY } from './kingdomLayout';

export { KINGDOM, KINGDOM_LANDMARKS, KINGDOM_OBSTACLES, kingdomFloorY };

const TAU = Math.PI * 2;
const D = 1.8;

const M = {
  floor: 0,
  sand: 1,
  wall: 2,
  rock: 3,
  gold: 4,
  water: 5,
  grass: 6,
} as const;

const C = {
  stone: hexToRgb('#636877'),
  stoneDark: hexToRgb('#454956'),
  stoneDeep: hexToRgb('#2e313b'),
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
  crimsonDark: hexToRgb('#4a121c'),
  waterDark: hexToRgb('#262a35'),
  water: hexToRgb('#5f6a80'),
  waterLight: hexToRgb('#a9b4c8'),
};

type Quat = [number, number, number, number];
const quatFromTo = (a: Vec3, b: Vec3): Quat => {
  const d = a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  if (d < -0.9999) return [1, 0, 0, 0];
  const q = [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0], 1 + d];
  const l = Math.hypot(...q);
  return [q[0] / l, q[1] / l, q[2] / l, q[3] / l];
};

/** Continental ground & rolling outer hillside height (y = 0 inside the 50m citadel). */
export function kingdomTerrainY(x: number, z: number): number {
  const ax = Math.abs(x);
  const az = Math.abs(z);
  const wallBox = Math.max(ax, az) - 25.4;
  if (wallBox <= 0) return 0;

  // Keep outward roads behind South Gate and North Gate smoothly graded
  const onSouthRoad = z > 25.0 && ax < 4.4 ? 1 - sstep(2.4, 4.4, ax) : 0;
  const onNorthRoad = z < -25.0 && ax < 4.4 ? 1 - sstep(2.4, 4.4, ax) : 0;
  const roadFlatten = Math.max(onSouthRoad, onNorthRoad);

  // Gentle meadow terrace near walls, rising into rolling hills toward 58m horizon
  const hillRise = sstep(3.5, 22.0, wallBox);
  const n1 = vnoise3(x * 0.055 + 1.7, 0.5, z * 0.055 - 2.3);
  const n2 = ridge3(x * 0.038 + 4.1, 0.2, z * 0.038 + 1.9);
  const rimSlope = sstep(0.0, 4.0, wallBox) * 0.18 * (vnoise3(x * 0.16, 2.0, z * 0.16) - 0.35);
  const hills = hillRise * (1.2 + 5.2 * n2 + 2.1 * n1);
  return (rimSlope + hills) * (1 - roadFlatten * 0.88);
}

export function buildKingdom(rnd: Rng): ArenaScene {
  const s = shape();
  const seed = rnd() * 40;
  const R = KINGDOM.radius;

  // ---- 1. Grounded Continental Terrain Base (58m radius, flat at y=0 inside walls) ----
  s.add((x, y, z) => {
    const r = Math.hypot(x, z);
    const groundH = kingdomTerrainY(x, z);
    const dTop = (y - groundH) * 0.72;
    const dBottom = -D - y;
    const dRim = r - R;
    return Math.max(dTop, dBottom, dRim);
  }, M.floor);

  // ---- 2. 50m x 50m Continuous Stone Battlement Walls (at +-24.5m) --------------------
  let top = 1.0;
  const W = 24.5;
  const wallH = 3.5;
  const wallThick = 1.8;

  const addBattlementRun = (x0: number, z0: number, x1: number, z1: number, skip?: (px: number, pz: number) => boolean) => {
    const dx = x1 - x0;
    const dz = z1 - z0;
    const len = Math.hypot(dx, dz);
    const yaw = Math.atan2(dx, dz);
    const segLen = 2.0;
    const count = Math.max(1, Math.round(len / segLen));
    for (let i = 0; i < count; i++) {
      const t = (i + 0.5) / count;
      const px = x0 + dx * t;
      const pz = z0 + dz * t;
      if (skip?.(px, pz)) continue;
      s.bound(px, wallH / 2 + 0.4, pz, 2.9);
      s.add(yawed(px, wallH / 2, pz, yaw, box(0, 0, 0, wallThick / 2, wallH / 2, len / count / 2 + 0.06, 0.05)), M.wall);
      // Alternating crenellation merlons along wall top
      if (i % 2 === 0) {
        s.add(yawed(px, wallH + 0.35, pz, yaw, box(0, 0, 0, 0.32, 0.38, 0.56, 0.04)), M.wall);
      }
      s.bound();
    }
  };

  // North wall (with grand bastion behind North Triumphal Dais)
  addBattlementRun(-W, -W, W, -W, (px) => Math.abs(px) < 4.6);
  // South wall (leaving wide South Gate opening at |x| < 3.4)
  addBattlementRun(-W, W, W, W, (px) => Math.abs(px) < 3.4);
  // West wall
  addBattlementRun(-W, -W, -W, W);
  // East wall
  addBattlementRun(W, -W, W, W);
  top = Math.max(top, wallH + 1.0);

  // South Gate Stone Archway & Twin Gatehouse Towers (z = 24.5)
  const gateH = 5.8;
  for (const sx of [-4.5, 4.5]) {
    s.bound(sx, gateH / 2, 23.6, gateH / 2 + 2.2);
    s.add(box(sx, gateH / 2, 23.6, 1.55, gateH / 2, 1.55, 0.08), M.wall);
    s.add(box(sx, gateH + 0.22, 23.6, 1.78, 0.22, 1.78, 0.06), M.wall);
    s.bound();
  }
  s.bound(0, 5.1, 24.1, 4.5);
  s.add(box(0, 5.1, 24.1, 3.6, 0.55, 0.95, 0.06), M.wall);
  s.add(box(0, 5.75, 24.1, 1.6, 0.2, 0.6, 0.04), M.gold);
  s.bound();
  top = Math.max(top, gateH + 0.8);

  // Four Massive Corner Watchtower Bases (+-24.2, +-24.2)
  const cornerH = 6.2;
  for (const sx of [-1, 1]) {
    for (const sz of [-1, 1]) {
      const cx = sx * 24.1;
      const cz = sz * 24.1;
      s.bound(cx, cornerH / 2, cz, cornerH / 2 + 2.8);
      s.add(box(cx, cornerH / 2, cz, 2.2, cornerH / 2, 2.2, 0.1), M.wall);
      s.add(box(cx, cornerH + 0.25, cz, 2.48, 0.25, 2.48, 0.06), M.wall);
      s.bound();
    }
  }
  top = Math.max(top, cornerH + 0.8);

  // East & West Flank Wall Guard Turrets (+-24.8, -1.5)
  const flankH = 5.0;
  for (const sx of [-1, 1]) {
    const fx = sx * 24.8;
    s.bound(fx, flankH / 2, -1.5, flankH / 2 + 2.0);
    s.add(box(fx, flankH / 2, -1.5, 1.45, flankH / 2, 1.45, 0.08), M.wall);
    s.add(box(fx, flankH + 0.2, -1.5, 1.65, 0.2, 1.65, 0.05), M.wall);
    s.bound();
  }

  // ---- 3. North Elevated Royal Dais, Wide Stone Steps & Triumphal Arch ----------------
  const daisY = KINGDOM_LANDMARKS.portalPos.y; // 1.05m
  // Dais platform (z from -16.0 to -23.5, x from -7.4 to 7.4)
  s.bound(0, daisY / 2, -19.8, 9.2);
  s.add(box(0, daisY / 2, -19.8, 7.5, daisY / 2, 3.8, 0.04), M.wall);
  s.bound();

  // 7 wide royal stone steps ascending from z = -11.5 to z = -16.0 (width 11.4m)
  const steps = 7;
  for (let i = 0; i < steps; i++) {
    const sh = ((i + 1) / steps) * daisY;
    const zStart = -11.5 - (i / steps) * 4.5;
    const zEnd = -16.0;
    const cz = (zStart + zEnd) / 2;
    const hz = (zStart - zEnd) / 2 + 0.05;
    s.bound(0, sh / 2, cz, 7.2);
    s.add(box(0, sh / 2, cz, 5.75, sh / 2, hz, 0.03), M.wall);
    s.bound();
  }

  // Side stone balustrades flanking the stairs & dais
  for (const sx of [-1, 1]) {
    const bx = sx * 6.0;
    s.bound(bx, 0.9, -16.5, 6.0);
    s.add(box(bx, 0.48, -14.0, 0.38, 0.48, 2.5, 0.04), M.wall);
    s.add(box(bx, daisY + 0.35, -18.8, 0.38, 0.35, 3.0, 0.04), M.wall);
    s.add(box(bx, 0.95, -11.5, 0.48, 0.55, 0.48, 0.04), M.wall);
    s.add(box(bx, 1.56, -11.5, 0.32, 0.14, 0.32, 0.03), M.gold);
    s.bound();
  }

  // Grand Triumphal Archway at z = -18.8 sitting on the Dais
  const archBaseY = daisY;
  const archTopY = daisY + 6.4;
  for (const sx of [-4.3, 4.3]) {
    s.bound(sx, archBaseY + 3.2, -18.8, 4.4);
    s.add(box(sx, archBaseY + 0.45, -18.8, 1.25, 0.45, 1.25, 0.06), M.wall);
    s.add(cyl(sx, archBaseY + 3.1, -18.8, 0.88, 2.9, 0.05), M.wall);
    s.add(box(sx, archTopY - 0.1, -18.8, 1.22, 0.25, 1.22, 0.05), M.gold);
    s.bound();
  }
  s.bound(0, archTopY + 0.55, -18.8, 6.5);
  s.add(box(0, archTopY + 0.55, -18.8, 5.5, 0.52, 0.95, 0.06), M.wall);
  s.add(box(0, archTopY + 1.22, -18.8, 2.6, 0.28, 0.72, 0.05), M.gold);
  s.bound();
  // Rear sanctum arch backdrop wall with architectural buttress pilasters & crenellations
  s.bound(0, archBaseY + 2.8, -23.6, 6.8);
  s.add(box(0, archBaseY + 2.4, -23.6, 5.2, 2.4, 0.85, 0.06), M.wall);
  for (const bx of [-4.6, -2.0, 2.0, 4.6]) {
    s.add(box(bx, archBaseY + 2.6, -23.2, 0.45, 2.6, 0.95, 0.05), M.wall);
  }
  s.add(box(0, archBaseY + 3.6, -23.5, 4.4, 0.24, 1.0, 0.04), M.gold);
  for (let mx = -4.2; mx <= 4.2; mx += 2.1) {
    s.add(box(mx, archBaseY + 5.15, -23.6, 0.55, 0.4, 0.55, 0.04), M.wall);
  }
  s.bound();
  top = Math.max(top, archTopY + 1.8);

  // ---- 4. Central Morning-Star Fountain & Brazier (0, 0, 0) ---------------------------
  s.bound(0, 0.8, 0, 2.5);
  // Outer carved stone basin rim, hollowed inside to reveal sparkling blue water
  s.add(cyl(0, 0.28, 0, 1.9, 0.28, 0.05), M.wall);
  s.sub(cyl(0, 0.52, 0, 1.54, 0.2, 0.02), M.water);
  // Inner carved golden brazier column rising out of the water pool
  s.add(cyl(0, 0.72, 0, 0.46, 0.68, 0.04), M.wall);
  s.add(cyl(0, 1.4, 0, 0.68, 0.1, 0.03), M.gold);
  s.bound();

  // ---- 5. West Royal Smithy Stone Forge & Towering Chimney (-17.3, 0, -2.0) -----------
  s.bound(-17.3, 2.2, -2.0, 3.8);
  s.add(box(-17.3, 0.85, -2.0, 1.45, 0.85, 1.65, 0.08), M.wall);
  s.add(box(-17.8, 2.8, -2.0, 0.82, 1.9, 0.95, 0.07), M.wall);
  s.add(box(-17.8, 4.78, -2.0, 0.96, 0.16, 1.08, 0.04), M.wall);
  s.bound();

  // ---- Colouring ----------------------------------------------------------------------
  const scale = (c: Rgb, k: number): Rgb => [c[0] * k, c[1] * k, c[2] * k];
  const blend = (a: Rgb, b: Rgb, t: number): Rgb => [mix(a[0], b[0], t), mix(a[1], b[1], t), mix(a[2], b[2], t)];
  const strata = (y: number, x: number, z: number, w = 1.4): number =>
    (Math.floor(y * w + 0.4 * vnoise3(x * 0.4, 0, z * 0.4)) & 1) ? 0.88 : 1.04;

  const plazaFloor = (x: number, z: number): Rgb => {
    const r = Math.hypot(x, z);
    const a = (Math.atan2(z, x) + TAU) % TAU;
    const ax = Math.abs(x);
    const az = Math.abs(z);

    // Outer countryside meadows & hills outside the 50m walls
    const wallBox = Math.max(ax, az) - 25.0;
    if (wallBox > 0) {
      // Outward cobbled road behind South Gate & North Gate
      if (ax < 3.1 && (z > 24.5 || z < -24.5)) {
        const edge = sstep(2.2, 3.1, ax);
        const cobble = 0.88 + 0.18 * hash3(Math.floor(x * 1.4), Math.floor(z * 1.4), 7);
        return blend(scale(C.stoneDark, cobble), C.sandDark, edge * 0.75);
      }
      const n = vnoise3(x * 0.18 + seed, 1, z * 0.18);
      const ridge = ridge3(x * 0.06, 2, z * 0.06);
      const grassCol = blend(C.mossDark, blend(C.moss, C.mossLight, n * 0.7), 0.35 + 0.65 * n);
      // Exposed rock outcrops on steep hillsides
      const rockMix = sstep(0.68, 0.84, ridge) * sstep(6.0, 18.0, wallBox);
      return rockMix > 0 ? blend(grassCol, C.rock1, rockMix) : grassCol;
    }

    // East Knights' Training Yard circular sandy sparring ground (centered at x=14.2, z=-1.5, r=5.2m)
    const trDist = Math.hypot(x - KINGDOM_LANDMARKS.dummyPos.x, z - KINGDOM_LANDMARKS.dummyPos.z);
    if (trDist < 5.3) {
      const n = vnoise3(x * 1.9, 4, z * 1.9);
      const curb = sstep(4.85, 5.28, trDist);
      const sandCol = blend(C.sandDark, C.sand, 0.35 + 0.6 * n);
      return curb > 0.45 ? C.stoneDeep : sandCol;
    }

    // West Royal Smithy stone work-court pavement (around x=-15, z=-1.8)
    const smDist = Math.hypot(x + 15.2, z + 1.8);
    if (smDist < 4.4) {
      const brick = 0.88 + 0.16 * hash3(Math.floor(x * 1.3), Math.floor(z * 1.3), 19);
      const soot = 1 - 0.25 * (1 - sstep(1.2, 3.6, Math.hypot(x + 16.8, z + 2.0)));
      return scale(C.stoneDark, brick * soot);
    }

    // Central Morning-Star Royal Crest Plaza (r < 5.2m)
    if (r < 5.2) {
      if (Math.abs(r - 4.95) < 0.18 || Math.abs(r - 2.9) < 0.15) return C.gold;
      const spoke = r > 1.8 && Math.abs(Math.sin(a * 4)) < 0.065;
      if (spoke) return C.gold;
      const ringPattern = ((Math.floor(r * 1.4) + Math.floor((a / TAU) * 16)) & 1) ? 0.94 : 1.05;
      return scale(C.stoneDark, ringPattern);
    }

    // Grand Cross Avenues (North-South Royal Crimson-Gold Road & East-West Stone Avenue)
    const onNS = ax < 2.7 && r > 5.0;
    const onEW = az < 2.6 && r > 5.0 && x > -14.2 && x < 10.0;
    if (onNS) {
      if (Math.abs(ax - 2.48) < 0.16) return C.goldDark;
      if (ax < 1.55) {
        if (Math.abs(ax - 1.38) < 0.11) return C.gold;
        const checker = ((Math.floor(x * 1.1) + Math.floor(z * 1.1)) & 1) ? 0.92 : 1.06;
        return scale(z < 0 ? C.stoneLight : C.crimsonDark, z < 0 ? checker : checker * 1.1);
      }
      return C.stone;
    }
    if (onEW) {
      if (Math.abs(az - 2.42) < 0.15) return C.goldDark;
      const checker = ((Math.floor(x * 1.0) + Math.floor(z * 1.0)) & 1) ? 0.94 : 1.04;
      return scale(C.stoneLight, checker);
    }

    // Courtyard flagstones inside 50m x 50m citadel
    const cell = 1.65;
    const gx = Math.floor(x / cell);
    const gz = Math.floor(z / cell);
    const fx = x / cell - gx;
    const fz = z / cell - gz;
    const joint = fx < 0.05 || fz < 0.05;
    let c = scale(C.stone, 0.88 + 0.18 * hash3(gx, gz, 11));
    if (joint) c = scale(c, 0.66);

    // Subtle green lawn borders tucked along inner citadel walls
    const innerRim = sstep(20.6, 23.6, Math.max(ax, az));
    const damp = vnoise3(x * 0.45, 3, z * 0.45);
    if (innerRim > 0.25 && damp > 0.48) {
      return blend(c, C.mossDark, innerRim * 0.72);
    }
    return c;
  };

  const paint: Paint = (m, x, y, z, n) => {
    if (m === M.water) {
      const wr = Math.hypot(x, z);
      const wave = Math.sin(wr * 15.0 + vnoise3(x * 3.5, 0, z * 3.5) * 2.6);
      const col = wave > 0.55 ? C.waterLight : wave < -0.35 ? C.waterDark : C.water;
      return { c: col, emissive: true };
    }
    if (m === M.gold) {
      return { c: scale(C.gold, 0.9 + 0.2 * vnoise3(x * 4, y * 4, z * 4)) };
    }
    if (m === M.wall) {
      let k = (0.9 + 0.18 * vnoise3(x * 2.2, y * 1.8, z * 2.2)) * strata(y, x, z, 1.15);
      if (Math.abs(y) % 0.9 < 0.05) k *= 0.76;
      return { c: scale(n[1] > 0.6 ? C.stoneBright : C.stoneLight, k) };
    }
    if (n[1] > 0.55) return { c: plazaFloor(x, z) };
    const t = 0.3 + 0.7 * vnoise3(x * 0.8, y * 0.8, z * 0.8);
    return { c: scale(blend(C.rock0, C.rock1, t), strata(y, x, z, 1.6)) };
  };

  // ---- Swaying grass tufts along inner avenue planters & outer countryside --------------
  const free: FreeSplat[] = [];
  const UP: Vec3 = [0, 1, 0];
  const grass: [Rgb, Rgb][] = [
    [C.moss, C.mossLight],
    [C.mossDark, C.moss],
  ];
  const pushGrass = (x: number, gy: number, z: number, h: number, w: number): void => {
    const lean = 0.2 + rnd() * 0.3;
    const la = rnd() * TAU;
    const l = Math.hypot(Math.cos(la) * lean, 1, Math.sin(la) * lean);
    const d: Vec3 = [(Math.cos(la) * lean) / l, 1 / l, (Math.sin(la) * lean) / l];
    const q = quatFromTo(UP, d);
    const [dark, light] = grass[Math.floor(rnd() * grass.length)];
    free.push({ p: [x + d[0] * h * 0.25, gy + h * 0.22, z + d[2] * h * 0.25], s: [w, h * 0.34, w], q, rgb: [...dark], kind: FREE_KIND.sway, opacity: 1 });
    free.push({ p: [x + d[0] * h * 0.7, gy + h * 0.62, z + d[2] * h * 0.7], s: [w * 0.85, h * 0.34, w * 0.85], q, rgb: [...light], kind: FREE_KIND.sway, opacity: 1 });
  };

  // Inner courtyard wall-side planters
  for (let placed = 0, tries = 0; placed < 180 && tries < 180 * 24; tries++) {
    const a = rnd() * TAU;
    const rad = 18.8 + rnd() * 4.2;
    const x = Math.cos(a) * rad;
    const z = Math.sin(a) * rad;
    if (Math.abs(x) < 4.5 || Math.abs(z) < 4.5) continue;
    if (vnoise3(x * 0.45, 8, z * 0.45) < 0.45) continue;
    if (s.dist(x, 0.45, z) < 0.35) continue;
    pushGrass(x, 0, z, 0.26 + rnd() * 0.3, 0.036);
    placed++;
  }
  // Outer countryside meadow & hill tufts
  for (let placed = 0, tries = 0; placed < 320 && tries < 320 * 24; tries++) {
    const a = rnd() * TAU;
    const rad = 26.2 + rnd() * 22.0;
    const x = Math.cos(a) * rad;
    const z = Math.sin(a) * rad;
    if (Math.abs(x) < 4.5 && Math.abs(z) > 24.5) continue;
    if (vnoise3(x * 0.35, 8, z * 0.35) < 0.42) continue;
    const gy = kingdomTerrainY(x, z);
    pushGrass(x, gy, z, 0.42 + rnd() * 0.38, 0.055);
    placed++;
  }

  return {
    shape: s,
    paint,
    free,
    top: top + 0.4,
    bottom: -D - 0.2,
  };
}
