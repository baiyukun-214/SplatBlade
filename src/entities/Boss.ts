// Colossal 2-Phase Boss AI: "Obsidian Warden" / "Ignis Forge Colossus"
// - Towering 4.9m scale with deliberate, readable Soulslike / Relink attack rhythms
// - Dedicated Stagger / Break gauge (empty -> 4.0s BREAK state, 1.8x damage!)
// - Clear floor telegraphs (1.25s - 1.45s windups) & generous punish windows
// - Baiting Stone Charge into any arena stone pillar triggers instant BREAK!

import * as THREE from 'three';
import { dyno } from '@sparkjsdev/spark';
import type { Obstacle } from '../authoring/arena';
import { BOSS_HEIGHT, BOSS_HIP, bakeBossModel } from '../authoring/boss';
import { modelShade } from '../render/SplatShade';
import { tryLoadHdGlbActor, type HdGlbActor } from '../world/HdGlbActor';
import { settings } from '../settings';
import { fetchModel, type SplatModel } from '../world/Model';
import { AnimSet, type ClipChoice } from '../world/AnimSet';
import { loadRig, type Rig } from '../world/Rig';
import { surfelsToMesh } from '../world/Surfels';
import type { Bounds } from './Player';

const BOSS_POSES: Readonly<Record<string, ClipChoice>> = {
  idle: { clip: [/^Idle_Combat$/, /^Idle$/] },
  walk: { clip: [/^Walking_A$/, /Walking/], speed: 0.95, fade: 0.22 },
  run: { clip: [/^Running_A$/, /^Running/], speed: 1.35, fade: 0.1 },
  coil: { clip: /Dodge_Forward/, loop: false, speed: 0.16, fade: 0.15 },
  slam: { clip: [/1H_Melee_Attack_Jump_Chop/, /2H_Melee_Attack_Chop/], loop: false, speed: 0.58, fade: 0.12 },
  nova: { clip: /Spellcast_Long/, loop: false, speed: 0.72, start: 0.5, fade: 0.12 },
  roar: { clip: [/^Taunt$/, /Taunt/], loop: false, speed: 0.8, fade: 0.12 },
  hit: { clip: [/^Hit_B$/, /Hit/], loop: false, speed: 0.65, fade: 0.06 },
  dead: { clip: [/Death_C_Skeletons/, /^Death_A$/], loop: false, fade: 0.1 },
};

export type BossState =
  | 'chase'
  | 'telegraph_slam'
  | 'recover'
  | 'telegraph_charge'
  | 'attack_charge'
  | 'telegraph_nova'
  | 'phase2_roar'
  | 'staggered'
  | 'dead';

export interface BossCallbacks {
  onSpawnTelegraph: (pos: THREE.Vector3, radius: number, duration: number, onDetonate: () => void) => void;
  onSpawnChargeTelegraph: (origin: THREE.Vector3, dir: THREE.Vector3, width: number, length: number, duration: number) => void;
  onSlamImpact: (pos: THREE.Vector3, radius: number, damage: number) => void;
  onNovaBurst: (origin: THREE.Vector3, count: number, phase2: boolean) => void;
  onChargeStart: (pos: THREE.Vector3) => void;
  onStaggered: (pos: THREE.Vector3, fromPillar: boolean) => void;
  onPhase2Roar: (pos: THREE.Vector3) => void;
  onFootstep?: () => void;
  onDeath: (pos: THREE.Vector3) => void;
}

export const BOSS_RADIUS = 1.45;
export const BOSS_MAX_HP = 1500;
export const BOSS_MAX_STAGGER = 100;
const ONE = new THREE.Vector3(1, 1, 1);
const STAGGERED_SHAPE = new THREE.Vector3(1.06, 0.9, 1.06);

export class Boss {
  readonly root = new THREE.Group();
  readonly model: SplatModel;
  readonly hdGlb: HdGlbActor | null;
  readonly rig: Rig | null;
  readonly anim: AnimSet | null;
  readonly source: 'psf' | 'procedural';
  readonly facing = new THREE.Vector3(0, 0, 1);

  hp = BOSS_MAX_HP;
  maxHp = BOSS_MAX_HP;
  stagger = BOSS_MAX_STAGGER;
  maxStagger = BOSS_MAX_STAGGER;
  tempoScale = 1.0;
  phase: 1 | 2 = 1;
  state: BossState = 'chase';
  hitFlashTimer = 0;

  private readonly flashUniform: ReturnType<typeof dyno.dynoFloat>;
  private readonly pivot = new THREE.Group();
  private readonly body = new THREE.Group();
  private readonly velocity = new THREE.Vector3();
  private readonly chargeDir = new THREE.Vector3(0, 0, 1);
  private readonly slamPos = new THREE.Vector3();

  private yaw = Math.PI;
  private stateTimer = 0;
  private attackCooldown = 2.0;
  private walkPhase = 0;
  private lastStepBeat = 0;
  private attackIndex = 0;
  private chargeHitDealt = false;
  private phase2Triggered = false;
  private stateSeq = 0;
  private lastState: BossState | null = null;
  private heldPose: { name: string; instance: number } | null = null;

  private constructor(
    model: SplatModel,
    hdGlb: HdGlbActor | null,
    rig: Rig | null,
    source: 'psf' | 'procedural',
    flashUniform: ReturnType<typeof dyno.dynoFloat>,
  ) {
    this.model = model;
    this.hdGlb = hdGlb;
    this.rig = rig;
    this.anim = rig ? new AnimSet(rig, BOSS_POSES) : null;
    this.source = source;
    this.flashUniform = flashUniform;
    this.pivot.position.y = BOSS_HIP;
    this.body.position.y = -BOSS_HIP;
    if (hdGlb) {
      model.mesh.visible = false;
      this.body.add(hdGlb.root);
    }
    this.body.add(model.mesh);
    this.pivot.add(this.body);
    this.root.add(this.pivot);
    this.reset();
  }

  static async create(modelName = 'boss', height = BOSS_HEIGHT): Promise<Boss> {
    const flashUniform = dyno.dynoFloat(0);
    const [hdGlb, converted] = await Promise.all([
      tryLoadHdGlbActor(modelName, height),
      fetchModel(modelName, { height, flash: flashUniform, detail: settings.modelDetail }),
    ]);
    if (converted) {
      converted.mesh.rotation.y = Math.PI;
      let rig: Rig | null = null;
      try {
        rig = await loadRig(modelName, converted);
      } catch {
        rig = null;
      }
      const boss = new Boss(converted, hdGlb, rig, 'psf', flashUniform);
      boss.anim?.pose('idle');
      return boss;
    }
    const surfels = bakeBossModel();
    const model: SplatModel = {
      mesh: surfelsToMesh(surfels, modelShade({ flash: flashUniform })),
      count: surfels.count,
      fileCount: surfels.count,
      extent: [4.6, 4.9, 2.2],
      pivot: new THREE.Vector3(),
      scale: 1,
      skin: null,
    };
    return new Boss(model, hdGlb, null, 'procedural', flashUniform);
  }

  animate(t: number): void {
    this.rig?.update(t);
  }

  get dead(): boolean {
    return this.state === 'dead';
  }

  get staggered(): boolean {
    return this.state === 'staggered';
  }

  takeDamage(rawAmount: number, cb: BossCallbacks, staggerDmg = 8): number {
    if (this.dead || this.state === 'phase2_roar') return 0;
    const mult = this.staggered ? 1.8 : 1.0;
    const dmg = Math.round(rawAmount * mult);
    this.hp = Math.max(0, this.hp - dmg);
    this.hitFlashTimer = 0.12;

    if (this.hp <= 0) {
      this.state = 'dead';
      this.stateTimer = 0;
      this.velocity.set(0, 0, 0);
      cb.onDeath(this.root.position.clone());
      return dmg;
    }

    if (!this.phase2Triggered && this.hp <= this.maxHp * 0.5) {
      this.phase2Triggered = true;
      this.phase = 2;
      this.state = 'phase2_roar';
      this.stateTimer = 1.45;
      this.velocity.set(0, 0, 0);
      cb.onPhase2Roar(this.root.position.clone());
      return dmg;
    }

    // Stagger / BREAK gauge (only depletes when not already staggered)
    if (!this.staggered && staggerDmg > 0) {
      this.stagger = Math.max(0, this.stagger - staggerDmg);
      if (this.stagger <= 0) {
        this.enterBreak(cb, false);
      }
    }

    return dmg;
  }

  private enterBreak(cb: BossCallbacks, fromPillar: boolean): void {
    this.state = 'staggered';
    this.stagger = 0;
    this.stateTimer = 4.0;
    this.velocity.set(0, 0, 0);
    cb.onStaggered(this.root.position.clone(), fromPillar);
  }

  update(
    dt: number,
    t: number,
    playerPos: THREE.Vector3,
    bounds: Bounds,
    cb: BossCallbacks,
    onPlayerContactDamage: (dmg: number, knockDir: THREE.Vector3) => void,
  ): void {
    if (this.hitFlashTimer > 0) this.hitFlashTimer = Math.max(0, this.hitFlashTimer - dt);
    this.flashUniform.value = this.hitFlashTimer > 0 ? Math.min(1, this.hitFlashTimer / 0.08) : 0;
    if (this.state !== this.lastState) {
      this.lastState = this.state;
      this.stateSeq++;
    }

    if (this.dead) {
      if (this.driveSkeleton('dead')) {
        this.relaxToRest(dt);
      } else {
        this.pivot.rotation.x = THREE.MathUtils.lerp(this.pivot.rotation.x, Math.PI * 0.48, 1 - Math.exp(-dt * 4));
        this.body.position.y = THREE.MathUtils.lerp(this.body.position.y, -BOSS_HIP - 0.85, 1 - Math.exp(-dt * 4));
      }
      return;
    }

    // Gentle pacing multiplier: Phase 2 speeds up only slightly (1.14x) so moves stay readable
    const tempo = (this.phase === 2 ? 1.14 : 1.0) * this.tempoScale;
    const toPlayerX = playerPos.x - this.root.position.x;
    const toPlayerZ = playerPos.z - this.root.position.z;
    const dist = Math.hypot(toPlayerX, toPlayerZ) || 0.001;
    const dirX = toPlayerX / dist;
    const dirZ = toPlayerZ / dist;

    if (this.state === 'phase2_roar') {
      this.stateTimer -= dt;
      if (this.driveSkeleton('roar')) {
        this.relaxToRest(dt);
      } else {
        const pulse = Math.sin(t * 24) * 0.07;
        this.pivot.rotation.x = 0.3;
        this.body.scale.set(1.1 + pulse, 1.06 - pulse * 0.5, 1.1 + pulse);
      }
      this.flashUniform.value = 0.35 + 0.25 * Math.sin(t * 20);
      if (this.stateTimer <= 0) {
        this.state = 'chase';
        this.attackCooldown = 1.4;
        this.body.scale.set(1, 1, 1);
      }
      return;
    }

    if (this.state === 'staggered') {
      this.stateTimer -= dt;
      const anim = this.anim;
      if (anim && this.driveSkeleton('hit') && !anim.finished) {
        this.relaxToRest(dt);
      } else {
        const k = 1 - Math.exp(-dt * 8);
        this.pivot.rotation.x += (-0.36 - this.pivot.rotation.x) * k;
        this.pivot.rotation.z += (Math.sin(t * 10) * 0.12 - this.pivot.rotation.z) * k;
        this.body.position.y += (-BOSS_HIP - 0.28 - this.body.position.y) * k;
        this.body.scale.lerp(STAGGERED_SHAPE, k);
      }
      if (this.stateTimer <= 0) {
        this.state = 'chase';
        this.stagger = this.maxStagger;
        this.attackCooldown = 1.4;
        this.pivot.rotation.set(0, 0, 0);
        this.body.scale.set(1, 1, 1);
      }
      return;
    }

    if (this.state === 'recover') {
      this.stateTimer -= dt;
      if (this.driveSkeleton('recover')) {
        this.relaxToRest(dt);
      } else {
        this.pivot.rotation.x = THREE.MathUtils.lerp(this.pivot.rotation.x, 0, 1 - Math.exp(-dt * 7));
        this.pivot.rotation.z = THREE.MathUtils.lerp(this.pivot.rotation.z, 0, 1 - Math.exp(-dt * 7));
        this.body.position.y = THREE.MathUtils.lerp(this.body.position.y, -BOSS_HIP, 1 - Math.exp(-dt * 7));
        this.body.scale.lerp(ONE, 1 - Math.exp(-dt * 8));
      }
      if (this.stateTimer <= 0) {
        this.state = 'chase';
      }
      return;
    }

    if (this.state === 'telegraph_slam') {
      this.stateTimer -= dt;
      const clip = this.driveSkeleton('slam');
      if (clip) {
        this.relaxToRest(dt);
      } else {
        this.pivot.rotation.x = THREE.MathUtils.lerp(this.pivot.rotation.x, 0.42, 1 - Math.exp(-dt * 5));
        this.body.position.y = -BOSS_HIP + 0.42 * Math.sin(Math.min(1, 1 - this.stateTimer / 1.35) * Math.PI * 0.5);
        this.body.scale.set(0.95, 1.09, 0.95);
      }
      if (this.stateTimer <= 0) {
        if (!clip) {
          this.pivot.rotation.x = -0.48;
          this.body.position.y = -BOSS_HIP - 0.22;
          this.body.scale.set(1.16, 0.84, 1.16);
        }
        this.state = 'recover';
        this.stateTimer = 1.05 / tempo;
        this.attackCooldown = 2.15 / tempo;
      }
      return;
    }

    if (this.state === 'telegraph_charge') {
      this.stateTimer -= dt;
      if (this.driveSkeleton('coil')) {
        this.relaxToRest(dt);
      } else {
        this.pivot.rotation.x = THREE.MathUtils.lerp(this.pivot.rotation.x, -0.34, 1 - Math.exp(-dt * 6));
        this.body.scale.set(1.1, 0.88, 1.12);
      }
      if (this.stateTimer <= 0) {
        this.state = 'attack_charge';
        this.stateTimer = 0.95;
        this.chargeHitDealt = false;
        cb.onChargeStart(this.root.position.clone());
      }
      return;
    }

    if (this.state === 'attack_charge') {
      this.stateTimer -= dt;
      const chargeSpeed = this.phase === 2 ? 17.5 : 15.5;
      this.velocity.copy(this.chargeDir).multiplyScalar(chargeSpeed);
      this.root.position.addScaledVector(this.velocity, dt);
      if (this.driveSkeleton('run', 1.45 * tempo)) {
        this.relaxToRest(dt);
      } else {
        this.pivot.rotation.x = -0.36;
        this.pivot.rotation.z = Math.sin(t * 22) * 0.08;
      }

      if (this.hitPillar(bounds.obstacles)) {
        this.enterBreak(cb, true);
        return;
      }

      const maxR = bounds.playRadius - BOSS_RADIUS;
      const r = Math.hypot(this.root.position.x, this.root.position.z);
      if (r > maxR) {
        this.root.position.x = (this.root.position.x / r) * maxR;
        this.root.position.z = (this.root.position.z / r) * maxR;
        this.state = 'recover';
        this.stateTimer = 1.15 / tempo;
        this.attackCooldown = 2.1 / tempo;
        return;
      }

      const pDist = Math.hypot(playerPos.x - this.root.position.x, playerPos.z - this.root.position.z);
      if (!this.chargeHitDealt && pDist < BOSS_RADIUS + 0.72) {
        this.chargeHitDealt = true;
        onPlayerContactDamage(24, this.chargeDir.clone());
      }

      if (this.stateTimer <= 0) {
        this.state = 'recover';
        this.stateTimer = 1.0 / tempo;
        this.attackCooldown = 2.0 / tempo;
      }
      return;
    }

    if (this.state === 'telegraph_nova') {
      this.stateTimer -= dt;
      if (this.driveSkeleton('nova')) {
        this.relaxToRest(dt);
      } else {
        const spin = Math.sin(t * 24) * 0.08;
        this.pivot.rotation.x = 0.24;
        this.body.scale.set(1.08 + spin, 1.06 - spin, 1.08 + spin);
      }
      if (this.stateTimer <= 0) {
        cb.onNovaBurst(this.root.position.clone(), this.phase === 2 ? 12 : 8, this.phase === 2);
        this.state = 'recover';
        this.stateTimer = 1.1 / tempo;
        this.attackCooldown = 2.3 / tempo;
      }
      return;
    }

    // ---- Default state: heavy, deliberate stalk toward player -------------
    this.turnToward(dirX, dirZ, dt * 4.2 * tempo);
    const moveSpeed = this.phase === 2 ? 3.4 : 2.75;
    if (dist > 3.6) {
      this.velocity.set(dirX * moveSpeed, 0, dirZ * moveSpeed);
      this.root.position.addScaledVector(this.velocity, dt);
      this.constrain(bounds);
      this.walkPhase += dt * 3.8 * tempo;
      const stepBeat = Math.floor(this.walkPhase / Math.PI);
      if (stepBeat !== this.lastStepBeat) {
        this.lastStepBeat = stepBeat;
        cb.onFootstep?.();
      }
    } else {
      this.velocity.set(0, 0, 0);
    }

    if (this.driveSkeleton(dist > 3.6 ? 'walk' : 'idle', dist > 3.6 ? 0.95 * tempo : undefined)) {
      this.relaxToRest(dt);
    } else {
      const hitJitter = this.hitFlashTimer > 0 ? Math.sin(t * 95) * 0.08 : 0;
      const walkAmp = dist > 3.6 ? 1 : 0.12;
      this.body.position.y = -BOSS_HIP + Math.abs(Math.sin(this.walkPhase)) * 0.14 * walkAmp;
      this.pivot.rotation.x = THREE.MathUtils.lerp(this.pivot.rotation.x, -0.07 * walkAmp, 1 - Math.exp(-dt * 6));
      this.pivot.rotation.z = Math.sin(this.walkPhase) * 0.05 * walkAmp + hitJitter;
      const hitScale = this.hitFlashTimer > 0 ? 1.05 : 1.0;
      this.body.scale.set(hitScale, 1 / Math.sqrt(hitScale), hitScale);
    }

    this.attackCooldown -= dt;
    if (this.attackCooldown <= 0) {
      this.pickAttack(dist, dirX, dirZ, tempo, cb);
    }
  }

  private pickAttack(
    dist: number,
    dirX: number,
    dirZ: number,
    tempo: number,
    cb: BossCallbacks,
  ): void {
    this.attackIndex++;

    // Phase 2 fires Ember Nova with a clear 1.4s windup
    if (this.phase === 2 && this.attackIndex % 3 === 0) {
      const novaDur = 1.4 / tempo;
      this.state = 'telegraph_nova';
      this.stateTimer = novaDur;
      cb.onSpawnTelegraph(this.root.position.clone(), 3.6, novaDur, () => {});
      return;
    }

    // Colossal Stone Charge with a 1.25s clear lane telegraph
    const doCharge = dist > 6.5 ? this.attackIndex % 2 === 0 : this.attackIndex % 3 === 1;
    if (doCharge) {
      const chargeDur = 1.25 / tempo;
      this.chargeDir.set(dirX, 0, dirZ);
      this.turnToward(dirX, dirZ, 1);
      this.state = 'telegraph_charge';
      this.stateTimer = chargeDur;
      cb.onSpawnChargeTelegraph(this.root.position.clone(), this.chargeDir.clone(), BOSS_RADIUS * 2.1, 17.5, chargeDur);
      return;
    }

    // Heavy Seismic Slam with 1.35s windup
    const aimDist = Math.min(dist, 3.8);
    this.slamPos.set(this.root.position.x + dirX * aimDist, 0, this.root.position.z + dirZ * aimDist);

    const slamDur = 1.35 / tempo;
    const slamRadius = this.phase === 2 ? 4.8 : 4.2;
    const slamDamage = this.phase === 2 ? 26 : 20;
    this.state = 'telegraph_slam';
    this.stateTimer = slamDur;
    const targetPos = this.slamPos.clone();
    cb.onSpawnTelegraph(targetPos, slamRadius, slamDur, () => {
      if (!this.dead) cb.onSlamImpact(targetPos, slamRadius, slamDamage);
    });
  }

  private driveSkeleton(want: string, speed?: number): boolean {
    const anim = this.anim;
    if (!anim) return false;
    let pose = want, instance = this.stateSeq;
    if (want === 'recover') {
      const held = this.heldPose;
      if (held && anim.current === held.name && !anim.finished) {
        pose = held.name;
        instance = held.instance;
      } else {
        pose = 'idle';
      }
    } else if (want !== 'idle' && want !== 'walk' && want !== 'run') {
      this.heldPose = { name: want, instance };
    }
    return anim.pose(pose, instance, speed);
  }

  private relaxToRest(dt: number): void {
    const k = 1 - Math.exp(-dt * 18);
    this.pivot.rotation.x -= this.pivot.rotation.x * k;
    this.pivot.rotation.y -= this.pivot.rotation.y * k;
    this.pivot.rotation.z -= this.pivot.rotation.z * k;
    this.body.position.y += (-BOSS_HIP - this.body.position.y) * k;
    this.body.scale.lerp(ONE, k);
  }

  private turnToward(dirX: number, dirZ: number, rate: number): void {
    const want = Math.atan2(-dirX, -dirZ);
    let d = want - this.yaw;
    d = Math.atan2(Math.sin(d), Math.cos(d));
    this.yaw += d * Math.min(1, rate);
    this.root.rotation.y = this.yaw;
    this.facing.set(-Math.sin(this.yaw), 0, -Math.cos(this.yaw));
  }

  private hitPillar(obstacles: readonly Obstacle[]): boolean {
    const p = this.root.position;
    for (const o of obstacles) {
      const reach = o.r + BOSS_RADIUS * 0.9;
      const dx = p.x - o.x, dz = p.z - o.z;
      const d = Math.hypot(dx, dz);
      if (d < reach && d > 0) {
        p.x = o.x + (dx / d) * reach;
        p.z = o.z + (dz / d) * reach;
        return true;
      }
    }
    return false;
  }

  private constrain(bounds: Bounds): void {
    const p = this.root.position;
    const maxR = bounds.playRadius - BOSS_RADIUS;
    const r = Math.hypot(p.x, p.z);
    if (r > maxR && r > 0) {
      p.x = (p.x / r) * maxR;
      p.z = (p.z / r) * maxR;
    }
    for (const o of bounds.obstacles) {
      const reach = o.r + BOSS_RADIUS;
      const dx = p.x - o.x, dz = p.z - o.z, d = Math.hypot(dx, dz);
      if (d < reach && d > 0) {
        p.x = o.x + (dx / d) * reach;
        p.z = o.z + (dz / d) * reach;
      }
    }
  }

  refresh(): void {
    if (this.hdGlb) {
      if (this.root.visible) {
        this.hdGlb.flashUniform.value = this.flashUniform.value;
        this.hdGlb.update(0.016);
      }
      return;
    }
    this.model.mesh.updateVersion();
  }

  configure(maxHp: number, tempoScale = 1.0): void {
    this.maxHp = Math.round(maxHp * 1.35);
    this.tempoScale = tempoScale;
    this.reset();
  }

  reset(): void {
    this.hp = this.maxHp;
    this.stagger = this.maxStagger;
    this.phase = 1;
    this.phase2Triggered = false;
    this.state = 'chase';
    this.stateTimer = 0;
    this.attackCooldown = 2.2;
    this.hitFlashTimer = 0;
    this.flashUniform.value = 0;
    this.attackIndex = 0;
    this.lastStepBeat = 0;
    this.root.position.set(0, 0, -7.8);
    this.yaw = Math.PI;
    this.root.rotation.y = this.yaw;
    this.facing.set(0, 0, 1);
    this.pivot.rotation.set(0, 0, 0);
    this.body.position.y = -BOSS_HIP;
    this.body.scale.set(1, 1, 1);
    this.velocity.set(0, 0, 0);
    this.heldPose = null;
  }
}
