// The hero: movement, roll dash with i-frames, 3-hit sword combo, crit lunge,
// heavy ground slam leap-and-smash animation, and HP/hit feedback.

import * as THREE from 'three';
import { dyno } from '@sparkjsdev/spark';
import type { Input } from '../core/Input';
import type { Obstacle } from '../authoring/arena';
import { HERO_HEIGHT, HERO_HIP, bakeHeroPlaceholder } from '../authoring/hero';
import { modelShade } from '../render/SplatShade';
import { tryLoadHdGlbActor, type HdGlbActor } from '../world/HdGlbActor';
import { settings } from '../settings';
import { fetchModel, type SplatModel } from '../world/Model';
import { AnimSet, type ClipChoice } from '../world/AnimSet';
import { loadRig, type Rig } from '../world/Rig';
import { surfelsToMesh } from '../world/Surfels';

export type HeroSource = 'psf' | 'procedural';
export type ActionKind = 'none' | 'slash1' | 'slash2' | 'slash3' | 'crit' | 'slam';

// What the hero's skeleton plays for each state. The clips are recorded at a
// leisurely pace while the hero's strikes land within about 0.1 s, so every
// attack starts just before its wind-up peaks (`start`, in clip seconds) and
// plays faster (`speed`). A state the model has no clip for keeps its
// procedural motion.
const HERO_POSES: Readonly<Record<string, ClipChoice>> = {
  idle: { clip: [/^Idle$/, /Idle/] },
  run: { clip: [/^Running_A$/, /^Running/], fade: 0.15 },
  dash: { clip: /Dodge_Forward/, loop: false, fade: 0.06 },
  // sword swings, lightest to heaviest
  slash1: { clip: /1H_Melee_Attack_Slice_Horizontal/, loop: false, speed: 2.2, start: 0.1, fade: 0.05 },
  slash2: { clip: /1H_Melee_Attack_Slice_Diagonal/, loop: false, speed: 2.4, start: 0.2, fade: 0.05 },
  slash3: { clip: /1H_Melee_Attack_Chop/, loop: false, speed: 2, start: 0.4, fade: 0.05 },
  crit: { clip: /1H_Melee_Attack_Stab/, loop: false, speed: 2.4, start: 0.2, fade: 0.05 },
  slam: { clip: /1H_Melee_Attack_Chop/, loop: false, start: 0.1, fade: 0.08 },
  dead: { clip: [/^Death_A$/, /Death_A/], loop: false, fade: 0.15 },
};

export interface PlayerTuning {
  speed: number;
  accel: number;
  decel: number;
  turnRate: number;
  dashSpeed: number;
  dashEndSpeed: number;
  dashDuration: number;
  dashCooldown: number;
  maxHp: number;
}

export const PLAYER_TUNING: PlayerTuning = {
  speed: 6.8,
  accel: 18,
  decel: 26,
  turnRate: 20,
  dashSpeed: 16.5,
  dashEndSpeed: 7.5,
  dashDuration: 0.28,
  dashCooldown: 0.38,
  maxHp: 100,
};

export interface Bounds {
  playRadius: number;
  obstacles: readonly Obstacle[];
  radius: number;
}

export interface PlayerStepEvents {
  dashStarted: boolean;
  dashReady: boolean;
  running: boolean;
}

const TAU = Math.PI * 2;
const ONE = new THREE.Vector3(1, 1, 1);
const clamp01 = (v: number) => (v < 0 ? 0 : v > 1 ? 1 : v);

export class Player {
  readonly root = new THREE.Group();
  readonly velocity = new THREE.Vector3();
  readonly facing = new THREE.Vector3(0, 0, -1);
  readonly model: SplatModel;
  readonly hdGlb: HdGlbActor | null;
  readonly rig: Rig | null;
  /** State-to-clip mapping; null for the procedural stand-in. */
  readonly anim: AnimSet | null;
  readonly source: HeroSource;
  readonly tuning: PlayerTuning;

  hp: number;
  maxHp: number;
  invulnTimer = 0;
  hurtFlashTimer = 0;

  dashT = -1;
  dashCooldown = 0;
  dashLift = 0;

  // Skill cooldowns (seconds)
  slashCooldown = 0;
  critCooldown = 0;
  slamCooldown = 0;
  readonly critMaxCooldown = 3.2;
  readonly slamMaxCooldown = 5.5;

  // Procedural combat action animation state
  actionKind: ActionKind = 'none';
  private actionT = 0;
  private actionDur = 0;
  private comboStep = 0;
  private comboResetTimer = 0;

  private readonly flashUniform: ReturnType<typeof dyno.dynoFloat>;
  private readonly pivot = new THREE.Group();
  private readonly body = new THREE.Group();
  private readonly dashDir = new THREE.Vector3(0, 0, -1);
  private readonly move = new THREE.Vector2();
  private readonly target = new THREE.Vector3();
  private readonly dir = new THREE.Vector3();
  private yaw = 0;
  private phase = 0;
  private readyPopT = 0;
  // Numbered so the skeleton can tell one slash or roll from the next
  private actionSeq = 0;
  private dashSeq = 0;
  /** The last action pose asked for, so it can play out while the hero stands still. */
  private heldPose: { name: string; instance: number } | null = null;

  private constructor(
    model: SplatModel,
    hdGlb: HdGlbActor | null,
    rig: Rig | null,
    source: HeroSource,
    tuning: PlayerTuning,
    flashUniform: ReturnType<typeof dyno.dynoFloat>,
  ) {
    this.model = model;
    this.hdGlb = hdGlb;
    this.rig = rig;
    this.anim = rig ? new AnimSet(rig, HERO_POSES) : null;
    this.source = source;
    this.tuning = { ...tuning };
    this.flashUniform = flashUniform;
    this.maxHp = this.tuning.maxHp;
    this.hp = this.maxHp;

    this.pivot.position.y = HERO_HIP;
    this.body.position.y = -HERO_HIP;
    if (hdGlb) {
      model.mesh.visible = false;
      this.body.add(hdGlb.root);
    }
    this.body.add(model.mesh);
    this.pivot.add(this.body);
    this.root.add(this.pivot);
  }

  static async create(tuning: PlayerTuning = PLAYER_TUNING): Promise<Player> {
    const flashUniform = dyno.dynoFloat(0);
    const [hdGlb, model] = await Promise.all([
      tryLoadHdGlbActor('ash', HERO_HEIGHT),
      fetchModel('hero', { height: HERO_HEIGHT, flash: flashUniform, detail: settings.modelDetail }),
    ]);
    if (model) {
      model.mesh.rotation.y = Math.PI;
      let rig: Rig | null = null;
      try {
        rig = await loadRig('hero', model);
      } catch (error) {
        throw new Error(`hero.rig.glb could not be loaded: ${error instanceof Error ? error.message : String(error)}`, { cause: error });
      }
      const player = new Player(model, hdGlb, rig, 'psf', tuning, flashUniform);
      player.anim?.pose('idle');
      return player;
    }
    const surfels = bakeHeroPlaceholder();
    const placeholder: SplatModel = {
      mesh: surfelsToMesh(surfels, modelShade({ flash: flashUniform })),
      count: surfels.count,
      fileCount: surfels.count,
      extent: [1.44, 2.08, 0.82],
      pivot: new THREE.Vector3(),
      scale: 1,
      skin: null,
    };
    return new Player(placeholder, hdGlb, null, 'procedural', tuning, flashUniform);
  }

  get dashing(): boolean {
    return this.dashT >= 0;
  }

  get dead(): boolean {
    return this.hp <= 0;
  }

  get invulnerable(): boolean {
    return this.invulnTimer > 0 || (this.dashing && this.dashT < this.tuning.dashDuration * 0.82);
  }

  /** Face a world/island-space target point (e.g. Boss) when attacking. */
  faceToward(targetPos: THREE.Vector3): void {
    const dx = targetPos.x - this.root.position.x;
    const dz = targetPos.z - this.root.position.z;
    if (dx * dx + dz * dz < 1e-4) return;
    this.yaw = Math.atan2(-dx, -dz);
    this.root.rotation.y = this.yaw;
    this.facing.set(-Math.sin(this.yaw), 0, -Math.cos(this.yaw));
  }

  /** Starts a 3-hit sword combo swing. Returns combo step (1, 2, or 3), or 0 if on cooldown. */
  trySlash(autoAimTarget?: THREE.Vector3): 0 | 1 | 2 | 3 {
    if (this.dead || this.dashing || this.slashCooldown > 0 || this.actionKind === 'slam') return 0;
    if (autoAimTarget) {
      const d = Math.hypot(autoAimTarget.x - this.root.position.x, autoAimTarget.z - this.root.position.z);
      if (d < 5.5) this.faceToward(autoAimTarget);
    }
    this.comboStep = this.comboResetTimer > 0 ? ((this.comboStep % 3) + 1) : 1;
    this.comboResetTimer = 0.85;
    this.actionKind = this.comboStep === 1 ? 'slash1' : this.comboStep === 2 ? 'slash2' : 'slash3';
    this.actionSeq++;
    this.actionT = 0;
    this.actionDur = this.comboStep === 3 ? 0.34 : 0.24;
    this.slashCooldown = this.comboStep === 3 ? 0.32 : 0.2;
    // Snappy forward combat step
    this.velocity.copy(this.facing).multiplyScalar(this.comboStep === 3 ? 7.5 : 4.8);
    return this.comboStep as 1 | 2 | 3;
  }

  /** Starts skill 2 (Crit Lunge Strike). */
  tryCrit(autoAimTarget?: THREE.Vector3): boolean {
    if (this.dead || this.dashing || this.critCooldown > 0 || this.actionKind === 'slam') return false;
    if (autoAimTarget) {
      const d = Math.hypot(autoAimTarget.x - this.root.position.x, autoAimTarget.z - this.root.position.z);
      if (d < 7.5) this.faceToward(autoAimTarget);
    }
    this.actionKind = 'crit';
    this.actionSeq++;
    this.actionT = 0;
    this.actionDur = 0.32;
    this.critCooldown = this.critMaxCooldown;
    this.velocity.copy(this.facing).multiplyScalar(11.5);
    return true;
  }

  /** Starts skill 3 (Telegraphed Leap & Ground Slam). */
  trySlam(autoAimTarget?: THREE.Vector3): boolean {
    if (this.dead || this.dashing || this.slamCooldown > 0 || this.actionKind === 'slam') return false;
    if (autoAimTarget) {
      const d = Math.hypot(autoAimTarget.x - this.root.position.x, autoAimTarget.z - this.root.position.z);
      if (d < 8.5) this.faceToward(autoAimTarget);
    }
    this.actionKind = 'slam';
    this.actionSeq++;
    this.actionT = 0;
    this.actionDur = 0.68; // 0.45s leap/charge + 0.23s slam recovery
    this.slamCooldown = this.slamMaxCooldown;
    this.velocity.copy(this.facing).multiplyScalar(2.6);
    return true;
  }

  /** Applies damage to the hero. Returns true if damage landed (not invulnerable). */
  takeDamage(amount: number, knockbackDir?: THREE.Vector3): boolean {
    if (this.dead || this.invulnerable) return false;
    this.hp = Math.max(0, this.hp - amount);
    this.invulnTimer = 0.65;
    this.hurtFlashTimer = 0.2;
    if (knockbackDir) {
      this.velocity.copy(knockbackDir).multiplyScalar(8.5);
    }
    return true;
  }

  update(dt: number, t: number, input: Input, bounds: Bounds, cameraYaw = 0): PlayerStepEvents {
    const tuning = this.tuning;
    const events: PlayerStepEvents = { dashStarted: false, dashReady: false, running: false };

    if (this.invulnTimer > 0) this.invulnTimer = Math.max(0, this.invulnTimer - dt);
    if (this.hurtFlashTimer > 0) this.hurtFlashTimer = Math.max(0, this.hurtFlashTimer - dt);
    this.flashUniform.value = this.hurtFlashTimer > 0 ? Math.min(1, this.hurtFlashTimer / 0.14) : 0;
    if (this.slashCooldown > 0) this.slashCooldown = Math.max(0, this.slashCooldown - dt);
    if (this.critCooldown > 0) this.critCooldown = Math.max(0, this.critCooldown - dt);
    if (this.slamCooldown > 0) this.slamCooldown = Math.max(0, this.slamCooldown - dt);
    if (this.comboResetTimer > 0) this.comboResetTimer = Math.max(0, this.comboResetTimer - dt);

    if (this.dead) {
      if (this.driveSkeleton(0, false)) {
        this.relaxToRest(dt);
      } else {
        this.pivot.rotation.x = THREE.MathUtils.lerp(this.pivot.rotation.x, Math.PI * 0.48, 1 - Math.exp(-dt * 8));
        this.body.position.y = THREE.MathUtils.lerp(this.body.position.y, -HERO_HIP - 0.35, 1 - Math.exp(-dt * 8));
      }
      return events;
    }

    const hasMove = input.readMove(this.move).lengthSq() > 0;
    if (hasMove) {
      const c = Math.cos(cameraYaw);
      const s = Math.sin(cameraYaw);
      this.dir.set(this.move.x * c + this.move.y * s, 0, -this.move.x * s + this.move.y * c);
    } else {
      this.dir.set(0, 0, 0);
    }

    // ---- dash (can cancel normal slashes for crisp action feel) -----------
    if (this.dashCooldown > 0) {
      const prev = this.dashCooldown;
      this.dashCooldown = Math.max(0, this.dashCooldown - dt);
      if (prev > 0 && this.dashCooldown === 0) {
        this.readyPopT = 0.16;
        events.dashReady = true;
      }
    }
    if (this.readyPopT > 0) this.readyPopT = Math.max(0, this.readyPopT - dt);

    if (!this.dashing && this.dashCooldown <= 0 && input.consumeDash()) {
      this.actionKind = 'none';
      this.dashSeq++;
      this.dashT = 0;
      this.dashDir.copy(hasMove ? this.dir : this.facing);
      this.yaw = Math.atan2(-this.dashDir.x, -this.dashDir.z);
      this.phase = 0;
      events.dashStarted = true;
    }

    // Advance active combat animation
    if (this.actionKind !== 'none') {
      this.actionT += dt;
      if (this.actionT >= this.actionDur) {
        this.actionKind = 'none';
        this.actionT = 0;
      }
    }

    if (this.dashing) {
      this.dashT += dt;
      const k = clamp01(this.dashT / tuning.dashDuration);
      this.velocity.copy(this.dashDir).multiplyScalar(THREE.MathUtils.lerp(tuning.dashSpeed, tuning.dashEndSpeed, k * k));
      if (k >= 1) {
        this.dashT = -1;
        this.dashCooldown = tuning.dashCooldown;
      }
    } else if (this.actionKind !== 'none') {
      // Combat lunge decelerates quickly for weighty strikes
      const damp = this.actionKind === 'slam' ? 6 : 11;
      this.velocity.multiplyScalar(Math.exp(-damp * dt));
    } else {
      this.target.copy(this.dir).multiplyScalar(tuning.speed);
      const rate = hasMove ? tuning.accel : tuning.decel;
      this.velocity.lerp(this.target, 1 - Math.exp(-rate * dt));
      if (!hasMove && this.velocity.lengthSq() < 0.0025) this.velocity.set(0, 0, 0);
    }

    this.root.position.addScaledVector(this.velocity, dt);
    this.constrain(bounds);

    // ---- facing -----------------------------------------------------------
    const speed = Math.hypot(this.velocity.x, this.velocity.z);
    if (!this.dashing && this.actionKind === 'none') {
      const turnTo = hasMove ? this.dir : speed > 0.4 ? this.dir.copy(this.velocity).normalize() : null;
      if (turnTo) {
        const want = Math.atan2(-turnTo.x, -turnTo.z);
        let d = want - this.yaw;
        d = Math.atan2(Math.sin(d), Math.cos(d));
        this.yaw += d * (1 - Math.exp(-tuning.turnRate * dt));
      }
    }
    this.root.rotation.y = this.yaw;
    this.facing.set(-Math.sin(this.yaw), 0, -Math.cos(this.yaw));

    // ---- animation ----------------------------------------------------------
    const run = Math.min(1, speed / Math.max(tuning.speed, 0.1));
    events.running = !this.dashing && this.actionKind === 'none' && run > 0.55;

    // when a skeletal clip has the body, the procedural motion below stands back
    const clip = this.driveSkeleton(run, hasMove);
    if (this.dashing) {
      if (clip) {
        this.dashLift = 0;
        this.relaxToRest(dt);
      } else {
        const k = clamp01(this.dashT / tuning.dashDuration);
        const eased = k < 0.5 ? 2 * k * k : 1 - (-2 * k + 2) ** 2 / 2;
        const tuck = Math.sin(k * Math.PI);
        this.dashLift = tuck;
        this.pivot.rotation.set(-eased * TAU, 0, 0);
        this.body.position.y = -HERO_HIP + 0.14 * tuck;
        this.body.scale.set(1 + 0.08 * tuck, 1 - 0.12 * tuck, 1 + 0.08 * tuck);
      }
    } else if (this.actionKind !== 'none') {
      if (clip) this.leapSlam(dt);
      else this.animateCombatAction();
    } else if (clip) {
      this.dashLift = 0;
      this.relaxToRest(dt);
    } else {
      this.dashLift = 0;
      if (this.pivot.rotation.x < -TAU / 2) this.pivot.rotation.x = 0;
      this.phase += dt * (3 + 9.5 * run);
      const bob = run > 0.02 ? Math.abs(Math.sin(this.phase)) * 0.055 * run : Math.sin(t * 2.6) * 0.015;
      this.body.position.y = -HERO_HIP + bob;
      this.pivot.rotation.x = THREE.MathUtils.lerp(this.pivot.rotation.x, -0.18 * run, 1 - Math.exp(-dt * 12));
      this.pivot.rotation.y = THREE.MathUtils.lerp(this.pivot.rotation.y, 0, 1 - Math.exp(-dt * 14));
      this.pivot.rotation.z = Math.sin(this.phase) * 0.055 * run;
      const pop = this.readyPopT > 0 ? Math.sin((this.readyPopT / 0.16) * Math.PI) * 0.07 : 0;
      const hurtShake = this.hurtFlashTimer > 0 ? Math.sin(t * 90) * 0.08 : 0;
      const stretch = 1 + 0.045 * run * Math.sin(this.phase * 2) + pop;
      this.body.scale.set(1 / Math.sqrt(stretch) + hurtShake, stretch, 1 / Math.sqrt(stretch));
    }

    return events;
  }

  /**
   * Asks the skeleton for the clip that matches what the hero is doing.
   * Returns false when the model has no clip for it (or no skeleton): the
   * procedural motion takes over for that state only.
   */
  private driveSkeleton(run: number, moving: boolean): boolean {
    const anim = this.anim;
    if (!anim) return false;
    if (this.dead) return anim.pose('dead');

    let pose: string, instance = 0, speed: number | undefined;
    if (this.dashing) {
      pose = 'dash';
      instance = this.dashSeq;
    } else if (this.actionKind !== 'none') {
      pose = this.actionKind;
      instance = this.actionSeq;
    } else {
      // off the keys: let the last swing or roll play out, even while its
      // leftover speed dies down, unless the hero moves or acts again
      const held = this.heldPose;
      const playing = held && anim.current === held.name && !anim.finished ? held : null;
      if (moving || (run > 0.08 && !playing)) {
        pose = 'run';
        speed = 0.6 + 0.55 * run; // the stride keeps pace with the actual speed
      } else if (playing) {
        pose = playing.name;
        instance = playing.instance;
      } else {
        pose = 'idle';
      }
    }
    if (pose !== 'run' && pose !== 'idle') this.heldPose = { name: pose, instance };
    return anim.pose(pose, instance, speed);
  }

  /** A combat action driven by a clip. The slam keeps its leap: the clip swings the arms, the body rises here. */
  private leapSlam(dt: number): void {
    const k = clamp01(this.actionT / Math.max(this.actionDur, 0.01));
    this.relaxToRest(dt);
    this.dashLift = 0;
    this.body.position.y = -HERO_HIP;
    if (this.actionKind !== 'slam') return;
    const smashAt = 0.66;
    const jump = k < smashAt ? Math.sin((k / smashAt) * Math.PI * 0.85) : 0;
    const impact = k >= smashAt ? Math.exp(-((k - smashAt) / (1 - smashAt)) * 6) : 0;
    this.body.position.y = -HERO_HIP + 0.78 * jump - 0.12 * impact;
    this.dashLift = jump * 0.85;
  }

  /** Eases the procedural pivot and body transforms back to where a clip expects them. */
  private relaxToRest(dt: number): void {
    // a finished somersault is a full turn down; call that zero
    if (this.pivot.rotation.x < -TAU / 2) this.pivot.rotation.x = 0;
    const k = 1 - Math.exp(-dt * 18);
    this.pivot.rotation.x -= this.pivot.rotation.x * k;
    this.pivot.rotation.y -= this.pivot.rotation.y * k;
    this.pivot.rotation.z -= this.pivot.rotation.z * k;
    this.body.position.y += (-HERO_HIP - this.body.position.y) * k;
    this.body.scale.lerp(ONE, k);
  }

  private animateCombatAction(): void {
    const k = clamp01(this.actionT / Math.max(this.actionDur, 0.01));
    if (this.actionKind === 'slash1' || this.actionKind === 'slash2') {
      const dir = this.actionKind === 'slash1' ? 1 : -1;
      // Snappy torso whip twist + forward lean
      const swing = k < 0.22 ? THREE.MathUtils.lerp(0, 0.55 * dir, k / 0.22) : THREE.MathUtils.lerp(0.55 * dir, -0.95 * dir, Math.min(1, (k - 0.22) / 0.35));
      const settle = k > 0.65 ? (k - 0.65) / 0.35 : 0;
      this.pivot.rotation.y = THREE.MathUtils.lerp(swing, 0, settle);
      this.pivot.rotation.x = -0.32 * Math.sin(k * Math.PI);
      this.pivot.rotation.z = 0.22 * dir * Math.sin(k * Math.PI);
      this.body.position.y = -HERO_HIP + 0.08 * Math.sin(k * Math.PI);
      const sq = 1 + 0.12 * Math.sin(k * Math.PI);
      this.body.scale.set(sq, 1 / Math.sqrt(sq), sq);
      this.dashLift = 0.15 * Math.sin(k * Math.PI);
    } else if (this.actionKind === 'slash3') {
      // Full 360° heroic spin finisher
      const spin = k < 0.7 ? (k / 0.7) * TAU : TAU;
      this.pivot.rotation.y = -spin;
      this.pivot.rotation.x = -0.36 * Math.sin(k * Math.PI);
      this.pivot.rotation.z = 0.18 * Math.sin(k * Math.PI);
      const lift = Math.sin(k * Math.PI);
      this.body.position.y = -HERO_HIP + 0.26 * lift;
      this.body.scale.set(1 + 0.1 * lift, 1 - 0.06 * lift, 1 + 0.1 * lift);
      this.dashLift = lift * 0.5;
    } else if (this.actionKind === 'crit') {
      // Piercing forward lunge thrust
      const lunge = Math.sin(Math.min(1, k * 1.4) * Math.PI);
      this.pivot.rotation.x = -0.52 * lunge;
      this.pivot.rotation.y = -0.45 * lunge;
      this.pivot.rotation.z = 0;
      this.body.position.y = -HERO_HIP + 0.16 * lunge;
      this.body.scale.set(1 - 0.12 * lunge, 1 + 0.16 * lunge, 1 + 0.18 * lunge);
      this.dashLift = lunge * 0.35;
    } else if (this.actionKind === 'slam') {
      // 0..0.66 = leap up & raise sword (matches 0.45s telegraph), 0.66..1 = violent smash down
      const smashAt = 0.66;
      if (k < smashAt) {
        const u = k / smashAt;
        const jump = Math.sin(u * Math.PI * 0.85);
        this.pivot.rotation.x = 0.42 * jump; // lean back charging
        this.pivot.rotation.y = Math.sin(u * Math.PI) * 0.25;
        this.pivot.rotation.z = 0;
        this.body.position.y = -HERO_HIP + 0.78 * jump;
        this.body.scale.set(1 - 0.1 * jump, 1 + 0.15 * jump, 1 - 0.1 * jump);
        this.dashLift = jump * 0.85;
      } else {
        const u = (k - smashAt) / (1 - smashAt);
        const impact = Math.exp(-u * 6);
        this.pivot.rotation.x = -0.58 * impact;
        this.pivot.rotation.y = 0;
        this.pivot.rotation.z = 0;
        this.body.position.y = -HERO_HIP - 0.12 * impact;
        this.body.scale.set(1 + 0.24 * impact, 1 - 0.26 * impact, 1 + 0.24 * impact);
        this.dashLift = 0;
      }
    }
  }

  private lastAnimT = 0;

  animate(t: number): void {
    const dt = this.lastAnimT > 0 ? Math.min(0.05, Math.max(0, t - this.lastAnimT)) : 0.016;
    this.lastAnimT = t;
    if (this.hdGlb) {
      this.hdGlb.flashUniform.value = this.flashUniform.value;
      const speed = Math.hypot(this.velocity.x, this.velocity.z);
      if (this.dead) this.hdGlb.playPose('dead');
      else if (this.dashing) this.hdGlb.playPose('dash');
      else if (this.actionKind !== 'none') this.hdGlb.playPose('attack');
      else if (speed > 0.35) this.hdGlb.playPose('run');
      else this.hdGlb.playPose('idle');
      this.hdGlb.update(dt);
      return;
    }
    this.rig?.update(t);
  }

  refresh(): void {
    if (!this.hdGlb) this.model.mesh.updateVersion();
  }

  reset(): void {
    this.hp = this.maxHp;
    this.invulnTimer = 0;
    this.hurtFlashTimer = 0;
    this.flashUniform.value = 0;
    this.root.position.set(0, 0, 7.4);
    this.velocity.set(0, 0, 0);
    this.dashT = -1;
    this.dashCooldown = 0;
    this.dashLift = 0;
    this.slashCooldown = 0;
    this.critCooldown = 0;
    this.slamCooldown = 0;
    this.actionKind = 'none';
    this.actionT = 0;
    this.comboStep = 0;
    this.comboResetTimer = 0;
    this.readyPopT = 0;
    this.heldPose = null;
    this.yaw = 0;
    this.root.rotation.y = 0;
    this.facing.set(0, 0, -1);
    this.pivot.rotation.set(0, 0, 0);
    this.body.position.y = -HERO_HIP;
    this.body.scale.set(1, 1, 1);
  }

  private constrain(bounds: Bounds): void {
    const p = this.root.position, v = this.velocity;
    const rim = (): void => {
      const max = bounds.playRadius - bounds.radius;
      const r = Math.hypot(p.x, p.z);
      if (r <= max || r === 0) return;
      const nx = p.x / r, nz = p.z / r;
      p.x = nx * max;
      p.z = nz * max;
      const outward = v.x * nx + v.z * nz;
      if (outward > 0) {
        v.x -= outward * nx;
        v.z -= outward * nz;
      }
    };
    rim();
    for (const o of bounds.obstacles) {
      const reach = o.r + bounds.radius;
      const dx = p.x - o.x, dz = p.z - o.z, d = Math.hypot(dx, dz);
      if (d >= reach || d === 0) continue;
      const nx = dx / d, nz = dz / d;
      p.x = o.x + nx * reach;
      p.z = o.z + nz * reach;
      const inward = -(v.x * nx + v.z * nz);
      if (inward > 0) {
        v.x += inward * nx;
        v.z += inward * nz;
      }
    }
    rim();
  }
}
