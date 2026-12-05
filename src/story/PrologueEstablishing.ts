// In-engine establishing reel for the prologue border bridge.
// Runs after the 2D opening CG and before dialogue control returns to the player.

import type { CutsceneFocus } from './StoryData';

export interface EstablishingShot {
  /** Optional lower-third card shown during the hold. */
  card?: string;
  focus: CutsceneFocus | [number, number, number];
  distance: number;
  pitchDeg: number;
  yaw?: number;
  fov?: number;
  lift?: number;
  shake?: number;
  orbitSpeed?: number;
  /** Hold time after the shot is requested (seconds). */
  hold: number;
  sound?: 'strike' | 'chime' | 'rumble' | 'bell';
  /** Snap the camera instantly instead of gliding (for hard cuts). */
  hardCut?: boolean;
}

export interface EstablishingHooks {
  setShot: (shot: EstablishingShot, hard: boolean) => void;
  playSound: (sound: NonNullable<EstablishingShot['sound']>) => void;
  onComplete: () => void;
}

const REDUCED = () => window.matchMedia('(prefers-reduced-motion: reduce)').matches;

/** Directed establishing shots over the border woodland crossing. */
export const PROLOGUE_ESTABLISHING_SHOTS: EstablishingShot[] = [
  {
    card: '边境 · 木桥渡口',
    focus: [0, 1.1, 0],
    distance: 30,
    pitchDeg: 26,
    yaw: -0.95,
    fov: 34,
    lift: 0.35,
    orbitSpeed: 0.035,
    hold: 2.6,
    sound: 'chime',
  },
  {
    focus: [0, 0.9, -1.2],
    distance: 22,
    pitchDeg: 21,
    yaw: -0.55,
    fov: 30,
    lift: 0.2,
    orbitSpeed: 0.02,
    hold: 2.1,
  },
  {
    card: '白围巾',
    focus: 'mia',
    distance: 10.5,
    pitchDeg: 16,
    yaw: -0.15,
    fov: 23,
    lift: -0.15,
    orbitSpeed: 0,
    hold: 2.35,
    sound: 'strike',
  },
  {
    card: '遗迹守卫',
    focus: 'boss',
    distance: 15.5,
    pitchDeg: 13,
    yaw: 0.42,
    fov: 27,
    lift: 0.95,
    shake: 0.12,
    orbitSpeed: 0,
    hold: 2.2,
    sound: 'rumble',
    hardCut: true,
  },
  {
    card: '封门令',
    focus: [3.5, 1.0, 3.2],
    distance: 9.8,
    pitchDeg: 18,
    yaw: 0.55,
    fov: 22,
    lift: 0.35,
    orbitSpeed: 0,
    hold: 2.0,
    sound: 'bell',
  },
  {
    focus: 'ash',
    distance: 14,
    pitchDeg: 20,
    yaw: 0.18,
    fov: 28,
    lift: 0.22,
    orbitSpeed: 0,
    hold: 1.35,
  },
];

export class PrologueEstablishing {
  private readonly root: HTMLDivElement;
  private readonly fade: HTMLDivElement;
  private readonly card: HTMLDivElement;
  private readonly letterTop: HTMLDivElement;
  private readonly letterBottom: HTMLDivElement;
  private active = false;
  private shots: EstablishingShot[] = [];
  private index = 0;
  private holdLeft = 0;
  private hooks: EstablishingHooks | null = null;
  private fadeMode: 'in' | 'out' | 'hold' | null = null;
  private fadeT = 0;
  private readonly fadeInDur = 0.85;
  private readonly fadeOutDur = 0.55;

  constructor() {
    this.root = document.createElement('div');
    this.root.className = 'prologue-establishing hidden';
    this.root.innerHTML = `
      <div class="pe-fade" aria-hidden="true"></div>
      <div class="pe-letterbox top"></div>
      <div class="pe-letterbox bottom"></div>
      <div class="pe-card hidden" aria-live="polite"></div>
      <button type="button" class="pe-skip">跳过运镜</button>
    `;
    this.fade = this.root.querySelector('.pe-fade')!;
    this.card = this.root.querySelector('.pe-card')!;
    this.letterTop = this.root.querySelector('.pe-letterbox.top')!;
    this.letterBottom = this.root.querySelector('.pe-letterbox.bottom')!;
    this.root.querySelector('.pe-skip')?.addEventListener('click', (e) => {
      e.stopPropagation();
      this.finish();
    });
    window.addEventListener('keydown', this.onKey, true);
    document.body.append(this.root);
  }

  get isActive(): boolean {
    return this.active;
  }

  play(shots: readonly EstablishingShot[], hooks: EstablishingHooks): void {
    this.finish(false);
    this.hooks = hooks;
    this.shots = [...shots];
    this.index = 0;
    this.active = true;
    this.root.classList.remove('hidden');
    this.fade.style.opacity = '1';
    this.fadeMode = 'in';
    this.fadeT = 0;
    this.showShot(0, true);
    this.holdLeft = REDUCED() ? Math.min(0.8, this.shots[0]?.hold ?? 0.8) : (this.shots[0]?.hold ?? 1);
  }

  update(dt: number): void {
    if (!this.active) return;
    const step = Math.min(0.05, dt);

    if (this.fadeMode === 'in') {
      this.fadeT += step;
      const u = Math.min(1, this.fadeT / this.fadeInDur);
      this.fade.style.opacity = String(1 - u);
      if (u >= 1) this.fadeMode = 'hold';
    } else if (this.fadeMode === 'out') {
      this.fadeT += step;
      const u = Math.min(1, this.fadeT / this.fadeOutDur);
      this.fade.style.opacity = String(u);
      if (u >= 1) {
        this.active = false;
        this.root.classList.add('hidden');
        const done = this.hooks?.onComplete;
        this.hooks = null;
        done?.();
      }
      return;
    }

    this.holdLeft -= step;
    if (this.holdLeft > 0) return;
    if (this.index >= this.shots.length - 1) {
      this.beginFadeOut();
      return;
    }
    this.index += 1;
    const shot = this.shots[this.index];
    this.showShot(this.index, !!shot.hardCut);
    this.holdLeft = REDUCED() ? Math.min(0.75, shot.hold) : shot.hold;
  }

  private showShot(i: number, hard: boolean): void {
    const shot = this.shots[i];
    if (!shot || !this.hooks) return;
    this.hooks.setShot(shot, hard);
    if (shot.sound) this.hooks.playSound(shot.sound);
    if (shot.card) {
      this.card.textContent = shot.card;
      this.card.classList.remove('hidden');
    } else {
      this.card.classList.add('hidden');
    }
    // Letterbox breathes slightly on hard cuts.
    const h = shot.hardCut ? '56px' : '48px';
    this.letterTop.style.height = h;
    this.letterBottom.style.height = h;
  }

  private beginFadeOut(): void {
    this.card.classList.add('hidden');
    this.fadeMode = 'out';
    this.fadeT = 0;
  }

  private finish(invoke = true): void {
    if (!this.active && !this.hooks) return;
    this.active = false;
    this.fadeMode = null;
    this.root.classList.add('hidden');
    this.card.classList.add('hidden');
    this.fade.style.opacity = '0';
    const done = invoke ? this.hooks?.onComplete : undefined;
    this.hooks = null;
    done?.();
  }

  private readonly onKey = (e: KeyboardEvent): void => {
    if (!this.active) return;
    if (e.code !== 'Escape' && e.code !== 'Space' && e.code !== 'Enter') return;
    e.preventDefault();
    e.stopImmediatePropagation();
    if (e.repeat) return;
    if (e.code === 'Escape') this.finish();
    else {
      // Advance one shot
      this.holdLeft = 0;
    }
  };

  dispose(): void {
    window.removeEventListener('keydown', this.onKey, true);
    this.root.remove();
  }
}
