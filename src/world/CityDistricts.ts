import * as THREE from 'three';
import type { Obstacle } from '../authoring/arena';
import { mulberry32 } from '../authoring/noise';
import { StarVortex } from '../vfx/ExplorationFx';
import { getArchitecturalMaterials } from './ArchitecturalTextures';
import { EnvironmentAssets, type EnvPlacement } from './EnvAssetKit';

export type DistrictId = 'hub_market' | 'hub_observatory' | 'hub_vault' | 'hub_outpost';

interface DistrictPoint {
  x: number;
  y: number;
  z: number;
}

export interface CityDistrictConfig {
  id: DistrictId;
  spawn: DistrictPoint;
  returnGate: DistrictPoint;
  tavern?: DistrictPoint;
  smithy?: DistrictPoint;
  alley?: DistrictPoint;
  starView?: DistrictPoint;
  temple?: DistrictPoint;
  vaultAltar?: DistrictPoint;
  outpostLookout?: DistrictPoint;
  outpostFire?: DistrictPoint;
  bounds: { playRadius: number; obstacles: readonly Obstacle[] };
  floorY(x: number, z: number): number;
}

const SPAWN = { x: 0, y: 0, z: 11.6 };
const RETURN_GATE = { x: 0, y: 0, z: 15 };
const STAND = { x: 0, y: 0, z: -5.4 };
const ALLEY = { backX: -9.5, gateX: -5.9, northZ: -10.45, southZ: -7.75, centerZ: -9.1 };

function fenceColliders(ax: number, az: number, bx: number, bz: number): Obstacle[] {
  const segments = Math.ceil(Math.hypot(bx - ax, bz - az) / 0.58);
  return Array.from({ length: segments + 1 }, (_, i) => ({
    x: THREE.MathUtils.lerp(ax, bx, i / segments),
    z: THREE.MathUtils.lerp(az, bz, i / segments),
    r: 0.22,
  }));
}

const MARKET_BOUNDS: readonly Obstacle[] = [
  { x: -10.9, z: 1.4, r: 2.72 }, { x: -9.3, z: 1.4, r: 1.42 },
  { x: 10.7, z: -3.6, r: 2.17 }, { x: 10.03, z: -3.6, r: 1.44 },
  { x: -10.5, z: -6.4, r: 2.22 }, { x: -10.9, z: -11.7, r: 1.52 },
  { x: 9.1, z: 5.6, r: 2.18 }, { x: 6.8, z: -11.0, r: 2.03 },
  { x: -3.65, z: 5.9, r: 1.12 }, { x: 4.3, z: 2.65, r: 1.15 },
  { x: -4.1, z: -4.35, r: 1.10 }, { x: 5.65, z: 7.4, r: 0.95 },
  { x: -7.7, z: 7.3, r: 0.62 }, { x: 8.5, z: -3.5, r: 0.48 },
  ...fenceColliders(ALLEY.backX, ALLEY.northZ, ALLEY.gateX, ALLEY.northZ),
  ...fenceColliders(ALLEY.backX, ALLEY.southZ, ALLEY.gateX, ALLEY.southZ),
  ...fenceColliders(ALLEY.backX, ALLEY.northZ, ALLEY.backX, ALLEY.southZ),
];
const CLOSED_MARKET_BOUNDS = {
  playRadius: 18.5,
  obstacles: [...MARKET_BOUNDS, ...fenceColliders(ALLEY.gateX, ALLEY.northZ, ALLEY.gateX, ALLEY.southZ)],
};
const OBSERVATORY_BOUNDS: readonly Obstacle[] = [
  { x: -7.5, z: -11.25, r: 2.15 }, { x: 8.7, z: -8.55, r: 2.55 },
  { x: 9.25, z: 2.8, r: 1.24 }, { x: -8.68, z: 4.1, r: 1.28 },
  { x: STAND.x, z: STAND.z, r: 0.58 }, { x: -4.5, z: -4.1, r: 0.58 },
  { x: 4.5, z: -4.1, r: 0.58 }, { x: -7.25, z: -1.75, r: 0.76 },
  { x: 7.3, z: -1.4, r: 0.76 },
];

export const CITY_DISTRICTS = {
  hub_market: {
    id: 'hub_market',
    spawn: SPAWN, returnGate: RETURN_GATE,
    tavern: { x: -7.25, y: 0, z: 1.4 }, smithy: { x: 7.35, y: 0, z: -3.6 }, alley: { x: -7.1, y: 0, z: ALLEY.centerZ },
    bounds: { playRadius: 18.5, obstacles: MARKET_BOUNDS }, floorY: (_x: number, _z: number) => 0,
  },
  hub_observatory: {
    id: 'hub_observatory',
    spawn: SPAWN, returnGate: RETURN_GATE,
    starView: { x: 0, y: 0, z: -3.2 }, temple: { x: -7.5, y: 0, z: -8.4 },
    bounds: { playRadius: 18.5, obstacles: OBSERVATORY_BOUNDS }, floorY: (_x: number, _z: number) => 0,
  },
  hub_vault: {
    id: 'hub_vault',
    spawn: SPAWN, returnGate: RETURN_GATE,
    vaultAltar: { x: 0, y: 0, z: -4.8 },
    bounds: {
      playRadius: 17.5,
      obstacles: [
        { x: 0, z: -6.8, r: 1.55 },
        { x: -6.5, z: -6.5, r: 1.1 }, { x: 6.5, z: -6.5, r: 1.1 },
        { x: -7.5, z: 2.2, r: 1.1 }, { x: 7.5, z: 2.2, r: 1.1 },
        { x: -10.5, z: -2.0, r: 2.4 }, { x: 10.5, z: -2.0, r: 2.4 },
      ],
    },
    floorY: (_x: number, _z: number) => 0,
  },
  hub_outpost: {
    id: 'hub_outpost',
    spawn: SPAWN, returnGate: RETURN_GATE,
    outpostLookout: { x: 0, y: 0, z: -6.4 },
    outpostFire: { x: -4.4, y: 0, z: 1.6 },
    bounds: {
      playRadius: 18.0,
      obstacles: [
        { x: 0, z: -8.6, r: 1.4 },
        { x: -4.4, z: 1.6, r: 0.95 },
        { x: 8.8, z: -3.4, r: 2.6 },
        { x: -9.5, z: -4.5, r: 1.6 }, { x: -8.8, z: 5.5, r: 1.5 },
        { x: 8.5, z: 5.2, r: 1.6 },
      ],
    },
    floorY: (_x: number, _z: number) => 0,
  },
} as const satisfies Readonly<Record<DistrictId, CityDistrictConfig>>;

export function getDistrict(id: DistrictId): CityDistrictConfig {
  return CITY_DISTRICTS[id];
}

interface BuildingPlacement extends EnvPlacement {
  w: number;
  h: number;
  d: number;
}

const MARKET_BUILDINGS: readonly BuildingPlacement[] = [
  { asset: 'building-west_tavern', x: -11.05, z: 1.4, yaw: Math.PI / 2, w: 6.8, h: 5.9, d: 5.8 },
  { asset: 'building-smithy_shed', x: 10.35, z: -3.6, yaw: -Math.PI / 2, w: 5.5, h: 5.1, d: 4.2 },
  { asset: 'building-west_armory_shop', x: -10.8, z: -6.4, yaw: Math.PI / 2, w: 5.4, h: 4.65, d: 5.1 },
  { asset: 'building-sw_cottage', x: -11.15, z: -11.9, yaw: Math.PI * 0.62, w: 5, h: 5.5, d: 4.4 },
  { asset: 'building-se_market_shop', x: 9.2, z: 5.6, yaw: -Math.PI / 2, w: 5.55, h: 5.6, d: 4.9 },
  { asset: 'building-east_guild_house', x: 6.95, z: -11.75, yaw: -0.45, w: 5.6, h: 5.5, d: 5.0 },
];
const SHOPS: readonly EnvPlacement[] = [
  { asset: 'village-stall-cloth', x: -3.65, z: 5.9, targetHeight: 2.50, yaw: Math.PI / 2 },
  { asset: 'village-stall-board', x: 4.3, z: 2.65, targetHeight: 2.52, yaw: -Math.PI / 2 },
  { asset: 'village-stall-cloth', x: -4.1, z: -4.35, targetHeight: 2.39, yaw: Math.PI / 2, tint: 0xbde7e0 },
  { asset: 'village-wagon', x: 5.65, z: 7.4, targetHeight: 0.97, yaw: -0.25 },
  { asset: 'village-crate', x: -4.55, z: 6.80, targetHeight: 0.58, yaw: 0.36 },
  { asset: 'village-crate', x: 4.71, z: 2.14, targetHeight: 0.55, yaw: 0.53 },
  { asset: 'village-barrel', x: -7.7, z: 7.3, targetHeight: 0.81, yaw: 0.3 },
  { asset: 'village-barrel', x: -8.82, z: -9.22, targetHeight: 0.79, yaw: 0.93 },
  { asset: 'smithy-anvil', x: 8.5, z: -3.5, targetHeight: 0.86, yaw: -0.24 },
  { asset: 'village-bench', x: -9.22, z: 2.75, targetHeight: 0.65, yaw: Math.PI / 2 },
  { asset: 'shrub-flowers', x: -8.68, z: -3.05, targetHeight: 0.82, yaw: 0.4 },
  { asset: 'shrub-verge', x: 7.38, z: 8.75, targetHeight: 0.83, yaw: 0.93 },
];
const OBSERVATORY_BUILDINGS: readonly BuildingPlacement[] = [
  { asset: 'building-ne_archive', x: -7.5, z: -11.25, yaw: 0.36, w: 6.0, h: 6.35, d: 5.8 },
  { asset: 'building-nw_manor', x: 8.8, z: -9.1, yaw: -0.38, w: 6.5, h: 5.9, d: 5.8 },
];
const TERRACE: readonly EnvPlacement[] = [
  { asset: 'castle-arch', x: -7.5, z: -8.85, targetHeight: 2.93, yaw: 0.21 },
  { asset: 'castle-pillar', x: -4.5, z: -4.1, targetHeight: 2.08, yaw: 0.28 },
  { asset: 'castle-pillar', x: 4.5, z: -4.1, targetHeight: 2.08, yaw: -0.21 },
  { asset: 'village-bench', x: -7.25, z: -1.75, targetHeight: 0.67, yaw: Math.PI / 2 },
  { asset: 'village-bench', x: 7.3, z: -1.4, targetHeight: 0.66, yaw: -Math.PI / 2 },
  { asset: 'shrub-flowers', x: 5.8, z: -5.45, targetHeight: 0.81, yaw: 0.8 },
  { asset: 'shrub-flowers', x: -5.8, z: -5.52, targetHeight: 0.81, yaw: 0.8 },
  { asset: 'oak-canopy', x: -8.68, z: 4.1, targetHeight: 4.75, yaw: 0.62 },
  { asset: 'oak-spread', x: 9.25, z: 2.8, targetHeight: 4.6, yaw: 0.22 },
  { asset: 'castle-pillar', x: -4.1, z: -12.45, targetHeight: 2.65 },
  { asset: 'castle-pillar', x: 4.1, z: -12.45, targetHeight: 2.65 },
];

interface DistrictView {
  root: THREE.Group;
  gate: StarVortex;
  windows: Set<THREE.MeshStandardMaterial>;
  lanterns: THREE.PointLight[];
}

export class CityDistricts {
  readonly group = new THREE.Group();
  private readonly assets = new EnvironmentAssets();
  private readonly views: Record<DistrictId, DistrictView>;
  private readonly armillary = new THREE.Group();
  private readonly vaultCore = new THREE.Group();
  private readonly outpostCrystal = new THREE.Group();
  private readonly blueGlass = new THREE.MeshBasicMaterial({ color: 0x6ba5b3 });
  private readonly brass = new THREE.MeshStandardMaterial({
    color: 0x9a7546, roughness: 0.43, metalness: 0.7, emissive: 0x96521f, emissiveIntensity: 0.03,
  });
  private readonly inlay = new THREE.MeshStandardMaterial({
    color: 0x5d8b9b, roughness: 0.55, metalness: 0.23, emissive: 0x3b86aa, emissiveIntensity: 0.02,
  });
  private readonly cloth = new THREE.MeshStandardMaterial({ color: 0x6a3735, roughness: 0.82, side: THREE.DoubleSide });
  private readonly blueCloth = new THREE.MeshStandardMaterial({ color: 0x324c76, roughness: 0.82, side: THREE.DoubleSide });
  private readonly amberCloth = new THREE.MeshStandardMaterial({ color: 0x8d633e, roughness: 0.82, side: THREE.DoubleSide });
  private readonly grassMaterial = new THREE.MeshLambertMaterial({ side: THREE.DoubleSide });
  private readonly soilMaterial = new THREE.MeshStandardMaterial({ color: 0x3c382e, roughness: 1 });
  private readonly ownedTextures: THREE.Texture[] = [];
  private readonly ownedMaterials: THREE.Material[] = [];
  private readonly flags: THREE.Mesh[] = [];
  private readonly alleyGateLeaves: THREE.Group[] = [];
  private active: DistrictId | null = null;
  private nightAccess = false;
  private nightAmount = 0;
  private disposed = false;

  constructor() {
    this.group.name = 'Dawnstar separate districts';
    this.ownedMaterials.push(this.blueGlass, this.brass, this.inlay, this.cloth, this.blueCloth, this.amberCloth, this.grassMaterial, this.soilMaterial);
    this.views = {
      hub_market: this.createArea('Market lanes', 0x988079, 0xf69349),
      hub_observatory: this.createArea('Observatory terrace', 0x818da2, 0x63b4ee),
      hub_vault: this.createArea('Astral Vault', 0x3a2e52, 0xb87dff),
      hub_outpost: this.createArea('Frostwind Outpost', 0x8faac2, 0x7ad4ff),
    };
    this.addBuildings(this.views.hub_market, MARKET_BUILDINGS);
    void this.assets.populate(this.views.hub_market.root, SHOPS);
    this.addBuildings(this.views.hub_observatory, OBSERVATORY_BUILDINGS);
    void this.assets.populate(this.views.hub_observatory.root, TERRACE);
    this.makeMarket(this.views.hub_market);
    this.makeObservatory(this.views.hub_observatory);
    this.makeVault(this.views.hub_vault);
    this.makeOutpost(this.views.hub_outpost);
    this.setArea(null);
  }

  private createArea(name: string, pavingTint: number, gateColor: number): DistrictView {
    const root = new THREE.Group();
    root.name = name;
    this.group.add(root);

    const paving = getArchitecturalMaterials().stone.clone();
    paving.color.setHex(pavingTint);
    const texture = paving.map?.clone();
    if (texture) {
      texture.repeat.set(12, 12);
      texture.needsUpdate = true;
      paving.map = texture;
      this.ownedTextures.push(texture);
    }
    this.ownedMaterials.push(paving);
    const floor = new THREE.Mesh(new THREE.PlaneGeometry(57, 57).rotateX(-Math.PI / 2), paving);
    floor.name = `${name} paving`;
    floor.position.y = -0.022;
    floor.receiveShadow = true;
    root.add(floor);

    const gate = new StarVortex(1.34, gateColor, 0.86);
    gate.mesh.name = `${name} return gate`;
    gate.mesh.position.set(RETURN_GATE.x, 1.58, RETURN_GATE.z + 0.25);
    root.add(gate.mesh);
    void this.assets.populate(root, [
      { asset: 'castle-arch', x: RETURN_GATE.x, z: RETURN_GATE.z + 0.38, targetHeight: 3.55, yaw: Math.PI },
      { asset: 'castle-pillar', x: -2.14, z: RETURN_GATE.z + 0.3, targetHeight: 2.86 },
      { asset: 'castle-pillar', x: 2.14, z: RETURN_GATE.z + 0.3, targetHeight: 2.86 },
      { asset: 'oak-spread', x: -16.8, z: 12.7, targetHeight: 5.2, castShadow: false },
      { asset: 'oak-canopy', x: 16.8, z: 13.8, targetHeight: 5.5, castShadow: false },
      { asset: 'oak-spread', x: -15.6, z: -13, targetHeight: 4.6, castShadow: false },
      { asset: 'oak-canopy', x: 14.4, z: -13.4, targetHeight: 4.9, castShadow: false },
      { asset: 'boulder-slab', x: -4.8, z: -20.9, targetHeight: 4.1, castShadow: false },
      { asset: 'boulder-slab', x: 5.3, z: -21, targetHeight: 3.7, castShadow: false },
    ]);
    return { root, gate, windows: new Set(), lanterns: [] };
  }

  private addBuildings(view: DistrictView, placements: readonly BuildingPlacement[]): void {
    for (const placement of placements) {
      void this.assets.fitted(placement.asset, placement).then((building) => {
        if (!building || this.disposed) return;
        building.position.set(placement.x, placement.y ?? 0, placement.z);
        building.rotation.y = placement.yaw ?? 0;
        building.traverse((object) => {
          if (!(object instanceof THREE.Mesh)) return;
          for (const material of [object.material].flat()) {
            if (!(material instanceof THREE.MeshStandardMaterial) || !/WindowGlass/i.test(material.name)) continue;
            view.windows.add(material);
            material.emissiveIntensity = 0.08 + this.nightAmount * 2.5;
          }
        });
        view.root.add(building);
      });
    }
  }

  private addLight(view: DistrictView, x: number, z: number, color: number, y = 2.7): void {
    const point = new THREE.PointLight(color, 0, 7, 2);
    point.position.set(x, y, z);
    point.visible = false;
    view.lanterns.push(point);
    view.root.add(point);
  }

  private makeMarket(view: DistrictView): void {
    this.addGrassBeds(view.root, [[-13.75, 7.55], [12.9, 4.95], [9.5, 10.15]], 504);
    const flagShape = new THREE.Shape().moveTo(-0.29, 0).lineTo(0.29, 0).lineTo(0, -0.53).closePath();
    const flagGeometry = new THREE.ShapeGeometry(flagShape);
    const colors = [this.cloth, this.blueCloth, this.amberCloth];
    for (const [z, width] of [[4.8, 12.0], [-3, 13.6], [-8.15, 10.4]]) {
      const points: THREE.Vector3[] = [];
      for (let i = 0; i < 12; i++) {
        const portion = i / 11;
        const position = new THREE.Vector3((portion - 0.5) * width, 3.85 + (portion - 0.5) ** 2 * 2.2, z);
        points.push(position);
        if (i === 0 || i === 11) continue;
        const flag = new THREE.Mesh(flagGeometry, colors[i % colors.length]);
        flag.position.copy(position);
        view.root.add(flag);
        this.flags.push(flag);
      }
      const cord = new THREE.Line(new THREE.BufferGeometry().setFromPoints(points), new THREE.LineBasicMaterial({ color: 0x866a4e }));
      this.ownedMaterials.push(cord.material);
      view.root.add(cord);
    }
    this.addTavernSign(view);
    this.addAlleyGate(view.root);
    this.addLight(view, -7.7, 1.4, 0xffa85a);
    this.addLight(view, 7.3, -3.35, 0xff9045);
  }

  private makeObservatory(view: DistrictView): void {
    const stone = getArchitecturalMaterials().stone;
    this.addGrassBeds(view.root, [[-9.7, 5.5], [9.35, 4.35], [-5.85, -5.4], [5.85, -5.4], [5.2, -13.9]], 805);
    const base = new THREE.Mesh(new THREE.LatheGeometry([
      new THREE.Vector2(0.36, 0), new THREE.Vector2(0.57, 0.06), new THREE.Vector2(0.57, 0.14),
      new THREE.Vector2(0.35, 0.22), new THREE.Vector2(0.26, 0.62), new THREE.Vector2(0.34, 0.71),
      new THREE.Vector2(0.34, 0.79), new THREE.Vector2(0, 0.79),
    ], 24), stone);
    base.position.set(STAND.x, 0, STAND.z);
    base.castShadow = true;
    base.receiveShadow = true;
    view.root.add(base);

    this.armillary.name = 'Brass star-tracking armillary';
    this.armillary.position.set(STAND.x, 1.58, STAND.z);
    view.root.add(this.armillary);
    for (const [radius, pitch, roll] of [[0.81, 0.2, 0.18], [0.70, 1.45, 0.75], [0.63, 0.65, -0.85]]) {
      const ring = new THREE.Mesh(new THREE.TorusGeometry(radius, 0.034, 8, 48), this.brass);
      ring.rotation.set(pitch, 0, roll);
      ring.castShadow = true;
      this.armillary.add(ring);
    }
    this.armillary.add(new THREE.Mesh(new THREE.IcosahedronGeometry(0.19, 1), this.blueGlass));

    const chart = new THREE.Group();
    chart.name = 'Inlaid court star chart';
    chart.position.set(0, 0.008, -3.2);
    view.root.add(chart);
    for (const radius of [1.5, 2.55, 3.9]) {
      const ring = new THREE.Mesh(new THREE.RingGeometry(radius, radius + 0.028, 64).rotateX(-Math.PI / 2), this.inlay);
      chart.add(ring);
    }
    const stars = [[-2.06, 1.3], [-1.05, 0.25], [-0.37, -0.91], [0.38, -0.25], [0.86, 0.85], [1.32, 0.71], [2.26, 1.12]];
    const starGeometry = new THREE.CircleGeometry(0.10, 12).rotateX(-Math.PI / 2);
    for (let i = 0; i < stars.length; i++) {
      const [x, z] = stars[i];
      const star = new THREE.Mesh(starGeometry, this.inlay);
      star.position.set(x, 0, z);
      chart.add(star);
      if (i === 0) continue;
      const [px, pz] = stars[i - 1];
      const length = Math.hypot(x - px, z - pz);
      const trace = new THREE.Mesh(new THREE.PlaneGeometry(0.031, length).rotateX(-Math.PI / 2), this.inlay);
      trace.position.set((x + px) / 2, 0.001, (z + pz) / 2);
      trace.rotation.y = Math.atan2(x - px, z - pz);
      chart.add(trace);
    }
    this.addLight(view, -7.5, -8.55, 0xffc186, 2.8);
    this.addLight(view, 0, -5.4, 0x69b5ec, 1.8);
  }

  private addTavernSign(view: DistrictView): void {
    const canvas = document.createElement('canvas');
    canvas.width = 256;
    canvas.height = 112;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;
    ctx.fillStyle = '#332226';
    ctx.fillRect(0, 0, canvas.width, canvas.height);
    ctx.strokeStyle = '#b48750';
    ctx.lineWidth = 5;
    ctx.strokeRect(13, 13, 230, 86);
    ctx.fillStyle = '#e1bf76';
    ctx.font = 'bold 36px serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText('晨星酒馆', 128, 57, 204);

    const texture = new THREE.CanvasTexture(canvas);
    texture.colorSpace = THREE.SRGBColorSpace;
    const signMatter = new THREE.MeshStandardMaterial({
      map: texture, emissiveMap: texture, emissive: 0xffffff, emissiveIntensity: 0.08,
      metalness: 0, roughness: 0.8,
    });
    this.ownedTextures.push(texture);
    this.ownedMaterials.push(signMatter);
    view.windows.add(signMatter);
    const sign = new THREE.Mesh(new THREE.BoxGeometry(1.12, 0.48, 0.09), signMatter);
    sign.name = '晨星酒馆招牌';
    sign.position.set(-7.80, 2.60, 2.65);
    sign.rotation.y = -0.20;
    sign.castShadow = true;
    view.root.add(sign);
  }

  private addAlleyGate(root: THREE.Group): void {
    const { iron, stone } = getArchitecturalMaterials();
    const gate = new THREE.Group();
    gate.name = 'Market alley gate';
    root.add(gate);

    const bars = new THREE.CylinderGeometry(0.027, 0.027, 1, 7);
    const tips = new THREE.ConeGeometry(0.064, 0.17, 6);
    const rails = new THREE.BoxGeometry(0.09, 0.07, 1);
    const post = new THREE.CylinderGeometry(0.12, 0.15, 2.05, 8);
    const cap = new THREE.IcosahedronGeometry(0.16, 0);
    const curb = new THREE.BoxGeometry(0.24, 0.28, 1);
    const addPart = (parent: THREE.Group, geometry: THREE.BufferGeometry, material: THREE.Material, x: number, y: number, z: number): THREE.Mesh => {
      const mesh = new THREE.Mesh(geometry, material);
      mesh.position.set(x, y, z);
      mesh.castShadow = true;
      mesh.receiveShadow = true;
      parent.add(mesh);
      return mesh;
    };
    const addRail = (parent: THREE.Group, length: number, count: number, rise: number): void => {
      for (const y of [0.34, rise - 0.26]) addPart(parent, rails, iron, 0, y, length / 2).scale.z = length;
      for (let i = 0; i < count; i++) {
        const z = length * (i + 0.5) / count;
        const height = rise + 0.08 * Math.sin(Math.PI * (i + 0.5) / count);
        addPart(parent, bars, iron, 0, height / 2 + 0.04, z).scale.y = height;
        addPart(parent, tips, iron, 0, height + 0.10, z);
      }
    };

    for (const z of [ALLEY.northZ, ALLEY.southZ]) {
      for (const x of [ALLEY.backX, ALLEY.gateX]) {
        addPart(gate, post, iron, x, 1.025, z);
        addPart(gate, cap, iron, x, 2.10, z);
      }
      const side = new THREE.Group();
      side.position.set(ALLEY.gateX, 0, z);
      side.rotation.y = -Math.PI / 2;
      gate.add(side);
      const sideLength = ALLEY.gateX - ALLEY.backX;
      addPart(side, curb, stone, 0, 0.14, sideLength / 2).scale.z = sideLength;
      addRail(side, sideLength, 10, 1.64);

      const leaf = new THREE.Group();
      leaf.position.set(ALLEY.gateX, 0, z);
      gate.add(leaf);
      addRail(leaf, (ALLEY.southZ - ALLEY.northZ) * 0.5 - 0.035, 5, 1.87);
      this.alleyGateLeaves.push(leaf);
    }

    const rear = new THREE.Group();
    rear.position.set(ALLEY.backX, 0, ALLEY.northZ);
    gate.add(rear);
    addPart(rear, curb, stone, 0, 0.14, (ALLEY.southZ - ALLEY.northZ) / 2).scale.z = ALLEY.southZ - ALLEY.northZ;
    addRail(rear, ALLEY.southZ - ALLEY.northZ, 8, 1.64);
    this.updateAlleyGate(false);
  }

  private updateAlleyGate(open: boolean): void {
    const [north, south] = this.alleyGateLeaves;
    north.rotation.y = open ? -Math.PI / 2 : 0;
    south.rotation.y = open ? -Math.PI / 2 : Math.PI;
  }

  setNightAccess(enabled: boolean): void {
    if (this.nightAccess === enabled) return;
    this.nightAccess = enabled;
    this.updateAlleyGate(enabled);
  }

  boundsFor(id: DistrictId, playerPos?: Pick<THREE.Vector3, 'x' | 'z'>): CityDistrictConfig['bounds'] {
    if (id !== 'hub_market') return CITY_DISTRICTS[id].bounds;
    const leavingAfterDawn = Boolean(playerPos && playerPos.x > ALLEY.backX && playerPos.x < ALLEY.gateX + 0.34
      && playerPos.z > ALLEY.northZ && playerPos.z < ALLEY.southZ);
    const open = this.nightAccess || leavingAfterDawn;
    this.updateAlleyGate(open);
    return open ? CITY_DISTRICTS.hub_market.bounds : CLOSED_MARKET_BOUNDS;
  }

  private addGrassBeds(root: THREE.Group, centers: readonly (readonly [number, number])[], seed: number): void {
    const soilGeometry = new THREE.CircleGeometry(1, 20).rotateX(-Math.PI / 2);
    for (const [x, z] of centers) {
      const bed = new THREE.Mesh(soilGeometry, this.soilMaterial);
      bed.position.set(x, -0.012, z);
      bed.scale.set(1.55, 1, 0.94);
      bed.receiveShadow = true;
      root.add(bed);
    }
    const geometry = new THREE.BufferGeometry();
    geometry.setAttribute('position', new THREE.Float32BufferAttribute([
      -0.081, 0, 0, 0.081, 0, 0, 0.13, 0.31, 0.04,
      0, 0, -0.07, 0, 0, 0.07, -0.09, 0.26, -0.12,
      -0.06, 0, 0.02, 0.07, 0, -0.07, -0.12, 0.19, 0.07,
    ], 3));
    geometry.computeVertexNormals();
    const countPerBed = 23;
    const grass = new THREE.InstancedMesh(geometry, this.grassMaterial, centers.length * countPerBed);
    grass.name = 'Planting bed grasses';
    grass.receiveShadow = true;
    const random = mulberry32(seed);
    const dummy = new THREE.Object3D();
    const base = new THREE.Color(0x49613f);
    for (let i = 0; i < grass.count; i++) {
      const [x, z] = centers[Math.floor(i / countPerBed)];
      const angle = random() * Math.PI * 2;
      const radius = Math.sqrt(random());
      dummy.position.set(x + Math.cos(angle) * radius * 1.38, -0.02, z + Math.sin(angle) * radius * 0.78);
      dummy.rotation.y = random() * Math.PI * 2;
      dummy.scale.setScalar(0.57 + random() * 0.81);
      dummy.updateMatrix();
      grass.setMatrixAt(i, dummy.matrix);
      grass.setColorAt(i, base.clone().multiplyScalar(0.78 + random() * 0.42));
    }
    root.add(grass);
  }

  private makeVault(view: DistrictView): void {
    this.addBuildings(view, [
      { asset: 'building-ne_archive', x: -10.8, z: -2.2, yaw: Math.PI / 2, w: 5.8, h: 6.2, d: 5.4 },
      { asset: 'building-ne_archive', x: 10.8, z: -2.2, yaw: -Math.PI / 2, w: 5.8, h: 6.2, d: 5.4 },
    ]);
    void this.assets.populate(view.root, [
      { asset: 'castle-arch', x: 0, z: -11.5, targetHeight: 5.6, tint: 0x7c62a8 },
      { asset: 'castle-pillar', x: -6.5, z: -6.5, targetHeight: 4.2, tint: 0x7c62a8 },
      { asset: 'castle-pillar', x: 6.5, z: -6.5, targetHeight: 4.2, tint: 0x7c62a8 },
      { asset: 'castle-pillar', x: -7.5, z: 2.2, targetHeight: 3.8, tint: 0x7c62a8 },
      { asset: 'castle-pillar', x: 7.5, z: 2.2, targetHeight: 3.8, tint: 0x7c62a8 },
      { asset: 'dungeon-chest', x: -3.2, z: -7.6, targetHeight: 1.05, yaw: 0.35 },
      { asset: 'dungeon-chest', x: 3.2, z: -7.6, targetHeight: 1.05, yaw: -0.35 },
      { asset: 'village-crate', x: -6.2, z: 5.5, targetHeight: 0.72, yaw: 0.4 },
    ]);
    const runeMat = new THREE.MeshBasicMaterial({ color: 0xb87dff, transparent: true, opacity: 0.55, side: THREE.DoubleSide });
    const coreMat = new THREE.MeshBasicMaterial({ color: 0xffda66 });
    this.ownedMaterials.push(runeMat, coreMat);
    for (const r of [2.1, 3.8, 6.2]) {
      const ring = new THREE.Mesh(new THREE.RingGeometry(r, r + 0.08, 48).rotateX(-Math.PI / 2), runeMat);
      ring.position.set(0, 0.02, -6.8);
      view.root.add(ring);
    }
    this.vaultCore.position.set(0, 2.4, -6.8);
    const outer = new THREE.Mesh(new THREE.TorusGeometry(1.45, 0.09, 8, 32), this.brass);
    const inner = new THREE.Mesh(new THREE.TorusGeometry(0.95, 0.07, 8, 24), runeMat);
    const gem = new THREE.Mesh(new THREE.OctahedronGeometry(0.45, 0), coreMat);
    this.vaultCore.add(outer, inner, gem);
    view.root.add(this.vaultCore);
    const light = new THREE.PointLight(0xb87dff, 14, 22, 1.6);
    light.position.set(0, 4.2, -6.8);
    view.root.add(light);
  }

  private makeOutpost(view: DistrictView): void {
    this.addBuildings(view, [
      { asset: 'building-east_barracks', x: 9.2, z: -3.6, yaw: -Math.PI / 2, w: 6.2, h: 5.8, d: 5.2 },
    ]);
    void this.assets.populate(view.root, [
      { asset: 'castle-arch', x: 0, z: -12.2, targetHeight: 5.0, tint: 0xb8dcff },
      { asset: 'pine-highland', x: -9.5, z: -4.5, targetHeight: 6.2, tint: 0xbde4ff },
      { asset: 'pine-slender', x: -8.8, z: 5.5, targetHeight: 5.4, tint: 0xcceeff },
      { asset: 'pine-highland', x: 8.5, z: 5.2, targetHeight: 5.8, tint: 0xbde4ff },
      { asset: 'pine-slender', x: -4.8, z: -11.4, targetHeight: 5.2, tint: 0xcceeff },
      { asset: 'pine-highland', x: 5.6, z: -11.2, targetHeight: 5.6, tint: 0xbde4ff },
      { asset: 'village-bonfire', x: -4.4, z: 1.6, targetHeight: 1.15 },
      { asset: 'village-wagon', x: 4.5, z: 4.4, targetHeight: 1.05, yaw: -0.4 },
      { asset: 'village-barrel', x: 6.2, z: 1.2, targetHeight: 0.82 },
      { asset: 'village-crate', x: 5.5, z: 0.4, targetHeight: 0.65, yaw: 0.3 },
      { asset: 'village-bench', x: -2.4, z: 2.2, targetHeight: 0.68, yaw: -0.8 },
    ]);
    const iceMat = new THREE.MeshPhysicalMaterial({
      color: 0x8be2ff, emissive: 0x2268a8, emissiveIntensity: 0.48, roughness: 0.15, transparent: true, opacity: 0.88,
    });
    this.ownedMaterials.push(iceMat);
    this.outpostCrystal.position.set(0, 2.2, -8.6);
    const spire = new THREE.Mesh(new THREE.OctahedronGeometry(0.9, 0), iceMat);
    spire.scale.set(0.65, 2.2, 0.65);
    this.outpostCrystal.add(spire);
    view.root.add(this.outpostCrystal);
    const fireLight = new THREE.PointLight(0xff8c3a, 12, 16, 1.8);
    fireLight.position.set(-4.4, 1.8, 1.6);
    const frostLight = new THREE.PointLight(0x78d2ff, 11, 18, 1.7);
    frostLight.position.set(0, 3.8, -8.6);
    view.root.add(fireLight, frostLight);
  }

  setArea(id: DistrictId | null): void {
    this.active = id;
    this.group.visible = id !== null;
    this.views.hub_market.root.visible = id === 'hub_market';
    this.views.hub_observatory.root.visible = id === 'hub_observatory';
    this.views.hub_vault.root.visible = id === 'hub_vault';
    this.views.hub_outpost.root.visible = id === 'hub_outpost';
  }

  update(time: number, nightAmount = 0): void {
    const active = this.active;
    if (!active) return;
    const view = this.views[active];
    this.nightAmount = THREE.MathUtils.clamp(nightAmount, 0, 1);
    view.gate.update(time);
    for (const material of view.windows) material.emissiveIntensity = 0.08 + this.nightAmount * 2.5;
    for (const light of view.lanterns) {
      light.visible = this.nightAmount > 0.03;
      light.intensity = this.nightAmount * 13;
    }
    if (active === 'hub_market') {
      for (let i = 0; i < this.flags.length; i++) this.flags[i].rotation.x = 0.23 + Math.sin(time * 1.9 + i * 0.52) * 0.24;
    } else if (active === 'hub_observatory') {
      this.armillary.rotation.y = time * 0.14;
      this.brass.emissiveIntensity = 0.03 + this.nightAmount * 0.28;
      this.inlay.emissiveIntensity = 0.03 + this.nightAmount * 0.82;
      this.blueGlass.color.setRGB(0.19 + this.nightAmount * 0.22, 0.39 + this.nightAmount * 0.63, 0.55 + this.nightAmount * 0.98);
    } else if (active === 'hub_vault') {
      this.vaultCore.rotation.y = time * 0.65;
      this.vaultCore.position.y = 2.4 + Math.sin(time * 2.2) * 0.22;
    } else if (active === 'hub_outpost') {
      this.outpostCrystal.rotation.y = time * 0.5;
      this.outpostCrystal.position.y = 2.2 + Math.sin(time * 1.8) * 0.18;
    }
  }

  dispose(): void {
    if (this.disposed) return;
    this.disposed = true;
    this.assets.dispose();
    this.group.removeFromParent();
    const geometries = new Set<THREE.BufferGeometry>();
    this.group.traverse((object) => {
      if (object instanceof THREE.InstancedMesh) object.dispose();
      if (object instanceof THREE.Mesh || object instanceof THREE.Line) geometries.add(object.geometry);
    });
    for (const geometry of geometries) geometry.dispose();
    for (const texture of this.ownedTextures) texture.dispose();
    for (const material of this.ownedMaterials) material.dispose();
    for (const view of Object.values(this.views)) view.gate.mesh.material.dispose();
    this.group.clear();
  }
}
