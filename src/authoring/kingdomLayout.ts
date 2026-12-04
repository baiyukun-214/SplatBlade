// Single source of truth for Dawnstar Citadel (晨星王都) 50m x 50m layout,
// floor elevation, landmarks, architectural footprints, street lamps, trees, and obstacles.
// Imported by both Node baking tools (kingdom.ts / bake-kingdom.ts) and browser runtime.

import type { Obstacle } from './arena';

export const KINGDOM = {
  /** Half-width of the walled 50m x 50m citadel square (walls sit at +-24.5m). */
  halfSize: 25,
  /** Outer terrain radius so horizon green hills cover the viewport from any angle. */
  radius: 58,
  /** Walkable radius inside the citadel walls (44m diameter). */
  playRadius: 22.0,
} as const;

export const KINGDOM_LANDMARKS = {
  playerSpawn: { x: 0, z: 12.2 },
  lyraPos: { x: 3.1, z: 3.1 },
  fountainPos: { x: 0, z: 0 },
  portalPos: { x: 0, y: 1.05, z: -18.5 },
  smithyPos: { x: -13.2, y: 0, z: -1.6 },
  forgePos: { x: -17.3, y: 0, z: -2.0 },
  dummyPos: { x: 14.2, y: 0, z: -1.5 },
  southGatePos: { x: 0, z: 24.4 },
} as const;

/** Exact ground elevation in Dawnstar Citadel so players walk smoothly up the north stone steps. */
export function kingdomFloorY(x: number, z: number): number {
  if (Math.abs(x) <= 6.2 && z < -11.5) {
    const t = Math.min(1, Math.max(0, (-11.5 - z) / 4.5));
    return t * KINGDOM_LANDMARKS.portalPos.y;
  }
  return 0;
}

export interface BuildingSpec {
  id: string;
  x: number;
  z: number;
  w: number;
  d: number;
  h: number;
  yaw: number;
  roof: 'crimson' | 'slate' | 'gold';
  kind: 'house' | 'tavern' | 'shop' | 'barracks' | 'smithy_shed' | 'tower_cap';
  /** Approximate collision circles generated for this building; empty means outside walkable zone. */
  colliders?: readonly Obstacle[];
}

export interface TreeSpec {
  x: number;
  z: number;
  scale: number;
  /** Inside walkable zone -> add trunk obstacle. */
  inside: boolean;
}

export interface LampSpec {
  x: number;
  y: number;
  z: number;
  /** Inside walkable zone -> add small post obstacle. */
  inside: boolean;
}

export interface PropBarrelSpec {
  x: number;
  z: number;
  count: 1 | 2 | 3;
  yaw: number;
  inside: boolean;
}

export interface BannerSpec {
  x: number;
  y: number;
  z: number;
  yaw: number;
  tall?: boolean;
}

/** Medieval buildings framing the 4 districts and courtyard walls. */
export const KINGDOM_BUILDINGS: readonly BuildingSpec[] = [
  // West district: Royal Smithy open timber workshop shed (tucked over the forge hearth,
  // leaving the eastern anvil open-sky so the player is never occluded during [F] interaction)
  {
    id: 'smithy_shed',
    x: -16.1,
    z: -1.8,
    w: 4.6,
    d: 3.4,
    h: 3.2,
    yaw: Math.PI / 2,
    roof: 'slate',
    kind: 'smithy_shed',
    // Keep east anvil approach completely open; cover forge hearth + rear/front posts
    colliders: [
      { x: -17.3, z: -2.0, r: 1.75 },
      { x: -17.2, z: -3.9, r: 0.42 },
      { x: -17.2, z: 0.3, r: 0.42 },
      { x: -14.7, z: -3.9, r: 0.35 },
      { x: -14.7, z: 0.3, r: 0.35 },
      { x: -13.3, z: -1.6, r: 0.52 }, // iron anvil itself
    ],
  },
  // West-North: Guild Armorer Shop with crimson awning
  {
    id: 'west_armory_shop',
    x: -16.0,
    z: -10.6,
    w: 5.4,
    d: 4.4,
    h: 3.8,
    yaw: Math.PI / 2,
    roof: 'crimson',
    kind: 'shop',
    colliders: [
      { x: -16.0, z: -11.4, r: 2.35 },
      { x: -16.0, z: -9.8, r: 2.35 },
    ],
  },
  // West-South: Dawnstar Tavern / Inn
  {
    id: 'west_tavern',
    x: -15.6,
    z: 9.8,
    w: 5.6,
    d: 4.8,
    h: 4.2,
    yaw: Math.PI / 2,
    roof: 'crimson',
    kind: 'tavern',
    colliders: [
      { x: -15.6, z: 8.8, r: 2.4 },
      { x: -15.6, z: 10.8, r: 2.4 },
    ],
  },
  // South-West corner house
  {
    id: 'sw_cottage',
    x: -10.8,
    z: 16.5,
    w: 4.8,
    d: 4.2,
    h: 3.5,
    yaw: 0,
    roof: 'slate',
    kind: 'house',
    colliders: [
      { x: -11.6, z: 16.5, r: 2.15 },
      { x: -10.0, z: 16.5, r: 2.15 },
    ],
  },
  // North-West noble residence (tucked near NW corner wall)
  {
    id: 'nw_manor',
    x: -12.8,
    z: -17.6,
    w: 5.2,
    d: 4.4,
    h: 4.1,
    yaw: 0.35,
    roof: 'slate',
    kind: 'house',
    colliders: [
      { x: -13.6, z: -17.6, r: 2.2 },
      { x: -12.0, z: -17.6, r: 2.2 },
    ],
  },
  // East-North: Knights' Barracks & Armory
  {
    id: 'east_barracks',
    x: 15.8,
    z: -10.8,
    w: 5.6,
    d: 4.6,
    h: 4.0,
    yaw: -Math.PI / 2,
    roof: 'slate',
    kind: 'barracks',
    colliders: [
      { x: 15.8, z: -11.7, r: 2.4 },
      { x: 15.8, z: -9.9, r: 2.4 },
    ],
  },
  // East-South: Training Master Quarter & Guild House (set slightly south so the sparring ring stays unobstructed)
  {
    id: 'east_guild_house',
    x: 15.6,
    z: 11.4,
    w: 5.2,
    d: 4.4,
    h: 3.4,
    yaw: -Math.PI / 2,
    roof: 'crimson',
    kind: 'house',
    colliders: [
      { x: 15.6, z: 10.5, r: 2.3 },
      { x: 15.6, z: 12.3, r: 2.3 },
    ],
  },
  // South-East market shop
  {
    id: 'se_market_shop',
    x: 10.8,
    z: 16.5,
    w: 4.8,
    d: 4.2,
    h: 3.6,
    yaw: 0,
    roof: 'crimson',
    kind: 'shop',
    colliders: [
      { x: 10.0, z: 16.5, r: 2.15 },
      { x: 11.6, z: 16.5, r: 2.15 },
    ],
  },
  // North-East archive tower house
  {
    id: 'ne_archive',
    x: 12.8,
    z: -17.6,
    w: 5.0,
    d: 4.4,
    h: 4.2,
    yaw: -0.35,
    roof: 'crimson',
    kind: 'house',
    colliders: [
      { x: 12.0, z: -17.6, r: 2.2 },
      { x: 13.6, z: -17.6, r: 2.2 },
    ],
  },
];

/** Street lamps lining the cross avenues, central plaza, and district entrances. */
export const KINGDOM_LAMPS: readonly LampSpec[] = [
  // Central fountain plaza ring
  { x: -4.2, y: 0, z: -4.2, inside: true },
  { x: 4.2, y: 0, z: -4.2, inside: true },
  { x: -4.2, y: 0, z: 4.2, inside: true },
  { x: 4.2, y: 0, z: 4.2, inside: true },
  // South avenue
  { x: -3.4, y: 0, z: 10.5, inside: true },
  { x: 3.4, y: 0, z: 10.5, inside: true },
  { x: -3.6, y: 0, z: 17.5, inside: true },
  { x: 3.6, y: 0, z: 17.5, inside: true },
  // North steps & royal dais
  { x: -4.8, y: 0, z: -11.2, inside: true },
  { x: 4.8, y: 0, z: -11.2, inside: true },
  { x: -3.4, y: 1.05, z: -16.8, inside: true },
  { x: 3.4, y: 1.05, z: -16.8, inside: true },
  // West avenue (smithy)
  { x: -9.5, y: 0, z: -3.4, inside: true },
  { x: -9.5, y: 0, z: 3.4, inside: true },
  // East avenue (training yard)
  { x: 8.6, y: 0, z: -3.4, inside: true },
  { x: 8.6, y: 0, z: 3.4, inside: true },
];

/** Trees placed along avenues inside the city + lush silhouette trees outside the walls. */
export const KINGDOM_TREES: readonly TreeSpec[] = [
  // Inside citadel avenues & gardens
  { x: -6.8, z: 6.4, scale: 1.05, inside: true },
  { x: 6.8, z: 6.4, scale: 1.05, inside: true },
  { x: -6.8, z: -6.8, scale: 1.0, inside: true },
  { x: 6.8, z: -6.8, scale: 1.0, inside: true },
  { x: -6.4, z: 15.2, scale: 1.1, inside: true },
  { x: 6.4, z: 15.2, scale: 1.1, inside: true },
  { x: -19.2, z: 4.2, scale: 1.12, inside: true },
  { x: -19.2, z: -5.4, scale: 1.08, inside: true },
  { x: 19.8, z: 4.8, scale: 1.12, inside: true },
  { x: 19.8, z: -6.2, scale: 1.08, inside: true },
  // Outside the castle walls on the green terraces & hills (visual horizon richness)
  { x: -31, z: -28, scale: 1.5, inside: false },
  { x: -35, z: -12, scale: 1.65, inside: false },
  { x: -33, z: 8, scale: 1.55, inside: false },
  { x: -29, z: 28, scale: 1.7, inside: false },
  { x: -14, z: 33, scale: 1.5, inside: false },
  { x: 14, z: 33, scale: 1.55, inside: false },
  { x: 30, z: 27, scale: 1.6, inside: false },
  { x: 35, z: 10, scale: 1.75, inside: false },
  { x: 33, z: -10, scale: 1.5, inside: false },
  { x: 31, z: -29, scale: 1.65, inside: false },
  { x: -16, z: -32, scale: 1.6, inside: false },
  { x: 16, z: -32, scale: 1.6, inside: false },
  { x: -42, z: -22, scale: 1.9, inside: false },
  { x: 42, z: -20, scale: 1.85, inside: false },
  { x: -40, z: 20, scale: 1.85, inside: false },
  { x: 41, z: 21, scale: 1.9, inside: false },
];

/** Barrel & crate clusters beside shops, smithy, and gates. */
export const KINGDOM_BARRELS: readonly PropBarrelSpec[] = [
  { x: -13.2, z: 1.4, count: 3, yaw: 0.4, inside: true },
  { x: -12.9, z: -7.5, count: 2, yaw: -0.2, inside: true },
  { x: -12.6, z: 7.4, count: 2, yaw: 0.7, inside: true },
  { x: 12.6, z: -7.6, count: 2, yaw: 0.5, inside: true },
  { x: 12.6, z: 7.2, count: 3, yaw: -0.4, inside: true },
  { x: -4.2, z: 20.6, count: 2, yaw: 0.2, inside: true },
  { x: 4.2, z: 20.6, count: 2, yaw: -0.3, inside: true },
];

/** Sparring yard wooden fence posts around (14.2, -1.5) with wide openings on W, N, S. */
export function getTrainingFencePosts(): Array<{ x: number; z: number }> {
  const cx = KINGDOM_LANDMARKS.dummyPos.x;
  const cz = KINGDOM_LANDMARKS.dummyPos.z;
  const r = 5.1;
  const posts: Array<{ x: number; z: number }> = [];
  const count = 16;
  for (let i = 0; i < count; i++) {
    const a = (i / count) * Math.PI * 2;
    const deg = ((a * 180) / Math.PI + 360) % 360;
    // Leave wide entrances at West (180 deg), North (270 deg), South (90 deg)
    if (Math.abs(deg - 180) < 34 || Math.abs(deg - 90) < 25 || Math.abs(deg - 270) < 25) continue;
    posts.push({ x: cx + Math.cos(a) * r, z: cz + Math.sin(a) * r });
  }
  return posts;
}

/** Royal crimson banners mounted on the North Triumphal Arch, South Gate towers, and training yard. */
export const KINGDOM_BANNERS: readonly BannerSpec[] = [
  { x: -5.4, y: 0, z: -17.4, yaw: 0, tall: true },
  { x: 5.4, y: 0, z: -17.4, yaw: 0, tall: true },
  { x: -3.2, y: 0, z: 22.0, yaw: Math.PI },
  { x: 3.2, y: 0, z: 22.0, yaw: Math.PI },
  { x: 18.9, y: 0, z: -4.6, yaw: -Math.PI / 2 },
  { x: 18.9, y: 0, z: 1.6, yaw: -Math.PI / 2 },
];

function buildObstacles(): Obstacle[] {
  const list: Obstacle[] = [
    // Central Morning-Star Fountain / Brazier pedestal
    { x: KINGDOM_LANDMARKS.fountainPos.x, z: KINGDOM_LANDMARKS.fountainPos.z, r: 1.95 },
    // North Triumphal Arch twin massive piers
    { x: -4.3, z: -18.8, r: 1.35 },
    { x: 4.3, z: -18.8, r: 1.35 },
    // North Dais rear wall guard so player stays inside the archway terrace
    { x: -1.8, z: -22.2, r: 1.0 },
    { x: 0.0, z: -22.3, r: 1.0 },
    { x: 1.8, z: -22.2, r: 1.0 },
    // Training dummy core collision so hero doesn't walk straight through the dummy
    { x: KINGDOM_LANDMARKS.dummyPos.x, z: KINGDOM_LANDMARKS.dummyPos.z, r: 0.68 },
    // South Gate twin inner guard towers
    { x: -4.5, z: 23.2, r: 1.75 },
    { x: 4.5, z: 23.2, r: 1.75 },
    // Weapon racks at East Training Yard & West Smithy
    { x: 19.6, z: -1.5, r: 0.9 },
    { x: -15.6, z: -5.1, r: 0.85 },
  ];

  // North stone steps side balustrades (prevent stepping off elevated dais sideways)
  for (let z = -12.0; z >= -21.2; z -= 1.55) {
    list.push({ x: -6.05, z, r: 0.55 });
    list.push({ x: 6.05, z, r: 0.55 });
  }
  // North dais lateral wing walls
  for (const sx of [-1, 1]) {
    list.push({ x: sx * 7.2, z: -16.8, r: 0.95 });
  }

  // Buildings
  for (const b of KINGDOM_BUILDINGS) {
    if (b.colliders) list.push(...b.colliders);
  }

  // Street lamps inside plaza
  for (const l of KINGDOM_LAMPS) {
    if (l.inside) list.push({ x: l.x, z: l.z, r: 0.34 });
  }

  // Avenue trees inside plaza
  for (const t of KINGDOM_TREES) {
    if (t.inside) list.push({ x: t.x, z: t.z, r: 0.65 * t.scale });
  }

  // Barrel clusters
  for (const br of KINGDOM_BARRELS) {
    if (br.inside) list.push({ x: br.x, z: br.z, r: 0.72 });
  }

  // Training fence posts
  for (const fp of getTrainingFencePosts()) {
    list.push({ x: fp.x, z: fp.z, r: 0.36 });
  }

  return list;
}

/** Complete synchronized collision obstacle list for Dawnstar Citadel. */
export const KINGDOM_OBSTACLES: readonly Obstacle[] = buildObstacles();
