// Core HD-2D Pixel Tactics SRPG Engine.
// Features:
// - Data-driven hero & enemy spawning (reuses preloaded 3D splat models or dynamically loads new ones!)
// - CTB Turn Order Queue & Shared Party SP (0 = +1 SP basic, 1-2 = tactical skills, 3 = Ultimate)
// - BFS Tile Movement with smooth 3D walking animation & Undo Move
// - Flanking Follow-up Attacks (夹击追击), Knockback Pillar/Unit Smash (击退撞柱/撞怪),
//   Fire Tornado Pull (聚怪拉格), Shadowstep Backstab (影步绕背), and Boss Telegraphed Hazard Zones!

import * as THREE from 'three';
import type { AudioSynth } from '../core/AudioSynth';
import { settings } from '../settings';
import { TACTICS_CAST_RELEASE_SECONDS, TACTICS_MELEE_CONTACT_SECONDS, TACTICS_THRUST_RELEASE_SECONDS } from '../render/Hd2dSpriteActor';
import type { GameProgress } from '../story/GameProgress';
import type { CharacterId } from '../story/StoryData';
import type { CombatVfxManager } from '../vfx/CombatVfxManager';
import { AnimSet, type ClipChoice } from '../world/AnimSet';
import { ESCORT_STEP_SECONDS } from '../world/BorderCrossing';
import type { Obstacle } from '../authoring/arena';
import type { ChapterId } from '../world/ChapterData';
import { tryLoadHdGlbActor } from '../world/HdGlbActor';
import { fetchModel } from '../world/Model';
import { loadRig } from '../world/Rig';
import type { BlessingId } from './RogueliteSpire';
import { GRID_HALF, TILE_SIZE, manhattan, TacticsGrid, tileKey, type EscortCue } from './TacticsGrid';
import { TacticsHud, type EscortObjective, type TacticsForecast } from './TacticsHud';
import {
  ASH_SKILL_CHAIN_LIGHTNING,
  ASH_SKILL_FLAME_PILLAR,
  CHAPTER_ENCOUNTERS,
  ENEMY_ROSTER,
  HERO_ROSTER,
} from './TacticsRoster';
import type {
  GridCoord,
  HazardZone,
  TacticsActorVisual,
  TacticsSkillDef,
  TacticsUnit,
  TileTrap,
  TileTrapKind,
  UnitBlueprint,
} from './TacticsTypes';

const LINK_BURST_SKILL: TacticsSkillDef = {
  id: 'starfall_link_burst',
  name: '星陨连携奥义',
  icon: '☄',
  desc: '消耗 100% 连携条，降下覆盖超大菱形范围的星陨风暴（高额破防且不消耗本回合行动！）。',
  spCost: 0,
  minRange: 1,
  maxRange: 5,
  targetType: 'tile',
  shape: 'diamond',
  aoeSize: 2,
  power: 1.9,
  staggerDmg: 45,
  vfx: 'meteor',
};



const GENERIC_POSES: Readonly<Record<string, ClipChoice>> = {
  idle: { clip: [/^Idle$/, /^Idle_Combat$/, /Idle/] },
  walk: { clip: [/^Running_A$/, /^Walking_A$/, /Running/, /Walking/], fade: 0.14 },
  attack: { clip: [/Melee_Attack/, /Attack/, /Spellcast/], loop: false, speed: 1.5, fade: 0.08 },
};

const ESCORT_ROUTE: readonly GridCoord[] = [
  { gx: -2, gz: 0 }, { gx: -2, gz: 1 }, { gx: -2, gz: 2 }, { gx: -2, gz: 3 },
];
const ESCORT_LANDMARKS = ['北桥头', '木桥', '南桥头', '南岸白旗'];
type EscortCueCallback = (cue: EscortCue | null) => void;
type EscortPositionCallback = (gx: number, gz: number, moving: boolean) => void;

export interface TacticsEngineDeps {
  canvas: HTMLCanvasElement;
  islandGroup: THREE.Group;
  camera: THREE.PerspectiveCamera;
  progress: GameProgress;
  combatVfx: CombatVfxManager;
  audio: AudioSynth;
  onOrbit: (deltaX: number) => void;
  /** Preloaded 3D actor visuals keyed by modelId ('hero', 'lyra', 'bram', 'silas', 'boss', 'silas_boss'). */
  getPreloadedVisual: (modelId: string) => TacticsActorVisual | null;
  onFloatText: (text: string, localPos: THREE.Vector3, kind: 'normal' | 'crit' | 'hurt' | 'info') => void;
  onToast: (speaker: CharacterId, text: string) => void;
  onZoomPunch?: (deltaDist: number, duration?: number) => void;
  onBattleEnd: (victory: boolean, stats: { rounds: number; hitsTaken: number; maxCombo: number; heroHpMap: Record<string, number> }) => void;
  onToggleMap: () => void;
  onToggleEquip: () => void;
  onToggleMute: () => void;
}

interface ActiveWalk {
  unit: TacticsUnit;
  path: GridCoord[];
  segIdx: number;
  segT: number;
  onDone: () => void;
}

export class TacticsEngine {
  readonly grid = new TacticsGrid();
  readonly unitGroup = new THREE.Group();
  readonly hud: TacticsHud;

  active = false;
  private chapterTitle = '';
  private units: TacticsUnit[] = [];
  private hazards: HazardZone[] = [];
  private chargingWarden: TacticsUnit | null = null;
  private releasingWarden = false;
  private traps: TileTrap[] = [];
  private currentUnit: TacticsUnit | null = null;
  private leaderTurns = 0;
  private get round(): number { return Math.max(1, this.leaderTurns); }
  private escort: { step: number; warned: boolean; moving: boolean; onPosition?: EscortPositionCallback; onCue?: EscortCueCallback } | null = null;
  escortFailed = false;
  private sp = 3;
  private readonly maxSp = 5;
  private linkGauge = 0;
  private linkBurstMode = false;

  private phase: 'idle' | 'player_turn' | 'animating' | 'enemy_turn' | 'ended' = 'idle';
  private hasMoved = false;
  private moveOrigin: GridCoord | null = null;
  private selectedSkillIdx = -1; // -1 = move mode, 0..3 = skill index
  private reachablePaths = new Map<string, GridCoord[]>();
  private validTargetKeys = new Set<string>();
  private previewInput: 'mouse' | 'touch' | 'keyboard' = 'mouse';
  private touchChoice: string | null = null;
  private boardInputPaused = false;
  private hoveredTile: GridCoord | null = null;
  private walkAnim: ActiveWalk | null = null;
  private waitTimer = 0;
  private waitCallback: (() => void) | null = null;
  private bannerText: string | null = null;
  private bannerTimer = 0;

  private blessings = new Set<BlessingId>();
  private rainOnBoard = false;
  private actionFocusPos = new THREE.Vector3();
  private actionFocusTimer = 0;
  private hitsTaken = 0;
  private comboCounter = 0;
  private maxCombo = 0;
  private pointerDownPos = { x: 0, y: 0 };
  private boardPointer: number | null = null;
  private dragPreview = false;
  private readonly touchXs = new Map<number, number>();
  private orbitGesture = false;

  private readonly boardFrameObserver: ResizeObserver;
  private readonly landscapeTouchView = window.matchMedia('(any-pointer: coarse) and (orientation: landscape) and (min-width: 550px) and (max-height: 520px)');

  constructor(private readonly deps: TacticsEngineDeps) {
    this.deps.islandGroup.add(this.grid.group);
    this.deps.islandGroup.add(this.unitGroup);

    this.hud = new TacticsHud({
      onSelectMove: () => this.selectMoveMode(),
      onUndoMove: () => this.undoMove(),
      onSelectSkill: (idx) => this.selectSkill(idx),
      onSelectLinkBurst: () => this.selectLinkBurst(),
      onWait: () => this.endCurrentUnitTurn(),
      onConfirmTouch: () => {
        if (this.active && !this.boardInputPaused && this.phase === 'player_turn' && this.currentUnit &&
            this.hoveredTile && this.touchChoice === tileKey(this.hoveredTile.gx, this.hoveredTile.gz)) {
          this.confirmTile(this.currentUnit, this.hoveredTile);
        }
      },
      onToggleMap: () => this.deps.onToggleMap(),
      onToggleEquip: () => this.deps.onToggleEquip(),
      onToggleMute: () => this.deps.onToggleMute(),
    });

    this.boardFrameObserver = new ResizeObserver(() => this.frameBoard());
    this.boardFrameObserver.observe(this.deps.canvas);
    this.boardFrameObserver.observe(document.querySelector('.tactics-top-bar')!);
    this.boardFrameObserver.observe(document.querySelector('.tactics-bottom-dock .order-panel')!);

    this.deps.canvas.addEventListener('pointermove', this.onPointerMove);
    this.deps.canvas.addEventListener('pointerleave', this.onPointerLeave);
    this.deps.canvas.addEventListener('pointerdown', this.onPointerDown);
    this.deps.canvas.addEventListener('pointerup', this.onPointerUp);
    this.deps.canvas.addEventListener('pointercancel', this.onPointerCancel);
    this.deps.canvas.addEventListener('lostpointercapture', this.onLostCapture);
    this.deps.canvas.addEventListener('contextmenu', this.onContextMenu);
    window.addEventListener('keydown', this.onKeyDown);
    window.addEventListener('blur', this.cancelTouchInput);
    window.addEventListener('resize', this.cancelTouchInput);
  }

  /** Starts a full HD-2D Pixel Tactics battle (Story chapter or Roguelite Spire floor). */
  async startChapter(
    chapterId: ChapterId,
    chapterTitle: string,
    playRadius: number,
    obstacles: readonly Obstacle[],
    deployedHeroIds?: string[],
    opts?: {
      customEncounter?: import('./TacticsTypes').ChapterEncounter;
      blessings?: BlessingId[];
      carryHp?: Record<string, number>;
      openingRoute?: 'rescue' | 'orders';
      onEscortPosition?: EscortPositionCallback;
      onEscortCue?: EscortCueCallback;
    },
  ): Promise<void> {
    this.clearBattle();
    this.active = true;
    this.chapterTitle = chapterTitle;
    this.blessings = new Set(opts?.blessings ?? []);
    this.rainOnBoard = this.deps.progress.data.weather === 'rain';
    this.hud.setRain(this.rainOnBoard);
    const meal = this.deps.progress.data.activeMealBuff;
    const openingRoute = chapterId === 'prologue' ? opts?.openingRoute : undefined;
    this.leaderTurns = 0;
    const baseSp = this.blessings.has('frost_sp_start') ? this.maxSp : 3;
    const rescueSp = openingRoute === 'rescue' ? 1 : 0;
    this.sp = Math.min(this.maxSp, baseSp + (meal?.startSp ?? 0) + rescueSp);
    this.linkGauge = 0;
    this.linkBurstMode = false;
    this.hitsTaken = 0;
    this.comboCounter = 0;
    this.maxCombo = 0;
    // The border woodland replaces the arena set, including its stone pillars.
    const borderCrossing = chapterId === 'prologue';
    this.grid.build(playRadius, borderCrossing ? [] : obstacles, borderCrossing);
    this.grid.setVisible(true);
    this.unitGroup.visible = true;
    if (openingRoute === 'rescue') {
      this.escort = { step: 0, warned: false, moving: false, onPosition: opts?.onEscortPosition, onCue: opts?.onEscortCue };
      const start = ESCORT_ROUTE[0];
      this.escort.onPosition?.(start.gx, start.gz, false);
      this.grid.setEscortRoute(ESCORT_ROUTE.slice(1));
    }

    const enc = opts?.customEncounter ?? CHAPTER_ENCOUNTERS[chapterId] ?? CHAPTER_ENCOUNTERS.prologue!;

    const heroIds: string[] = [];
    const sourceList = deployedHeroIds && deployedHeroIds.length > 0
      ? deployedHeroIds
      : [...(enc.forcedHeroes ?? ['ash']), ...this.deps.progress.data.unlockedParty];
    for (const id of sourceList) {
      if (HERO_ROSTER[id] && !heroIds.includes(id)) {
        if (chapterId === 'act2' && id === 'silas') continue;
        heroIds.push(id);
      }
    }

    for (let i = 0; i < Math.min(heroIds.length, enc.playerSpawns.length); i++) {
      const bp = HERO_ROSTER[heroIds[i]];
      const spawn = this.findNearestFreeWalkable(enc.playerSpawns[i]);
      const unit = await this.spawnUnit(bp, spawn, `hero_${bp.id}`);
      if (unit) {
        this.applyBlessingsToHero(unit);
        if (opts?.carryHp && opts.carryHp[bp.id] !== undefined) {
          const healPct = this.blessings.has('guard_fortress') ? 0.45 : 0.3;
          unit.hp = Math.min(unit.maxHp, Math.max(1, Math.round(opts.carryHp[bp.id] + unit.maxHp * healPct)));
        }
        this.units.push(unit);
      }
    }

    for (let i = 0; i < enc.enemies.length; i++) {
      const sp = enc.enemies[i];
      const bp = ENEMY_ROSTER[sp.blueprintId];
      if (!bp) continue;
      const coord = this.findNearestFreeWalkable({ gx: sp.gx, gz: sp.gz });
      const unit = await this.spawnUnit(bp, coord, `enemy_${bp.id}_${i}`, {
        hpOverride: sp.hpOverride,
        atkOverride: sp.atkOverride,
        nameOverride: sp.nameOverride,
      });
      if (unit) {
        if (openingRoute === 'orders' && unit.isBoss) unit.stagger = Math.max(1, unit.stagger - 24);
        this.units.push(unit);
      }
    }

    this.spawnChapterTraps(chapterId);
    this.hud.setVisible(true);
    this.showBanner(`TACTICS BATTLE · ${chapterTitle}`, 1.6);
    if (borderCrossing) {
      const hint = openingRoute === 'rescue'
        ? '米娅在北桥头！靠近她两格内护卫，给她留出金色脚印。她会在新一轮开始时向南岸白旗前进一步。'
        : `${openingRoute === 'orders' ? '王令使守卫的起始韧性降低 24。' : ''}先锋守着木桥，右边的踏石能绕到妖师身旁。`;
      this.deps.onToast('lyra', hint);
    } else {
      this.deps.onToast('lyra', '战棋开始！善用地形机关（熔岩/寒霜/星辉阵）与夹击连携——连携满 100% 按 [V] 释放不耗回合的「星陨连携」！');
    }
    this.advanceToNextTurn();
  }

  /** Exits tactics mode cleanly (when returning to Dawnstar Citadel hub or Title). */
  stop(): void {
    this.clearBattle();
    this.active = false;
    this.grid.setVisible(false);
    this.unitGroup.visible = false;
    this.hud.setVisible(false);
    if (this.deps.camera?.view?.enabled) this.deps.camera.clearViewOffset();
  }

  private clearBattle(): void {
    this.deps.combatVfx.cancelTacticsBolt();
    this.walkAnim = null;
    this.waitCallback = null;
    this.waitTimer = 0;
    this.clearWardenCharge(true);
    if (this.hazards.length) this.grid.setHighlights({ hazard: [] });
    this.hazards = [];
    this.traps = [];
    this.grid.setTraps([]);
    this.escort?.onCue?.(null);
    this.escort = null;
    this.touchXs.clear();
    this.orbitGesture = false;
    this.clearTargetPreview();
    this.boardInputPaused = false;
    this.previewInput = window.matchMedia('(any-pointer: coarse)').matches ? 'touch' : 'mouse';
    this.escortFailed = false;
    this.grid.setEscortRoute([]);
    this.linkBurstMode = false;
    this.currentUnit = null;
    this.hoveredTile = null;
    this.phase = 'idle';

    for (const u of this.units) {
      if (u.visual.ownedByTactics) {
        this.unitGroup.remove(u.visual.root);
        if (u.visual.hdGlb) {
          u.visual.hdGlb.dispose();
        } else if (u.visual.model) {
          u.visual.model.mesh.dispose();
        } else {
          const materials = new Set<THREE.Material>();
          u.visual.root.traverse((object) => {
            const mesh = object as THREE.Mesh;
            if (!mesh.isMesh) return;
            mesh.geometry.dispose();
            for (const material of Array.isArray(mesh.material) ? mesh.material : [mesh.material]) materials.add(material);
          });
          for (const material of materials) material.dispose();
        }
      }
    }
    this.units = [];
    this.hud.clearOverhead();
  }

  private async spawnUnit(
    bp: UnitBlueprint,
    coord: GridCoord,
    uid: string,
    overrides?: { hpOverride?: number; atkOverride?: number; nameOverride?: string },
  ): Promise<TacticsUnit | null> {
    let visual: TacticsActorVisual | null = this.deps.getPreloadedVisual(bp.modelId);
    if (!visual) {
      if (bp.modelId.startsWith('procedural:')) {
        const actor = await tryLoadHdGlbActor(bp.id, bp.modelHeight);
        if (actor) visual = { root: actor.root, hdGlb: actor, ownedByTactics: true };
        else visual = this.createProceduralEnemyVisual(bp.modelId.split(':')[1] as 'grunt' | 'caster' | 'brute', bp.accentColor);
        this.unitGroup.add(visual.root);
      } else {
        // Priority #1: HD 3D Cel-Shaded GLB (`public/models/<id>.glb` or stylized 41-bone rig), Priority #2: .psf fallback
        const hdGlb = await tryLoadHdGlbActor(bp.id, bp.modelHeight);
        if (hdGlb) {
          this.unitGroup.add(hdGlb.root);
          visual = {
            root: hdGlb.root,
            hdGlb,
            ownedByTactics: true,
          };
        } else {
          const model = await fetchModel(bp.modelId, { height: bp.modelHeight, detail: settings.modelDetail }).catch(() => null);
          if (model) {
            model.mesh.rotation.y = Math.PI;
            const rig = await loadRig(bp.modelId, model).catch(() => null);
            const anim = rig ? new AnimSet(rig, GENERIC_POSES) : null;
            const root = new THREE.Group();
            root.add(model.mesh);
            this.unitGroup.add(root);
            visual = {
              root,
              model,
              rig,
              anim,
              refresh: () => model.mesh.updateVersion(),
              ownedByTactics: true,
            };
          } else {
            visual = this.createProceduralEnemyVisual('grunt', bp.accentColor);
            this.unitGroup.add(visual.root);
          }
        }
      }
    }

    visual.root.visible = true;
    this.grid.gridToWorld(coord.gx, coord.gz, visual.root.position);
    const facingGz = bp.team === 'player' ? -1 : 1;
    visual.root.rotation.y = Math.atan2(0, -facingGz);
    visual.anim?.pose('idle');

    // Derive stats from GameProgress for player heroes so EquipmentModal affects Tactics directly!
    let maxHp = overrides?.hpOverride ?? bp.stats.maxHp;
    let atk = overrides?.atkOverride ?? bp.stats.atk;
    let critChance = 15;
    let dmgReduce = 0;
    let slashPalette: string[] | undefined;
    const skills = bp.skills.map((s) => ({ ...s }));

    if (bp.team === 'player' && (bp.id === 'ash' || bp.id === 'lyra' || bp.id === 'bram' || bp.id === 'silas')) {
      const st = this.deps.progress.computeStats(bp.id as CharacterId);
      maxHp = Math.round(bp.stats.maxHp * (st.maxHp / Math.max(1, 100)) * 0.85 + bp.stats.maxHp * 0.35);
      atk = Math.round(bp.stats.atk * st.atkMult);
      critChance = st.critChance;
      dmgReduce = st.dmgReduce;
      slashPalette = st.slashPalette;
      if (bp.id === 'ash') {
        if (st.skill2Mod === 'chain_lightning') skills[1] = { ...ASH_SKILL_CHAIN_LIGHTNING };
        if (st.skill3Mod === 'flame_pillar') skills[2] = { ...ASH_SKILL_FLAME_PILLAR };
      }
    }

    return {
      uid,
      blueprintId: bp.id,
      name: overrides?.nameOverride ?? bp.name,
      title: bp.title,
      team: bp.team,
      portrait: bp.portrait,
      accentColor: bp.accentColor,
      isBoss: !!bp.isBoss,
      gx: coord.gx,
      gz: coord.gz,
      facingGx: 0,
      facingGz,
      hp: maxHp,
      maxHp,
      shield: 0,
      atk,
      critChance,
      dmgReduce,
      spd: bp.stats.spd,
      move: bp.stats.move,
      stagger: bp.stats.maxStagger,
      maxStagger: bp.stats.maxStagger,
      broken: false,
      vulnTurns: 0,
      ct: bp.team === 'player' ? 35 : 15, // slight player initiative
      dead: false,
      skills,
      slashPalette,
      visual,
      hitFlash: 0,
    };
  }

  private createProceduralEnemyVisual(kind: 'grunt' | 'caster' | 'brute', accentHex: string): TacticsActorVisual {
    const root = new THREE.Group();
    const scale = kind === 'brute' ? 1.38 : kind === 'caster' ? 0.96 : 1.05;
    const bodyColor = kind === 'brute' ? 0x5c241c : kind === 'caster' ? 0x2e1e52 : 0x3b2a34;
    const bodyMat = new THREE.MeshStandardMaterial({ color: bodyColor, roughness: 0.6, metalness: 0.3 });
    const glowMat = new THREE.MeshBasicMaterial({ color: new THREE.Color(accentHex) });

    const body = new THREE.Mesh(
      kind === 'caster' ? new THREE.ConeGeometry(0.42 * scale, 1.35 * scale, 6) : new THREE.BoxGeometry(0.68 * scale, 1.05 * scale, 0.56 * scale),
      bodyMat,
    );
    body.position.y = 0.65 * scale;
    root.add(body);

    const head = new THREE.Mesh(new THREE.BoxGeometry(0.42 * scale, 0.42 * scale, 0.42 * scale), bodyMat);
    head.position.y = 1.35 * scale;
    root.add(head);

    const visor = new THREE.Mesh(new THREE.BoxGeometry(0.32 * scale, 0.1 * scale, 0.12 * scale), glowMat);
    visor.position.set(0, 1.38 * scale, -0.2 * scale);
    root.add(visor);

    const weapon = new THREE.Mesh(
      kind === 'caster' ? new THREE.OctahedronGeometry(0.22 * scale) : new THREE.BoxGeometry(0.14 * scale, 0.95 * scale, 0.14 * scale),
      glowMat,
    );
    weapon.position.set(0.48 * scale, 0.95 * scale, -0.18 * scale);
    root.add(weapon);

    return {
      root,
      ownedByTactics: true,
      updateProcedural: (t, moving, hitFlash) => {
        body.position.y = 0.65 * scale + (moving ? Math.abs(Math.sin(t * 12)) * 0.2 : Math.sin(t * 3.2) * 0.05);
        weapon.rotation.y = t * 2.4;
        bodyMat.emissive.setHex(hitFlash > 0 ? 0xffaa66 : 0x000000);
        bodyMat.emissiveIntensity = hitFlash > 0 ? 0.8 : 0;
      },
    };
  }

  private findNearestFreeWalkable(pref: GridCoord): GridCoord {
    if (this.isFreeTile(pref.gx, pref.gz)) return pref;
    for (let r = 1; r <= 6; r++) {
      for (let dz = -r; dz <= r; dz++) {
        for (let dx = -r; dx <= r; dx++) {
          const gx = pref.gx + dx;
          const gz = pref.gz + dz;
          if (this.isFreeTile(gx, gz)) return { gx, gz };
        }
      }
    }
    return pref;
  }

  private getUnitAt(gx: number, gz: number): TacticsUnit | null {
    for (const u of this.units) {
      if (!u.dead && u.gx === gx && u.gz === gz) return u;
    }
    return null;
  }

  private escortAt(gx: number, gz: number): boolean {
    const pos = this.escort && ESCORT_ROUTE[this.escort.step];
    return !!pos && pos.gx === gx && pos.gz === gz;
  }

  private isFreeTile(gx: number, gz: number): boolean {
    return this.grid.isWalkable(gx, gz) && !this.escortAt(gx, gz) && !this.getUnitAt(gx, gz);
  }

  private getBlockedKeys(ignoreUid?: string): Set<string> {
    const s = new Set<string>();
    if (this.escort) {
      const pos = ESCORT_ROUTE[this.escort.step];
      s.add(tileKey(pos.gx, pos.gz));
    }
    for (const u of this.units) {
      if (!u.dead && u.uid !== ignoreUid) s.add(tileKey(u.gx, u.gz));
    }
    return s;
  }

  private getHazardKeys(): Set<string> {
    const s = new Set<string>();
    for (const h of this.hazards) {
      for (const t of h.tiles) s.add(tileKey(t.gx, t.gz));
    }
    return s;
  }

  /** Simulates the next `count` turns in CTB order without mutating live units. */
  private computeTurnQueue(count = 8): TacticsUnit[] {
    const alive = this.units.filter((u) => !u.dead);
    if (alive.length === 0) return [];
    const sim = alive.map((u) => ({ u, ct: u.ct }));
    const out: TacticsUnit[] = [];
    if (this.currentUnit && !this.currentUnit.dead) {
      out.push(this.currentUnit);
    }
    while (out.length < count) {
      let best = sim[0];
      let minTicks = Infinity;
      for (const entry of sim) {
        const remain = Math.max(0, 100 - entry.ct);
        const ticks = remain / Math.max(10, entry.u.spd);
        if (ticks < minTicks) {
          minTicks = ticks;
          best = entry;
        }
      }
      for (const entry of sim) {
        entry.ct += entry.u.spd * minTicks;
      }
      best.ct = Math.max(0, best.ct - 100);
      out.push(best.u);
    }
    return out;
  }

  private advanceToNextTurn(): void {
    if (this.checkVictoryOrDefeat()) return;

    const alive = this.units.filter((u) => !u.dead);
    let minTicks = Infinity;
    let nextUnit = alive[0];
    for (const u of alive) {
      const remain = Math.max(0, 100 - u.ct);
      const ticks = remain / Math.max(10, u.spd);
      if (ticks < minTicks) {
        minTicks = ticks;
        nextUnit = u;
      }
    }
    for (const u of alive) {
      u.ct += u.spd * minTicks;
    }
    nextUnit.ct = Math.max(0, nextUnit.ct - 100);
    this.currentUnit = nextUnit;
    this.clearTargetPreview();

    if (nextUnit.team === 'player') {
      const leader = alive.find(u => u.team === 'player' && u.blueprintId === 'ash') ?? alive.find(u => u.team === 'player');
      if (nextUnit === leader) {
        this.leaderTurns++;
        if (this.leaderTurns > 1 && this.escort && this.advanceEscort(() => this.startSelectedTurn(nextUnit))) return;
      }
    }

    this.startSelectedTurn(nextUnit);
  }

  private startSelectedTurn(nextUnit: TacticsUnit): void {
    // Recover from BREAK at the start of their turn (losing half a turn's momentum)
    if (nextUnit.broken) {
      nextUnit.broken = false;
      nextUnit.stagger = nextUnit.maxStagger;
      this.deps.onFloatText('韧性恢复', nextUnit.visual.root.position.clone().setY(2.2), 'info');
    }

    if (nextUnit.vulnTurns > 0) nextUnit.vulnTurns--;

    // If this unit owns any telegraphed Hazard Zones (Boss!), detonate them NOW!
    const ownedHazards = this.hazards.filter((h) => h.ownerUid === nextUnit.uid);
    if (ownedHazards.length > 0) {
      this.phase = 'animating';
      const wardenStrike = this.chargingWarden === nextUnit;
      const impactDelay = wardenStrike ? TACTICS_MELEE_CONTACT_SECONDS : 0;
      const impact = () => {
        this.hazards = this.hazards.filter(h => h.ownerUid !== nextUnit.uid);
        // A dead owner or a cancelled encounter cannot release an armed strike.
        if (nextUnit.dead) {
          if (!this.checkVictoryOrDefeat()) this.advanceToNextTurn();
          return;
        }
        if (wardenStrike) this.clearWardenCharge(false);
        this.detonateHazards(ownedHazards, () => {
          if (!this.checkVictoryOrDefeat()) this.beginUnitAction(nextUnit);
        }, .55 - impactDelay, wardenStrike);
      };
      if (wardenStrike) {
        this.releasingWarden = true;
        nextUnit.visual.hdGlb?.playPose('slam', true);
        this.syncHud();
        this.scheduleAfter(impactDelay, impact);
      } else {
        impact();
      }
      return;
    }

    this.beginUnitAction(nextUnit);
  }

  private beginUnitAction(unit: TacticsUnit): void {
    if (unit.dead) {
      this.advanceToNextTurn();
      return;
    }

    if (unit.team === 'player') {
      if ((unit.blueprintId === 'lyra' && this.sp <= 1) || (this.blessings.has('frost_sp_start') && this.sp === 0)) {
        this.sp = Math.min(this.maxSp, this.sp + 1);
        this.deps.onFloatText('星辉充能 +1 SP', unit.visual.root.position.clone().setY(2.3), 'info');
      }
      this.phase = 'player_turn';
      this.hasMoved = false;
      this.moveOrigin = { gx: unit.gx, gz: unit.gz };
      this.selectedSkillIdx = -1;
      this.recomputeHighlights();
      this.syncHud();
    } else {
      this.phase = 'enemy_turn';
      this.selectedSkillIdx = -1;
      this.recomputeHighlights();
      this.syncHud();
      this.scheduleAfter(0.45, () => this.runEnemyTurn(unit));
    }
  }

  private detonateHazards(zones: HazardZone[], onDone: () => void, recovery: number, wardenStrike: boolean): void {
    const reduced = wardenStrike && window.matchMedia?.('(prefers-reduced-motion: reduce)').matches;
    for (const z of zones) {
      for (const [index, tile] of z.tiles.entries()) {
        const wpos = this.grid.gridToWorld(tile.gx, tile.gz);
        const feedback = wardenStrike && index > 0 ? 'none' : reduced ? 'sound' : 'full';
        this.deps.combatVfx.spawnGroundSlamBurst(wpos, 0.72, feedback);
        const victim = this.getUnitAt(tile.gx, tile.gz);
        if (victim && !victim.dead) {
          const friendlyFire = victim.team === 'enemy';
          this.applyDamage(victim, z.damage, z.staggerDmg, friendlyFire, friendlyFire ? '借刀杀人! ' : wardenStrike ? '守卫重击 ' : '红格轰炸 ');
        }
      }
    }
    this.recomputeHighlights();
    this.syncHud();
    this.scheduleAfter(recovery, onDone);
  }

  private selectMoveMode(): void {
    if (this.boardInputPaused || this.phase !== 'player_turn' || !this.currentUnit || this.hasMoved) return;
    this.linkBurstMode = false;
    this.selectedSkillIdx = -1;
    this.clearTargetPreview();
    this.recomputeHighlights();
    this.syncHud();
  }

  private undoMove(): void {
    if (this.boardInputPaused || this.phase !== 'player_turn' || !this.currentUnit || !this.hasMoved || !this.moveOrigin) return;
    this.currentUnit.gx = this.moveOrigin.gx;
    this.currentUnit.gz = this.moveOrigin.gz;
    this.grid.gridToWorld(this.currentUnit.gx, this.currentUnit.gz, this.currentUnit.visual.root.position);
    this.hasMoved = false;
    this.linkBurstMode = false;
    this.selectedSkillIdx = -1;
    this.clearTargetPreview();
    this.recomputeHighlights();
    this.syncHud();
  }

  private selectSkill(idx: number): void {
    if (this.boardInputPaused || this.phase !== 'player_turn' || !this.currentUnit) return;
    const sk = this.currentUnit.skills[idx];
    if (!sk) return;
    this.linkBurstMode = false;
    this.selectedSkillIdx = idx;
    this.clearTargetPreview();
    this.recomputeHighlights();
    this.syncHud();
  }

  private selectLinkBurst(): void {
    if (this.boardInputPaused || this.phase !== 'player_turn' || !this.currentUnit || this.linkGauge < 100) return;
    this.linkBurstMode = !this.linkBurstMode;
    this.clearTargetPreview();
    this.recomputeHighlights();
    this.syncHud();
  }

  private getActiveSkill(): TacticsSkillDef | null {
    if (!this.currentUnit) return null;
    if (this.linkBurstMode) return LINK_BURST_SKILL;
    return this.selectedSkillIdx >= 0 ? (this.currentUnit.skills[this.selectedSkillIdx] ?? null) : null;
  }

  private addLinkGauge(delta: number): void {
    const prev = this.linkGauge;
    this.linkGauge = Math.min(100, this.linkGauge + delta);
    if (prev < 100 && this.linkGauge >= 100 && this.currentUnit) {
      this.deps.audio.playCrit();
      this.deps.onFloatText('连携满蓄! [V] 星陨奥义', this.currentUnit.visual.root.position.clone().setY(2.9), 'crit');
    }
  }

  private getTrapAt(gx: number, gz: number): TileTrap | null {
    for (const t of this.traps) {
      if (t.gx === gx && t.gz === gz) return t;
    }
    return null;
  }

  private spawnChapterTraps(chapterId: ChapterId): void {
    if (chapterId === 'prologue') {
      // Leave both approaches clear. The two runes are on the enemy bank.
      const runes: TileTrap[] = [
        { gx: -3, gz: -1, kind: 'star_pad' },
        { gx: 2, gz: -2, kind: 'frost_rune' },
      ];
      this.traps = runes.filter(cell => this.grid.isWalkable(cell.gx, cell.gz) && !this.getUnitAt(cell.gx, cell.gz));
      this.grid.setTraps(this.traps);
      return;
    }
    const kinds: TileTrapKind[] =
      chapterId === 'act1' || chapterId === 'spire'
        ? ['lava', 'lava', 'frost_rune', 'star_pad', 'star_pad']
        : chapterId === 'act2'
          ? ['frost_rune', 'frost_rune', 'lava', 'star_pad', 'star_pad']
          : ['lava', 'frost_rune', 'star_pad', 'star_pad'];
    const candidates: GridCoord[] = [
      { gx: -2, gz: -1 }, { gx: 2, gz: -1 }, { gx: 0, gz: -2 },
      { gx: -2, gz: 1 }, { gx: 2, gz: 1 }, { gx: 0, gz: 1 },
      { gx: -3, gz: 0 }, { gx: 3, gz: 0 }, { gx: 1, gz: -2 }, { gx: -1, gz: 2 },
    ];
    this.traps = [];
    for (const kind of kinds) {
      const pick = candidates.find(
        (c) => this.grid.isWalkable(c.gx, c.gz) && !this.getUnitAt(c.gx, c.gz) && !this.getTrapAt(c.gx, c.gz),
      );
      if (pick) this.traps.push({ gx: pick.gx, gz: pick.gz, kind });
    }
    this.grid.setTraps(this.traps);
  }

  private triggerTileTrap(unit: TacticsUnit): void {
    if (unit.dead) return;
    const trap = this.getTrapAt(unit.gx, unit.gz);
    if (!trap) return;
    const pos = unit.visual.root.position;
    if (trap.kind === 'lava') {
      this.deps.combatVfx.spawnGroundSlamBurst(pos, 0.7);
      this.applyDamage(unit, 38, 18, true, '熔岩灼烧! ');
      if (unit.team === 'enemy') this.addLinkGauge(25);
    } else if (trap.kind === 'frost_rune') {
      this.deps.combatVfx.triggerFrostBurst(pos, new THREE.Vector3(0, 0, 1), this.deps.camera, false);
      unit.ct = Math.max(0, unit.ct - 35);
      unit.vulnTurns = Math.max(unit.vulnTurns, 2);
      this.deps.onFloatText('寒霜符阵! 行动推迟+易伤', pos.clone().setY(2.5), 'crit');
      if (unit.team === 'enemy') this.addLinkGauge(25);
    } else if (trap.kind === 'star_pad' && !trap.used && unit.team === 'player') {
      trap.used = true;
      this.sp = Math.min(this.maxSp, this.sp + 1);
      unit.shield += 20;
      this.addLinkGauge(15);
      this.deps.combatVfx.triggerHealAura([pos], true);
      this.deps.onFloatText('星辉阵 +1SP +20盾', pos.clone().setY(2.4), 'info');
      this.grid.setTraps(this.traps);
    }
  }

  private endCurrentUnitTurn(): void {
    if (this.boardInputPaused || this.phase !== 'player_turn') return;
    this.phase = 'animating';
    this.linkBurstMode = false;
    this.selectedSkillIdx = -1;
    this.clearTargetPreview();
    this.recomputeHighlights();
    this.syncHud();
    this.scheduleAfter(0.22, () => this.advanceToNextTurn());
  }

  private recomputeHighlights(): void {
    const hazardKeys = this.getHazardKeys();
    const u = this.currentUnit;
    if (!u || this.phase !== 'player_turn') {
      this.reachablePaths.clear();
      this.validTargetKeys.clear();
      this.grid.setPreviewPath([]);
      this.grid.setHighlights({
        move: [],
        range: [],
        aoe: [],
        hazard: hazardKeys,
        active: u && !u.dead ? tileKey(u.gx, u.gz) : null,
        hover: null,
      });
      return;
    }

    const activeKey = tileKey(u.gx, u.gz);
    const sk = this.getActiveSkill();
    if (!sk) {
      this.validTargetKeys.clear();
      if (!this.hasMoved) {
        this.reachablePaths = this.grid.getReachable({ gx: u.gx, gz: u.gz }, u.move, this.getBlockedKeys(u.uid));
      } else {
        this.reachablePaths.clear();
      }
      const hoverK = this.hoveredTile ? tileKey(this.hoveredTile.gx, this.hoveredTile.gz) : null;
      this.grid.setPreviewPath(hoverK && this.reachablePaths.has(hoverK) ? this.reachablePaths.get(hoverK)! : []);
      this.grid.setHighlights({
        move: this.reachablePaths.keys(),
        range: [],
        aoe: [],
        hazard: hazardKeys,
        active: activeKey,
        hover: hoverK,
      });
      return;
    }
    this.grid.setPreviewPath([]);

    // An unaffordable skill can be inspected without arming a board action.
    this.reachablePaths.clear();
    const inRange = sk.spCost > this.sp ? [] : this.grid.getTilesInRange({ gx: u.gx, gz: u.gz }, sk.minRange, sk.maxRange);
    this.validTargetKeys.clear();
    for (const t of inRange) {
      if (sk.targetType === 'enemy') {
        const occ = this.getUnitAt(t.gx, t.gz);
        if (occ && occ.team !== u.team) this.validTargetKeys.add(tileKey(t.gx, t.gz));
      } else if (sk.targetType === 'ally') {
        const occ = this.getUnitAt(t.gx, t.gz);
        if (occ && occ.team === u.team) this.validTargetKeys.add(tileKey(t.gx, t.gz));
      } else {
        this.validTargetKeys.add(tileKey(t.gx, t.gz));
      }
    }

    const aoeKeys: string[] = [];
    let lineDirection: number | undefined;
    if (this.hoveredTile && this.validTargetKeys.has(tileKey(this.hoveredTile.gx, this.hoveredTile.gz))) {
      for (const a of this.grid.getSkillAoe({ gx: u.gx, gz: u.gz }, this.hoveredTile, sk.shape, sk.aoeSize)) {
        if (sk.shape === 'line' && lineDirection === undefined) {
          if (a.gx !== u.gx) lineDirection = a.gx > u.gx ? 0 : 2;
          else lineDirection = a.gz > u.gz ? 1 : 3;
        }
        aoeKeys.push(tileKey(a.gx, a.gz));
      }
    }

    this.grid.setHighlights({
      move: [],
      range: inRange.map((t) => tileKey(t.gx, t.gz)),
      aoe: aoeKeys,
      lineDirection,
      hazard: hazardKeys,
      active: activeKey,
      hover: this.hoveredTile ? tileKey(this.hoveredTile.gx, this.hoveredTile.gz) : null,
    });
  }

  private buildForecast(): TacticsForecast | null {
    const u = this.currentUnit;
    const tile = this.hoveredTile;
    if (!u || !tile || this.phase !== 'player_turn') return null;

    const sk = this.getActiveSkill();
    if (!sk) {
      const warden = this.chargingWarden;
      const locked = warden && this.hazards.find(zone => zone.ownerUid === warden.uid
        && zone.tiles.some(t => t.gx === tile.gx && t.gz === tile.gz));
      const warning = locked ? [`守卫下次行动落剑 · ${locked.damage} 点伤害，移出斜纹格可避开。`] : [];
      const occ = this.getUnitAt(tile.gx, tile.gz);
      if (occ) {
        return {
          title: `${occ.name} (${occ.team === 'player' ? '我方' : '敌方'})`,
          lines: [
            ...warning,
            `HP ${Math.ceil(occ.hp)}/${occ.maxHp}${occ.shield > 0 ? ` (+${Math.ceil(occ.shield)}盾)` : ''}`,
            occ.team === 'enemy' ? `韧性 ${Math.ceil(occ.stagger)}/${occ.maxStagger}${occ.broken ? ' [BREAK]' : ''}` : `ATK ${Math.round(occ.atk)} · MOV ${occ.move}`,
          ],
          accent: locked || occ.team === 'enemy' ? 'warn' : 'normal',
        };
      }
      const trap = this.getTrapAt(tile.gx, tile.gz);
      if (trap) {
        const trapMeta =
          trap.kind === 'lava'
            ? { title: '🔥 熔岩裂隙（地形机关）', line: '踏入或被击退撞入：38 灼烧伤害 + 18 削韧！', accent: 'warn' as const }
            : trap.kind === 'frost_rune'
              ? { title: '❄ 寒霜符阵（地形机关）', line: '踏入或被击退撞入：推迟行动条 -35 CT + 2 回合易伤！', accent: 'crit' as const }
              : { title: '✦ 星辉充能阵（我方增益）', line: trap.used ? '星辉能量已耗尽。' : '我方踏入：立即回复 +1 SP 与 +20 护盾！', accent: 'heal' as const };
        return { title: trapMeta.title, lines: [...warning, trapMeta.line], accent: locked ? 'warn' : trapMeta.accent };
      }
      if (locked) return { title: '守卫重击 · 斜纹格', lines: warning, accent: 'warn' };
      if (this.reachablePaths.has(tileKey(tile.gx, tile.gz))) {
        const danger = this.getHazardKeys().has(tileKey(tile.gx, tile.gz));
        return {
          title: danger ? '危险落点 · 敌方轰炸' : this.previewInput === 'keyboard' ? 'Enter 移动至此' : this.previewInput === 'touch' ? '移动落点' : '点击蓝格移动至此',
          lines: [danger ? '下回合 Boss 行动时该格将引爆！' : this.previewInput === 'touch' ? '移至此格后仍可施放技能或撤销移动' : '移动后仍可释放技能，施法前可随时 [Z] 撤销移动'],
          accent: danger ? 'warn' : 'normal',
        };
      }
      return null;
    }
    const key = tileKey(tile.gx, tile.gz);
    if (sk.spCost > this.sp) return null;
    if (!this.validTargetKeys.has(key)) {
      const distance = manhattan(u, tile);
      const outside = distance < sk.minRange || distance > sk.maxRange;
      const reason = sk.targetType === 'enemy' ? '请选择敌方单位' : sk.targetType === 'ally' ? '请选择我方单位' : '请选择可用地格';
      return { title: outside ? '超出射程' : reason, lines: [`距离 ${distance} 格 · 射程 ${sk.minRange}–${sk.maxRange} 格`], accent: 'warn' };
    }

    const aoe = this.grid.getSkillAoe(u, tile, sk.shape, sk.aoeSize);
    const victims = this.skillTargets(u, sk, aoe);
    const hint = this.previewInput === 'keyboard' ? ' · Enter 施放' : '';
    if (sk.isHeal) {
      const recovery = victims.reduce((sum, target) => sum + Math.min(sk.power, target.maxHp - target.hp), 0);
      const lines = [
        sk.power > 0 ? `合计回复 ${recovery} HP` : '',
        sk.applyShield ? `每人获得 ${sk.applyShield} 护盾` : '',
        victims.map(target => target.name).join('、'),
      ].filter(Boolean);
      return { title: `覆盖 ${victims.length} 名队友${hint}`, lines, accent: 'heal' };
    }
    if (!victims.length) {
      return { title: `命中 0 名敌人${hint}`, lines: ['范围内没有敌人'], accent: 'normal' };
    }

    const lines: string[] = [];
    let hasSpecial = false;
    for (const v of victims.slice(0, 2)) {
      // Shadowstep resolves from behind the victim if the destination is free.
      let origin: GridCoord = u;
      if (sk.teleportBehind) {
        const behind = { gx: v.gx - v.facingGx, gz: v.gz - v.facingGz };
        if (this.isFreeTile(behind.gx, behind.gz)) origin = behind;
      }
      const guaranteedCrit = !!sk.backstabCrit && (!!sk.teleportBehind || this.isBackstab(origin, v));
      const low = this.estimateDamage(u, v, sk, guaranteedCrit || u.critChance >= 100, origin);
      const high = u.critChance > 0 ? this.estimateDamage(u, v, sk, true, origin) : low;
      const hpLoss = (damage: number) => Math.min(v.hp, Math.max(0, damage - v.shield));
      const loHp = hpLoss(low), hiHp = hpLoss(high);
      const tags: string[] = [];
      if (v.shield > 0) tags.push('护盾优先吸收');
      if (guaranteedCrit) tags.push('背刺必暴');
      if (loHp < v.hp) {
        if (sk.canFlank && this.findFlankAlly(u, v)) tags.push('可夹击');
        if (sk.knockback && this.willKnockbackCollide(u, v, sk.knockback)) tags.push('可触发碰撞');
        if (v.stagger <= sk.staggerDmg && !v.broken) tags.push('可破防');
      }
      if (tags.length) hasSpecial = true;
      const amount = hiHp === loHp ? loHp : `${loHp}–${hiHp}`;
      lines.push(`${v.name} · 主击 −${amount} HP${tags.length ? ' · ' + tags.join('、') : ''}`);
    }
    if (victims.length > 2) lines.push(victims.slice(2).map(unit => unit.name).join('、'));
    return { title: `命中 ${victims.length} 名敌人${hint}`, lines, accent: hasSpecial ? 'crit' : 'normal' };
  }

  private skillTargets(caster: TacticsUnit, sk: TacticsSkillDef, tiles: GridCoord[]): TacticsUnit[] {
    return tiles.map(tile => this.getUnitAt(tile.gx, tile.gz))
      .filter((v): v is TacticsUnit => !!v && !v.dead && (sk.isHeal ? v.team === caster.team : v.team !== caster.team));
  }

  private executeSkill(caster: TacticsUnit, sk: TacticsSkillDef, targetTile: GridCoord, onComplete: () => void): void {
    this.phase = 'animating';
    const boltTarget = sk.vfx === 'arcane_bolt' ? this.getUnitAt(targetTile.gx, targetTile.gz) : null;
    if (caster.team === 'player') {
      if (sk.spCost > 0) this.sp = Math.max(0, this.sp - sk.spCost);
      else if (sk.vfx !== 'arcane_bolt') this.sp = Math.min(this.maxSp, this.sp + 1);
    }

    // Face target
    this.faceTowards(caster, targetTile.gx, targetTile.gz);

    // Shadowstep: teleport directly behind enemy before striking!
    if (sk.teleportBehind) {
      const enemy = this.getUnitAt(targetTile.gx, targetTile.gz);
      if (enemy) {
        const behindX = enemy.gx - enemy.facingGx;
        const behindZ = enemy.gz - enemy.facingGz;
        if (this.isFreeTile(behindX, behindZ)) {
          caster.gx = behindX;
          caster.gz = behindZ;
          this.grid.gridToWorld(caster.gx, caster.gz, caster.visual.root.position);
          this.faceTowards(caster, enemy.gx, enemy.gz);
          this.deps.onFloatText('影步绕背!', caster.visual.root.position.clone().setY(2.2), 'crit');
        }
      }
    }

    caster.visual.anim?.pose('attack', Math.floor(Math.random() * 10000));
    const isSpellcaster = caster.blueprintId === 'lyra' || caster.blueprintId === 'caster';
    const isThrust = sk.id === 'ash_thunder';
    caster.visual.hdGlb?.playPose(isThrust ? 'thrust' : isSpellcaster ? 'cast' : 'attack', true);
    const aoeTiles = this.grid.getSkillAoe({ gx: caster.gx, gz: caster.gz }, targetTile, sk.shape, sk.aoeSize);
    const castWorldPos = this.grid.gridToWorld(targetTile.gx, targetTile.gz);
    this.actionFocusPos.copy(castWorldPos);
    this.actionFocusTimer = sk.spCost >= 2 ? 0.95 : 0.55;
    if (sk.spCost >= 2) this.deps.onZoomPunch?.(-4.2, 0.65);
    const casterWorldPos = this.grid.gridToWorld(caster.gx, caster.gz);
    const dir = castWorldPos.clone().sub(casterWorldPos).setY(0);
    if (dir.lengthSq() < 0.001) dir.set(0, 0, caster.facingGz || -1);
    else dir.normalize();

    const applyEffects = (tiles = aoeTiles, lastImpact = true) => {
      const targets = this.skillTargets(caster, sk, tiles);

      let flankAlly: TacticsUnit | null = null;
      let flankTarget: TacticsUnit | null = null;

      for (const target of targets) {
        if (sk.isHeal) {
          if (sk.power > 0) {
            target.hp = Math.min(target.maxHp, target.hp + sk.power);
            this.deps.onFloatText(`+${sk.power} HP`, target.visual.root.position.clone().setY(2.1), 'info');
          }
          if (sk.applyShield) {
            target.shield += sk.applyShield;
            this.deps.onFloatText(`+${sk.applyShield} 护盾`, target.visual.root.position.clone().setY(2.5), 'info');
          }
          continue;
        }

        const isBack = sk.teleportBehind || this.isBackstab(caster, target);
        const crit = (isBack && !!sk.backstabCrit) || Math.random() * 100 < caster.critChance;
        const dmg = this.estimateDamage(caster, target, sk, crit);
        const label = isBack && sk.backstabCrit ? '背刺必暴 ' : '';
        const hitFrom = isThrust || sk.vfx === 'slash' || sk.vfx === 'frost_burst' || sk.vfx === 'arcane_bolt'
          ? caster.visual.root.getWorldPosition(new THREE.Vector3()) : undefined;
        this.applyDamage(target, dmg, sk.staggerDmg, crit, label, hitFrom);
        if (caster.team === 'player' && sk.id !== LINK_BURST_SKILL.id) {
          this.addLinkGauge(isBack && sk.backstabCrit ? 20 : 10);
        }

        if (sk.applyVuln && !target.dead) {
          target.vulnTurns = Math.max(target.vulnTurns, sk.applyVuln);
          this.deps.onFloatText('易伤!', target.visual.root.position.clone().setY(2.55), 'info');
        }
        if (sk.delayCt && !target.dead) {
          target.ct = Math.max(0, target.ct - sk.delayCt);
          this.deps.onFloatText('行动推迟!', target.visual.root.position.clone().setY(2.75), 'info');
        }
        if (sk.knockback && !target.dead) {
          this.applyKnockback(caster, target, sk.knockback);
        }
        if (sk.pullToCenter && !target.dead && (target.gx !== targetTile.gx || target.gz !== targetTile.gz)) {
          this.pullUnitToward(target, targetTile);
        }
        if (sk.canFlank && !target.dead && !flankAlly) {
          const ally = this.findFlankAlly(caster, target);
          if (ally) {
            flankAlly = ally;
            flankTarget = target;
          }
        }
      }

      if (!lastImpact) return;

      // Flanking Follow-up Attack (夹击追击!)
      if (flankAlly && flankTarget && !flankTarget.dead) {
        const ally = flankAlly;
        const victim = flankTarget;
        this.scheduleAfter(0.32, () => {
          if (victim.dead || ally.dead) {
            onComplete();
            return;
          }
          this.faceTowards(ally, victim.gx, victim.gz);
          ally.visual.anim?.pose('attack', Math.floor(Math.random() * 10000));
          ally.visual.hdGlb?.playPose('attack', true);
          this.scheduleAfter(TACTICS_MELEE_CONTACT_SECONDS, () => {
            const fDir = victim.visual.root.position.clone().sub(ally.visual.root.position).setY(0).normalize();
            this.deps.combatVfx.triggerSlash(
              ally.visual.root.position, fDir, this.deps.camera, 3, victim.visual.root.position, ally.slashPalette, ally.visual.hdGlb?.sockets,
            );
            const fDmg = Math.round(ally.atk * 0.72 * (victim.broken ? 1.8 : 1.0));
            this.applyDamage(victim, fDmg, 18, true, `夹击(${ally.name}) `, ally.visual.root.getWorldPosition(new THREE.Vector3()));
            if (ally.team === 'player') this.addLinkGauge(30);
            this.scheduleAfter(0.42, onComplete);
          });
        });
      } else {
        this.scheduleAfter(0.45, onComplete);
      }
    };

    const aoeWorldPositions = aoeTiles.map((t) => this.grid.gridToWorld(t.gx, t.gz));
    const hitTilePositions = this.skillTargets(caster, sk, aoeTiles).map(t => this.grid.gridToWorld(t.gx, t.gz));

    if (isThrust) {
      const first = aoeTiles[0];
      if (first) this.faceTowards(caster, first.gx, first.gz);
      this.deps.audio.playCharge();
      this.scheduleAfter(TACTICS_THRUST_RELEASE_SECONDS, () => {
        const socket = caster.visual.hdGlb?.sockets.weaponTip;
        const start = socket ? this.deps.combatVfx.group.worldToLocal(socket.getWorldPosition(new THREE.Vector3()))
          : casterWorldPos.clone().add(new THREE.Vector3(0, 1, 0));
        const advance = (index: number, from: THREE.Vector3) => {
          const tile = aoeTiles[index];
          if (!tile) { applyEffects([]); return; }
          const to = aoeWorldPositions[index].clone();
          to.y += .94;
          const last = index === aoeTiles.length - 1;
          const victim = this.getUnitAt(tile.gx, tile.gz);
          this.deps.combatVfx.triggerThrustSegment(from, to, !!victim && victim.team !== caster.team);
          applyEffects([tile], last);
          this.syncHud();
          if (!last) this.scheduleAfter(.075, () => advance(index + 1, to));
        };
        advance(0, start);
      });
      return;
    }

    const release = () => {
      switch (sk.vfx) {
        case 'slash':
        case 'frost_burst':
          if (sk.vfx === 'frost_burst') {
            this.deps.combatVfx.triggerFrostBurst(castWorldPos, dir, this.deps.camera, false, caster.visual.hdGlb?.sockets);
          } else {
            this.deps.combatVfx.triggerTacticsSlash(castWorldPos, dir, this.deps.camera, caster.slashPalette, sk.spCost > 0, caster.visual.hdGlb?.sockets);
          }
          applyEffects();
          break;
        case 'frost_exec':
          this.deps.combatVfx.triggerFrostBurst(castWorldPos, dir, this.deps.camera, true, caster.visual.hdGlb?.sockets);
          this.scheduleAfter(0.45, applyEffects);
          break;
        case 'lightning':
          this.deps.combatVfx.triggerTileLightningLine(aoeWorldPositions.length ? aoeWorldPositions : [castWorldPos], applyEffects);
          break;
        case 'chain_lightning':
          this.deps.combatVfx.triggerTileChainLightning(hitTilePositions.length ? hitTilePositions : aoeWorldPositions.slice(0, 4), applyEffects);
          break;
        case 'fire_tornado':
          this.deps.combatVfx.triggerTacticsTornado(castWorldPos, applyEffects);
          break;
        case 'flame_pillar':
          this.deps.combatVfx.triggerTileFlamePillars(aoeWorldPositions.length ? aoeWorldPositions : [castWorldPos], applyEffects);
          break;
        case 'quake_pillars': {
          const ringPositions = aoeWorldPositions.filter((p) => p.distanceToSquared(casterWorldPos) > 0.25);
          this.deps.combatVfx.spawnGroundSlamBurst(casterWorldPos, 1.15);
          this.deps.combatVfx.triggerTileFlamePillars(ringPositions.length ? ringPositions : [casterWorldPos], applyEffects);
          break;
        }
        case 'meteor':
          this.deps.combatVfx.triggerStarfallMeteor(castWorldPos, applyEffects);
          break;
        case 'slam':
          this.deps.combatVfx.spawnGroundSlamBurst(castWorldPos, 1.05);
          applyEffects();
          break;
        case 'arcane_bolt': {
          if (!boltTarget || caster.dead || this.getUnitAt(targetTile.gx, targetTile.gz) !== boltTarget) {
            onComplete();
            break;
          }
          const vfx = this.deps.combatVfx;
          const casterRoot = caster.visual.root;
          const victimRoot = boltTarget.visual.root;
          const socket = caster.visual.hdGlb?.sockets.cast;
          const head = boltTarget.visual.hdGlb?.sockets.head;
          const origin = socket ? socket.getWorldPosition(new THREE.Vector3()) : casterRoot.localToWorld(new THREE.Vector3(0, 1.2, 0));
          const impact = head
            ? victimRoot.getWorldPosition(new THREE.Vector3()).lerp(head.getWorldPosition(new THREE.Vector3()), .76)
            : victimRoot.localToWorld(new THREE.Vector3(0, 1.1, 0));
          vfx.triggerTacticsBolt(vfx.group.worldToLocal(origin), vfx.group.worldToLocal(impact), sk.accentColor ?? '#7be0ff', () => {
            if (!this.active || this.phase !== 'animating' || this.currentUnit !== caster) return false;
            if (caster.dead || this.getUnitAt(targetTile.gx, targetTile.gz) !== boltTarget) {
              onComplete();
              return false;
            }
            if (caster.team === 'player' && sk.spCost === 0) this.sp = Math.min(this.maxSp, this.sp + 1);
            applyEffects();
            this.syncHud();
            return true;
          });
          break;
        }
        case 'heal':
          this.deps.combatVfx.triggerHealAura(hitTilePositions.length ? hitTilePositions : [castWorldPos], false);
          applyEffects();
          break;
        case 'shield':
          this.deps.combatVfx.triggerHealAura(hitTilePositions.length ? hitTilePositions : [casterWorldPos], true);
          applyEffects();
          break;
        default:
          this.deps.combatVfx.triggerParry(castWorldPos);
          applyEffects();
          break;
      }
    };
    if (isSpellcaster) {
      this.scheduleAfter(TACTICS_CAST_RELEASE_SECONDS, release);
    } else if (sk.vfx === 'slash' || sk.vfx === 'frost_burst' || sk.vfx === 'slam') {
      this.scheduleAfter(TACTICS_MELEE_CONTACT_SECONDS, release);
    } else {
      release();
    }
  }

  private hasAdjacentBram(unit: TacticsUnit): boolean {
    if (unit.team !== 'player') return false;
    return this.units.some((u) => !u.dead && u.blueprintId === 'bram' && u.uid !== unit.uid && manhattan(u, unit) === 1);
  }

  private applyBlessingsToHero(unit: TacticsUnit): void {
    const meal = this.deps.progress.data.activeMealBuff;
    if (meal) {
      if (meal.atkPct) unit.atk = Math.round(unit.atk * (1 + meal.atkPct / 100));
      if (meal.hpBonus) {
        unit.maxHp += meal.hpBonus;
        unit.hp += meal.hpBonus;
      }
      if (meal.moveBonus) unit.move += meal.moveBonus;
    }
    if (this.blessings.has('thunder_haste')) {
      unit.move += 1;
      unit.spd += 12;
    }
    if (this.blessings.has('flame_atk_up')) {
      unit.atk = Math.round(unit.atk * 1.22);
      unit.critChance = Math.min(95, unit.critChance + 15);
    }
    if (this.blessings.has('guard_fortress')) {
      unit.shield += 65;
    }
    if (this.blessings.has('star_meteor_cd')) {
      for (const sk of unit.skills) {
        if (sk.spCost >= 3) sk.spCost = 2;
      }
    }
  }

  private estimateDamage(attacker: TacticsUnit, defender: TacticsUnit, sk: TacticsSkillDef, crit: boolean, origin: GridCoord = attacker): number {
    let mult = sk.power;
    if (this.rainOnBoard && (sk.vfx === 'lightning' || sk.vfx === 'chain_lightning' || sk.id === 'silas_exec')) mult *= 1.15;
    if (crit) mult *= this.blessings.has('flame_crit_burn') && attacker.team === 'player' ? 1.85 : 1.45;
    if (defender.broken) mult *= 1.8;
    if (defender.vulnTurns > 0) mult *= 1.35;
    if (attacker.team === 'player' && this.blessings.has('frost_vuln_amp') && (defender.broken || defender.vulnTurns > 0)) {
      mult *= 1.3;
    }
    if (attacker.team === 'player' && this.blessings.has('frost_backstab') && this.isBackstab(origin, defender)) {
      mult *= 1.5;
    }
    if (sk.id === 'silas_exec' && (defender.broken || defender.vulnTurns > 0)) mult *= 1.3;
    const bramGuard = this.hasAdjacentBram(defender) ? 0.15 : 0;
    const effectiveReduce = Math.min(0.65, defender.dmgReduce + bramGuard);
    const raw = attacker.atk * mult * (1 - effectiveReduce);
    return Math.max(1, Math.round(raw));
  }

  private applyDamage(target: TacticsUnit, amount: number, staggerDmg: number, isCrit: boolean, prefix = '', hitFrom?: THREE.Vector3): void {
    if (target.dead) return;
    let rem = amount;
    if (target.shield > 0) {
      const absorbed = Math.min(target.shield, rem);
      target.shield -= absorbed;
      rem -= absorbed;
    }
    target.hp = Math.max(0, target.hp - rem);
    target.hitFlash = 0.25;
    if (target.hp > 0 && rem > 0) {
      const actor = target.visual.hdGlb;
      if (actor) {
        actor.flashUniform.value = 1;
        actor.playPose('react', true, hitFrom);
      }
    }

    if (target.team === 'player') {
      this.hitsTaken++;
      this.comboCounter = 0;
    } else {
      this.comboCounter++;
      if (this.comboCounter > this.maxCombo) this.maxCombo = this.comboCounter;
      if (isCrit && this.blessings.has('flame_crit_burn') && target.hp > 0) {
        target.vulnTurns = Math.max(target.vulnTurns, 2);
      }
      if (this.blessings.has('frost_backstab') && this.currentUnit && this.isBackstab(this.currentUnit, target) && target.hp > 0) {
        target.ct = Math.max(0, target.ct - 35);
      }
    }

    if (target.team === 'enemy' && !target.broken && staggerDmg > 0 && target.hp > 0) {
      target.stagger = Math.max(0, target.stagger - staggerDmg);
      if (target.stagger <= 0) {
        target.broken = true;
        target.ct = Math.max(0, target.ct - 45);
        this.deps.onZoomPunch?.(-3.6, 0.5);
        this.deps.combatVfx.triggerDramaticBurst(target.visual.root.position, 0, true);
        this.deps.onFloatText('BREAK! 破防 1.8x', target.visual.root.position.clone().setY(2.85), 'crit');
        this.addLinkGauge(25);
        if (this.currentUnit?.blueprintId === 'ash') {
          this.sp = Math.min(this.maxSp, this.sp + 1);
          this.deps.onFloatText('星辉剑意 +1 SP', this.currentUnit.visual.root.position.clone().setY(2.35), 'info');
        }
        if (this.blessings.has('thunder_break_sp')) {
          this.sp = Math.min(this.maxSp, this.sp + 2);
          for (const h of this.units) {
            if (!h.dead && h.team === 'player') h.ct += 25;
          }
          this.deps.onFloatText('碎星过载 +2SP 全队加速!', target.visual.root.position.clone().setY(3.3), 'crit');
        }
      }
    }

    this.deps.onFloatText(
      `${prefix}-${amount}${isCrit ? '!' : ''}`,
      target.visual.root.position.clone().setY(target.isBoss ? 3.2 : 2.0),
      target.team === 'player' ? 'hurt' : isCrit ? 'crit' : 'normal',
    );

    if (target.hp <= 0) {
      target.dead = true;
      if (this.hazards.some(zone => zone.ownerUid === target.uid)) {
        this.hazards = this.hazards.filter(zone => zone.ownerUid !== target.uid);
        if (target === this.chargingWarden) this.clearWardenCharge(true);
        this.recomputeHighlights();
        this.syncHud();
      }
      target.visual.root.visible = false;
      this.deps.combatVfx.triggerDramaticBurst(target.visual.root.position, 1, target.isBoss);
      if (target.team === 'enemy' && this.blessings.has('guard_kill_heal') && this.currentUnit?.team === 'player') {
        this.currentUnit.hp = Math.min(this.currentUnit.maxHp, this.currentUnit.hp + 35);
        this.currentUnit.shield += 30;
        this.deps.onFloatText('凯旋饮血 +35HP +30盾', this.currentUnit.visual.root.position.clone().setY(2.4), 'info');
      }
    }
  }

  private isBackstab(attacker: GridCoord, defender: TacticsUnit): boolean {
    const dx = Math.sign(defender.gx - attacker.gx);
    const dz = Math.sign(defender.gz - attacker.gz);
    // Striking in the same direction defender is facing = attacking their back!
    return dx === defender.facingGx && dz === defender.facingGz && (dx !== 0 || dz !== 0);
  }

  private findFlankAlly(attacker: TacticsUnit, defender: TacticsUnit): TacticsUnit | null {
    const dx = Math.sign(defender.gx - attacker.gx);
    const dz = Math.sign(defender.gz - attacker.gz);
    const oppX = defender.gx + dx;
    const oppZ = defender.gz + dz;
    const ally = this.getUnitAt(oppX, oppZ);
    if (ally && ally.team === attacker.team && ally.uid !== attacker.uid && !ally.dead) {
      return ally;
    }
    return null;
  }

  private willKnockbackCollide(attacker: TacticsUnit, target: TacticsUnit, dist: number): boolean {
    const dx = Math.sign(target.gx - attacker.gx);
    const dz = Math.sign(target.gz - attacker.gz);
    if (dx === 0 && dz === 0) return false;
    const boosted = attacker.team === 'player' && this.blessings.has('flame_knockback');
    let from: GridCoord = target;
    for (let i = 0; i < dist + (boosted ? 1 : 0); i++) {
      const to = { gx: from.gx + dx, gz: from.gz + dz };
      if (this.grid.crossesDeepWater(from, to) || this.escortAt(to.gx, to.gz)) return false;
      if (!this.grid.isWalkable(to.gx, to.gz) || this.getUnitAt(to.gx, to.gz)) return true;
      from = to;
    }
    return false;
  }

  private applyKnockback(attacker: TacticsUnit, target: TacticsUnit, dist: number): void {
    const dx = Math.sign(target.gx - attacker.gx);
    const dz = Math.sign(target.gz - attacker.gz);
    if (dx === 0 && dz === 0) return;
    const boosted = attacker.team === 'player' && this.blessings.has('flame_knockback');
    const totalDist = dist + (boosted ? 1 : 0);

    for (let i = 0; i < totalDist; i++) {
      const nx = target.gx + dx;
      const nz = target.gz + dz;
      if (this.grid.crossesDeepWater(target, { gx: nx, gz: nz }) || this.escortAt(nx, nz)) break;
      const blocker = this.getUnitAt(nx, nz);
      if (!this.grid.isWalkable(nx, nz) || blocker) {
        this.deps.combatVfx.spawnGroundSlamBurst(target.visual.root.position, boosted ? 1.15 : 0.85);
        this.applyDamage(target, boosted ? 90 : 45, boosted ? 60 : 40, true, this.grid.isPillar(nx, nz) ? '撞柱重创! ' : '撞击重创! ');
        if (attacker.team === 'player') this.addLinkGauge(25);
        if (blocker && !blocker.dead) {
          this.applyDamage(blocker, boosted ? 55 : 32, boosted ? 35 : 25, true, '连锁碰撞! ');
        }
        break;
      }
      target.gx = nx;
      target.gz = nz;
      this.grid.gridToWorld(nx, nz, target.visual.root.position);
      this.triggerTileTrap(target);
      if (target.dead) break;
    }
  }

  private pullUnitToward(target: TacticsUnit, center: GridCoord): void {
    const dx = Math.sign(center.gx - target.gx);
    const dz = Math.sign(center.gz - target.gz);
    const nx = target.gx + dx;
    const nz = target.gz + dz;
    if (!this.grid.crossesDeepWater(target, { gx: nx, gz: nz }) && this.isFreeTile(nx, nz)) {
      target.gx = nx;
      target.gz = nz;
      this.grid.gridToWorld(nx, nz, target.visual.root.position);
      this.triggerTileTrap(target);
    }
  }

  private faceTowards(unit: TacticsUnit, tx: number, tz: number): void {
    const dx = tx - unit.gx;
    const dz = tz - unit.gz;
    if (dx === 0 && dz === 0) return;
    if (Math.abs(dx) >= Math.abs(dz)) {
      unit.facingGx = Math.sign(dx);
      unit.facingGz = 0;
    } else {
      unit.facingGx = 0;
      unit.facingGz = Math.sign(dz);
    }
    unit.visual.root.rotation.y = Math.atan2(-unit.facingGx, -unit.facingGz);
  }

  /** Walk distance to any empty firing position, even around a bend in the river. */
  private distancesToAttack(target: GridCoord, skill: TacticsSkillDef, blocked: Set<string>): Map<string, number> {
    const queue = this.grid.getTilesInRange(target, skill.minRange, skill.maxRange)
      .filter(cell => !blocked.has(tileKey(cell.gx, cell.gz)));
    const distance = new Map(queue.map(cell => [tileKey(cell.gx, cell.gz), 0]));
    for (let i = 0; i < queue.length; i++) {
      const current = queue[i];
      const steps = distance.get(tileKey(current.gx, current.gz))!;
      for (const next of this.grid.getTilesInRange(current, 1, 1)) {
        const key = tileKey(next.gx, next.gz);
        if (blocked.has(key) || distance.has(key)) continue;
        distance.set(key, steps + 1);
        queue.push(next);
      }
    }
    return distance;
  }

  /** Enemy & Boss AI turn execution. */
  private runEnemyTurn(enemy: TacticsUnit): void {
    const heroes = this.units.filter((u) => !u.dead && u.team === 'player');
    if (heroes.length === 0) {
      this.checkVictoryOrDefeat();
      return;
    }

    const sk = enemy.skills[0];
    const nearest = heroes.reduce((best, hero) => manhattan(enemy, hero) < manhattan(enemy, best) ? hero : best);
    const targets = this.grid.isBorderCrossing ? heroes : [nearest];
    const blocked = this.getBlockedKeys(enemy.uid);
    const danger = this.getHazardKeys();
    const origin = { gx: enemy.gx, gz: enemy.gz };
    const reachable = this.grid.getReachable(origin, enemy.move, blocked);
    const paths = [[origin], ...reachable.values()];
    let bestHero = nearest;
    let bestPath = paths[0];
    let bestScore = -Infinity;
    for (const hero of targets) {
      const approach = this.grid.isBorderCrossing ? this.distancesToAttack(hero, sk, blocked) : null;
      for (const path of paths) {
        const end = path[path.length - 1];
        const key = tileKey(end.gx, end.gz);
        const d = manhattan(end, hero);
        const inRange = d >= sk.minRange && d <= sk.maxRange;
        const steps = approach ? approach.get(key) ?? Infinity : d;
        let score = inRange ? 100 - Math.abs(d - sk.maxRange) * 5 : 40 - steps * 8;
        if (danger.has(key)) score -= 50;
        if (score > bestScore) {
          bestScore = score;
          bestHero = hero;
          bestPath = path;
        }
      }
    }

    const afterMove = () => {
      const d = manhattan(enemy, bestHero);
      const finishEnemy = () => {
        // Bosses lock a telegraphed Hazard Zone on heroes' tiles for next turn!
        if (enemy.isBoss && !enemy.dead) {
          const aliveHeroes = this.units.filter((u) => !u.dead && u.team === 'player');
          if (aliveHeroes.length > 0) {
            const anchor = aliveHeroes[Math.floor(Math.random() * aliveHeroes.length)];
            const tiles = this.grid.getSkillAoe(anchor, anchor, 'cross', 1);
            this.hazards.push({
              id: `hz_${Date.now()}`,
              ownerUid: enemy.uid,
              tiles,
              damage: Math.round(enemy.atk * 1.35),
              staggerDmg: 0,
              label: `${enemy.name} 星核轰炸预告`,
            });
            const bridgeWarden = this.grid.isBorderCrossing && enemy.blueprintId === 'boss_warden';
            if (bridgeWarden) {
              this.chargingWarden = enemy;
              this.faceTowards(enemy, anchor.gx, anchor.gz);
              this.grid.setWardenTargets(tiles);
              enemy.visual.hdGlb?.playPose('charge', true);
              this.syncHud();
            }
            this.deps.onFloatText(bridgeWarden ? '重击锁定！' : '锁定红格轰炸!', enemy.visual.root.position.clone().setY(3.4), 'hurt');
            this.deps.audio.playCharge();
          }
        }
        this.recomputeHighlights();
        this.scheduleAfter(0.35, () => this.advanceToNextTurn());
      };

      if (d >= sk.minRange && d <= sk.maxRange) {
        this.executeSkill(enemy, sk, { gx: bestHero.gx, gz: bestHero.gz }, finishEnemy);
      } else {
        this.faceTowards(enemy, bestHero.gx, bestHero.gz);
        finishEnemy();
      }
    };

    // A pursuer already next to an unguarded refugee keeps the interception.
    if (this.escort && manhattan(enemy, ESCORT_ROUTE[this.escort.step]) === 1 && this.readEscortBoard().threatened) {
      afterMove();
    } else if (bestPath.length > 1) {
      this.startWalk(enemy, bestPath, afterMove);
    } else {
      afterMove();
    }
  }

  private startWalk(unit: TacticsUnit, path: GridCoord[], onDone: () => void): void {
    this.phase = 'animating';
    this.recomputeHighlights();
    this.syncHud();
    this.walkAnim = { unit, path, segIdx: 0, segT: 0, onDone };
  }

  private buildHeroHpMap(): Record<string, number> {
    const map: Record<string, number> = {};
    for (const u of this.units) {
      if (u.team === 'player') map[u.blueprintId] = Math.max(0, Math.round(u.hp));
    }
    return map;
  }

  private readEscortBoard(destination?: GridCoord) {
    const step = this.escort!.step;
    const pos = ESCORT_ROUTE[step];
    const next = ESCORT_ROUTE[step + 1];
    let guarded = false;
    let enemyAdjacent = false;
    let blocker: TacticsUnit | null = null;
    for (const unit of this.units) {
      if (unit.dead) continue;
      const tile = destination && unit === this.currentUnit ? destination : unit;
      const distance = manhattan(tile, pos);
      if (unit.team === 'player' && distance <= 2) guarded = true;
      if (unit.team === 'enemy' && distance === 1) enemyAdjacent = true;
      if (next && tile.gx === next.gx && tile.gz === next.gz) blocker = unit;
    }
    return { pos, next, guarded, blocker, threatened: enemyAdjacent && !guarded };
  }

  private escortObjective(): EscortObjective | null {
    const escort = this.escort;
    if (!escort) return null;
    const tile = this.hoveredTile;
    const candidate = tile && this.phase === 'player_turn' && !this.hasMoved && !this.getActiveSkill()
      && this.reachablePaths.has(tileKey(tile.gx, tile.gz)) ? tile : undefined;
    const { guarded, blocker, threatened, next } = this.readEscortBoard(candidate);
    let cue: EscortCue | null = null;
    if (candidate && next) {
      cue = threatened ? 'danger' : blocker ? 'blocked' : guarded ? 'guarded' : 'clear';
    }
    this.grid.setEscortCue(cue, ESCORT_ROUTE[escort.step], next);
    escort.onCue?.(cue);
    const objective = {
      progress: `${escort.step}/${ESCORT_ROUTE.length - 1} · ${ESCORT_LANDMARKS[escort.step]}`,
      detail: `下轮前往${ESCORT_LANDMARKS[escort.step + 1]}，请留出脚印格。`,
      danger: threatened && !escort.moving,
      cue,
      control: '',
    };
    if (cue) {
      const guard = guarded ? '两格内有我方护卫' : '两格内无人护卫';
      const route = threatened ? (escort.warned ? '仍有敌人贴身，下轮会被俘' : '敌人贴身，下轮会被截住')
        : blocker ? `${blocker.name}挡住脚印，下轮等候` : '下轮可向前一步';
      objective.detail = `${guard}，${route}。`;
      objective.control = this.previewInput === 'touch' ? '再点此格移动' : this.previewInput === 'keyboard' ? '方向键选格 · Enter 移动' : '点击此格移动';
      return objective;
    }
    if (this.phase === 'player_turn' && !this.hasMoved && !this.getActiveSkill()) {
      objective.control = this.previewInput === 'touch' ? '单指选格 · 双指横拖转视角' : '指向蓝格预览 · 方向键选格';
    }
    if (escort.moving) objective.detail = `米娅正走向${ESCORT_LANDMARKS[escort.step]}。`;
    else if (threatened) objective.detail = escort.warned
      ? '即将被俘！本轮内靠近米娅两格，或击退贴身敌人。'
      : '敌人贴身，派人到米娅两格内护卫。';
    else if (blocker) objective.detail = blocker.team === 'player'
      ? `请让${blocker.name}离开${ESCORT_LANDMARKS[escort.step + 1]}的脚印格。`
      : `${blocker.name}挡住去路，先清出下一格。`;
    return objective;
  }

  /** Returns true when the selected unit must wait for a walk or the battle has ended. */
  private advanceEscort(onDone: () => void): boolean {
    const escort = this.escort!;
    const board = this.readEscortBoard();
    if (board.threatened) {
      if (escort.warned) {
        this.escortFailed = true;
        this.finishBattle(false);
        return true;
      }
      escort.warned = true;
      this.showBanner('米娅被截住了 · 本轮内解围', 1.8);
      return false;
    }
    escort.warned = false;
    const next = board.next;
    if (!next || board.blocker || !this.grid.isWalkable(next.gx, next.gz)) return false;
    this.phase = 'animating';
    escort.step++;
    escort.moving = true;
    escort.onPosition?.(next.gx, next.gz, true);
    this.recomputeHighlights();
    this.syncHud();
    this.scheduleAfter(ESCORT_STEP_SECONDS, () => {
      escort.moving = false;
      escort.onPosition?.(next.gx, next.gz, false);
      this.grid.setEscortRoute(ESCORT_ROUTE.slice(escort.step + 1));
      if (!this.checkVictoryOrDefeat()) onDone();
    });
    return true;
  }

  private clearWardenCharge(resetPose: boolean): void {
    const warden = this.chargingWarden;
    if (!warden) return;
    if (resetPose) warden.visual.hdGlb?.playPose('idle');
    this.chargingWarden = null;
    this.releasingWarden = false;
    this.grid.setWardenTargets([]);
  }

  private finishBattle(victory: boolean): void {
    if (this.chargingWarden) {
      this.hazards = this.hazards.filter(zone => zone.ownerUid !== this.chargingWarden!.uid);
      this.clearWardenCharge(true);
      this.grid.setHighlights({ hazard: this.getHazardKeys() });
    }
    this.phase = 'ended';
    this.escort?.onCue?.(null);
    this.waitCallback = null;
    this.hud.setVisible(false);
    if (this.deps.camera?.view?.enabled) this.deps.camera.clearViewOffset();
    this.deps.onBattleEnd(victory, { rounds: this.round, hitsTaken: this.hitsTaken, maxCombo: this.maxCombo, heroHpMap: this.buildHeroHpMap() });
  }

  private checkVictoryOrDefeat(): boolean {
    if (this.phase === 'ended') return true;
    if (!this.units.some(u => !u.dead && u.team === 'player')) {
      this.finishBattle(false);
      return true;
    }
    const victory = this.escort
      ? !this.escort.moving && this.escort.step === ESCORT_ROUTE.length - 1
      : !this.units.some(u => !u.dead && u.team === 'enemy');
    if (victory) {
      this.finishBattle(true);
      return true;
    }
    return false;
  }

  private showBanner(text: string, duration = 1.4): void {
    this.bannerText = text;
    this.bannerTimer = duration;
    this.syncHud();
  }

  private scheduleAfter(sec: number, fn: () => void): void {
    this.waitTimer = sec;
    this.waitCallback = fn;
  }

  private syncHud(): void {
    this.hud.renderState({
      active: this.active && this.phase !== 'ended',
      chapterTitle: this.chapterTitle,
      round: this.round,
      sp: this.sp,
      maxSp: this.maxSp,
      linkGauge: this.linkGauge,
      linkBurstMode: this.linkBurstMode,
      units: this.units,
      turnQueue: this.computeTurnQueue(8),
      currentUnit: this.currentUnit,
      isPlayerTurn: this.phase === 'player_turn',
      hasMoved: this.hasMoved,
      canUndoMove: this.hasMoved && !!this.moveOrigin,
      selectedSkillIdx: this.selectedSkillIdx,
      touchAction: this.touchChoice && this.previewInput === 'touch' && this.phase === 'player_turn' && !this.boardInputPaused
        ? this.getActiveSkill() ? '确认施放' : '确认移动'
        : null,
      forecast: this.buildForecast(),
      bannerText: this.bannerText,
      escort: this.escortObjective(),
      chargingWardenUid: this.chargingWarden?.uid ?? null,
      releasingWarden: this.releasingWarden,
    });
  }

  update(dt: number, t: number, paused: boolean): void {
    if (!this.active) return;

    if (paused && !this.boardInputPaused) {
      this.touchXs.clear();
      this.orbitGesture = false;
      if (this.phase === 'player_turn') {
        this.clearTargetPreview();
        this.recomputeHighlights();
        this.syncHud();
      }
    }
    this.boardInputPaused = paused;
    this.grid.updateVisuals(t);

    if (!paused) {
      if (this.actionFocusTimer > 0) {
        this.actionFocusTimer = Math.max(0, this.actionFocusTimer - dt);
      }
      if (this.bannerTimer > 0) {
        this.bannerTimer -= dt;
        if (this.bannerTimer <= 0) {
          this.bannerText = null;
          this.syncHud();
        }
      }

      const pending = this.walkAnim ? null : this.waitCallback;
      if (this.walkAnim) {
        const w = this.walkAnim;
        w.segT += dt * 4.8;
        const from = w.path[w.segIdx];
        const to = w.path[w.segIdx + 1];
        const a = this.grid.gridToWorld(from.gx, from.gz);
        const b = this.grid.gridToWorld(to.gx, to.gz);
        this.faceTowards(w.unit, to.gx, to.gz);
        w.unit.visual.anim?.pose('walk', 0, 1.25);

        if (w.segT >= 1) {
          w.unit.gx = to.gx;
          w.unit.gz = to.gz;
          w.unit.visual.root.position.copy(b);
          w.segIdx++;
          w.segT = 0;
          if (w.segIdx >= w.path.length - 1) {
            w.unit.visual.anim?.pose('idle');
            w.unit.visual.hdGlb?.playPose('idle');
            const landed = w.unit;
            const cb = w.onDone;
            this.walkAnim = null;
            this.triggerTileTrap(landed);
            if (!this.checkVictoryOrDefeat()) cb();
          }
        } else {
          w.unit.visual.root.position.lerpVectors(a, b, w.segT);
        }
      }

      for (const u of this.units) {
        if (u.dead) continue;
        if (u.hitFlash > 0) u.hitFlash = Math.max(0, u.hitFlash - dt);
        const moving = this.walkAnim?.unit === u;
        if (u.visual.hdGlb) {
          u.visual.hdGlb.flashUniform.value = u.hitFlash > 0 ? Math.min(1, u.hitFlash / 0.16) : 0;
          if (moving) u.visual.hdGlb.playPose('run');
          else if (u === this.chargingWarden && !this.releasingWarden && u.hitFlash === 0) u.visual.hdGlb.playPose('charge');
          u.visual.hdGlb.update(dt);
        } else {
          if (!moving && u.visual.anim?.finished) {
            u.visual.anim.pose('idle');
          }
          u.visual.rig?.update(t);
          u.visual.updateProcedural?.(t, moving, u.hitFlash);
        }
      }

      // The release samples the sockets of the drawing displayed on this tick.
      this.deps.combatVfx.advanceTacticsBolt(dt);
      if (pending && pending === this.waitCallback) {
        this.waitTimer -= dt;
        if (this.waitTimer <= Number.EPSILON) {
          this.waitCallback = null;
          pending();
        }
      }
    }

    this.hud.updateOverhead(this.units, this.currentUnit?.uid ?? null, this.deps.camera, this.deps.islandGroup.matrixWorld);
  }

  refreshVisuals(): void {
    if (!this.active) return;
    for (const u of this.units) {
      if (!u.dead) u.visual.refresh?.();
    }
  }

  private frameBoard(): void {
    if (!this.active || this.phase === 'ended') return;
    const hud = document.querySelector('.tactics-hud:not(.hidden)');
    const commands = hud?.querySelector('.order-panel')?.getBoundingClientRect();
    const header = hud?.querySelector('.tactics-top-bar')?.getBoundingClientRect();
    if (!commands?.height || !header) return;

    const { width, height, top, left } = this.deps.canvas.getBoundingClientRect();
    if (this.landscapeTouchView.matches) {
      // Project the board's enclosing circle once per layout, so every orbit angle fits
      // and looking at a different unit or opening a forecast leaves touch targets still.
      let radius = 0;
      for (let x = -GRID_HALF; x <= GRID_HALF; x++) {
        for (let z = -GRID_HALF; z <= GRID_HALF; z++) {
          if (this.grid.hasTile(x, z)) radius = Math.max(radius, Math.hypot(x, z) * TILE_SIZE);
        }
      }
      if (!radius) return;
      const camera = this.deps.camera.clone();
      camera.aspect = width / height;
      camera.clearViewOffset();
      const away = camera.getWorldDirection(new THREE.Vector3()).negate();
      if (Math.abs(away.y) < 1e-4) return;
      const center = this.grid.group.getWorldPosition(new THREE.Vector3());
      // CameraRig follows 0.9 world units above the focus, including after an orientation change.
      const focus = center.clone();
      focus.y += .9;
      const distance = (camera.position.y - focus.y) / away.y;
      camera.position.copy(focus).addScaledVector(away, distance);
      camera.updateMatrixWorld();
      const point = new THREE.Vector3();
      let upper = Infinity, lower = -Infinity, halfWidth = 0;
      for (let i = 0; i < 64; i++) {
        const angle = i * Math.PI / 32;
        point.set(Math.cos(angle) * radius, .06, Math.sin(angle) * radius).add(center).project(camera);
        const y = -point.y * height / 2;
        upper = Math.min(upper, y);
        lower = Math.max(lower, y);
        halfWidth = Math.max(halfWidth, Math.abs(point.x) * width / 2);
      }
      if (!(lower > upper) || halfWidth <= 0) return;
      // The distant row also needs room for the facing unit's name and health bars.
      const overhead = hud?.querySelector<HTMLElement>('.tac-unit-bar')?.offsetHeight || 26;
      const fieldTop = header.bottom - top + overhead + 13;
      const fieldBottom = commands.top - top - 5;
      const preview = hud?.querySelector<HTMLElement>('.order-preview');
      const measuredWidth = preview ? preview.getBoundingClientRect().width : 0;
      const panelWidth = measuredWidth > 0 ? measuredWidth : Math.min(228, Math.max(150, window.innerWidth * 0.24));
      const fieldRight = commands.right - left - panelWidth - 6;
      const scale = Math.max(0.2, Math.min(Math.max(1, fieldBottom - fieldTop) / (lower - upper), Math.max(1, fieldRight - 8) / (halfWidth * 2)));
      const centerX = Math.min(width / 2, fieldRight - halfWidth * scale);
      const centerY = (fieldTop + fieldBottom - (upper + lower) * scale) / 2;
      this.deps.camera.setViewOffset(width * scale, height * scale,
        width * scale / 2 - centerX, height * scale / 2 - centerY, width, height);
      return;
    }
    // Leave room for the targeting readout even when it is hidden. Changing a
    // forecast under the pointer must never move the square being inspected.
    const readout = height <= 520 ? 50 : 70;
    const fieldTop = header.bottom - top;
    const fieldBottom = commands.top - top - readout;
    const span = Math.max(height * .32, fieldBottom - fieldTop);
    const scale = Math.min(1, span / (height * .94), width / (height * .93));
    const frameWidth = width * scale, frameHeight = height * scale;
    this.deps.camera.setViewOffset(frameWidth, frameHeight,
      (frameWidth - width) / 2, (frameHeight - fieldTop - fieldBottom) / 2,
      width, height);
  }

  getCameraFocus(out = new THREE.Vector3()): THREE.Vector3 {
    if (this.landscapeTouchView.matches) return this.grid.group.getWorldPosition(out);
    if (this.actionFocusTimer > 0) {
      out.copy(this.actionFocusPos).multiplyScalar(0.62);
    } else if (this.currentUnit && !this.currentUnit.dead) {
      this.currentUnit.visual.root.getWorldPosition(out);
      out.multiplyScalar(0.38);
    } else {
      out.set(0, 0, 0);
    }
    // Frame both banks below the turn order while the active unit moves.
    if (this.grid.isBorderCrossing) out.z = out.z * 0.5 - 1.6;
    return out;
  }

  private getNdc(e: PointerEvent): { x: number; y: number } {
    const rect = this.deps.canvas.getBoundingClientRect();
    return {
      x: ((e.clientX - rect.left) / rect.width) * 2 - 1,
      y: -((e.clientY - rect.top) / rect.height) * 2 + 1,
    };
  }

  private clearTargetPreview(): void {
    this.hoveredTile = null;
    this.touchChoice = null;
    this.boardPointer = null;
    this.dragPreview = false;
  }

  private readonly onPointerMove = (e: PointerEvent): void => {
    if (!this.active || this.boardInputPaused) return;
    const touch = e.pointerType === 'touch';
    if (touch && this.touchXs.has(e.pointerId)) {
      const previous = this.touchXs.get(e.pointerId)!;
      this.touchXs.set(e.pointerId, e.clientX);
      if (this.orbitGesture) {
        // Averaging the two deltas follows the midpoint without treating a pinch as a turn.
        if (this.touchXs.size === 2) this.deps.onOrbit((e.clientX - previous) / 2);
        return;
      }
    }
    if (this.phase !== 'player_turn') return;
    if (touch) {
      if (e.pointerId !== this.boardPointer || !e.isPrimary) return;
      if (!this.dragPreview && Math.hypot(e.clientX - this.pointerDownPos.x, e.clientY - this.pointerDownPos.y) <= 8) return;
      this.dragPreview = true;
    }
    const ndc = this.getNdc(e);
    const tile = this.grid.pickTile(ndc.x, ndc.y, this.deps.camera);
    if (!touch && this.previewInput === 'mouse' && tile?.gx === this.hoveredTile?.gx && tile?.gz === this.hoveredTile?.gz) return;
    if (touch) {
      this.previewTouchTile(tile);
      return;
    }
    this.touchChoice = null;
    this.previewInput = 'mouse';
    this.pointAt(tile);
  };

  private pointAt(tile: GridCoord | null): void {
    this.hoveredTile = tile;
    this.recomputeHighlights();
    this.syncHud();
  }

  private readonly onPointerLeave = (e: PointerEvent): void => {
    if (this.hoveredTile && this.phase === 'player_turn' && this.previewInput === 'mouse' && e.pointerType !== 'touch') this.pointAt(null);
  };

  private readonly onPointerDown = (e: PointerEvent): void => {
    if (!this.active || this.boardInputPaused || this.phase === 'ended') return;
    if (e.pointerType === 'touch') {
      this.touchXs.set(e.pointerId, e.clientX);
      try {
        this.deps.canvas.setPointerCapture(e.pointerId);
      } catch {
        // Ignore synthetic or unowned pointers without failing touch handling.
      }
      if (this.touchXs.size === 2) {
        this.orbitGesture = true;
        this.clearTargetPreview();
        if (this.phase === 'player_turn') this.pointAt(null);
      }
      if (this.orbitGesture) return;
    }
    if (!e.isPrimary || this.phase !== 'player_turn') return;
    this.pointerDownPos = { x: e.clientX, y: e.clientY };
    this.boardPointer = e.pointerId;
    this.dragPreview = false;
  };

  private previewTouchTile(tile: GridCoord | null): void {
    this.previewInput = 'touch';
    const key = tile && tileKey(tile.gx, tile.gz);
    const armed = key && (this.validTargetKeys.has(key) || (this.reachablePaths.get(key)?.length ?? 0) > 1) ? key : null;
    if (armed === this.touchChoice && this.hoveredTile?.gx === tile?.gx && this.hoveredTile?.gz === tile?.gz) return;
    this.touchChoice = armed;
    this.pointAt(tile);
  }

  private readonly cancelTouchInput = (): void => {
    this.touchXs.clear();
    this.orbitGesture = false;
    if (this.boardPointer === null && !this.touchChoice) return;
    this.clearTargetPreview();
    if (this.active && this.phase === 'player_turn') this.pointAt(null);
  };

  private readonly onPointerCancel = (e: PointerEvent): void => {
    if (this.touchXs.has(e.pointerId) || e.pointerId === this.boardPointer) this.cancelTouchInput();
  };

  private readonly onLostCapture = (e: PointerEvent): void => {
    if (this.touchXs.has(e.pointerId)) this.cancelTouchInput();
  };

  private readonly onContextMenu = (e: MouseEvent): void => {
    if (!this.active || this.boardInputPaused || this.phase !== 'player_turn') return;
    e.preventDefault();
    if (this.touchXs.size || (e instanceof PointerEvent && e.pointerType === 'touch')) return;
    if (this.getActiveSkill() && !this.hasMoved) {
      this.selectMoveMode();
    } else if (this.hasMoved) {
      this.undoMove();
    }
  };

  private readonly onPointerUp = (e: PointerEvent): void => {
    if (e.pointerType === 'touch') {
      const wasOrbiting = this.orbitGesture;
      this.touchXs.delete(e.pointerId);
      if (!this.touchXs.size) this.orbitGesture = false;
      // Both fingers belong to the orbit until the last one is lifted.
      if (wasOrbiting) return;
    }
    if (!this.active || this.boardInputPaused || this.phase !== 'player_turn' || !this.currentUnit) return;
    if (!e.isPrimary || e.button !== 0 || this.boardPointer !== e.pointerId) return;
    this.boardPointer = null;
    const dragged = this.dragPreview || Math.hypot(e.clientX - this.pointerDownPos.x, e.clientY - this.pointerDownPos.y) > 8;
    this.dragPreview = false;
    this.previewInput = e.pointerType === 'touch' ? 'touch' : 'mouse';
    const ndc = this.getNdc(e);
    const tile = this.grid.pickTile(ndc.x, ndc.y, this.deps.camera);
    if (dragged) {
      if (e.pointerType === 'touch') this.previewTouchTile(tile);
      return;
    }
    if (tile) this.confirmTile(this.currentUnit, tile);
    else {
      this.touchChoice = null;
      this.pointAt(null);
    }
  };

  private confirmTile(u: TacticsUnit, tile: GridCoord): void {
    const key = tileKey(tile.gx, tile.gz);
    const touch = this.previewInput === 'touch';
    let skill = this.getActiveSkill();
    if (!skill) {
      const path = this.reachablePaths.get(key);
      if (path && path.length > 1) {
        if (this.escort && touch && this.touchChoice !== key) {
          this.touchChoice = key;
          this.pointAt(tile);
        } else this.movePlayer(u, path);
        return;
      }
      // A tap on an adjacent enemy in move mode is a shortcut to the basic attack.
      const enemy = this.getUnitAt(tile.gx, tile.gz);
      const basic = u.skills[0];
      const distance = manhattan(u, tile);
      if (this.previewInput !== 'keyboard' && enemy && enemy.team !== u.team && basic && distance >= basic.minRange && distance <= basic.maxRange) {
        this.selectSkill(0);
        skill = this.getActiveSkill();
      }
    }
    if (!skill || !this.validTargetKeys.has(key)) {
      this.touchChoice = null;
      this.pointAt(tile);
      return;
    }
    if (touch && this.touchChoice !== key) {
      this.touchChoice = key;
      this.pointAt(tile);
      return;
    }

    const wasLinkBurst = this.linkBurstMode;
    if (wasLinkBurst) {
      this.linkGauge = 0;
      this.linkBurstMode = false;
      this.deps.onZoomPunch?.(-5.2, 0.75);
    }
    this.clearTargetPreview();
    this.executeSkill(u, skill, tile, () => {
      if (this.checkVictoryOrDefeat()) return;
      if (wasLinkBurst) {
        this.phase = 'player_turn';
        this.recomputeHighlights();
        this.syncHud();
      } else this.advanceToNextTurn();
    });
    this.recomputeHighlights();
    this.syncHud();
  }

  private movePlayer(u: TacticsUnit, path: GridCoord[]): void {
    this.clearTargetPreview();
    this.deps.audio.playDash();
    this.grid.setPreviewPath([]);
    this.startWalk(u, path, () => {
      if (u.dead) {
        this.advanceToNextTurn();
        return;
      }
      this.hasMoved = true;
      this.phase = 'player_turn';
      this.selectedSkillIdx = 0;
      this.recomputeHighlights();
      this.syncHud();
    });
  }

  private readonly onKeyDown = (e: KeyboardEvent): void => {
    if (!this.active || this.boardInputPaused || this.phase !== 'player_turn' || !this.currentUnit || e.isComposing || e.altKey || e.ctrlKey || e.metaKey) return;
    const target = e.target instanceof Element ? e.target : null;
    if (target?.closest('input, select, textarea, [contenteditable="true"], [role="dialog"], .modal-overlay, .dev-panel')) return;
    const onControl = !!target?.closest('button, a[href], [role="button"]');
    if (onControl && (e.key === 'Enter' || e.code === 'Space' || !target?.closest('.tactics-hud'))) return;

    const directions: Record<string, [number, number]> = {
      ArrowUp: [0, -1], ArrowDown: [0, 1], ArrowLeft: [-1, 0], ArrowRight: [1, 0],
    };
    const delta = directions[e.key];
    if (delta) {
      e.preventDefault();
      this.deps.canvas.tabIndex = -1;
      this.deps.canvas.focus({ preventScroll: true });
      const from = this.previewInput === 'keyboard' && this.hoveredTile ? this.hoveredTile : this.currentUnit;
      const tile = { gx: from.gx + delta[0], gz: from.gz + delta[1] };
      if (this.grid.hasTile(tile.gx, tile.gz)) {
        this.touchChoice = null;
        this.previewInput = 'keyboard';
        this.pointAt(tile);
      }
      return;
    }
    if (e.repeat) return;
    if (e.key === 'Enter') {
      if (this.previewInput === 'keyboard' && this.hoveredTile) {
        e.preventDefault();
        this.confirmTile(this.currentUnit, this.hoveredTile);
      } else if (this.getActiveSkill()?.minRange === 0) {
        e.preventDefault();
        this.previewInput = 'keyboard';
        this.pointAt({ gx: this.currentUnit.gx, gz: this.currentUnit.gz });
      }
      return;
    }
    if (e.key === '1') this.selectSkill(0);
    else if (e.key === '2') this.selectSkill(1);
    else if (e.key === '3') this.selectSkill(2);
    else if (e.key === '4') this.selectSkill(3);
    else if (e.key === 'v' || e.key === 'V') this.selectLinkBurst();
    else if (e.key === 'm' || e.key === 'M') this.selectMoveMode();
    else if (e.key === 'z' || e.key === 'Z') this.undoMove();
    else if (e.code === 'Space') {
      e.preventDefault();
      this.endCurrentUnitTurn();
    }
  };

  dispose(): void {
    this.boardFrameObserver.disconnect();
    this.deps.canvas.removeEventListener('pointermove', this.onPointerMove);
    this.deps.canvas.removeEventListener('pointerleave', this.onPointerLeave);
    this.deps.canvas.removeEventListener('pointerdown', this.onPointerDown);
    this.deps.canvas.removeEventListener('pointerup', this.onPointerUp);
    this.deps.canvas.removeEventListener('pointercancel', this.onPointerCancel);
    this.deps.canvas.removeEventListener('lostpointercapture', this.onLostCapture);
    this.deps.canvas.removeEventListener('contextmenu', this.onContextMenu);
    window.removeEventListener('keydown', this.onKeyDown);
    window.removeEventListener('blur', this.cancelTouchInput);
    window.removeEventListener('resize', this.cancelTouchInput);
    this.clearBattle();
    this.grid.dispose();
    this.hud.dispose();
  }
}
