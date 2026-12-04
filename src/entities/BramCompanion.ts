// AI Heavy Melee Companion: Bram, Royal Axe Veteran (王国重斧老将 · 布拉姆)
// Loads converted KayKit Barbarian (public/models/bram.psf + bram.rig.glb).
// - In Dawnstar Citadel (hub): stands beside the West Royal Smithy.
// - In Battle (Act I+): charges into melee range alongside Ash & Lyra (3-person party!),
//   dealing heavy stagger cleaves every 2.4s to help trigger BREAK faster!

import * as THREE from 'three';
import { settings } from '../settings';
import { tryLoadHdGlbActor, type HdGlbActor } from '../world/HdGlbActor';
import { AnimSet, type ClipChoice } from '../world/AnimSet';
import { fetchModel, type SplatModel } from '../world/Model';
import { loadRig, type Rig } from '../world/Rig';
import type { Bounds } from './Player';

const BRAM_HEIGHT = 1.92;
const WALK_SPEED = 2.6;

const BRAM_POSES: Readonly<Record<string, ClipChoice>> = {
  idle: { clip: [/^Idle$/, /^Idle_Combat$/, /Idle/] },
  walk: { clip: [/^Running_A$/, /^Walking_A$/, /Running/, /Walking/], fade: 0.16 },
  attack: {
    clip: [/2H_Melee_Attack_Chop/, /1H_Melee_Attack_Chop/, /Melee_Attack/, /Attack/],
    loop: false,
    speed: 1.35,
    fade: 0.08,
  },
};

export interface BramCallbacks {
  onMeleeHit: (pos: THREE.Vector3, damage: number, staggerDmg: number) => void;
}

export class BramCompanion {
  readonly root = new THREE.Group();
  readonly model: SplatModel;
  readonly hdGlb: HdGlbActor | null;
  readonly rig: Rig | null;
  readonly anim: AnimSet | null;

  active = false;
  private yaw = 0;
  private attackTimer = 1.6;
  private attackSeq = 0;
  private attacking = false;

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
  }

  static async create(): Promise<BramCompanion | null> {
    const [hdGlb, converted] = await Promise.all([
      tryLoadHdGlbActor('bram', BRAM_HEIGHT),
      fetchModel('bram', { height: BRAM_HEIGHT, detail: settings.modelDetail }),
    ]);
    if (!converted) return null;
    converted.mesh.rotation.y = Math.PI;
    const rig = await loadRig('bram', converted).catch(() => null);
    const anim = rig ? new AnimSet(rig, BRAM_POSES) : null;
    if (rig && !anim?.pose('idle') && rig.clips.length > 0) {
      rig.play(rig.clips[0]);
    }
    return new BramCompanion(converted, hdGlb, rig, anim);
  }

  setActive(on: boolean, nearPos?: THREE.Vector3): void {
    this.active = on;
    this.root.visible = on;
    this.attacking = false;
    if (on && nearPos) {
      this.root.position.set(nearPos.x - 2.4, 0, nearPos.z + 1.4);
    }
  }

  update(
    dt: number,
    t: number,
    heroPos: THREE.Vector3,
    targetPos: THREE.Vector3,
    targetAlive: boolean,
    targetRadius: number,
    bounds: Bounds,
    cb: BramCallbacks,
  ): void {
    if (!this.active) return;

    const goal = targetAlive ? targetPos : heroPos;
    const desiredDist = targetAlive ? targetRadius + 1.35 : 2.8;
    const dx = goal.x - this.root.position.x;
    const dz = goal.z - this.root.position.z;
    const dist = Math.hypot(dx, dz) || 0.001;

    let speed = 0;
    if (!this.attacking && dist > desiredDist) {
      speed = Math.min(5.6, (dist - desiredDist + 1.2) * 2.4);
      this.root.position.x += (dx / dist) * speed * dt;
      this.root.position.z += (dz / dist) * speed * dt;
    }

    // Clamp to arena rim
    const maxR = bounds.playRadius - 0.6;
    const r = Math.hypot(this.root.position.x, this.root.position.z);
    if (r > maxR && r > 0) {
      this.root.position.x = (this.root.position.x / r) * maxR;
      this.root.position.z = (this.root.position.z / r) * maxR;
    }

    // Face target
    if (dist > 0.05) {
      const want = Math.atan2(-dx, -dz);
      let d = want - this.yaw;
      d = Math.atan2(Math.sin(d), Math.cos(d));
      this.yaw += d * (1 - Math.exp(-dt * 10));
      this.root.rotation.y = this.yaw;
    }

    // Heavy melee cleave when in range
    if (targetAlive) {
      this.attackTimer -= dt;
      if (this.attackTimer <= 0 && dist <= desiredDist + 1.1) {
        this.attackTimer = 2.4;
        this.attackSeq++;
        this.attacking = true;
        cb.onMeleeHit(targetPos.clone(), 28, 14);
      }
    }

    this.driveSkeleton(speed);
    this.rig?.update(t);
  }

  private driveSkeleton(speed: number): void {
    const anim = this.anim;
    if (!anim) return;
    if (this.attacking) {
      if (anim.finished) this.attacking = false;
      else if (anim.pose('attack', this.attackSeq)) return;
      else this.attacking = false;
    }
    if (speed > 0.1) {
      anim.pose('walk', 0, Math.min(1.6, Math.max(0.6, speed / WALK_SPEED)));
      return;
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

  dispose(): void {
    this.hdGlb?.dispose();
  }
}
