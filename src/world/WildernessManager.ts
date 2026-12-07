// Border Wilderness & Ancient Road (边境荒野 · 自由探索区):
// - 80m x 80m explorable wilderness synced with Antigravity's public/models/wilderness.dio & wildernessLayout.ts
// - Central Shattered-Star Ruin Plaza (0, 0, -4) with glowing rune circle & levitating crystal shards
// - Traveler's Campfire (-12, 0, 12) with stacked firewood logs, layered flame, lantern post & bedroll
// - 4 Articulated 3D Patrolling Enemy Squads (明雷巡逻怪) with armor, capes, glowing weapons & aggro rings
// - 3 Ornate 3D Iron-Banded Treasure Chests with golden light beams & smooth lid-open animation
// - NE Secret Cave Astral Rift (22, 0, -18) with orbiting rune stones & swirling violet vortex
// - Southern fireflies and snowfall on the northern road

import * as THREE from 'three';
import { WILDERNESS_LANDMARKS, WILDERNESS_ROCKS, WILDERNESS_TREES, wildernessFloorY } from '../authoring/wildernessLayout';
import { EnvironmentAssets, type EnvPlacement } from './EnvAssetKit';
import { tryLoadHdGlbActor, type HdGlbActor } from './HdGlbActor';
import type { ChapterEncounter } from '../tactics/TacticsTypes';
import { ExplorationParticles, StarVortex } from '../vfx/ExplorationFx';

function palColor(hex: string): THREE.Color {
  const c = new THREE.Color(hex);
  c.r = Math.pow(c.r, 2.2);
  c.g = Math.pow(c.g, 2.2);
  c.b = Math.pow(c.b, 2.2);
  return c;
}

export interface WildernessChest {
  id: string;
  label: string;
  itemId: string;
  pos: THREE.Vector3;
  opened: boolean;
  lid: THREE.Group;
  beacon: THREE.Mesh;
  beam: THREE.Mesh;
}

export interface WildernessPatrol {
  id: string;
  name: string;
  anchor: THREE.Vector3;
  pos: THREE.Vector3;
  patrolRadius: number;
  angle: number;
  speed: number;
  defeated: boolean;
  root: THREE.Group;
  weapon: THREE.Mesh;
  actor?: HdGlbActor;
  aggroRing: THREE.Mesh;
  encounter: ChapterEncounter;
}

export const WILDERNESS_FALLBACK_RADIUS = 38;

export const WILDERNESS_SPOTS = {
  playerSpawn: new THREE.Vector3(WILDERNESS_LANDMARKS.playerSpawn.x, WILDERNESS_LANDMARKS.playerSpawn.y, WILDERNESS_LANDMARKS.playerSpawn.z),
  returnGatePos: new THREE.Vector3(0, 0, 34.5),
  campPos: new THREE.Vector3(WILDERNESS_LANDMARKS.campPos.x, WILDERNESS_LANDMARKS.campPos.y, WILDERNESS_LANDMARKS.campPos.z),
  ruinPlazaPos: new THREE.Vector3(WILDERNESS_LANDMARKS.ruinPlazaPos.x, WILDERNESS_LANDMARKS.ruinPlazaPos.y, WILDERNESS_LANDMARKS.ruinPlazaPos.z),
  secretCavePos: new THREE.Vector3(WILDERNESS_LANDMARKS.secretCavePos.x, WILDERNESS_LANDMARKS.secretCavePos.y, WILDERNESS_LANDMARKS.secretCavePos.z),
};

export class WildernessManager {
  readonly group = new THREE.Group();
  readonly fallbackGround: THREE.Group;
  readonly chests: WildernessChest[] = [];
  readonly patrols: WildernessPatrol[] = [];

  private readonly assets = new EnvironmentAssets();
  private disposed = false;
  private readonly campFlameOuter: THREE.Mesh;
  private readonly campFlameInner: THREE.Mesh;
  private readonly campLight = new THREE.PointLight(0xff8e48, 15, 7, 2);
  private readonly campSparks = new ExplorationParticles('sparks');
  private readonly snow = new ExplorationParticles('snow', wildernessFloorY);
  private readonly fireflies = new ExplorationParticles('fireflies', wildernessFloorY);
  private readonly caveRingOuter: THREE.Mesh;
  private readonly caveRingInner: THREE.Mesh;
  private readonly caveVortex = new StarVortex(1.52, 0xa56bff, 1.15);
  private readonly returnRing: THREE.Mesh;
  private readonly ruinShards: THREE.Mesh[] = [];
  private readonly ruinRuneRing: THREE.Mesh;
  private patrolCooldown = 0;

  constructor() {
    this.group.visible = false;

    const stoneMat = new THREE.MeshStandardMaterial({ color: 0x545b6e, roughness: 0.85, metalness: 0.1 });
    const woodMat = new THREE.MeshStandardMaterial({ color: 0x6b4528, roughness: 0.85 });
    const goldMat = new THREE.MeshStandardMaterial({ color: 0xebb944, roughness: 0.35, metalness: 0.72 });
    const ironMat = new THREE.MeshStandardMaterial({ color: 0x2a2d38, roughness: 0.5, metalness: 0.65 });

    // Fallback ground plane (hidden automatically when public/models/wilderness.dio is loaded!)
    this.fallbackGround = new THREE.Group();
    const disk = new THREE.Mesh(
      new THREE.CylinderGeometry(44, 46, 0.8, 32),
      new THREE.MeshStandardMaterial({ color: palColor('#2e4526'), roughness: 0.94, metalness: 0.02 }),
    );
    disk.position.y = -0.4;
    this.fallbackGround.add(disk);
    this.group.add(this.fallbackGround);

    // 1. Traveler's Campfire (-12, 0, 12): Stone Ring + Stacked Firewood + Layered Flame + Lantern Post
    const campGroup = new THREE.Group();
    campGroup.position.copy(WILDERNESS_SPOTS.campPos);
    const firewood = new THREE.Group();
    for (let i = 0; i < 8; i++) {
      const a = (i / 8) * Math.PI * 2;
      const st = new THREE.Mesh(new THREE.DodecahedronGeometry(0.28, 0), stoneMat);
      st.position.set(Math.cos(a) * 1.05, 0.16, Math.sin(a) * 1.05);
      st.scale.set(1.1, 0.75, 0.9);
      firewood.add(st);
    }
    for (let i = 0; i < 3; i++) {
      const log = new THREE.Mesh(new THREE.CylinderGeometry(0.11, 0.12, 1.35, 6), woodMat);
      log.rotation.z = Math.PI / 2 - 0.18;
      log.rotation.y = (i / 3) * Math.PI;
      log.position.y = 0.22;
      firewood.add(log);
    }
    campGroup.add(firewood);
    this.fitProp(campGroup, 'village-bonfire', { w: 2.25, h: 0.55, d: 2.25 }, [firewood]);
    this.campFlameOuter = new THREE.Mesh(
      new THREE.OctahedronGeometry(0.46, 0),
      new THREE.MeshStandardMaterial({ color: palColor('#ff6e24'), emissive: palColor('#ff6e24'), emissiveIntensity: 1.4, roughness: 0.45 }),
    );
    this.campFlameOuter.position.y = 0.72;
    this.campFlameInner = new THREE.Mesh(
      new THREE.OctahedronGeometry(0.26, 0),
      new THREE.MeshStandardMaterial({ color: palColor('#ffe36e'), emissive: palColor('#ffe36e'), emissiveIntensity: 1.6, roughness: 0.4 }),
    );
    this.campFlameInner.position.y = 0.68;
    this.campLight.position.y = 0.85;
    // Traveler's hanging lantern post beside campfire
    const lPost = new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.08, 2.6, 6), woodMat);
    lPost.position.set(1.9, 1.3, -1.2);
    const lArm = new THREE.Mesh(new THREE.BoxGeometry(0.75, 0.08, 0.08), woodMat);
    lArm.position.set(1.55, 2.48, -1.2);
    const lLamp = new THREE.Mesh(new THREE.OctahedronGeometry(0.2, 0), new THREE.MeshBasicMaterial({ color: palColor('#ffd86b') }));
    lLamp.position.set(1.22, 2.2, -1.2);
    campGroup.add(this.campFlameOuter, this.campFlameInner, this.campLight, this.campSparks.points, lPost, lArm, lLamp);
    this.group.add(campGroup);

    // 2. Central Shattered-Star Ruin Plaza (0, 0, -4): Glowing Starlight Rune Circle + Levitating Crystal Shards!
    const ruinGroup = new THREE.Group();
    ruinGroup.position.copy(WILDERNESS_SPOTS.ruinPlazaPos);
    this.ruinRuneRing = new THREE.Mesh(
      new THREE.RingGeometry(3.2, 3.65, 32),
      new THREE.MeshBasicMaterial({ color: palColor('#7ce4ff'), transparent: true, opacity: 0.45, side: THREE.DoubleSide }),
    );
    this.ruinRuneRing.rotation.x = -Math.PI / 2;
    this.ruinRuneRing.position.y = 0.06;
    const innerRuinRing = new THREE.Mesh(
      new THREE.RingGeometry(1.5, 1.72, 24),
      new THREE.MeshBasicMaterial({ color: palColor('#ecc453'), transparent: true, opacity: 0.55, side: THREE.DoubleSide }),
    );
    innerRuinRing.rotation.x = -Math.PI / 2;
    innerRuinRing.position.y = 0.07;
    ruinGroup.add(this.ruinRuneRing, innerRuinRing);

    const shardMat = new THREE.MeshStandardMaterial({
      color: 0x3b2a5c,
      emissive: 0x5c33a8,
      emissiveIntensity: 0.65,
      roughness: 0.3,
      metalness: 0.5,
    });
    for (let i = 0; i < 5; i++) {
      const shard = new THREE.Mesh(new THREE.OctahedronGeometry(0.32 + (i % 2) * 0.14, 0), shardMat);
      shard.scale.set(0.65, 1.85, 0.65);
      this.ruinShards.push(shard);
      ruinGroup.add(shard);
    }
    this.group.add(ruinGroup);

    // 3. NE Secret Cave Astral Monolith (22, 0, -18)
    const caveGroup = new THREE.Group();
    caveGroup.position.copy(WILDERNESS_SPOTS.secretCavePos);
    const cavePillarL = new THREE.Mesh(new THREE.BoxGeometry(0.95, 4.1, 0.95), new THREE.MeshStandardMaterial({ color: 0x3b2a52, roughness: 0.7 }));
    cavePillarL.position.set(-1.95, 2.05, 0);
    const cavePillarR = cavePillarL.clone();
    cavePillarR.position.x = 1.95;
    const caveLintel = new THREE.Mesh(new THREE.BoxGeometry(5.2, 0.78, 1.2), stoneMat);
    caveLintel.position.set(0, 4.25, 0);
    this.caveRingOuter = new THREE.Mesh(
      new THREE.TorusGeometry(1.55, 0.11, 8, 24),
      new THREE.MeshBasicMaterial({ color: palColor('#a85cf0') }),
    );
    this.caveRingOuter.position.set(0, 2.15, 0);
    this.caveRingInner = new THREE.Mesh(
      new THREE.TorusGeometry(0.95, 0.07, 8, 18),
      new THREE.MeshBasicMaterial({ color: palColor('#ffda66') }),
    );
    this.caveRingInner.position.set(0, 2.15, 0);
    this.caveVortex.mesh.position.set(0, 2.15, 0.04);
    caveGroup.add(cavePillarL, cavePillarR, caveLintel, this.caveRingOuter, this.caveRingInner, this.caveVortex.mesh);
    this.group.add(caveGroup);
    this.fitProp(caveGroup, 'castle-arch', { w: 5.6, h: 4.6, d: 1.65 }, [cavePillarL, cavePillarR, caveLintel]);

    // 4. South Return Gate to Dawnstar Citadel (0, 0, 34.5)
    const returnGroup = new THREE.Group();
    returnGroup.position.copy(WILDERNESS_SPOTS.returnGatePos);
    for (const sx of [-2.4, 2.4]) {
      const post = new THREE.Mesh(new THREE.CylinderGeometry(0.28, 0.34, 3.2, 8), stoneMat);
      post.position.set(sx, 1.6, 0);
      const cap = new THREE.Mesh(new THREE.OctahedronGeometry(0.32, 0), goldMat);
      cap.position.set(sx, 3.45, 0);
      returnGroup.add(post, cap);
    }
    this.returnRing = new THREE.Mesh(
      new THREE.TorusGeometry(1.65, 0.1, 8, 24),
      goldMat,
    );
    this.returnRing.position.set(0, 2.15, 0);
    returnGroup.add(this.returnRing);
    this.group.add(returnGroup);

    // 5. 3 Ornate 3D Wilderness Treasure Chests (synced with WILDERNESS_LANDMARKS.chestPositions)
    const [cp0, cp1, cp2] = WILDERNESS_LANDMARKS.chestPositions;
    const chestSpecs = [
      { id: 'wild_chest_west', label: '西北古碑林宝箱', itemId: 'wilderness_bow_charm', pos: new THREE.Vector3(cp0.x, cp0.y, cp0.z) },
      { id: 'wild_chest_ruin', label: '东南巨石道圣箱', itemId: 'paladin_aegis_crest', pos: new THREE.Vector3(cp1.x, cp1.y, cp1.z) },
      { id: 'wild_chest_north', label: '北境霜坛战箱', itemId: 'ancient_star_blade', pos: new THREE.Vector3(cp2.x, cp2.y, cp2.z) },
    ];
    for (const sp of chestSpecs) {
      this.chests.push(this.createChest(sp.id, sp.label, sp.itemId, sp.pos, woodMat, goldMat, ironMat));
    }

    // 6. 4 Articulated 3D Patrolling Enemy Squads (synced with WILDERNESS_LANDMARKS.patrolAnchors)
    const [pa0, pa1, pa2, pa3] = WILDERNESS_LANDMARKS.patrolAnchors;
    const patrolSpecs: Array<{
      id: string;
      name: string;
      anchor: THREE.Vector3;
      color: string;
      encounter: ChapterEncounter;
    }> = [
      {
        id: 'patrol_south_road',
        name: '东南古道黑曜斥候队',
        anchor: new THREE.Vector3(pa0.x, pa0.y, pa0.z),
        color: '#d8484e',
        encounter: {
          playerSpawns: [{ gx: -1, gz: 3 }, { gx: 1, gz: 3 }, { gx: -2, gz: 2 }, { gx: 2, gz: 2 }],
          enemies: [
            { blueprintId: 'grunt', gx: -2, gz: -1 },
            { blueprintId: 'grunt', gx: 2, gz: -1 },
            { blueprintId: 'caster', gx: 0, gz: -3 },
          ],
        },
      },
      {
        id: 'patrol_west_woods',
        name: '西林星渊游荡队',
        anchor: new THREE.Vector3(pa1.x, pa1.y, pa1.z),
        color: '#a85cf0',
        encounter: {
          playerSpawns: [{ gx: -1, gz: 3 }, { gx: 1, gz: 3 }, { gx: -3, gz: 2 }, { gx: 3, gz: 2 }],
          enemies: [
            { blueprintId: 'grunt', gx: -1, gz: -1 },
            { blueprintId: 'caster', gx: -3, gz: -2 },
            { blueprintId: 'caster', gx: 2, gz: -2 },
            { blueprintId: 'brute', gx: 0, gz: -3 },
          ],
        },
      },
      {
        id: 'patrol_ruin_plaza',
        name: '东北霜道重甲卫队',
        anchor: new THREE.Vector3(pa2.x, pa2.y, pa2.z),
        color: '#e87a24',
        encounter: {
          playerSpawns: [{ gx: -1, gz: 3 }, { gx: 1, gz: 3 }, { gx: -3, gz: 2 }, { gx: 3, gz: 2 }],
          enemies: [
            { blueprintId: 'brute', gx: -2, gz: -1, hpOverride: 175 },
            { blueprintId: 'brute', gx: 2, gz: -1, hpOverride: 175 },
            { blueprintId: 'grunt', gx: 0, gz: -2 },
            { blueprintId: 'caster', gx: 0, gz: -4 },
          ],
        },
      },
      {
        id: 'patrol_east_cliff',
        name: '西北遗迹精锐哨队',
        anchor: new THREE.Vector3(pa3.x, pa3.y, pa3.z),
        color: '#ff5268',
        encounter: {
          playerSpawns: [{ gx: -1, gz: 3 }, { gx: 1, gz: 3 }, { gx: -3, gz: 2 }, { gx: 3, gz: 2 }],
          enemies: [
            { blueprintId: 'brute', gx: 0, gz: -1, hpOverride: 195 },
            { blueprintId: 'grunt', gx: -2, gz: -2 },
            { blueprintId: 'grunt', gx: 2, gz: -2 },
            { blueprintId: 'caster', gx: -2, gz: -4 },
            { blueprintId: 'caster', gx: 2, gz: -4 },
          ],
        },
      },
    ];

    for (const p of patrolSpecs) {
      this.patrols.push(this.createPatrol(p.id, p.name, p.anchor, p.color, p.encounter));
    }

    this.group.add(this.snow.points, this.fireflies.points);

    // Rich CC0 Nature, Ruins & Camp GLB set-dressing synced with wildernessLayout.ts
    const envGroup = new THREE.Group();
    this.group.add(envGroup);
    const wp = (x: number, z: number) => wildernessFloorY(x, z);
    const envPlacements: EnvPlacement[] = [
      // Traveler's Campfire supply wagon, green merchant canopy & windbreak bushes
      { asset: 'village-wagon', x: -9.0, y: wp(-9.0, 14.0), z: 14.0, yaw: 0.65, targetHeight: 1.62 },
      { asset: 'village-stall-board', x: -15.4, y: wp(-15.4, 10.6), z: 10.6, yaw: 0.55, targetHeight: 2.65 },
      { asset: 'village-wagon', x: -14.1, y: wp(-14.1, 14.8), z: 14.8, yaw: -0.4, targetHeight: 1.22 },
      { asset: 'village-barrel', x: -14.1, y: wp(-14.1, 13.2), z: 13.2, yaw: -0.25, targetHeight: 0.78 },
      { asset: 'fern-verge', x: -16.2, y: wp(-16.2, 11.3), z: 11.3, yaw: 0.2, targetHeight: 0.61 },
      { asset: 'shrub-verge', x: -16.8, y: wp(-16.8, 13.0), z: 13.0, yaw: 1.2, targetHeight: 1.25 },
      // Central Shattered-Star Ruin Plaza colonnade (upright + weathered tilted ancient pillars)
      { asset: 'castle-pillar', x: -5.2, y: wp(-5.2, -9.2), z: -9.2, yaw: 0.3, targetHeight: 4.1 },
      { asset: 'castle-pillar', x: 5.2, y: wp(5.2, -9.2), z: -9.2, yaw: -0.3, targetHeight: 4.2 },
      { asset: 'castle-pillar', x: -5.6, y: wp(-5.6, 1.4), z: 1.4, yaw: 0.8, rotZ: 0.14, targetHeight: 3.4 },
      { asset: 'castle-pillar', x: 5.6, y: wp(5.6, 1.4), z: 1.4, yaw: -0.6, rotX: -0.1, targetHeight: 3.6 },
      { asset: 'castle-pillar', x: -7.8, y: wp(-7.8, -4.0), z: -4.0, yaw: 1.2, rotZ: -0.18, targetHeight: 2.9 },
      { asset: 'castle-pillar', x: 7.8, y: wp(7.8, -4.0), z: -4.0, yaw: -1.1, targetHeight: 3.5 },
      // South Royal Road entrance flanking stone waymarkers & hedges
      { asset: 'castle-pillar', x: -4.2, y: wp(-4.2, 27.0), z: 27.0, yaw: 0, targetHeight: 3.0 },
      { asset: 'castle-pillar', x: 4.2, y: wp(4.2, 27.0), z: 27.0, yaw: 0, targetHeight: 3.0 },
      { asset: 'shrub-verge', x: -5.5, y: wp(-5.5, 31.5), z: 31.5, yaw: 0.2, targetHeight: 1.2 },
      { asset: 'shrub-verge', x: 5.5, y: wp(5.5, 31.5), z: 31.5, yaw: -0.2, targetHeight: 1.2 },
      // NE Secret Cave dramatic cliff rocks & ancient rift pillars
      { asset: 'castle-pillar', x: 18.6, y: wp(18.6, -19.2), z: -19.2, yaw: 0.6, targetHeight: 3.8, tint: 0xd0d8f0 },
      { asset: 'castle-pillar', x: 24.6, y: wp(24.6, -15.4), z: -15.4, yaw: -0.5, targetHeight: 3.7, tint: 0xd0d8f0 },
      { asset: 'boulder-slab', x: 18.4, y: wp(18.4, -22.6) - 0.15, z: -22.6, yaw: 0.4, targetHeight: 3.2, tint: 0xcfe2f7 },
      { asset: 'boulder-slab', x: 26.8, y: wp(26.8, -15.0) - 0.15, z: -15.0, yaw: -0.7, targetHeight: 3.1, tint: 0xcfe2f7 },
    ];

    // Select broadleaf trees for the valley and conifers for the frost road.
    for (let i = 0; i < WILDERNESS_TREES.length; i++) {
      const t = WILDERNESS_TREES[i];
      envPlacements.push({
        asset: t.frost ? (i % 2 === 0 ? 'pine-highland' : 'pine-slender') : (i % 3 === 0 ? 'twisted-oak' : 'oak-canopy'),
        x: t.x,
        y: wp(t.x, t.z) - 0.12,
        z: t.z,
        yaw: (i * 1.618) % (Math.PI * 2),
        targetHeight: (t.inside ? 4.8 : 6.4) * t.scale,
        tint: t.frost ? 0xcce4f8 : i % 3 === 0 ? 0xeef5dc : undefined,
        castShadow: t.inside && i % 2 === 0,
      });
    }

    // Select sculptural 3D boulders synced to inner WILDERNESS_ROCKS
    for (let i = 0; i < WILDERNESS_ROCKS.length; i += 2) {
      const rk = WILDERNESS_ROCKS[i];
      if (!rk.inside) continue;
      envPlacements.push({
        asset: i % 4 === 0 ? 'boulder-moss' : 'boulder-slab',
        x: rk.x,
        y: wp(rk.x, rk.z) - 0.18,
        z: rk.z,
        yaw: rk.yaw,
        targetHeight: Math.max(1.4, rk.ry * 1.45),
        tint: rk.frost ? 0xd2e6fa : 0xe4e8dc,
      });
    }

    void this.assets.populate(envGroup, envPlacements);
  }

  private fitProp(
    parent: THREE.Group,
    name: string,
    size: { w: number; h: number; d: number },
    placeholders: readonly THREE.Object3D[],
  ): void {
    void this.assets.fitted(name, size).then((asset) => {
      if (!asset || this.disposed) return;
      for (const placeholder of placeholders) placeholder.visible = false;
      parent.add(asset);
    });
  }

  private createChest(
    id: string,
    label: string,
    itemId: string,
    pos: THREE.Vector3,
    woodMat: THREE.Material,
    goldMat: THREE.Material,
    ironMat: THREE.Material,
  ): WildernessChest {
    const g = new THREE.Group();
    g.position.copy(pos);

    const body = new THREE.Mesh(new THREE.BoxGeometry(1.22, 0.62, 0.82), woodMat);
    body.position.y = 0.31;
    const bandL = new THREE.Mesh(new THREE.BoxGeometry(0.14, 0.65, 0.86), ironMat);
    bandL.position.set(-0.42, 0.32, 0);
    const bandR = bandL.clone();
    bandR.position.x = 0.42;
    const clasp = new THREE.Mesh(new THREE.BoxGeometry(0.24, 0.28, 0.1), goldMat);
    clasp.position.set(0, 0.56, 0.42);

    const lid = new THREE.Group();
    lid.position.set(0, 0.62, -0.4);
    const lidMesh = new THREE.Mesh(new THREE.BoxGeometry(1.28, 0.24, 0.86), goldMat);
    lidMesh.position.set(0, 0.12, 0.4);
    lid.add(lidMesh);

    const beacon = new THREE.Mesh(
      new THREE.OctahedronGeometry(0.24, 0),
      new THREE.MeshBasicMaterial({ color: palColor('#ffe66d') }),
    );
    beacon.position.y = 1.65;

    const beam = new THREE.Mesh(
      new THREE.CylinderGeometry(0.16, 0.52, 3.2, 12, 1, true),
      new THREE.MeshBasicMaterial({
        color: palColor('#ffdf70'),
        transparent: true,
        opacity: 0.22,
        side: THREE.DoubleSide,
        depthWrite: false,
      }),
    );
    beam.position.y = 1.6;

    g.add(body, bandL, bandR, clasp, lid, beacon, beam);
    this.group.add(g);
    const chest = { id, label, itemId, pos: pos.clone(), opened: false, lid, beacon, beam };
    void this.assets.fitted('dungeon-chest', { w: 1.28, h: 0.93, d: 0.88 }).then((asset) => {
      const hinge = asset?.getObjectByName('ChestTop');
      if (!asset || !hinge || this.disposed) return;
      g.add(asset);
      const lidPivot = new THREE.Group();
      lidPivot.position.copy(asset.worldToLocal(hinge.getWorldPosition(new THREE.Vector3())));
      asset.add(lidPivot);
      lidPivot.attach(hinge);
      lidPivot.rotation.x = lid.rotation.x;
      chest.lid = lidPivot;
      body.visible = bandL.visible = bandR.visible = clasp.visible = lid.visible = false;
    });
    return chest;
  }

  private createPatrol(
    id: string,
    name: string,
    anchor: THREE.Vector3,
    colorHex: string,
    encounter: ChapterEncounter,
  ): WildernessPatrol {
    const root = new THREE.Group();
    root.position.copy(anchor);

    const armorMat = new THREE.MeshStandardMaterial({ color: 0x332433, roughness: 0.55, metalness: 0.45 });
    const trimMat = new THREE.MeshStandardMaterial({ color: 0x614454, roughness: 0.45, metalness: 0.6 });
    const glowMat = new THREE.MeshBasicMaterial({ color: palColor(colorHex) });

    const torso = new THREE.Mesh(new THREE.CylinderGeometry(0.36, 0.44, 1.05, 8), armorMat);
    torso.position.y = 0.78;
    const pauldronL = new THREE.Mesh(new THREE.SphereGeometry(0.26, 8, 6), trimMat);
    pauldronL.position.set(-0.46, 1.18, 0);
    const pauldronR = pauldronL.clone();
    pauldronR.position.x = 0.46;
    const cape = new THREE.Mesh(new THREE.BoxGeometry(0.76, 1.05, 0.12), new THREE.MeshStandardMaterial({ color: 0x4f1924, roughness: 0.85 }));
    cape.position.set(0, 0.75, 0.34);
    cape.rotation.x = 0.18;
    const helm = new THREE.Mesh(new THREE.BoxGeometry(0.46, 0.48, 0.46), armorMat);
    helm.position.y = 1.56;
    const visor = new THREE.Mesh(new THREE.BoxGeometry(0.36, 0.1, 0.1), glowMat);
    visor.position.set(0, 1.58, -0.22);
    const weapon = new THREE.Mesh(new THREE.BoxGeometry(0.14, 1.35, 0.14), glowMat);
    weapon.position.set(0.62, 1.12, -0.22);

    const aggroRing = new THREE.Mesh(
      new THREE.RingGeometry(1.78, 2.04, 24),
      new THREE.MeshBasicMaterial({
        color: palColor(colorHex),
        transparent: true,
        opacity: 0.5,
        side: THREE.DoubleSide,
      }),
    );
    aggroRing.rotation.x = -Math.PI / 2;
    aggroRing.position.y = 0.08;

    const placeholder = new THREE.Group();
    placeholder.add(torso, pauldronL, pauldronR, cape, helm, visor, weapon);
    root.add(placeholder, aggroRing);
    this.group.add(root);

    const patrol: WildernessPatrol = {
      id,
      name,
      anchor: anchor.clone(),
      pos: anchor.clone(),
      patrolRadius: 3.4,
      angle: Math.random() * Math.PI * 2,
      speed: 0.55 + Math.random() * 0.25,
      defeated: false,
      root,
      weapon,
      aggroRing,
      encounter,
    };
    void tryLoadHdGlbActor('patrol', 1.82).then((actor) => {
      if (!actor) return;
      if (this.disposed) {
        actor.dispose();
        return;
      }
      placeholder.visible = false;
      root.add(actor.root);
      patrol.actor = actor;
      actor.playPose('walk');
    });
    return patrol;
  }

  setVisible(on: boolean, hasBakedDio: boolean): void {
    this.group.visible = on;
    this.fallbackGround.visible = on && !hasBakedDio;
    if (on) this.patrolCooldown = 1.5;
  }

  syncOpenedChests(openedIds: string[]): void {
    const set = new Set(openedIds);
    for (const c of this.chests) {
      c.opened = set.has(c.id);
      c.lid.rotation.x = c.opened ? -1.15 : 0;
      c.beacon.visible = !c.opened;
      c.beam.visible = !c.opened;
    }
  }

  markPatrolDefeated(id: string): void {
    const p = this.patrols.find((x) => x.id === id);
    if (p) {
      p.defeated = true;
      p.root.visible = false;
    }
  }

  resetPatrols(): void {
    for (const p of this.patrols) {
      p.defeated = false;
      p.root.visible = true;
    }
  }

  /** Updates wilderness atmosphere & patrolling enemies; returns a patrol if the player walks into it! */
  update(t: number, dt: number, playerPos: THREE.Vector3): WildernessPatrol | null {
    if (!this.group.visible) return null;

    this.campFlameOuter.rotation.y = t * 2.8;
    this.campFlameOuter.scale.set(1, 0.9 + 0.28 * Math.sin(t * 14), 1);
    this.campFlameInner.rotation.y = -t * 3.6;
    this.campFlameInner.scale.set(1, 0.85 + 0.35 * Math.cos(t * 18), 1);
    this.campLight.intensity = 16 + 3.5 * Math.sin(t * 9.3) + 2.2 * Math.sin(t * 17.9);
    this.campLight.position.x = 0.11 * Math.sin(t * 2.7);
    this.campLight.position.z = 0.09 * Math.cos(t * 3.1);
    this.campSparks.update(t);

    this.caveRingOuter.rotation.z = t * 0.9;
    this.caveRingInner.rotation.z = -t * 1.4;
    this.caveRingInner.rotation.y = Math.sin(t * 1.2) * 0.45;
    this.caveVortex.update(t);
    this.returnRing.rotation.z = -t * 0.65;

    // Central Shattered-Star Ruin Plaza levitating crystal shards
    this.ruinRuneRing.rotation.z = t * 0.25;
    for (let i = 0; i < this.ruinShards.length; i++) {
      const a = t * 0.48 + (i / this.ruinShards.length) * Math.PI * 2;
      const r = 2.35 + (i % 2) * 0.55;
      this.ruinShards[i].position.set(Math.cos(a) * r, 2.2 + Math.sin(t * 1.9 + i * 1.3) * 0.42, Math.sin(a) * r);
      this.ruinShards[i].rotation.y = t * 1.2 + i;
    }

    for (const c of this.chests) {
      if (!c.opened) {
        c.beacon.rotation.y = t * 2.4;
        c.beacon.position.y = 1.65 + Math.sin(t * 3.5) * 0.14;
      }
    }

    this.snow.update(t);
    this.fireflies.update(t);

    if (this.patrolCooldown > 0) this.patrolCooldown = Math.max(0, this.patrolCooldown - dt);

    let triggered: WildernessPatrol | null = null;
    for (const p of this.patrols) {
      if (p.defeated) continue;
      p.angle += dt * p.speed;
      const nx = p.anchor.x + Math.cos(p.angle) * p.patrolRadius;
      const nz = p.anchor.z + Math.sin(p.angle) * p.patrolRadius;
      const gy = wildernessFloorY(nx, nz);
      p.root.rotation.y = Math.atan2(-(nx - p.pos.x), -(nz - p.pos.z));
      p.pos.set(nx, gy, nz);
      p.root.position.set(nx, gy + Math.abs(Math.sin(t * 6)) * 0.1, nz);
      if (p.actor) p.actor.update(dt * 0.62);
      else p.weapon.rotation.y = t * 2.2;
      const ringPulse = 0.96 + 0.08 * Math.sin(t * 4.5);
      p.aggroRing.scale.set(ringPulse, ringPulse, 1);

      if (this.patrolCooldown <= 0 && !triggered) {
        const d = Math.hypot(playerPos.x - p.pos.x, playerPos.z - p.pos.z);
        if (d < 2.25) {
          triggered = p;
          this.patrolCooldown = 2.0;
        }
      }
    }
    return triggered;
  }

  dispose(): void {
    this.disposed = true;
    this.assets.dispose();
    for (const patrol of this.patrols) {
      patrol.actor?.root.removeFromParent();
      patrol.actor?.dispose();
    }
    this.group.traverse((o) => {
      const m = o as THREE.Mesh;
      if (m.geometry) m.geometry.dispose();
      if (m.material) {
        if (Array.isArray(m.material)) m.material.forEach((mm) => mm.dispose());
        else m.material.dispose();
      }
    });
  }
}
