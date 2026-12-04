// Live interactive Canvas 2D FX layer for the JRPG Title Screen:
// - Smooth mouse parallax on the background key art (3D depth feel!)
// - 55 rising golden-crimson embers swaying in the twilight breeze
// - 42 twinkling starry-sky motes + occasional golden shooting star streaking across the upper-left sky
// Automatically pauses when the Title Screen is hidden (zero runtime cost during gameplay).

interface Ember {
  x: number;
  y: number;
  vx: number;
  vy: number;
  size: number;
  phase: number;
  alpha: number;
  hot: boolean;
}

interface Star {
  x: number;
  y: number;
  size: number;
  phase: number;
  speed: number;
}

interface ShootingStar {
  active: boolean;
  x: number;
  y: number;
  vx: number;
  vy: number;
  life: number;
  maxLife: number;
}

export class TitleFxController {
  private readonly ctx: CanvasRenderingContext2D | null;
  private readonly embers: Ember[] = [];
  private readonly stars: Star[] = [];
  private readonly meteor: ShootingStar = { active: false, x: 0, y: 0, vx: 0, vy: 0, life: 0, maxLife: 0.85 };

  private active = false;
  private rafId = 0;
  private lastT = 0;
  private meteorCd = 2.2;
  private targetPx = 0;
  private targetPy = 0;
  private curPx = 0;
  private curPy = 0;
  private w = 1280;
  private h = 720;

  private readonly onMouseMove = (e: MouseEvent): void => {
    this.targetPx = (e.clientX / Math.max(1, window.innerWidth) - 0.5) * 2;
    this.targetPy = (e.clientY / Math.max(1, window.innerHeight) - 0.5) * 2;
  };

  private readonly onResize = (): void => {
    this.w = window.innerWidth;
    this.h = window.innerHeight;
    this.canvas.width = this.w;
    this.canvas.height = this.h;
  };

  constructor(
    private readonly canvas: HTMLCanvasElement,
    private readonly bgLayer: HTMLElement,
  ) {
    this.ctx = canvas.getContext('2d');
    this.onResize();

    for (let i = 0; i < 55; i++) {
      this.embers.push({
        x: Math.random() * this.w,
        y: Math.random() * this.h,
        vx: -10 - Math.random() * 24,
        vy: -18 - Math.random() * 34,
        size: 1.4 + Math.random() * 2.6,
        phase: Math.random() * Math.PI * 2,
        alpha: 0.35 + Math.random() * 0.65,
        hot: Math.random() < 0.65,
      });
    }

    for (let i = 0; i < 42; i++) {
      this.stars.push({
        x: Math.random() * this.w * 0.68,
        y: Math.random() * this.h * 0.58,
        size: 1 + Math.random() * 1.8,
        phase: Math.random() * Math.PI * 2,
        speed: 1.4 + Math.random() * 2.6,
      });
    }

    window.addEventListener('mousemove', this.onMouseMove);
    window.addEventListener('resize', this.onResize);
  }

  setActive(on: boolean): void {
    if (this.active === on) return;
    this.active = on;
    if (on) {
      this.onResize();
      this.lastT = performance.now();
      this.rafId = requestAnimationFrame(this.tick);
    } else if (this.rafId) {
      cancelAnimationFrame(this.rafId);
      this.rafId = 0;
    }
  }

  dispose(): void {
    this.setActive(false);
    window.removeEventListener('mousemove', this.onMouseMove);
    window.removeEventListener('resize', this.onResize);
  }

  private readonly tick = (now: number): void => {
    if (!this.active) return;
    const dt = Math.min(0.05, (now - this.lastT) / 1000);
    this.lastT = now;
    const t = now / 1000;

    // Smooth mouse parallax + subtle breathing zoom on the key art
    const k = 1 - Math.exp(-dt * 4.5);
    this.curPx += (this.targetPx - this.curPx) * k;
    this.curPy += (this.targetPy - this.curPy) * k;
    const breath = 1.03 + Math.sin(t * 0.32) * 0.014;
    const tx = (-this.curPx * 14).toFixed(2);
    const ty = (-this.curPy * 9).toFixed(2);
    this.bgLayer.style.transform = `translate3d(${tx}px, ${ty}px, 0) scale(${breath.toFixed(4)})`;

    const ctx = this.ctx;
    if (ctx) {
      ctx.clearRect(0, 0, this.w, this.h);

      // 1. Twinkling stars in upper-left sky
      for (const s of this.stars) {
        const a = 0.25 + 0.75 * (0.5 + 0.5 * Math.sin(t * s.speed + s.phase));
        ctx.fillStyle = `rgba(255, 244, 214, ${a.toFixed(3)})`;
        const sx = s.x + this.curPx * 6;
        const sy = s.y + this.curPy * 4;
        ctx.fillRect(Math.round(sx), Math.round(sy), s.size, s.size);
      }

      // 2. Occasional golden shooting star
      this.meteorCd -= dt;
      if (!this.meteor.active && this.meteorCd <= 0) {
        this.meteor.active = true;
        this.meteor.x = this.w * (0.28 + Math.random() * 0.35);
        this.meteor.y = this.h * (0.04 + Math.random() * 0.16);
        this.meteor.vx = -420 - Math.random() * 180;
        this.meteor.vy = 175 + Math.random() * 85;
        this.meteor.life = 0;
        this.meteor.maxLife = 0.75 + Math.random() * 0.35;
        this.meteorCd = 3.8 + Math.random() * 4.5;
      }
      if (this.meteor.active) {
        this.meteor.life += dt;
        this.meteor.x += this.meteor.vx * dt;
        this.meteor.y += this.meteor.vy * dt;
        const u = this.meteor.life / this.meteor.maxLife;
        if (u >= 1) {
          this.meteor.active = false;
        } else {
          const alpha = Math.sin(u * Math.PI);
          const grad = ctx.createLinearGradient(
            this.meteor.x,
            this.meteor.y,
            this.meteor.x - this.meteor.vx * 0.14,
            this.meteor.y - this.meteor.vy * 0.14,
          );
          grad.addColorStop(0, `rgba(255, 250, 220, ${alpha.toFixed(3)})`);
          grad.addColorStop(0.4, `rgba(236, 196, 83, ${(alpha * 0.7).toFixed(3)})`);
          grad.addColorStop(1, 'rgba(236, 196, 83, 0)');
          ctx.strokeStyle = grad;
          ctx.lineWidth = 2.2;
          ctx.beginPath();
          ctx.moveTo(this.meteor.x, this.meteor.y);
          ctx.lineTo(this.meteor.x - this.meteor.vx * 0.14, this.meteor.y - this.meteor.vy * 0.14);
          ctx.stroke();
        }
      }

      // 3. Rising golden-crimson embers drifting across the terrace & sky
      for (const e of this.embers) {
        e.x += (e.vx + Math.sin(t * 1.9 + e.phase) * 14) * dt;
        e.y += e.vy * dt;
        if (e.y < -12 || e.x < -20) {
          e.x = Math.random() * (this.w + 160);
          e.y = this.h + 10 + Math.random() * 40;
        }
        const flicker = 0.6 + 0.4 * Math.sin(t * 7 + e.phase);
        const a = e.alpha * flicker;
        const px = e.x + this.curPx * 18;
        const py = e.y + this.curPy * 12;

        ctx.fillStyle = e.hot
          ? `rgba(255, 206, 94, ${a.toFixed(3)})`
          : `rgba(232, 92, 72, ${(a * 0.85).toFixed(3)})`;
        ctx.fillRect(Math.round(px), Math.round(py), e.size, e.size);

        // Soft warm halo
        ctx.fillStyle = e.hot
          ? `rgba(255, 180, 60, ${(a * 0.24).toFixed(3)})`
          : `rgba(216, 72, 78, ${(a * 0.2).toFixed(3)})`;
        ctx.fillRect(Math.round(px - e.size), Math.round(py - e.size), e.size * 3, e.size * 3);
      }
    }

    this.rafId = requestAnimationFrame(this.tick);
  };
}
