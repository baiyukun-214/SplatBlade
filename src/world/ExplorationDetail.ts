import * as THREE from 'three';
import { kingdomTerrainY } from '../authoring/kingdom';
import { KINGDOM_LANDMARKS, KINGDOM_OBSTACLES, KINGDOM_TREES, kingdomFloorY } from '../authoring/kingdomLayout';
import { mulberry32, sstep, vnoise3 } from '../authoring/noise';
import {
  distanceToRoad,
  WILDERNESS_LANDMARKS,
  WILDERNESS_OBSTACLES,
  WILDERNESS_ROADS,
  wildernessFloorY,
} from '../authoring/wildernessLayout';

interface GroundDetail {
  x: number;
  y: number;
  z: number;
  width: number;
  height: number;
  depth: number;
  yaw: number;
  color: THREE.Color;
}

const TAU = Math.PI * 2;
const MEADOW_GREEN = new THREE.Color(0x577044);
const MEADOW_FROST = new THREE.Color(0x9baea3);
const ROAD_STONE = new THREE.Color(0x777571);
const ROAD_FROST = new THREE.Color(0xaaaeb8);
const WILD_CLEARINGS = [
  { ...WILDERNESS_LANDMARKS.playerSpawn, radius: 3.8 },
  { ...WILDERNESS_LANDMARKS.campPos, radius: 3.9 },
  { ...WILDERNESS_LANDMARKS.ruinPlazaPos, radius: 7.7 },
  { ...WILDERNESS_LANDMARKS.secretCavePos, radius: 4.1 },
  ...WILDERNESS_LANDMARKS.chestPositions.map((point) => ({ ...point, radius: 1.65 })),
];

function inClearing(x: number, z: number, margin = 0): boolean {
  return WILD_CLEARINGS.some(({ x: cx, z: cz, radius }) => Math.hypot(x - cx, z - cz) < radius + margin);
}

function frostAt(x: number, z: number): number {
  const variation = vnoise3(x * 0.08 + 5.1, 1.3, z * 0.08 - 3.7) * 6;
  return sstep(-4, -19, z + variation - 2.5);
}

function createGrassGeometry(): THREE.BufferGeometry {
  const positions: number[] = [];
  const colors: number[] = [];
  const indices: number[] = [];
  const blades = [
    { x: -0.14, z: 0, yaw: 0.28, height: 0.84 },
    { x: 0.04, z: -0.08, yaw: 1.8, height: 1 },
    { x: 0.14, z: 0.06, yaw: 2.8, height: 0.74 },
    { x: -0.05, z: 0.11, yaw: 4.8, height: 0.66 },
  ];

  for (const blade of blades) {
    const base = positions.length / 3;
    const cos = Math.cos(blade.yaw);
    const sin = Math.sin(blade.yaw);
    for (let row = 0; row < 4; row++) {
      const t = row / 4;
      const bend = 0.45 * t * t;
      const halfWidth = 0.062 * (1 - t * t);
      const tone = THREE.MathUtils.lerp(0.44, 1, t);
      for (const edge of [-1, 1]) {
        positions.push(blade.x + cos * halfWidth * edge + sin * bend, t * blade.height, blade.z - sin * halfWidth * edge + cos * bend);
        colors.push(tone, tone, tone);
      }
      if (row > 0) {
        const previous = base + (row - 1) * 2;
        indices.push(previous, previous + 1, previous + 2, previous + 1, previous + 3, previous + 2);
      }
    }
    positions.push(blade.x + sin * 0.45, blade.height, blade.z + cos * 0.45);
    colors.push(1, 1, 1);
    indices.push(base + 6, base + 7, base + 8);
  }

  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
  geometry.setAttribute('color', new THREE.Float32BufferAttribute(colors, 3));
  geometry.setIndex(indices);
  geometry.computeVertexNormals();
  return geometry;
}

function createLeafGeometry(): THREE.BufferGeometry {
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute([
    0, 0.24, 0, 0, 0, -0.75, -0.4, 0.05, -0.22, -0.32, 0, 0.36,
    0, 0, 0.7, 0.27, 0.02, 0.3, 0.35, 0, -0.21,
  ], 3));
  geometry.setIndex([0, 2, 1, 0, 3, 2, 0, 4, 3, 0, 5, 4, 0, 6, 5, 0, 1, 6]);
  geometry.computeVertexNormals();
  return geometry;
}

function addRidge(
  parent: THREE.Group,
  material: THREE.MeshBasicMaterial,
  radius: number,
  height: number,
  seed: number,
  baseColor: number,
  summitColor: number,
): void {
  const segments = 112;
  const positions: number[] = [];
  const colors: number[] = [];
  const indices: number[] = [];
  const base = new THREE.Color(baseColor);
  const summit = new THREE.Color(summitColor);
  const tone = new THREE.Color();

  for (let i = 0; i <= segments; i++) {
    const angle = i / segments * TAU;
    const x = Math.cos(angle);
    const z = Math.sin(angle);
    const profile = vnoise3(x * 3.3, seed, z * 3.3);
    const crags = vnoise3(x * 11, seed + 3, z * 11);
    const peak = height * (0.25 + profile * 0.75 + crags * 0.23);
    const valley = radius + (crags - 0.5) * 6;
    for (let row = 0; row < 3; row++) {
      const ridgeRadius = valley + row * 4.5;
      positions.push(x * ridgeRadius, row === 0 ? -9 : peak * (row === 1 ? 0.4 : 1), z * ridgeRadius);
      tone.copy(base).lerp(summit, row * 0.5).multiplyScalar(0.78 + profile * 0.3);
      colors.push(tone.r, tone.g, tone.b);
      if (i < segments && row < 2) {
        const v = i * 3 + row;
        indices.push(v, v + 3, v + 1, v + 1, v + 3, v + 4);
      }
    }
  }

  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
  geometry.setAttribute('color', new THREE.Float32BufferAttribute(colors, 3));
  geometry.setIndex(indices);
  const mesh = new THREE.Mesh(geometry, material);
  mesh.name = 'Distant ridge';
  parent.add(mesh);
}

function addInstances(
  parent: THREE.Group,
  name: string,
  geometry: THREE.BufferGeometry,
  material: THREE.Material,
  details: readonly GroundDetail[],
): void {
  if (!details.length) return;
  const mesh = new THREE.InstancedMesh(geometry, material, details.length);
  mesh.name = name;
  mesh.receiveShadow = true;
  const transform = new THREE.Object3D();
  details.forEach(({ x, y, z, width, height, depth, yaw, color }, i) => {
    transform.position.set(x, y, z);
    transform.rotation.y = yaw;
    transform.scale.set(width, height, depth);
    transform.updateMatrix();
    mesh.setMatrixAt(i, transform.matrix);
    mesh.setColorAt(i, color);
  });
  mesh.computeBoundingSphere();
  if (mesh.boundingSphere) mesh.boundingSphere.radius += 0.26;
  parent.add(mesh);
}

/** Runtime dressing shares gameplay heights and keeps paths and interaction clear. */
export class ExplorationDetail {
  readonly hub = new THREE.Group();
  readonly wilderness = new THREE.Group();
  private readonly time = { value: 0 };
  private readonly grassGeometry = createGrassGeometry();
  private readonly rubbleGeometry = new THREE.IcosahedronGeometry(1, 0);
  private readonly leafGeometry = createLeafGeometry();
  private readonly grassMaterial = new THREE.MeshLambertMaterial({ side: THREE.DoubleSide, vertexColors: true });
  private readonly rubbleMaterial = new THREE.MeshStandardMaterial({ roughness: 0.95 });
  private readonly leafMaterial = new THREE.MeshStandardMaterial({ side: THREE.DoubleSide, roughness: 0.86 });
  private readonly ridgeMaterial = new THREE.MeshBasicMaterial({ side: THREE.DoubleSide, vertexColors: true });

  constructor() {
    this.hub.name = 'Dawnstar ground detail';
    this.wilderness.name = 'Borderland ground detail';
    this.grassMaterial.onBeforeCompile = (shader) => {
      shader.uniforms.uGrassTime = this.time;
      shader.vertexShader = `uniform float uGrassTime;\n${shader.vertexShader}`.replace(
        '#include <begin_vertex>',
        `#include <begin_vertex>
        vec2 rootXZ = instanceMatrix[3].xz;
        float gust = sin(dot(rootXZ, vec2(0.44, 0.28)) - uGrassTime * 1.8);
        float flutter = sin(dot(rootXZ, vec2(-0.83, 1.24)) - uGrassTime * 3.1);
        float bend = transformed.y * transformed.y * (0.22 * gust + 0.085 * flutter + 0.09);
        vec3 localWind = transpose(mat3(instanceMatrix)) * vec3(0.92, 0.0, 0.39);
        transformed.xz += normalize(localWind.xz) * bend;`,
      );
    };
    this.populateHub();
    this.populateWilderness();
    addRidge(this.hub, this.ridgeMaterial, 62, 10, 1, 0x424b54, 0x85828b);
    addRidge(this.hub, this.ridgeMaterial, 82, 18, 7, 0x606172, 0xa69da8);
    addRidge(this.wilderness, this.ridgeMaterial, 49, 11, 4, 0x3c4b51, 0x6d858d);
    addRidge(this.wilderness, this.ridgeMaterial, 71, 18, 9, 0x5a6976, 0x8f9aa8);
  }

  private populateHub(): void {
    const random = mulberry32(24509);
    const grass: GroundDetail[] = [];
    const leaves: GroundDetail[] = [];
    const rubble: GroundDetail[] = [];
    const ochre = new THREE.Color(0xbc874e);
    const copper = new THREE.Color(0x754531);

    for (const tree of KINGDOM_TREES) {
      const count = tree.inside ? 20 : 24;
      for (let i = 0; i < count; i++) {
        const angle = random() * TAU;
        const radius = 0.8 + random() * 2.1;
        const x = tree.x + Math.cos(angle) * radius;
        const z = tree.z + Math.sin(angle) * radius;
        if (Math.abs(x) < 3.1 || Math.abs(z) < 3) continue;
        if (KINGDOM_OBSTACLES.some((o) => Math.hypot(x - o.x, z - o.z) < o.r + 0.11)) continue;
        const yaw = random() * TAU;
        if (!tree.inside) {
          const edge = Math.max(Math.abs(x), Math.abs(z));
          if (edge < 18.5 || (edge > 22.8 && edge < 25.6)) continue;
          grass.push({ x, y: kingdomTerrainY(x, z), z, width: 0.4, height: 0.22 + random() * 0.3, depth: 0.4, yaw, color: MEADOW_GREEN.clone().multiplyScalar(0.78 + random() * 0.24) });
        } else {
          const size = 0.08 + random() * 0.09;
          leaves.push({ x, y: kingdomFloorY(x, z) + 0.025, z, width: size, height: size * 0.42, depth: size, yaw, color: ochre.clone().lerp(copper, random()) });
        }
      }
    }

    const { fountainPos, dummyPos, smithyPos } = KINGDOM_LANDMARKS;
    for (let i = 0; i < 155; i++) {
      const angle = random() * TAU;
      const ring = i < 45 ? fountainPos : i < 85 ? dummyPos : smithyPos;
      const edge = ring === fountainPos ? 5.27 : ring === dummyPos ? 5.22 : 3.15;
      const radius = edge + (random() - 0.38) * 0.6;
      const x = ring.x + Math.cos(angle) * radius;
      const z = ring.z + Math.sin(angle) * radius;
      if (Math.abs(x) < 2.65 || Math.abs(z) < 2.4) continue;
      if (KINGDOM_OBSTACLES.some((o) => Math.hypot(x - o.x, z - o.z) < o.r)) continue;
      const size = 0.04 + random() * 0.11;
      rubble.push({ x, y: kingdomFloorY(x, z) + 0.02, z, width: size, height: size * 0.45, depth: size * 0.7, yaw: angle, color: ROAD_STONE.clone().multiplyScalar(0.75 + random() * 0.42) });
    }

    addInstances(this.hub, 'Wall-side grass', this.grassGeometry, this.grassMaterial, grass);
    addInstances(this.hub, 'Leaves beneath avenue trees', this.leafGeometry, this.leafMaterial, leaves);
    addInstances(this.hub, 'Chipped paving edges', this.rubbleGeometry, this.rubbleMaterial, rubble);
  }

  private populateWilderness(): void {
    const random = mulberry32(62315);
    for (let tileX = -2; tileX < 2; tileX++) {
      for (let tileZ = -2; tileZ < 2; tileZ++) {
        const grass: GroundDetail[] = [];
        for (let i = 0; i < 35; i++) {
          for (let j = 0; j < 35; j++) {
            const x = tileX * 20 + (i + random()) * (20 / 35);
            const z = tileZ * 20 + (j + random()) * (20 / 35);
            if (Math.hypot(x, z) > 39 || inClearing(x, z)) continue;
            const roadMargin = distanceToRoad(x, z);
            if (roadMargin < 2.45) continue;
            const density = vnoise3(x * 0.27, 8, z * 0.27);
            if (density < 0.43 + random() * 0.2) continue;
            if (WILDERNESS_OBSTACLES.some((o) => Math.hypot(x - o.x, z - o.z) < o.r + 0.2)) continue;
            const frost = frostAt(x, z);
            const verge = sstep(2.45, 4.3, roadMargin);
            const width = 0.3 + random() * 0.27;
            const height = (0.17 + random() * 0.24 + verge * 0.18) * (1 - frost * 0.3);
            const color = MEADOW_GREEN.clone().lerp(MEADOW_FROST, frost * 0.87).multiplyScalar(0.75 + random() * 0.43);
            grass.push({ x, y: wildernessFloorY(x, z) - 0.035, z, width, height, depth: width, yaw: random() * TAU, color });
          }
        }
        addInstances(this.wilderness, 'Meadow grass', this.grassGeometry, this.grassMaterial, grass);
      }
    }

    const rubble: GroundDetail[] = [];
    for (const road of WILDERNESS_ROADS) {
      for (let i = 0; i < road.length - 1; i++) {
        const [startX, startZ] = road[i];
        const [endX, endZ] = road[i + 1];
        const dx = endX - startX;
        const dz = endZ - startZ;
        const length = Math.hypot(dx, dz);
        const count = Math.round(length * 2.5);
        for (let j = 0; j < count; j++) {
          const t = (j + random()) / count;
          const verge = (1.95 + random() * 1.05) * (j % 2 ? 1 : -1);
          const x = startX + t * dx - verge * dz / length;
          const z = startZ + t * dz + verge * dx / length;
          if (distanceToRoad(x, z) < 1.65 || inClearing(x, z, -0.3)) continue;
          const size = 0.045 + random() * 0.15;
          const color = ROAD_STONE.clone().lerp(ROAD_FROST, frostAt(x, z)).multiplyScalar(0.74 + random() * 0.53);
          rubble.push({ x, y: wildernessFloorY(x, z) + 0.015, z, width: size, height: size * 0.45, depth: size * 0.82, yaw: random() * TAU, color });
        }
      }
    }
    addInstances(this.wilderness, 'Weathered trail shoulders', this.rubbleGeometry, this.rubbleMaterial, rubble);
  }

  update(timeSeconds: number): void {
    this.time.value = timeSeconds;
  }

  dispose(): void {
    for (const group of [this.hub, this.wilderness]) {
      group.removeFromParent();
      for (const mesh of group.children) {
        if (mesh instanceof THREE.InstancedMesh) mesh.dispose();
        else if (mesh instanceof THREE.Mesh) mesh.geometry.dispose();
      }
      group.clear();
    }
    this.grassGeometry.dispose();
    this.rubbleGeometry.dispose();
    this.leafGeometry.dispose();
    this.grassMaterial.dispose();
    this.rubbleMaterial.dispose();
    this.leafMaterial.dispose();
    this.ridgeMaterial.dispose();
  }
}
