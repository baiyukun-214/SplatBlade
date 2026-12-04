// AI Party Companion: Lyra, Starlight Arcanist (星语秘术师 · 莉拉)
// Joins Ash on the floating island after the Prologue Boss is defeated!
// - The converted KayKit Mage (public/models/lyra.psf + lyra.rig.glb), her
//   clips picked for idling, keeping up with Ash and casting
//   (`npm run convert -- Mage.glb lyra`); without them a procedural
//   pixel-art Splat mage (deep indigo cloak + glowing golden astrolabe staff).
// - Follows Ash at mid-range, stands still to fire arcane starlight bolts at the Boss every 2.2s,
//   casts a healing starlight aura (+12 HP) every 9.5s, and participates in Dual Link Burst [V]!

import * as THREE from 'three';
import { box, cone, ellipsoid, sampleSurface, shape, sphere } from '../authoring/sdf';
import { hexToRgb, type Rgb } from '../palette';
import { modelShade } from '../render/SplatShade';
import { tryLoadHdGlbActor, type HdGlbActor } from '../world/HdGlbActor';
import { settings } from '../settings';
import { AnimSet, type ClipChoice } from '../world/AnimSet';
import type { SurfelData } from '../world/format';
import { fetchModel, type SplatModel } from '../world/Model';
import { loadRig, type Rig } from '../world/Rig';
import { surfelsToMesh } from '../world/Surfels';
import type { Bounds } from './Player';

const LYRA_HEIGHT = 1.62;

// What Lyra does -> the Mage's clips.
const LYRA_POSES: Readonly<Record<string, ClipChoice>> = {
  idle: { clip: /^Idle$/ },
  walk: { clip: [/^Walking_A$/, /Walking/], fade: 0.2 },
  // the shortest cast: a bolt leaves the staff about half-way through
  cast: { clip: [/^Spellcast_Shoot$/, /Spellcast/], loop: false, fade: 0.08 },
};
/** Walking_A was recorded at about this speed, in metres per second. */
const WALK_SPEED = 2.2;

const M = { navy: 0, navyLight: 1, gold: 2, crimson: 3, skin: 4, glowGold: 5, glowStar: 6 } as const;
const ALBEDO: Rgb[] = [
  hexToRgb('#1c1e26'), // deep indigo-obsidian robe
  hexToRgb('#2c2a4a'), // starry navy mantle
  hexToRgb('#a97a2a'), // antique gold embroidery
  hexToRgb('#8e2130'), // crimson ribbon
  hexToRgb('#d6a070'), // skin
  hexToRgb('#ecc453'), // glowing astrolabe gold
  hexToRgb('#a9b4c8'), // glowing starlight core
];

function bakeLyraPlaceholder(h = 0.024): SurfelData {
  const s = shape();
  // flowing mage dress & cloak
  s.add(cone([0, 0.04, 0], [0, 1.05, 0], 0.34, 0.16), M.navy);
  s.add(ellipsoid(0, 0.98, 0.06, 0.3, 0.34, 0.24), M.navyLight);
  s.add(box(0, 0.95, -0.17, 0.12, 0.16, 0.04, 0.015), M.crimson); // ribbon
  // head & flowing long indigo hair
  s.add(sphere(0, 1.38, 0, 0.17), M.skin);
  s.add(ellipsoid(0, 1.36, 0.08, 0.2, 0.28, 0.18), M.navyLight);
  s.add(sphere(0.14, 1.48, -0.04, 0.055), M.glowGold); // crescent hairpin
  // floating golden astrolabe staff on right side
  s.add(cone([0.36, 0.2, -0.05], [0.42, 1.52, -0.12], 0.025, 0.022), M.gold);
  s.add(sphere(0.43, 1.64, -0.13, 0.13), M.glowGold);
  s.add(sphere(0.43, 1.64, -0.13, 0.065), M.glowStar);

  const sampled = sampleSurface(s, [-0.5, -0.02, -0.35], [0.65, 1.85, 0.35], h, { ao: false });
  const normal = new Int8Array(sampled.count * 4);
  const color = new Uint8Array(sampled.count * 4);
  for (let i = 0; i < sampled.count; i++) {
    const mat = sampled.mat[i];
    const c = ALBEDO[mat];
    normal[i * 4] = Math.round(sampled.normal[i * 3] * 127);
    normal[i * 4 + 1] = Math.round(sampled.normal[i * 3 + 1] * 127);
    normal[i * 4 + 2] = Math.round(sampled.normal[i * 3 + 2] * 127);
    color[i * 4] = Math.round(c[0] * 255);
    color[i * 4 + 1] = Math.round(c[1] * 255);
    color[i * 4 + 2] = Math.round(c[2] * 255);
    color[i * 4 + 3] = mat === M.glowGold || mat === M.glowStar ? Math.round(0.9 * 255) : 255;
  }
  return { count: sampled.count, spacing: h, position: sampled.position, normal, color };
}

interface ArcaneBolt {
  active: boolean;
  x: number;
  z: number;
  vx: number;
  vz: number;
  age: number;
}

export interface CompanionCallbacks {
  onBoltHitBoss: (pos: THREE.Vector3, damage: number) => void;
  onHealHero: (amount: number) => void;
}

const MAX_BOLTS = 12;

export class Companion {
  readonly root = new THREE.Group();
  readonly boltMesh: THREE.InstancedMesh;
  readonly model: SplatModel;
  readonly hdGlb: HdGlbActor | null;
  readonly rig: Rig | null;
  /** Picks the clips of a converted model; null for the placeholder. */
  readonly anim: AnimSet | null;

  active = false;
  private readonly bolts: ArcaneBolt[] = [];
  private readonly dummy = new THREE.Object3D();
  private castTimer = 1.6;
  private healTimer = 8.5;
  private yaw = 0;
  private boltCursor = 0;
  /** Counts casts, so every bolt restarts the cast clip. */
  private castSeq = 0;
  private casting = false;

  private constructor(model: SplatModel, hdGlb: HdGlbActor | null, rig: Rig | null, anim: AnimSet | null) {
    this.model = model;
    this.hdGlb = hdGlb;
    this.rig = rig;
    this.anim = anim;
    if (hdGlb) {
      model.mesh.visible = false;
      this.root.add(hdGlb.root);
    }
    this.root.add(model.mesh);
    this.root.visible = false;

    const geo = new THREE.OctahedronGeometry(0.18, 0);
    const col = new THREE.Color('#ecc453');
    col.r = Math.pow(col.r, 2.2);
    col.g = Math.pow(col.g, 2.2);
    col.b = Math.pow(col.b, 2.2);
    const mat = new THREE.MeshBasicMaterial({ color: col });
    this.boltMesh = new THREE.InstancedMesh(geo, mat, MAX_BOLTS);
    this.boltMesh.frustumCulled = false;

    for (let i = 0; i < MAX_BOLTS; i++) {
      this.bolts.push({ active: false, x: 0, z: 0, vx: 0, vz: 0, age: 0 });
      this.dummy.position.set(0, -100, 0);
      this.dummy.scale.set(0, 0, 0);
      this.dummy.updateMatrix();
      this.boltMesh.setMatrixAt(i, this.dummy.matrix);
    }
    this.boltMesh.instanceMatrix.needsUpdate = true;
  }

  static async create(): Promise<Companion> {
    const [hdGlb, converted] = await Promise.all([
      tryLoadHdGlbActor('lyra', LYRA_HEIGHT),
      fetchModel('lyra', { height: LYRA_HEIGHT, detail: settings.modelDetail }),
    ]);
    if (converted) {
      converted.mesh.rotation.y = Math.PI;
      const rig = await loadRig('lyra', converted).catch(() => null);
      const anim = rig ? new AnimSet(rig, LYRA_POSES) : null;
      if (rig && !anim?.pose('idle') && rig.clips.length > 0) {
        rig.play(rig.clips[0]);
      }
      return new Companion(converted, hdGlb, rig, anim);
    }
    const surfels = bakeLyraPlaceholder();
    const model: SplatModel = {
      mesh: surfelsToMesh(surfels, modelShade()),
      count: surfels.count,
      fileCount: surfels.count,
      extent: [1.15, 1.87, 0.7],
      pivot: new THREE.Vector3(),
      scale: 1,
      skin: null,
    };
    return new Companion(model, hdGlb, null, null);
  }

  setActive(on: boolean, nearPos?: THREE.Vector3): void {
    this.active = on;
    this.root.visible = on;
    if (on && nearPos) {
      this.root.position.set(nearPos.x + 2.1, 0, nearPos.z + 1.2);
    }
    if (!on) this.clearBolts();
  }

  update(
    dt: number,
    t: number,
    heroPos: THREE.Vector3,
    bossPos: THREE.Vector3,
    bossAlive: boolean,
    bounds: Bounds,
    cb: CompanionCallbacks,
  ): void {
    if (!this.active) return;

    // Maintain graceful flanking position near Ash while keeping safe distance from Boss.
    // She stands still to cast, then catches up.
    const desiredX = heroPos.x + Math.cos(t * 0.45) * 2.6;
    const desiredZ = heroPos.z + Math.sin(t * 0.45) * 2.6;
    const dx = desiredX - this.root.position.x;
    const dz = desiredZ - this.root.position.z;
    const dist = Math.hypot(dx, dz);
    let speed = 0;
    if (!this.casting && dist > 0.35) {
      speed = Math.min(5.2, dist * 2.2);
      this.root.position.x += (dx / dist) * speed * dt;
      this.root.position.z += (dz / dist) * speed * dt;
    }
    this.driveSkeleton(speed);
    this.rig?.update(t);

    // Clamp to island rim
    const maxR = bounds.playRadius - 0.5;
    const r = Math.hypot(this.root.position.x, this.root.position.z);
    if (r > maxR && r > 0) {
      this.root.position.x = (this.root.position.x / r) * maxR;
      this.root.position.z = (this.root.position.z / r) * maxR;
    }

    // Gentle arcane hover bob
    this.root.position.y = 0.08 + Math.sin(t * 3.2) * 0.06;

    // Face Boss if alive, else face Hero
    const lookTarget = bossAlive ? bossPos : heroPos;
    const fx = lookTarget.x - this.root.position.x;
    const fz = lookTarget.z - this.root.position.z;
    if (fx * fx + fz * fz > 0.01) {
      const want = Math.atan2(-fx, -fz);
      let d = want - this.yaw;
      d = Math.atan2(Math.sin(d), Math.cos(d));
      this.yaw += d * (1 - Math.exp(-dt * 10));
      this.root.rotation.y = this.yaw;
    }

    // Combat AI: cast starlight bolts & periodic healing aura
    if (bossAlive) {
      this.castTimer -= dt;
      if (this.castTimer <= 0) {
        this.castTimer = 2.15;
        this.fireBolt(bossPos);
      }

      this.healTimer -= dt;
      if (this.healTimer <= 0) {
        this.healTimer = 9.5;
        cb.onHealHero(12);
      }
    }

    // Step active starlight bolts
    let anyActive = false;
    for (let i = 0; i < MAX_BOLTS; i++) {
      const b = this.bolts[i];
      if (!b.active) continue;
      anyActive = true;
      b.age += dt;
      b.x += b.vx * dt;
      b.z += b.vz * dt;

      let kill = b.age > 2.0 || Math.hypot(b.x, b.z) > bounds.playRadius + 2;
      if (!kill && bossAlive && Math.hypot(b.x - bossPos.x, b.z - bossPos.z) < 1.25) {
        cb.onBoltHitBoss(new THREE.Vector3(b.x, 1.2, b.z), 16);
        kill = true;
      }

      if (kill) {
        b.active = false;
        this.dummy.position.set(0, -100, 0);
        this.dummy.scale.set(0, 0, 0);
      } else {
        const s = 0.9 + 0.25 * Math.sin(t * 22 + i);
        this.dummy.position.set(b.x, 1.15, b.z);
        this.dummy.rotation.set(t * 8, t * 10, 0);
        this.dummy.scale.set(s, s, s);
      }
      this.dummy.updateMatrix();
      this.boltMesh.setMatrixAt(i, this.dummy.matrix);
    }
    if (anyActive) this.boltMesh.instanceMatrix.needsUpdate = true;
  }

  /**
   * Makes sure the clip for what Lyra does is playing: walking when she
   * moved this frame, otherwise the cast that is under way, otherwise idle.
   */
  private driveSkeleton(speed: number): void {
    const anim = this.anim;
    if (!anim) return;
    if (speed > 0) {
      anim.pose('walk', 0, Math.min(1.8, Math.max(0.5, speed / WALK_SPEED)));
      return;
    }
    if (this.casting) {
      if (anim.finished) this.casting = false;
      else if (anim.pose('cast', this.castSeq)) return;
      else this.casting = false;
    }
    anim.pose('idle');
  }

  refresh(): void {
    if (this.hdGlb) {
      if (this.root.visible) this.hdGlb.update(0.016);
      return;
    }
    if (this.active || this.root.visible) this.model.mesh.updateVersion();
  }

  clearBolts(): void {
    for (let i = 0; i < MAX_BOLTS; i++) {
      this.bolts[i].active = false;
      this.dummy.position.set(0, -100, 0);
      this.dummy.scale.set(0, 0, 0);
      this.dummy.updateMatrix();
      this.boltMesh.setMatrixAt(i, this.dummy.matrix);
    }
    this.boltMesh.instanceMatrix.needsUpdate = true;
  }

  dispose(): void {
    this.hdGlb?.dispose();
    this.boltMesh.geometry.dispose();
    (this.boltMesh.material as THREE.Material).dispose();
  }

  private fireBolt(target: THREE.Vector3): void {
    this.castSeq++;
    this.casting = true;
    const dx = target.x - this.root.position.x;
    const dz = target.z - this.root.position.z;
    const len = Math.hypot(dx, dz) || 1;
    const b = this.bolts[this.boltCursor];
    this.boltCursor = (this.boltCursor + 1) % MAX_BOLTS;
    b.active = true;
    b.x = this.root.position.x + (dx / len) * 0.6;
    b.z = this.root.position.z + (dz / len) * 0.6;
    b.vx = (dx / len) * 13.5;
    b.vz = (dz / len) * 13.5;
    b.age = 0;
  }
}
