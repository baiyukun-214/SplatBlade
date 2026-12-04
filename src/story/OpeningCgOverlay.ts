// Animated Opening Worldview CG Storybook Overlay (开场世界观动画 CG).
// Plays on first-time launch (and replayable anytime from the Title Screen!).
// Features a live 60fps procedural starfall/ember/rune canvas + 4 dramatic lore chapters
// with glowing crest transitions, parallax typography, and click/Enter/Skip controls.

interface CgScene {
  chapterTag: string;
  title: string;
  lines: string[];
  theme: 'starfall' | 'betrayal' | 'abyss' | 'awakening';
  duration: number;
}

const OPENING_SCENES: CgScene[] = [
  {
    chapterTag: 'PROLOGUE · 晨星历 412 年',
    title: '星环纪元与星辉骑士团',
    lines: [
      '晨星王国矗立于群星庇佑的高地之上，由原初星环赐予雷火与奥术之力。',
      '守护王国百年的最强战力「星辉骑士团」，曾以四位骑士之名威震四境。',
    ],
    theme: 'starfall',
    duration: 7.5,
  },
  {
    chapterTag: 'THE SHATTERED NIGHT · 三年前的碎星之夜',
    title: '王都暗影与星渊背叛',
    lines: [
      '然而三年前，贪婪的王室议会为了独吞原初星环，在虚空钟楼设下绝杀之局。',
      '星辉骑士团一夜覆灭——最强的团长在紫金星雨中力竭坠入边境深渊，生死未卜。',
    ],
    theme: 'betrayal',
    duration: 8.0,
  },
  {
    chapterTag: 'LOST MEMORY · 失落的剑锋',
    title: '沉眠三载，记忆尽碎',
    lines: [
      '三年后，一名身负重伤、彻底失忆的青年被边境奥术学者莱拉从废墟中救起。',
      '他只记得自己叫「艾什」，却不知握剑之时，体内沉睡的正是王国失传的碎星剑意。',
    ],
    theme: 'abyss',
    duration: 7.5,
  },
  {
    chapterTag: 'DAWN OF RETURN · 碎星远征启幕',
    title: '重返晨星王都，集结旧日星辉',
    lines: [
      '今夜，边境遗迹的巨型守卫突然暴走。命运的齿轮再次转动——',
      '握紧你的剑，重返晨星王都，找回布拉姆与塞拉斯，亲手改写王国的结局！',
    ],
    theme: 'awakening',
    duration: 7.5,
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

  constructor() {
    this.root = document.createElement('div');
    this.root.className = 'cg-overlay hidden';
    this.root.innerHTML = `
      <canvas class="cg-canvas"></canvas>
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
          <button type="button" class="cg-btn cg-next-btn">下一幕 [SPACE / CLICK]</button>
          <button type="button" class="cg-btn secondary cg-skip-btn">跳过片头 [ESC]</button>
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
    window.addEventListener('keydown', this.onKeyDown);

    document.body.appendChild(this.root);
    this.seedParticles();
  }

  get isActive(): boolean {
    return this.active;
  }

  play(onFinish: () => void): void {
    this.onFinish = onFinish;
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
    cb?.();
  }

  private applyScene(): void {
    const sc = OPENING_SCENES[this.sceneIdx];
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

    this.drawBackdrop(ts / 1000, dt, OPENING_SCENES[this.sceneIdx].theme);
    this.rafId = requestAnimationFrame(this.loop);
  };

  private drawBackdrop(t: number, dt: number, theme: CgScene['theme']): void {
    const w = this.canvas.width;
    const h = this.canvas.height;
    const ctx = this.ctx;

    // Rich themed sky gradient
    const grad = ctx.createRadialGradient(w * 0.5, h * 0.42, w * 0.05, w * 0.5, h * 0.5, w * 0.72);
    if (theme === 'starfall') {
      grad.addColorStop(0, '#2a3466');
      grad.addColorStop(0.55, '#121833');
      grad.addColorStop(1, '#060812');
    } else if (theme === 'betrayal') {
      grad.addColorStop(0, '#5c182a');
      grad.addColorStop(0.55, '#260b1c');
      grad.addColorStop(1, '#08050d');
    } else if (theme === 'abyss') {
      grad.addColorStop(0, '#183554');
      grad.addColorStop(0.55, '#0c1829');
      grad.addColorStop(1, '#050810');
    } else {
      grad.addColorStop(0, '#5c3c18');
      grad.addColorStop(0.5, '#24182e');
      grad.addColorStop(1, '#080712');
    }
    ctx.fillStyle = grad;
    ctx.fillRect(0, 0, w, h);

    // Rotating arcane star-ring crest in the center (HD-2D JRPG vibe)
    const cx = w * 0.5;
    const cy = h * 0.44;
    const ringR = Math.min(w, h) * 0.28;
    ctx.save();
    ctx.translate(cx, cy);
    ctx.rotate(t * (theme === 'betrayal' ? -0.22 : 0.14));
    ctx.strokeStyle =
      theme === 'betrayal'
        ? 'rgba(232, 72, 78, 0.35)'
        : theme === 'abyss'
          ? 'rgba(122, 196, 245, 0.32)'
          : 'rgba(236, 196, 83, 0.36)';
    ctx.lineWidth = Math.max(2, w * 0.002);
    ctx.setLineDash([12, 10]);
    ctx.beginPath();
    ctx.arc(0, 0, ringR, 0, Math.PI * 2);
    ctx.stroke();

    ctx.rotate(-t * 0.3);
    ctx.setLineDash([]);
    ctx.beginPath();
    for (let i = 0; i < 8; i++) {
      const ang = (i * Math.PI) / 4;
      const r = i % 2 === 0 ? ringR * 0.82 : ringR * 0.42;
      if (i === 0) ctx.moveTo(Math.cos(ang) * r, Math.sin(ang) * r);
      else ctx.lineTo(Math.cos(ang) * r, Math.sin(ang) * r);
    }
    ctx.closePath();
    ctx.stroke();
    ctx.restore();

    // Animated starfall / embers / frost motes
    const pColor =
      theme === 'betrayal' ? '#ff6a4d' : theme === 'abyss' ? '#8ad8ff' : theme === 'awakening' ? '#ffe27a' : '#ecc453';
    for (const p of this.particles) {
      if (theme === 'betrayal') {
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

      const blink = 0.55 + 0.45 * Math.sin(t * 4 + p.phase);
      ctx.globalAlpha = p.alpha * blink;
      ctx.fillStyle = pColor;
      const px = Math.floor(p.x * w);
      const py = Math.floor(p.y * h);
      const sz = Math.max(2, Math.floor(p.size * (w / 1280)));
      ctx.fillRect(px, py, sz, sz);
      if (theme === 'betrayal') {
        ctx.fillRect(px + sz, py - sz, sz, sz);
      }
    }
    ctx.globalAlpha = 1;
  }

  private readonly onKeyDown = (e: KeyboardEvent): void => {
    if (!this.active) return;
    if (e.code === 'Space' || e.code === 'Enter') {
      e.preventDefault();
      this.nextScene();
    } else if (e.code === 'Escape') {
      e.preventDefault();
      this.finish();
    }
  };

  dispose(): void {
    cancelAnimationFrame(this.rafId);
    window.removeEventListener('keydown', this.onKeyDown);
    this.root.remove();
  }
}
