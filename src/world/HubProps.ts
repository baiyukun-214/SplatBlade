// Dawnstar Citadel Plaza (晨星王都广场) 3D Props, Medieval Buildings, Royal Banners,
// Sparkling Fountain Mist, South Gate Archway & Interactive Training Dummy:
// - Central Morning-Star Fountain (0, 0, 0) with shimmering water rings, rising mist droplets & golden flame
// - North Royal Avenue lined with 6 swaying navy-and-gold Starlight Knights banners
// - North Royal Expedition Gate atop the wide steps & Triumphal Arch (0, 1.05, -18.5)
// - South Royal Gate Archway (0, 0, 21.8) with twin blazing braziers leading to Border Wilderness
// - West Royal Smithy (-14.4, 0, -1.6) with glowing forge core, rising sparks & iron anvil
// - East Knights' Training Dummy (14.2, 0, -1.5) with live wobble & DPS tracking
// - 48 gently drifting golden starlight motes floating across the citadel plaza

import * as THREE from 'three';
import { KINGDOM_LANDMARKS } from '../authoring/kingdomLayout';
import { StarVortex } from '../vfx/ExplorationFx';
import { KingdomBuildings } from './KingdomBuildings';
import { EnvironmentAssets } from './EnvAssetKit';

function palColor(hex: string): THREE.Color {
  const c = new THREE.Color(hex);
  c.r = Math.pow(c.r, 2.2);
  c.g = Math.pow(c.g, 2.2);
  c.b = Math.pow(c.b, 2.2);
  return c;
}

const MOTE_COUNT = 48;
const DROPLET_COUNT = 18;

export class HubProps {
  readonly group = new THREE.Group();
  readonly portalPos = new THREE.Vector3(
    KINGDOM_LANDMARKS.portalPos.x,
    KINGDOM_LANDMARKS.portalPos.y,
    KINGDOM_LANDMARKS.portalPos.z,
  );
  readonly smithyPos = new THREE.Vector3(
    KINGDOM_LANDMARKS.smithyPos.x,
    KINGDOM_LANDMARKS.smithyPos.y,
    KINGDOM_LANDMARKS.smithyPos.z,
  );
  readonly dummyPos = new THREE.Vector3(
    KINGDOM_LANDMARKS.dummyPos.x,
    KINGDOM_LANDMARKS.dummyPos.y,
    KINGDOM_LANDMARKS.dummyPos.z,
  );
  readonly dummyRadius = 0.85;
  readonly campfirePos = new THREE.Vector3(
    KINGDOM_LANDMARKS.fountainPos.x,
    0,
    KINGDOM_LANDMARKS.fountainPos.z,
  );

  readonly memorialPos = new THREE.Vector3(-10.5, 0, -11.5);
  readonly secretShrinePos = new THREE.Vector3(16.5, 0, 14.5);

  private readonly buildings = new KingdomBuildings();
  private readonly assets = new EnvironmentAssets();
  private disposed = false;
  private readonly flameCore: THREE.Mesh;
  private readonly fountainTime = { value: 0 };
  private readonly fountainLight = new THREE.PointLight(0x65bbef, 0, 4.5, 2);
  private readonly fountainWater: THREE.MeshPhysicalMaterial;
  private nightAmount = 0;
  private readonly forgeGlow: THREE.Mesh;
  private readonly portalRingOuter: THREE.Mesh;
  private readonly portalRingInner: THREE.Mesh;
  private readonly portalVortex = new StarVortex(2.15, 0x6ec9ff);
  private readonly memorialGem: THREE.Mesh;
  private readonly secretRing: THREE.Mesh;
  private readonly bannerCloths: THREE.Mesh[] = [];
  private readonly southFlames: THREE.Mesh[] = [];
  private readonly skyRingOuter: THREE.Mesh;
  private readonly skyRingInner: THREE.Mesh;
  private readonly streetLamps: THREE.PointLight[] = [];
  private readonly lampBulbs: THREE.MeshBasicMaterial[] = [];
  private readonly motesMesh: THREE.InstancedMesh;
  private readonly dropletsMesh: THREE.InstancedMesh;
  private readonly moteSeeds: Array<{ x: number; y: number; z: number; phase: number; speed: number; radius: number }> = [];
  private readonly dummyObj = new THREE.Object3D();

  // Interactive Training Dummy state
  private readonly dummyPivot = new THREE.Group();
  private readonly dummyMats: Array<THREE.MeshBasicMaterial | THREE.MeshStandardMaterial> = [];
  private readonly dummyBaseColors: THREE.Color[] = [];
  private dummyWobbleAmp = 0;
  private dummyWobblePhase = 0;
  private dummyWobbleDir = new THREE.Vector2(1, 0);
  private dummyFlashTimer = 0;
  private dpsLog: Array<{ t: number; dmg: number }> = [];
  private elapsed = 0;

  constructor() {
    this.group.visible = false;
    this.group.add(this.buildings.group);

    const goldColor = palColor('#ecc453');
    const flameColor = palColor('#ff6e3a');
    const darkSteel = palColor('#2e313b');
    const lightSteel = palColor('#8b909c');
    const wood = palColor('#604d4e');
    const stoneMat = new THREE.MeshStandardMaterial({ color: 0x5c6375, roughness: 0.85, metalness: 0.08 });
    const goldMat = new THREE.MeshStandardMaterial({ color: 0xebb944, roughness: 0.35, metalness: 0.72 });
    const ironMat = new THREE.MeshStandardMaterial({ color: 0x2c303d, roughness: 0.55, metalness: 0.65 });
    const royalBlueMat = new THREE.MeshStandardMaterial({ color: 0x1e356b, roughness: 0.75, side: THREE.DoubleSide });
    const crimsonMat = new THREE.MeshStandardMaterial({ color: 0x9c2032, roughness: 0.75, side: THREE.DoubleSide });

    // 1. Central Morning-Star Fountain: Brazier Flame + Shimmering Water Ring + Rising Sparkling Droplets
    this.flameCore = new THREE.Mesh(
      new THREE.OctahedronGeometry(0.46, 0),
      new THREE.MeshBasicMaterial({ color: goldColor }),
    );
    this.flameCore.position.set(0, 1.88, 0);
    this.group.add(this.flameCore);
    this.fountainLight.position.set(this.campfirePos.x, 0.95, this.campfirePos.z);
    this.fountainLight.visible = false;
    this.group.add(this.fountainLight);

    const waterMaterial = new THREE.MeshPhysicalMaterial({
      color: 0x287d98,
      emissive: 0x056f9a,
      emissiveIntensity: 0.16,
      roughness: 0.25,
      ior: 1.333,
      clearcoat: 0.65,
      clearcoatRoughness: 0.14,
    });
    this.fountainWater = waterMaterial;
    waterMaterial.onBeforeCompile = (shader) => {
      const varying = 'varying vec2 vFountainPoint; varying vec3 vFountainU; varying vec3 vFountainV;\n';
      shader.uniforms.uFountainTime = this.fountainTime;
      shader.vertexShader = varying + shader.vertexShader.replace(
        '#include <begin_vertex>',
        `#include <begin_vertex>
        vFountainPoint = position.xy;
        vFountainU = normalize(normalMatrix * vec3(1.0, 0.0, 0.0));
        vFountainV = normalize(normalMatrix * vec3(0.0, 1.0, 0.0));`,
      );
      shader.fragmentShader = varying + 'uniform float uFountainTime;\n' + shader.fragmentShader
        .replace('#include <normal_fragment_maps>', `#include <normal_fragment_maps>
          vec2 point = vFountainPoint;
          float distanceFromCenter = length(point);
          float ringPhase = distanceFromCenter * 21.0 - uFountainTime * 4.1;
          vec2 ringSlope = cos(ringPhase) * point * (0.105 / max(distanceFromCenter, 0.38));
          vec2 crossSlope = vec2(
            cos(dot(point, vec2(11.3, 3.4)) + uFountainTime * 1.7),
            cos(dot(point, vec2(-4.8, 13.7)) - uFountainTime * 1.9)
          ) * 0.075;
          vec2 rippleSlope = ringSlope + crossSlope;
          normal = normalize(normal + vFountainU * rippleSlope.x + vFountainV * rippleSlope.y);
          diffuseColor.rgb *= 1.0 + 0.075 * sin(ringPhase);`)
        .replace('#include <clearcoat_normal_fragment_maps>', `#include <clearcoat_normal_fragment_maps>
          #ifdef USE_CLEARCOAT
            clearcoatNormal = normal;
          #endif`);
    };
    const waterPool = new THREE.Mesh(new THREE.RingGeometry(0.46, 1.53, 72), waterMaterial);
    waterPool.rotation.x = -Math.PI / 2;
    waterPool.position.set(this.campfirePos.x, 0.44, this.campfirePos.z);
    waterPool.receiveShadow = true;
    this.group.add(waterPool);

    // 2. Royal Starlight Avenue Banners (6 sculpted poles with gently waving pennants)
    const bannerCoords: Array<[number, number, boolean]> = [
      [-4.6, -5.2, false],
      [4.6, -5.2, false],
      [-4.6, -10.2, true],
      [4.6, -10.2, true],
      [-4.6, -14.8, false],
      [4.6, -14.8, false],
    ];
    for (const [bx, bz, isCrimson] of bannerCoords) {
      const poleGroup = new THREE.Group();
      poleGroup.position.set(bx, 0, bz);
      const base = new THREE.Mesh(new THREE.CylinderGeometry(0.28, 0.36, 0.45, 8), stoneMat);
      base.position.y = 0.22;
      const pole = new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.07, 4.4, 8), ironMat);
      pole.position.y = 2.2;
      const finial = new THREE.Mesh(new THREE.OctahedronGeometry(0.18, 0), goldMat);
      finial.position.y = 4.55;
      const crossbar = new THREE.Mesh(new THREE.CylinderGeometry(0.04, 0.04, 1.05, 6), goldMat);
      crossbar.rotation.z = Math.PI / 2;
      crossbar.position.set(bx < 0 ? 0.48 : -0.48, 3.85, 0);
      const cloth = new THREE.Mesh(new THREE.PlaneGeometry(0.88, 2.05, 1, 4), isCrimson ? crimsonMat : royalBlueMat);
      cloth.position.set(bx < 0 ? 0.48 : -0.48, 2.8, 0);
      // Gold star crest on the banner
      const crest = new THREE.Mesh(new THREE.OctahedronGeometry(0.18, 0), goldMat);
      crest.scale.set(1, 1, 0.25);
      crest.position.set(0, 0.22, 0.04);
      cloth.add(crest);
      this.bannerCloths.push(cloth);
      poleGroup.add(base, pole, finial, crossbar, cloth);
      this.group.add(poleGroup);
    }

    // 3. North Royal Expedition Star-Gate inside the Triumphal Arch (0, 1.05, -18.5)
    this.portalRingOuter = new THREE.Mesh(
      new THREE.TorusGeometry(2.25, 0.13, 8, 28),
      goldMat,
    );
    this.portalRingOuter.position.set(this.portalPos.x, this.portalPos.y + 2.75, this.portalPos.z);
    this.group.add(this.portalRingOuter);

    this.portalRingInner = new THREE.Mesh(
      new THREE.TorusGeometry(1.48, 0.08, 8, 22),
      new THREE.MeshBasicMaterial({ color: palColor('#8ee6ff') }),
    );
    this.portalRingInner.position.set(this.portalPos.x, this.portalPos.y + 2.75, this.portalPos.z);
    this.group.add(this.portalRingInner);
    this.portalVortex.mesh.position.copy(this.portalRingOuter.position);
    this.portalVortex.mesh.position.z += 0.035;
    this.group.add(this.portalVortex.mesh);

    // 4. Grand South Gate Triumphal Archway (GLB Stone Arch + Flanking Pillars + Twin Braziers)
    const southGate = new THREE.Group();
    southGate.position.set(0, 0, 21.8);
    void this.assets.populate(southGate, [
      { asset: 'castle-arch', x: 0, z: 0, targetHeight: 5.2, yaw: Math.PI },
      { asset: 'castle-pillar', x: -3.2, z: 0.2, targetHeight: 3.9 },
      { asset: 'castle-pillar', x: 3.2, z: 0.2, targetHeight: 3.9 },
      { asset: 'shrub-flowers', x: -4.4, z: -0.6, targetHeight: 0.95 },
      { asset: 'shrub-flowers', x: 4.4, z: -0.6, targetHeight: 0.95 },
    ]);
    for (const side of [-3.2, 3.2]) {
      const bowl = new THREE.Mesh(new THREE.CylinderGeometry(0.5, 0.3, 0.42, 8), ironMat);
      bowl.position.set(side, 4.05, 0.2);
      const flame = new THREE.Mesh(
        new THREE.OctahedronGeometry(0.36, 0),
        new THREE.MeshBasicMaterial({ color: flameColor }),
      );
      flame.position.set(side, 4.55, 0.2);
      this.southFlames.push(flame);
      southGate.add(bowl, flame);
    }
    const southRoadCrest = new THREE.Mesh(
      new THREE.RingGeometry(1.4, 1.75, 24),
      new THREE.MeshBasicMaterial({ color: goldColor, transparent: true, opacity: 0.65, side: THREE.DoubleSide }),
    );
    southRoadCrest.rotation.x = -Math.PI / 2;
    southRoadCrest.position.set(0, 0.05, 0);
    southGate.add(southRoadCrest);
    this.group.add(southGate);

    // 4b. Grand Dawnstar Celestial Ring high above the citadel plaza (iconic skyline landmark)
    this.skyRingOuter = new THREE.Mesh(
      new THREE.TorusGeometry(11.2, 0.26, 10, 64),
      goldMat,
    );
    this.skyRingOuter.position.set(0, 14.8, -6.5);
    this.skyRingOuter.rotation.x = Math.PI * 0.42;
    this.group.add(this.skyRingOuter);

    this.skyRingInner = new THREE.Mesh(
      new THREE.TorusGeometry(7.8, 0.16, 8, 48),
      new THREE.MeshBasicMaterial({ color: palColor('#8ee6ff'), transparent: true, opacity: 0.72 }),
    );
    this.skyRingInner.position.set(0, 14.8, -6.5);
    this.skyRingInner.rotation.x = Math.PI * 0.48;
    this.group.add(this.skyRingInner);

    // 4c. Royal Avenue Wrought-Iron Streetlamps + Plaza Flowerbeds & Benches
    const lampCoords: Array<[number, number]> = [
      [-5.8, 6.2], [5.8, 6.2],
      [-5.8, 13.5], [5.8, 13.5],
      [-8.2, -2.5], [8.2, -2.5],
      [-6.5, -12.5], [6.5, -12.5],
    ];
    for (const [lx, lz] of lampCoords) {
      const lamp = new THREE.Group();
      lamp.position.set(lx, 0, lz);
      const post = new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.09, 3.25, 8), ironMat);
      post.position.y = 1.62;
      const cap = new THREE.Mesh(new THREE.ConeGeometry(0.28, 0.25, 6), goldMat);
      cap.position.y = 3.42;
      const bulbMat = new THREE.MeshBasicMaterial({ color: 0xffd27a });
      this.lampBulbs.push(bulbMat);
      const bulb = new THREE.Mesh(new THREE.OctahedronGeometry(0.18, 0), bulbMat);
      bulb.position.y = 3.16;
      const pt = new THREE.PointLight(0xffb55c, 0, 9.5, 2);
      pt.position.set(0, 3.05, 0);
      pt.visible = false;
      this.streetLamps.push(pt);
      lamp.add(post, cap, bulb, pt);
      this.group.add(lamp);
    }
    void this.assets.populate(this.group, [
      { asset: 'shrub-flowers', x: -3.8, z: 3.8, targetHeight: 0.85, yaw: 0.5 },
      { asset: 'shrub-flowers', x: 3.8, z: 3.8, targetHeight: 0.85, yaw: 1.4 },
      { asset: 'shrub-flowers', x: -3.8, z: -3.8, targetHeight: 0.85, yaw: 2.2 },
      { asset: 'shrub-flowers', x: 3.8, z: -3.8, targetHeight: 0.85, yaw: 0.9 },
      { asset: 'village-bench', x: -6.4, z: 2.2, targetHeight: 0.72, yaw: Math.PI / 2 },
      { asset: 'village-bench', x: 6.4, z: 2.2, targetHeight: 0.72, yaw: -Math.PI / 2 },
    ]);

    // 5. West Royal Smithy Anvil & Glowing Forge Core
    this.forgeGlow = new THREE.Mesh(
      new THREE.OctahedronGeometry(0.42, 0),
      new THREE.MeshBasicMaterial({ color: flameColor }),
    );
    this.forgeGlow.position.set(KINGDOM_LANDMARKS.forgePos.x + 1.3, 1.05, KINGDOM_LANDMARKS.forgePos.z);
    this.group.add(this.forgeGlow);

    const anvilBase = new THREE.Mesh(new THREE.BoxGeometry(0.76, 0.54, 0.54), ironMat);
    anvilBase.position.set(this.smithyPos.x - 0.1, 0.27, this.smithyPos.z);
    const anvilTop = new THREE.Mesh(new THREE.BoxGeometry(1.18, 0.26, 0.48), new THREE.MeshStandardMaterial({ color: 0x9aa2b2, roughness: 0.35, metalness: 0.8 }));
    anvilTop.position.set(this.smithyPos.x - 0.1, 0.65, this.smithyPos.z);
    this.group.add(anvilBase, anvilTop);
    void this.assets.fitted('smithy-anvil', { w: 1.28, h: 0.90, d: 0.99 }).then((asset) => {
      if (!asset || this.disposed) return;
      asset.position.set(this.smithyPos.x - 0.1, 0, this.smithyPos.z);
      anvilBase.visible = false;
      anvilTop.visible = false;
      this.group.add(asset);
    });

    // 6. East Knights' Training Dummy (14.2, 0, -1.5)
    this.dummyPivot.position.copy(this.dummyPos);
    this.group.add(this.dummyPivot);
    const dummyPlaceholder = new THREE.Group();
    this.dummyPivot.add(dummyPlaceholder);

    const addDummyPart = (geo: THREE.BufferGeometry, hex: string, x: number, y: number, z: number) => {
      const col = palColor(hex);
      const mat = new THREE.MeshBasicMaterial({ color: col.clone() });
      this.dummyMats.push(mat);
      this.dummyBaseColors.push(col);
      const m = new THREE.Mesh(geo, mat);
      m.position.set(x, y, z);
      dummyPlaceholder.add(m);
    };

    addDummyPart(new THREE.CylinderGeometry(0.55, 0.65, 0.22, 8), '#454956', 0, 0.11, 0);
    addDummyPart(new THREE.CylinderGeometry(0.11, 0.13, 2.0, 6), '#604d4e', 0, 1.05, 0);
    addDummyPart(new THREE.BoxGeometry(1.35, 0.16, 0.16), '#604d4e', 0, 1.45, 0);
    addDummyPart(new THREE.CylinderGeometry(0.36, 0.3, 0.92, 8), '#8e2130', 0, 1.32, 0);
    addDummyPart(new THREE.BoxGeometry(0.76, 0.14, 0.42), '#ecc453', 0, 1.56, 0);
    addDummyPart(new THREE.BoxGeometry(0.42, 0.44, 0.42), '#8b909c', 0, 2.05, 0);
    void this.assets.fitted('castle-dummy', { w: 1.55, h: 2.25, d: 0.92 }).then((asset) => {
      if (!asset || this.disposed) return;
      dummyPlaceholder.visible = false;
      this.dummyPivot.add(asset);
      const materials = new Set<THREE.MeshStandardMaterial>();
      asset.traverse((object) => {
        if (!(object instanceof THREE.Mesh)) return;
        for (const material of [object.material].flat()) {
          if (material instanceof THREE.MeshStandardMaterial) materials.add(material);
        }
      });
      this.dummyMats.length = this.dummyBaseColors.length = 0;
      for (const material of materials) {
        this.dummyMats.push(material);
        this.dummyBaseColors.push(material.color.clone());
      }
    });

    const ringMat = new THREE.MeshBasicMaterial({ color: wood });
    const ring = new THREE.Mesh(new THREE.TorusGeometry(0.95, 0.04, 5, 16), ringMat);
    ring.rotation.x = Math.PI / 2;
    ring.position.set(this.dummyPos.x, 0.04, this.dummyPos.z);
    this.group.add(ring);

    // 7. NW Knights' Memorial Obelisk (triggers automatic memory flashback on approach!)
    const obeliskBase = new THREE.Mesh(new THREE.BoxGeometry(1.65, 0.45, 1.65), stoneMat);
    obeliskBase.position.set(this.memorialPos.x, 0.22, this.memorialPos.z);
    const obeliskShaft = new THREE.Mesh(new THREE.CylinderGeometry(0.32, 0.56, 3.2, 4), new THREE.MeshStandardMaterial({ color: 0x8b93a6, roughness: 0.55, metalness: 0.25 }));
    obeliskShaft.rotation.y = Math.PI / 4;
    obeliskShaft.position.set(this.memorialPos.x, 1.95, this.memorialPos.z);
    this.memorialGem = new THREE.Mesh(new THREE.OctahedronGeometry(0.38, 0), new THREE.MeshBasicMaterial({ color: goldColor }));
    this.memorialGem.position.set(this.memorialPos.x, 4.05, this.memorialPos.z);
    this.group.add(obeliskBase, obeliskShaft, this.memorialGem);

    // 8. SE Hidden Astral Rift Monolith (unlocks & enters Hidden Dungeon: Twin Echoes!)
    const riftPillar = new THREE.Mesh(
      new THREE.CylinderGeometry(0.42, 0.68, 2.8, 6),
      new THREE.MeshStandardMaterial({ color: 0x352254, roughness: 0.5, metalness: 0.35 }),
    );
    riftPillar.position.set(this.secretShrinePos.x, 1.4, this.secretShrinePos.z);
    this.secretRing = new THREE.Mesh(
      new THREE.TorusGeometry(1.18, 0.09, 8, 22),
      new THREE.MeshBasicMaterial({ color: palColor('#a85cf0') }),
    );
    this.secretRing.position.set(this.secretShrinePos.x, 2.55, this.secretShrinePos.z);
    this.group.add(riftPillar, this.secretRing);

    // 9. Atmospheric Golden Starlight Motes floating around Dawnstar Citadel
    this.motesMesh = new THREE.InstancedMesh(
      new THREE.OctahedronGeometry(0.075, 0),
      new THREE.MeshBasicMaterial({ color: goldColor, transparent: true, opacity: 0.85 }),
      MOTE_COUNT,
    );
    this.motesMesh.frustumCulled = false;
    for (let i = 0; i < MOTE_COUNT; i++) {
      const a = (i / MOTE_COUNT) * Math.PI * 2 + (i % 7) * 0.4;
      const dist = 2.5 + ((i * 7.3) % 19.5);
      this.moteSeeds.push({
        x: Math.cos(a) * dist,
        y: 0.9 + ((i * 1.37) % 4.2),
        z: Math.sin(a) * dist,
        phase: i * 1.13,
        speed: 0.55 + (i % 5) * 0.14,
        radius: 0.45 + (i % 3) * 0.25,
      });
    }
    this.group.add(this.motesMesh);

    // 10. Fountain Rising Sparkling Droplets
    this.dropletsMesh = new THREE.InstancedMesh(
      new THREE.OctahedronGeometry(0.06, 0),
      new THREE.MeshBasicMaterial({ color: palColor('#b8f0ff'), transparent: true, opacity: 0.85 }),
      DROPLET_COUNT,
    );
    this.dropletsMesh.frustumCulled = false;
    this.group.add(this.dropletsMesh);

    this.group.traverse((object) => {
      if (!(object instanceof THREE.Mesh) || !(object.material instanceof THREE.MeshStandardMaterial)) return;
      object.receiveShadow = true;
      if (object !== waterPool && !object.material.transparent) object.castShadow = true;
    });

    // Streetscape CC0 GLB props & trees are now unified inside KingdomBuildings.

    void darkSteel;
    void lightSteel;
  }

  /** Called when the hero's sword, lightning, or fire tornado hits the Training Dummy. */
  hitDummy(damage: number, fromPos: THREE.Vector3): { total5s: number; dps: number } {
    const dx = this.dummyPos.x - fromPos.x;
    const dz = this.dummyPos.z - fromPos.z;
    const len = Math.hypot(dx, dz) || 1;
    this.dummyWobbleDir.set(dx / len, dz / len);
    this.dummyWobbleAmp = Math.min(0.48, this.dummyWobbleAmp + 0.26);
    this.dummyWobblePhase = 0;
    this.dummyFlashTimer = 0.13;

    this.dpsLog.push({ t: this.elapsed, dmg: damage });
    this.pruneDps();
    const total5s = this.dpsLog.reduce((acc, e) => acc + e.dmg, 0);
    const span = this.dpsLog.length > 1 ? Math.max(1.0, this.elapsed - this.dpsLog[0].t) : 1.0;
    return { total5s, dps: Math.round(total5s / span) };
  }

  private pruneDps(): void {
    const cutoff = this.elapsed - 5.0;
    while (this.dpsLog.length > 0 && this.dpsLog[0].t < cutoff) {
      this.dpsLog.shift();
    }
  }

  setVisible(on: boolean): void {
    this.group.visible = on;
    if (!on) {
      this.dpsLog.length = 0;
      this.dummyWobbleAmp = 0;
      this.dummyPivot.rotation.set(0, 0, 0);
    }
  }

  setLighting(nightAmount: number, dt = 0): void {
    const target = THREE.MathUtils.clamp(nightAmount, 0, 1);
    this.nightAmount = dt > 0 ? THREE.MathUtils.damp(this.nightAmount, target, 6, dt) : target;
    this.buildings.setLighting(this.nightAmount);
    this.fountainWater.emissiveIntensity = 0.16 + this.nightAmount * 0.32;
    this.fountainLight.visible = this.nightAmount > 0.01;
    this.fountainLight.intensity = this.nightAmount * 6;
    for (const light of this.streetLamps) {
      light.visible = this.nightAmount > 0.04;
      light.intensity = this.nightAmount * 9.5;
    }
  }

  update(t: number, dt = 1 / 60): void {
    if (!this.group.visible) return;
    this.elapsed = t;

    const flicker = 0.85 + 0.26 * Math.sin(t * 14) + 0.12 * Math.cos(t * 23);
    this.flameCore.scale.set(0.95, flicker * 1.32, 0.95);
    this.flameCore.rotation.y = t * 2.5;

    this.fountainTime.value = t;

    // Gentle wind sway on Royal Avenue Banners
    for (let i = 0; i < this.bannerCloths.length; i++) {
      this.bannerCloths[i].rotation.x = Math.sin(t * 2.2 + i * 0.9) * 0.11;
      this.bannerCloths[i].rotation.y = Math.cos(t * 1.6 + i * 1.3) * 0.08;
    }

    // South Gate twin braziers
    for (let i = 0; i < this.southFlames.length; i++) {
      const f = this.southFlames[i];
      const sf = 0.88 + 0.24 * Math.sin(t * 15 + i * 2.1);
      f.scale.set(1, sf * 1.25, 1);
      f.rotation.y = t * 2.8 + i;
    }

    const forgeFlicker = 0.8 + 0.3 * Math.sin(t * 19 + 1.2);
    this.forgeGlow.scale.set(forgeFlicker, forgeFlicker * 1.2, forgeFlicker);
    this.forgeGlow.rotation.y = -t * 3.1;

    this.skyRingOuter.rotation.z = t * 0.12;
    this.skyRingInner.rotation.z = -t * 0.22;
    this.skyRingInner.rotation.y = Math.sin(t * 0.25) * 0.18;
    this.portalRingOuter.rotation.z = t * 0.55;
    this.portalRingInner.rotation.z = -t * 0.95;
    this.portalRingInner.rotation.y = Math.sin(t * 0.75) * 0.42;
    this.portalVortex.update(t);
    this.memorialGem.rotation.y = t * 1.8;
    this.memorialGem.position.y = 4.05 + Math.sin(t * 3.0) * 0.14;
    this.secretRing.rotation.y = t * 1.4;
    this.secretRing.rotation.x = Math.sin(t * 2.1) * 0.45;

    // Animate golden citadel motes
    for (let i = 0; i < MOTE_COUNT; i++) {
      const s = this.moteSeeds[i];
      const ang = t * s.speed + s.phase;
      this.dummyObj.position.set(
        s.x + Math.cos(ang) * s.radius,
        s.y + Math.sin(ang * 1.3) * 0.45,
        s.z + Math.sin(ang) * s.radius,
      );
      const sc = 0.65 + 0.45 * Math.sin(t * 3.2 + s.phase);
      this.dummyObj.scale.setScalar(sc);
      this.dummyObj.rotation.set(t + s.phase, t * 1.3, 0);
      this.dummyObj.updateMatrix();
      this.motesMesh.setMatrixAt(i, this.dummyObj.matrix);
    }
    this.motesMesh.instanceMatrix.needsUpdate = true;

    // Animate fountain rising water-sparkle arcs
    for (let i = 0; i < DROPLET_COUNT; i++) {
      const u = (t * 0.85 + i / DROPLET_COUNT) % 1;
      const a = (i / DROPLET_COUNT) * Math.PI * 2 + t * 0.3;
      const r = 0.5 + u * 0.91;
      const y = 0.46 + Math.sin(u * Math.PI) * 1.2;
      this.dummyObj.position.set(this.campfirePos.x + Math.cos(a) * r, y, this.campfirePos.z + Math.sin(a) * r);
      this.dummyObj.scale.setScalar(Math.sin(u * Math.PI) * 1.15);
      this.dummyObj.rotation.set(0, a, 0);
      this.dummyObj.updateMatrix();
      this.dropletsMesh.setMatrixAt(i, this.dummyObj.matrix);
    }
    this.dropletsMesh.instanceMatrix.needsUpdate = true;

    this.buildings.update(t);

    // Training dummy spring wobble & hit flash
    if (this.dummyWobbleAmp > 0.002) {
      this.dummyWobblePhase += dt * 24;
      const sway = Math.sin(this.dummyWobblePhase) * this.dummyWobbleAmp;
      this.dummyPivot.rotation.x = this.dummyWobbleDir.y * sway;
      this.dummyPivot.rotation.z = -this.dummyWobbleDir.x * sway;
      this.dummyWobbleAmp *= Math.exp(-dt * 6.5);
    } else {
      this.dummyPivot.rotation.set(0, 0, 0);
    }

    if (this.dummyFlashTimer > 0) {
      this.dummyFlashTimer = Math.max(0, this.dummyFlashTimer - dt);
      const flash = this.dummyFlashTimer > 0;
      for (let i = 0; i < this.dummyMats.length; i++) {
        if (flash) this.dummyMats[i].color.setRGB(1, 0.85, 0.35);
        else this.dummyMats[i].color.copy(this.dummyBaseColors[i]);
      }
    }
  }

  dispose(): void {
    this.disposed = true;
    this.assets.dispose();
    this.buildings.dispose();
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
