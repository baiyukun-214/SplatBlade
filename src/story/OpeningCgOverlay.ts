// Shows the South Gate and the fourth bell before the present-day prologue.

interface CgScene {
  chapterTag: string;
  title: string;
  lines: string[];
  theme: 'gate' | 'bell';
  duration: number;
}

const FOURTH_BELL_AT = 0.9;

const OPENING_SCENES: CgScene[] = [
  {
    chapterTag: '三年前 · 碎星之夜',
    title: '南门',
    lines: [
      '「再抬一寸。」门外的女人把女儿往缝里推。',
      '铁闸贴着她们的手落下。孩子的白围巾留在门内。',
    ],
    theme: 'gate',
    duration: 7.0,
  },
  {
    chapterTag: '晨星王都 · 封门令',
    title: '第四声',
    lines: [
      '公示的封门令还钉在墙上，末尾签着「艾什」。',
      '第三声刚过，钟砸裂了街心的石板。城里又响了一声。',
    ],
    theme: 'bell',
    duration: 8.5,
  },
];

interface CgParticle {
  x: number;
  y: number;
  vx: number;
  vy: number;
  size: number;
  alpha: number;
  phase: number;
}

export class OpeningCgOverlay {
  private readonly root: HTMLDivElement;
  private readonly canvas: HTMLCanvasElement;
  private readonly ctx: CanvasRenderingContext2D;
  private readonly tagEl: HTMLDivElement;
  private readonly titleEl: HTMLDivElement;
  private readonly textEl: HTMLDivElement;
  private readonly progressEl: HTMLDivElement;

  private active = false;
  private sceneIdx = 0;
  private sceneTime = 0;
  private rafId = 0;
  private lastTs = 0;
  private particles: CgParticle[] = [];
  private onFinish: (() => void) | null = null;
  private onFourthBell: (() => void) | undefined;
  private playedFourthBell = false;
  private reducedMotion = false;

  constructor() {
    this.root = document.createElement('div');
    this.root.className = 'cg-overlay hidden';
    this.root.innerHTML = `
      <div class="cg-painting" aria-hidden="true"></div>
      <canvas class="cg-canvas"></canvas>
      <div class="cg-writ" aria-hidden="true"><small>晨星王室 · 军令副本</small><strong>南门封缄令</strong><p>第三声钟响，落闸。<br>天亮前，任何人不得启门。</p><span>执令官　艾什</span></div>
      <div class="cg-vignette"></div>
      <div class="cg-letterbox top"></div>
      <div class="cg-letterbox bottom"></div>
      <div class="cg-stage">
        <div class="cg-tag"></div>
        <div class="cg-title"></div>
        <div class="cg-text"></div>
      </div>
      <div class="cg-controls">
        <div class="cg-dots"></div>
        <div class="cg-btns">
          <button type="button" class="cg-btn cg-next-btn">下一幕　›</button>
          <button type="button" class="cg-btn secondary cg-skip-btn">跳过片头</button>
        </div>
      </div>
    `;

    this.canvas = this.root.querySelector('.cg-canvas')!;
    this.ctx = this.canvas.getContext('2d')!;
    this.tagEl = this.root.querySelector('.cg-tag')!;
    this.titleEl = this.root.querySelector('.cg-title')!;
    this.textEl = this.root.querySelector('.cg-text')!;
    this.progressEl = this.root.querySelector('.cg-dots')!;

    this.root.querySelector('.cg-next-btn')?.addEventListener('click', (e) => {
      e.stopPropagation();
      this.nextScene();
    });
    this.root.querySelector('.cg-skip-btn')?.addEventListener('click', (e) => {
      e.stopPropagation();
      this.finish();
    });
    this.root.addEventListener('click', () => this.nextScene());
    window.addEventListener('keydown', this.onKeyDown, true);

    document.body.appendChild(this.root);
    this.seedParticles();
  }

  get isActive(): boolean {
    return this.active;
  }

  play(onFinish: () => void, onFourthBell?: () => void): void {
    cancelAnimationFrame(this.rafId);
    this.onFinish = onFinish;
    this.onFourthBell = onFourthBell;
    this.playedFourthBell = false;
    this.reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    this.active = true;
    this.sceneIdx = 0;
    this.sceneTime = 0;
    this.root.classList.remove('hidden');
    this.resizeCanvas();
    this.applyScene();
    this.lastTs = performance.now();
    this.loop(this.lastTs);
  }

  private nextScene(): void {
    if (!this.active) return;
    if (this.sceneIdx < OPENING_SCENES.length - 1) {
      this.sceneIdx++;
      this.sceneTime = 0;
      this.applyScene();
    } else {
      this.finish();
    }
  }

  private finish(): void {
    if (!this.active) return;
    this.active = false;
    cancelAnimationFrame(this.rafId);
    this.root.classList.add('hidden');
    const cb = this.onFinish;
    this.onFinish = null;
    this.onFourthBell = undefined;
    cb?.();
  }

  private applyScene(): void {
    const sc = OPENING_SCENES[this.sceneIdx];
    this.root.dataset.scene = sc.theme;
    this.tagEl.textContent = sc.chapterTag;
    this.titleEl.textContent = sc.title;
    this.textEl.innerHTML = sc.lines.map((l) => `<p>${l}</p>`).join('');
    this.progressEl.innerHTML = OPENING_SCENES.map(
      (_, i) => `<span class="cg-dot ${i === this.sceneIdx ? 'active' : i < this.sceneIdx ? 'done' : ''}"></span>`,
    ).join('');
    // Trigger CSS reveal animation
    const stage = this.root.querySelector<HTMLElement>('.cg-stage');
    if (stage) {
      stage.classList.remove('anim');
      void stage.offsetWidth;
      stage.classList.add('anim');
    }
  }

  private seedParticles(): void {
    this.particles = [];
    for (let i = 0; i < 85; i++) {
      this.particles.push({
        x: Math.random(),
        y: Math.random(),
        vx: (Math.random() - 0.5) * 0.04,
        vy: -0.02 - Math.random() * 0.08,
        size: 1.5 + Math.random() * 3,
        alpha: 0.3 + Math.random() * 0.7,
        phase: Math.random() * Math.PI * 2,
      });
    }
  }

  private resizeCanvas(): void {
    const dpr = Math.min(2, window.devicePixelRatio || 1);
    this.canvas.width = Math.max(1, Math.floor(window.innerWidth * dpr));
    this.canvas.height = Math.max(1, Math.floor(window.innerHeight * dpr));
  }

  private readonly loop = (ts: number): void => {
    if (!this.active) return;
    const dt = Math.min(0.05, (ts - this.lastTs) / 1000);
    this.lastTs = ts;
    this.sceneTime += dt;

    const sc = OPENING_SCENES[this.sceneIdx];
    if (this.sceneTime >= sc.duration) {
      this.nextScene();
      if (!this.active) return;
    }

    const { theme } = OPENING_SCENES[this.sceneIdx];
    if (theme === 'bell' && !this.playedFourthBell && this.sceneTime >= FOURTH_BELL_AT) {
      this.playedFourthBell = true;
      this.onFourthBell?.();
    }
    this.drawBackdrop(ts / 1000, dt, theme);
    this.rafId = requestAnimationFrame(this.loop);
  };

  private drawBackdrop(t: number, dt: number, theme: CgScene['theme']): void {
    const w = this.canvas.width;
    const h = this.canvas.height;
    const ctx = this.ctx;

    const isBell = theme === 'bell';
    ctx.clearRect(0, 0, w, h);
    const elapsed = this.sceneTime - FOURTH_BELL_AT;
    if (isBell && !this.reducedMotion && elapsed >= 0 && elapsed < .85) {
      const light = ctx.createRadialGradient(w*.72,h*.43,0,w*.72,h*.43,w*.5);
      light.addColorStop(0, 'rgba(238,175,113,' + .21*(1-elapsed/.85) + ')');
      light.addColorStop(1, 'rgba(238,175,113,0)');
      ctx.fillStyle = light;
      ctx.fillRect(0,0,w,h);
    }
    const particleColor = isBell ? '#ff7855' : '#96bfe6';
    if (this.reducedMotion) dt = 0;
    for (const p of this.particles) {
      if (isBell) {
        p.x -= 0.06 * dt;
        p.y += 0.14 * dt;
      } else {
        p.x += p.vx * dt;
        p.y += p.vy * dt;
      }
      if (p.y < -0.05) p.y = 1.05;
      if (p.y > 1.05) p.y = -0.05;
      if (p.x < -0.05) p.x = 1.05;
      if (p.x > 1.05) p.x = -0.05;

      const blink = this.reducedMotion ? 0.6 : 0.55 + 0.45 * Math.sin(t * 4 + p.phase);
      ctx.globalAlpha = p.alpha * blink;
      ctx.fillStyle = particleColor;
      const px = Math.floor(p.x * w);
      const py = Math.floor(p.y * h);
      const sz = Math.max(2, Math.floor(p.size * (w / 1280)));
      ctx.fillRect(px, py, sz, sz);
      if (isBell) {
        ctx.fillRect(px + sz, py - sz, sz, sz);
      }
    }
    ctx.globalAlpha = 1;
  }

  private readonly onKeyDown = (e: KeyboardEvent): void => {
    if (!this.active) return;
    if (e.code !== 'Space' && e.code !== 'Enter' && e.code !== 'Escape') return;
    e.preventDefault();
    e.stopImmediatePropagation();
    if (e.repeat) return;
    if (e.code === 'Escape') this.finish();
    else this.nextScene();
  };

  dispose(): void {
    cancelAnimationFrame(this.rafId);
    window.removeEventListener('keydown', this.onKeyDown, true);
    this.root.remove();
  }
}
