// Keyboard + pointer input.
// - Movement is polled, with every press held until a frame has seen it.
// - Dash uses a 120ms input buffer so pressing Space slightly before a roll
//   or cooldown ends fires smoothly on the first available frame.
// - Combat triggers: 1 / Left-click = 3-hit Combo, 2 = Crit Lunge, 3 = Ground Slam.
// - System keys: Esc = Pause, M = Mute audio, R = Reset camera, ` / F1 = Dev panel.

import * as THREE from 'three';

const CLAIMED = new Set([
  'KeyW',
  'KeyA',
  'KeyS',
  'KeyD',
  'KeyQ',
  'KeyE',
  'KeyR',
  'KeyM',
  'KeyC',
  'KeyV',
  'KeyF',
  'KeyT',
  'KeyJ',
  'Tab',
  'Digit1',
  'Digit2',
  'Digit3',
  'Enter',
  'Escape',
  'ArrowUp',
  'ArrowDown',
  'ArrowLeft',
  'ArrowRight',
  'Space',
  'Backquote',
  'F1',
]);

const DASH_BUFFER_SEC = 0.12;

export class Input {
  private readonly held = new Set<string>();
  private readonly pressed = new Set<string>();
  private dashBuffer = 0;
  private wheelDelta = 0;
  private dragDeltaX = 0;
  private dragging = false;
  private lastPointerX = 0;
  private leftClickTriggered = false;
  private virtualAction: 0 | 1 | 2 | 3 = 0;
  private virtualLink = false;
  private readonly virtualMove = new THREE.Vector2();
  private readonly targetEl: HTMLElement | Window;

  private readonly onKeyDown = (event: KeyboardEvent): void => {
    if (event.defaultPrevented || event.metaKey || event.ctrlKey || event.altKey) return;
    const tag = (event.target as HTMLElement | null)?.tagName;
    if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT') return;
    if (event.target instanceof HTMLElement && event.target.closest('.world-clock-overlay')
      && (event.code === 'Tab' || event.code === 'Enter' || event.code === 'Space')) return;
    if (event.code === 'Tab') {
      const title = document.querySelector<HTMLElement>('.title-modal:not(.hidden)');
      if (title) {
        const controls = Array.from(title.querySelectorAll<HTMLElement>('button:not(:disabled), a[href]'))
          .filter((control) => control.tabIndex >= 0 && control.getClientRects().length > 0);
        const next = event.shiftKey ? controls.at(-1) : controls[0];
        const end = event.shiftKey ? controls[0] : controls.at(-1);
        if (next && (!title.contains(document.activeElement) || document.activeElement === end)) {
          event.preventDefault();
          next.focus();
        }
        return;
      }
    }
    if ((event.code === 'Enter' || event.code === 'Space') && event.target instanceof Element
      && event.target.closest('.title-modal button, .title-modal a[href], .touch-controls button')) return;
    if (!CLAIMED.has(event.code)) return;
    const target = event.target instanceof HTMLElement ? event.target : null;
    if (target?.closest('.tactics-hud') && ['Tab', 'Space', 'Enter', 'KeyM'].includes(event.code)) return;
    if (target === document.body || target === this.targetEl) {
      const battle = document.querySelector<HTMLElement>('.tactics-hud:not(.hidden)');
      if (battle && !document.querySelector('.modal-overlay:not(.hidden)')) {
        // Tab opens the star map from the board. Shift+Tab enters its action ribbon.
        if (event.shiftKey && event.code === 'Tab') {
          const first = battle.querySelector<HTMLButtonElement>('.tactics-turn-strip button');
          if (first) {
            event.preventDefault();
            first.focus();
            return;
          }
        }
        if (event.code === 'KeyM') return;
      }
    }
    event.preventDefault();
    if (!event.repeat) {
      this.pressed.add(event.code);
      if (event.code === 'Space') this.dashBuffer = DASH_BUFFER_SEC;
    }
    this.held.add(event.code);
  };

  private readonly onKeyUp = (event: KeyboardEvent): void => {
    this.held.delete(event.code);
  };

  private readonly onWheel = (event: WheelEvent): void => {
    const target = event.target as HTMLElement | null;
    if (target?.closest('.dev-panel') || target?.closest('.modal-overlay') || target?.closest('.dialogue-overlay') || target?.closest('.touch-controls')) return;
    event.preventDefault();
    this.wheelDelta += Math.sign(event.deltaY) * Math.min(Math.abs(event.deltaY), 120);
  };

  private readonly onPointerDown = (event: PointerEvent): void => {
    const target = event.target as HTMLElement | null;
    if (target?.closest('.dev-panel') || target?.closest('.modal-overlay') || target?.closest('.dialogue-overlay') || target?.closest('.touch-controls') || target?.closest('.hud-btn')) return;
    if (event.button === 0) {
      this.leftClickTriggered = true;
    } else if (event.button === 2) {
      this.dragging = true;
      this.lastPointerX = event.clientX;
    }
  };

  private readonly onPointerMove = (event: PointerEvent): void => {
    if (!this.dragging) return;
    this.dragDeltaX += event.clientX - this.lastPointerX;
    this.lastPointerX = event.clientX;
  };

  private readonly onPointerUp = (event: PointerEvent): void => {
    if (event.button === 2) this.dragging = false;
  };

  private readonly onContextMenu = (event: MouseEvent): void => {
    const target = event.target as HTMLElement | null;
    if (target?.closest('.dev-panel') || target?.closest('.modal-overlay')) return;
    event.preventDefault();
  };

  private readonly onBlur = (): void => {
    this.held.clear();
    this.pressed.clear();
    this.dashBuffer = 0;
    this.dragging = false;
    this.dragDeltaX = 0;
    this.wheelDelta = 0;
    this.leftClickTriggered = false;
    this.virtualMove.set(0, 0);
    this.virtualAction = 0;
    this.virtualLink = false;
  };

  constructor(canvas?: HTMLElement) {
    this.targetEl = canvas ?? window;
    window.addEventListener('keydown', this.onKeyDown);
    window.addEventListener('keyup', this.onKeyUp);
    window.addEventListener('blur', this.onBlur);
    this.targetEl.addEventListener('wheel', this.onWheel as EventListener, { passive: false });
    window.addEventListener('pointerdown', this.onPointerDown);
    window.addEventListener('pointermove', this.onPointerMove);
    window.addEventListener('pointerup', this.onPointerUp);
    this.targetEl.addEventListener('contextmenu', this.onContextMenu as EventListener);
  }

  tick(dt: number): void {
    if (this.dashBuffer > 0) this.dashBuffer = Math.max(0, this.dashBuffer - dt);
  }

  setVirtualMove(vec: THREE.Vector2): void {
    this.virtualMove.copy(vec);
  }

  triggerVirtualDash(): void {
    this.dashBuffer = DASH_BUFFER_SEC;
  }

  triggerVirtualCombat(action: 1 | 2 | 3): void {
    this.virtualAction = action;
  }

  triggerVirtualLinkBurst(): void {
    this.virtualLink = true;
  }

  triggerVirtualInteract(): void {
    this.pressed.add('KeyF');
  }

  readMove(target: THREE.Vector2): THREE.Vector2 {
    const down = (code: string): boolean => this.held.has(code) || this.pressed.has(code);
    target.set(0, 0);
    if (down('KeyA') || down('ArrowLeft')) target.x -= 1;
    if (down('KeyD') || down('ArrowRight')) target.x += 1;
    if (down('KeyW') || down('ArrowUp')) target.y -= 1;
    if (down('KeyS') || down('ArrowDown')) target.y += 1;
    if (target.lengthSq() === 0 && this.virtualMove.lengthSq() > 0) {
      target.copy(this.virtualMove);
    }
    if (target.lengthSq() > 1) target.normalize();
    return target;
  }

  readOrbitKey(): number {
    let dir = 0;
    if (this.held.has('KeyQ')) dir -= 1;
    if (this.held.has('KeyE')) dir += 1;
    return dir;
  }

  consumeDragX(): number {
    const d = this.dragDeltaX;
    this.dragDeltaX = 0;
    return d;
  }

  consumeWheel(): number {
    const d = this.wheelDelta;
    this.wheelDelta = 0;
    return d;
  }

  consumeDash(): boolean {
    if (this.dashBuffer <= 0) return false;
    this.dashBuffer = 0;
    return true;
  }

  clearDashBuffer(): void {
    this.dashBuffer = 0;
  }

  /** Returns 1 (Slash Combo), 2 (Crit Lunge), 3 (Ground Slam), or 0. */
  consumeCombatAction(): 0 | 1 | 2 | 3 {
    if (this.virtualAction !== 0) {
      const a = this.virtualAction;
      this.virtualAction = 0;
      return a;
    }
    if (this.pressed.has('Digit1') || this.leftClickTriggered) {
      this.leftClickTriggered = false;
      return 1;
    }
    if (this.pressed.has('Digit2')) return 2;
    if (this.pressed.has('Digit3')) return 3;
    return 0;
  }

  consumeStartOrRestart(): boolean {
    return this.pressed.has('Enter') || this.pressed.has('Space');
  }

  consumePause(): boolean {
    return this.pressed.has('Escape');
  }

  consumeMute(): boolean {
    return this.pressed.has('KeyM');
  }

  consumeEquipment(): boolean {
    return this.pressed.has('KeyC');
  }

  consumeMap(): boolean {
    return this.pressed.has('Tab');
  }

  consumeInteract(): boolean {
    return this.pressed.has('KeyF');
  }

  consumeWorldClock(): boolean {
    return this.pressed.has('KeyT');
  }

  consumeJournal(): boolean {
    return this.pressed.has('KeyJ');
  }

  consumeLinkBurst(): boolean {
    if (this.virtualLink) {
      this.virtualLink = false;
      return true;
    }
    return this.pressed.has('KeyV');
  }

  consumeResetCamera(): boolean {
    return this.pressed.has('KeyR');
  }

  consumeTogglePanel(): boolean {
    return this.pressed.has('Backquote') || this.pressed.has('F1');
  }

  endFrame(): void {
    this.pressed.clear();
    this.leftClickTriggered = false;
    this.virtualAction = 0;
    this.virtualLink = false;
  }

  dispose(): void {
    window.removeEventListener('keydown', this.onKeyDown);
    window.removeEventListener('keyup', this.onKeyUp);
    window.removeEventListener('blur', this.onBlur);
    this.targetEl.removeEventListener('wheel', this.onWheel as EventListener);
    window.removeEventListener('pointerdown', this.onPointerDown);
    window.removeEventListener('pointermove', this.onPointerMove);
    window.removeEventListener('pointerup', this.onPointerUp);
    this.targetEl.removeEventListener('contextmenu', this.onContextMenu as EventListener);
  }
}
