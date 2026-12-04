// Borderland Wilderness & Frost Ancient Road (边境荒野与霜雪古道):
// an 80m x 80m open-world exploration region with:
// - Rolling grassy foothills in the south transitioning into frost-dusted highland roads in the north
// - Weathered flagstone ancient roads connecting all landmarks cleanly
// - South Royal Road exit gate with boundary pillars & lit braziers
// - West Traveler's Campfire with stone ring, timber tent, supply crates & warm hearth glow
// - Central Shattered-Star Ancient Ruin Plaza with star-inlay flagstones & broken stone arches
// - Northeast mountain cliff hidden Secret Cave entrance with frost crystal pillars
// - Wilderness boulders, mossy broadleaves, frost pines, and swaying grass tufts

import { box, cone, cyl, displace, ellipsoid, shape, sphere, yawed, type Vec3 } from './sdf';
import { hash3, mix, ridge3, snoise3, sstep, vnoise3, type Rng } from './noise';
import { hexToRgb, type Rgb } from '../palette';
import { FREE_KIND, type ArenaScene, type FreeSplat, type Paint } from './arena';
import {
  WILDERNESS,
  WILDERNESS_ARCHES,
  WILDERNESS_BRAZIERS,
  WILDERNESS_CAMP_PROPS,
  WILDERNESS_LANDMARKS,
  WILDERNESS_OBSTACLES,
  WILDERNESS_ROCKS,
  WILDERNESS_TREES,
  distanceToRoad,
  wildernessFloorY,
} from './wildernessLayout';

export { WILDERNESS, WILDERNESS_LANDMARKS, WILDERNESS_OBSTACLES, wildernessFloorY };

const TAU = Math.PI * 2;
const D = 1.6;

const M = {
  floor: 0,
  stone: 1,
  rock: 2,
  frostRock: 3,
  wood: 4,
  foliage: 5,
  frostFoliage: 6,
  gold: 7,
  crimson: 8,
  fire: 9,
  crystal: 10,
} as const;

const C = {
  stoneDeep: hexToRgb('#1c1e26'),
  stoneDark: hexToRgb('#2e313b'),
  stoneMid: hexToRgb('#454956'),
  stone: hexToRgb('#636877'),
  stoneLight: hexToRgb('#8b909c'),
  stoneBright: hexToRgb('#b9bdc4'),
  rock0: hexToRgb('#1a1519'),
  rock1: hexToRgb('#2c2327'),
  rock2: hexToRgb('#44363a'),
  rock3: hexToRgb('#604d4e'),
  mossDark: hexToRgb('#22331f'),
  moss: hexToRgb('#3c5a2c'),
  mossLight: hexToRgb('#649140'),
  goldDark: hexToRgb('#5c3f1a'),
  gold: hexToRgb('#a97a2a'),
  goldBright: hexToRgb('#ecc453'),
  crimsonDark: hexToRgb('#4a121c'),
  crimson: hexToRgb('#8e2130'),
  crimsonBright: hexToRgb('#d8484e'),
  steelDark: hexToRgb('#262a35'),
  steel: hexToRgb('#5f6a80'),
  steelLight: hexToRgb('#a9b4c8'),
  tan: hexToRgb('#d6a070'),
};

type Quat = [number, number, number, number];
const quatFromTo = (a: Vec3, b: Vec3): Quat => {
  const d = a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
  if (d < -0.9999) return [1, 0, 0, 0];
  const q = [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0], 1 + d];
  const l = Math.hypot(...q);
  return [q[0] / l, q[1] / l, q[2] / l, q[3] / l];
};

export function buildWilderness(rnd: Rng): ArenaScene {
  const s = shape();
  const seed = rnd() * 40;
  const R = WILDERNESS.radius;

  // ---- 1. Rolling Wilderness Terrain Base (radius 46m) --------------------------------
  s.add((x, y, z) => {
    const r = Math.hypot(x, z);
    const groundH = wildernessFloorY(x, z);
    const dTop = (y - groundH) * 0.72;
    const dBottom = -D - y;
    const dRim = r - R;
    return Math.max(dTop, dBottom, dRim);
  }, M.floor);

  let top = 3.5;

  // ---- 2. Northeast Mountain Cliff & Hidden Secret Cave Entrance (22, 0, -18) ---------
  const cave = WILDERNESS_LANDMARKS.secretCavePos;
  // Cliff rock massif behind cave mouth toward (+x, -z)
  s.bound(26.5, 3.6, -22.5, 11.5);
  const cliffNoise = (x: number, y: number, z: number): number =>
    -0.45 * ridge3(x * 0.24 + seed, y * 0.22, z * 0.24) - 0.16 * snoise3(x * 0.65, y * 0.65, z * 0.65);
  s.add(displace(yawed(27.0, 3.2, -23.0, -0.78, box(0, 0, 0, 5.8, 3.8, 4.4, 0.9)), cliffNoise), M.frostRock, 0.45);
  // Natural cave arch brow framing the opening facing SW toward (22, -18)
  s.add(displace(yawed(23.8, 3.3, -19.8, -0.78, box(0, 0, 0, 3.4, 1.3, 2.2, 0.55)), cliffNoise), M.frostRock, 0.3);
  // Carve hollow cave chamber & open entrance tunnel facing SW so path stays unobstructed
  s.sub(
    displace(
      cone([cave.x - 0.2, 1.45, cave.z + 0.2], [27.4, 1.4, -23.4], 2.25, 1.95),
      (x, y, z) => 0.14 * snoise3(x * 1.1, y * 1.1, z * 1.1),
    ),
    M.rock,
  );
  // Carve lower threshold flat at y=0 so player stands cleanly at the mouth
  s.sub(box(23.8, 1.1, -19.8, 2.4, 1.05, 2.4, 0.2), M.rock);
  s.bound();
  top = Math.max(top, 7.6);

  // Glowing frost-crystal clusters flanking the cave mouth
  for (const [cx, cz, h] of [
    [19.7, -17.5, 1.15],
    [24.0, -20.5, 1.25],
    [20.4, -20.2, 0.85],
  ] as const) {
    s.bound(cx, h * 0.6, cz, 1.2);
    s.add(cone([cx, 0, cz], [cx + (cx < 22 ? 0.15 : -0.15), h, cz + 0.12], 0.28, 0.05), M.crystal);
    s.bound();
  }

  // ---- 3. Central Shattered-Star Ruin Arches & North Frost Gateway --------------------
  const addPillar = (px: number, pz: number, h: number, broken: boolean): void => {
    const gy = wildernessFloorY(px, pz);
    s.bound(px, gy + h / 2, pz, h / 2 + 1.4);
    s.add(box(px, gy + 0.22, pz, 0.72, 0.24, 0.72, 0.05), M.stone);
    const flutes = (x: number, y: number, z: number): number =>
      0.02 * Math.cos(Math.atan2(z - pz, x - px) * 12) - 0.008 * snoise3(x * 3, y * 3, z * 3);
    s.add(displace(cyl(px, gy + 0.44 + (h - 0.44) / 2, pz, 0.46, (h - 0.44) / 2, 0.03), flutes), M.stone);
    if (broken) {
      s.sub(sphere(px + 0.28, gy + h + 0.35, pz - 0.1, 0.58), M.rock);
      s.sub(sphere(px - 0.32, gy + h + 0.12, pz + 0.28, 0.38), M.rock);
    } else {
      s.add(box(px, gy + h + 0.14, pz, 0.62, 0.15, 0.62, 0.04), M.stone);
    }
    s.bound();
  };

  for (const arch of WILDERNESS_ARCHES) {
    const cx = Math.cos(arch.yaw) * arch.halfSpan;
    const sz = Math.sin(arch.yaw) * arch.halfSpan;
    const lx = arch.x - cx;
    const lz = arch.z - sz;
    const rx = arch.x + cx;
    const rz = arch.z + sz;
    addPillar(lx, lz, arch.leftHeight, arch.leftHeight < 3.8);
    addPillar(rx, rz, arch.rightHeight, arch.rightHeight < 3.8);

    const gy = wildernessFloorY(arch.x, arch.z);
    if (!arch.brokenLintel) {
      const ly = gy + Math.min(arch.leftHeight, arch.rightHeight) + 0.44;
      s.bound(arch.x, ly, arch.z, arch.halfSpan + 1.1);
      s.add(yawed(arch.x, ly, arch.z, arch.yaw, box(0, 0, 0, arch.halfSpan + 0.55, 0.3, 0.46, 0.05)), M.stone);
      s.add(yawed(arch.x, ly + 0.35, arch.z, arch.yaw, box(0, 0, 0, 0.9, 0.12, 0.36, 0.03)), M.gold);
      s.bound();
      top = Math.max(top, ly + 0.6);
    } else {
      // Broken lintel overhanging only from the taller pier
      const ly = gy + arch.leftHeight + 0.25;
      s.bound(arch.x, ly, arch.z, arch.halfSpan + 1.0);
      s.add(
        yawed(
          lx + cx * 0.48,
          ly,
          lz + sz * 0.48,
          arch.yaw,
          box(0, 0, 0, arch.halfSpan * 0.58, 0.26, 0.42, 0.04),
        ),
        M.stone,
      );
      s.sub(sphere(arch.x + cx * 0.12, ly + 0.08, arch.z + sz * 0.12, 0.52), M.rock);
      s.bound();
      top = Math.max(top, ly + 0.5);
    }
  }

  // ---- 4. Trailside Braziers & South Boundary Gate Pillars -----------------------------
  for (const br of WILDERNESS_BRAZIERS) {
    const gy = wildernessFloorY(br.x, br.z);
    s.bound(br.x, gy + 1.0, br.z, 1.5);
    s.add(box(br.x, gy + 0.32, br.z, 0.42, 0.34, 0.42, 0.04), M.stone);
    s.add(cyl(br.x, gy + 0.95, br.z, 0.28, 0.32, 0.03), M.stone);
    s.add(cyl(br.x, gy + 1.32, br.z, 0.36, 0.1, 0.03), M.gold);
    if (br.lit) {
      s.add(sphere(br.x, gy + 1.5, br.z, 0.22), M.fire);
    }
    s.bound();
  }

  // ---- 5. West Traveler's Campfire (-12, 0, 12) & Camp Props --------------------------
  const camp = WILDERNESS_LANDMARKS.campPos;
  s.bound(camp.x, 0.6, camp.z, 2.2);
  // Stone hearth ring
  for (let i = 0; i < 8; i++) {
    const a = (i / 8) * TAU;
    const sx = camp.x + Math.cos(a) * 0.64;
    const sz = camp.z + Math.sin(a) * 0.64;
    s.add(ellipsoid(sx, 0.16, sz, 0.2, 0.16, 0.18), M.rock);
  }
  // Crossed firewood logs & glowing ember core
  s.add(cone([camp.x - 0.38, 0.1, camp.z - 0.22], [camp.x + 0.28, 0.45, camp.z + 0.25], 0.1, 0.07), M.wood);
  s.add(cone([camp.x + 0.36, 0.1, camp.z - 0.25], [camp.x - 0.25, 0.48, camp.z + 0.22], 0.1, 0.07), M.wood);
  s.add(sphere(camp.x, 0.32, camp.z, 0.28), M.fire);
  s.bound();

  for (const prop of WILDERNESS_CAMP_PROPS) {
    const gy = wildernessFloorY(prop.x, prop.z);
    s.bound(prop.x, gy + 1.2, prop.z, 2.5);
    if (prop.kind === 'tent') {
      // Crimson traveler canvas canopy supported by timber poles
      s.add(yawed(prop.x, gy + 0.85, prop.z, prop.yaw, box(0, 0, 0, 1.25, 0.12, 1.05, 0.04)), M.crimson);
      s.add(yawed(prop.x, gy + 1.05, prop.z, prop.yaw, box(0, 0, 0, 0.9, 0.12, 0.72, 0.04)), M.crimson);
      for (const sx of [-1.05, 1.05]) {
        for (const sz of [-0.85, 0.85]) {
          const c = Math.cos(prop.yaw);
          const sn = Math.sin(prop.yaw);
          const px = prop.x + c * sx + sn * sz;
          const pz = prop.z - sn * sx + c * sz;
          s.add(cyl(px, gy + 0.45, pz, 0.08, 0.48, 0.02), M.wood);
        }
      }
    } else if (prop.kind === 'crates') {
      s.add(yawed(prop.x, gy + 0.34, prop.z, prop.yaw, box(0, 0, 0, 0.42, 0.34, 0.42, 0.03)), M.wood);
      s.add(yawed(prop.x + 0.56, gy + 0.26, prop.z - 0.2, prop.yaw + 0.4, box(0, 0, 0, 0.3, 0.26, 0.3, 0.03)), M.wood);
      s.add(cyl(prop.x - 0.35, gy + 0.38, prop.z + 0.42, 0.24, 0.38, 0.03), M.wood);
    } else {
      // Resting log bench
      s.add(
        cone([prop.x - Math.cos(prop.yaw) * 0.7, gy + 0.22, prop.z - Math.sin(prop.yaw) * 0.7],
          [prop.x + Math.cos(prop.yaw) * 0.7, gy + 0.22, prop.z + Math.sin(prop.yaw) * 0.7], 0.22, 0.2),
        M.wood,
      );
    }
    s.bound();
  }

  // ---- 6. Wilderness Boulders & Frost Outcrops ----------------------------------------
  for (const rk of WILDERNESS_ROCKS) {
    const gy = wildernessFloorY(rk.x, rk.z);
    const maxR = Math.max(rk.rx, rk.ry, rk.rz);
    s.bound(rk.x, gy + rk.ry * 0.45, rk.z, maxR * 1.45);
    s.add(
      displace(
        yawed(rk.x, gy + rk.ry * 0.38, rk.z, rk.yaw, ellipsoid(0, 0, 0, rk.rx, rk.ry, rk.rz)),
        (x, y, z) =>
          -0.22 * maxR * ridge3(x * 0.55 + seed, y * 0.55, z * 0.55) -
          0.08 * snoise3(x * 1.6, y * 1.6, z * 1.6),
      ),
      rk.frost ? M.frostRock : M.rock,
      0.08,
    );
    s.bound();
    top = Math.max(top, gy + rk.ry * 1.45);
  }

  // ---- 7. Mossy Broadleaf Trees & Northern Frost Pines --------------------------------
  const treeNoise = (x: number, y: number, z: number): number =>
    -0.22 * snoise3(x * 1.6 + seed, y * 1.6, z * 1.6) - 0.08 * snoise3(x * 3.8, y * 3.8, z * 3.8);

  for (const tr of WILDERNESS_TREES) {
    const gy = wildernessFloorY(tr.x, tr.z);
    const h = 2.6 * tr.scale;
    s.bound(tr.x, gy + h * 1.05, tr.z, 2.7 * tr.scale);
    s.add(cone([tr.x, gy - 0.15, tr.z], [tr.x, gy + h * 0.85, tr.z], 0.34 * tr.scale, 0.18 * tr.scale), M.wood);

    const matF = tr.frost ? M.frostFoliage : M.foliage;
    if (tr.frost) {
      // Tiered frost-laden pine cones / ellipsoids
      s.add(displace(ellipsoid(tr.x, gy + h * 0.72, tr.z, 1.45 * tr.scale, 0.78 * tr.scale, 1.45 * tr.scale), treeNoise), matF, 0.1);
      s.add(displace(ellipsoid(tr.x, gy + h * 1.15, tr.z, 1.05 * tr.scale, 0.74 * tr.scale, 1.05 * tr.scale), treeNoise), matF, 0.1);
      s.add(displace(ellipsoid(tr.x, gy + h * 1.52, tr.z, 0.62 * tr.scale, 0.65 * tr.scale, 0.62 * tr.scale), treeNoise), matF, 0.08);
      top = Math.max(top, gy + h * 1.9);
    } else {
      // Lush multi-lobe broadleaf canopy
      s.add(displace(ellipsoid(tr.x, gy + h * 1.05, tr.z, 1.48 * tr.scale, 1.12 * tr.scale, 1.48 * tr.scale), treeNoise), matF, 0.12);
      s.add(
        displace(
          ellipsoid(tr.x + 0.55 * tr.scale, gy + h * 0.92, tr.z - 0.42 * tr.scale, 1.05 * tr.scale, 0.85 * tr.scale, 1.05 * tr.scale),
          treeNoise,
        ),
        matF,
        0.12,
      );
      top = Math.max(top, gy + h * 1.7);
    }
    s.bound();
  }

  // ---- Colouring & Regional Climate Biome Blend (28-colour palette) -------------------
  const scale = (c: Rgb, k: number): Rgb => [c[0] * k, c[1] * k, c[2] * k];
  const blend = (a: Rgb, b: Rgb, t: number): Rgb => [mix(a[0], b[0], t), mix(a[1], b[1], t), mix(a[2], b[2], t)];
  const strata = (y: number, x: number, z: number, w = 1.4): number =>
    (Math.floor(y * w + 0.4 * vnoise3(x * 0.4, 0, z * 0.4)) & 1) ? 0.88 : 1.04;

  /** Frost factor in [0, 1] progressing smoothly from south wilderness (0) to north frost road (1). */
  const frostAt = (x: number, z: number): number => {
    const n = vnoise3(x * 0.08 + 5.1, 1.3, z * 0.08 - 3.7) * 6.0;
    return sstep(-4.0, -19.0, z + n - 2.5);
  };

  const groundColor = (x: number, z: number): Rgb => {
    const frost = frostAt(x, z);
    const n = vnoise3(x * 0.22 + seed, 1, z * 0.22);
    const fine = vnoise3(x * 1.4, 3, z * 1.4);

    // 1. Central Shattered-Star Ruin Plaza (around 0, -4, r < 7.5m)
    const pdx = x - WILDERNESS_LANDMARKS.ruinPlazaPos.x;
    const pdz = z - WILDERNESS_LANDMARKS.ruinPlazaPos.z;
    const pr = Math.hypot(pdx, pdz);
    if (pr < 7.5) {
      const pa = (Math.atan2(pdz, pdx) + TAU) % TAU;
      if (Math.abs(pr - 5.2) < 0.16 || Math.abs(pr - 2.4) < 0.14) return C.gold;
      if (pr > 1.2 && pr < 5.2 && Math.abs(Math.sin(pa * 4)) < 0.065 && fine > 0.28) return C.goldDark;
      const ring = Math.floor(pr / 1.35);
      const around = Math.max(8, Math.round((TAU * (ring + 0.5) * 1.35) / 1.5));
      const u = (pa / TAU) * around + (ring & 1) * 0.5;
      const joint = (pr / 1.35 - ring) < 0.06 || (u - Math.floor(u)) < 0.06;
      let col = scale(C.stone, 0.88 + 0.18 * hash3(ring, Math.floor(u), 17));
      if (joint) col = scale(col, 0.62);
      if (frost > 0.25 && fine > 0.45) col = blend(col, C.stoneBright, frost * 0.45);
      else if (fine > 0.66) col = blend(col, C.mossDark, 0.65);
      return col;
    }

    // 2. Traveler's Campfire packed earth clearing (-12, 12)
    const cd = Math.hypot(x - camp.x, z - camp.z);
    if (cd < 3.9) {
      const soot = 1 - 0.35 * (1 - sstep(0.6, 2.2, cd));
      const edge = sstep(2.6, 3.9, cd);
      const dirt = scale(blend(C.rock2, C.rock3, fine), soot);
      return blend(dirt, C.mossDark, edge * 0.55);
    }

    // 3. Chest corner stone plinth rings
    for (const ch of WILDERNESS_LANDMARKS.chestPositions) {
      const d = Math.hypot(x - ch.x, z - ch.z);
      if (d < 1.55) {
        const ring = Math.abs(d - 1.25) < 0.16;
        if (ring) return C.goldDark;
        const tile = ((Math.floor(x * 1.4) + Math.floor(z * 1.4)) & 1) ? 0.92 : 1.05;
        return scale(frost > 0.4 ? C.stoneLight : C.stone, tile);
      }
    }

    // 4. Ancient Flagstone Roads & Trails
    const rDist = distanceToRoad(x, z);
    if (rDist < 2.65) {
      const gx = Math.floor(x * 1.05);
      const gz = Math.floor(z * 1.05);
      const fx = x * 1.05 - gx;
      const fz = z * 1.05 - gz;
      const missing = hash3(gx, gz, 41) < 0.22; // weathered gaps in ancient cobbles
      const joint = fx < 0.08 || fz < 0.08;
      const roadEdge = sstep(1.65, 2.65, rDist);
      let slab = scale(frost > 0.35 ? blend(C.stone, C.stoneLight, frost * 0.65) : C.stone, 0.86 + 0.2 * hash3(gx, gz, 9));
      if (joint) slab = scale(slab, 0.66);
      if (missing) slab = blend(C.rock2, C.mossDark, 0.45 * (1 - frost));
      const shoulder = blend(C.rock2, frost > 0.4 ? C.steelLight : C.mossDark, 0.35 + 0.4 * fine);
      return blend(slab, shoulder, roadEdge);
    }

    // 5. Open Wilderness Meadows -> Northern Frost Highlands
    const meadow = blend(C.mossDark, blend(C.moss, C.mossLight, n * 0.72), 0.32 + 0.62 * n);
    const frostGround = blend(C.steel, blend(C.stoneLight, C.stoneBright, fine * 0.75), 0.35 + 0.65 * n);
    let col = blend(meadow, frostGround, frost);

    // Exposed rocky strata on steeper hills and outer border cliffs
    const r = Math.hypot(x, z);
    const ridge = ridge3(x * 0.075, 2, z * 0.075);
    const rockMix = Math.max(sstep(0.68, 0.86, ridge) * 0.75, sstep(38.0, 44.0, r) * 0.65);
    if (rockMix > 0) {
      const cliffCol = blend(C.rock1, C.rock2, fine);
      col = blend(col, frost > 0.45 ? blend(cliffCol, C.stoneLight, 0.35) : cliffCol, rockMix);
    }
    return col;
  };

  const paint: Paint = (m, x, y, z, n) => {
    const frost = frostAt(x, z);
    if (m === M.fire) {
      const flicker = vnoise3(x * 8, y * 8, z * 8);
      return { c: flicker > 0.48 ? C.goldBright : C.crimsonBright, emissive: true };
    }
    if (m === M.crystal) {
      const glint = vnoise3(x * 6, y * 6, z * 6);
      return { c: glint > 0.45 ? C.steelLight : C.steel, emissive: true };
    }
    if (m === M.gold) {
      return { c: scale(C.gold, 0.9 + 0.2 * vnoise3(x * 4, y * 4, z * 4)) };
    }
    if (m === M.crimson) {
      return { c: scale(C.crimson, 0.88 + 0.22 * vnoise3(x * 3, y * 3, z * 3)) };
    }
    if (m === M.wood) {
      const grain = 0.86 + 0.22 * vnoise3(x * 4, y * 1.5, z * 4);
      return { c: scale(blend(C.rock1, C.goldDark, 0.55), grain) };
    }
    if (m === M.foliage) {
      const t = vnoise3(x * 1.8, y * 1.8, z * 1.8);
      return { c: blend(C.mossDark, blend(C.moss, C.mossLight, t), 0.35 + 0.65 * t), leaf: true };
    }
    if (m === M.frostFoliage) {
      const t = vnoise3(x * 1.8, y * 1.8, z * 1.8);
      const base = blend(C.mossDark, C.steel, 0.55);
      const snowCap = sstep(0.35, 0.85, n[1]);
      return { c: blend(base, C.stoneBright, snowCap * 0.72 + t * 0.2), leaf: true };
    }
    if (m === M.stone) {
      let k = (0.9 + 0.18 * vnoise3(x * 2.2, y * 1.8, z * 2.2)) * strata(y, x, z, 1.15);
      if (Math.abs(y) % 0.85 < 0.05) k *= 0.76;
      let c = scale(n[1] > 0.6 ? C.stoneLight : C.stone, k);
      if (n[1] > 0.52) {
        c = blend(c, frost > 0.4 ? C.stoneBright : C.mossDark, 0.58 * sstep(0.52, 0.92, n[1]));
      }
      return { c };
    }
    if (m === M.rock || m === M.frostRock) {
      const t = 0.3 + 0.7 * vnoise3(x * 0.9, y * 0.9, z * 0.9);
      let c = scale(blend(C.rock1, C.rock2, t), strata(y, x, z, 1.5));
      if (n[1] > 0.55) {
        const cap = m === M.frostRock || frost > 0.45 ? C.stoneBright : C.mossDark;
        c = blend(c, cap, 0.72 * sstep(0.55, 0.94, n[1]));
      }
      return { c };
    }
    // Floor top vs deep cliff underside
    if (n[1] > 0.5) return { c: groundColor(x, z) };
    const t = 0.3 + 0.7 * vnoise3(x * 0.8, y * 0.8, z * 0.8);
    return { c: scale(blend(C.rock0, C.rock1, t), strata(y, x, z, 1.6)) };
  };

  // ---- 8. Swaying Wilderness Grass & Frost Reeds (FreeSplat) ----------------------------
  const free: FreeSplat[] = [];
  const UP: Vec3 = [0, 1, 0];
  const greenTufts: [Rgb, Rgb][] = [
    [C.moss, C.mossLight],
    [C.mossDark, C.moss],
    [C.goldDark, C.gold],
  ];
  const frostTufts: [Rgb, Rgb][] = [
    [C.steelDark, C.steelLight],
    [C.stoneMid, C.stoneBright],
  ];

  const pushGrass = (x: number, gy: number, z: number, h: number, w: number, frost: number): void => {
    const lean = 0.18 + rnd() * 0.32;
    const la = rnd() * TAU;
    const l = Math.hypot(Math.cos(la) * lean, 1, Math.sin(la) * lean);
    const d: Vec3 = [(Math.cos(la) * lean) / l, 1 / l, (Math.sin(la) * lean) / l];
    const q = quatFromTo(UP, d);
    const bank = frost > 0.48 ? frostTufts : greenTufts;
    const [dark, light] = bank[Math.floor(rnd() * bank.length)];
    free.push({
      p: [x + d[0] * h * 0.25, gy + h * 0.22, z + d[2] * h * 0.25],
      s: [w, h * 0.34, w],
      q,
      rgb: [...dark],
      kind: FREE_KIND.sway,
      opacity: 1,
    });
    free.push({
      p: [x + d[0] * h * 0.7, gy + h * 0.62, z + d[2] * h * 0.7],
      s: [w * 0.85, h * 0.34, w * 0.85],
      q,
      rgb: [...light],
      kind: FREE_KIND.sway,
      opacity: 1,
    });
  };

  for (let placed = 0, tries = 0; placed < 620 && tries < 620 * 24; tries++) {
    const a = rnd() * TAU;
    const rad = Math.sqrt(rnd()) * (R - 2.2);
    const x = Math.cos(a) * rad;
    const z = Math.sin(a) * rad;
    // Keep stone roads, central plaza, campfire clearing, and secret cave mouth clear of tall grass
    if (distanceToRoad(x, z) < 2.25) continue;
    if (Math.hypot(x - WILDERNESS_LANDMARKS.ruinPlazaPos.x, z - WILDERNESS_LANDMARKS.ruinPlazaPos.z) < 7.6) continue;
    if (Math.hypot(x - camp.x, z - camp.z) < 3.8) continue;
    if (Math.hypot(x - cave.x, z - cave.z) < 3.8) continue;
    if (vnoise3(x * 0.38, 8, z * 0.38) < 0.44) continue;
    const gy = wildernessFloorY(x, z);
    // Pure ground at gy + 0.55 has SDF dist ≈ 0.55 * 0.72 = 0.396; rocks/trees/arches will be < 0.34
    if (s.dist(x, gy + 0.55, z) < 0.34) continue;
    const frost = frostAt(x, z);
    pushGrass(x, gy, z, 0.32 + rnd() * 0.36, 0.044, frost);
    placed++;
  }

  return {
    shape: s,
    paint,
    free,
    top: top + 0.5,
    bottom: -D - 0.2,
  };
}
