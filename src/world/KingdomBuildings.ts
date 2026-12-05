// Dawnstar Citadel architecture, street props and fallback facades.

import * as THREE from 'three';
import {
  KINGDOM_BANNERS,
  KINGDOM_BARRELS,
  KINGDOM_BUILDINGS,
  KINGDOM_LAMPS,
  KINGDOM_LANDMARKS,
  KINGDOM_TREES,
  getTrainingFencePosts,
  type BuildingSpec,
} from '../authoring/kingdomLayout';
import { kingdomTerrainY } from '../authoring/kingdom';
import { getArchitecturalMaterials, type ArchMaterialSet } from './ArchitecturalTextures';
import { EnvironmentAssets, type EnvPlacement } from './EnvAssetKit';

/** Creates an exact UV-mapped triangular gable-roof prism along local Z (width w, peak h, depth d). */
function createGableRoofGeo(w: number, h: number, d: number): THREE.BufferGeometry {
  const hw = w * 0.5;
  const hd = d * 0.5;
  const slopeLen = Math.hypot(hw, h);

  const verts = new Float32Array([
    // Left slope (x <= 0)
    -hw, 0, hd,   0, h, hd,   0, h, -hd,
    -hw, 0, hd,   0, h, -hd, -hw, 0, -hd,
    // Right slope (x >= 0)
     hw, 0, -hd,  0, h, -hd,  0, h, hd,
     hw, 0, -hd,  0, h, hd,   hw, 0, hd,
    // Front gable (+z)
    -hw, 0, hd,   hw, 0, hd,  0, h, hd,
    // Back gable (-z)
     hw, 0, -hd, -hw, 0, -hd, 0, h, -hd,
    // Underside eave closure
    -hw, 0, -hd,  hw, 0, -hd, hw, 0, hd,
    -hw, 0, -hd,  hw, 0, hd, -hw, 0, hd,
  ]);

  const uTile = Math.max(1, d * 0.42);
  const vTile = Math.max(1, slopeLen * 0.45);
  const uvs = new Float32Array([
    // Left slope
    0, 0,       0, vTile,      uTile, vTile,
    0, 0,       uTile, vTile,  uTile, 0,
    // Right slope
    uTile, 0,   uTile, vTile,  0, vTile,
    uTile, 0,   0, vTile,      0, 0,
    // Front gable
    0, 0,       1, 0,          0.5, 0.8,
    // Back gable
    0, 0,       1, 0,          0.5, 0.8,
    // Underside
    0, 0,       1, 0,          1, 1,
    0, 0,       1, 1,          0, 1,
  ]);

  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(verts, 3));
  geo.setAttribute('uv', new THREE.BufferAttribute(uvs, 2));
  geo.computeVertexNormals();
  return geo;
}

function addBox(
  parent: THREE.Object3D,
  w: number,
  h: number,
  d: number,
  mat: THREE.Material,
  x: number,
  y: number,
  z: number,
  rotX = 0,
  rotY = 0,
  rotZ = 0,
): THREE.Mesh {
  const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat);
  m.position.set(x, y, z);
  if (rotX || rotY || rotZ) m.rotation.set(rotX, rotY, rotZ);
  parent.add(m);
  return m;
}

function addWindowWithFlowerBox(
  parent: THREE.Object3D,
  mats: ArchMaterialSet,
  x: number,
  y: number,
  z: number,
  rotY: number,
  withFlowers: boolean,
): void {
  const g = new THREE.Group();
  g.position.set(x, y, z);
  g.rotation.y = rotY;

  // Timber frame + glowing leaded pane
  addBox(g, 0.72, 0.82, 0.1, mats.timber, 0, 0, 0);
  addBox(g, 0.56, 0.66, 0.12, mats.windowGlow, 0, 0, 0.02);
  // Subtle overhanging window hood
  addBox(g, 0.84, 0.08, 0.22, mats.timber, 0, 0.44, 0.07);
  // Sill
  addBox(g, 0.8, 0.08, 0.18, mats.timber, 0, -0.43, 0.05);

  if (withFlowers) {
    // Timber flower box with foliage & crimson/gold blossoms
    addBox(g, 0.74, 0.18, 0.24, mats.timber, 0, -0.55, 0.13);
    addBox(g, 0.64, 0.14, 0.18, mats.foliage, 0, -0.42, 0.14);
    for (let i = -1; i <= 1; i++) {
      const bloom = new THREE.Mesh(
        new THREE.DodecahedronGeometry(0.065, 0),
        i === 0 ? mats.flowerGold : mats.flowerRed,
      );
      bloom.position.set(i * 0.2, -0.34, 0.16);
      g.add(bloom);
    }
  }
  parent.add(g);
}

export class KingdomBuildings {
  readonly group = new THREE.Group();
  private readonly assets = new EnvironmentAssets();
  private disposed = false;
  private readonly animatedBanners: Array<{ mesh: THREE.Mesh; phase: number; baseRotX: number }> = [];
  private readonly ownedGeos: THREE.BufferGeometry[] = [];
  private readonly ownedMats: THREE.Material[] = [];
  private readonly windowLights = new Set<THREE.MeshStandardMaterial>();
  private readonly streetLights: THREE.PointLight[] = [];
  private readonly lampGlow = new THREE.MeshBasicMaterial({ color: 0x78573f });
  private readonly lampPoolPower = { value: 0 };
  private readonly lampPools = new THREE.Group();
  private nightAmount = 0;

  constructor() {
    const mats = getArchitecturalMaterials();
    this.ownedMats.push(this.lampGlow);
    this.windowLights.add(mats.windowGlow);
    mats.windowGlow.emissiveIntensity = 0.06;

    // ---- 1. Nine Detailed Medieval Half-Timber Buildings (with automatic custom .glb override) ----
    for (const b of KINGDOM_BUILDINGS) {
      const holder = new THREE.Group();
      holder.position.set(b.x, 0, b.z);
      holder.rotation.y = b.yaw;
      this.group.add(holder);

      const procedural = this.buildDetailedBuilding(b, mats);
      // Prefer authored Quaternius GLBs; keep the procedural facade hidden until a load fails.
      procedural.visible = false;
      holder.add(procedural);

      // The original footprint and yaw still drive each authored GLB.
      void (async () => {
        const custom =
          (await this.assets.fitted(`building-${b.id}`, { w: b.w + 0.6, h: b.h + 2.2, d: b.d + 0.6 })) ??
          (await this.assets.fitted(`building-${b.kind}`, { w: b.w + 0.6, h: b.h + 2.2, d: b.d + 0.6 }));
        if (this.disposed) return;
        if (custom) {
          custom.traverse((object) => {
            if (!(object instanceof THREE.Mesh)) return;
            for (const material of [object.material].flat()) {
              if (!(material instanceof THREE.MeshStandardMaterial) || !/WindowGlass/i.test(material.name)) continue;
              material.emissiveIntensity = 0.08 + this.nightAmount * 2.7;
              this.windowLights.add(material);
            }
          });
          holder.add(custom);
        } else {
          procedural.visible = true;
        }
      })();
      if (b.kind === 'tavern') this.addTavernSign(holder, b, mats);
    }

    // ---- 2. Citadel Watchtower & Gatehouse Roof Spires (Tiled Cones + Battlement Collars + Gold Finials) ----
    const addTowerRoof = (cx: number, baseY: number, cz: number, radius: number, height: number, mat: THREE.Material) => {
      const collar = new THREE.Mesh(new THREE.CylinderGeometry(radius * 0.88, radius * 0.92, 0.38, 8), mats.stone);
      collar.position.set(cx, baseY + 0.18, cz);
      const cone = new THREE.Mesh(new THREE.ConeGeometry(radius, height, 4), mat);
      cone.rotation.y = Math.PI / 4;
      cone.position.set(cx, baseY + 0.34 + height * 0.5, cz);
      const spirePole = new THREE.Mesh(new THREE.CylinderGeometry(0.05, 0.08, 0.72, 6), mats.iron);
      spirePole.position.set(cx, baseY + 0.34 + height + 0.25, cz);
      const finial = new THREE.Mesh(new THREE.OctahedronGeometry(0.28, 0), mats.goldMetal);
      finial.position.set(cx, baseY + 0.34 + height + 0.64, cz);
      this.group.add(collar, cone, spirePole, finial);
    };

    // 4 Corner Watchtower roofs (+-24.1, 6.45, +-24.1)
    for (const sx of [-1, 1]) {
      for (const sz of [-1, 1]) {
        addTowerRoof(sx * 24.1, 6.45, sz * 24.1, 3.55, 3.85, mats.roofSlate);
      }
    }
    // Twin South Gate Tower roofs (+-4.5, 6.02, 23.6)
    for (const sx of [-4.5, 4.5]) {
      addTowerRoof(sx, 6.02, 23.6, 2.55, 3.05, mats.roofCrimson);
    }
    // East & West Flank Guard Turret roofs (+-24.8, 5.2, -1.5)
    for (const sx of [-24.8, 24.8]) {
      addTowerRoof(sx, 5.2, -1.5, 2.35, 2.7, mats.roofSlate);
    }
    // Twin golden braziers atop North Triumphal Arch piers
    for (const sx of [-4.3, 4.3]) {
      const bowl = new THREE.Mesh(new THREE.CylinderGeometry(0.48, 0.68, 0.46, 8), mats.goldMetal);
      bowl.position.set(sx, KINGDOM_LANDMARKS.portalPos.y + 6.75, -18.8);
      const flame = new THREE.Mesh(new THREE.OctahedronGeometry(0.38, 0), this.lampGlow);
      flame.position.set(sx, KINGDOM_LANDMARKS.portalPos.y + 7.28, -18.8);
      this.group.add(bowl, flame);
    }

    // ---- 3. Wrought-Iron Street Lamps along Avenues ----
    const lampPoolGeo = new THREE.CircleGeometry(2.45, 18);
    lampPoolGeo.rotateX(-Math.PI / 2);
    this.ownedGeos.push(lampPoolGeo);
    const lampPoolMat = new THREE.ShaderMaterial({
      uniforms: { power: this.lampPoolPower },
      transparent: true,
      blending: THREE.AdditiveBlending,
      depthWrite: false,
      vertexShader: /* glsl */ `
        varying vec2 lampUv;
        void main() {
          lampUv = uv * 2.0 - 1.0;
          gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
        }
      `,
      fragmentShader: /* glsl */ `
        uniform float power;
        varying vec2 lampUv;
        void main() {
          float glow = max(1.0 - dot(lampUv, lampUv), 0.0);
          gl_FragColor = vec4(1.0, 0.46, 0.13, glow * glow * power);
        }
      `,
    });
    this.ownedMats.push(lampPoolMat);
    this.lampPools.name = 'Avenue lamp light pools';
    this.lampPools.visible = false;
    this.group.add(this.lampPools);

    for (const l of KINGDOM_LAMPS) {
      const lg = new THREE.Group();
      lg.position.set(l.x, l.y, l.z);
      addBox(lg, 0.42, 0.34, 0.42, mats.stone, 0, 0.17, 0);
      const post = new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.085, 2.65, 8), mats.iron);
      post.position.set(0, 1.48, 0);
      lg.add(post);
      // Curved bracket arm
      addBox(lg, 0.56, 0.07, 0.07, mats.iron, 0.22, 2.74, 0);
      addBox(lg, 0.06, 0.38, 0.06, mats.iron, 0.14, 2.54, 0, 0, 0, -0.68);
      // Hanging lantern housing + warm core
      const lantern = new THREE.Mesh(new THREE.CylinderGeometry(0.15, 0.11, 0.36, 6), this.lampGlow);
      lantern.position.set(0.42, 2.46, 0);
      const cap = new THREE.Mesh(new THREE.ConeGeometry(0.22, 0.18, 6), mats.iron);
      cap.position.set(0.42, 2.71, 0);
      lg.add(lantern, cap);
      this.group.add(lg);

      const pool = new THREE.Mesh(lampPoolGeo, lampPoolMat);
      pool.position.set(l.x + 0.35, l.y + 0.05, l.z);
      this.lampPools.add(pool);

      // The plaza and market lamps light nearby meshes. The remaining lamps use ground pools.
      if ((l.x === -4.2 && l.z === 4.2) || (l.x === -9.5 && l.z === 3.4)) {
        const light = new THREE.PointLight(0xffa956, 0, 6, 2);
        light.position.copy(lantern.position);
        light.visible = false;
        lg.add(light);
        this.streetLights.push(light);
      }
    }

    // ---- 4. Avenue and countryside trees ----
    const treePlacements: EnvPlacement[] = [];
    const treeShadowGeo = new THREE.CircleGeometry(1.55, 16);
    treeShadowGeo.rotateX(-Math.PI / 2);
    this.ownedGeos.push(treeShadowGeo);
    const treeShadowMat = new THREE.MeshBasicMaterial({
      color: 0x0b0e18,
      transparent: true,
      opacity: 0.32,
      depthWrite: false,
    });
    this.ownedMats.push(treeShadowMat);

    for (let idx = 0; idx < KINGDOM_TREES.length; idx++) {
      const t = KINGDOM_TREES[idx];
      const baseY = t.inside ? 0 : kingdomTerrainY(t.x, t.z) - 0.12;
      if (t.inside) {
        // Neat stone planter ring + soil bed + contact shadow around avenue trees
        const rim = new THREE.Mesh(new THREE.CylinderGeometry(0.84 * t.scale, 0.92 * t.scale, 0.32, 8), mats.stone);
        rim.position.set(t.x, baseY + 0.16, t.z);
        this.group.add(rim);
        const sh = new THREE.Mesh(treeShadowGeo, treeShadowMat);
        sh.scale.setScalar(t.scale);
        sh.position.set(t.x, 0.04, t.z);
        this.group.add(sh);
      }
      treePlacements.push({
        asset: idx % 3 === 1 ? 'oak-spread' : 'oak-canopy',
        x: t.x,
        y: t.inside ? baseY + 0.24 : baseY,
        z: t.z,
        yaw: (idx * 1.37) % (Math.PI * 2),
        targetHeight: (t.inside ? 4.4 : 5.8) * t.scale,
        tint: idx % 4 === 0 ? 0xf2f7e4 : idx % 4 === 2 ? 0xdbeed6 : undefined,
        castShadow: t.inside,
      });
    }

    // Rich CC0 Market Stalls, Carts, Royal Avenue Stone Pillars & Fountain Hedges
    const streetProps: EnvPlacement[] = [
      // West Market & Armory Street
      { asset: 'village-stall-cloth', x: -11.4, z: 6.2, yaw: Math.PI / 2, targetHeight: 2.75 },
      { asset: 'village-stall-board', x: -11.4, z: -6.4, yaw: Math.PI / 2, targetHeight: 2.75 },
      { asset: 'village-wagon', x: -8.6, z: 14.5, yaw: 0.85, targetHeight: 1.48 },
      // East Guild & Market Corner
      { asset: 'village-stall-board', x: 11.4, z: 8.6, yaw: -Math.PI / 2, targetHeight: 2.75 },
      { asset: 'village-stall-cloth', x: 11.4, z: 13.0, yaw: -Math.PI / 2, targetHeight: 2.65 },
      { asset: 'village-wagon', x: 9.2, z: 14.8, yaw: -0.65, targetHeight: 1.2 },
      { asset: 'village-crate', x: -9.1, z: 14, yaw: 0.56, targetHeight: 0.65 },
      { asset: 'village-bench', x: 12.0, z: 11.5, yaw: -Math.PI / 2, targetHeight: 0.64 },
      // Fountain Plaza Formal Hedges
      { asset: 'shrub-flowers', x: -5.8, z: 0, yaw: Math.PI / 2, targetHeight: 1.15 },
      { asset: 'shrub-flowers', x: 5.8, z: 0, yaw: Math.PI / 2, targetHeight: 1.15 },
      { asset: 'shrub-flowers', x: -5.6, z: -13.2, yaw: 0, targetHeight: 1.1 },
      { asset: 'shrub-flowers', x: 5.6, z: -13.2, yaw: 0, targetHeight: 1.1 },
      // Ceremonial Carved Stone Pillars flanking the North Royal Steps
      { asset: 'castle-pillar', x: -6.1, z: -11.6, yaw: 0, targetHeight: 3.1 },
      { asset: 'castle-pillar', x: 6.1, z: -11.6, yaw: 0, targetHeight: 3.1 },
      // Garden accent boulders outside the walls for organic silhouette
      { asset: 'boulder-moss', x: -29.5, z: 18.0, y: kingdomTerrainY(-29.5, 18.0) - 0.15, yaw: 0.5, targetHeight: 2.4 },
      { asset: 'boulder-moss', x: 29.5, z: 16.5, y: kingdomTerrainY(29.5, 16.5) - 0.15, yaw: 1.4, targetHeight: 2.5 },
      { asset: 'boulder-moss', x: -28.0, z: -20.0, y: kingdomTerrainY(-28.0, -20.0) - 0.15, yaw: 2.1, targetHeight: 2.7 },
      { asset: 'boulder-moss', x: 28.5, z: -19.5, y: kingdomTerrainY(28.5, -19.5) - 0.15, yaw: 0.8, targetHeight: 2.6 },
    ];

    const envGroup = new THREE.Group();
    this.group.add(envGroup);
    void this.assets.populate(envGroup, [...treePlacements, ...streetProps]);

    // ---- 5. East Training Yard Wooden Fence Rails & Weapon Racks ----
    const fencePosts = getTrainingFencePosts();
    for (let i = 0; i < fencePosts.length; i++) {
      const a = fencePosts[i];
      const post = new THREE.Mesh(new THREE.CylinderGeometry(0.12, 0.14, 1.14, 8), mats.timber);
      post.position.set(a.x, 0.57, a.z);
      this.group.add(post);
      const b = fencePosts[(i + 1) % fencePosts.length];
      const dist = Math.hypot(b.x - a.x, b.z - a.z);
      if (dist < 2.6) {
        const mx = (a.x + b.x) * 0.5;
        const mz = (a.z + b.z) * 0.5;
        const yaw = Math.atan2(b.x - a.x, b.z - a.z);
        addBox(this.group, 0.1, 0.11, dist, mats.timber, mx, 0.86, mz, 0, yaw, 0);
        addBox(this.group, 0.1, 0.11, dist, mats.timber, mx, 0.45, mz, 0, yaw, 0);
      }
    }

    const addWeaponRack = (rx: number, rz: number, yaw: number) => {
      const g = new THREE.Group();
      g.position.set(rx, 0, rz);
      g.rotation.y = yaw;
      addBox(g, 1.56, 0.14, 0.48, mats.timber, 0, 0.07, 0);
      addBox(g, 0.12, 1.32, 0.12, mats.timber, -0.64, 0.68, 0);
      addBox(g, 0.12, 1.32, 0.12, mats.timber, 0.64, 0.68, 0);
      addBox(g, 1.46, 0.12, 0.12, mats.timber, 0, 1.24, 0);
      addBox(g, 0.07, 1.72, 0.04, mats.iron, -0.34, 0.92, 0.08, 0.18, 0, 0);
      addBox(g, 0.07, 1.82, 0.04, mats.iron, 0.04, 0.96, 0.08, 0.15, 0, 0);
      const shield = new THREE.Mesh(new THREE.CylinderGeometry(0.38, 0.38, 0.08, 12), mats.roofCrimson);
      shield.rotation.x = Math.PI / 2;
      shield.position.set(0.38, 0.74, 0.13);
      const boss = new THREE.Mesh(new THREE.SphereGeometry(0.11, 8, 6), mats.goldMetal);
      boss.position.set(0.38, 0.74, 0.17);
      g.add(shield, boss);
      this.group.add(g);
    };
    addWeaponRack(19.6, -1.5, -Math.PI / 2);
    addWeaponRack(-15.6, -5.1, 0.35);

    // ---- 6. Iron-Banded Oak Barrels & Supply Crates ----
    for (const br of KINGDOM_BARRELS) {
      const bg = new THREE.Group();
      bg.position.set(br.x, 0, br.z);
      const addBarrel = (ox: number, oz: number, h = 0.6) => {
        const body = new THREE.Mesh(new THREE.CylinderGeometry(0.29, 0.26, h, 10), mats.timber);
        body.position.set(ox, h * 0.5, oz);
        const band1 = new THREE.Mesh(new THREE.CylinderGeometry(0.305, 0.305, 0.06, 10), mats.iron);
        band1.position.set(ox, h * 0.72, oz);
        const band2 = new THREE.Mesh(new THREE.CylinderGeometry(0.29, 0.29, 0.06, 10), mats.iron);
        band2.position.set(ox, h * 0.24, oz);
        bg.add(body, band1, band2);
      };
      addBarrel(0, 0, 0.62);
      if (br.count >= 2) {
        const ox = Math.cos(br.yaw) * 0.64;
        const oz = Math.sin(br.yaw) * 0.64;
        addBox(bg, 0.58, 0.5, 0.58, mats.timber, ox, 0.25, oz, 0, br.yaw, 0);
        addBox(bg, 0.6, 0.06, 0.6, mats.iron, ox, 0.48, oz, 0, br.yaw, 0);
      }
      if (br.count >= 3) {
        const ox = -Math.sin(br.yaw) * 0.58;
        const oz = Math.cos(br.yaw) * 0.58;
        addBarrel(ox, oz, 0.56);
      }
      this.group.add(bg);
    }

    // ---- 7. Royal Banners with Animated Cloth ----
    const clothGeo = new THREE.BoxGeometry(0.86, 2.05, 0.05);
    this.ownedGeos.push(clothGeo);
    for (let i = 0; i < KINGDOM_BANNERS.length; i++) {
      const bn = KINGDOM_BANNERS[i];
      const h = bn.tall ? 4.8 : 3.6;
      const ox = Math.sin(bn.yaw) * 0.14;
      const oz = Math.cos(bn.yaw) * 0.14;
      const pole = new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.08, h, 8), mats.iron);
      pole.position.set(bn.x, bn.y + h * 0.5, bn.z);
      const bar = new THREE.Mesh(new THREE.BoxGeometry(0.98, 0.1, 0.1), mats.goldMetal);
      bar.position.set(bn.x + ox, bn.y + h - 0.18, bn.z + oz);
      bar.rotation.y = bn.yaw;
      const finial = new THREE.Mesh(new THREE.OctahedronGeometry(0.16, 0), mats.goldMetal);
      finial.position.set(bn.x, bn.y + h + 0.12, bn.z);
      this.group.add(pole, bar, finial);

      const cloth = new THREE.Mesh(clothGeo, mats.bannerCrimson);
      cloth.rotation.order = 'YXZ';
      cloth.position.set(bn.x + ox, bn.y + h - 1.24, bn.z + oz);
      cloth.rotation.y = bn.yaw;
      // Gold trim emblem on banner
      const emblem = new THREE.Mesh(new THREE.OctahedronGeometry(0.18, 0), mats.goldMetal);
      emblem.scale.set(1, 1, 0.25);
      emblem.position.set(0, 0.2, 0.04);
      cloth.add(emblem);
      this.group.add(cloth);
      this.animatedBanners.push({ mesh: cloth, phase: i * 1.15, baseRotX: 0 });
    }
  }

  private buildDetailedBuilding(b: BuildingSpec, mats: ArchMaterialSet): THREE.Group {
    const g = new THREE.Group();
    const roofMat = b.roof === 'crimson' ? mats.roofCrimson : b.roof === 'gold' ? mats.roofGold : mats.roofSlate;

    if (b.kind === 'smithy_shed') {
      const postH = 2.95;
      for (const sx of [-1.88, 1.88]) {
        for (const sz of [-1.28, 1.28]) {
          // Stone plinth + heavy oak post + diagonal knee braces
          addBox(g, 0.44, 0.34, 0.44, mats.stone, sx, 0.17, sz);
          addBox(g, 0.26, postH, 0.26, mats.timber, sx, postH * 0.5, sz);
          addBox(g, 0.14, 0.72, 0.14, mats.timber, sx - Math.sign(sx) * 0.26, postH - 0.28, sz, 0, 0, Math.sign(sx) * 0.72);
        }
      }
      // Overhead timber beams
      addBox(g, 4.2, 0.24, 0.26, mats.timber, 0, postH + 0.1, -1.28);
      addBox(g, 4.2, 0.24, 0.26, mats.timber, 0, postH + 0.1, 1.28);
      addBox(g, 0.24, 0.22, 3.0, mats.timber, -1.88, postH + 0.1, 0);
      addBox(g, 0.24, 0.22, 3.0, mats.timber, 1.88, postH + 0.1, 0);
      // Tiled pitched roof + ridge beam
      const roofGeo = createGableRoofGeo(b.w + 0.55, 1.28, b.d + 0.45);
      this.ownedGeos.push(roofGeo);
      const roof = new THREE.Mesh(roofGeo, roofMat);
      roof.position.set(0, postH + 0.2, 0);
      g.add(roof);
      addBox(g, 0.24, 0.22, b.d + 0.58, mats.timber, 0, postH + 1.48, 0);
      // Stone forge chimney hood on back slope
      addBox(g, 0.95, 2.3, 0.95, mats.stone, 0, postH + 1.05, -0.75);
      addBox(g, 1.15, 0.2, 1.15, mats.stone, 0, postH + 2.24, -0.75);
      // Quenching water trough alongside the smithy
      addBox(g, 1.18, 0.56, 0.72, mats.timber, -2.4, 0.28, 1.9);
      addBox(g, 0.98, 0.08, 0.54, mats.water, -2.4, 0.53, 1.9);
      return g;
    }

    // 1. Stone Masonry Foundation Plinth & Front Stone Steps
    const plinthH = 0.62;
    addBox(g, b.w + 0.34, plinthH, b.d + 0.34, mats.stone, 0, plinthH * 0.5, 0);
    addBox(g, 1.56, 0.24, 0.78, mats.stone, 0, 0.12, b.d * 0.5 + 0.48);
    addBox(g, 1.32, 0.24, 0.46, mats.stone, 0, 0.36, b.d * 0.5 + 0.32);

    // 2. Ground Floor Half-Timber Plaster Body + Corner Oak Posts
    const firstH = b.h * 0.55;
    const bodyY = plinthH + firstH * 0.5;
    addBox(g, b.w, firstH, b.d, mats.plaster, 0, bodyY, 0);

    for (const sx of [-1, 1]) {
      for (const sz of [-1, 1]) {
        addBox(g, 0.28, firstH + 0.08, 0.28, mats.timber, sx * (b.w * 0.5 - 0.02), bodyY, sz * (b.d * 0.5 - 0.02));
      }
    }

    // 3. Overhanging Second Story (Medieval Jetty) with Timber Belt & Support Corbels
    const upperBaseY = plinthH + firstH;
    addBox(g, b.w + 0.38, 0.24, b.d + 0.38, mats.timber, 0, upperBaseY, 0);
    // Decorative corbel brackets under the jetty overhang
    for (const cx of [-b.w * 0.36, 0, b.w * 0.36]) {
      addBox(g, 0.18, 0.36, 0.32, mats.timber, cx, upperBaseY - 0.22, b.d * 0.5 + 0.08, 0.35, 0, 0);
      addBox(g, 0.18, 0.36, 0.32, mats.timber, cx, upperBaseY - 0.22, -b.d * 0.5 - 0.08, -0.35, 0, 0);
    }

    const secondH = b.h * 0.45;
    const w2 = b.w + 0.34;
    const d2 = b.d + 0.34;
    const secondY = upperBaseY + 0.12 + secondH * 0.5;
    addBox(g, w2, secondH, d2, mats.plaster, 0, secondY, 0);

    for (const sx of [-1, 1]) {
      for (const sz of [-1, 1]) {
        addBox(g, 0.24, secondH + 0.04, 0.24, mats.timber, sx * (w2 * 0.5 - 0.02), secondY, sz * (d2 * 0.5 - 0.02));
      }
    }
    // Top eave timber trim
    addBox(g, w2 + 0.16, 0.18, d2 + 0.16, mats.timber, 0, upperBaseY + 0.12 + secondH, 0);

    // 4. Steep Fish-Scale Tiled Gable Roof + Ridge Beam + Dormer Window + Stone Chimney
    const roofBaseY = upperBaseY + 0.14 + secondH;
    const roofH = Math.max(1.9, b.w * 0.45);
    const roofGeo = createGableRoofGeo(w2 + 0.72, roofH, d2 + 0.64);
    this.ownedGeos.push(roofGeo);
    const roofMesh = new THREE.Mesh(roofGeo, roofMat);
    roofMesh.position.set(0, roofBaseY, 0);
    g.add(roofMesh);

    // Timber ridge beam & golden roof-ridge finials
    addBox(g, 0.24, 0.24, d2 + 0.78, mats.timber, 0, roofBaseY + roofH + 0.05, 0);
    const ridgeCapF = new THREE.Mesh(new THREE.OctahedronGeometry(0.18, 0), mats.goldMetal);
    ridgeCapF.position.set(0, roofBaseY + roofH + 0.26, d2 * 0.5 + 0.36);
    const ridgeCapB = ridgeCapF.clone();
    ridgeCapB.position.z = -d2 * 0.5 - 0.36;
    g.add(ridgeCapF, ridgeCapB);

    // Side Dormer Window peeking out of the pitched roof
    const dormer = new THREE.Group();
    dormer.position.set(w2 * 0.28, roofBaseY + roofH * 0.42, 0.25);
    addBox(dormer, 0.92, 0.78, 0.92, mats.plaster, 0, 0, 0);
    addBox(dormer, 0.12, 0.52, 0.48, mats.windowGlow, 0.44, 0.02, 0);
    const dormerRoofGeo = createGableRoofGeo(1.12, 0.55, 1.18);
    this.ownedGeos.push(dormerRoofGeo);
    const dormerRoof = new THREE.Mesh(dormerRoofGeo, roofMat);
    dormerRoof.rotation.y = Math.PI / 2;
    dormerRoof.position.set(0.06, 0.39, 0);
    dormer.add(dormerRoof);
    g.add(dormer);

    // Stone Masonry Chimney with Cap
    addBox(g, 0.72, roofH + 1.05, 0.72, mats.stone, -w2 * 0.26, roofBaseY + (roofH + 1.05) * 0.5 - 0.12, -d2 * 0.22);
    addBox(g, 0.88, 0.18, 0.88, mats.stone, -w2 * 0.26, roofBaseY + roofH + 0.95, -d2 * 0.22);

    // 5. Heavy Oak Front Door + Porch Canopy + Warm Leaded-Glass Windows with Flower Boxes
    addBox(g, 1.08, 1.62, 0.18, mats.door, 0, plinthH + 0.81, b.d * 0.5 + 0.06);
    addBox(g, 1.32, 0.18, 0.28, mats.timber, 0, plinthH + 1.66, b.d * 0.5 + 0.1);
    // Small porch gable hood above non-shop doors
    if (b.kind !== 'shop') {
      addBox(g, 1.68, 0.12, 0.84, roofMat, 0, plinthH + 1.86, b.d * 0.5 + 0.38, 0.26, 0, 0);
    }

    // Second-floor front windows (with flower boxes!)
    for (const wx of [-w2 * 0.26, w2 * 0.26]) {
      addWindowWithFlowerBox(g, mats, wx, secondY + 0.05, d2 * 0.5 + 0.04, 0, true);
    }
    // Side windows
    addWindowWithFlowerBox(g, mats, -w2 * 0.5 - 0.04, secondY + 0.05, 0, -Math.PI / 2, false);
    addWindowWithFlowerBox(g, mats, w2 * 0.5 + 0.04, secondY + 0.05, 0, Math.PI / 2, false);
    // Ground-floor flank window
    if (b.w >= 5.0) {
      addWindowWithFlowerBox(g, mats, -b.w * 0.32, bodyY + 0.08, b.d * 0.5 + 0.04, 0, true);
    }

    // 6. Variant Architectural Storytelling Accents
    if (b.kind === 'shop') {
      // Striped crimson-and-cream market awning + display counter
      addBox(g, b.w * 0.78, 0.14, 1.18, mats.awningStripe, 0, plinthH + 1.82, b.d * 0.5 + 0.58, 0.28, 0, 0);
      addBox(g, b.w * 0.56, 0.56, 0.68, mats.timber, -b.w * 0.16, plinthH + 0.28, b.d * 0.5 + 0.52);
    } else if (b.kind === 'tavern') {
      // Wrought-iron hanging tavern bracket + gilded mug/crest signboard + outdoor bench
      addBox(g, 0.1, 0.1, 1.05, mats.iron, b.w * 0.36, plinthH + 2.02, b.d * 0.5 + 0.52);
      addBox(g, 0.08, 0.56, 0.58, mats.goldMetal, b.w * 0.36, plinthH + 1.62, b.d * 0.5 + 0.78);
      addBox(g, 1.45, 0.12, 0.42, mats.timber, -b.w * 0.28, 0.44, b.d * 0.5 + 0.52);
      addBox(g, 0.14, 0.42, 0.36, mats.timber, -b.w * 0.28 - 0.55, 0.21, b.d * 0.5 + 0.52);
      addBox(g, 0.14, 0.42, 0.36, mats.timber, -b.w * 0.28 + 0.55, 0.21, b.d * 0.5 + 0.52);
    } else if (b.kind === 'barracks') {
      // Twin royal crimson war banners & gilded knight shields flanking the entrance
      for (const sx of [-b.w * 0.3, b.w * 0.3]) {
        addBox(g, 0.62, 1.05, 0.1, mats.bannerCrimson, sx, plinthH + 1.18, b.d * 0.5 + 0.08);
        const crest = new THREE.Mesh(new THREE.OctahedronGeometry(0.18, 0), mats.goldMetal);
        crest.scale.set(1, 1, 0.3);
        crest.position.set(sx, plinthH + 1.32, b.d * 0.5 + 0.15);
        g.add(crest);
      }
    }

    return g;
  }

  private addTavernSign(holder: THREE.Group, building: BuildingSpec, mats: ArchMaterialSet): void {
    const sign = new THREE.Group();
    sign.name = 'Tavern hanging sign';
    sign.position.set(building.w * 0.35, 2.5, building.d * 0.5 + 0.48);
    const signCrest = new THREE.MeshStandardMaterial({
      color: 0xc68e48, emissive: 0xffa03e, emissiveIntensity: 0.08, roughness: 0.65, metalness: 0.25,
    });
    this.ownedMats.push(signCrest);
    this.windowLights.add(signCrest);
    addBox(sign, 0.09, 0.09, 0.72, mats.iron, 0, 0.32, -0.29);
    addBox(sign, 0.09, 0.58, 0.69, mats.timber, 0, -0.04, 0);
    for (const side of [-1, 1]) {
      const crest = new THREE.Mesh(new THREE.OctahedronGeometry(0.18, 0), signCrest);
      crest.scale.x = 0.14;
      crest.position.set(side * 0.05, -0.04, 0);
      sign.add(crest);
    }
    holder.add(sign);
  }

  setLighting(nightAmount: number): void {
    this.nightAmount = nightAmount;
    this.lampGlow.color.setRGB(0.27 + nightAmount * 1.32, 0.18 + nightAmount * 0.72, 0.095 + nightAmount * 0.19);
    this.lampPools.visible = nightAmount > 0.01;
    this.lampPoolPower.value = nightAmount * 0.23;
    for (const material of this.windowLights) material.emissiveIntensity = 0.08 + nightAmount * 2.7;
    for (const light of this.streetLights) {
      light.visible = this.lampPools.visible;
      light.intensity = nightAmount * 19;
    }
  }

  update(t: number): void {
    for (const b of this.animatedBanners) {
      b.mesh.rotation.x = b.baseRotX + Math.sin(t * 2.5 + b.phase) * 0.09;
    }
  }

  dispose(): void {
    this.disposed = true;
    this.assets.dispose();
    this.windowLights.clear();
    for (const g of this.ownedGeos) g.dispose();
    for (const m of this.ownedMats) m.dispose();
    this.ownedGeos.length = 0;
    this.ownedMats.length = 0;
  }
}
