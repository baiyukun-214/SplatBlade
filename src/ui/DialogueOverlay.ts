// Cinematic JRPG Dialogue Overlay:
// - Letterbox bars + dual left/right character portraits (active speaker pops bright)
// - Typewriter text + unlock banners ("NEW PARTY MEMBER") + branching story choices
// - Graceful monogram fallback if /portraits/ash.jpg or /portraits/lyra.jpg aren't saved yet

import { CHARACTERS, type CharacterId, type DialogueChoice, type DialogueLine } from '../story/StoryData';

export interface DialogueCallbacks {
  onLineChange?: (line: DialogueLine, index: number) => void;
  onChoice?: (choice: DialogueChoice) => void;
  onComplete: () => void;
}

export class DialogueOverlay {
  private readonly root: HTMLDivElement;
  private readonly leftWrap: HTMLDivElement;
  private readonly rightWrap: HTMLDivElement;
  private readonly leftImg: HTMLImageElement;
  private readonly rightImg: HTMLImageElement;
  private readonly bannerEl: HTMLDivElement;
  private readonly speakerEl: HTMLDivElement;
  private readonly textEl: HTMLDivElement;
  private readonly choicesEl: HTMLDivElement;
  private readonly nextHintEl: HTMLDivElement;
  private readonly flashEl: HTMLDivElement;
  private flashAnimation: Animation | null = null;

  private queue: DialogueLine[] = [];
  private index = 0;
  private current: DialogueLine | null = null;
  private revealed = 0;
  private typing = false;
  private typeTimer = 0;
  private lineElapsed = 0;
  private active = false;
  private cb: DialogueCallbacks | null = null;

  constructor() {
    this.root = document.createElement('div');
    this.root.className = 'dialogue-overlay hidden';
    this.root.innerHTML = `
      <div class="dialogue-flash" aria-hidden="true"></div>
      <div class="letterbox top"></div>
      <div class="letterbox bottom"></div>
      <div class="dialogue-banner hidden"></div>
      <div class="portrait-stage">
        <div class="portrait-slot left hidden">
          <img class="portrait-img" alt="" />
          <div class="portrait-fallback">ASH</div>
        </div>
        <div class="portrait-slot right hidden">
          <img class="portrait-img" alt="" />
          <div class="portrait-fallback">LYRA</div>
        </div>
      </div>
      <div class="dialogue-box">
        <div class="dialogue-top">
          <div class="dialogue-speaker"></div>
          <button type="button" class="dialogue-skip">跳过 [ESC]</button>
        </div>
        <div class="dialogue-text"></div>
        <div class="dialogue-choices hidden"></div>
        <div class="dialogue-next">点击或按 SPACE / ENTER 继续 ▼</div>
      </div>
    `;

    this.leftWrap = this.root.querySelector('.portrait-slot.left')!;
    this.rightWrap = this.root.querySelector('.portrait-slot.right')!;
    this.leftImg = this.leftWrap.querySelector('img')!;
    this.rightImg = this.rightWrap.querySelector('img')!;
    this.bannerEl = this.root.querySelector('.dialogue-banner')!;
    this.speakerEl = this.root.querySelector('.dialogue-speaker')!;
    this.textEl = this.root.querySelector('.dialogue-text')!;
    this.choicesEl = this.root.querySelector('.dialogue-choices')!;
    this.nextHintEl = this.root.querySelector('.dialogue-next')!;
    this.flashEl = this.root.querySelector('.dialogue-flash')!;

    for (const img of [this.leftImg, this.rightImg]) {
      img.addEventListener('error', () => {
        img.classList.add('broken');
      });
      img.addEventListener('load', () => {
        img.classList.remove('broken');
      });
    }

    this.root.querySelector('.dialogue-box')?.addEventListener('click', (e) => {
      if ((e.target as HTMLElement).closest('button')) return;
      this.advance();
    });
    this.root.querySelector('.dialogue-skip')?.addEventListener('click', () => this.skip());

    document.body.appendChild(this.root);
  }

  get isOpen(): boolean {
    return this.active;
  }

  play(script: DialogueLine[], cb: DialogueCallbacks): void {
    this.queue = [...script];
    this.index = 0;
    this.cb = cb;
    this.active = true;
    this.root.classList.remove('hidden');
    this.leftWrap.classList.add('hidden');
    this.rightWrap.classList.add('hidden');
    this.showLine(0);
  }

  update(dt: number): void {
    if (!this.active || !this.current) return;
    const wasHeld = this.held;
    this.lineElapsed += dt;
    if (this.typing) {
      this.typeTimer += dt * 42;
      const nextChars = Math.min(this.current.text.length, Math.floor(this.typeTimer));
      if (nextChars !== this.revealed) {
        this.revealed = nextChars;
        this.textEl.textContent = this.current.text.slice(0, this.revealed);
      }
      if (this.revealed >= this.current.text.length) this.revealText();
    }
    if (wasHeld && !this.held && !this.typing) this.updateAdvanceControls();
  }

  advance(): void {
    if (!this.active || !this.current) return;
    if (this.typing) {
      this.revealText();
      return;
    }
    if (this.held || this.current.choices?.length) return;
    if (this.index + 1 < this.queue.length) {
      this.showLine(this.index + 1);
    } else {
      this.close();
    }
  }

  skip(): void {
    if (!this.active) return;
    for (let i = this.index; i < this.queue.length; i++) {
      const line = this.queue[i];
      if (line.choices?.length) {
        if (i !== this.index) this.showLine(i);
        this.lineElapsed = line.hold ?? 0;
        this.revealText();
        return;
      }
    }
    this.close();
  }

  flash(intensity = 0.7): void {
    if (!this.active) return;
    this.flashAnimation?.cancel();
    const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    if (reducedMotion) return;
    this.flashAnimation = this.flashEl.animate(
      [{ opacity: Math.max(0, Math.min(intensity, 0.72)) }, { opacity: 0 }],
      { duration: 340, easing: 'ease-out' },
    );
  }

  cancel(): void {
    if (this.active) this.close(false);
  }

  private get held(): boolean {
    return this.lineElapsed < (this.current?.hold ?? 0);
  }

  private revealText(): void {
    if (!this.current) return;
    this.revealed = this.current.text.length;
    this.textEl.textContent = this.current.text;
    this.typing = false;
    this.updateAdvanceControls();
  }

  private updateAdvanceControls(): void {
    this.nextHintEl.classList.toggle('hidden', this.held || Boolean(this.current?.choices?.length));
    if (!this.held) this.renderChoicesIfAny();
  }

  private showLine(idx: number): void {
    this.index = idx;
    const line = this.queue[idx];
    this.current = line;
    this.revealed = 0;
    this.typeTimer = 0;
    this.lineElapsed = 0;
    this.typing = true;

    this.cb?.onLineChange?.(line, idx);
    this.root.dataset.mood = line.camera?.mood ?? 'normal';

    this.speakerEl.textContent = line.name;
    this.textEl.textContent = '';
    this.choicesEl.innerHTML = '';
    this.choicesEl.classList.add('hidden');
    this.nextHintEl.classList.remove('hidden');

    if (line.banner) {
      this.bannerEl.textContent = line.banner;
      this.bannerEl.classList.remove('hidden');
    } else {
      this.bannerEl.classList.add('hidden');
    }

    // Update portraits
    this.leftWrap.classList.remove('speaking');
    this.rightWrap.classList.remove('speaking');
    const EXTRA_SPEAKERS: Record<'kael' | 'sera', { name: string; title: string; portrait: string }> = {
      kael: { name: '凯尔', title: '苍风游侠 · 荒野斥候', portrait: '/portraits/kael.jpg' },
      sera: { name: '塞拉', title: '晨星圣骑士 · 王城护卫长', portrait: '/portraits/sera.jpg' },
    };
    if (
      line.speaker === 'ash' ||
      line.speaker === 'lyra' ||
      line.speaker === 'bram' ||
      line.speaker === 'silas' ||
      line.speaker === 'kael' ||
      line.speaker === 'sera'
    ) {
      const prof =
        line.speaker === 'kael' || line.speaker === 'sera'
          ? EXTRA_SPEAKERS[line.speaker]
          : CHARACTERS[line.speaker as CharacterId];
      const wrap = line.side === 'left' ? this.leftWrap : this.rightWrap;
      const img = line.side === 'left' ? this.leftImg : this.rightImg;
      const fb = wrap.querySelector('.portrait-fallback') as HTMLDivElement;
      img.classList.remove('broken');
      if (img.getAttribute('src') !== prof.portrait) {
        img.src = prof.portrait;
      }
      fb.textContent = `${prof.name} · ${prof.title}`;
      wrap.classList.remove('hidden');
      wrap.classList.add('speaking');
    }
  }

  private renderChoicesIfAny(): void {
    if (!this.current?.choices?.length || !this.choicesEl.classList.contains('hidden')) return;
    this.nextHintEl.classList.add('hidden');
    this.choicesEl.innerHTML = '';
    this.choicesEl.classList.remove('hidden');

    for (const ch of this.current.choices) {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'choice-btn';
      btn.innerHTML = `<span class="choice-title">${ch.label}</span><span class="choice-sub">${ch.sub}</span>`;
      btn.addEventListener('click', () => {
        if (!this.active || !this.current?.choices?.includes(ch)) return;
        this.cb?.onChoice?.(ch);
        if (ch.followUp.length > 0) {
          this.queue = [...ch.followUp];
          this.showLine(0);
        } else {
          this.close();
        }
      });
      this.choicesEl.appendChild(btn);
    }
  }

  private close(notify = true): void {
    this.active = false;
    this.current = null;
    this.flashAnimation?.cancel();
    this.flashAnimation = null;
    this.root.classList.add('hidden');
    this.bannerEl.classList.add('hidden');
    const done = this.cb?.onComplete;
    this.cb = null;
    if (notify) done?.();
  }

  dispose(): void {
    this.cancel();
    this.root.remove();
  }
}
