// Single source of truth for Borderland Wilderness & Frost Ancient Road
// (边境荒野与霜雪古道) 80m x 80m open exploration map:
// terrain elevation, road network, landmarks, ruined arches, camp props, rocks,
// tree groves, lamps/bonfires, and synchronized obstacle colliders.

import type { Obstacle } from './arena';
import { ridge3, sstep, vnoise3 } from './noise';

export const WILDERNESS = {
  /** Half-width of the 80m x 80m playable wilderness region. */
  halfSize: 40,
  /** Outer terrain radius covering border cliffs and forested ridges. */
  radius: 46,
  /** Walkable exploration radius for player and enemies. */
  playRadius: 38,
} as const;

export interface LandmarkPoint {
  x: number;
  y: number;
  z: number;
}

export interface RuinArchSpec {
  id: string;
  /** Center of the arch between its two piers. */
  x: number;
  z: number;
  /** Facing yaw in radians (0 = span along local X axis). */
  yaw: number;
  /** Half-span from center to each pier. */
  halfSpan: number;
  leftHeight: number;
  rightHeight: number;
  /** Whether the lintel spans continuously or is fractured in the middle. */
  brokenLintel: boolean;
}

export interface RockSpec {
  x: number;
  z: number;
  rx: number;
  ry: number;
  rz: number;
  yaw: number;
  /** Add collision circle when inside playable zone. */
  inside: boolean;
  /** Covered with frost/snow (north & northeast). */
  frost?: boolean;
}

export interface TreeSpec {
  x: number;
  z: number;
  scale: number;
  inside: boolean;
  /** Frost-dusted pine tree vs mossy wildwood tree. */
  frost?: boolean;
}

export interface CampPropSpec {
  x: number;
  z: number;
  r: number;
  kind: 'tent' | 'crates' | 'log';
  yaw: number;
}

export interface RoadBrazierSpec {
  x: number;
  z: number;
  lit: boolean;
}

type Pt2 = readonly [number, number];

/** Polylines defining the main stone ancient road and branching wilderness trails. */
export const WILDERNESS_ROADS: readonly (readonly Pt2[])[] = [
  // 1. South kingdom road entrance -> Central Ruin Plaza -> North frost altar trail
  [
    [0, 35],
    [0, 30],
    [0.5, 22],
    [-1.2, 13],
    [0.2, 4],
    [0, -4],
    [-2.5, -14],
    [-6, -24],
    [-7, -30],
  ],
  // 2. West branch to Traveler's Campfire & connections to South Plaza / NW trail
  [
    [-1.2, 13],
    [-6.5, 13.5],
    [-12, 12],
    [-10.5, 5.5],
    [-12, -7],
  ],
  [
    [-12, 12],
    [-6.2, 8.2],
    [0.2, 4],
  ],
  // 3. Northwest ancient monolith branch (to NW chest)
  [
    [0, -4],
    [-6.0, -4.5],
    [-12, -7],
    [-19, -12],
    [-25, -17],
  ],
  // 4. Northeast frost road (to Secret Cave entrance)
  [
    [0, -4],
    [7, -5.8],
    [14, -11.5],
    [22, -18],
  ],
  // 5. Southeast overgrown trail (to SE chest)
  [
    [0.5, 22],
    [9, 20],
    [17, 18],
    [24, 15],
  ],
  // 6. Outer east & west connecting meadow paths for open exploration loops
  [
    [17, 18],
    [14, 4],
    [14, -11.5],
  ],
  [
    [-10.5, 5.5],
    [-20, 3],
    [-19, -12],
  ],
];

function distToSegment(px: number, pz: number, ax: number, az: number, bx: number, bz: number): number {
  const dx = bx - ax;
  const dz = bz - az;
  const lenSq = dx * dx + dz * dz;
  if (lenSq < 1e-6) return Math.hypot(px - ax, pz - az);
  const t = Math.max(0, Math.min(1, ((px - ax) * dx + (pz - az) * dz) / lenSq));
  return Math.hypot(px - (ax + t * dx), pz - (az + t * dz));
}

/** Distance in metres from (x, z) to the nearest road or trail centerline. */
export function distanceToRoad(x: number, z: number): number {
  let best = Infinity;
  for (const poly of WILDERNESS_ROADS) {
    for (let i = 0; i < poly.length - 1; i++) {
      const d = distToSegment(x, z, poly[i][0], poly[i][1], poly[i + 1][0], poly[i + 1][1]);
      if (d < best) best = d;
    }
  }
  return best;
}

/** Core flat-ground landmark zones (y = 0 guaranteed at their centers). */
const ZERO_FLAT_ZONES: readonly { x: number; z: number; inner: number; outer: number }[] = [
  { x: 0, z: 30, inner: 3.6, outer: 6.2 }, // playerSpawn
  { x: -12, z: 12, inner: 4.0, outer: 6.8 }, // campPos
  { x: 0, z: -4, inner: 7.4, outer: 10.2 }, // ruinPlazaPos
  { x: 22, z: -18, inner: 4.0, outer: 6.6 }, // secretCavePos
];

/**
 * Exact terrain elevation y(x, z) shared by both SDF baking and runtime navigation.
 * Keeps roads, playerSpawn, campPos, ruinPlazaPos, and secretCavePos smoothly at y = 0
 * while rolling meadow hills and outer border ridges rise naturally around them.
 */
export function wildernessFloorY(x: number, z: number): number {
  const r = Math.hypot(x, z);
  const roadDist = distanceToRoad(x, z);
  const roadFlat = 1 - sstep(2.0, 5.2, roadDist);

  let landmarkFlat = 0;
  for (const z0 of ZERO_FLAT_ZONES) {
    const d = Math.hypot(x - z0.x, z - z0.z);
    const f = 1 - sstep(z0.inner, z0.outer, d);
    if (f > landmarkFlat) landmarkFlat = f;
  }

  // Gentle rolling hills across open meadows inside playRadius
  const n1 = vnoise3(x * 0.068 + 2.3, 0.4, z * 0.068 - 1.7);
  const n2 = ridge3(x * 0.045 - 3.1, 0.2, z * 0.045 + 2.4);
  const hillBase = 0.22 + 0.62 * n1 + 0.68 * n2; // ~0.22m to ~1.52m
  const flatten = Math.max(roadFlat, landmarkFlat);
  const innerHills = hillBase * (1 - flatten);

  // Keep south kingdom exit avenue flat beyond playRadius
  const onSouthExit = z > 28 && Math.abs(x) < 4.5 ? 1 - sstep(2.4, 4.5, Math.abs(x)) : 0;

  // Outer rim hills & cliffs rising past playRadius (38m -> 46m)
  const rimT = sstep(37.2, 45.2, r);
  const rimNoise = 0.65 + 0.75 * ridge3(x * 0.09 + 1.1, 0.3, z * 0.09 - 0.8);
  // Extra cliff elevation behind the NE secret cave (beyond x=24.5, z=-20.5)
  const caveBackDist = Math.hypot(x - 28.5, z + 23.5);
  const caveCliff = (1 - sstep(4.0, 9.5, caveBackDist)) * 3.8 * sstep(0.0, 3.2, Math.hypot(x - 22, z + 18) - 2.6);
  const outerRim = rimT * (3.2 + 3.4 * rimNoise) * (1 - onSouthExit * 0.92);

  return (innerHills + outerRim + caveCliff) * (1 - onSouthExit * 0.85 * (1 - rimT));
}

const makePoint = (x: number, z: number): LandmarkPoint => ({
  x,
  y: Number(wildernessFloorY(x, z).toFixed(3)),
  z,
});

export const WILDERNESS_LANDMARKS = {
  /** South Royal Road exit entrance. */
  playerSpawn: { x: 0, y: 0, z: 30 } as LandmarkPoint,
  /** West Traveler's Campfire. */
  campPos: { x: -12, y: 0, z: 12 } as LandmarkPoint,
  /** Central Shattered-Star Ancient Ruin Plaza. */
  ruinPlazaPos: { x: 0, y: 0, z: -4 } as LandmarkPoint,
  /** Three field treasure chests tucked in distinct trail corners. */
  chestPositions: [
    makePoint(-25, -17), // NW ancient monolith trail corner
    makePoint(24, 15), // SE wildwood boulder trail corner
    makePoint(-7, -30), // North frost altar trail end
  ] as readonly LandmarkPoint[],
  /** Four wilderness patrol enemy spawn anchors across different quadrants. */
  patrolAnchors: [
    makePoint(14, 16), // SE meadow slope
    makePoint(-21, 2), // West forest clearing
    makePoint(12, -14), // NE frost trail outpost
    makePoint(-13, -21), // NW ruin outskirts
  ] as readonly LandmarkPoint[],
  /** Northeast mountain cliff hidden secret cave entrance. */
  secretCavePos: { x: 22, y: 0, z: -18 } as LandmarkPoint,
} as const;

/** Broken ancient stone arches framing the Central Ruin Plaza (diagonal corners, leaving roads wide open). */
export const WILDERNESS_ARCHES: readonly RuinArchSpec[] = [
  { id: 'plaza_nw_arch', x: -6.2, z: -10.2, yaw: -0.78, halfSpan: 1.9, leftHeight: 4.3, rightHeight: 3.4, brokenLintel: true },
  { id: 'plaza_ne_arch', x: 6.2, z: -10.2, yaw: 0.78, halfSpan: 1.9, leftHeight: 4.6, rightHeight: 4.4, brokenLintel: false },
  { id: 'plaza_sw_arch', x: -6.2, z: 2.2, yaw: 0.78, halfSpan: 1.85, leftHeight: 3.1, rightHeight: 2.2, brokenLintel: true },
  { id: 'plaza_se_arch', x: 6.2, z: 2.2, yaw: -0.78, halfSpan: 1.85, leftHeight: 3.6, rightHeight: 2.5, brokenLintel: true },
  // North frost trail shattered gateway arch
  { id: 'north_frost_gate', x: -4.8, z: -20.5, yaw: 0.25, halfSpan: 2.2, leftHeight: 4.8, rightHeight: 3.9, brokenLintel: true },
];

/** Camp props tucked around the northwest rim of Traveler's Campfire (-12, 0, 12). */
export const WILDERNESS_CAMP_PROPS: readonly CampPropSpec[] = [
  { x: -15.3, z: 10.6, r: 1.35, kind: 'tent', yaw: 0.52 },
  { x: -14.2, z: 14.8, r: 0.75, kind: 'crates', yaw: -0.35 },
  { x: -13.4, z: 9.8, r: 0.5, kind: 'log', yaw: 0.9 },
];

/** Trailside stone braziers & boundary pillars (never blocking roads). */
export const WILDERNESS_BRAZIERS: readonly RoadBrazierSpec[] = [
  { x: -3.4, z: 27.2, lit: true },
  { x: 3.4, z: 27.2, lit: true },
  { x: -3.2, z: 4.8, lit: false },
  { x: 3.2, z: 4.8, lit: false },
  { x: 18.8, z: -19.2, lit: true },
  { x: 24.4, z: -15.4, lit: true },
];

/** Check if a placement circle clears all roads and key landmarks. */
function isClearForObstacle(x: number, z: number, r: number): boolean {
  if (distanceToRoad(x, z) < r + 2.35) return false;

  const points: LandmarkPoint[] = [
    WILDERNESS_LANDMARKS.playerSpawn,
    WILDERNESS_LANDMARKS.campPos,
    WILDERNESS_LANDMARKS.ruinPlazaPos,
    WILDERNESS_LANDMARKS.secretCavePos,
    ...WILDERNESS_LANDMARKS.chestPositions,
    ...WILDERNESS_LANDMARKS.patrolAnchors,
  ];
  for (const pt of points) {
    if (Math.hypot(x - pt.x, z - pt.z) < r + 3.0) return false;
  }
  return true;
}

const RAW_ROCKS: readonly RockSpec[] = [
  // Inner wilderness meadow boulders & frost outcrops (between roads)
  { x: -9.5, z: 23.0, rx: 1.6, ry: 1.15, rz: 1.3, yaw: 0.4, inside: true },
  { x: 9.2, z: 25.5, rx: 1.45, ry: 1.0, rz: 1.25, yaw: -0.5, inside: true },
  { x: 11.0, z: 10.5, rx: 1.8, ry: 1.3, rz: 1.5, yaw: 0.8, inside: true },
  { x: 22.5, z: 7.0, rx: 2.0, ry: 1.5, rz: 1.7, yaw: 0.2, inside: true },
  { x: 26.0, z: 22.0, rx: 2.1, ry: 1.6, rz: 1.8, yaw: 1.1, inside: true },
  { x: -24.5, z: 14.5, rx: 1.9, ry: 1.4, rz: 1.6, yaw: -0.7, inside: true },
  { x: -29.0, z: 4.0, rx: 2.2, ry: 1.7, rz: 1.8, yaw: 0.3, inside: true },
  { x: -16.5, z: -2.5, rx: 1.5, ry: 1.2, rz: 1.3, yaw: 1.3, inside: true },
  { x: -27.5, z: -9.5, rx: 2.1, ry: 1.6, rz: 1.7, yaw: -0.4, inside: true, frost: true },
  { x: -20.5, z: -25.0, rx: 2.3, ry: 1.8, rz: 1.9, yaw: 0.6, inside: true, frost: true },
  { x: -12.0, z: -30.5, rx: 2.0, ry: 1.7, rz: 1.8, yaw: -0.9, inside: true, frost: true },
  { x: 4.5, z: -22.5, rx: 1.8, ry: 1.5, rz: 1.5, yaw: 0.5, inside: true, frost: true },
  { x: 10.5, z: -27.5, rx: 2.3, ry: 1.9, rz: 2.0, yaw: -0.3, inside: true, frost: true },
  { x: 26.5, z: -7.5, rx: 2.1, ry: 1.6, rz: 1.7, yaw: 0.7, inside: true, frost: true },
  // Flanking cliff boulders framing the NE Secret Cave mouth (kept wide open around 22, -18)
  { x: 18.8, z: -22.8, rx: 2.1, ry: 2.5, rz: 1.9, yaw: 0.5, inside: true, frost: true },
  { x: 27.0, z: -15.2, rx: 2.2, ry: 2.4, rz: 2.0, yaw: -0.4, inside: true, frost: true },
  // Outer border ridge boulders (r = 39 ~ 44m)
  { x: -35, z: 20, rx: 3.0, ry: 2.6, rz: 2.5, yaw: 0.3, inside: false },
  { x: -39, z: -6, rx: 3.4, ry: 3.1, rz: 2.8, yaw: 1.0, inside: false, frost: true },
  { x: -33, z: -26, rx: 3.2, ry: 3.0, rz: 2.7, yaw: -0.6, inside: false, frost: true },
  { x: -14, z: -40, rx: 3.6, ry: 3.4, rz: 3.0, yaw: 0.4, inside: false, frost: true },
  { x: 8, z: -41, rx: 3.5, ry: 3.3, rz: 2.8, yaw: -0.2, inside: false, frost: true },
  { x: 33, z: -29, rx: 3.8, ry: 3.9, rz: 3.2, yaw: 0.7, inside: false, frost: true },
  { x: 40, z: -8, rx: 3.3, ry: 2.8, rz: 2.7, yaw: -0.8, inside: false, frost: true },
  { x: 36, z: 20, rx: 3.1, ry: 2.5, rz: 2.6, yaw: 0.5, inside: false },
  { x: 18, z: 36, rx: 2.9, ry: 2.3, rz: 2.4, yaw: -0.3, inside: false },
  { x: -18, z: 36, rx: 3.0, ry: 2.4, rz: 2.5, yaw: 0.9, inside: false },
];

export const WILDERNESS_ROCKS: readonly RockSpec[] = RAW_ROCKS.filter(
  (rk) => !rk.inside || isClearForObstacle(rk.x, rk.z, Math.max(rk.rx, rk.rz) * 0.88),
);

const RAW_TREES: readonly TreeSpec[] = [
  // Inside playable wilderness (clustered away from roads & landmarks)
  { x: -15.5, z: 25.0, scale: 1.15, inside: true },
  { x: -22.5, z: 22.0, scale: 1.25, inside: true },
  { x: -29.0, z: 16.5, scale: 1.3, inside: true },
  { x: 12.5, z: 29.0, scale: 1.18, inside: true },
  { x: 20.5, z: 26.5, scale: 1.25, inside: true },
  { x: 29.0, z: 10.5, scale: 1.28, inside: true },
  { x: 23.0, z: -1.5, scale: 1.15, inside: true },
  { x: 8.5, z: 11.0, scale: 1.05, inside: true },
  { x: -9.0, z: -15.0, scale: 1.1, inside: true, frost: true },
  { x: -26.5, z: -3.5, scale: 1.2, inside: true, frost: true },
  { x: -31.0, z: -15.0, scale: 1.32, inside: true, frost: true },
  { x: -16.5, z: -29.5, scale: 1.25, inside: true, frost: true },
  { x: 2.5, z: -28.0, scale: 1.22, inside: true, frost: true },
  { x: 17.5, z: -28.5, scale: 1.28, inside: true, frost: true },
  { x: 29.5, z: -4.0, scale: 1.24, inside: true, frost: true },
  // Outer forest rim (38.5m - 44.5m) framing the horizon
  { x: -39, z: 14, scale: 1.65, inside: false },
  { x: -36, z: 27, scale: 1.7, inside: false },
  { x: -25, z: 35, scale: 1.6, inside: false },
  { x: -10, z: 39, scale: 1.55, inside: false },
  { x: 10, z: 39, scale: 1.55, inside: false },
  { x: 26, z: 34, scale: 1.65, inside: false },
  { x: 37, z: 24, scale: 1.75, inside: false },
  { x: 41, z: 8, scale: 1.7, inside: false },
  { x: 40, z: -14, scale: 1.75, inside: false, frost: true },
  { x: 35, z: -24, scale: 1.8, inside: false, frost: true },
  { x: 22, z: -36, scale: 1.75, inside: false, frost: true },
  { x: 0, z: -41, scale: 1.8, inside: false, frost: true },
  { x: -22, z: -36, scale: 1.75, inside: false, frost: true },
  { x: -35, z: -22, scale: 1.7, inside: false, frost: true },
  { x: -41, z: -2, scale: 1.65, inside: false, frost: true },
];

export const WILDERNESS_TREES: readonly TreeSpec[] = RAW_TREES.filter(
  (t) => !t.inside || isClearForObstacle(t.x, t.z, 0.72 * t.scale),
);

function buildObstacles(): Obstacle[] {
  const list: Obstacle[] = [
    // Traveler's Campfire stone ring
    { x: WILDERNESS_LANDMARKS.campPos.x, z: WILDERNESS_LANDMARKS.campPos.z, r: 0.72 },
  ];

  // Ruin arch piers (each arch has two stone piers; center stays open!)
  for (const arch of WILDERNESS_ARCHES) {
    const cx = Math.cos(arch.yaw) * arch.halfSpan;
    const sz = Math.sin(arch.yaw) * arch.halfSpan;
    list.push({ x: Number((arch.x - cx).toFixed(2)), z: Number((arch.z - sz).toFixed(2)), r: 0.72 });
    list.push({ x: Number((arch.x + cx).toFixed(2)), z: Number((arch.z + sz).toFixed(2)), r: 0.72 });
  }

  // Camp props
  for (const prop of WILDERNESS_CAMP_PROPS) {
    list.push({ x: prop.x, z: prop.z, r: prop.r });
  }

  // Road braziers
  for (const br of WILDERNESS_BRAZIERS) {
    list.push({ x: br.x, z: br.z, r: 0.45 });
  }

  // Inside rocks
  for (const rk of WILDERNESS_ROCKS) {
    if (rk.inside) {
      list.push({ x: rk.x, z: rk.z, r: Number((Math.max(rk.rx, rk.rz) * 0.85).toFixed(2)) });
    }
  }

  // Inside tree trunks
  for (const t of WILDERNESS_TREES) {
    if (t.inside) {
      list.push({ x: t.x, z: t.z, r: Number((0.68 * t.scale).toFixed(2)) });
    }
  }

  return list;
}

/** Complete synchronized obstacle collision list for Borderland Wilderness. */
export const WILDERNESS_OBSTACLES: readonly Obstacle[] = buildObstacles();
