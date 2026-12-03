/// <reference types="vite/client" />

import type { PixelRenderer } from './render/PixelRenderer';
import type { Boss, BossState } from './entities/Boss';
import type { Companion } from './entities/Companion';
import type { ActionKind, Player } from './entities/Player';

/** Per-frame diagnostics for self-tests and the devtools console. */
interface SplatBladeDiagnostics {
  frame: number;
  mode: 'title' | 'cutscene' | 'playing' | 'paused' | 'ended';
  fps: number;
  /** Over the last 120 frames, in milliseconds: the interval between frames, and the time update + render took. */
  frameMs: { avg: number; max: number };
  workMs: { avg: number; max: number };
  player: {
    x: number;
    y: number;
    z: number;
    speed: number;
    /** Yaw in radians; 0 faces -z, up the screen. */
    facing: number;
    dashing: boolean;
    /** Seconds since the dash began. */
    dashT: number;
    dashCooldown: number;
    hp: number;
  } | null;
  camera: { x: number; y: number; z: number; pitchDeg: number };
  render: {
    /** Art pixels across and down. */
    artWidth: number;
    artHeight: number;
    /** Device pixels per art pixel. */
    pixelSize: number;
    /** Source samples per art pixel, per side. */
    sampleScale: number;
    splats: number;
    calls: number;
    triangles: number;
  };
  canvas: { width: number; height: number; clientWidth: number; clientHeight: number; dpr: number };
  /** Where the hero's splats came from: a converted model, or the procedural placeholder. */
  heroSource: 'psf' | 'procedural';
  heroSurfels: number;
  /** Surfels the hero's file holds, before thinning to what is drawn. */
  heroSurfelsInFile: number;
  /** Animation clips the hero's skeleton offers, and the one playing. */
  rigClips: readonly string[];
  rigCurrent: string | null;
  /** The hero state the clip was picked for; null when procedural motion has the body. */
  heroPose: string | null;
  actionKind: ActionKind;
  bossSource: 'psf' | 'procedural';
  bossSurfels: number;
  bossSurfelsInFile: number;
  bossState: BossState;
  bossHp: number;
  bossRigClips: readonly string[];
  bossRigCurrent: string | null;
  bossPose: string | null;
}

declare global {
  /** Dev server only (not in production builds): the live scene, for console experiments. */
  interface SplatBladeDebug {
    /** The same three.js instance the game uses, so console experiments can build objects it accepts. */
    THREE: typeof import('three');
    scene: import('three').Scene;
    camera: import('three').PerspectiveCamera;
    pixel: PixelRenderer;
    /** The live hero, Boss and companion, for console experiments. */
    readonly player: Player | null;
    readonly boss: Boss | null;
    readonly companion: Companion | null;
    /** Steps the paused game forward by `seconds` in fixed steps; does nothing unless paused. */
    advance(seconds: number): void;
    /** Puts the hero back at the centre of the court. */
    resetHero(): void;
  }

  interface Window {
    __SPLATBLADE__?: SplatBladeDiagnostics;
    __SPLATBLADE_DEBUG__?: SplatBladeDebug;
    /** Console errors and warnings since the page started (captured in index.html). */
    __SPLATBLADE_CONSOLE__?: { level: string; text: string }[];
  }
}

export type { SplatBladeDiagnostics, SplatBladeDebug };
