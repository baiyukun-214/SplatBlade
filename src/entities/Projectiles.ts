// Pooled glowing pixel fireballs for Boss Phase 2's Ember Nova radial burst.
// Blocked by arena stone pillars; hero can dash through with i-frames!

import * as THREE from 'three';
import type { Obstacle } from '../authoring/arena';

interface Orb {
  active: boolean;
  x: number;
  z: number;
  vx: number;
  vz: number;
  age: number;
  life: number;
}

const MAX_ORBS = 48;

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
  private cursor = 0;

  constructor() {
    const geo = new THREE.OctahedronGeometry(0.26, 0);
    const mat = new THREE.MeshBasicMaterial({ color: 0xffffff });
    this.mesh = new THREE.InstancedMesh(geo, mat, MAX_ORBS);
    this.mesh.frustumCulled = false;

    for (let i = 0; i < MAX_ORBS; i++) {
      this.orbs.push({ active: false, x: 0, z: 0, vx: 0, vz: 0, age: 0, life: 3 });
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
      const orb = this.orbs[this.cursor];
      this.cursor = (this.cursor + 1) % MAX_ORBS;
      orb.active = true;
      orb.x = origin.x + Math.cos(a) * 1.1;
      orb.z = origin.z + Math.sin(a) * 1.1;
      orb.vx = Math.cos(a) * speed;
      orb.vz = Math.sin(a) * speed;
      orb.age = 0;
      orb.life = 2.6;
    }
  }

  update(
    dt: number,
    t: number,
    playRadius: number,
    obstacles: readonly Obstacle[],
    playerPos: THREE.Vector3,
    onHitPlayer: (dmg: number, dir: THREE.Vector3) => void,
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
      if (!kill) {
        for (const ob of obstacles) {
          if (Math.hypot(o.x - ob.x, o.z - ob.z) < ob.r + 0.25) {
            kill = true;
            break;
          }
        }
      }

      if (!kill && Math.hypot(o.x - playerPos.x, o.z - playerPos.z) < 0.65) {
        const len = Math.hypot(o.vx, o.vz) || 1;
        onHitPlayer(16, new THREE.Vector3(o.vx / len, 0, o.vz / len));
        kill = true;
      }

      if (kill) {
        o.active = false;
        this.dummy.position.set(0, -100, 0);
        this.dummy.scale.set(0, 0, 0);
        this.dummy.updateMatrix();
        this.mesh.setMatrixAt(i, this.dummy.matrix);
        continue;
      }

      const pulse = 0.9 + 0.25 * Math.sin(t * 18 + i);
      this.dummy.position.set(o.x, 0.85, o.z);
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
}
