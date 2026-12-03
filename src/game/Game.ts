// Owns the scene, renderer, multi-chapter Story/Hub/Party/Equipment flow,
// Boss Rush combat loop, AI Companion Lyra, Dual Link Burst, VFX, HUD, and audio.

import * as THREE from 'three';
import { AudioSynth } from '../core/AudioSynth';
import { Input } from '../core/Input';
import { Loop } from '../core/Loop';
import { Boss, BOSS_RADIUS, type BossCallbacks } from '../entities/Boss';
import { Companion } from '../entities/Companion';
import { Player, PLAYER_TUNING, type Bounds } from '../entities/Player';
import { ProjectilePool } from '../entities/Projectiles';
import { PixelRenderer } from '../render/PixelRenderer';
import { shadeUniforms } from '../render/SplatShade';
import { settings } from '../settings';
import { GameProgress, type ComputedStats } from '../story/GameProgress';
import { PROLOGUE_INTRO_SCRIPT, PROLOGUE_VICTORY_SCRIPT } from '../story/StoryData';
import { CameraRig } from '../systems/CameraRig';
import { BattleHud } from '../ui/BattleHud';
import { ChapterMapModal } from '../ui/ChapterMapModal';
import { DevPanel } from '../ui/DevPanel';
import { DialogueOverlay } from '../ui/DialogueOverlay';
import { EquipmentModal } from '../ui/EquipmentModal';
import { TouchControls } from '../ui/TouchControls';
import { AmbientAndHeroFx } from '../vfx/AmbientAndHeroFx';
import { CombatVfxManager } from '../vfx/CombatVfxManager';
import { loadArena, type Arena } from '../world/Arena';
import {
  ACT1_INTRO_SCRIPT,
  ACT1_VICTORY_SCRIPT,
  CHAPTERS,
  HUB_LYRA_AFTER_ACT1_DIALOGUE,
  HUB_LYRA_DIALOGUE,
  type ChapterId,
} from '../world/ChapterData';
import { HubProps } from '../world/HubProps';

const SHADOW_RX = 0.44, SHADOW_RZ = 0.32;
const HERO_RADIUS = 0.34;

export class Game {
  private readonly pixel: PixelRenderer;
  private readonly scene = new THREE.Scene();
  private readonly islandGroup = new THREE.Group();
  private readonly fx = new AmbientAndHeroFx();
  private readonly hubProps = new HubProps();
  private readonly projectiles = new ProjectilePool();
  private readonly audio = new AudioSynth();
  private readonly progress = new GameProgress();
  private readonly dialogue = new DialogueOverlay();
  private readonly combatVfx: CombatVfxManager;
  private readonly cameraRig = new CameraRig();
  private readonly input: Input;
  private readonly loop: Loop;
  private readonly projected = new THREE.Vector3();
  private readonly worldFeet = new THREE.Vector3();
  private readonly worldBoss = new THREE.Vector3();
  private readonly camFocus = new THREE.Vector3();

  private arena: Arena | null = null;
  private kingdom: Arena | null = null;
  private readonly battleWorldGroup = new THREE.Group();
  private readonly kingdomWorldGroup = new THREE.Group();
  private player: Player | null = null;
  private boss: Boss | null = null;
  private companion: Companion | null = null;
  private devPanel: DevPanel | null = null;
  private battleHud: BattleHud | null = null;
  private equipModal: EquipmentModal | null = null;
  private mapModal: ChapterMapModal | null = null;
  private touchControls: TouchControls | null = null;
  private heroStats: ComputedStats;

  private chapterId: ChapterId = 'prologue';
  private activeInteract: 'portal' | 'smithy' | 'lyra' | null = null;
  private bossIntroTimer = 0;

  private shadowEnabled = settings.shadow;
  private islandBobAmp = 0.14;
  private hitstopTimer = 0;
  private simTime = 0;
  private frame = 0;

  private mode: 'title' | 'cutscene' | 'playing' | 'paused' | 'ended' = 'title';
  private runElapsed = 0;
  private hitsTaken = 0;
  private comboCount = 0;
  private comboDecay = 0;
  private maxCombo = 0;
  private linkBurstCd = 0;

  constructor(readonly canvas: HTMLCanvasElement) {
    this.heroStats = this.progress.computeStats('ash');
    this.input = new Input(canvas);
    this.pixel = new PixelRenderer(canvas, { cssPixel: settings.cssPixel, supersample: settings.supersample });
    this.pixel.setCrisp(settings.crisp);
    this.applyBiomePalette('prologue');
    this.pixel.pass.setOutline(settings.outline);
    this.pixel.pass.setQuantise(settings.quantise);
    this.pixel.pass.setSky(true);

    this.combatVfx = new CombatVfxManager(this.pixel.impact, this.audio, {
      onHitstop: (sec) => {
        this.hitstopTimer = Math.max(this.hitstopTimer, sec);
      },
      onShake: (trauma, duration) => {
        this.cameraRig.addShake(trauma, duration);
      },
    });

    this.scene.add(this.pixel.spark);
    this.scene.add(this.islandGroup);
    this.scene.add(this.fx.worldGroup);
    this.islandGroup.add(this.hubProps.group);
    this.islandGroup.add(this.fx.islandFxGroup);
    this.islandGroup.add(this.projectiles.mesh);
    this.islandGroup.add(this.combatVfx.group);

    this.loop = new Loop((dt, t) => this.update(dt, t), () => this.render());
    window.addEventListener('resize', this.onResize);

    if (import.meta.env.DEV) {
      const self = this;
      window.__SPLATBLADE_DEBUG__ = {
        THREE,
        scene: this.scene,
        camera: this.cameraRig.camera,
        pixel: this.pixel,
        get player() { return self.player; },
        get boss() { return self.boss; },
        get companion() { return self.companion; },
        advance: () => {},
        resetHero: () => this.restartRun(),
      };
    }
  }

  get camera(): THREE.PerspectiveCamera {
    return this.cameraRig.camera;
  }

  async init(): Promise<void> {
    this.onResize();

    const [arena, kingdom] = await Promise.all([
      loadArena('/models/arena.dio'),
      loadArena('/models/kingdom.dio').catch(() => null),
    ]);
    this.arena = arena;
    this.kingdom = kingdom;

    this.battleWorldGroup.add(arena.mesh);
    if (arena.grass) this.battleWorldGroup.add(arena.grass);
    if (arena.still) this.battleWorldGroup.add(arena.still);
    this.islandGroup.add(this.battleWorldGroup);

    if (kingdom) {
      this.kingdomWorldGroup.add(kingdom.mesh);
      if (kingdom.grass) this.kingdomWorldGroup.add(kingdom.grass);
      if (kingdom.still) this.kingdomWorldGroup.add(kingdom.still);
      this.kingdomWorldGroup.visible = false;
      this.islandGroup.add(this.kingdomWorldGroup);
    }

    this.player = await Player.create();
    this.player.reset();
    this.applyHeroStats(true);
    this.islandGroup.add(this.player.root);

    this.boss = await Boss.create();
    this.islandGroup.add(this.boss.root);

    this.companion = await Companion.create();
    this.islandGroup.add(this.companion.root);
    this.islandGroup.add(this.companion.boltMesh);
    if (this.progress.hasPartyMember('lyra')) {
      this.companion.setActive(true, this.player.root.position);
    }

    this.islandGroup.updateMatrixWorld(true);
    this.player.root.getWorldPosition(this.worldFeet);
    this.boss.root.getWorldPosition(this.worldBoss);
    this.camFocus.lerpVectors(this.worldFeet, this.worldBoss, 0.35);
    this.cameraRig.snapTo(this.camFocus);

    this.battleHud = new BattleHud({
      onStart: () => this.startFromTitle(),
      onResume: () => this.setPaused(false),
      onRestart: () => this.restartRun(),
      onToggleMute: () => this.toggleMute(),
      onToggleEquip: () => this.toggleEquipment(),
      onToggleMap: () => this.toggleMap(),
      onInteractClick: () => this.triggerHubInteract(),
    });
    this.battleHud.setMode('title');

    this.touchControls = new TouchControls({
      onSlash: () => this.input.triggerVirtualCombat(1),
      onCrit: () => this.input.triggerVirtualCombat(2),
      onSlam: () => this.input.triggerVirtualCombat(3),
      onDash: () => this.input.triggerVirtualDash(),
      onLinkBurst: () => this.input.triggerVirtualLinkBurst(),
      onToggleEquip: () => this.toggleEquipment(),
    });
    this.touchControls.setVisible(false);

    this.equipModal = new EquipmentModal(
      this.progress,
      () => {
        this.audio.playCrit();
        this.applyHeroStats(false);
      },
      () => {
        if (this.mode === 'paused') this.setPaused(false);
      },
    );

    this.mapModal = new ChapterMapModal(
      this.progress,
      (id) => this.loadChapter(id),
      () => {
        if (this.mode === 'paused') this.setPaused(false);
      },
    );

    this.devPanel = new DevPanel(
      {
        cssPixel: this.pixel.cssPixel,
        outline: settings.outline,
        quantise: settings.quantise,
        crisp: settings.crisp,
        shadow: this.shadowEnabled,
        sky: true,
        islandBob: this.islandBobAmp,
        cameraDistance: this.cameraRig.distance,
        cameraPitch: this.cameraRig.pitchDeg,
        moveSpeed: this.player.tuning.speed,
        dashSpeed: this.player.tuning.dashSpeed,
      },
      {
        onChange: (key, value) => {
          switch (key) {
            case 'cssPixel':
              this.pixel.cssPixel = value as number;
              this.onResize();
              break;
            case 'outline':
              this.pixel.pass.setOutline(value as boolean);
              break;
            case 'quantise':
              this.pixel.pass.setQuantise(value as boolean);
              break;
            case 'crisp':
              this.pixel.setCrisp(value as boolean);
              break;
            case 'shadow':
              this.shadowEnabled = value as boolean;
              break;
            case 'sky':
              this.pixel.pass.setSky(value as boolean);
              break;
            case 'islandBob':
              this.islandBobAmp = value as number;
              break;
            case 'cameraDistance':
              this.cameraRig.setDistance(value as number);
              break;
            case 'cameraPitch':
              this.cameraRig.setPitchDeg(value as number);
              break;
            case 'moveSpeed':
              if (this.player) this.player.tuning.speed = value as number;
              break;
            case 'dashSpeed':
              if (this.player) this.player.tuning.dashSpeed = value as number;
              break;
          }
        },
        onResetCamera: () => {
          this.cameraRig.resetView();
          this.devPanel?.syncNumber('cameraDistance', 30);
          this.devPanel?.syncNumber('cameraPitch', 42);
        },
        onResetHero: () => this.restartRun(),
      },
    );
  }

  private applyBiomePalette(id: ChapterId): void {
    const pal = CHAPTERS[id].palette;
    this.pixel.pass.setPalette([pal.background, ...pal.surface], [...pal.lightOnly]);
    this.pixel.pass.setBackground(pal.background);
  }

  private applyHeroStats(fullHeal: boolean): void {
    this.heroStats = this.progress.computeStats('ash');
    if (!this.player) return;
    const hpRatio = this.player.maxHp > 0 ? this.player.hp / this.player.maxHp : 1;
    this.player.maxHp = this.heroStats.maxHp;
    this.player.hp = fullHeal ? this.heroStats.maxHp : Math.max(1, Math.round(hpRatio * this.heroStats.maxHp));
    this.player.tuning.speed = PLAYER_TUNING.speed * this.heroStats.speedMult;
  }

  /** Transitions to Hub Sanctum, Prologue, or Act I (swapping 28-color biome palette & Boss config). */
  loadChapter(id: ChapterId): void {
    this.chapterId = id;
    const cfg = CHAPTERS[id];
    this.applyBiomePalette(id);
    this.mapModal?.setCurrent(id);
    this.equipModal?.toggle(false);
    this.mapModal?.toggle(false);

    this.runElapsed = 0;
    this.hitsTaken = 0;
    this.comboCount = 0;
    this.comboDecay = 0;
    this.maxCombo = 0;
    this.hitstopTimer = 0;
    this.bossIntroTimer = 0;
    this.linkBurstCd = 0;
    this.input.clearDashBuffer();
    this.projectiles.clear();
    this.combatVfx.clear();

    this.player?.reset();
    this.applyHeroStats(true);

    if (cfg.isHub) {
      const hasKingdom = !!this.kingdom;
      this.battleWorldGroup.visible = !hasKingdom;
      this.kingdomWorldGroup.visible = hasKingdom;
      this.hubProps.setVisible(true);
      if (this.boss) this.boss.root.visible = false;
      if (this.player) this.player.root.position.set(0, 0, 7.6);
      if (this.companion && this.progress.hasPartyMember('lyra')) {
        this.companion.setActive(true);
        this.companion.root.position.set(2.8, 0, 1.4);
      }
      this.mode = 'playing';
      this.battleHud?.setMode('playing');
    } else {
      this.battleWorldGroup.visible = true;
      this.kingdomWorldGroup.visible = false;
      this.hubProps.setVisible(false);
      if (this.boss) {
        this.boss.root.visible = true;
        this.boss.configure(cfg.bossHp ?? 1100, cfg.bossTempo ?? 1.0);
      }
      if (this.player && this.companion && this.progress.hasPartyMember('lyra')) {
        this.companion.setActive(true, this.player.root.position);
      }
      this.battleHud?.resetTrail();
      this.battleHud?.setMode('playing');

      if (id === 'act1' && !this.progress.data.act1IntroSeen) {
        this.mode = 'cutscene';
        this.progress.unlockPartyMember('bram');
        this.progress.grantItem('bram_warhammer');
        this.dialogue.play(ACT1_INTRO_SCRIPT, {
          onComplete: () => {
            this.progress.data.act1IntroSeen = true;
            this.progress.save();
            this.bossIntroTimer = 1.9;
            this.mode = 'playing';
          },
        });
      } else {
        this.bossIntroTimer = 1.9;
        this.mode = 'playing';
      }
    }

    if (this.player) {
      this.islandGroup.updateMatrixWorld(true);
      this.player.root.getWorldPosition(this.worldFeet);
      this.cameraRig.snapTo(this.worldFeet);
    }
  }

  startFromTitle(): void {
    this.input.clearDashBuffer();
    this.cameraRig.resetView();
    if (!this.progress.data.introSeen) {
      this.mode = 'cutscene';
      this.battleHud?.setMode('playing');
      this.dialogue.play(PROLOGUE_INTRO_SCRIPT, {
        onComplete: () => {
          this.progress.data.introSeen = true;
          this.progress.save();
          this.bossIntroTimer = 1.9;
          this.mode = 'playing';
        },
      });
    } else if (this.progress.data.prologueCleared) {
      this.loadChapter('hub');
    } else {
      this.bossIntroTimer = 1.9;
      this.mode = 'playing';
      this.battleHud?.setMode('playing');
    }
  }

  setPaused(paused: boolean): void {
    if (this.mode !== 'playing' && this.mode !== 'paused') return;
    this.mode = paused ? 'paused' : 'playing';
    this.battleHud?.setMode(this.mode);
  }

  toggleEquipment(): void {
    if (!this.equipModal || this.mode === 'cutscene' || this.mode === 'title') return;
    if (this.mapModal?.isOpen) this.mapModal.toggle(false);
    if (this.equipModal.isOpen) {
      this.equipModal.toggle(false);
      if (this.mode === 'paused') this.setPaused(false);
    } else {
      if (this.mode === 'playing') this.mode = 'paused';
      this.equipModal.toggle(true);
    }
  }

  toggleMap(): void {
    if (!this.mapModal || this.mode === 'cutscene' || this.mode === 'title') return;
    if (this.equipModal?.isOpen) this.equipModal.toggle(false);
    if (this.mapModal.isOpen) {
      this.mapModal.toggle(false);
      if (this.mode === 'paused') this.setPaused(false);
    } else {
      if (this.mode === 'playing') this.mode = 'paused';
      this.mapModal.setCurrent(this.chapterId);
      this.mapModal.toggle(true);
    }
  }

  toggleMute(): void {
    this.audio.enabled = !this.audio.enabled;
    this.battleHud?.setMuted(!this.audio.enabled);
  }

  restartRun(): void {
    this.loadChapter(this.chapterId);
  }

  private triggerHubInteract(): void {
    if (this.mode !== 'playing' || !CHAPTERS[this.chapterId].isHub) return;
    if (this.activeInteract === 'portal') {
      this.toggleMap();
    } else if (this.activeInteract === 'smithy') {
      this.toggleEquipment();
    } else if (this.activeInteract === 'lyra') {
      this.mode = 'cutscene';
      const script = this.progress.data.act1Cleared ? HUB_LYRA_AFTER_ACT1_DIALOGUE : HUB_LYRA_DIALOGUE;
      this.dialogue.play(script, {
        onComplete: () => {
          this.mode = 'playing';
        },
      });
    }
  }

  start(): void {
    this.loop.start();
  }

  dispose(): void {
    this.loop.stop();
    this.input.dispose();
    this.devPanel?.dispose();
    this.battleHud?.dispose();
    this.equipModal?.dispose();
    this.mapModal?.dispose();
    this.touchControls?.dispose();
    this.dialogue.dispose();
    this.combatVfx.dispose();
    this.projectiles.dispose();
    this.companion?.dispose();
    this.hubProps.dispose();
    this.fx.dispose();
    this.audio.dispose();
    window.removeEventListener('resize', this.onResize);
    this.scene.traverse((object) => {
      if (object === this.pixel.spark) return;
      const disposable = object as unknown as { dispose?: () => void };
      disposable.dispose?.();
    });
    this.pixel.dispose();
    window.__SPLATBLADE__ = undefined;
    window.__SPLATBLADE_DEBUG__ = undefined;
  }

  private readonly onResize = (): void => {
    this.pixel.resize();
    this.cameraRig.setAspect(this.pixel.artWidth / this.pixel.artHeight);
  };

  private readonly bossCallbacks: BossCallbacks = {
    onSpawnTelegraph: (pos, radius, duration, onDetonate) => {
      this.audio.playCharge();
      this.combatVfx.spawnTelegraph(pos, radius, duration, onDetonate);
    },
    onSpawnChargeTelegraph: (origin, dir, width, length, duration) => {
      this.audio.playCharge();
      this.combatVfx.spawnChargeTelegraph(origin, dir, width, length, duration);
    },
    onSlamImpact: (pos, radius, damage) => {
      this.combatVfx.spawnGroundSlamBurst(pos, 1.15);
      const player = this.player;
      if (!player || player.dead) return;
      const dx = player.root.position.x - pos.x;
      const dz = player.root.position.z - pos.z;
      const d = Math.hypot(dx, dz);
      if (d <= radius + HERO_RADIUS) {
        const len = d || 1;
        this.damagePlayer(damage, new THREE.Vector3(dx / len, 0, dz / len));
      }
    },
    onNovaBurst: (origin, count, phase2) => {
      this.combatVfx.triggerDramaticBurst(origin, 0, false);
      const extra = this.chapterId === 'act1' ? 4 : 0;
      this.projectiles.spawnRing(origin, count + extra, phase2 ? 8.2 : 6.8);
    },
    onChargeStart: (pos) => {
      this.audio.playDash();
      this.fx.emitDashBurst(pos, this.boss?.facing ?? new THREE.Vector3(0, 0, 1));
    },
    onStaggered: (pos, fromPillar) => {
      this.combatVfx.triggerDramaticBurst(pos, 0, true);
      if (this.player) {
        this.player.critCooldown = 0;
        this.player.slamCooldown = 0;
      }
      this.spawnBossFloat(fromPillar ? '撞柱 BREAK! 1.8x · 技能刷新' : 'BREAK! 破防 1.8x · 技能刷新', 'crit');
    },
    onPhase2Roar: (pos) => {
      this.combatVfx.triggerDramaticBurst(pos, 2, true);
      this.spawnBossFloat('PHASE II · 熔核觉醒!', 'crit');
    },
    onFootstep: () => {
      this.cameraRig.addShake(0.14, 0.14);
    },
    onDeath: (pos) => {
      this.combatVfx.triggerDramaticBurst(pos, 1, true);
      this.onBossDefeated();
    },
  };

  private onBossDefeated(): void {
    if (this.chapterId === 'act1') {
      const firstAct1 = !this.progress.data.act1Cleared;
      this.progress.grantAct1ClearRewards();
      if (firstAct1) {
        this.mode = 'cutscene';
        this.dialogue.play(ACT1_VICTORY_SCRIPT, {
          onComplete: () => this.finishRun(true),
        });
        return;
      }
      this.finishRun(true);
      return;
    }

    const firstClear = !this.progress.data.prologueCleared;
    this.progress.grantPrologueClearRewards();
    if (this.player && this.companion) {
      this.companion.setActive(true, this.player.root.position);
    }

    if (firstClear) {
      this.mode = 'cutscene';
      this.dialogue.play(PROLOGUE_VICTORY_SCRIPT, {
        onChoice: (ch) => {
          this.progress.data.storyChoice = ch.choiceTag;
          this.progress.grantItem(ch.rewardItemId);
          this.progress.save();
          this.audio.playCrit();
        },
        onComplete: () => {
          this.finishRun(true);
        },
      });
    } else {
      this.finishRun(true);
    }
  }

  private damagePlayer(amount: number, knockDir: THREE.Vector3): void {
    const player = this.player;
    if (!player || player.dead || this.mode !== 'playing') return;
    if (player.invulnerable) {
      if (player.dashing) {
        if (this.heroStats.hasDodgeHeal) {
          player.hp = Math.min(player.maxHp, player.hp + 8);
          this.spawnPlayerFloat('DODGE +8 HP!', 'info');
        } else {
          this.spawnPlayerFloat('DODGE!', 'info');
        }
      }
      return;
    }
    const reduced = Math.max(1, Math.round(amount * (1 - this.heroStats.dmgReduce)));
    if (player.takeDamage(reduced, knockDir)) {
      this.hitsTaken++;
      this.comboCount = 0;
      this.cameraRig.addShake(0.65, 0.25);
      this.hitstopTimer = Math.max(this.hitstopTimer, 0.055);
      this.audio.playCrit();
      this.spawnPlayerFloat(`-${reduced}`, 'hurt');
      if (player.dead) {
        this.finishRun(false);
      }
    }
  }

  private damageBoss(baseAmount: number, guaranteedCrit: boolean, labelPrefix = '', staggerDmg = 8): boolean {
    const boss = this.boss;
    if (!boss || boss.dead || this.mode !== 'playing' || CHAPTERS[this.chapterId].isHub) return false;
    const rolledCrit = guaranteedCrit || Math.random() * 100 < this.heroStats.critChance;
    const scaled = baseAmount * this.heroStats.atkMult * (rolledCrit ? 1.35 : 1.0);
    const dealt = boss.takeDamage(scaled, this.bossCallbacks, staggerDmg);
    if (dealt <= 0) return false;
    this.comboCount++;
    this.comboDecay = 2.6;
    if (this.comboCount > this.maxCombo) this.maxCombo = this.comboCount;
    this.spawnBossFloat(
      `${labelPrefix}${dealt}${rolledCrit || boss.staggered ? '!' : ''}`,
      rolledCrit || boss.staggered ? 'crit' : 'normal',
    );
    return true;
  }

  private finishRun(victory: boolean): void {
    if (this.mode === 'ended') return;
    this.mode = 'ended';
    this.battleHud?.showEnd({
      victory,
      chapterName: CHAPTERS[this.chapterId].name,
      elapsedSec: this.runElapsed,
      hitsTaken: this.hitsTaken,
      maxCombo: this.maxCombo,
    });
  }

  private spawnBossFloat(text: string, kind: 'normal' | 'crit' | 'hurt' | 'info'): void {
    if (!this.boss || !this.battleHud) return;
    this.boss.root.getWorldPosition(this.worldBoss);
    this.worldBoss.y += 4.1;
    this.battleHud.spawnFloatingText(text, this.worldBoss, this.cameraRig.camera, kind);
  }

  private spawnPlayerFloat(text: string, kind: 'normal' | 'crit' | 'hurt' | 'info'): void {
    if (!this.player || !this.battleHud) return;
    this.player.root.getWorldPosition(this.worldFeet);
    this.worldFeet.y += 1.85;
    this.battleHud.spawnFloatingText(text, this.worldFeet, this.cameraRig.camera, kind);
  }

  private damageTrainingDummy(baseAmount: number, guaranteedCrit: boolean, labelPrefix = ''): boolean {
    if (!this.player || !this.battleHud) return false;
    const rolledCrit = guaranteedCrit || Math.random() * 100 < this.heroStats.critChance;
    const dealt = Math.max(1, Math.round(baseAmount * this.heroStats.atkMult * (rolledCrit ? 1.35 : 1.0)));
    const { dps } = this.hubProps.hitDummy(dealt, this.player.root.position);
    const pos = this.hubProps.dummyPos.clone().setY(2.6);
    pos.applyMatrix4(this.islandGroup.matrixWorld);
    this.battleHud.spawnFloatingText(
      `${labelPrefix}${dealt}${rolledCrit ? '!' : ''} (${dps}/s)`,
      pos,
      this.cameraRig.camera,
      rolledCrit ? 'crit' : 'normal',
    );
    return true;
  }

  private handleCombatInput(player: Player, boss: Boss): void {
    const isHub = !!CHAPTERS[this.chapterId].isHub;
    if (this.mode !== 'playing' || player.dead) return;

    if (!isHub && this.bossIntroTimer > 0) return;

    if (this.input.consumeLinkBurst() && this.linkBurstCd <= 0 && (isHub || (this.companion?.active && !boss.dead))) {
      this.linkBurstCd = isHub ? 4 : 12;
      const dropPos = isHub ? this.hubProps.dummyPos.clone() : boss.root.position.clone();
      this.combatVfx.triggerStarfallMeteor(dropPos, () => {
        if (isHub) {
          this.damageTrainingDummy(165, true, '星陨奥义 ');
          return;
        }
        if (boss.dead) return;
        const d = Math.hypot(boss.root.position.x - dropPos.x, boss.root.position.z - dropPos.z);
        if (d <= 5.2 + BOSS_RADIUS) {
          this.damageBoss(165, true, '星陨奥义 ', 42);
        }
      });
      return;
    }

    const action = this.input.consumeCombatAction();
    if (action === 0) return;

    const dummyTarget = isHub ? this.hubProps.dummyPos : undefined;
    const targetPos = !isHub && !boss.dead ? boss.root.position : dummyTarget;
    const targetRadius = isHub ? this.hubProps.dummyRadius : BOSS_RADIUS;

    if (action === 1) {
      const step = player.trySlash(targetPos);
      if (step === 0) return;

      const hitCenter = player.root.position.clone().addScaledVector(player.facing, 1.35);
      let hitPos: THREE.Vector3 | undefined;
      if (targetPos) {
        const dist = Math.hypot(targetPos.x - hitCenter.x, targetPos.z - hitCenter.z);
        const reach = (step === 3 ? 2.4 : 1.95) + targetRadius;
        if (dist <= reach) {
          const dmg = step === 3 ? 38 : step === 2 ? 24 : 20;
          const stag = step === 3 ? 12 : 5;
          const hit = isHub ? this.damageTrainingDummy(dmg, step === 3) : this.damageBoss(dmg, step === 3, '', stag);
          if (hit) hitPos = targetPos.clone();
        }
      }
      this.combatVfx.triggerSlash(
        player.root.position,
        player.facing,
        this.cameraRig.camera,
        step,
        hitPos,
        this.heroStats.slashPalette,
      );
    } else if (action === 2) {
      if (!player.tryCrit(targetPos)) return;
      player.critCooldown *= this.heroStats.cdMult;

      const hitCenter = player.root.position.clone().addScaledVector(player.facing, 2.2);
      const connected = !!targetPos && Math.hypot(targetPos.x - hitCenter.x, targetPos.z - hitCenter.z) <= 2.7 + targetRadius;
      const strikePos = connected && targetPos ? targetPos.clone() : hitCenter;
      if (connected && targetPos) {
        if (isHub) this.damageTrainingDummy(46, true, '突刺 ');
        else this.damageBoss(46, true, '突刺 ', 12);
      }
      this.combatVfx.triggerLightningStrike(strikePos, player.facing, this.cameraRig.camera, connected, () => {
        if (!targetPos || (!isHub && boss.dead)) return;
        const d = Math.hypot(targetPos.x - strikePos.x, targetPos.z - strikePos.z);
        if (d <= 3.6 + targetRadius) {
          if (isHub) this.damageTrainingDummy(72, true, '天雷 ');
          else this.damageBoss(72, true, '天雷 ', 24);
        }
      });
    } else if (action === 3) {
      if (!player.trySlam(targetPos)) return;
      player.slamCooldown *= this.heroStats.cdMult;

      const isStarfall = this.heroStats.hasStarfallSlam;
      const startPos = player.root.position.clone().addScaledVector(player.facing, 1.8);
      const dur = isStarfall ? 3.2 : 2.6;
      this.combatVfx.triggerFireTornado(
        startPos,
        player.facing,
        () => (isHub ? this.hubProps.dummyPos : !boss.dead ? boss.root.position : null),
        (tnPos) => {
          const curTarget = isHub ? this.hubProps.dummyPos : !boss.dead ? boss.root.position : null;
          if (!curTarget) return;
          const d = Math.hypot(curTarget.x - tnPos.x, curTarget.z - tnPos.z);
          if (d <= 2.6 + targetRadius) {
            const dmg = isStarfall ? 34 : 26;
            if (isHub) this.damageTrainingDummy(dmg, Math.random() < 0.45, '烈焰 ');
            else this.damageBoss(dmg, Math.random() < 0.45, '烈焰 ', 7);
          }
        },
        dur,
      );
    }
  }

  private update(dt: number, t: number): void {
    this.frame++;
    const player = this.player, boss = this.boss, arena = this.arena;
    if (!player || !boss || !arena) return;

    const cfg = CHAPTERS[this.chapterId];
    const isHub = !!cfg.isHub;

    this.input.tick(dt);
    if (this.touchControls) {
      this.touchControls.setVisible(this.mode === 'playing');
      this.touchControls.setLinkAvailable(!isHub && !!this.companion?.active);
      this.input.setVirtualMove(this.touchControls.moveVec);
    }
    if (this.input.consumeTogglePanel()) this.devPanel?.toggle();
    if (this.input.consumeMute()) this.toggleMute();
    if (this.input.consumeEquipment()) this.toggleEquipment();
    if (this.input.consumeMap()) this.toggleMap();

    if (this.mode === 'cutscene') {
      this.dialogue.update(dt);
      if (this.input.consumeStartOrRestart()) this.dialogue.advance();
      else if (this.input.consumePause()) this.dialogue.skip();
      this.input.endFrame();
      this.fx.update(dt, t, player.root.position, player.facing, false, false);
      this.hubProps.update(t);
      this.cameraRig.orbitKey(0.08, dt);
      this.cameraRig.update(dt, this.camFocus, new THREE.Vector3(), false);
      this.pixel.pass.setSkyState(t, this.cameraRig.yaw);
      this.publish();
      return;
    }

    if (this.input.consumePause()) {
      if (this.equipModal?.isOpen) this.toggleEquipment();
      else if (this.mapModal?.isOpen) this.toggleMap();
      else if (this.mode === 'playing') this.setPaused(true);
      else if (this.mode === 'paused') this.setPaused(false);
    }

    if (this.mode === 'title') {
      if (this.input.consumeStartOrRestart()) this.startFromTitle();
      else this.cameraRig.orbitKey(0.12, dt);
    } else if (this.mode === 'ended' && !this.equipModal?.isOpen && !this.mapModal?.isOpen && this.input.consumeStartOrRestart()) {
      this.restartRun();
      this.input.endFrame();
      return;
    }

    if (this.input.consumeResetCamera()) {
      this.cameraRig.resetView();
      this.devPanel?.syncNumber('cameraDistance', 30);
      this.devPanel?.syncNumber('cameraPitch', 42);
    }

    if (this.mode !== 'paused') {
      this.cameraRig.orbitKey(this.input.readOrbitKey(), dt);
      this.cameraRig.orbitDrag(this.input.consumeDragX());
      const wheel = this.input.consumeWheel();
      if (wheel !== 0) {
        this.cameraRig.zoomWheel(wheel);
        this.devPanel?.syncNumber('cameraDistance', this.cameraRig.distance);
      }
    }

    if (isHub && this.input.consumeInteract()) {
      this.triggerHubInteract();
    }

    this.handleCombatInput(player, boss);

    let simDt = this.mode === 'paused' ? 0 : dt;
    if (simDt > 0 && this.hitstopTimer > 0) {
      this.hitstopTimer = Math.max(0, this.hitstopTimer - dt);
      simDt = 0;
    }
    this.simTime += simDt;
    if (this.mode === 'playing') {
      if (this.linkBurstCd > 0) this.linkBurstCd = Math.max(0, this.linkBurstCd - simDt);
      if (!isHub) {
        if (this.bossIntroTimer > 0) {
          this.bossIntroTimer = Math.max(0, this.bossIntroTimer - simDt);
        } else {
          this.runElapsed += simDt;
        }
      }
    }
    if (this.comboDecay > 0) {
      this.comboDecay -= simDt;
      if (this.comboDecay <= 0) this.comboCount = 0;
    }

    const bob = isHub ? 0 : this.islandBobAmp;
    this.islandGroup.position.y = Math.sin(this.simTime * 0.85) * bob;
    this.islandGroup.rotation.x = Math.sin(this.simTime * 0.55) * bob * 0.055;
    this.islandGroup.rotation.z = Math.cos(this.simTime * 0.43) * bob * 0.055;
    this.hubProps.update(this.simTime, simDt);

    // Dawnstar Citadel contextual interactions (North Gate, West Smithy, Lyra, East Training Yard)
    this.activeInteract = null;
    let interactText: string | null = null;
    if (isHub && this.mode === 'playing') {
      const pPos = player.root.position;
      if (Math.hypot(pPos.x - this.hubProps.portalPos.x, pPos.z - this.hubProps.portalPos.z) < 3.4) {
        this.activeInteract = 'portal';
        interactText = '按 [F] 或点击 · 王城远征星门（出征讨伐）';
      } else if (Math.hypot(pPos.x - this.hubProps.smithyPos.x, pPos.z - this.hubProps.smithyPos.z) < 3.2) {
        this.activeInteract = 'smithy';
        interactText = '按 [F] 或点击 · 王室铁匠铺（整备装备与剑技）';
      } else if (
        this.companion?.active &&
        Math.hypot(pPos.x - this.companion.root.position.x, pPos.z - this.companion.root.position.z) < 2.8
      ) {
        this.activeInteract = 'lyra';
        interactText = '按 [F] 或点击 · 与莱拉交谈';
      } else if (Math.hypot(pPos.x - this.hubProps.dummyPos.x, pPos.z - this.hubProps.dummyPos.z) < 4.5) {
        interactText = '骑士团演武场 · 直接出招 (左键 / 2 天雷 / 3 烈焰龙卷) 打击木桩试招！';
      }
    }

    const activeWorld = isHub && this.kingdom ? this.kingdom : arena;
    if (simDt > 0) {
      const bounds: Bounds = { playRadius: activeWorld.meta.playRadius, obstacles: activeWorld.meta.obstacles, radius: HERO_RADIUS };
      if (this.mode === 'playing' || this.mode === 'ended') {
        const step = player.update(simDt, this.simTime, this.input, bounds, this.cameraRig.yaw);
        player.animate(this.simTime);
        if (!isHub) boss.animate(this.simTime);

        if (step.dashStarted) {
          this.audio.playDash();
          this.fx.emitDashBurst(player.root.position, player.facing);
        }
        if (step.dashReady) this.fx.emitReadyPulse(player.root.position);

        if (this.mode === 'playing' && !isHub && this.bossIntroTimer <= 0) {
          boss.update(simDt, this.simTime, player.root.position, bounds, this.bossCallbacks, (dmg, dir) =>
            this.damagePlayer(dmg, dir),
          );
          this.separateActors(player, boss);
        }

        if (this.companion?.active) {
          if (isHub) {
            // In Hub Sanctum, Lyra stands peacefully near the campfire
            this.companion.rig?.update(this.simTime);
          } else {
            this.companion.update(simDt, this.simTime, player.root.position, boss.root.position, !boss.dead && this.mode === 'playing', bounds, {
              onBoltHitBoss: (_pos, dmg) => {
                this.damageBoss(dmg, false, '星弹 ');
              },
              onHealHero: (amount) => {
                if (!player.dead && player.hp < player.maxHp) {
                  player.hp = Math.min(player.maxHp, player.hp + amount);
                  this.spawnPlayerFloat(`+${amount} 星光愈合`, 'info');
                }
              },
            });
          }
        }

        this.projectiles.update(simDt, this.simTime, arena.meta.playRadius, arena.meta.obstacles, player.root.position, (dmg, dir) =>
          this.damagePlayer(dmg, dir),
        );
        this.fx.update(simDt, this.simTime, player.root.position, player.facing, player.dashing, step.running);
      } else {
        this.fx.update(simDt, this.simTime, player.root.position, player.facing, false, false);
      }
    }

    this.input.endFrame();

    this.islandGroup.updateMatrixWorld(true);
    player.root.getWorldPosition(this.worldFeet);
    boss.root.getWorldPosition(this.worldBoss);
    if (!isHub && !boss.dead) {
      const focusWeight = this.bossIntroTimer > 0 ? 0.82 : this.mode === 'title' ? 0.45 : 0.3;
      this.camFocus.lerpVectors(this.worldFeet, this.worldBoss, focusWeight);
    } else {
      this.camFocus.copy(this.worldFeet);
    }
    this.cameraRig.update(dt, this.camFocus, player.velocity, player.dashing);
    this.combatVfx.update(simDt, this.mode === 'paused' ? 0 : dt, t, this.cameraRig.camera);
    this.pixel.pass.setSkyState(t, this.cameraRig.yaw);
    this.updateShadow(this.worldFeet, player.dashLift);
    this.updateBossShadow(this.worldBoss, !isHub && !boss.dead);

    this.battleHud?.update(dt, {
      isHub,
      chapterTitle: `${cfg.code} · ${cfg.name}`,
      bossName: cfg.bossName ?? 'OBSIDIAN WARDEN · 遗迹守卫',
      bossHp: boss.hp,
      bossMaxHp: boss.maxHp,
      bossStagger: boss.stagger,
      bossMaxStagger: boss.maxStagger,
      bossPhase: boss.phase,
      bossStaggered: boss.staggered,
      bossIntroBanner: this.bossIntroTimer > 0 ? (cfg.bossName ?? 'OBSIDIAN WARDEN · 遗迹守卫') : null,
      playerHp: player.hp,
      playerMaxHp: player.maxHp,
      critCd: player.critCooldown,
      critMaxCd: player.critMaxCooldown * this.heroStats.cdMult,
      slamCd: player.slamCooldown,
      slamMaxCd: player.slamMaxCooldown * this.heroStats.cdMult,
      dashCd: player.dashCooldown,
      dashMaxCd: player.tuning.dashCooldown,
      linkAvailable: isHub || !!this.companion?.active,
      linkCd: this.linkBurstCd,
      linkMaxCd: isHub ? 4 : 12,
      interactPrompt: interactText,
    });

    this.publish();
  }

  private separateActors(player: Player, boss: Boss): void {
    if (boss.dead || player.dead || player.dashing) return;
    const minDist = HERO_RADIUS + BOSS_RADIUS * 0.85;
    const dx = player.root.position.x - boss.root.position.x;
    const dz = player.root.position.z - boss.root.position.z;
    const d = Math.hypot(dx, dz);
    if (d > 0.001 && d < minDist) {
      const push = minDist - d;
      player.root.position.x += (dx / d) * push;
      player.root.position.z += (dz / d) * push;
    }
  }

  private updateShadow(feet: THREE.Vector3, dashLift: number): void {
    const camera = this.cameraRig.camera;
    const scale = 1 - dashLift * 0.32;
    const rxWorld = SHADOW_RX * scale;
    const rzWorld = SHADOW_RZ * scale;

    const v = this.projected;
    v.set(feet.x, feet.y, feet.z).project(camera);
    const cx = v.x * 0.5 + 0.5, cy = v.y * 0.5 + 0.5;
    v.set(feet.x + rxWorld, feet.y, feet.z).project(camera);
    const rx = Math.abs((v.x * 0.5 + 0.5) - cx);
    v.set(feet.x, feet.y, feet.z + rzWorld).project(camera);
    const ry = Math.abs((v.y * 0.5 + 0.5) - cy);
    this.pixel.pass.setShadow(cx, cy, Math.max(rx, ry * 0.65), Math.max(ry, rx * 0.55), this.shadowEnabled);
  }

  private updateBossShadow(feet: THREE.Vector3, visible: boolean): void {
    const camera = this.cameraRig.camera;
    const rxWorld = 1.65;
    const rzWorld = 1.2;
    const v = this.projected;
    v.set(feet.x, feet.y, feet.z).project(camera);
    const cx = v.x * 0.5 + 0.5, cy = v.y * 0.5 + 0.5;
    v.set(feet.x + rxWorld, feet.y, feet.z).project(camera);
    const rx = Math.abs((v.x * 0.5 + 0.5) - cx);
    v.set(feet.x, feet.y, feet.z + rzWorld).project(camera);
    const ry = Math.abs((v.y * 0.5 + 0.5) - cy);
    this.pixel.pass.setBossShadow(cx, cy, Math.max(rx, ry * 0.65), Math.max(ry, rx * 0.55), this.shadowEnabled && visible);
  }

  private render(): void {
    shadeUniforms.camera.value.copy(this.cameraRig.camera.position);
    this.player?.refresh();
    const isHub = !!CHAPTERS[this.chapterId].isHub;
    if (!isHub) this.boss?.refresh();
    this.companion?.refresh();
    if (isHub && this.kingdom) this.kingdom.grass?.updateVersion();
    else this.arena?.grass?.updateVersion();

    this.pixel.begin();
    this.pixel.renderer.render(this.scene, this.cameraRig.camera);
    this.pixel.end();
  }

  private publish(): void {
    const stats = this.loop.stats();
    const info = this.pixel.renderer.info;
    const player = this.player;
    const boss = this.boss;
    window.__SPLATBLADE__ = {
      frame: this.frame,
      mode: this.mode,
      fps: Math.round(stats.fps * 10) / 10,
      frameMs: round(stats.frameMs),
      workMs: round(stats.workMs),
      player: player
        ? {
            x: player.root.position.x,
            y: player.root.position.y,
            z: player.root.position.z,
            speed: Math.hypot(player.velocity.x, player.velocity.z),
            facing: player.root.rotation.y,
            dashing: player.dashing,
            dashT: player.dashT,
            dashCooldown: player.dashCooldown,
            hp: player.hp,
          }
        : null,
      camera: {
        x: this.cameraRig.camera.position.x,
        y: this.cameraRig.camera.position.y,
        z: this.cameraRig.camera.position.z,
        pitchDeg: this.cameraRig.pitchDeg,
      },
      render: {
        artWidth: this.pixel.artWidth,
        artHeight: this.pixel.artHeight,
        pixelSize: this.pixel.devicePixel,
        sampleScale: this.pixel.supersample,
        splats:
          (this.arena?.meta.count ?? 0) +
          (this.arena?.meta.free ?? 0) +
          (player?.model.count ?? 0) +
          (!CHAPTERS[this.chapterId].isHub ? (boss?.model.count ?? 0) : 0) +
          (this.companion?.active ? this.companion.model.count : 0),
        calls: info.render.calls,
        triangles: info.render.triangles,
      },
      canvas: {
        width: this.canvas.width,
        height: this.canvas.height,
        clientWidth: this.canvas.clientWidth,
        clientHeight: this.canvas.clientHeight,
        dpr: this.pixel.dpr,
      },
      heroSource: player?.source ?? 'procedural',
      heroSurfels: player?.model.count ?? 0,
      heroSurfelsInFile: player?.model.fileCount ?? 0,
      rigClips: player?.rig?.clips ?? [],
      rigCurrent: player?.rig?.current ?? null,
      heroPose: player?.anim?.current ?? null,
      actionKind: player?.actionKind ?? 'none',
      bossSource: boss?.source ?? 'procedural',
      bossSurfels: boss?.model.count ?? 0,
      bossSurfelsInFile: boss?.model.fileCount ?? 0,
      bossState: boss?.state ?? 'chase',
      bossHp: boss?.hp ?? 0,
      bossRigClips: boss?.rig?.clips ?? [],
      bossRigCurrent: boss?.rig?.current ?? null,
      bossPose: boss?.anim?.current ?? null,
    };
  }
}

function round(stat: { avg: number; max: number }): { avg: number; max: number } {
  return { avg: Math.round(stat.avg * 100) / 100, max: Math.round(stat.max * 100) / 100 };
}
