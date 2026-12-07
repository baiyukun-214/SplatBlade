import * as THREE from 'three';
import './touch-controls.css';

export interface TouchActionCallbacks {
  onSlash: () => void;
  onCrit: () => void;
  onSlam: () => void;
  onDash: () => void;
  onLinkBurst: () => void;
  onParry: () => void;
}

type TouchMode = 'hidden' | 'walk' | 'field';

/** Thumb controls for free movement. Tactical battles use the board and command cards. */
export class TouchControls {
  readonly moveVec = new THREE.Vector2();
  readonly enabled: boolean;
  private readonly root = document.createElement('div');
  private readonly zone: HTMLElement;
  private readonly knob: HTMLElement;
  private readonly dash: HTMLButtonElement;
  private readonly crit: HTMLButtonElement;
  private readonly slam: HTMLButtonElement;
  private readonly link: HTMLButtonElement;
  private readonly parry: HTMLButtonElement;
  private pointer: number | null = null;
  private centerX = 0;
  private centerY = 0;
  private radius = 1;

  constructor(cb: TouchActionCallbacks) {
    this.enabled = new URLSearchParams(location.search).get('touch') === '1' ||
      matchMedia('(any-pointer: coarse)').matches;
    this.root.className = 'touch-controls';
    this.root.hidden = true;
    this.root.innerHTML = `
      <div class="joy-zone" role="group" aria-label="移动摇杆"><div class="joy-knob"></div></div>
      <div class="touch-actions">
        <button type="button" class="tbtn tbtn-slash">连斩</button>
        <button type="button" class="tbtn tbtn-dash">翻滚</button>
        <button type="button" class="tbtn tbtn-crit">天雷突刺</button>
        <button type="button" class="tbtn tbtn-slam">烈焰龙卷</button>
        <button type="button" class="tbtn tbtn-link" hidden>星陨奥义</button>
        <button type="button" class="tbtn tbtn-parry" hidden>弹反</button>
      </div>`;
    this.zone = this.root.querySelector('.joy-zone')!;
    this.knob = this.root.querySelector('.joy-knob')!;
    this.dash = this.root.querySelector('.tbtn-dash')!;
    this.crit = this.root.querySelector('.tbtn-crit')!;
    this.slam = this.root.querySelector('.tbtn-slam')!;
    this.link = this.root.querySelector('.tbtn-link')!;
    this.parry = this.root.querySelector('.tbtn-parry')!;
    this.zone.addEventListener('pointerdown', event => {
      if (this.pointer !== null || event.button !== 0) return;
      event.preventDefault();
      const rect = this.zone.getBoundingClientRect();
      this.centerX = rect.left + rect.width / 2;
      this.centerY = rect.top + rect.height / 2;
      this.radius = Math.max(1, (rect.width - this.knob.offsetWidth) / 2 - 3);
      this.pointer = event.pointerId;
      this.zone.setPointerCapture(event.pointerId);
      this.updateStick(event);
    });
    this.zone.addEventListener('pointermove', event => {
      if (event.pointerId === this.pointer) this.updateStick(event);
    });
    const release = (event: PointerEvent) => {
      if (event.pointerId === this.pointer) this.resetStick();
    };
    this.zone.addEventListener('pointerup', release);
    this.zone.addEventListener('pointercancel', release);
    this.zone.addEventListener('lostpointercapture', release);
    window.addEventListener('blur', this.resetStick);
    window.addEventListener('resize', this.resetStick);
    document.addEventListener('visibilitychange', this.onVisibilityChange);
    this.bind('.tbtn-slash', cb.onSlash);
    this.bind('.tbtn-dash', cb.onDash);
    this.bind('.tbtn-crit', cb.onCrit);
    this.bind('.tbtn-slam', cb.onSlam);
    this.bind('.tbtn-link', cb.onLinkBurst);
    this.bind('.tbtn-parry', cb.onParry);
    document.body.append(this.root);
  }

  setMode(mode: TouchMode, linkAvailable = false, parryAvailable = false): void {
    if (!this.enabled || (this.root.dataset.mode === mode && this.link.hidden === !linkAvailable && this.parry.hidden === !parryAvailable)) return;
    if (this.root.dataset.mode !== mode) this.resetStick();
    this.root.dataset.mode = mode;
    this.root.hidden = mode === 'hidden';
    this.link.hidden = !linkAvailable;
    this.parry.hidden = !parryAvailable;
  }

  updateSkills(dashCd: number, critCd: number, slamCd: number, linkCd: number, critName: string, slamName: string): void {
    if (this.root.hidden) return;
    this.showCooldown(this.dash, dashCd);
    if (this.root.dataset.mode === 'walk') return;
    this.showCooldown(this.crit, critCd);
    this.showCooldown(this.slam, slamCd);
    this.showCooldown(this.link, linkCd);
    if (this.crit.textContent !== critName) this.crit.textContent = critName;
    if (this.slam.textContent !== slamName) this.slam.textContent = slamName;
  }

  private showCooldown(button: HTMLButtonElement, seconds: number): void {
    const remaining = Math.ceil(seconds);
    if (remaining > 0) {
      const label = remaining + 's';
      if (button.dataset.cooldown !== label) button.dataset.cooldown = label;
    } else if (button.hasAttribute('data-cooldown')) button.removeAttribute('data-cooldown');
  }

  private bind(selector: string, act: () => void): void {
    const button = this.root.querySelector<HTMLButtonElement>(selector)!;
    button.addEventListener('pointerdown', event => {
      if (event.button !== 0) return;
      event.preventDefault();
      event.stopPropagation();
      act();
    });
    // Keyboard and assistive technology can activate these same native controls.
    button.addEventListener('click', event => { if (event.detail === 0) act(); });
  }

  private updateStick(event: PointerEvent): void {
    const dx = event.clientX - this.centerX;
    const dy = event.clientY - this.centerY;
    const distance = Math.hypot(dx, dy);
    const travel = Math.min(distance, this.radius);
    const ratio = distance ? travel / distance : 0;
    this.knob.style.transform = `translate(${dx * ratio}px,${dy * ratio}px)`;
    const deadZone = this.radius * 0.15;
    if (travel <= deadZone) this.moveVec.set(0, 0);
    else this.moveVec.set(dx, dy).multiplyScalar((travel - deadZone) / ((this.radius - deadZone) * distance));
  }

  private readonly resetStick = (): void => {
    const captured = this.pointer;
    this.pointer = null;
    if (captured !== null && this.zone.hasPointerCapture(captured)) this.zone.releasePointerCapture(captured);
    this.moveVec.set(0, 0);
    this.knob.style.transform = '';
  };

  private readonly onVisibilityChange = (): void => {
    if (document.hidden) this.resetStick();
  };

  dispose(): void {
    this.resetStick();
    window.removeEventListener('blur', this.resetStick);
    window.removeEventListener('resize', this.resetStick);
    document.removeEventListener('visibilitychange', this.onVisibilityChange);
    this.root.remove();
  }
}
