import { TIME_LABELS, TIMES_OF_DAY, WEATHER_LABELS, type WaitChoice, type WorldClockState } from '../world/WorldClock';

const CHOICES = [
  ['dusk', '等到黄昏'],
  ['night', '等到深夜'],
  ['tomorrow', '休息至明早'],
] as const;

export interface WorldClockExtras {
  onCook?: () => void;
  onTavernCard?: () => void;
}

export class WorldClockHud {
  private readonly badge = document.createElement('button');
  private readonly overlay = document.createElement('div');
  private readonly current: HTMLElement;
  private readonly campNote: HTMLElement;
  private readonly extraWrap: HTMLElement;
  private readonly controls: HTMLButtonElement[];
  private closeCallback: (() => void) | null = null;

  constructor(
    onOpen: () => void,
    onWait: (choice: WaitChoice) => void,
    onClose: () => void,
    private readonly extras: WorldClockExtras = {},
  ) {
    this.badge.type = 'button';
    this.badge.className = 'world-clock-badge hud-btn hidden';
    this.badge.title = '等待或休整 [T]';
    this.badge.setAttribute('aria-haspopup', 'dialog');
    this.badge.addEventListener('click', onOpen);

    this.overlay.className = 'modal-overlay world-clock-overlay hidden';
    this.overlay.innerHTML = `<section class="equip-shell world-clock-shell" role="dialog" aria-modal="true" aria-labelledby="clock-heading">
      <div class="equip-header">
        <h2 id="clock-heading" class="equip-title">等待与休整</h2>
        <button type="button" class="equip-close">关闭 [ESC]</button>
      </div>
      <div class="world-clock-body">
        <p class="world-clock-current" aria-live="polite"></p>
        <p class="world-clock-note">休息一晚会进入新的一天，天气也会重新变化。</p>
        <div class="world-clock-actions">${CHOICES.map(([id, label]) => `<button type="button" class="map-node" data-wait="${id}">${label}</button>`).join('')}</div>
        <div class="world-clock-extras"></div>
      </div>
    </section>`;
    this.current = this.overlay.querySelector('.world-clock-current')!;
    this.campNote = this.overlay.querySelector('.world-clock-note')!;
    this.extraWrap = this.overlay.querySelector('.world-clock-extras')!;
    this.controls = Array.from(this.overlay.querySelectorAll<HTMLButtonElement>('[data-wait]'));
    for (const button of this.controls) button.addEventListener('click', () => onWait(button.dataset.wait as WaitChoice));
    this.overlay.querySelector('button.equip-close')?.addEventListener('click', onClose);
    this.overlay.addEventListener('pointerdown', (event) => {
      if (event.target === this.overlay) onClose();
    });
    document.body.append(this.badge, this.overlay);
  }

  get isOpen(): boolean {
    return !this.overlay.classList.contains('hidden');
  }

  refresh(state: WorldClockState, visible: boolean): void {
    const label = `第 ${state.day} 天 · ${TIME_LABELS[state.timeOfDay]} · ${WEATHER_LABELS[state.weather]}`;
    if (this.badge.textContent !== label) {
      this.badge.textContent = label;
      this.current.textContent = label;
    }
    this.badge.classList.toggle('hidden', !visible);
    if (this.isOpen) {
      const phase = TIMES_OF_DAY.indexOf(state.timeOfDay);
      for (const button of this.controls) {
        const choice = button.dataset.wait as WaitChoice;
        button.disabled = choice !== 'tomorrow' && TIMES_OF_DAY.indexOf(choice) <= phase;
      }
    }
  }

  open(state: WorldClockState, mode: 'default' | 'camp' | 'tavern' = 'default'): void {
    const oldFocus = document.activeElement;
    this.closeCallback = () => {
      if (oldFocus instanceof HTMLElement) oldFocus.focus();
    };
    this.campNote.textContent =
      mode === 'camp'
        ? '篝火会为全队恢复状态，也可以顺手生火烹饪战前料理。'
        : mode === 'tavern'
          ? '晨星酒馆提供客房休整，也可以拉上伙伴来一局 3×3 星辉酒馆棋。'
          : '休息一晚会进入新的一天，天气也会重新变化。';

    this.extraWrap.innerHTML = '';
    if (mode === 'camp' && this.extras.onCook) {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'end-btn';
      btn.textContent = '🔥 生火烹饪（荒野篝火料理）';
      btn.addEventListener('click', () => {
        this.close();
        this.extras.onCook?.();
      });
      this.extraWrap.appendChild(btn);
    } else if (mode === 'tavern' && this.extras.onTavernCard) {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'end-btn';
      btn.textContent = '🃏 来一局「3×3 星辉酒馆棋」';
      btn.addEventListener('click', () => {
        this.close();
        this.extras.onTavernCard?.();
      });
      this.extraWrap.appendChild(btn);
    }

    this.overlay.classList.remove('hidden');
    this.refresh(state, true);
    this.controls.find((button) => !button.disabled)?.focus();
  }

  close(): void {
    this.overlay.classList.add('hidden');
    this.closeCallback?.();
    this.closeCallback = null;
  }

  dispose(): void {
    this.badge.remove();
    this.overlay.remove();
  }
}
