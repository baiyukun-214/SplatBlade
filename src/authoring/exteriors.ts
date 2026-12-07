// Bespoke large-scale exterior 3DGS diorama maps for the wider Aethelan Continent
// & Astral Rift outer-realm battlefield:
//   1. red_forge   (赤炉山脉 · 熔核主炉, 44m x 44m volcanic forge fortress & lava channels)
//   2. frost_lake  (永霜圣境 · 碎镜冰湖, 44m x 44m frozen glacier lake & sunken star-ruins)
//   3. astral_rift (域外战场 · 碎星裂隙, 44m x 44m chained floating islands & celestial rings)
//
// Each exterior map is sampled at crisp dual/balanced density (h = 0.18m, ~140k-210k
// surfels) with dramatic landmarks, baked point lights, interactive outdoor chests,
// terrain hazards, and zero-conflict manifest metadata.

import { box, cone, cyl, shape, sphere, yawed } from './sdf';
import { hash3, mix, ridge3, sstep, vnoise3, type Rng } from './noise';
import { hexToRgb, type Rgb } from '../palette';
import type { ArenaScene, FreeSplat, Obstacle, Paint } from './arena';
import type { Lamp } from './lighting';

export type ExteriorId = 'red_forge' | 'frost_lake' | 'ashen_coast' | 'astral_rift';

export interface ExteriorLandmark {
  id: string;
  name: string;
  kind: 'chest' | 'hazard' | 'portal' | 'easter_egg' | 'npc';
  x: number;
  z: number;
  desc: string;
}

export interface ExteriorSpec {
  id: ExteriorId;
  name: string;
  regionId: string;
  subtitle: string;
  halfExtent: number;
  playRadius: number;
  spawnPos: { x: number; z: number };
  terrainTags: readonly string[];
  obstacles: readonly Obstacle[];
  lamps: readonly Lamp[];
  landmarks: readonly ExteriorLandmark[];
  build: (rnd: Rng) => ArenaScene;
}

const M = {
  ground: 0,
  stone: 1,
  wall: 2,
  gold: 3,
  lava: 4,
  ice: 5,
  astral: 6,
  steel: 7,
  crimson: 8,
  snow: 9,
} as const;

const C = {
  basaltDark: hexToRgb('#1a1519'),
  basalt: hexToRgb('#2c2327'),
  basaltLight: hexToRgb('#44363a'),
  stone: hexToRgb('#636877'),
  stoneDark: hexToRgb('#454956'),
  stoneDeep: hexToRgb('#2e313b'),
  stoneLight: hexToRgb('#8b909c'),
  stoneBright: hexToRgb('#b9bdc4'),
  goldDark: hexToRgb('#5c3f1a'),
  gold: hexToRgb('#a97a2a'),
  goldBright: hexToRgb('#ecc453'),
  crimson: hexToRgb('#8e2130'),
  lavaHot: hexToRgb('#ecc453'),
  lavaMid: hexToRgb('#d8484e'),
  lavaDark: hexToRgb('#8e2130'),
  iceDark: hexToRgb('#262a35'),
  iceMid: hexToRgb('#5f6a80'),
  iceBright: hexToRgb('#a9b4c8'),
  snow: hexToRgb('#b9bdc4'),
  steel: hexToRgb('#5f6a80'),
  steelLight: hexToRgb('#a9b4c8'),
};

const scaleRgb = (c: Rgb, k: number): Rgb => [c[0] * k, c[1] * k, c[2] * k];
const blendRgb = (a: Rgb, b: Rgb, t: number): Rgb => [
  mix(a[0], b[0], t),
  mix(a[1], b[1], t),
  mix(a[2], b[2], t),
];

// ============================================================================
// 1. 赤炉山脉 · 熔核主炉 (Red Forge Mountains - Molten Crucible)
// ============================================================================
function buildRedForge(rnd: Rng): ArenaScene {
  const s = shape();
  const seed = rnd() * 30;
  const R = 21.5;

  // Stepped volcanic basalt plateau with glowing sunken lava rivers on West & East flanks
  s.add((x, y, z) => {
    const r = Math.hypot(x, z);
    const outerRise = sstep(13.5, 20.5, r) * (1.8 + 3.4 * ridge3(x * 0.11 + seed, 0.3, z * 0.11));
    // Two lava trenches curving around the central anvil arena
    const leftChannel = Math.abs(x + 9.2 + Math.sin(z * 0.22) * 1.4) < 1.65 && Math.abs(z) < 13.0;
    const rightChannel = Math.abs(x - 9.2 - Math.sin(z * 0.22) * 1.4) < 1.65 && Math.abs(z) < 13.0;
    const trenchDrop = leftChannel || rightChannel ? -0.42 : 0;
    const h = outerRise + trenchDrop;
    return Math.max((y - h) * 0.75, -1.6 - y, r - R);
  }, M.ground);

  // Two stone bridges spanning the West & East lava channels at z = 0
  for (const bx of [-9.2, 9.2]) {
    s.bound(bx, 0.1, 0, 3.2);
    s.add(box(bx, 0.04, 0, 2.2, 0.16, 1.85, 0.04), M.stone);
    s.add(box(bx, 0.36, -1.75, 2.2, 0.22, 0.18, 0.03), M.wall);
    s.add(box(bx, 0.36, 1.75, 2.2, 0.22, 0.18, 0.03), M.wall);
    s.bound();
  }

  // Four massive iron-banded anvil pillars around the tactical battlefield (knockback targets!)
  const pillars: Array<[number, number]> = [
    [-4.8, -4.8],
    [4.8, -4.8],
    [-4.8, 4.8],
    [4.8, 4.8],
  ];
  for (const [px, pz] of pillars) {
    s.bound(px, 1.8, pz, 2.6);
    s.add(box(px, 0.3, pz, 1.05, 0.3, 1.05, 0.05), M.wall);
    s.add(cyl(px, 1.65, pz, 0.72, 1.35, 0.05), M.steel);
    s.add(cyl(px, 2.95, pz, 0.92, 0.18, 0.04), M.gold);
    s.add(sphere(px, 3.25, pz, 0.34), M.lava);
    s.bound();
  }

  // North elevated Molten Forge Boss Throne & Twin Towering Smokestacks (z = -12.5)
  s.bound(0, 2.4, -12.8, 8.5);
  s.add(box(0, 0.55, -12.6, 6.2, 0.55, 3.2, 0.06), M.wall);
  s.add(box(0, 0.28, -9.1, 4.2, 0.28, 0.85, 0.04), M.stone);
  // Central colossal forge crucible emitting lava glow
  s.add(cyl(0, 1.65, -13.2, 1.85, 0.72, 0.08), M.steel);
  s.add(cyl(0, 2.25, -13.2, 1.42, 0.16, 0.04), M.lava);
  // Twin forge chimneys
  for (const sx of [-4.8, 4.8]) {
    s.add(box(sx, 3.4, -14.2, 1.15, 3.4, 1.15, 0.08), M.wall);
    s.add(box(sx, 6.9, -14.2, 1.32, 0.22, 1.32, 0.04), M.steel);
    s.add(sphere(sx, 7.15, -14.2, 0.55), M.lava);
  }
  s.bound();

  // Three explosive molten keg clusters on the tactical floor (interactive kick-to-explode!)
  for (const [kx, kz] of [[-2.4, -1.8], [2.8, 1.5], [0, 5.8]] as Array<[number, number]>) {
    s.bound(kx, 0.5, kz, 1.2);
    s.add(cyl(kx, 0.48, kz, 0.44, 0.48, 0.06), M.crimson);
    s.add(cyl(kx, 0.48, kz, 0.46, 0.1, 0.02), M.gold);
    s.add(sphere(kx, 0.96, kz, 0.18), M.lava);
    s.bound();
  }

  const paint: Paint = (m, x, y, z, n) => {
    if (m === M.lava) {
      const pulse = 0.5 + 0.5 * vnoise3(x * 2.2, y * 2.2, z * 2.2);
      return { c: blendRgb(C.lavaMid, C.lavaHot, pulse), emissive: true };
    }
    if (m === M.gold) return { c: C.goldBright };
    if (m === M.crimson) return { c: C.crimson };
    if (m === M.steel) return { c: scaleRgb(C.steel, 0.85 + 0.2 * vnoise3(x * 3, y * 3, z * 3)) };
    if (m === M.wall || m === M.stone) {
      const k = 0.85 + 0.2 * hash3(Math.floor(x * 1.3), Math.floor(y * 1.8), Math.floor(z * 1.3));
      return { c: scaleRgb(m === M.wall ? C.basaltLight : C.stoneDark, k) };
    }
    // Ground: sunken lava channels glow hot orange-gold; basalt rock elsewhere
    if (y < -0.22) {
      const flow = 0.4 + 0.6 * vnoise3(x * 1.6, 0, z * 1.6);
      return { c: blendRgb(C.lavaDark, C.lavaHot, flow), emissive: true };
    }
    if (n[1] > 0.55) {
      const gx = Math.floor(x * 0.8);
      const gz = Math.floor(z * 0.8);
      const crack = x * 0.8 - gx < 0.06 || z * 0.8 - gz < 0.06;
      const base = blendRgb(C.basaltDark, C.basalt, 0.4 + 0.6 * hash3(gx, gz, 5));
      return { c: crack ? C.lavaDark : base };
    }
    return { c: C.basaltDark };
  };

  return { shape: s, paint, free: [] as FreeSplat[], top: 7.8, bottom: -1.8 };
}

// ============================================================================
// 2. 永霜圣境 · 碎镜冰湖 (Frostmirror Tundra - Shattered Glacier Lake)
// ============================================================================
function buildFrostLake(rnd: Rng): ArenaScene {
  const s = shape();
  const seed = rnd() * 50;
  const R = 21.5;

  // Flat frozen mirror lake basin encircled by jagged snowy glacier ridges
  s.add((x, y, z) => {
    const r = Math.hypot(x, z);
    const rim = sstep(12.8, 20.5, r) * (1.4 + 4.2 * ridge3(x * 0.12 + seed, 0.4, z * 0.12));
    // Slight sunken ice mirror surface inside r < 11m
    const lakeBasin = r < 10.8 ? -0.18 * (1 - sstep(9.2, 10.8, r)) : 0;
    return Math.max((y - (rim + lakeBasin)) * 0.74, -1.5 - y, r - R);
  }, M.ground);

  // Ancient half-sunken celestial brass ring emerging diagonally from the frozen lake
  s.bound(0, 1.5, -6.5, 6.2);
  s.add(yawed(0, 1.6, -6.5, 0.35, box(0, 0, 0, 4.6, 0.28, 0.45, 0.06)), M.gold);
  s.add(yawed(-3.8, 1.4, -5.2, 0.2, box(0, 0, 0, 0.55, 1.6, 0.55, 0.05)), M.wall);
  s.add(yawed(3.8, 1.9, -7.8, -0.25, box(0, 0, 0, 0.55, 2.1, 0.55, 0.05)), M.wall);
  s.bound();

  // Four crystalline ice monolith pillars on the frozen lake (slide-knockback targets!)
  const icePillars: Array<[number, number]> = [
    [-5.4, -3.6],
    [5.4, -3.6],
    [-4.8, 5.2],
    [4.8, 5.2],
  ];
  for (const [ix, iz] of icePillars) {
    s.bound(ix, 1.7, iz, 2.6);
    s.add(cone([ix, 0, iz], [ix, 3.1, iz], 0.85, 0.28), M.ice);
    s.add(box(ix, 0.25, iz, 0.95, 0.25, 0.95, 0.06), M.wall);
    s.bound();
  }

  // North ruined star-oracle sanctuary arch & glowing frost rune pedestal (0, -11.8)
  s.bound(0, 2.2, -11.8, 6.5);
  s.add(box(0, 0.42, -11.8, 4.8, 0.42, 2.4, 0.05), M.wall);
  for (const sx of [-3.4, 3.4]) {
    s.add(cyl(sx, 2.1, -12.4, 0.62, 1.9, 0.05), M.wall);
    s.add(box(sx, 4.1, -12.4, 0.82, 0.2, 0.82, 0.04), M.gold);
  }
  s.add(box(0, 4.35, -12.4, 4.2, 0.35, 0.72, 0.05), M.wall);
  s.add(sphere(0, 1.55, -11.8, 0.55), M.astral);
  s.bound();

  const paint: Paint = (m, x, y, z, n) => {
    if (m === M.astral) return { c: C.iceBright, emissive: true };
    if (m === M.gold) return { c: C.goldBright };
    if (m === M.ice) {
      const shine = 0.5 + 0.5 * vnoise3(x * 2.5, y * 2.5, z * 2.5);
      return { c: blendRgb(C.iceMid, C.iceBright, shine), emissive: shine > 0.78 };
    }
    if (m === M.wall) {
      const k = 0.88 + 0.16 * hash3(Math.floor(x * 1.4), Math.floor(y * 1.8), Math.floor(z * 1.4));
      return { c: scaleRgb(C.stoneLight, k) };
    }
    const r = Math.hypot(x, z);
    if (n[1] > 0.55) {
      // Shattered mirror ice surface inside r < 10.5m
      if (r < 10.5) {
        const crack = ridge3(x * 0.45, 0.2, z * 0.45);
        if (crack > 0.82) return { c: C.iceBright, emissive: true };
        const sheen = 0.35 + 0.65 * vnoise3(x * 0.3, 1, z * 0.3);
        return { c: blendRgb(C.iceDark, C.iceMid, sheen) };
      }
      // Snow-blanketed tundra bank & ridges
      const snowNoise = 0.88 + 0.14 * vnoise3(x * 0.5, 2, z * 0.5);
      return { c: scaleRgb(C.snow, snowNoise) };
    }
    return { c: C.stoneDark };
  };

  return { shape: s, paint, free: [] as FreeSplat[], top: 6.2, bottom: -1.7 };
}

// ============================================================================
// 3. 域外战场 · 碎星裂隙 (Astral Rift - Chained Floating Islands)
// ============================================================================
function buildAstralRift(_rnd: Rng): ArenaScene {
  const s = shape();

  // Central octagonal celestial temple floating island (r = 10.5m, sheer drop-off!)
  s.bound(0, -1.2, 0, 12.0);
  s.add((x, y, z) => {
    const r = Math.max(Math.hypot(x, z), Math.max(Math.abs(x), Math.abs(z)) * 1.06);
    const taper = y < 0 ? r - (10.5 + y * 1.45) : r - 10.5;
    return Math.max(y, -3.2 - y, taper);
  }, M.ground);
  s.bound();

  // Three satellite floating islands (West, East, North) connected by starlight bridges & golden chains
  const satellites: Array<{ x: number; z: number; r: number; y: number }> = [
    { x: -15.5, z: 0, r: 4.2, y: 0.25 },
    { x: 15.5, z: 0, r: 4.2, y: 0.25 },
    { x: 0, z: -16.2, r: 5.0, y: 0.8 },
  ];
  for (const sat of satellites) {
    s.bound(sat.x, sat.y - 1.0, sat.z, sat.r + 2.5);
    s.add((x, y, z) => {
      const r = Math.hypot(x - sat.x, z - sat.z);
      const dy = y - sat.y;
      const taper = dy < 0 ? r - (sat.r + dy * 1.2) : r - sat.r;
      return Math.max(dy, -2.6 - dy, taper);
    }, M.ground);
    // Glowing teleport star-pad at center of each satellite island
    s.add(cyl(sat.x, sat.y + 0.08, sat.z, 1.35, 0.08, 0.02), M.astral);
    s.bound();
  }

  // Narrow glowing star-bridges & heavy golden chains linking islands
  for (const sx of [-1, 1]) {
    s.bound(sx * 10.8, 0.1, 0, 3.5);
    s.add(box(sx * 10.8, 0.08, 0, 2.2, 0.12, 1.15, 0.03), M.stone);
    s.add(box(sx * 10.8, 0.18, -1.05, 2.2, 0.06, 0.1, 0.02), M.gold);
    s.add(box(sx * 10.8, 0.18, 1.05, 2.2, 0.06, 0.1, 0.02), M.gold);
    s.bound();
  }
  // North causeway to Archon's Throne island
  s.bound(0, 0.4, -10.8, 3.8);
  s.add(box(0, 0.35, -10.8, 1.65, 0.15, 2.3, 0.03), M.stone);
  s.add(box(-1.55, 0.48, -10.8, 0.12, 0.08, 2.3, 0.02), M.gold);
  s.add(box(1.55, 0.48, -10.8, 0.12, 0.08, 2.3, 0.02), M.gold);
  s.bound();

  // Four broken obsidian temple obelisks on the main island (knockback pillars!)
  for (const [px, pz] of [[-5.2, -5.2], [5.2, -5.2], [-5.2, 5.2], [5.2, 5.2]] as Array<[number, number]>) {
    s.bound(px, 1.9, pz, 2.6);
    s.add(box(px, 1.65, pz, 0.68, 1.65, 0.68, 0.05), M.wall);
    s.add(box(px, 3.4, pz, 0.82, 0.14, 0.82, 0.03), M.gold);
    // Floating detached capstone hovering above each obelisk
    s.add(sphere(px, 4.15, pz, 0.38), M.astral);
    s.bound();
  }

  // Colossal fractured golden astrolabe ring towering behind the North Throne island (0, 5.5, -19.0)
  s.bound(0, 5.2, -18.5, 7.5);
  s.add(box(0, 1.2, -18.2, 2.8, 0.45, 1.8, 0.05), M.wall);
  s.add(sphere(0, 5.0, -18.8, 1.15), M.astral);
  s.add(yawed(0, 5.0, -18.8, 0.25, box(0, 0, 0, 5.8, 0.34, 0.42, 0.06)), M.gold);
  s.add(yawed(0, 5.0, -18.8, -0.35, box(0, 0, 0, 0.34, 5.4, 0.42, 0.06)), M.gold);
  s.bound();

  const paint: Paint = (m, x, y, z, n) => {
    if (m === M.astral) return { c: C.iceBright, emissive: true };
    if (m === M.gold) return { c: C.goldBright };
    if (m === M.wall || m === M.stone) {
      const k = 0.88 + 0.16 * hash3(Math.floor(x * 1.2), Math.floor(y * 1.6), Math.floor(z * 1.2));
      return { c: scaleRgb(m === M.wall ? C.stoneDeep : C.stoneDark, k) };
    }
    if (n[1] > 0.55) {
      const r = Math.hypot(x, z);
      // Giant celestial astrolabe ring inlaid into the central platform floor
      if (Math.abs(r - 7.8) < 0.22 || Math.abs(r - 3.6) < 0.18) return { c: C.goldBright };
      if (r < 10.5 && (Math.abs(x) < 0.18 || Math.abs(z) < 0.18)) return { c: C.gold };
      const tile = (Math.floor(x * 0.85) + Math.floor(z * 0.85)) & 1 ? 0.9 : 1.06;
      return { c: scaleRgb(C.stoneDeep, tile) };
    }
    return { c: C.basaltDark };
  };

  return { shape: s, paint, free: [] as FreeSplat[], top: 10.8, bottom: -3.4 };
}

// ============================================================================
// 4. 晦暗王陵 · 灰烬海岸 (Ashen Coast - Cursed Necropolis & Tidal Cliffs)
// ============================================================================
function buildAshenCoast(rnd: Rng): ArenaScene {
  const s = shape();
  const seed = rnd() * 70;
  const R = 21.5;

  s.add((x, y, z) => {
    const r = Math.hypot(x, z);
    const cliff = sstep(13.5, 20.5, r) * (1.2 + 3.2 * ridge3(x * 0.1 + seed, 0.2, z * 0.1));
    const inTide = x > 6.5 && z > -6.0 && z < 11.0;
    const tideDrop = inTide ? -0.45 : 0;
    return Math.max((y - (cliff + tideDrop)) * 0.74, -1.6 - y, r - R);
  }, M.ground);

  const tombs: Array<[number, number, number]> = [
    [-5.8, -4.2, 0.15],
    [-2.4, -5.0, -0.1],
    [2.6, -4.6, 0.2],
    [-5.2, 3.6, -0.18],
    [1.8, 4.4, 0.12],
    [5.0, 2.2, -0.22],
  ];
  for (const [tx, tz, yaw] of tombs) {
    s.bound(tx, 1.3, tz, 2.2);
    s.add(yawed(tx, 1.15, tz, yaw, box(0, 0, 0, 0.52, 1.15, 0.24, 0.05)), M.wall);
    s.add(yawed(tx, 0.18, tz, yaw, box(0, 0, 0, 0.72, 0.18, 0.42, 0.04)), M.stone);
    s.bound();
  }

  s.bound(0, 3.0, -12.8, 8.2);
  s.add(box(0, 0.48, -12.4, 5.8, 0.48, 2.8, 0.05), M.stone);
  for (const sx of [-4.2, 4.2]) {
    s.add(box(sx, 2.9, -13.6, 1.05, 2.9, 1.05, 0.06), M.wall);
    s.add(cone([sx, 5.8, -13.6], [sx, 7.6, -13.6], 1.1, 0.12), M.wall);
  }
  s.add(box(0, 2.4, -14.2, 3.2, 2.4, 0.72, 0.05), M.wall);
  s.add(cyl(0, 1.15, -12.0, 0.85, 0.42, 0.04), M.gold);
  s.add(sphere(0, 1.85, -12.0, 0.46), M.astral);
  s.bound();

  s.bound(10.5, 0.2, 1.5, 4.5);
  s.add(box(10.5, 0.06, 1.5, 3.6, 0.18, 1.55, 0.04), M.stone);
  s.add(cyl(13.8, 0.9, 0.2, 0.24, 0.9, 0.03), M.wall);
  s.add(sphere(13.8, 1.95, 0.2, 0.24), M.astral);
  s.bound();

  const paint: Paint = (m, x, y, z, n) => {
    if (m === M.astral) return { c: C.iceBright, emissive: true };
    if (m === M.gold) return { c: C.gold };
    if (m === M.wall || m === M.stone) {
      const k = 0.84 + 0.18 * hash3(Math.floor(x * 1.4), Math.floor(y * 1.9), Math.floor(z * 1.4));
      return { c: scaleRgb(m === M.wall ? C.stoneDeep : C.stoneDark, k) };
    }
    if (y < -0.22) {
      const mist = 0.45 + 0.55 * vnoise3(x * 1.5, 0, z * 1.5);
      return { c: blendRgb(C.iceDark, C.iceMid, mist), emissive: mist > 0.72 };
    }
    if (n[1] > 0.55) {
      const gx = Math.floor(x * 0.85);
      const gz = Math.floor(z * 0.85);
      const ash = blendRgb(C.basalt, C.stoneDark, 0.35 + 0.65 * hash3(gx, gz, 17));
      return { c: ash };
    }
    return { c: C.basaltDark };
  };

  return { shape: s, paint, free: [] as FreeSplat[], top: 8.2, bottom: -1.8 };
}

// ============================================================================
// Master Exterior Registry
// ============================================================================
export const EXTERIOR_SPECS: Record<ExteriorId, ExteriorSpec> = {
  red_forge: {
    id: 'red_forge',
    name: '赤炉山脉 · 熔核主炉',
    regionId: 'red_forge_mountains',
    subtitle: '第一幕室外主战场 · 44m 火山锻造高台',
    halfExtent: 21.5,
    playRadius: 14.5,
    spawnPos: { x: 0, z: 9.2 },
    terrainTags: ['熔岩河道', '自爆熔岩桶', '铁砧巨柱', '双烟囱锻炉'],
    obstacles: [
      { x: -4.8, z: -4.8, r: 1.15 },
      { x: 4.8, z: -4.8, r: 1.15 },
      { x: -4.8, z: 4.8, r: 1.15 },
      { x: 4.8, z: 4.8, r: 1.15 },
      { x: 0, z: -13.2, r: 2.1 },
    ],
    lamps: [
      { pos: [0, 3.1, -13.2], color: [1.0, 0.48, 0.16], power: 4.5 },
      { pos: [-9.2, 0.8, -5.0], color: [1.0, 0.42, 0.14], power: 2.6 },
      { pos: [9.2, 0.8, -5.0], color: [1.0, 0.42, 0.14], power: 2.6 },
      { pos: [-9.2, 0.8, 5.0], color: [1.0, 0.42, 0.14], power: 2.6 },
      { pos: [9.2, 0.8, 5.0], color: [1.0, 0.42, 0.14], power: 2.6 },
    ],
    landmarks: [
      { id: 'forge_keg_1', name: '不稳定熔岩桶', kind: 'hazard', x: -2.4, z: -1.8, desc: '击退命中即引爆周围 2 格' },
      { id: 'forge_chest', name: '黑铁熔核战利品箱', kind: 'chest', x: -13.2, z: 0, desc: '跨越西侧熔岩桥可开启，含稀有锻造星铁' },
      { id: 'forge_throne', name: '锻造之王主炉', kind: 'portal', x: 0, z: -11.0, desc: '触发第一幕 Boss 战' },
    ],
    build: buildRedForge,
  },

  frost_lake: {
    id: 'frost_lake',
    name: '永霜圣境 · 碎镜冰湖',
    regionId: 'frostmirror_tundra',
    subtitle: '第二幕室外主战场 · 44m 冰封古遗迹',
    halfExtent: 21.5,
    playRadius: 14.5,
    spawnPos: { x: 0, z: 9.5 },
    terrainTags: ['滑行冰面（击退+1格）', '冰晶断柱', '半埋古星环'],
    obstacles: [
      { x: -5.4, z: -3.6, r: 1.0 },
      { x: 5.4, z: -3.6, r: 1.0 },
      { x: -4.8, z: 5.2, r: 1.0 },
      { x: 4.8, z: 5.2, r: 1.0 },
      { x: 0, z: -12.4, r: 1.8 },
    ],
    lamps: [
      { pos: [0, 2.5, -11.8], color: [0.55, 0.86, 1.0], power: 3.8 },
      { pos: [-5.4, 2.4, -3.6], color: [0.58, 0.84, 1.0], power: 2.0 },
      { pos: [5.4, 2.4, -3.6], color: [0.58, 0.84, 1.0], power: 2.0 },
      { pos: [0, 2.2, -6.5], color: [1.0, 0.84, 0.45], power: 2.2 },
    ],
    landmarks: [
      { id: 'frost_ring_egg', name: '冰封古星环残片', kind: 'easter_egg', x: 0, z: -5.8, desc: '调查揭示北境一夜冰封的星陨真相' },
      { id: 'frost_chest', name: '冰晶秘匣', kind: 'chest', x: 8.6, z: -7.5, desc: '冰湖东北岸遗迹宝箱，含寒霜遗物' },
    ],
    build: buildFrostLake,
  },

  ashen_coast: {
    id: 'ashen_coast',
    name: '晦暗王陵 · 灰烬海岸',
    regionId: 'ashen_coast',
    subtitle: '第三幕室外主战场 · 44m 诅咒海岸与亡灵大教堂',
    halfExtent: 21.5,
    playRadius: 14.5,
    spawnPos: { x: 0, z: 9.2 },
    terrainTags: ['潮汐毒雾', '可推倒古墓碑', '裂隙渡口码头'],
    obstacles: [
      { x: -5.8, z: -4.2, r: 0.85 },
      { x: -2.4, z: -5.0, r: 0.85 },
      { x: 2.6, z: -4.6, r: 0.85 },
      { x: -5.2, z: 3.6, r: 0.85 },
      { x: 1.8, z: 4.4, r: 0.85 },
      { x: 5.0, z: 2.2, r: 0.85 },
      { x: 0, z: -12.4, r: 2.2 },
    ],
    lamps: [
      { pos: [0, 2.4, -12.0], color: [0.68, 0.58, 1.0], power: 4.2 },
      { pos: [13.8, 2.1, 0.2], color: [0.55, 0.85, 1.0], power: 2.6 },
      { pos: [-5.8, 1.8, -4.2], color: [0.65, 0.56, 0.95], power: 1.8 },
    ],
    landmarks: [
      { id: 'ashen_ferry_pier', name: '裂隙渡口灯柱', kind: 'portal', x: 12.6, z: 1.5, desc: '通往域外星隙的古老渡口' },
      { id: 'ashen_crypt_chest', name: '晦暗王陵陪葬箱', kind: 'chest', x: -7.5, z: -7.8, desc: '藏在西侧墓碑群后的古代遗物箱' },
    ],
    build: buildAshenCoast,
  },

  astral_rift: {
    id: 'astral_rift',
    name: '域外战场 · 碎星裂隙',
    regionId: 'astral_rift',
    subtitle: '终局与碎星塔室外战场 · 44m 锁链浮空群岛',
    halfExtent: 21.5,
    playRadius: 18.0,
    spawnPos: { x: 0, z: 7.5 },
    terrainTags: ['无护栏星渊（击退落渊秒杀）', '三座跨岛传送星阵', '巨型旋转星环'],
    obstacles: [
      { x: -5.2, z: -5.2, r: 0.95 },
      { x: 5.2, z: -5.2, r: 0.95 },
      { x: -5.2, z: 5.2, r: 0.95 },
      { x: 5.2, z: 5.2, r: 0.95 },
    ],
    lamps: [
      { pos: [0, 5.2, -18.2], color: [0.62, 0.88, 1.0], power: 5.2 },
      { pos: [-15.5, 1.5, 0], color: [0.55, 0.85, 1.0], power: 2.8 },
      { pos: [15.5, 1.5, 0], color: [0.55, 0.85, 1.0], power: 2.8 },
      { pos: [0, 2.2, 0], color: [1.0, 0.82, 0.44], power: 2.6 },
    ],
    landmarks: [
      { id: 'rift_pad_w', name: '西岛传送星阵', kind: 'portal', x: -15.5, z: 0, desc: '瞬间跃迁至东侧浮岛侧翼' },
      { id: 'rift_pad_e', name: '东岛传送星阵', kind: 'portal', x: 15.5, z: 0, desc: '瞬间跃迁至西侧浮岛侧翼' },
      { id: 'rift_throne', name: '碎星执政官王座', kind: 'portal', x: 0, z: -16.2, desc: '终局 Boss 战触发点' },
    ],
    build: buildAstralRift,
  },
};
