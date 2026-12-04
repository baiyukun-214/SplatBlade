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

  private queue: DialogueLine[] = [];
  private index = 0;
  private current: DialogueLine | null = null;
  private revealed = 0;
  private typing = false;
  private typeTimer = 0;
  private active = false;
  private cb: DialogueCallbacks | null = null;

  constructor() {
    this.root = document.createElement('div');
    this.root.className = 'dialogue-overlay hidden';
    this.root.innerHTML = `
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
    if (!this.active || !this.typing || !this.current) return;
    this.typeTimer += dt * 42;
    const nextChars = Math.min(this.current.text.length, Math.floor(this.typeTimer));
    if (nextChars !== this.revealed) {
      this.revealed = nextChars;
      this.textEl.textContent = this.current.text.slice(0, this.revealed);
    }
    if (this.revealed >= this.current.text.length) {
      this.typing = false;
      this.renderChoicesIfAny();
    }
  }

  advance(): void {
    if (!this.active || !this.current) return;
    if (this.typing) {
      this.revealed = this.current.text.length;
      this.textEl.textContent = this.current.text;
      this.typing = false;
      this.renderChoicesIfAny();
      return;
    }
    // Wait for explicit click if choices are displayed
    if (this.current.choices && this.current.choices.length > 0) return;

    if (this.index + 1 < this.queue.length) {
      this.showLine(this.index + 1);
    } else {
      this.close();
    }
  }

  skip(): void {
    if (!this.active) return;
    // If there is an unresolved choice in the remaining queue, jump directly to it so player still gets their loot!
    for (let i = this.index; i < this.queue.length; i++) {
      if (this.queue[i].choices && this.queue[i].choices!.length > 0) {
        this.showLine(i);
        this.revealed = this.queue[i].text.length;
        this.textEl.textContent = this.queue[i].text;
        this.typing = false;
        this.renderChoicesIfAny();
        return;
      }
    }
    this.close();
  }

  private showLine(idx: number): void {
    this.index = idx;
    const line = this.queue[idx];
    this.current = line;
    this.revealed = 0;
    this.typeTimer = 0;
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
    if (line.speaker === 'ash' || line.speaker === 'lyra' || line.speaker === 'bram' || line.speaker === 'silas') {
      const prof = CHARACTERS[line.speaker as CharacterId];
      const wrap = line.side === 'left' ? this.leftWrap : this.rightWrap;
      const img = line.side === 'left' ? this.leftImg : this.rightImg;
      const fb = wrap.querySelector('.portrait-fallback') as HTMLDivElement;
      if (img.getAttribute('src') !== prof.portrait) {
        img.src = prof.portrait;
      }
      fb.textContent = `${prof.name} · ${prof.title}`;
      wrap.classList.remove('hidden');
      wrap.classList.add('speaking');
    }
  }

  private renderChoicesIfAny(): void {
    if (!this.current?.choices || this.current.choices.length === 0) return;
    this.nextHintEl.classList.add('hidden');
    this.choicesEl.innerHTML = '';
    this.choicesEl.classList.remove('hidden');

    for (const ch of this.current.choices) {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'choice-btn';
      btn.innerHTML = `<span class="choice-title">${ch.label}</span><span class="choice-sub">${ch.sub}</span>`;
      btn.addEventListener('click', () => {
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

  private close(): void {
    this.active = false;
    this.current = null;
    this.root.classList.add('hidden');
    this.bannerEl.classList.add('hidden');
    const done = this.cb?.onComplete;
    this.cb = null;
    done?.();
  }

  dispose(): void {
    this.root.remove();
  }
}
