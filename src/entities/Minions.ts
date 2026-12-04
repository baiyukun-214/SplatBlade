// Outpost Trash-Mob Wave Encounter Manager (M2 3-Beat Level Flow · Beat 2):
// Spawns stylized pixel-art enemy squads before Boss fights so players can
// enjoy crowd-control combos (Fire Tornado vortex pull + Thunder Lance cleave!)
//
// Enemy Archetypes:
//   - 'grunt' : agile melee skeleton raider (fast chase, telegraphed lunge)
//   - 'caster': arcane cultist keeping distance & firing slow dodgeable orbs
//   - 'brute' : heavy armored vanguard with larger HP & glowing axe slam

import * as THREE from 'three';
import type { Bounds } from './Player';

export type MinionKind = 'grunt' | 'caster' | 'brute';

export interface MinionSpec {
  kind: MinionKind;
  x: number;
  z: number;
}

export interface MinionCallbacks {
  onPlayerHit: (damage: number, knockDir: THREE.Vector3) => void;
  onCasterOrb?: (origin: THREE.Vector3, dir: THREE.Vector3, speed: number) => void;
  onMinionKilled?: (pos: THREE.Vector3, kind: MinionKind) => void;
  onWaveCleared?: () => void;
}

interface Minion {
  id: number;
  kind: MinionKind;
  root: THREE.Group;
  body: THREE.Group;
  mats: THREE.MeshBasicMaterial[];
  baseColors: THREE.Color[];
  hp: number;
  maxHp: number;
  radius: number;
  speed: number;
  attackRange: number;
  attackCd: number;
  windupTimer: number;
  windupDur: number;
  hitFlashTimer: number;
  velocity: THREE.Vector3;
  yaw: number;
  walkPhase: number;
  dead: boolean;
}

function palColor(hex: string): THREE.Color {
  const c = new THREE.Color(hex);
  c.r = Math.pow(c.r, 2.2);
  c.g = Math.pow(c.g, 2.2);
  c.b = Math.pow(c.b, 2.2);
  return c;
}

export class MinionWaveManager {
  readonly group = new THREE.Group();
  private readonly minions: Minion[] = [];
  private nextId = 1;
  private waveActive = false;

  get aliveCount(): number {
    let n = 0;
    for (const m of this.minions) if (!m.dead) n++;
    return n;
  }

  get active(): boolean {
    return this.waveActive && this.aliveCount > 0;
  }

  /** Spawns a fresh outpost wave of minions. */
  spawnWave(specs: readonly MinionSpec[]): void {
    this.clear();
    this.waveActive = specs.length > 0;
    for (const spec of specs) {
      const m = this.buildMinion(spec);
      this.minions.push(m);
      this.group.add(m.root);
    }
  }

  /** Returns the nearest living minion position to `fromPos` (for auto-aim & Fire Tornado tracking). */
  getNearestPos(fromPos: THREE.Vector3, maxDist = 18): THREE.Vector3 | null {
    let best: THREE.Vector3 | null = null;
    let bestD2 = maxDist * maxDist;
    for (const m of this.minions) {
      if (m.dead) continue;
      const dx = m.root.position.x - fromPos.x;
      const dz = m.root.position.z - fromPos.z;
      const d2 = dx * dx + dz * dz;
      if (d2 < bestD2) {
        bestD2 = d2;
        best = m.root.position;
      }
    }
    return best;
  }

  /** Vortex pull (used by Fire Tornado to suck trash mobs together!). */
  pullToward(center: THREE.Vector3, radius: number, strength: number, dt: number): void {
    for (const m of this.minions) {
      if (m.dead) continue;
      const dx = center.x - m.root.position.x;
      const dz = center.z - m.root.position.z;
      const d = Math.hypot(dx, dz);
      if (d > 0.45 && d <= radius) {
        const pull = strength * (m.kind === 'brute' ? 0.45 : 1.0) * (1 - d / radius);
        m.velocity.x += (dx / d) * pull * dt;
        m.velocity.z += (dz / d) * pull * dt;
      }
    }
  }

  /** Deals AoE damage & knockback to all minions inside `radius`, returning hit positions & kill count. */
  damageInRadius(
    center: THREE.Vector3,
    radius: number,
    damage: number,
    knockStrength: number,
    cb?: MinionCallbacks,
  ): Array<{ pos: THREE.Vector3; dmg: number; killed: boolean; kind: MinionKind }> {
    const hits: Array<{ pos: THREE.Vector3; dmg: number; killed: boolean; kind: MinionKind }> = [];
    for (const m of this.minions) {
      if (m.dead) continue;
      const dx = m.root.position.x - center.x;
      const dz = m.root.position.z - center.z;
      const d = Math.hypot(dx, dz);
      if (d > radius + m.radius) continue;

      const dealt = Math.max(1, Math.round(damage));
      m.hp = Math.max(0, m.hp - dealt);
      m.hitFlashTimer = 0.12;
      const nx = d > 0.01 ? dx / d : 0;
      const nz = d > 0.01 ? dz / d : 1;
      const kb = knockStrength * (m.kind === 'brute' ? 0.45 : 1.0);
      m.velocity.set(nx * kb, 0, nz * kb);

      const killed = m.hp <= 0;
      if (killed) {
        m.dead = true;
        this.group.remove(m.root);
        this.disposeMinion(m);
        cb?.onMinionKilled?.(m.root.position.clone(), m.kind);
      }
      hits.push({ pos: m.root.position.clone(), dmg: dealt, killed, kind: m.kind });
    }

    if (this.waveActive && this.aliveCount === 0) {
      this.waveActive = false;
      cb?.onWaveCleared?.();
    }
    return hits;
  }

  update(dt: number, t: number, playerPos: THREE.Vector3, bounds: Bounds, cb: MinionCallbacks): void {
    for (let i = 0; i < this.minions.length; i++) {
      const m = this.minions[i];
      if (m.dead) continue;

      // Hit flash update
      if (m.hitFlashTimer > 0) {
        m.hitFlashTimer = Math.max(0, m.hitFlashTimer - dt);
        const on = m.hitFlashTimer > 0;
        for (let k = 0; k < m.mats.length; k++) {
          if (on) m.mats[k].color.setRGB(1, 0.88, 0.45);
          else m.mats[k].color.copy(m.baseColors[k]);
        }
      }

      if (m.attackCd > 0) m.attackCd = Math.max(0, m.attackCd - dt);

      const dx = playerPos.x - m.root.position.x;
      const dz = playerPos.z - m.root.position.z;
      const dist = Math.hypot(dx, dz) || 0.001;
      const dirX = dx / dist;
      const dirZ = dz / dist;

      // Smooth turn toward player
      const wantYaw = Math.atan2(-dirX, -dirZ);
      let dyaw = wantYaw - m.yaw;
      dyaw = Math.atan2(Math.sin(dyaw), Math.cos(dyaw));
      m.yaw += dyaw * Math.min(1, dt * 8);
      m.root.rotation.y = m.yaw;

      // Active attack windup
      if (m.windupTimer > 0) {
        m.windupTimer -= dt;
        const p = 1 - Math.max(0, m.windupTimer / m.windupDur);
        m.body.rotation.x = m.kind === 'caster' ? 0.25 * Math.sin(p * Math.PI) : 0.4 * p;
        m.body.scale.set(1 + 0.08 * p, 1 - 0.06 * p, 1 + 0.08 * p);
        m.velocity.multiplyScalar(Math.exp(-dt * 10));

        if (m.windupTimer <= 0) {
          m.body.rotation.x = -0.35;
          m.body.scale.set(1, 1, 1);
          if (m.kind === 'caster') {
            cb.onCasterOrb?.(m.root.position.clone().setY(1.1), new THREE.Vector3(dirX, 0, dirZ), 6.2);
            m.attackCd = 2.6;
          } else {
            if (dist <= m.attackRange + 0.85) {
              const dmg = m.kind === 'brute' ? 16 : 9;
              cb.onPlayerHit(dmg, new THREE.Vector3(dirX, 0, dirZ));
            }
            m.attackCd = m.kind === 'brute' ? 2.1 : 1.5;
          }
        }
      } else {
        m.body.rotation.x = THREE.MathUtils.lerp(m.body.rotation.x, 0, 1 - Math.exp(-dt * 10));
        m.body.scale.lerp(new THREE.Vector3(1, 1, 1), 1 - Math.exp(-dt * 10));

        // Desired movement
        const desiredDist = m.kind === 'caster' ? 7.2 : m.attackRange * 0.85;
        let moveDir = 0;
        if (dist > desiredDist + 0.4) moveDir = 1;
        else if (m.kind === 'caster' && dist < 4.5) moveDir = -0.7;

        const targetVx = dirX * m.speed * moveDir;
        const targetVz = dirZ * m.speed * moveDir;
        const blend = 1 - Math.exp(-dt * 7);
        m.velocity.x += (targetVx - m.velocity.x) * blend;
        m.velocity.z += (targetVz - m.velocity.z) * blend;

        if (Math.abs(moveDir) > 0.1) {
          m.walkPhase += dt * (m.kind === 'brute' ? 5.5 : 8.5);
          m.body.position.y = Math.abs(Math.sin(m.walkPhase)) * 0.08;
        } else {
          m.body.position.y = Math.sin(t * 3 + m.id) * 0.02;
        }

        if (m.attackCd <= 0 && dist <= m.attackRange) {
          m.windupTimer = m.windupDur;
        }
      }

      // Soft separation between minions so they swarm cleanly without stacking
      for (let j = i + 1; j < this.minions.length; j++) {
        const other = this.minions[j];
        if (other.dead) continue;
        const sx = m.root.position.x - other.root.position.x;
        const sz = m.root.position.z - other.root.position.z;
        const sd = Math.hypot(sx, sz);
        const minSep = m.radius + other.radius + 0.35;
        if (sd > 0.001 && sd < minSep) {
          const push = (minSep - sd) * 0.5;
          const nx = sx / sd, nz = sz / sd;
          m.root.position.x += nx * push;
          m.root.position.z += nz * push;
          other.root.position.x -= nx * push;
          other.root.position.z -= nz * push;
        }
      }

      m.root.position.addScaledVector(m.velocity, dt);
      this.constrain(m, bounds);
    }
  }

  clear(): void {
    this.waveActive = false;
    for (const m of this.minions) {
      if (!m.dead) {
        this.group.remove(m.root);
        this.disposeMinion(m);
      }
    }
    this.minions.length = 0;
  }

  dispose(): void {
    this.clear();
  }

  private buildMinion(spec: MinionSpec): Minion {
    const root = new THREE.Group();
    const body = new THREE.Group();
    root.add(body);
    root.position.set(spec.x, 0, spec.z);

    const mats: THREE.MeshBasicMaterial[] = [];
    const baseColors: THREE.Color[] = [];
    const addPart = (geo: THREE.BufferGeometry, hex: string, x: number, y: number, z: number) => {
      const c = palColor(hex);
      const mat = new THREE.MeshBasicMaterial({ color: c.clone() });
      mats.push(mat);
      baseColors.push(c);
      const mesh = new THREE.Mesh(geo, mat);
      mesh.position.set(x, y, z);
      body.add(mesh);
    };

    if (spec.kind === 'grunt') {
      // Agile crimson-bone skeleton raider
      addPart(new THREE.BoxGeometry(0.46, 0.62, 0.3), '#3a3d4a', 0, 0.72, 0);
      addPart(new THREE.BoxGeometry(0.36, 0.36, 0.36), '#b9bdc4', 0, 1.24, 0);
      addPart(new THREE.BoxGeometry(0.18, 0.08, 0.06), '#d8484e', 0, 1.26, -0.19);
      addPart(new THREE.BoxGeometry(0.1, 0.75, 0.08), '#8b909c', 0.34, 0.85, -0.22); // sword
      return {
        id: this.nextId++,
        kind: 'grunt',
        root,
        body,
        mats,
        baseColors,
        hp: 75,
        maxHp: 75,
        radius: 0.48,
        speed: 4.1,
        attackRange: 1.9,
        attackCd: 0.9,
        windupTimer: 0,
        windupDur: 0.55,
        hitFlashTimer: 0,
        velocity: new THREE.Vector3(),
        yaw: 0,
        walkPhase: Math.random() * 6,
        dead: false,
      };
    }

    if (spec.kind === 'caster') {
      // Arcane void cultist with glowing staff orb
      addPart(new THREE.ConeGeometry(0.42, 1.15, 6), '#2a2244', 0, 0.6, 0);
      addPart(new THREE.SphereGeometry(0.24, 6, 6), '#454956', 0, 1.32, 0);
      addPart(new THREE.OctahedronGeometry(0.16, 0), '#5fa8e8', 0.42, 1.45, -0.18); // arcane focus
      return {
        id: this.nextId++,
        kind: 'caster',
        root,
        body,
        mats,
        baseColors,
        hp: 60,
        maxHp: 60,
        radius: 0.48,
        speed: 3.1,
        attackRange: 10.5,
        attackCd: 1.4,
        windupTimer: 0,
        windupDur: 0.75,
        hitFlashTimer: 0,
        velocity: new THREE.Vector3(),
        yaw: 0,
        walkPhase: Math.random() * 6,
        dead: false,
      };
    }

    // 'brute': Heavy obsidian elite vanguard
    addPart(new THREE.BoxGeometry(0.82, 1.05, 0.56), '#262a35', 0, 0.92, 0);
    addPart(new THREE.BoxGeometry(0.96, 0.24, 0.6), '#a97a2a', 0, 1.38, 0); // gold pauldrons
    addPart(new THREE.BoxGeometry(0.46, 0.46, 0.46), '#454956', 0, 1.68, 0);
    addPart(new THREE.BoxGeometry(0.26, 0.08, 0.08), '#ff8a2a', 0, 1.7, -0.24);
    addPart(new THREE.BoxGeometry(0.14, 1.35, 0.26), '#8e2130', 0.62, 1.05, -0.24); // great cleaver
    return {
      id: this.nextId++,
      kind: 'brute',
      root,
      body,
      mats,
      baseColors,
      hp: 195,
      maxHp: 195,
      radius: 0.78,
      speed: 2.65,
      attackRange: 2.45,
      attackCd: 1.3,
      windupTimer: 0,
      windupDur: 0.85,
      hitFlashTimer: 0,
      velocity: new THREE.Vector3(),
      yaw: 0,
      walkPhase: Math.random() * 6,
      dead: false,
    };
  }

  private constrain(m: Minion, bounds: Bounds): void {
    const p = m.root.position;
    const maxR = bounds.playRadius - m.radius;
    const r = Math.hypot(p.x, p.z);
    if (r > maxR && r > 0) {
      p.x = (p.x / r) * maxR;
      p.z = (p.z / r) * maxR;
    }
    for (const o of bounds.obstacles) {
      const reach = o.r + m.radius;
      const dx = p.x - o.x, dz = p.z - o.z, d = Math.hypot(dx, dz);
      if (d < reach && d > 0) {
        p.x = o.x + (dx / d) * reach;
        p.z = o.z + (dz / d) * reach;
      }
    }
  }

  private disposeMinion(m: Minion): void {
    m.root.traverse((o) => {
      const mesh = o as THREE.Mesh;
      if (mesh.geometry) mesh.geometry.dispose();
    });
    for (const mat of m.mats) mat.dispose();
  }
}
