// Pooled glowing pixel fireballs for Boss Ember Nova & Outpost Caster minions.
// Blocked by arena stone pillars; hero can dash through with i-frames OR press [F]
// to PARRY nearby fireballs straight back into the Boss for heavy stagger!

import * as THREE from 'three';
import type { Obstacle } from '../authoring/arena';

interface Orb {
  active: boolean;
  deflected: boolean;
  x: number;
  z: number;
  vx: number;
  vz: number;
  age: number;
  life: number;
}

const MAX_ORBS = 56;

function paletteLinearColor(hex: string): THREE.Color {
  const c = new THREE.Color(hex);
  c.r = Math.pow(c.r, 2.2);
  c.g = Math.pow(c.g, 2.2);
  c.b = Math.pow(c.b, 2.2);
  return c;
}

export class ProjectilePool {
  readonly mesh: THREE.InstancedMesh;
  private readonly orbs: Orb[] = [];
  private readonly dummy = new THREE.Object3D();
  private readonly colGold = paletteLinearColor('#ecc453');
  private readonly colCrimson = paletteLinearColor('#d8484e');
  private readonly colParried = paletteLinearColor('#7be0ff');
  private cursor = 0;

  constructor() {
    const geo = new THREE.OctahedronGeometry(0.28, 0);
    const mat = new THREE.MeshBasicMaterial({ color: 0xffffff });
    this.mesh = new THREE.InstancedMesh(geo, mat, MAX_ORBS);
    this.mesh.frustumCulled = false;

    for (let i = 0; i < MAX_ORBS; i++) {
      this.orbs.push({ active: false, deflected: false, x: 0, z: 0, vx: 0, vz: 0, age: 0, life: 3 });
      this.dummy.position.set(0, -100, 0);
      this.dummy.scale.set(0, 0, 0);
      this.dummy.updateMatrix();
      this.mesh.setMatrixAt(i, this.dummy.matrix);
      this.mesh.setColorAt(i, i % 2 === 0 ? this.colGold : this.colCrimson);
    }
    this.mesh.instanceMatrix.needsUpdate = true;
    if (this.mesh.instanceColor) this.mesh.instanceColor.needsUpdate = true;
  }

  spawnRing(origin: THREE.Vector3, count: number, speed = 7.4): void {
    const offset = Math.random() * Math.PI * 2;
    for (let i = 0; i < count; i++) {
      const a = offset + (i / count) * Math.PI * 2;
      this.spawnOne(origin.x + Math.cos(a) * 1.3, origin.z + Math.sin(a) * 1.3, Math.cos(a) * speed, Math.sin(a) * speed, 3.0);
    }
  }

  spawnSingle(origin: THREE.Vector3, dir: THREE.Vector3, speed = 6.4): void {
    this.spawnOne(origin.x + dir.x * 0.6, origin.z + dir.z * 0.6, dir.x * speed, dir.z * speed, 3.2);
  }

  /** Deflects all hostile orbs within `radius` of `heroPos` back toward `bossPos` (or reversed). */
  deflectNear(heroPos: THREE.Vector3, radius: number, bossPos?: THREE.Vector3): number {
    let count = 0;
    for (let i = 0; i < MAX_ORBS; i++) {
      const o = this.orbs[i];
      if (!o.active || o.deflected) continue;
      const d = Math.hypot(o.x - heroPos.x, o.z - heroPos.z);
      if (d > radius) continue;

      o.deflected = true;
      o.age = 0;
      o.life = 2.4;
      const speed = 17.5;
      if (bossPos) {
        const dx = bossPos.x - o.x;
        const dz = bossPos.z - o.z;
        const len = Math.hypot(dx, dz) || 1;
        o.vx = (dx / len) * speed;
        o.vz = (dz / len) * speed;
      } else {
        const len = Math.hypot(o.vx, o.vz) || 1;
        o.vx = (-o.vx / len) * speed;
        o.vz = (-o.vz / len) * speed;
      }
      this.mesh.setColorAt(i, this.colParried);
      count++;
    }
    if (count > 0 && this.mesh.instanceColor) {
      this.mesh.instanceColor.needsUpdate = true;
    }
    return count;
  }

  update(
    dt: number,
    t: number,
    playRadius: number,
    obstacles: readonly Obstacle[],
    playerPos: THREE.Vector3,
    onHitPlayer: (dmg: number, dir: THREE.Vector3) => void,
    bossPos?: THREE.Vector3,
    bossRadius = 1.45,
    onDeflectedHitBoss?: (pos: THREE.Vector3) => void,
  ): void {
    let anyActive = false;
    for (let i = 0; i < MAX_ORBS; i++) {
      const o = this.orbs[i];
      if (!o.active) continue;
      anyActive = true;
      o.age += dt;
      o.x += o.vx * dt;
      o.z += o.vz * dt;

      let kill = o.age >= o.life || Math.hypot(o.x, o.z) > playRadius + 1.5;
      if (!kill && !o.deflected) {
        for (const ob of obstacles) {
          if (Math.hypot(o.x - ob.x, o.z - ob.z) < ob.r + 0.25) {
            kill = true;
            break;
          }
        }
      }

      if (!kill && o.deflected && bossPos) {
        if (Math.hypot(o.x - bossPos.x, o.z - bossPos.z) < bossRadius + 0.7) {
          onDeflectedHitBoss?.(new THREE.Vector3(o.x, 1.2, o.z));
          kill = true;
        }
      } else if (!kill && !o.deflected && Math.hypot(o.x - playerPos.x, o.z - playerPos.z) < 0.72) {
        const len = Math.hypot(o.vx, o.vz) || 1;
        onHitPlayer(15, new THREE.Vector3(o.vx / len, 0, o.vz / len));
        kill = true;
      }

      if (kill) {
        o.active = false;
        o.deflected = false;
        this.dummy.position.set(0, -100, 0);
        this.dummy.scale.set(0, 0, 0);
        this.dummy.updateMatrix();
        this.mesh.setMatrixAt(i, this.dummy.matrix);
        continue;
      }

      const pulse = (o.deflected ? 1.28 : 0.92) + 0.24 * Math.sin(t * 18 + i);
      this.dummy.position.set(o.x, 0.92, o.z);
      this.dummy.rotation.set(t * 6 + i, t * 8, 0);
      this.dummy.scale.set(pulse, pulse, pulse);
      this.dummy.updateMatrix();
      this.mesh.setMatrixAt(i, this.dummy.matrix);
    }
    if (anyActive) this.mesh.instanceMatrix.needsUpdate = true;
  }

  clear(): void {
    for (let i = 0; i < MAX_ORBS; i++) {
      this.orbs[i].active = false;
      this.orbs[i].deflected = false;
      this.dummy.position.set(0, -100, 0);
      this.dummy.scale.set(0, 0, 0);
      this.dummy.updateMatrix();
      this.mesh.setMatrixAt(i, this.dummy.matrix);
    }
    this.mesh.instanceMatrix.needsUpdate = true;
  }

  dispose(): void {
    this.mesh.geometry.dispose();
    (this.mesh.material as THREE.Material).dispose();
  }

  private spawnOne(x: number, z: number, vx: number, vz: number, life: number): void {
    const idx = this.cursor;
    const orb = this.orbs[idx];
    this.cursor = (this.cursor + 1) % MAX_ORBS;
    orb.active = true;
    orb.deflected = false;
    orb.x = x;
    orb.z = z;
    orb.vx = vx;
    orb.vz = vz;
    orb.age = 0;
    orb.life = life;
    this.mesh.setColorAt(idx, idx % 2 === 0 ? this.colGold : this.colCrimson);
    if (this.mesh.instanceColor) this.mesh.instanceColor.needsUpdate = true;
  }
}
