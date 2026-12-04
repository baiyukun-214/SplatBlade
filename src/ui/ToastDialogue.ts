// Non-blocking bottom-center JRPG combat/exploration voice toast bar.
// Shows party banter, Boss callouts, and memory shard whispers without
// pausing the game or locking player controls. Self-contained styling.

import { CHARACTERS, type CharacterId } from '../story/StoryData';

export interface VoiceToast {
  speaker: CharacterId | 'narrator';
  name?: string;
  text: string;
  duration?: number;
}

const STYLE_ID = 'splatblade-toast-dialogue-style';

function ensureStyles(): void {
  if (document.getElementById(STYLE_ID)) return;
  const style = document.createElement('style');
  style.id = STYLE_ID;
  style.textContent = `
    .voice-toast-wrap {
      position: fixed;
      left: 50%;
      bottom: 84px;
      transform: translateX(-50%) translateY(10px);
      z-index: 22;
      display: flex;
      align-items: center;
      gap: 12px;
      max-width: min(640px, 86vw);
      padding: 8px 16px 8px 10px;
      background: rgba(12, 14, 22, 0.9);
      border: 2px solid #454956;
      border-left: 4px solid #ecc453;
      box-shadow: 0 4px 0 #0a0a12;
      pointer-events: none;
      opacity: 0;
      transition: opacity 220ms ease, transform 220ms ease;
      font-family: ui-monospace, 'SF Mono', Menlo, Consolas, monospace;
    }
    .voice-toast-wrap.visible {
      opacity: 1;
      transform: translateX(-50%) translateY(0);
    }
    .voice-toast-avatar {
      width: 44px;
      height: 44px;
      border: 1px solid #ecc453;
      background: #0a0a12;
      object-fit: cover;
      object-position: top center;
      flex-shrink: 0;
    }
    .voice-toast-avatar.hidden {
      display: none;
    }
    .voice-toast-body {
      display: flex;
      flex-direction: column;
      gap: 2px;
    }
    .voice-toast-name {
      font-size: 11px;
      font-weight: 700;
      color: #ecc453;
      letter-spacing: 0.08em;
    }
    .voice-toast-text {
      font-size: 13px;
      color: #e6e8ee;
      line-height: 1.45;
      text-shadow: 1px 1px 0 #0a0a12;
    }
  `;
  document.head.appendChild(style);
}

export class ToastDialogue {
  private readonly root: HTMLDivElement;
  private readonly avatarEl: HTMLImageElement;
  private readonly nameEl: HTMLDivElement;
  private readonly textEl: HTMLDivElement;

  private readonly queue: VoiceToast[] = [];
  private activeTimer = 0;

  constructor() {
    ensureStyles();
    this.root = document.createElement('div');
    this.root.className = 'voice-toast-wrap';
    this.root.innerHTML = `
      <img class="voice-toast-avatar" alt="" />
      <div class="voice-toast-body">
        <div class="voice-toast-name"></div>
        <div class="voice-toast-text"></div>
      </div>
    `;
    this.avatarEl = this.root.querySelector('.voice-toast-avatar')!;
    this.nameEl = this.root.querySelector('.voice-toast-name')!;
    this.textEl = this.root.querySelector('.voice-toast-text')!;
    document.body.appendChild(this.root);
  }

  /** Enqueues a non-blocking voice toast (optional `priority` interrupts current toast). */
  say(toast: VoiceToast, priority = false): void {
    if (priority) {
      this.queue.length = 0;
      this.activeTimer = 0;
    }
    this.queue.push(toast);
    if (this.activeTimer <= 0) this.popNext();
  }

  clear(): void {
    this.queue.length = 0;
    this.activeTimer = 0;
    this.root.classList.remove('visible');
  }

  update(dt: number): void {
    if (this.activeTimer <= 0) return;
    this.activeTimer -= dt;
    if (this.activeTimer <= 0) {
      if (this.queue.length > 0) {
        this.popNext();
      } else {
        this.root.classList.remove('visible');
      }
    }
  }

  dispose(): void {
    this.root.remove();
  }

  private popNext(): void {
    const next = this.queue.shift();
    if (!next) {
      this.root.classList.remove('visible');
      return;
    }
    if (next.speaker === 'narrator') {
      this.avatarEl.classList.add('hidden');
      this.nameEl.textContent = next.name ?? '星渊残响';
      this.root.style.borderLeftColor = '#8b909c';
    } else {
      const prof = CHARACTERS[next.speaker];
      this.avatarEl.src = prof.portrait;
      this.avatarEl.classList.remove('hidden');
      this.nameEl.textContent = next.name ?? prof.name;
      this.root.style.borderLeftColor = prof.accentColor;
    }
    this.textEl.textContent = next.text;
    this.activeTimer = next.duration ?? 3.6;
    this.root.classList.add('visible');
  }
}
