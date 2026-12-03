// Self-contained Mobile Landscape Touch Controls (virtual left joystick + right combat cluster).
// Only displays on coarse-pointer (touch) devices or when forced via ?touch=1.
// Injects its own scoped stylesheet so it stays 100% decoupled until wired into Game.ts.

import * as THREE from 'three';

export interface TouchActionCallbacks {
  onSlash: () => void;
  onCrit: () => void;
  onSlam: () => void;
  onDash: () => void;
  onLinkBurst: () => void;
  onToggleEquip: () => void;
}

const STYLE_ID = 'splatblade-touch-style';

const TOUCH_CSS = `
.touch-controls {
  position: fixed;
  inset: 0;
  z-index: 22;
  pointer-events: none;
  user-select: none;
  -webkit-user-select: none;
  touch-action: none;
}
.touch-controls.hidden { display: none; }

.touch-rotate-guard {
  display: none;
  position: fixed;
  inset: 0;
  z-index: 60;
  background: rgba(10, 10, 18, 0.94);
  color: #ecc453;
  place-items: center;
  text-align: center;
  font-size: 16px;
  font-weight: 700;
  letter-spacing: 0.08em;
  padding: 24px;
  pointer-events: auto;
}
@media (orientation: portrait) and (pointer: coarse) {
  .touch-controls:not(.hidden) .touch-rotate-guard { display: grid; }
}

.joy-zone {
  position: absolute;
  left: max(22px, env(safe-area-inset-left));
  bottom: max(22px, env(safe-area-inset-bottom));
  width: 132px;
  height: 132px;
  border-radius: 50%;
  background: rgba(20, 22, 32, 0.55);
  border: 2px solid rgba(236, 196, 83, 0.45);
  pointer-events: auto;
  touch-action: none;
}
.joy-knob {
  position: absolute;
  left: 50%;
  top: 50%;
  width: 52px;
  height: 52px;
  margin: -26px 0 0 -26px;
  border-radius: 50%;
  background: radial-gradient(circle, #ecc453 0%, #a97a2a 100%);
  border: 2px solid #0a0a12;
  box-shadow: 0 2px 10px rgba(0,0,0,0.6);
  pointer-events: none;
}

.touch-actions {
  position: absolute;
  right: max(20px, env(safe-area-inset-right));
  bottom: max(18px, env(safe-area-inset-bottom));
  width: 210px;
  height: 170px;
  pointer-events: none;
}
.tbtn {
  position: absolute;
  pointer-events: auto;
  appearance: none;
  border-radius: 50%;
  border: 2px solid #ecc453;
  background: rgba(24, 26, 36, 0.78);
  color: #e6e8ee;
  font: inherit;
  font-size: 12px;
  font-weight: 700;
  display: grid;
  place-items: center;
  touch-action: none;
  box-shadow: 0 3px 0 #0a0a12;
}
.tbtn:active {
  transform: scale(0.92);
  background: rgba(236, 196, 83, 0.35);
}
.tbtn-slash { right: 8px; bottom: 8px; width: 72px; height: 72px; font-size: 14px; border-color: #d8484e; background: rgba(142, 33, 48, 0.85); }
.tbtn-dash  { right: 92px; bottom: 6px; width: 56px; height: 56px; }
.tbtn-crit  { right: 92px; bottom: 72px; width: 54px; height: 54px; }
.tbtn-slam  { right: 18px; bottom: 92px; width: 56px; height: 56px; }
.tbtn-link  { right: 156px; bottom: 44px; width: 50px; height: 50px; font-size: 11px; border-color: #5fa8e8; color: #ecc453; }
.tbtn-link.hidden { display: none; }
.tbtn-equip { right: 156px; bottom: 108px; width: 46px; height: 46px; font-size: 11px; border-color: #636877; }
`;

export class TouchControls {
  readonly moveVec = new THREE.Vector2();
  readonly enabled: boolean;

  private readonly root: HTMLDivElement;
  private readonly joyZone: HTMLDivElement;
  private readonly joyKnob: HTMLDivElement;
  private readonly linkBtn: HTMLButtonElement;
  private joyPointerId: number | null = null;
  private readonly maxRadius = 42;

  constructor(private readonly cb: TouchActionCallbacks) {
    const forceTouch = new URLSearchParams(window.location.search).get('touch') === '1';
    this.enabled = forceTouch || window.matchMedia('(pointer: coarse)').matches;

    if (!document.getElementById(STYLE_ID)) {
      const style = document.createElement('style');
      style.id = STYLE_ID;
      style.textContent = TOUCH_CSS;
      document.head.appendChild(style);
    }

    this.root = document.createElement('div');
    this.root.className = `touch-controls ${this.enabled ? '' : 'hidden'}`;
    this.root.innerHTML = `
      <div class="touch-rotate-guard">请将手机横屏以获得最佳战斗视野 ↻</div>
      <div class="joy-zone"><div class="joy-knob"></div></div>
      <div class="touch-actions">
        <button type="button" class="tbtn tbtn-slash">连斩</button>
        <button type="button" class="tbtn tbtn-dash">翻滚</button>
        <button type="button" class="tbtn tbtn-crit">破防</button>
        <button type="button" class="tbtn tbtn-slam">法术</button>
        <button type="button" class="tbtn tbtn-link hidden">连携</button>
        <button type="button" class="tbtn tbtn-equip">装备</button>
      </div>
    `;

    this.joyZone = this.root.querySelector('.joy-zone')!;
    this.joyKnob = this.root.querySelector('.joy-knob')!;
    this.linkBtn = this.root.querySelector('.tbtn-link')!;

    this.bindJoystick();
    this.bindButton('.tbtn-slash', () => this.cb.onSlash());
    this.bindButton('.tbtn-dash', () => this.cb.onDash());
    this.bindButton('.tbtn-crit', () => this.cb.onCrit());
    this.bindButton('.tbtn-slam', () => this.cb.onSlam());
    this.bindButton('.tbtn-link', () => this.cb.onLinkBurst());
    this.bindButton('.tbtn-equip', () => this.cb.onToggleEquip());

    document.body.appendChild(this.root);
  }

  setVisible(show: boolean): void {
    if (!this.enabled) return;
    this.root.classList.toggle('hidden', !show);
    if (!show) this.resetJoystick();
  }

  setLinkAvailable(available: boolean): void {
    this.linkBtn.classList.toggle('hidden', !available);
  }

  dispose(): void {
    this.root.remove();
  }

  private bindButton(selector: string, fn: () => void): void {
    const el = this.root.querySelector<HTMLButtonElement>(selector);
    if (!el) return;
    el.addEventListener('pointerdown', (e) => {
      e.preventDefault();
      e.stopPropagation();
      fn();
    });
  }

  private bindJoystick(): void {
    this.joyZone.addEventListener('pointerdown', (e) => {
      if (this.joyPointerId !== null) return;
      e.preventDefault();
      this.joyPointerId = e.pointerId;
      this.joyZone.setPointerCapture(e.pointerId);
      this.updateJoystick(e.clientX, e.clientY);
    });

    this.joyZone.addEventListener('pointermove', (e) => {
      if (e.pointerId !== this.joyPointerId) return;
      e.preventDefault();
      this.updateJoystick(e.clientX, e.clientY);
    });

    const release = (e: PointerEvent): void => {
      if (e.pointerId !== this.joyPointerId) return;
      this.resetJoystick();
    };
    this.joyZone.addEventListener('pointerup', release);
    this.joyZone.addEventListener('pointercancel', release);
  }

  private updateJoystick(clientX: number, clientY: number): void {
    const rect = this.joyZone.getBoundingClientRect();
    const cx = rect.left + rect.width * 0.5;
    const cy = rect.top + rect.height * 0.5;
    let dx = clientX - cx;
    let dy = clientY - cy;
    const dist = Math.hypot(dx, dy);
    if (dist > this.maxRadius) {
      dx = (dx / dist) * this.maxRadius;
      dy = (dy / dist) * this.maxRadius;
    }
    this.joyKnob.style.transform = `translate(${dx.toFixed(1)}px, ${dy.toFixed(1)}px)`;
    const dead = 6;
    if (dist < dead) {
      this.moveVec.set(0, 0);
    } else {
      this.moveVec.set(dx / this.maxRadius, dy / this.maxRadius);
      if (this.moveVec.lengthSq() > 1) this.moveVec.normalize();
    }
  }

  private resetJoystick(): void {
    this.joyPointerId = null;
    this.moveVec.set(0, 0);
    this.joyKnob.style.transform = 'translate(0px, 0px)';
  }
}
