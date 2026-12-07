// Cutaway HD-2D diorama interior scenes for Dawnstar Citadel (晨星王都):
//   1. tavern   (碎星酒馆,     exterior: west_tavern)
//   2. archive  (星穹秘藏馆,   exterior: ne_archive)
//   3. armory   (王室军械秘库, exterior: west_armory_shop)
//   4. barracks (骑士团营房,   exterior: east_barracks)
//   5. manor    (星纹贵族宅邸, exterior: nw_manor)
//   6. market   (炼金与草药铺, exterior: se_market_shop)
//   7. cottage  (祈星民居小屋, exterior: sw_cottage)
//
// Each room is a floating cutaway diorama (full walls on North -Z and West -X,
// open South +Z & East +X cutaway rim + open roof) so isometric cameras never
// clip through walls, sampled at high density (h = 0.11m).

import { box, cyl, shape, sphere, yawed, type Vec3 } from './sdf';
import { hash3, mix, vnoise3, type Rng } from './noise';
import { hexToRgb, type Rgb } from '../palette';
import type { ArenaScene, FreeSplat, Obstacle, Paint } from './arena';
import type { Lamp } from './lighting';

export type InteriorId =
  | 'tavern'
  | 'archive'
  | 'armory'
  | 'barracks'
  | 'manor'
  | 'market'
  | 'cottage';

export interface InteriorNpcSpawn {
  id: string;
  name: string;
  role: string;
  x: number;
  z: number;
  facingYaw: number;
  schedule?: 'always' | 'day' | 'night';
  modal?: 'tavern_card' | 'camp_cooking' | 'forge_qte' | 'equipment' | 'chapter_map' | 'training_trial';
  greeting: string;
  chatter?: readonly string[];
}

export interface InteriorChestSpec {
  id: string;
  name: string;
  x: number;
  z: number;
  unlockCondition?: string;
  reward: {
    type: 'weapon' | 'armor' | 'relic' | 'spell';
    itemId: string;
    itemName: string;
    desc: string;
  };
}

export interface InteriorEasterEggSpec {
  id: string;
  name: string;
  x: number;
  z: number;
  hint: string;
  storyLines: readonly string[];
  achievementId?: string;
}

export interface InteriorSpec {
  id: InteriorId;
  name: string;
  subtitle: string;
  exteriorBuildingId: string;
  exteriorDoorPos: { x: number; z: number };
  spawnPos: { x: number; z: number };
  exitDoorPos: { x: number; z: number };
  halfW: number;
  halfD: number;
  obstacles: readonly Obstacle[];
  lamps: readonly Lamp[];
  npcs: readonly InteriorNpcSpawn[];
  chests: readonly InteriorChestSpec[];
  easterEggs: readonly InteriorEasterEggSpec[];
  build: (rnd: Rng) => ArenaScene;
}

const M = {
  floor: 0,
  wall: 1,
  wood: 2,
  woodDark: 3,
  gold: 4,
  crimson: 5,
  ember: 6,
  astral: 7,
  steel: 8,
  stoneDark: 9,
  moss: 10,
  crimsonDark: 11,
} as const;

const C = {
  stone: hexToRgb('#636877'),
  stoneDark: hexToRgb('#454956'),
  stoneDeep: hexToRgb('#2e313b'),
  stoneLight: hexToRgb('#8b909c'),
  wood: hexToRgb('#604d4e'),
  woodDark: hexToRgb('#44363a'),
  woodDeep: hexToRgb('#2c2327'),
  goldDark: hexToRgb('#5c3f1a'),
  gold: hexToRgb('#a97a2a'),
  goldBright: hexToRgb('#ecc453'),
  crimson: hexToRgb('#8e2130'),
  crimsonDark: hexToRgb('#4a121c'),
  ember: hexToRgb('#ecc453'),
  emberHot: hexToRgb('#d8484e'),
  steel: hexToRgb('#5f6a80'),
  steelLight: hexToRgb('#a9b4c8'),
  astral: hexToRgb('#a9b4c8'),
  moss: hexToRgb('#3c5a2c'),
  mossLight: hexToRgb('#649140'),
};

const scaleRgb = (c: Rgb, k: number): Rgb => [c[0] * k, c[1] * k, c[2] * k];
const blendRgb = (a: Rgb, b: Rgb, t: number): Rgb => [
  mix(a[0], b[0], t),
  mix(a[1], b[1], t),
  mix(a[2], b[2], t),
];

/** Shared cutaway stone-and-timber room shell: full walls on North (-Z) and West (-X). */
function addCutawayShell(
  s: ReturnType<typeof shape>,
  halfW: number,
  halfD: number,
  wallH: number,
  floorMat: number,
  wallMat: number,
  trimMat: number,
): void {
  const slabH = 0.72;
  s.bound(0, -slabH / 2, 0, Math.hypot(halfW, halfD) + 1.5);
  s.add(box(0, -slabH / 2, 0, halfW + 0.35, slabH / 2, halfD + 0.35, 0.06), floorMat);
  s.add(box(0, -0.22, halfD + 0.55, 1.35, 0.24, 0.42, 0.04), wallMat);
  s.bound();

  const thick = 0.55;
  s.bound(0, wallH / 2, -halfD - thick / 2, halfW + wallH);
  s.add(box(0, wallH / 2, -halfD - thick / 2, halfW + thick, wallH / 2, thick / 2, 0.04), wallMat);
  s.add(box(0, wallH + 0.08, -halfD - thick / 2, halfW + thick + 0.08, 0.12, thick / 2 + 0.06, 0.03), trimMat);
  s.bound();

  s.bound(-halfW - thick / 2, wallH / 2, 0, halfD + wallH);
  s.add(box(-halfW - thick / 2, wallH / 2, 0, thick / 2, wallH / 2, halfD + thick, 0.04), wallMat);
  s.add(box(-halfW - thick / 2, wallH + 0.08, 0, thick / 2 + 0.06, 0.12, halfD + thick + 0.08, 0.03), trimMat);
  s.bound();

  const pillars: Vec3[] = [
    [-halfW - 0.18, wallH / 2, -halfD - 0.18],
    [0, wallH / 2, -halfD - 0.12],
    [halfW + 0.18, wallH / 2, -halfD - 0.18],
    [-halfW - 0.18, wallH / 2, 0],
    [-halfW - 0.18, wallH / 2, halfD + 0.18],
  ];
  for (const [px, py, pz] of pillars) {
    s.bound(px, py, pz, wallH);
    s.add(box(px, py, pz, 0.38, wallH / 2 + 0.12, 0.38, 0.04), trimMat);
    s.bound();
  }

  s.bound(halfW + 0.16, 0.14, 0, halfD + 1.0);
  s.add(box(halfW + 0.16, 0.14, 0, 0.18, 0.18, halfD + 0.25, 0.03), wallMat);
  s.bound();
  for (const sx of [-1, 1]) {
    const cx = sx * (halfW * 0.5 + 0.72);
    const hx = halfW * 0.5 - 0.65;
    s.bound(cx, 0.14, halfD + 0.16, hx + 1.0);
    s.add(box(cx, 0.14, halfD + 0.16, hx, 0.18, 0.18, 0.03), wallMat);
    s.bound();
  }
}

/** Ornate treasure chest SDF (gold-rimmed oak/steel box with rounded lid). */
function addChest(s: ReturnType<typeof shape>, x: number, z: number, yaw: number, bodyMat: number): void {
  s.bound(x, 0.5, z, 1.5);
  s.add(yawed(x, 0.32, z, yaw, box(0, 0, 0, 0.55, 0.32, 0.38, 0.04)), bodyMat);
  s.add(yawed(x, 0.66, z, yaw, box(0, 0, 0, 0.57, 0.12, 0.4, 0.06)), M.gold);
  s.add(yawed(x, 0.5, z, yaw, box(0, 0, 0.4, 0.1, 0.12, 0.04, 0.02)), M.ember);
  s.bound();
}

/** Simple wooden bed with mattress and headboard. */
function addBed(s: ReturnType<typeof shape>, x: number, z: number, yaw: number, blanketMat: number): void {
  s.bound(x, 0.6, z, 2.0);
  s.add(yawed(x, 0.28, z, yaw, box(0, 0, 0, 0.68, 0.24, 1.15, 0.04)), M.woodDark);
  s.add(yawed(x, 0.48, z, yaw, box(0, 0, 0.08, 0.62, 0.12, 0.96, 0.04)), blanketMat);
  s.add(yawed(x, 0.68, z, yaw, box(0, 0, -1.06, 0.68, 0.46, 0.1, 0.03)), M.woodDark);
  s.bound();
}

// ============================================================================
// 1. 碎星酒馆 (Dawnstar Tavern)
// ============================================================================
function buildTavern(_rnd: Rng): ArenaScene {
  const halfW = 6.8;
  const halfD = 5.6;
  const wallH = 3.6;
  const s = shape();

  addCutawayShell(s, halfW, halfD, wallH, M.floor, M.wall, M.woodDark);

  s.bound(-1.2, 1.8, -4.9, 2.8);
  s.add(box(-1.2, 1.0, -5.0, 1.25, 1.0, 0.7, 0.05), M.wall);
  s.sub(box(-1.2, 0.58, -4.55, 0.68, 0.56, 0.48, 0.04), M.stoneDark);
  s.add(box(-1.2, 2.55, -5.1, 0.78, 1.25, 0.55, 0.05), M.wall);
  s.add(box(-1.2, 1.65, -4.85, 1.4, 0.12, 0.8, 0.03), M.woodDark);
  s.add(sphere(-1.2, 0.32, -4.72, 0.36), M.ember);
  s.bound();

  s.bound(-4.0, 0.6, -1.6, 3.6);
  s.add(box(-3.6, 0.55, -1.8, 0.42, 0.55, 2.2, 0.04), M.wood);
  s.add(box(-3.6, 1.12, -1.8, 0.5, 0.07, 2.3, 0.03), M.woodDark);
  s.add(box(-5.0, 0.55, -3.6, 1.2, 0.55, 0.42, 0.04), M.wood);
  s.add(box(-5.0, 1.12, -3.6, 1.28, 0.07, 0.5, 0.03), M.woodDark);
  s.bound();

  for (const sz of [-2.8, -1.8, -0.8]) {
    s.bound(-2.65, 0.35, sz, 0.6);
    s.add(cyl(-2.65, 0.32, sz, 0.22, 0.32, 0.03), M.woodDark);
    s.bound();
  }

  const barrels: Vec3[] = [
    [-5.8, 0.52, -2.5],
    [-5.8, 0.52, -1.4],
    [-5.8, 0.52, -0.3],
    [4.4, 0.52, -0.2],
    [5.4, 0.52, -0.1],
  ];
  for (const [bx, by, bz] of barrels) {
    s.bound(bx, by, bz, 0.9);
    s.add(cyl(bx, by, bz, 0.42, 0.52, 0.06), M.woodDark);
    s.add(cyl(bx, by + 0.24, bz, 0.44, 0.05, 0.02), M.steel);
    s.add(cyl(bx, by - 0.24, bz, 0.44, 0.05, 0.02), M.steel);
    s.bound();
  }

  for (const [tx, tz] of [[-0.8, 2.1], [2.4, 1.4]] as Array<[number, number]>) {
    s.bound(tx, 0.55, tz, 1.8);
    s.add(cyl(tx, 0.42, tz, 0.22, 0.42, 0.03), M.woodDark);
    s.add(cyl(tx, 0.85, tz, 0.82, 0.07, 0.03), M.wood);
    s.add(cyl(tx, 1.02, tz, 0.07, 0.14, 0.02), M.ember);
    s.bound();
  }

  s.bound(3.8, 1.5, -3.5, 4.2);
  s.add(box(3.4, 2.05, -4.2, 2.6, 0.16, 1.25, 0.04), M.woodDark);
  s.add(box(1.1, 1.05, -3.2, 0.14, 1.05, 0.14, 0.02), M.woodDark);
  s.add(box(5.7, 1.05, -3.2, 0.14, 1.05, 0.14, 0.02), M.woodDark);
  s.add(box(2.7, 2.68, -3.05, 1.75, 0.08, 0.08, 0.02), M.wood);
  for (let i = 0; i < 5; i++) {
    s.add(box(4.8, 0.2 + i * 0.38, -1.2 - i * 0.48, 0.75, 0.18, 0.26, 0.02), M.wood);
  }
  s.bound();

  addChest(s, 5.4, 1.25, -Math.PI / 2, M.woodDark);

  const paint: Paint = (m, x, y, z, n) => {
    if (m === M.ember) return { c: C.ember, emissive: true };
    if (m === M.gold) return { c: scaleRgb(C.goldBright, 0.92 + 0.12 * vnoise3(x * 4, y * 4, z * 4)) };
    if (m === M.steel) return { c: C.steel };
    if (m === M.wood || m === M.woodDark) {
      const grain = 0.88 + 0.2 * vnoise3(x * 1.4, y * 4.5, z * 1.4);
      return { c: scaleRgb(m === M.wood ? C.wood : C.woodDark, grain) };
    }
    if (m === M.wall || m === M.stoneDark) {
      const brick = 0.86 + 0.2 * hash3(Math.floor(x * 1.5), Math.floor(y * 2.2), Math.floor(z * 1.5));
      return { c: scaleRgb(m === M.stoneDark ? C.stoneDeep : C.stoneDark, brick) };
    }
    if (n[1] > 0.55) {
      const plankX = Math.floor(x * 0.65);
      const plankZ = Math.floor(z * 1.9);
      const seam = z * 1.9 - plankZ < 0.06;
      const shade = (0.86 + 0.22 * hash3(plankX, plankZ, 3)) * (seam ? 0.65 : 1.0);
      if (Math.abs(x + 1.2) < 1.35 && z > -3.7 && z < -1.8) {
        const border = Math.abs(x + 1.2) > 1.12 || z < -3.5 || z > -2.0;
        return { c: border ? C.gold : C.crimson };
      }
      return { c: scaleRgb(C.wood, shade) };
    }
    return { c: C.stoneDeep };
  };

  return { shape: s, paint, free: [] as FreeSplat[], top: wallH + 0.5, bottom: -0.9 };
}

// ============================================================================
// 2. 星穹秘藏馆 (Starlight Archive)
// ============================================================================
function buildArchive(_rnd: Rng): ArenaScene {
  const halfW = 6.8;
  const halfD = 5.6;
  const wallH = 3.9;
  const s = shape();

  addCutawayShell(s, halfW, halfD, wallH, M.floor, M.wall, M.gold);

  const shelves: Array<[number, number, number]> = [
    [-3.6, -4.9, 0],
    [-0.9, -4.9, 0],
    [1.8, -4.9, 0],
    [-6.1, -2.2, Math.PI / 2],
    [-6.1, 0.8, Math.PI / 2],
  ];
  for (const [sx, sz, yaw] of shelves) {
    s.bound(sx, 1.5, sz, 2.2);
    s.add(yawed(sx, 1.45, sz, yaw, box(0, 0, 0, 1.15, 1.45, 0.42, 0.04)), M.woodDark);
    s.add(yawed(sx, 2.95, sz, yaw, box(0, 0, 0, 1.22, 0.1, 0.48, 0.03)), M.gold);
    s.bound();
  }

  s.bound(0, 1.4, -0.4, 3.0);
  s.add(cyl(0, 0.16, -0.4, 2.1, 0.16, 0.04), M.wall);
  s.add(cyl(0, 0.34, -0.4, 1.65, 0.14, 0.04), M.stoneDark);
  s.add(cyl(0, 0.85, -0.4, 0.34, 0.45, 0.03), M.gold);
  s.add(sphere(0, 1.85, -0.4, 0.42), M.astral);
  s.add(cyl(0, 1.85, -0.4, 0.92, 0.07, 0.02), M.gold);
  s.add(yawed(0, 1.85, -0.4, 0.7, box(0, 0, 0, 0.96, 0.07, 0.1, 0.02)), M.gold);
  s.add(yawed(0, 1.85, -0.4, -0.7, box(0, 0, 0, 0.08, 0.96, 0.1, 0.02)), M.gold);
  s.bound();

  for (const [dx, dz, yaw] of [[-3.5, 2.4, 0], [3.8, 1.8, -0.35]] as Array<[number, number, number]>) {
    s.bound(dx, 0.6, dz, 1.8);
    s.add(yawed(dx, 0.46, dz, yaw, box(0, 0, 0, 1.05, 0.46, 0.52, 0.04)), M.wood);
    s.add(yawed(dx, 1.04, dz, yaw, cyl(0.55, 0, -0.1, 0.07, 0.14, 0.02)), M.ember);
    s.bound();
  }

  s.bound(4.8, 0.6, -4.6, 2.0);
  s.add(box(4.8, 0.25, -4.6, 1.1, 0.25, 0.8, 0.04), M.wall);
  s.bound();
  addChest(s, 4.8, -4.5, 0, M.stoneDark);

  const paint: Paint = (m, x, y, z, n) => {
    if (m === M.astral) return { c: C.astral, emissive: true };
    if (m === M.ember) return { c: C.ember, emissive: true };
    if (m === M.gold) return { c: scaleRgb(C.goldBright, 0.9 + 0.15 * vnoise3(x * 3, y * 3, z * 3)) };
    if (m === M.wood || m === M.woodDark) {
      const shelvesBand = Math.sin(y * 10.5) > 0.25 ? 0.78 : 1.06;
      return { c: scaleRgb(m === M.wood ? C.wood : C.woodDark, shelvesBand) };
    }
    if (m === M.wall || m === M.stoneDark) {
      const brick = 0.88 + 0.16 * hash3(Math.floor(x * 1.4), Math.floor(y * 2.0), Math.floor(z * 1.4));
      return { c: scaleRgb(m === M.stoneDark ? C.stoneDeep : C.stoneDark, brick) };
    }
    if (n[1] > 0.55) {
      const onCross = Math.abs(x) < 1.15 || Math.abs(z + 0.4) < 1.15;
      if (onCross) {
        const edge = Math.abs(Math.abs(x) - 1.08) < 0.09 || Math.abs(Math.abs(z + 0.4) - 1.08) < 0.09;
        return { c: edge ? C.gold : C.stoneDeep };
      }
      const tile = (Math.floor(x * 0.9) + Math.floor(z * 0.9)) & 1 ? 0.92 : 1.05;
      return { c: scaleRgb(C.stoneDark, tile) };
    }
    return { c: C.stoneDeep };
  };

  return { shape: s, paint, free: [] as FreeSplat[], top: wallH + 0.5, bottom: -0.9 };
}

// ============================================================================
// 3. 王室军械秘库 (Royal Armory Vault)
// ============================================================================
function buildArmory(_rnd: Rng): ArenaScene {
  const halfW = 6.8;
  const halfD = 5.6;
  const wallH = 3.7;
  const s = shape();

  addCutawayShell(s, halfW, halfD, wallH, M.floor, M.wall, M.steel);

  s.bound(-5.7, 1.7, -1.6, 2.8);
  s.add(box(-5.8, 1.0, -1.6, 0.95, 1.0, 1.3, 0.06), M.wall);
  s.sub(box(-5.25, 0.58, -1.6, 0.55, 0.55, 0.72, 0.04), M.stoneDark);
  s.add(box(-6.0, 2.55, -1.6, 0.65, 1.2, 0.85, 0.05), M.wall);
  s.add(sphere(-5.45, 0.34, -1.6, 0.4), M.ember);
  s.bound();

  s.bound(-1.8, 0.55, -0.8, 1.5);
  s.add(box(-1.8, 0.25, -0.8, 0.55, 0.25, 0.4, 0.04), M.woodDark);
  s.add(box(-1.8, 0.68, -0.8, 0.72, 0.22, 0.34, 0.04), M.steel);
  s.bound();

  s.bound(-2.2, 1.2, -4.6, 2.2);
  s.add(box(-2.2, 0.48, -4.1, 1.05, 0.48, 0.52, 0.04), M.wood);
  s.add(box(-2.2, 1.95, -5.25, 1.0, 0.65, 0.08, 0.03), M.astral);
  s.bound();

  for (const ax of [0.2, 1.8]) {
    s.bound(ax, 1.1, -4.6, 1.8);
    s.add(box(ax, 0.16, -4.6, 0.48, 0.16, 0.48, 0.03), M.stoneDark);
    s.add(cyl(ax, 1.05, -4.6, 0.28, 0.72, 0.06), M.steel);
    s.add(sphere(ax, 1.92, -4.6, 0.24), M.steel);
    s.add(box(ax, 1.32, -4.6, 0.46, 0.16, 0.26, 0.04), M.gold);
    s.bound();
  }

  s.bound(4.2, 1.1, -4.7, 2.4);
  s.add(box(4.2, 1.05, -4.85, 1.65, 1.05, 0.22, 0.04), M.woodDark);
  for (let wx = 3.0; wx <= 5.4; wx += 0.6) {
    s.add(box(wx, 1.15, -4.62, 0.06, 0.85, 0.06, 0.01), M.steel);
  }
  s.bound();

  s.bound(0.4, 0.5, 2.6, 1.8);
  s.add(box(0.4, 0.46, 2.6, 1.15, 0.46, 0.52, 0.04), M.wood);
  s.add(box(0.4, 0.96, 2.6, 0.52, 0.05, 0.12, 0.02), M.steel);
  s.bound();

  addChest(s, 5.2, 1.1, -Math.PI / 2, M.steel);

  const paint: Paint = (m, x, y, z, n) => {
    if (m === M.ember) return { c: C.emberHot, emissive: true };
    if (m === M.astral) return { c: C.astral, emissive: true };
    if (m === M.gold) return { c: C.goldBright };
    if (m === M.steel) return { c: scaleRgb(C.steelLight, 0.88 + 0.18 * vnoise3(x * 3, y * 3, z * 3)) };
    if (m === M.wood || m === M.woodDark) {
      return { c: scaleRgb(m === M.wood ? C.wood : C.woodDark, 0.9 + 0.16 * vnoise3(x * 2, y * 3, z * 2)) };
    }
    if (m === M.wall || m === M.stoneDark) {
      const brick = 0.86 + 0.2 * hash3(Math.floor(x * 1.4), Math.floor(y * 2.1), Math.floor(z * 1.4));
      return { c: scaleRgb(m === M.stoneDark ? C.stoneDeep : C.stoneDark, brick) };
    }
    if (n[1] > 0.55) {
      const gx = Math.floor(x * 0.95);
      const gz = Math.floor(z * 0.95);
      const joint = x * 0.95 - gx < 0.06 || z * 0.95 - gz < 0.06;
      const shade = (0.88 + 0.18 * hash3(gx, gz, 13)) * (joint ? 0.68 : 1.0);
      return { c: scaleRgb(C.stone, shade) };
    }
    return { c: C.stoneDeep };
  };

  return { shape: s, paint, free: [] as FreeSplat[], top: wallH + 0.5, bottom: -0.9 };
}

// ============================================================================
// 4. 骑士团营房 (Knights' Barracks)
// ============================================================================
function buildBarracks(_rnd: Rng): ArenaScene {
  const halfW = 6.8;
  const halfD = 5.6;
  const wallH = 3.6;
  const s = shape();

  addCutawayShell(s, halfW, halfD, wallH, M.floor, M.wall, M.steel);

  // Three garrison cots along West wall
  addBed(s, -5.1, -3.5, Math.PI / 2, M.crimson);
  addBed(s, -5.1, -1.0, Math.PI / 2, M.steel);
  addBed(s, -5.1, 1.5, Math.PI / 2, M.crimson);

  // Central tactical war-map sand table (0.4, -0.6)
  s.bound(0.4, 0.7, -0.6, 2.4);
  s.add(box(0.4, 0.45, -0.6, 1.55, 0.45, 1.05, 0.04), M.woodDark);
  s.add(box(0.4, 0.94, -0.6, 1.38, 0.06, 0.88, 0.02), M.stoneDark);
  // Glowing tactical route pins on sand table
  s.add(sphere(-0.2, 1.08, -0.7, 0.12), M.ember);
  s.add(sphere(0.65, 1.08, -0.45, 0.12), M.astral);
  s.add(cyl(1.1, 1.05, -0.8, 0.08, 0.16, 0.02), M.gold);
  s.bound();

  // North wall crimson royal banners & spear rack
  s.bound(-0.5, 1.9, -5.1, 3.0);
  s.add(box(-1.6, 2.1, -5.22, 0.55, 1.1, 0.06, 0.02), M.crimson);
  s.add(box(1.6, 2.1, -5.22, 0.55, 1.1, 0.06, 0.02), M.crimson);
  s.bound();

  s.bound(4.2, 1.1, -4.6, 2.2);
  s.add(box(4.2, 1.0, -4.85, 1.4, 1.0, 0.22, 0.04), M.woodDark);
  for (let wx = 3.2; wx <= 5.2; wx += 0.5) {
    s.add(box(wx, 1.25, -4.6, 0.05, 0.95, 0.05, 0.01), M.steel);
  }
  s.bound();

  // Quartermaster iron supply chest in East corner
  addChest(s, 5.2, 1.6, -Math.PI / 2, M.steel);

  const paint: Paint = (m, x, y, z, n) => {
    if (m === M.ember) return { c: C.emberHot, emissive: true };
    if (m === M.astral) return { c: C.astral, emissive: true };
    if (m === M.gold) return { c: C.goldBright };
    if (m === M.crimson) return { c: C.crimson };
    if (m === M.steel) return { c: C.steelLight };
    if (m === M.wood || m === M.woodDark) {
      return { c: scaleRgb(m === M.wood ? C.wood : C.woodDark, 0.9 + 0.15 * vnoise3(x * 2, y * 3, z * 2)) };
    }
    if (m === M.wall || m === M.stoneDark) {
      const brick = 0.86 + 0.18 * hash3(Math.floor(x * 1.4), Math.floor(y * 2.0), Math.floor(z * 1.4));
      return { c: scaleRgb(m === M.stoneDark ? C.stoneDeep : C.stoneDark, brick) };
    }
    if (n[1] > 0.55) {
      const gx = Math.floor(x * 0.9);
      const gz = Math.floor(z * 0.9);
      const joint = x * 0.9 - gx < 0.05 || z * 0.9 - gz < 0.05;
      return { c: scaleRgb(C.stoneDark, (0.9 + 0.16 * hash3(gx, gz, 21)) * (joint ? 0.7 : 1.0)) };
    }
    return { c: C.stoneDeep };
  };

  return { shape: s, paint, free: [] as FreeSplat[], top: wallH + 0.5, bottom: -0.9 };
}

// ============================================================================
// 5. 星纹贵族宅邸 (Noble Manor)
// ============================================================================
function buildManor(_rnd: Rng): ArenaScene {
  const halfW = 6.8;
  const halfD = 5.6;
  const wallH = 3.9;
  const s = shape();

  addCutawayShell(s, halfW, halfD, wallH, M.floor, M.wall, M.gold);

  // Grand hearth fireplace on West wall (-5.8, -0.5)
  s.bound(-5.7, 1.8, -0.5, 2.6);
  s.add(box(-5.8, 1.05, -0.5, 0.85, 1.05, 1.35, 0.05), M.wall);
  s.sub(box(-5.3, 0.6, -0.5, 0.45, 0.55, 0.72, 0.04), M.stoneDark);
  s.add(box(-5.8, 2.05, -0.5, 0.95, 0.12, 1.45, 0.03), M.gold);
  s.add(sphere(-5.48, 0.32, -0.5, 0.34), M.ember);
  s.bound();

  // Ornate tilted portrait painting on North wall hiding a secret compartment (-1.8, -5.2)
  s.bound(-1.8, 2.0, -5.1, 1.8);
  s.add(yawed(-1.8, 2.0, -5.22, 0, box(0, 0, 0, 1.05, 0.78, 0.08, 0.03)), M.gold);
  s.add(box(-1.8, 2.0, -5.17, 0.86, 0.6, 0.06, 0.02), M.crimsonDark);
  s.bound();

  // Noble bookshelves along North-East wall
  s.bound(2.2, 1.5, -4.9, 2.6);
  s.add(box(2.2, 1.45, -4.9, 1.85, 1.45, 0.42, 0.04), M.woodDark);
  s.add(box(2.2, 2.95, -4.9, 1.92, 0.1, 0.48, 0.03), M.gold);
  s.bound();

  // Long banquet dining table with golden candelabra
  s.bound(0.4, 0.6, 0.4, 3.0);
  s.add(box(0.4, 0.46, 0.4, 2.1, 0.46, 0.85, 0.04), M.woodDark);
  s.add(box(0.4, 0.94, 0.4, 2.2, 0.06, 0.92, 0.03), M.crimson);
  for (const cx of [-0.8, 0.4, 1.6]) {
    s.add(cyl(cx, 1.15, 0.4, 0.08, 0.2, 0.02), M.ember);
  }
  s.bound();

  // Secret heirloom chest tucked behind East bookshelf alcove
  addChest(s, 5.2, -3.9, 0, M.crimsonDark);

  const paint: Paint = (m, x, y, z, n) => {
    if (m === M.ember) return { c: C.ember, emissive: true };
    if (m === M.gold) return { c: C.goldBright };
    if (m === M.crimson) return { c: C.crimson };
    if (m === M.crimsonDark) return { c: C.crimsonDark };
    if (m === M.wood || m === M.woodDark) {
      return { c: scaleRgb(m === M.wood ? C.wood : C.woodDark, 0.9 + 0.15 * vnoise3(x * 2, y * 4, z * 2)) };
    }
    if (m === M.wall || m === M.stoneDark) {
      const panel = 0.9 + 0.12 * Math.sin(x * 2.5);
      return { c: scaleRgb(m === M.stoneDark ? C.stoneDeep : C.stone, panel) };
    }
    if (n[1] > 0.55) {
      // Grand crimson-and-gold manor carpet down center
      if (Math.abs(x - 0.4) < 2.8 && Math.abs(z - 0.4) < 2.2) {
        const border = Math.abs(x - 0.4) > 2.55 || Math.abs(z - 0.4) > 1.98;
        return { c: border ? C.gold : C.crimsonDark };
      }
      const tile = (Math.floor(x * 1.1) + Math.floor(z * 1.1)) & 1 ? 0.92 : 1.06;
      return { c: scaleRgb(C.stoneLight, tile) };
    }
    return { c: C.stoneDeep };
  };

  return { shape: s, paint, free: [] as FreeSplat[], top: wallH + 0.5, bottom: -0.9 };
}

// ============================================================================
// 6. 炼金与草药铺 (Apothecary & Curio Shop)
// ============================================================================
function buildMarket(_rnd: Rng): ArenaScene {
  const halfW = 6.2;
  const halfD = 5.2;
  const wallH = 3.5;
  const s = shape();

  addCutawayShell(s, halfW, halfD, wallH, M.floor, M.wall, M.woodDark);

  // Herb & potion shelves lining North and West walls
  const racks: Array<[number, number, number]> = [
    [-2.8, -4.5, 0],
    [0.2, -4.5, 0],
    [3.0, -4.5, 0],
    [-5.5, -1.6, Math.PI / 2],
    [-5.5, 1.4, Math.PI / 2],
  ];
  for (const [rx, rz, yaw] of racks) {
    s.bound(rx, 1.3, rz, 2.0);
    s.add(yawed(rx, 1.25, rz, yaw, box(0, 0, 0, 1.1, 1.25, 0.38, 0.04)), M.wood);
    // Glowing potion bottles on shelves
    s.add(yawed(rx, 1.45, rz, yaw, sphere(-0.4, 0, 0.25, 0.14)), M.astral);
    s.add(yawed(rx, 1.45, rz, yaw, sphere(0.35, 0, 0.25, 0.14)), M.moss);
    s.bound();
  }

  // Shop counter + glowing alchemy alembic distillation stand (-0.4, -1.2)
  s.bound(-0.4, 0.8, -1.2, 2.8);
  s.add(box(-0.4, 0.5, -1.2, 2.0, 0.5, 0.48, 0.04), M.woodDark);
  s.add(cyl(-1.4, 1.28, -1.2, 0.24, 0.26, 0.06), M.astral);
  s.add(cyl(0.6, 1.15, -1.2, 0.16, 0.16, 0.04), M.ember);
  s.bound();

  // Herb drying planter crate & mystery sample table (+2.8, 1.6)
  s.bound(2.8, 0.6, 1.6, 1.8);
  s.add(box(2.8, 0.42, 1.6, 0.95, 0.42, 0.62, 0.04), M.wood);
  s.add(sphere(2.5, 0.98, 1.6, 0.16), M.moss);
  s.add(sphere(3.1, 0.98, 1.6, 0.16), M.astral);
  s.bound();

  // Apothecary secret coffer tucked behind East counter
  addChest(s, 4.6, -2.6, 0, M.woodDark);

  const paint: Paint = (m, x, y, z, n) => {
    if (m === M.astral) return { c: C.astral, emissive: true };
    if (m === M.ember) return { c: C.ember, emissive: true };
    if (m === M.moss) return { c: C.mossLight };
    if (m === M.gold) return { c: C.goldBright };
    if (m === M.wood || m === M.woodDark) {
      return { c: scaleRgb(m === M.wood ? C.wood : C.woodDark, 0.9 + 0.16 * vnoise3(x * 2, y * 4, z * 2)) };
    }
    if (m === M.wall) {
      const brick = 0.88 + 0.16 * hash3(Math.floor(x * 1.5), Math.floor(y * 2.2), Math.floor(z * 1.5));
      return { c: scaleRgb(C.stone, brick) };
    }
    if (n[1] > 0.55) {
      const plankZ = Math.floor(z * 2.0);
      const seam = z * 2.0 - plankZ < 0.06;
      return { c: scaleRgb(blendRgb(C.wood, C.stoneDark, 0.3), seam ? 0.68 : 1.0) };
    }
    return { c: C.stoneDeep };
  };

  return { shape: s, paint, free: [] as FreeSplat[], top: wallH + 0.5, bottom: -0.9 };
}

// ============================================================================
// 7. 祈星民居小屋 (Citizens' Cottage)
// ============================================================================
function buildCottage(_rnd: Rng): ArenaScene {
  const halfW = 5.6;
  const halfD = 4.8;
  const wallH = 3.3;
  const s = shape();

  addCutawayShell(s, halfW, halfD, wallH, M.floor, M.wall, M.woodDark);

  // Cozy home hearth on North wall (-2.2, -4.1)
  s.bound(-2.2, 1.5, -4.1, 2.2);
  s.add(box(-2.2, 0.9, -4.2, 0.95, 0.9, 0.6, 0.05), M.wall);
  s.sub(box(-2.2, 0.52, -3.82, 0.52, 0.48, 0.42, 0.04), M.stoneDark);
  s.add(sphere(-2.2, 0.28, -3.96, 0.28), M.ember);
  s.bound();

  // Family bed along West wall
  addBed(s, -4.1, 1.2, Math.PI / 2, M.crimson);

  // Loom / sewing workbench along North-East wall
  s.bound(2.2, 1.0, -3.9, 2.0);
  s.add(box(2.2, 0.85, -3.9, 1.05, 0.85, 0.35, 0.04), M.wood);
  s.add(box(2.2, 0.92, -3.85, 0.72, 0.45, 0.08, 0.02), M.crimson);
  s.bound();

  // Warm family dining table in center-right
  s.bound(1.2, 0.55, 0.6, 1.8);
  s.add(box(1.2, 0.44, 0.6, 0.95, 0.44, 0.68, 0.04), M.wood);
  s.add(cyl(1.2, 1.02, 0.6, 0.07, 0.14, 0.02), M.ember);
  s.bound();

  // Potted herb plant & child's wooden toy sword leaning by West wall (-4.4, -1.8)
  s.bound(-4.4, 0.6, -1.8, 1.2);
  s.add(cyl(-4.4, 0.28, -1.8, 0.32, 0.28, 0.04), M.woodDark);
  s.add(sphere(-4.4, 0.72, -1.8, 0.38), M.moss);
  s.bound();

  // Small keepsake box tucked beside the loom
  addChest(s, 4.1, -3.5, 0, M.wood);

  const paint: Paint = (m, x, y, z, n) => {
    if (m === M.ember) return { c: C.ember, emissive: true };
    if (m === M.gold) return { c: C.goldBright };
    if (m === M.crimson) return { c: C.crimson };
    if (m === M.moss) return { c: C.mossLight };
    if (m === M.wood || m === M.woodDark) {
      return { c: scaleRgb(m === M.wood ? C.wood : C.woodDark, 0.9 + 0.16 * vnoise3(x * 2, y * 4, z * 2)) };
    }
    if (m === M.wall || m === M.stoneDark) {
      const plaster = 0.9 + 0.12 * vnoise3(x * 1.8, y * 1.8, z * 1.8);
      return { c: scaleRgb(m === M.stoneDark ? C.stoneDeep : C.stoneLight, plaster) };
    }
    if (n[1] > 0.55) {
      if (Math.hypot(x - 1.2, z - 0.6) < 1.65) {
        return { c: Math.hypot(x - 1.2, z - 0.6) > 1.45 ? C.gold : C.crimsonDark };
      }
      const plankZ = Math.floor(z * 2.1);
      const seam = z * 2.1 - plankZ < 0.06;
      return { c: scaleRgb(C.wood, seam ? 0.68 : 0.96) };
    }
    return { c: C.stoneDeep };
  };

  return { shape: s, paint, free: [] as FreeSplat[], top: wallH + 0.5, bottom: -0.9 };
}

// ============================================================================
// Master Interior Registry (7 Rooms: Doors, NPCs, Daily Chatter, Chests, Eggs)
// ============================================================================
export const INTERIOR_SPECS: Record<InteriorId, InteriorSpec> = {
  tavern: {
    id: 'tavern',
    name: '碎星酒馆',
    subtitle: '晨星王都 · 西南街区',
    exteriorBuildingId: 'west_tavern',
    exteriorDoorPos: { x: -12.6, z: 9.8 },
    spawnPos: { x: 0, z: 4.1 },
    exitDoorPos: { x: 0, z: 5.2 },
    halfW: 6.8,
    halfD: 5.6,
    obstacles: [
      { x: -1.2, z: -4.9, r: 1.35 },
      { x: -3.8, z: -1.8, r: 1.45 },
      { x: -5.0, z: -3.6, r: 1.2 },
      { x: -0.8, z: 2.1, r: 0.95 },
      { x: 2.4, z: 1.4, r: 0.95 },
      { x: 4.8, z: -2.6, r: 1.4 },
      { x: 5.4, z: 1.25, r: 0.8 },
    ],
    lamps: [
      { pos: [-1.2, 0.95, -4.1], color: [1.0, 0.62, 0.24], power: 2.8 },
      { pos: [-0.8, 1.35, 2.1], color: [1.0, 0.78, 0.42], power: 1.4 },
      { pos: [2.4, 1.35, 1.4], color: [1.0, 0.78, 0.42], power: 1.4 },
      { pos: [5.2, 1.15, 1.2], color: [1.0, 0.85, 0.45], power: 1.1 },
    ],
    npcs: [
      {
        id: 'vivian',
        name: '薇薇安',
        role: '碎星酒馆老板娘',
        x: -2.4,
        z: -1.8,
        facingYaw: Math.PI / 2,
        schedule: 'always',
        modal: 'tavern_card',
        greeting: '来一局星辰牌，还是想听听西边赤炉山脉的新消息？',
        chatter: ['今晚的星麦酒刚开桶！', '听说银发骑士在边境石桥大显身手了。'],
      },
      {
        id: 'melle',
        name: '梅尔',
        role: '远征营地厨娘',
        x: 0.9,
        z: -3.2,
        facingYaw: 0.2,
        schedule: 'always',
        modal: 'camp_cooking',
        greeting: '炖锅刚好冒热气！出征前吃一碗星叶炖肉，全队都能多撑一回合。',
        chatter: ['火候刚好，再撒一点星叶草…', '空着肚子可扛不住锻造之王的重锤！'],
      },
      {
        id: 'lucian',
        name: '卢西恩',
        role: '王都吟游诗人',
        x: 3.1,
        z: -1.3,
        facingYaw: -0.6,
        schedule: 'night',
        greeting: '朋友，给我讲讲你在石桥上撞碎遗迹守卫的细节吧，我正缺一段副歌！',
        chatter: ['♪ 碎星落于王冠之巅… ♪', '这把鲁特琴陪我走过半个艾瑟兰大陆。'],
      },
    ],
    chests: [
      {
        id: 'chest_tavern_lucky_dice',
        name: '陈年星酿宝箱',
        x: 5.4,
        z: 1.25,
        reward: {
          type: 'relic',
          itemId: 'relic_tipsy_dice',
          itemName: '微醺幸运骰',
          desc: '全队暴击率 +8%，在酒馆木桶后藏了十年的老千遗物。',
        },
      },
    ],
    easterEggs: [
      {
        id: 'egg_tavern_hearth_brick',
        name: '壁炉旁的松动砖块',
        x: -1.2,
        z: -3.9,
        hint: '壁炉石缝里似乎卡着一枚微弱发亮的旧徽章…',
        storyLines: [
          '你撬开温热的炉砖，摸出一枚边缘焦黑的「碎星骑士团」银质徽章。',
          '徽章背面刻着一行极细的小字：“若艾什忘了归路，请在晨星酒馆的炉火前等他。”',
        ],
        achievementId: 'egg_forgotten_crest',
      },
    ],
    build: buildTavern,
  },

  archive: {
    id: 'archive',
    name: '星穹秘藏馆',
    subtitle: '晨星王都 · 东北塔楼',
    exteriorBuildingId: 'ne_archive',
    exteriorDoorPos: { x: 11.4, z: -15.2 },
    spawnPos: { x: 0, z: 4.1 },
    exitDoorPos: { x: 0, z: 5.2 },
    halfW: 6.8,
    halfD: 5.6,
    obstacles: [
      { x: 0, z: -0.4, r: 2.15 },
      { x: -3.5, z: 2.4, r: 1.15 },
      { x: 3.8, z: 1.8, r: 1.15 },
      { x: 4.8, z: -4.5, r: 0.95 },
    ],
    lamps: [
      { pos: [0, 2.25, -0.4], color: [0.58, 0.86, 1.0], power: 2.9 },
      { pos: [-3.5, 1.35, 2.4], color: [1.0, 0.8, 0.42], power: 1.35 },
      { pos: [3.8, 1.35, 1.8], color: [1.0, 0.8, 0.42], power: 1.35 },
      { pos: [4.8, 1.25, -4.3], color: [1.0, 0.86, 0.48], power: 1.3 },
    ],
    npcs: [
      {
        id: 'orin',
        name: '奥瑞安',
        role: '星门守望者',
        x: -2.2,
        z: -0.6,
        facingYaw: Math.PI / 3,
        schedule: 'always',
        modal: 'chapter_map',
        greeting: '星环的偏移越来越快了……你需要我为你展开艾瑟兰与域外星隙的星图吗？',
        chatter: ['第三星环昨晚偏移了三度…', '裂隙彼端的脉动越来越清晰了。'],
      },
      {
        id: 'baldo',
        name: '巴尔多',
        role: '星陨遗物行商',
        x: 2.9,
        z: 1.2,
        facingYaw: -Math.PI / 3,
        schedule: 'day',
        modal: 'equipment',
        greeting: '嘘！刚从极北镜湖收来几件发蓝光的星陨古物，要不要顺手挑一件？',
        chatter: ['这颗星碎绝对是三百年前的真品！', '别告诉城门税官我带了这么多遗物。'],
      },
    ],
    chests: [
      {
        id: 'chest_archive_star_ring',
        name: '星象秘匣',
        x: 4.8,
        z: -4.5,
        reward: {
          type: 'spell',
          itemId: 'spell_stargazer_ring',
          itemName: '观星者星环',
          desc: '战棋连携奥义充能速度 +25%，并赋予开局 1 点额外全队 SP。',
        },
      },
    ],
    easterEggs: [
      {
        id: 'egg_archive_astrolabe',
        name: '中央悬浮星盘',
        x: 0,
        z: 1.8,
        hint: '旋转的黄铜星环正将一束光投向大陆天穹之外的裂隙…',
        storyLines: [
          '当你将手靠近星盘，青金色光纹突然在半空展开——天穹之外漂浮着破碎的古神殿群岛。',
          '星图最深处标着一个被划去的名字：「碎星执政官」。莱拉低声道：“原来裂隙背后，真的有人在注视王都。”',
        ],
        achievementId: 'egg_astral_truth',
      },
    ],
    build: buildArchive,
  },

  armory: {
    id: 'armory',
    name: '王室军械秘库',
    subtitle: '晨星王都 · 西北铁匠街',
    exteriorBuildingId: 'west_armory_shop',
    exteriorDoorPos: { x: -13.0, z: -10.6 },
    spawnPos: { x: 0, z: 4.1 },
    exitDoorPos: { x: 0, z: 5.2 },
    halfW: 6.8,
    halfD: 5.6,
    obstacles: [
      { x: -5.6, z: -1.6, r: 1.35 },
      { x: -1.8, z: -0.8, r: 0.9 },
      { x: -2.2, z: -4.1, r: 1.1 },
      { x: 0.4, z: 2.6, r: 1.15 },
      { x: 5.2, z: 1.1, r: 0.85 },
    ],
    lamps: [
      { pos: [-4.9, 0.95, -1.6], color: [1.0, 0.54, 0.2], power: 2.9 },
      { pos: [-2.2, 2.0, -4.6], color: [0.55, 0.84, 1.0], power: 1.45 },
      { pos: [4.2, 2.1, -4.1], color: [0.55, 0.84, 1.0], power: 1.45 },
      { pos: [5.0, 1.15, 1.1], color: [1.0, 0.84, 0.44], power: 1.2 },
    ],
    npcs: [
      {
        id: 'torin',
        name: '托林',
        role: '星火锻造大师',
        x: -3.2,
        z: -0.7,
        facingYaw: Math.PI / 2,
        schedule: 'always',
        modal: 'forge_qte',
        greeting: '铁砧还烫着呢！把你的「边境残刃」拿来，趁火星没灭再淬一遍星铁。',
        chatter: ['好钢得听敲下去的回响！', '布拉姆那把老战斧又崩了个口子…'],
      },
      {
        id: 'renn',
        name: '雷恩',
        role: '王都近卫队长',
        x: 2.6,
        z: -2.6,
        facingYaw: -0.35,
        schedule: 'always',
        modal: 'training_trial',
        greeting: '想把撞柱击退练成肌肉记忆？随时可以跟我回演武场开一局试炼。',
        chatter: ['别只顾着硬砍，学会利用地形撞柱！', '长戟的配重还差半分。'],
      },
    ],
    chests: [
      {
        id: 'chest_armory_prototype_blade',
        name: '晨星试作武器箱',
        x: 5.2,
        z: 1.1,
        unlockCondition: 'hub_training_trial',
        reward: {
          type: 'weapon',
          itemId: 'weapon_starbreaker_proto',
          itemName: '断星试作重剑',
          desc: '攻击 +14、击退撞柱额外造成 20% 破防伤害，附带专属紫金剑气配色。',
        },
      },
    ],
    easterEggs: [
      {
        id: 'egg_armory_blueprint',
        name: '发光断剑图纸',
        x: -2.2,
        z: -3.1,
        hint: '石墙上钉着一张泛着青光的古剑锻造图，落款竟然有两个名字…',
        storyLines: [
          '图纸画的是一把带有星形护手的巨剑——正是「晨星断罪大剑」的初代原型。',
          '托林哼了一声：“当年我和布拉姆喝醉了打赌，说谁能一斧把陨铁劈成两半，这把剑就归谁。”',
        ],
        achievementId: 'egg_old_wager',
      },
    ],
    build: buildArmory,
  },

  barracks: {
    id: 'barracks',
    name: '骑士团营房',
    subtitle: '晨星王都 · 东北军营',
    exteriorBuildingId: 'east_barracks',
    exteriorDoorPos: { x: 12.8, z: -10.8 },
    spawnPos: { x: 0, z: 4.1 },
    exitDoorPos: { x: 0, z: 5.2 },
    halfW: 6.8,
    halfD: 5.6,
    obstacles: [
      { x: -5.1, z: -3.5, r: 1.2 },
      { x: -5.1, z: -1.0, r: 1.2 },
      { x: -5.1, z: 1.5, r: 1.2 },
      { x: 0.4, z: -0.6, r: 1.55 },
      { x: 5.2, z: 1.6, r: 0.85 },
    ],
    lamps: [
      { pos: [0.4, 1.65, -0.6], color: [0.62, 0.86, 1.0], power: 2.2 },
      { pos: [-3.5, 1.8, -3.5], color: [1.0, 0.72, 0.36], power: 1.5 },
      { pos: [4.2, 1.8, -3.8], color: [1.0, 0.72, 0.36], power: 1.4 },
    ],
    npcs: [
      {
        id: 'corvin',
        name: '凯文',
        role: '负伤边境斥候',
        x: -2.8,
        z: -0.8,
        facingYaw: Math.PI / 2,
        schedule: 'always',
        greeting: '左臂只是被熔核先锋擦伤了……沙盘上标了他们夜晚换防的缺口，你一定要看一眼。',
        chatter: ['伤一好我就回边境去！', '赤炉山脉的熔岩桶，踢一脚就会炸。'],
      },
    ],
    chests: [
      {
        id: 'chest_barracks_chainmail',
        name: '骑士团军需铁箱',
        x: 5.2,
        z: 1.6,
        reward: {
          type: 'armor',
          itemId: 'armor_citadel_chainmail',
          itemName: '近卫精钢链甲',
          desc: '最大生命 +45、受击减伤 +10%，王都近卫骑士团标准制式护甲。',
        },
      },
    ],
    easterEggs: [
      {
        id: 'egg_barracks_sandtable',
        name: '战术沙盘上的赤红标记',
        x: 0.4,
        z: 1.1,
        hint: '沙盘西侧插着三枚发红光的棋子，连成了一条绕过熔岩河的隐秘路径…',
        storyLines: [
          '你俯身细看沙盘：赤炉山脉主炉外围有两处易爆的熔岩储罐，恰好紧邻敌人弓手高台。',
          '凯文补充道：“只要把重装兵撞进储罐，整排防线就会自己塌掉。”',
        ],
        achievementId: 'egg_tactical_intel',
      },
    ],
    build: buildBarracks,
  },

  manor: {
    id: 'manor',
    name: '星纹贵族宅邸',
    subtitle: '晨星王都 · 西北高地',
    exteriorBuildingId: 'nw_manor',
    exteriorDoorPos: { x: -11.4, z: -15.2 },
    spawnPos: { x: 0, z: 4.1 },
    exitDoorPos: { x: 0, z: 5.2 },
    halfW: 6.8,
    halfD: 5.6,
    obstacles: [
      { x: -5.6, z: -0.5, r: 1.35 },
      { x: 0.4, z: 0.4, r: 2.0 },
      { x: 5.2, z: -3.9, r: 0.85 },
    ],
    lamps: [
      { pos: [-4.9, 1.0, -0.5], color: [1.0, 0.64, 0.28], power: 2.6 },
      { pos: [0.4, 1.65, 0.4], color: [1.0, 0.84, 0.46], power: 2.0 },
      { pos: [5.0, 1.3, -3.7], color: [1.0, 0.86, 0.5], power: 1.15 },
    ],
    npcs: [
      {
        id: 'lucian',
        name: '卢西恩',
        role: '受邀演出的吟游诗人',
        x: -2.8,
        z: 1.5,
        facingYaw: 0.4,
        schedule: 'day',
        greeting: '白天在这里给老贵族唱几首古王都谣曲赚点旅费，晚上我就回碎星酒馆！',
        chatter: ['听说这栋宅子的旧画后面藏着秘密…', '贵族老爷最近整夜睡不着觉。'],
      },
    ],
    chests: [
      {
        id: 'chest_manor_royal_seal',
        name: '星纹秘藏礼匣',
        x: 5.2,
        z: -3.9,
        reward: {
          type: 'relic',
          itemId: 'relic_morningstar_seal',
          itemName: '旧王室星纹徽印',
          desc: '全队开局获得 35 点护盾，见证晨星王都昔日荣光的家族信物。',
        },
      },
    ],
    easterEggs: [
      {
        id: 'egg_manor_portrait',
        name: '斜挂的旧王室油画',
        x: -1.8,
        z: -4.2,
        hint: '画框边缘有经常被扶正又滑落的磨损痕迹…',
        storyLines: [
          '你轻轻拨开画框，背后夹着一页泛黄的议会密录：十年前，第一道星隙正是在王都正上方裂开的。',
          '“为了封住裂隙，三位初代碎星骑士走入了星门，只有一把断剑跌落回边境。”',
        ],
        achievementId: 'egg_royal_secret',
      },
    ],
    build: buildManor,
  },

  market: {
    id: 'market',
    name: '炼金与草药铺',
    subtitle: '晨星王都 · 东南集市',
    exteriorBuildingId: 'se_market_shop',
    exteriorDoorPos: { x: 10.8, z: 13.8 },
    spawnPos: { x: 0, z: 3.8 },
    exitDoorPos: { x: 0, z: 4.8 },
    halfW: 6.2,
    halfD: 5.2,
    obstacles: [
      { x: -0.4, z: -1.2, r: 1.8 },
      { x: 2.8, z: 1.6, r: 1.05 },
      { x: 4.6, z: -2.6, r: 0.85 },
    ],
    lamps: [
      { pos: [-1.4, 1.55, -1.2], color: [0.55, 0.92, 0.88], power: 2.3 },
      { pos: [0.6, 1.5, -1.2], color: [1.0, 0.78, 0.4], power: 1.6 },
      { pos: [2.8, 1.35, 1.6], color: [0.65, 0.95, 0.72], power: 1.4 },
    ],
    npcs: [
      {
        id: 'martha',
        name: '玛莎婆婆',
        role: '王都草药与炼金师',
        x: -0.4,
        z: -2.6,
        facingYaw: 0,
        schedule: 'always',
        greeting: '孩子，别老硬扛 Boss 的重击呀。拿点熏衣星草回去，敷在淤青上管用得很。',
        chatter: ['紫瓶子提神，绿瓶子止血，千万别喝反咯！', '小露娜刚才又跑来帮我晒草药了。'],
      },
    ],
    chests: [
      {
        id: 'chest_market_elixir_box',
        name: '草药秘藏木匣',
        x: 4.6,
        z: -2.6,
        reward: {
          type: 'relic',
          itemId: 'relic_stardew_vial',
          itemName: '星露永续药瓶',
          desc: '每场战棋首回合自动恢复全队 15% 生命并清除易伤状态。',
        },
      },
    ],
    easterEggs: [
      {
        id: 'egg_market_mystery_potion',
        name: '无标签的冒泡试喝瓶',
        x: 2.8,
        z: 2.7,
        hint: '桌上放着一瓶散发薄荷与星尘气息的蓝绿试剂，要不要尝一口？',
        storyLines: [
          '你仰头喝了一小口——舌尖瞬间像含了一把跳跳糖，视野里的星光都明亮了一倍！',
          '玛莎婆婆在柜台后笑得直拍桌：“哎呀，那是给巡逻马喝的提神星露，不过对你好像也挺管用！”',
        ],
        achievementId: 'egg_curious_taster',
      },
    ],
    build: buildMarket,
  },

  cottage: {
    id: 'cottage',
    name: '祈星民居小屋',
    subtitle: '晨星王都 · 西南居民区',
    exteriorBuildingId: 'sw_cottage',
    exteriorDoorPos: { x: -10.8, z: 13.8 },
    spawnPos: { x: 0, z: 3.4 },
    exitDoorPos: { x: 0, z: 4.4 },
    halfW: 5.6,
    halfD: 4.8,
    obstacles: [
      { x: -2.2, z: -4.1, r: 1.1 },
      { x: -4.1, z: 1.2, r: 1.25 },
      { x: 1.2, z: 0.6, r: 1.05 },
      { x: 2.2, z: -3.9, r: 1.1 },
      { x: 4.1, z: -3.5, r: 0.8 },
    ],
    lamps: [
      { pos: [-2.2, 0.9, -3.4], color: [1.0, 0.66, 0.28], power: 2.4 },
      { pos: [1.2, 1.35, 0.6], color: [1.0, 0.82, 0.44], power: 1.7 },
    ],
    npcs: [
      {
        id: 'luna',
        name: '露娜',
        role: '抱着星灯的小女孩',
        x: -0.6,
        z: 0.8,
        facingYaw: 0.5,
        schedule: 'night',
        greeting: '大哥哥！你看我折的木剑——妈妈说只要每晚点亮星灯，在边境守桥的爸爸就能找到回家的路！',
        chatter: ['嘿哈！三段连斩！（挥舞小木剑）', '白天的喷泉广场可好玩啦！'],
      },
    ],
    chests: [
      {
        id: 'chest_cottage_keepsake',
        name: '织布机旁的祈愿木盒',
        x: 4.1,
        z: -3.5,
        reward: {
          type: 'relic',
          itemId: 'relic_star_lantern_charm',
          itemName: '祈星提灯护符',
          desc: '全队移动力 +1（首回合生效），寄托着王都居民平安归来的心愿。',
        },
      },
    ],
    easterEggs: [
      {
        id: 'egg_cottage_wooden_sword',
        name: '窗台边的儿童木剑与星灯笔记',
        x: -3.4,
        z: -1.8,
        hint: '花盆旁靠着一把刻着歪扭星星的小木剑，下面压着一叠画纸…',
        storyLines: [
          '画纸上用炭笔画着一位银发红披风的骑士，正一剑挡在石桥前护住身后的城镇。',
          '露娜红着脸跑过来：“那是凯文叔叔讲给我们听的故事！等你打败熔核的坏家伙，我再给你画一张更大的！”',
        ],
        achievementId: 'egg_citizens_hope',
      },
    ],
    build: buildCottage,
  },
};
