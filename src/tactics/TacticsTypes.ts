// Data-driven type definitions for SplatBlade HD-2D Pixel Tactics SRPG.
// Designed so adding new playable heroes or enemies only requires adding
// a UnitBlueprint entry in TacticsRoster.ts (zero engine code changes).

import type * as THREE from 'three';
import type { AnimSet } from '../world/AnimSet';
import type { HdGlbActor } from '../world/HdGlbActor';
import type { SplatModel } from '../world/Model';
import type { Rig } from '../world/Rig';

export interface GridCoord {
  gx: number;
  gz: number;
}

export type Team = 'player' | 'enemy';

export type SkillTargetType = 'enemy' | 'ally' | 'self' | 'tile';

export type SkillShape = 'single' | 'line' | 'cross' | 'diamond' | 'around_self';

export type SkillVfxKind =
  | 'slash'
  | 'lightning'
  | 'chain_lightning'
  | 'fire_tornado'
  | 'flame_pillar'
  | 'meteor'
  | 'slam'
  | 'parry'
  | 'arcane_bolt'
  | 'heal'
  | 'shield'
  | 'frost_burst'
  | 'frost_exec'
  | 'quake_pillars';

export interface TacticsSkillDef {
  id: string;
  name: string;
  icon: string;
  desc: string;
  /** 0 = basic attack (restores +1 party SP), 1-2 = tactical skill, 3 = Ultimate. */
  spCost: number;
  minRange: number;
  maxRange: number;
  targetType: SkillTargetType;
  shape: SkillShape;
  /** For diamond/cross/around_self: radius in tiles. For line: length in tiles. */
  aoeSize: number;
  /** Damage multiplier against unit.atk (or flat heal if isHeal). */
  power: number;
  isHeal?: boolean;
  staggerDmg: number;
  /** Tiles pushed away from caster on hit (triggers Pillar/Unit collision!). */
  knockback?: number;
  /** Pulls affected enemies 1 tile toward the cast center (e.g. Fire Tornado). */
  pullToCenter?: boolean;
  /** Teleports caster to the tile directly behind the target before striking. */
  teleportBehind?: boolean;
  /** Guaranteed crit if striking from behind or via shadowstep. */
  backstabCrit?: boolean;
  /** Applies Vulnerable (+35% damage taken) for N turns. */
  applyVuln?: number;
  /** Grants flat Shield HP to affected allies. */
  applyShield?: number;
  /** Pushes target back in CTB turn order (CT reduction). */
  delayCt?: number;
  /** Can trigger an adjacent opposite-side ally's Follow-up Attack (夹击). */
  canFlank?: boolean;
  vfx: SkillVfxKind;
  accentColor?: string;
}

export interface UnitBlueprint {
  id: string;
  name: string;
  title: string;
  role: string;
  trait?: string;
  team: Team;
  portrait?: string;
  accentColor: string;
  /** Model key under public/models/<modelId>.psf, or 'procedural:<kind>' for enemy constructs. */
  modelId: string;
  modelHeight: number;
  isBoss?: boolean;
  stats: {
    maxHp: number;
    atk: number;
    spd: number;
    move: number;
    maxStagger: number;
  };
  skills: TacticsSkillDef[];
}

export interface TacticsActorVisual {
  root: THREE.Group;
  model?: SplatModel;
  hdGlb?: HdGlbActor | null;
  rig?: Rig | null;
  anim?: AnimSet | null;
  /** Optional procedural mesh update callback (for non-splat enemy constructs). */
  updateProcedural?: (t: number, moving: boolean, hitFlash: number) => void;
  refresh?: () => void;
  /** True if owned by TacticsEngine and should be disposed on chapter unload. */
  ownedByTactics: boolean;
}

export interface TacticsUnit {
  uid: string;
  blueprintId: string;
  name: string;
  title: string;
  team: Team;
  portrait?: string;
  accentColor: string;
  isBoss: boolean;

  gx: number;
  gz: number;
  facingGx: number;
  facingGz: number;

  hp: number;
  maxHp: number;
  shield: number;
  atk: number;
  critChance: number;
  dmgReduce: number;
  spd: number;
  move: number;

  stagger: number;
  maxStagger: number;
  broken: boolean;
  vulnTurns: number;

  /** CTB Charge Time (acts when >= 100). */
  ct: number;
  dead: boolean;
  skills: TacticsSkillDef[];
  slashPalette?: string[];

  visual: TacticsActorVisual;
  hitFlash: number;
}

export interface HazardZone {
  id: string;
  ownerUid: string;
  tiles: GridCoord[];
  damage: number;
  staggerDmg: number;
  label: string;
}

export interface EncounterSpawn {
  blueprintId: string;
  gx: number;
  gz: number;
  /** Optional HP / ATK override for chapter scaling. */
  hpOverride?: number;
  atkOverride?: number;
  nameOverride?: string;
}

export type TileTrapKind = 'lava' | 'frost_rune' | 'star_pad';

export interface TileTrap {
  gx: number;
  gz: number;
  kind: TileTrapKind;
  used?: boolean;
}

export interface ChapterEncounter {
  playerSpawns: GridCoord[];
  enemies: EncounterSpawn[];
  /** Guaranteed party members for this story chapter (even if not yet unlocked). */
  forcedHeroes?: string[];
}
