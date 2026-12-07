// Dual-track Combat VFX Manager:
// Combines depth-tested mesh effects and patch-gg/pixelfx 2D billboards (crit-hit,
// ground-slam, fire-tornado, lightning-strike, meteor) with threejs-aaa-vfx-builder
// 5-beat choreography (anticipation telegraph -> burst -> hitstop -> ImpactPostPass).

import * as THREE from 'three';
import * as critHitMod from '../vendor/pixelfx/fx/impacts/crit-hit.js';
import * as groundSlamMod from '../vendor/pixelfx/fx/impacts/ground-slam.js';
import * as parryMod from '../vendor/pixelfx/fx/impacts/parry.js';
import * as fireTornadoMod from '../vendor/pixelfx/fx/fire/fire-tornado.js';
import * as flamePillarMod from '../vendor/pixelfx/fx/fire/flame-pillar.js';
import * as meteorMod from '../vendor/pixelfx/fx/fire/meteor.js';
import * as chainLightningMod from '../vendor/pixelfx/fx/lightning/chain-lightning.js';
import * as lightningStrikeMod from '../vendor/pixelfx/fx/lightning/lightning-strike.js';
import type { AudioSynth } from '../core/AudioSynth';
import type { ImpactPostPass } from '../render/ImpactPostPass';
import type { ActorSockets } from '../world/HdGlbActor';
import { CombatMeshEffects } from './CombatMeshEffects';
import { ChargeTelegraph, GroundTelegraph, type TelegraphLike } from './GroundTelegraph';
import { PixelFxBillboard } from './PixelFxBillboard';
import { clamp01, easeOutCubic, pulseEnvelope } from './VfxTimeline';

const SLASH_PALETTE = ['#262a35', '#4a121c', '#8e2130', '#d8484e', '#a97a2a', '#ecc453', '#ffffff'];
const CRIT_PALETTE = ['#1a1519', '#4a121c', '#8e2130', '#d8484e', '#a97a2a', '#ecc453', '#fff0a8', '#ffffff'];
const SLAM_PALETTE = ['#1a1519', '#4a121c', '#8e2130', '#d8484e', '#ecc453', '#fff0b4', '#ffffff'];

interface OpticalBurst {
  age: number;
  duration: number;
  worldAnchor: THREE.Vector3;
  impactMode: number;
  impactFramesDur: number;
  shockwaveStrength: number;
  flashStrength: number;
  chromaStrength: number;
  washStrength: number;
  washA: string;
  washB: string;
  angle: number;
}

interface ActiveTornado {
  billboard: PixelFxBillboard;
  pos: THREE.Vector3;
  dir: THREE.Vector3;
  speed: number;
  age: number;
  duration: number;
  tickTimer: number;
  getTargetPos?: () => THREE.Vector3 | null;
  onTick: (pos: THREE.Vector3) => void;
}

interface ScheduledEvent {
  timer: number;
  fn: () => void;
}

export interface CombatVfxCallbacks {
  onHitstop: (seconds: number) => void;
  onShake: (trauma: number, duration?: number) => void;
}

export class CombatVfxManager {
  readonly group = new THREE.Group();

  private readonly meshEffects = new CombatMeshEffects(this.group);
  private tacticsBolt: {
    elapsed: number; duration: number;
    visual: ReturnType<CombatMeshEffects['bolt']>;
    arrive: () => void;
  } | null = null;
  private readonly billboards: PixelFxBillboard[] = [];
  private readonly telegraphs: TelegraphLike[] = [];
  private readonly tornadoes: ActiveTornado[] = [];
  private readonly scheduled: ScheduledEvent[] = [];
  private optical: OpticalBurst | null = null;
  private seedCounter = 101;
  private readonly _worldAnchor = new THREE.Vector3();

  constructor(
    private readonly impactPass: ImpactPostPass,
    private readonly audio: AudioSynth,
    private readonly cb: CombatVfxCallbacks,
  ) {}

  get meshEffectsActive(): boolean {
    return this.tacticsBolt !== null || this.meshEffects.active;
  }

  /** Hero sword slash (combo 1/2/3), centered accurately in front of the knight. */
  triggerSlash(
    heroLocalPos: THREE.Vector3,
    facing: THREE.Vector3,
    camera: THREE.Camera,
    comboStep: 1 | 2 | 3,
    hitPos?: THREE.Vector3,
    customPalette?: string[],
    sockets?: ActorSockets,
  ): void {
    const pos = heroLocalPos.clone().addScaledVector(facing, 0.18);
    pos.y += 1.05;

    const camRight = new THREE.Vector3(1, 0, 0).applyQuaternion(camera.quaternion);
    const baseFlip = facing.dot(camRight) < 0;
    const flip = comboStep === 2 ? !baseFlip : baseFlip;

    const palette = customPalette ?? SLASH_PALETTE;
    const color = palette.at(-2) ?? '#ecc453';
    if (!sockets?.drawnBladeArc) this.meshEffects.slash(pos, facing, color, comboStep === 3, comboStep === 2, sockets);
    if (hitPos) {
      const impact = hitPos.clone();
      impact.y += 1.2;
      this.meshEffects.hit(impact, color, comboStep === 3);
    }

    if (hitPos && comboStep === 3) {
      const spark = new PixelFxBillboard(critHitMod, hitPos.clone().setY(1.6), {
        worldPerPixel: 0.028,
        align: 'center',
        flip,
        lightK: 1.35,
        fxOptions: { palette: CRIT_PALETTE, seed: this.nextSeed() },
      });
      this.billboards.push(spark);
      this.group.add(spark.mesh);
    }

    this.audio.playSlash();
    if (hitPos) {
      this.cb.onHitstop(comboStep === 3 ? 0.068 : 0.036);
      this.cb.onShake(comboStep === 3 ? 0.55 : 0.25, comboStep === 3 ? 0.24 : 0.15);
      this.startOptical({
        duration: comboStep === 3 ? 0.34 : 0.2,
        anchorLocal: hitPos.clone().setY(1.3),
        impactMode: 1,
        impactFramesDur: comboStep === 3 ? 0.04 : 0,
        shockwaveStrength: comboStep === 3 ? 0.78 : 0.34,
        flashStrength: comboStep === 3 ? 0.55 : 0.26,
        chromaStrength: comboStep === 3 ? 0.014 : 0.006,
        washStrength: comboStep === 3 ? 0.2 : 0.08,
        washA: '#d8484e',
        washB: '#ecc453',
        angle: flip ? 0.42 : -0.42,
      });
    } else {
      this.cb.onShake(0.12, 0.1);
    }
  }

  /** Hero Skill 2: Thunder Lance — piercing strike + sky Lightning Strike follow-up! */
  triggerLightningStrike(
    impactLocalPos: THREE.Vector3,
    facing: THREE.Vector3,
    camera: THREE.Camera,
    connected: boolean,
    onBoltImpact?: () => void,
  ): void {
    const floorPos = impactLocalPos.clone().setY(0);
    const hitPos = impactLocalPos.clone().setY(1.4);
    const camRight = new THREE.Vector3(1, 0, 0).applyQuaternion(camera.quaternion);
    const flip = facing.dot(camRight) < 0;

    // Immediate crisp impact spark
    const critBb = new PixelFxBillboard(critHitMod, hitPos, {
      worldPerPixel: 0.032,
      align: 'center',
      flip,
      lightK: 1.35,
      fxOptions: { palette: ['#12182b', '#264488', '#4888e8', '#8ad2ff', '#ffffff'], seed: this.nextSeed() },
    });
    this.billboards.push(critBb);
    this.group.add(critBb.mesh);

    // Towering sky lightning strike pinned on the ground
    const boltBb = new PixelFxBillboard(lightningStrikeMod, floorPos, {
      worldPerPixel: 0.042,
      align: 'ground',
      lightK: 1.45,
      fxOptions: { seed: this.nextSeed() },
    });
    this.billboards.push(boltBb);
    this.group.add(boltBb.mesh);

    this.audio.playCrit();
    this.cb.onHitstop(connected ? 0.065 : 0.03);
    this.cb.onShake(connected ? 0.55 : 0.28, 0.24);

    // Lightning bolt reaches the marked ground at t = 0.74s.
    this.meshEffects.rune(floorPos, 'lightning', 0.74);
    this.scheduled.push({
      timer: 0.74,
      fn: () => {
        this.meshEffects.burst(floorPos, 'lightning', 1.15);
        this.audio.playSlam();
        this.cb.onHitstop(0.085);
        this.cb.onShake(0.85, 0.34);
        this.startOptical({
          duration: 0.48,
          anchorLocal: floorPos.clone().setY(1.2),
          impactMode: 1,
          impactFramesDur: 0.055,
          shockwaveStrength: 1.05,
          flashStrength: 0.78,
          chromaStrength: 0.018,
          washStrength: 0.3,
          washA: '#5fa8e8',
          washB: '#fff0a8',
          angle: 0.1,
        });
        onBoltImpact?.();
      },
    });
  }

  /** Hero Skill 3: Blazing Fire Tornado — traveling vortex dealing rapid multi-hit fire damage! */
  triggerFireTornado(
    originPos: THREE.Vector3,
    dir: THREE.Vector3,
    getTargetPos: () => THREE.Vector3 | null,
    onTick: (pos: THREE.Vector3) => void,
    duration = 2.8,
  ): void {
    const startPos = originPos.clone().setY(0);
    const bb = new PixelFxBillboard(fireTornadoMod, startPos, {
      worldPerPixel: 0.046,
      align: 'ground',
      lightK: 1.4,
      maxDuration: duration,
      fxOptions: {
        height: 86,
        seed: this.nextSeed(),
      },
    });
    this.group.add(bb.mesh);

    this.meshEffects.burst(startPos, 'fire', 0.72);
    this.tornadoes.push({
      billboard: bb,
      pos: startPos,
      dir: dir.clone().setY(0).normalize(),
      speed: 4.8,
      age: 0,
      duration,
      tickTimer: 0.08,
      getTargetPos,
      onTick,
    });

    this.audio.playCharge();
    this.cb.onShake(0.42, 0.3);
    this.startOptical({
      duration: 0.42,
      anchorLocal: startPos.clone().setY(1.5),
      impactMode: 2,
      impactFramesDur: 0.03,
      shockwaveStrength: 0.72,
      flashStrength: 0.48,
      chromaStrength: 0.012,
      washStrength: 0.22,
      washA: '#f2561d',
      washB: '#ffc23d',
      angle: 0,
    });
  }

  /** Skill 2 Mod: Chain Lightning — 3 rapid arcing shock pulses across a wide zone! */
  triggerChainLightning(impactLocalPos: THREE.Vector3, onPulse: (pulseIdx: number) => void): void {
    const anchor = impactLocalPos.clone().setY(1.35);
    const bb = new PixelFxBillboard(chainLightningMod, anchor, {
      worldPerPixel: 0.044,
      align: 'center',
      lightK: 1.5,
      fxOptions: { seed: this.nextSeed() },
    });
    this.billboards.push(bb);
    this.group.add(bb.mesh);

    this.audio.playCrit();
    this.cb.onShake(0.45, 0.25);
    [0.08, 0.26, 0.44].forEach((delay, idx) => {
      this.scheduled.push({
        timer: delay,
        fn: () => {
          this.meshEffects.burst(impactLocalPos, 'lightning', idx === 2 ? 1.05 : 0.67);
          this.audio.playCrit();
          this.cb.onHitstop(idx === 2 ? 0.065 : 0.025);
          this.cb.onShake(idx === 2 ? 0.72 : 0.35, 0.22);
          this.startOptical({
            duration: 0.32,
            anchorLocal: anchor,
            impactMode: 1,
            impactFramesDur: idx === 2 ? 0.045 : 0.015,
            shockwaveStrength: idx === 2 ? 0.95 : 0.48,
            flashStrength: idx === 2 ? 0.68 : 0.35,
            chromaStrength: 0.014,
            washStrength: 0.22,
            washA: '#5fa8e8',
            washB: '#d6f4ff',
            angle: idx === 1 ? -0.3 : 0.3,
          });
          onPulse(idx);
        },
      });
    });
  }

  /** Skill 3 Mod: Cascading Flame Pillars — 3 magma pillars erupting forward in sequence! */
  triggerFlamePillar(startPos: THREE.Vector3, facing: THREE.Vector3, onErupt: (pos: THREE.Vector3, idx: number) => void): void {
    const dir = facing.clone().setY(0).normalize();
    this.audio.playCharge();
    [0, 1, 2].forEach((idx) => {
      const pillarPos = startPos.clone().addScaledVector(dir, idx * 2.15).setY(0);
      this.scheduled.push({
        timer: idx * 0.16,
        fn: () => {
          this.meshEffects.burst(pillarPos, 'fire', idx === 2 ? 1.18 : 0.92);
          const bb = new PixelFxBillboard(flamePillarMod, pillarPos, {
            worldPerPixel: 0.046,
            align: 'ground',
            lightK: 1.5,
            fxOptions: { seed: this.nextSeed() },
          });
          this.billboards.push(bb);
          this.group.add(bb.mesh);
          this.audio.playSlam();
          this.cb.onHitstop(idx === 2 ? 0.075 : 0.03);
          this.cb.onShake(idx === 2 ? 0.9 : 0.52, 0.28);
          this.startOptical({
            duration: 0.42,
            anchorLocal: pillarPos.clone().setY(1.4),
            impactMode: 2,
            impactFramesDur: idx === 2 ? 0.05 : 0.02,
            shockwaveStrength: idx === 2 ? 1.05 : 0.62,
            flashStrength: idx === 2 ? 0.72 : 0.42,
            chromaStrength: 0.016,
            washStrength: 0.26,
            washA: '#f2561d',
            washB: '#ffc23d',
            angle: 0,
          });
          onErupt(pillarPos, idx);
        },
      });
    });
  }

  /** Dual Link Burst [V]: Starfall Meteor streaking from the sky with massive impact! */
  triggerStarfallMeteor(targetPos: THREE.Vector3, onImpact: () => void): void {
    const floorPos = targetPos.clone().setY(0);
    const bb = new PixelFxBillboard(meteorMod, floorPos, {
      worldPerPixel: 0.048,
      align: 'ground',
      lightK: 1.5,
      fxOptions: {
        stone: '#454956',
        seed: this.nextSeed(),
      },
    });
    this.billboards.push(bb);
    this.group.add(bb.mesh);

    this.audio.playCharge();
    this.meshEffects.rune(floorPos, 'meteor', 0.62, 1.04);
    this.spawnTelegraph(floorPos, 4.2, 0.62, () => {
      this.meshEffects.burst(floorPos, 'meteor');
      this.audio.playSlam();
      this.cb.onHitstop(0.115);
      this.cb.onShake(1.15, 0.52);
      this.startOptical({
        duration: 0.68,
        anchorLocal: floorPos.clone().setY(1.0),
        impactMode: 2,
        impactFramesDur: 0.07,
        shockwaveStrength: 1.35,
        flashStrength: 0.9,
        chromaStrength: 0.024,
        washStrength: 0.36,
        washA: '#ff8a2a',
        washB: '#ffe26b',
        angle: -0.25,
      });
      onImpact();
    });
  }

  /** Spawns a floor telegraph circle (shared by Boss attacks & meteor). */
  spawnTelegraph(pos: THREE.Vector3, radius: number, duration: number, onDetonate: () => void): void {
    const telegraph = new GroundTelegraph(pos, radius, duration, onDetonate);
    this.telegraphs.push(telegraph);
    this.group.add(telegraph.mesh);
  }

  /** Spawns a directional floor lane telegraph for Boss Stone Charge. */
  spawnChargeTelegraph(origin: THREE.Vector3, dir: THREE.Vector3, width: number, length: number, duration: number): void {
    const telegraph = new ChargeTelegraph(origin, dir, width, length, duration);
    this.telegraphs.push(telegraph);
    this.group.add(telegraph.mesh);
  }

  /** Spawns the ground-slam crater & shockwave directly at `pos`. */
  spawnGroundSlamBurst(pos: THREE.Vector3, intensity = 1.0, feedback: 'full' | 'sound' | 'none' = 'full'): void {
    const floorPos = pos.clone().setY(0);
    this.meshEffects.hit(floorPos.clone().setY(0.2), '#ecc453', intensity >= 1);
    const bb = new PixelFxBillboard(groundSlamMod, floorPos, {
      worldPerPixel: 0.042 * (0.85 + 0.15 * intensity),
      align: 'ground',
      lightK: 1.25,
      fxOptions: {
        palette: SLAM_PALETTE,
        stone: '#454956',
        seed: this.nextSeed(),
      },
    });
    this.billboards.push(bb);
    this.group.add(bb.mesh);

    if (feedback === 'none') return;
    this.audio.playSlam();
    if (feedback === 'sound') return;
    this.cb.onHitstop(0.08 * intensity);
    this.cb.onShake(0.9 * intensity, 0.4);
    this.startOptical({
      duration: 0.55,
      anchorLocal: floorPos.clone().setY(0.6),
      impactMode: 2,
      impactFramesDur: 0.045,
      shockwaveStrength: 1.15 * intensity,
      flashStrength: 0.62 * intensity,
      chromaStrength: 0.016 * intensity,
      washStrength: 0.22 * intensity,
      washA: '#ecc453',
      washB: '#d8484e',
      angle: 0,
    });
  }

  /** Crisp golden-cyan parry spark when deflecting Boss / Caster fireballs with [F]. */
  triggerParry(pos: THREE.Vector3): void {
    const anchor = pos.clone().setY(1.2);
    this.meshEffects.hit(anchor, '#95e5ff', false);
    const bb = new PixelFxBillboard(parryMod, anchor, {
      worldPerPixel: 0.036,
      align: 'center',
      lightK: 1.5,
      fxOptions: { seed: this.nextSeed() },
    });
    this.billboards.push(bb);
    this.group.add(bb.mesh);

    this.audio.playCrit();
    this.cb.onHitstop(0.065);
    this.cb.onShake(0.45, 0.2);
    this.startOptical({
      duration: 0.32,
      anchorLocal: anchor,
      impactMode: 0,
      impactFramesDur: 0.04,
      shockwaveStrength: 0.72,
      flashStrength: 0.58,
      chromaStrength: 0.012,
      washStrength: 0.22,
      washA: '#7be0ff',
      washB: '#ecc453',
      angle: 0,
    });
  }

  /** Boss Phase 2 roar / BREAK / death dramatic optical shockwave. */
  triggerDramaticBurst(pos: THREE.Vector3, mode: 0 | 1 | 2 = 2, strong = true): void {
    const anchor = pos.clone().setY(2.2);
    this.meshEffects.hit(anchor, '#ffb85e', strong);
    const bb = new PixelFxBillboard(critHitMod, anchor, {
      worldPerPixel: strong ? 0.046 : 0.034,
      align: 'center',
      lightK: 1.4,
      fxOptions: { palette: CRIT_PALETTE, seed: this.nextSeed() },
    });
    this.billboards.push(bb);
    this.group.add(bb.mesh);

    if (strong) this.audio.playSlam();
    else this.audio.playCrit();
    this.cb.onHitstop(strong ? 0.11 : 0.065);
    this.cb.onShake(strong ? 1.05 : 0.68, strong ? 0.5 : 0.32);
    this.startOptical({
      duration: strong ? 0.65 : 0.4,
      anchorLocal: anchor,
      impactMode: mode,
      impactFramesDur: strong ? 0.065 : 0.04,
      shockwaveStrength: strong ? 1.3 : 0.85,
      flashStrength: strong ? 0.85 : 0.55,
      chromaStrength: strong ? 0.022 : 0.014,
      washStrength: strong ? 0.35 : 0.18,
      washA: '#d8484e',
      washB: '#ecc453',
      angle: -0.35,
    });
  }

  // ---- Pinpoint Per-Tile Tactical SRPG VFX Choreography -------------------

  triggerTacticsBolt(origin: THREE.Vector3, target: THREE.Vector3, color: string, onImpact: () => boolean): void {
    this.cancelTacticsBolt();
    this.tacticsBolt = {
      elapsed: 0,
      duration: THREE.MathUtils.clamp(origin.distanceTo(target) / 14, .17, .5),
      visual: this.meshEffects.bolt(origin, target, color),
      arrive: () => {
        if (!onImpact()) return;
        this.meshEffects.hit(target, color, false);
        this.audio.playCrit();
        this.cb.onHitstop(.032);
        this.cb.onShake(.18, .12);
      },
    };
  }

  advanceTacticsBolt(dt: number): void {
    const bolt = this.tacticsBolt;
    if (!bolt || dt <= 0) return;
    bolt.elapsed += dt;
    const progress = Math.min(1, (bolt.elapsed + Number.EPSILON) / bolt.duration);
    bolt.visual.draw(progress);
    if (progress === 1) {
      this.cancelTacticsBolt();
      bolt.arrive();
    }
  }

  cancelTacticsBolt(): void {
    this.tacticsBolt?.visual.dispose();
    this.tacticsBolt = null;
  }

  /** Exact-tile melee slash centered right on the target tile (zero drift). */
  triggerTacticsSlash(
    targetTilePos: THREE.Vector3,
    facing: THREE.Vector3,
    camera: THREE.Camera,
    palette?: string[],
    strong = false,
    sockets?: ActorSockets,
  ): void {
    const pos = targetTilePos.clone().addScaledVector(facing, strong ? -1.33 : -1.07);
    pos.y += 1.05;
    const camRight = new THREE.Vector3(1, 0, 0).applyQuaternion(camera.quaternion);
    const flip = facing.dot(camRight) < 0;

    const color = (palette ?? SLASH_PALETTE).at(-2) ?? '#ecc453';
    const impact = targetTilePos.clone().setY(targetTilePos.y + 1.17);
    if (sockets?.drawnBladeArc && sockets.weaponTip) {
      // The pixel blade carries its own sweep. Side-on strikes spark at the
      // edge of the blade; depth-facing strikes still land on the victim.
      const tip = this.group.worldToLocal(sockets.weaponTip.getWorldPosition(new THREE.Vector3()));
      impact.add(tip.sub(impact).clampLength(0, .46));
      this.meshEffects.hit(impact, color, strong);
      this.audio.playSlash();
      this.cb.onHitstop(strong ? .06 : .043);
      this.cb.onShake(strong ? .52 : .21, .15);
      return;
    }
    this.meshEffects.slash(pos, facing, color, strong, false, sockets);
    this.meshEffects.hit(impact, color, strong);

    const spark = new PixelFxBillboard(critHitMod, targetTilePos.clone().setY(1.35), {
      worldPerPixel: strong ? 0.034 : 0.026,
      align: 'center',
      flip,
      lightK: 1.4,
      fxOptions: { palette: palette ?? CRIT_PALETTE, seed: this.nextSeed() },
    });
    this.billboards.push(spark);
    this.group.add(spark.mesh);

    this.audio.playSlash();
    this.cb.onHitstop(strong ? 0.06 : 0.03);
    this.cb.onShake(strong ? 0.52 : 0.28, 0.2);
  }

  /** Frostblade shadowstep / execution burst (icy blue crit + parry + slash + optional sky bolt). */
  triggerFrostBurst(
    targetTilePos: THREE.Vector3,
    facing: THREE.Vector3,
    camera: THREE.Camera,
    strong = false,
    sockets?: ActorSockets,
  ): void {
    const frostPal = ['#0d1a2e', '#1a3a66', '#2e6eb8', '#68b8f0', '#b8ebff', '#ffffff'];
    this.triggerTacticsSlash(targetTilePos, facing, camera, frostPal, strong, sockets);
    this.meshEffects.burst(targetTilePos, 'frost', strong ? 1.12 : 0.78);
    const parryBb = new PixelFxBillboard(parryMod, targetTilePos.clone().setY(1.2), {
      worldPerPixel: strong ? 0.042 : 0.032,
      align: 'center',
      lightK: 1.5,
      fxOptions: { seed: this.nextSeed() },
    });
    this.billboards.push(parryBb);
    this.group.add(parryBb.mesh);
    this.audio.playCrit();
    if (strong) {
      const bolt = new PixelFxBillboard(lightningStrikeMod, targetTilePos.clone().setY(0.06), {
        worldPerPixel: 0.044,
        align: 'ground',
        lightK: 1.5,
        fxOptions: { seed: this.nextSeed() },
      });
      this.billboards.push(bolt);
      this.group.add(bolt.mesh);
    }
  }

  triggerThrustSegment(from: THREE.Vector3, to: THREE.Vector3, hit: boolean): void {
    this.meshEffects.thrustSegment(from, to, hit, window.matchMedia('(prefers-reduced-motion: reduce)').matches);
    if (hit) this.audio.playSlam();
  }

  /** Staggered sky lightning bolts hitting EVERY tile in a line or target list! */
  triggerTileLightningLine(tilePositions: THREE.Vector3[], onImpact: () => void): void {
    if (tilePositions.length === 0) {
      onImpact();
      return;
    }
    this.audio.playCharge();
    tilePositions.forEach((p, idx) => {
      const floorPos = p.clone().setY(0.06);
      this.scheduled.push({
        timer: idx * 0.1,
        fn: () => {
          this.meshEffects.rune(floorPos, 'lightning', 0.72, 0.74);
          const bolt = new PixelFxBillboard(lightningStrikeMod, floorPos, {
            worldPerPixel: 0.038,
            align: 'ground',
            lightK: 1.48,
            fxOptions: { seed: this.nextSeed() },
          });
          this.billboards.push(bolt);
          this.group.add(bolt.mesh);
        },
      });
      this.scheduled.push({
        timer: 0.72 + idx * 0.1,
        fn: () => this.meshEffects.burst(floorPos, 'lightning', 0.76),
      });
    });
    this.scheduled.push({
      timer: 0.72,
      fn: () => {
        this.audio.playSlam();
        this.cb.onHitstop(0.08);
        this.cb.onShake(0.82, 0.34);
        this.startOptical({
          duration: 0.45,
          anchorLocal: tilePositions[Math.floor(tilePositions.length / 2)].clone().setY(1.2),
          impactMode: 1,
          impactFramesDur: 0.05,
          shockwaveStrength: 1.0,
          flashStrength: 0.72,
          chromaStrength: 0.016,
          washStrength: 0.28,
          washA: '#5fa8e8',
          washB: '#fff0a8',
          angle: 0.1,
        });
        onImpact();
      },
    });
  }

  /** Arcing chain-lightning directly onto every affected tile! */
  triggerTileChainLightning(tilePositions: THREE.Vector3[], onImpact: () => void): void {
    if (tilePositions.length === 0) {
      onImpact();
      return;
    }
    tilePositions.forEach((p, idx) => {
      this.scheduled.push({
        timer: idx * 0.08,
        fn: () => {
          this.meshEffects.burst(p, 'lightning', 0.62);
          const previousTile = tilePositions[idx - 1];
          if (previousTile) {
            this.meshEffects.link(previousTile.clone().setY(previousTile.y + 1.1), p.clone().setY(p.y + 1.1));
          }
          const bb = new PixelFxBillboard(chainLightningMod, p.clone().setY(1.2), {
            worldPerPixel: 0.038,
            align: 'center',
            lightK: 1.5,
            fxOptions: { seed: this.nextSeed() },
          });
          this.billboards.push(bb);
          this.group.add(bb.mesh);
          this.audio.playCrit();
        },
      });
    });
    this.scheduled.push({
      timer: 0.28,
      fn: () => {
        this.cb.onHitstop(0.055);
        this.cb.onShake(0.6, 0.24);
        onImpact();
      },
    });
  }

  /** Erupts magma flame-pillars pinned dead-center on EVERY tile in sequence! */
  triggerTileFlamePillars(tilePositions: THREE.Vector3[], onImpact: () => void): void {
    if (tilePositions.length === 0) {
      onImpact();
      return;
    }
    this.audio.playCharge();
    tilePositions.forEach((p, idx) => {
      this.scheduled.push({
        timer: idx * 0.11,
        fn: () => {
          this.meshEffects.burst(p, 'fire', 0.82);
          const bb = new PixelFxBillboard(flamePillarMod, p.clone().setY(0.06), {
            worldPerPixel: 0.042,
            align: 'ground',
            lightK: 1.5,
            fxOptions: { seed: this.nextSeed() },
          });
          this.billboards.push(bb);
          this.group.add(bb.mesh);
          this.audio.playSlam();
          this.cb.onShake(0.55, 0.24);
        },
      });
    });
    this.scheduled.push({
      timer: Math.min(0.36, tilePositions.length * 0.1),
      fn: () => {
        this.cb.onHitstop(0.075);
        onImpact();
      },
    });
  }

  /** Stationary swirling fire tornado pinned cleanly on the exact tile center. */
  triggerTacticsTornado(centerTilePos: THREE.Vector3, onImpact: () => void): void {
    const floorPos = centerTilePos.clone().setY(0.06);
    const bb = new PixelFxBillboard(fireTornadoMod, floorPos, {
      worldPerPixel: 0.046,
      align: 'ground',
      lightK: 1.45,
      maxDuration: 1.35,
      fxOptions: { height: 84, seed: this.nextSeed() },
    });
    this.billboards.push(bb);
    this.group.add(bb.mesh);
    this.audio.playCharge();
    this.cb.onShake(0.45, 0.28);
    this.scheduled.push({
      timer: 0.28,
      fn: () => {
        this.meshEffects.burst(floorPos, 'fire', 1.18);
        this.audio.playSlam();
        this.cb.onHitstop(0.055);
        onImpact();
      },
    });
  }

  /** Emerald / Golden healing & shield bursts pinned onto every affected ally tile. */
  triggerHealAura(tilePositions: THREE.Vector3[], shieldGold = false): void {
    const pal = shieldGold
      ? ['#261c08', '#8a6216', '#ecc453', '#fff4b8', '#ffffff']
      : ['#0c291a', '#1e6e46', '#48c77e', '#9effc4', '#ffffff'];
    tilePositions.forEach((p, idx) => {
      this.scheduled.push({
        timer: idx * 0.06,
        fn: () => {
          const ring = new PixelFxBillboard(parryMod, p.clone().setY(1.05), {
            worldPerPixel: 0.034,
            align: 'center',
            lightK: 1.4,
            fxOptions: { seed: this.nextSeed() },
          });
          const glow = new PixelFxBillboard(critHitMod, p.clone().setY(1.2), {
            worldPerPixel: 0.028,
            align: 'center',
            lightK: 1.35,
            fxOptions: { palette: pal, seed: this.nextSeed() },
          });
          this.billboards.push(ring, glow);
          this.group.add(ring.mesh, glow.mesh);
        },
      });
    });
    this.audio.playCrit();
  }

  update(simDt: number, rawDt: number, t: number, camera: THREE.Camera): void {
    if (simDt > 0) {
      for (let i = this.scheduled.length - 1; i >= 0; i--) {
        const ev = this.scheduled[i];
        ev.timer -= simDt;
        if (ev.timer <= 0) {
          this.scheduled.splice(i, 1);
          ev.fn();
        }
      }

      for (let i = this.telegraphs.length - 1; i >= 0; i--) {
        const tg = this.telegraphs[i];
        tg.update(simDt, t);
        if (tg.done) {
          this.group.remove(tg.mesh);
          tg.dispose();
          this.telegraphs.splice(i, 1);
        }
      }

      for (let i = this.billboards.length - 1; i >= 0; i--) {
        const bb = this.billboards[i];
        bb.update(simDt, camera);
        if (bb.done) {
          this.group.remove(bb.mesh);
          bb.dispose();
          this.billboards.splice(i, 1);
        }
      }

      for (let i = this.tornadoes.length - 1; i >= 0; i--) {
        const tn = this.tornadoes[i];
        tn.age += simDt;
        const tgt = tn.getTargetPos?.();
        if (tgt) {
          const dx = tgt.x - tn.pos.x;
          const dz = tgt.z - tn.pos.z;
          const d = Math.hypot(dx, dz);
          if (d > 0.6) {
            const steer = 1 - Math.exp(-simDt * 3.2);
            tn.dir.x += (dx / d - tn.dir.x) * steer;
            tn.dir.z += (dz / d - tn.dir.z) * steer;
            tn.dir.normalize();
          }
        }
        tn.pos.addScaledVector(tn.dir, tn.speed * simDt);
        tn.billboard.setPosition(tn.pos);
        tn.billboard.update(simDt, camera);

        tn.tickTimer -= simDt;
        if (tn.tickTimer <= 0) {
          tn.tickTimer = 0.25;
          tn.onTick(tn.pos);
        }

        if (tn.age >= tn.duration || tn.billboard.done) {
          this.group.remove(tn.billboard.mesh);
          tn.billboard.dispose();
          this.tornadoes.splice(i, 1);
        }
      }
    } else {
      for (const bb of this.billboards) {
        bb.mesh.quaternion.copy(camera.quaternion);
      }
      for (const tn of this.tornadoes) {
        tn.billboard.mesh.quaternion.copy(camera.quaternion);
      }
    }

    this.meshEffects.update(simDt);
    this.impactPass.uniforms.uTime.value = t;
    if (!this.optical) {
      this.impactPass.reset();
      return;
    }

    const op = this.optical;
    op.age += rawDt;
    if (op.age >= op.duration) {
      this.optical = null;
      this.impactPass.reset();
      return;
    }

    const u = this.impactPass.uniforms;
    const progress = clamp01(op.age / op.duration);
    this._worldAnchor.copy(op.worldAnchor).applyMatrix4(this.group.matrixWorld);
    const onScreen = this.impactPass.setTargetWorldPos(this._worldAnchor, camera);

    u.uImpactMode.value = op.impactMode;
    u.uImpactAngle.value = op.angle;
    u.uWashColorA.value.set(op.washA);
    u.uWashColorB.value.set(op.washB);

    const impactEnv = op.impactFramesDur > 0 ? pulseEnvelope(op.age, 0, 0.008, op.impactFramesDur * 0.7, op.impactFramesDur) : 0;
    u.uImpactFrame.value = impactEnv;
    u.uShockwaveProgress.value = easeOutCubic(progress);
    u.uShockwaveStrength.value = onScreen ? op.shockwaveStrength * (1 - progress) : 0;
    u.uFlash.value = onScreen ? op.flashStrength * Math.exp(-op.age * 16) : 0;
    u.uChroma.value = op.chromaStrength * Math.exp(-op.age * 11);
    u.uColorWash.value = op.washStrength * Math.exp(-op.age * 9);
    u.uHeatHaze.value = op.shockwaveStrength * 0.25 * (1 - progress);
  }

  clear(): void {
    this.cancelTacticsBolt();
    this.meshEffects.clear();
    this.scheduled.length = 0;
    for (const bb of this.billboards) {
      this.group.remove(bb.mesh);
      bb.dispose();
    }
    this.billboards.length = 0;
    for (const tn of this.tornadoes) {
      this.group.remove(tn.billboard.mesh);
      tn.billboard.dispose();
    }
    this.tornadoes.length = 0;
    for (const tg of this.telegraphs) {
      this.group.remove(tg.mesh);
      tg.dispose();
    }
    this.telegraphs.length = 0;
    this.optical = null;
    this.impactPass.reset();
  }

  dispose(): void {
    this.clear();
    this.meshEffects.dispose();
  }

  private startOptical(spec: Omit<OpticalBurst, 'age' | 'worldAnchor'> & { anchorLocal: THREE.Vector3 }): void {
    this.optical = {
      age: 0,
      duration: spec.duration,
      worldAnchor: spec.anchorLocal,
      impactMode: spec.impactMode,
      impactFramesDur: spec.impactFramesDur,
      shockwaveStrength: spec.shockwaveStrength,
      flashStrength: spec.flashStrength,
      chromaStrength: spec.chromaStrength,
      washStrength: spec.washStrength,
      washA: spec.washA,
      washB: spec.washB,
      angle: spec.angle,
    };
  }

  private nextSeed(): number {
    this.seedCounter = (this.seedCounter + 17) % 9973;
    return this.seedCounter;
  }
}
