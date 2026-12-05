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
    // Frame the ford with river + dressed foreground, not a dirt desert.
    focus: [-0.4, 0.85, 2.4],
    distance: 22,
    pitchDeg: 21,
    yaw: -0.72,
    fov: 30,
    lift: 0.22,
    orbitSpeed: 0.022,
    hold: 2.7,
    sound: 'chime',
  },
  {
    focus: [-0.2, 0.7, 0.6],
    distance: 15.5,
    pitchDeg: 17,
    yaw: -0.4,
    fov: 27,
    lift: 0.12,
    orbitSpeed: 0.014,
    hold: 2.0,
  },
  {
    card: '白围巾',
    // Tight on Mia; keep the Warden out of frame.
    focus: 'mia',
    distance: 6.4,
    pitchDeg: 11,
    yaw: 0.55,
    fov: 20,
    lift: 0.05,
    orbitSpeed: 0,
    hold: 2.45,
    sound: 'strike',
  },
  {
    card: '遗迹守卫',
    focus: 'boss',
    distance: 11.5,
    pitchDeg: 9,
    yaw: -0.18,
    fov: 24,
    lift: 1.05,
    shake: 0.14,
    orbitSpeed: 0,
    hold: 2.25,
    sound: 'rumble',
    hardCut: true,
  },
  {
    card: '封门令',
    focus: [3.5, 1.05, 3.2],
    distance: 7.8,
    pitchDeg: 16,
    yaw: 0.62,
    fov: 20,
    lift: 0.28,
    orbitSpeed: 0,
    hold: 2.05,
    sound: 'bell',
  },
  {
    focus: 'ash',
    distance: 11.2,
    pitchDeg: 18,
    yaw: 0.22,
    fov: 24,
    lift: 0.2,
    orbitSpeed: 0,
    hold: 1.4,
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
