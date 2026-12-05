// Title-sequence CG before the present-day prologue: painted stills, typography, fourth-bell cue.

interface CgScene {
  chapterTag: string;
  title: string;
  lines: string[];
  theme: 'gate' | 'scarf' | 'bell';
  duration: number;
}

const FOURTH_BELL_AT = 1.05;

const OPENING_SCENES: CgScene[] = [
  {
    chapterTag: '三年前 · 碎星之夜',
    title: '南门',
    lines: [
      '「再抬一寸。」门外的女人把女儿往缝里推。',
      '铁闸还在往下落。守城灯一盏盏灭了。',
    ],
    theme: 'gate',
    duration: 7.2,
  },
  {
    chapterTag: '三年前 · 碎星之夜',
    title: '白围巾',
    lines: [
      '铁闸贴着她们的手落下。',
      '孩子的白围巾留在门内。风把它吹到石阶上，像一道没写完的签名。',
    ],
    theme: 'scarf',
    duration: 6.8,
  },
  {
    chapterTag: '晨星王都 · 封门令',
    title: '第四声',
    lines: [
      '公示的封门令还钉在墙上，末尾签着「艾什」。',
      '第三声刚过，钟砸裂了街心的石板。城里又响了一声。',
    ],
    theme: 'bell',
    duration: 8.8,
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
  private readonly painting: HTMLDivElement;
  private readonly tagEl: HTMLDivElement;
  private readonly titleEl: HTMLDivElement;
  private readonly textEl: HTMLDivElement;
  private readonly progressEl: HTMLDivElement;
  private readonly writEl: HTMLElement;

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
  private transitioning = false;
  private transitionT = 0;

  constructor() {
    this.root = document.createElement('div');
    this.root.className = 'cg-overlay hidden';
    this.root.innerHTML = `
      <div class="cg-painting" aria-hidden="true"></div>
      <div class="cg-mist-layer" aria-hidden="true"></div>
      <canvas class="cg-canvas"></canvas>
      <div class="cg-scarf" aria-hidden="true"></div>
      <div class="cg-writ" aria-hidden="true">
        <small>晨星王室 · 军令副本</small>
        <strong>南门封缄令</strong>
        <p>第三声钟响，落闸。<br>天亮前，任何人不得启门。</p>
        <span>执令官　艾什</span>
      </div>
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
    this.painting = this.root.querySelector('.cg-painting')!;
    this.tagEl = this.root.querySelector('.cg-tag')!;
    this.titleEl = this.root.querySelector('.cg-title')!;
    this.textEl = this.root.querySelector('.cg-text')!;
    this.progressEl = this.root.querySelector('.cg-dots')!;
    this.writEl = this.root.querySelector('.cg-writ')!;

    this.root.querySelector('.cg-next-btn')?.addEventListener('click', (e) => {
      e.stopPropagation();
      this.nextScene();
    });
    this.root.querySelector('.cg-skip-btn')?.addEventListener('click', (e) => {
      e.stopPropagation();
      this.finish();
    });
    this.root.addEventListener('click', (e) => {
      if ((e.target as HTMLElement).closest('.cg-btn')) return;
      this.nextScene();
    });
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
    this.transitioning = false;
    this.transitionT = 0;
    this.root.classList.remove('hidden', 'cg-crossfade');
    this.resizeCanvas();
    this.applyScene(true);
    this.lastTs = performance.now();
    this.loop(this.lastTs);
  }

  private nextScene(): void {
    if (!this.active || this.transitioning) return;
    if (this.sceneIdx < OPENING_SCENES.length - 1) {
      if (this.reducedMotion) {
        this.sceneIdx++;
        this.sceneTime = 0;
        this.applyScene(true);
        return;
      }
      this.transitioning = true;
      this.transitionT = 0;
      this.root.classList.add('cg-crossfade');
    } else {
      this.finish();
    }
  }

  private finish(): void {
    if (!this.active) return;
    this.active = false;
    this.transitioning = false;
    cancelAnimationFrame(this.rafId);
    this.root.classList.add('hidden');
    this.root.classList.remove('cg-crossfade');
    const cb = this.onFinish;
    this.onFinish = null;
    this.onFourthBell = undefined;
    cb?.();
  }

  private applyScene(animate: boolean): void {
    const sc = OPENING_SCENES[this.sceneIdx];
    this.root.dataset.scene = sc.theme;
    this.tagEl.textContent = sc.chapterTag;
    this.titleEl.textContent = sc.title;
    this.textEl.innerHTML = sc.lines.map((l) => `<p>${l}</p>`).join('');
    this.progressEl.innerHTML = OPENING_SCENES.map(
      (_, i) => `<span class="cg-dot ${i === this.sceneIdx ? 'active' : i < this.sceneIdx ? 'done' : ''}"></span>`,
    ).join('');
    this.writEl.classList.toggle('cg-writ--show', sc.theme === 'bell');
    if (animate) {
      const stage = this.root.querySelector<HTMLElement>('.cg-stage');
      if (stage) {
        stage.classList.remove('anim');
        void stage.offsetWidth;
        stage.classList.add('anim');
      }
      this.painting.classList.remove('cg-paint-in');
      void this.painting.offsetWidth;
      this.painting.classList.add('cg-paint-in');
    }
  }

  private seedParticles(): void {
    this.particles = [];
    for (let i = 0; i < 96; i++) {
      this.particles.push({
        x: Math.random(),
        y: Math.random(),
        vx: (Math.random() - 0.5) * 0.04,
        vy: -0.02 - Math.random() * 0.08,
        size: 1.5 + Math.random() * 3,
        alpha: 0.28 + Math.random() * 0.7,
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

    if (this.transitioning) {
      this.transitionT += dt;
      if (this.transitionT >= 0.45) {
        this.sceneIdx++;
        this.sceneTime = 0;
        this.applyScene(true);
        this.root.classList.remove('cg-crossfade');
        this.transitioning = false;
      }
    } else {
      this.sceneTime += dt;
      const sc = OPENING_SCENES[this.sceneIdx];
      if (this.sceneTime >= sc.duration) {
        this.nextScene();
        if (!this.active) return;
      }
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
    ctx.clearRect(0, 0, w, h);

    // Soft painted overlays so still photos read like CG plates.
    if (theme === 'gate' || theme === 'scarf') {
      const night = ctx.createLinearGradient(0, 0, 0, h);
      night.addColorStop(0, 'rgba(18, 28, 52, 0.18)');
      night.addColorStop(0.55, 'rgba(8, 10, 18, 0.05)');
      night.addColorStop(1, 'rgba(6, 8, 14, 0.55)');
      ctx.fillStyle = night;
      ctx.fillRect(0, 0, w, h);
      // Gate teeth silhouette
      ctx.globalAlpha = theme === 'gate' ? 0.22 : 0.12;
      ctx.fillStyle = '#0a0c14';
      const barW = w * 0.028;
      for (let i = 0; i < 11; i++) {
        const x = w * 0.18 + i * barW * 2.15;
        ctx.fillRect(x, h * 0.18, barW, h * 0.55);
      }
      ctx.globalAlpha = 1;
    }

    if (theme === 'scarf') {
      // Drifting scarf ribbon
      ctx.save();
      ctx.globalAlpha = 0.72;
      ctx.strokeStyle = '#f4efe6';
      ctx.lineWidth = Math.max(3, w * 0.004);
      ctx.beginPath();
      const sx = w * 0.42;
      const sy = h * 0.58;
      ctx.moveTo(sx, sy);
      for (let i = 1; i <= 18; i++) {
        const u = i / 18;
        ctx.lineTo(
          sx + u * w * 0.22 + Math.sin(t * 1.6 + i * 0.45) * w * 0.012,
          sy - u * h * 0.18 + Math.cos(t * 1.2 + i * 0.35) * h * 0.01,
        );
      }
      ctx.stroke();
      ctx.restore();
    }

    if (theme === 'bell') {
      const elapsed = this.sceneTime - FOURTH_BELL_AT;
      if (!this.reducedMotion && elapsed >= 0 && elapsed < 0.95) {
        const light = ctx.createRadialGradient(w * 0.72, h * 0.43, 0, w * 0.72, h * 0.43, w * 0.55);
        light.addColorStop(0, `rgba(238,175,113,${0.28 * (1 - elapsed / 0.95)})`);
        light.addColorStop(1, 'rgba(238,175,113,0)');
        ctx.fillStyle = light;
        ctx.fillRect(0, 0, w, h);
      }
      // Shock rings
      if (!this.reducedMotion && elapsed >= 0 && elapsed < 1.4) {
        ctx.strokeStyle = `rgba(255, 170, 110, ${0.35 * (1 - elapsed / 1.4)})`;
        ctx.lineWidth = 3;
        const r = (0.08 + elapsed * 0.35) * Math.min(w, h);
        ctx.beginPath();
        ctx.arc(w * 0.72, h * 0.43, r, 0, Math.PI * 2);
        ctx.stroke();
      }
    }

    const particleColor = theme === 'bell' ? '#ff7855' : theme === 'scarf' ? '#e8e0d2' : '#96bfe6';
    const motionDt = this.reducedMotion ? 0 : dt;
    for (const p of this.particles) {
      if (theme === 'bell') {
        p.x -= 0.06 * motionDt;
        p.y += 0.14 * motionDt;
      } else if (theme === 'scarf') {
        p.x += p.vx * motionDt * 0.7;
        p.y += (p.vy * 0.35 - 0.01) * motionDt;
      } else {
        p.x += p.vx * motionDt;
        p.y += p.vy * motionDt;
      }
      if (p.y < -0.05) p.y = 1.05;
      if (p.y > 1.05) p.y = -0.05;
      if (p.x < -0.05) p.x = 1.05;
      if (p.x > 1.05) p.x = -0.05;

      const blink = this.reducedMotion ? 0.6 : 0.55 + 0.45 * Math.sin(t * 4 + p.phase);
      ctx.globalAlpha = p.alpha * blink * (theme === 'scarf' ? 0.65 : 1);
      ctx.fillStyle = particleColor;
      const px = Math.floor(p.x * w);
      const py = Math.floor(p.y * h);
      const sz = Math.max(2, Math.floor(p.size * (w / 1280)));
      ctx.fillRect(px, py, sz, sz);
      if (theme === 'bell') ctx.fillRect(px + sz, py - sz, sz, sz);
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
