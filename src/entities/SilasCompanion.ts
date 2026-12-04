// AI High-Speed Assassin Companion: Silas, Frostblade Vice-Commander (霜刃副团长 · 塞拉斯)
// Loads converted KayKit Rogue (public/models/silas.psf + silas.rig.glb).
// - In Dawnstar Citadel (hub): stands near the Training Yard after Act II is cleared.
// - In Battle (Finale): flanks swiftly alongside Ash, Lyra & Bram (4-person full party!),
//   striking fast frostblade combos every 1.55s!

import * as THREE from 'three';
import { settings } from '../settings';
import { tryLoadHdGlbActor, type HdGlbActor } from '../world/HdGlbActor';
import { AnimSet, type ClipChoice } from '../world/AnimSet';
import { fetchModel, type SplatModel } from '../world/Model';
import { loadRig, type Rig } from '../world/Rig';
import type { Bounds } from './Player';

const SILAS_HEIGHT = 1.78;
const WALK_SPEED = 3.0;

const SILAS_POSES: Readonly<Record<string, ClipChoice>> = {
  idle: { clip: [/^Idle$/, /^Idle_Combat$/, /Idle/] },
  walk: { clip: [/^Running_A$/, /^Walking_A$/, /Running/, /Walking/], fade: 0.14 },
  attack: {
    clip: [/1H_Melee_Attack_Slice_Diagonal/, /1H_Melee_Attack_Stab/, /Melee_Attack/, /Attack/],
    loop: false,
    speed: 1.85,
    fade: 0.06,
  },
};

export interface SilasCallbacks {
  onStrikeHit: (pos: THREE.Vector3, damage: number, staggerDmg: number) => void;
}

export class SilasCompanion {
  readonly root = new THREE.Group();
  readonly model: SplatModel;
  readonly hdGlb: HdGlbActor | null;
  readonly rig: Rig | null;
  readonly anim: AnimSet | null;

  active = false;
  private yaw = 0;
  private attackTimer = 1.1;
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

  static async create(): Promise<SilasCompanion | null> {
    const [hdGlb, converted] = await Promise.all([
      tryLoadHdGlbActor('silas', SILAS_HEIGHT),
      fetchModel('silas', { height: SILAS_HEIGHT, detail: settings.modelDetail }),
    ]);
    if (!converted) return null;
    converted.mesh.rotation.y = Math.PI;
    const rig = await loadRig('silas', converted).catch(() => null);
    const anim = rig ? new AnimSet(rig, SILAS_POSES) : null;
    if (rig && !anim?.pose('idle') && rig.clips.length > 0) {
      rig.play(rig.clips[0]);
    }
    return new SilasCompanion(converted, hdGlb, rig, anim);
  }

  setActive(on: boolean, nearPos?: THREE.Vector3): void {
    this.active = on;
    this.root.visible = on;
    this.attacking = false;
    if (on && nearPos) {
      this.root.position.set(nearPos.x + 2.6, 0, nearPos.z - 1.2);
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
    cb: SilasCallbacks,
  ): void {
    if (!this.active) return;

    // Flank to the opposite/side angle of the target for agile backstabs
    const flankAngle = t * 0.9 + 1.8;
    const desiredX = targetAlive
      ? targetPos.x + Math.cos(flankAngle) * (targetRadius + 1.25)
      : heroPos.x + 2.4;
    const desiredZ = targetAlive
      ? targetPos.z + Math.sin(flankAngle) * (targetRadius + 1.25)
      : heroPos.z - 1.2;

    const dx = desiredX - this.root.position.x;
    const dz = desiredZ - this.root.position.z;
    const dist = Math.hypot(dx, dz) || 0.001;

    let speed = 0;
    if (!this.attacking && dist > 0.45) {
      speed = Math.min(7.2, dist * 3.1);
      this.root.position.x += (dx / dist) * speed * dt;
      this.root.position.z += (dz / dist) * speed * dt;
    }

    // Clamp to arena rim
    const maxR = bounds.playRadius - 0.55;
    const r = Math.hypot(this.root.position.x, this.root.position.z);
    if (r > maxR && r > 0) {
      this.root.position.x = (this.root.position.x / r) * maxR;
      this.root.position.z = (this.root.position.z / r) * maxR;
    }

    // Face target
    const lookTarget = targetAlive ? targetPos : heroPos;
    const fx = lookTarget.x - this.root.position.x;
    const fz = lookTarget.z - this.root.position.z;
    if (fx * fx + fz * fz > 0.01) {
      const want = Math.atan2(-fx, -fz);
      let d = want - this.yaw;
      d = Math.atan2(Math.sin(d), Math.cos(d));
      this.yaw += d * (1 - Math.exp(-dt * 14));
      this.root.rotation.y = this.yaw;
    }

    // Fast frostblade strikes when close to target
    if (targetAlive) {
      this.attackTimer -= dt;
      const tDist = Math.hypot(targetPos.x - this.root.position.x, targetPos.z - this.root.position.z);
      if (this.attackTimer <= 0 && tDist <= targetRadius + 2.4) {
        this.attackTimer = 1.55;
        this.attackSeq++;
        this.attacking = true;
        cb.onStrikeHit(targetPos.clone(), 24, 9);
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
    if (speed > 0.12) {
      anim.pose('walk', 0, Math.min(1.8, Math.max(0.7, speed / WALK_SPEED)));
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
