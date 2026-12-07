import { TitleAstrolabe } from './TitleAstrolabe';

const RESONANCE_MS = 1400;

export class TitleFxController {
  private readonly atmosphere: HTMLCanvasElement;
  private readonly ctx: CanvasRenderingContext2D | null;
  private readonly scenery: HTMLElement;
  private readonly instrument: HTMLButtonElement;
  private readonly astrolabe: TitleAstrolabe;
  private readonly hint: HTMLElement | null;
  private readonly idleHint: string;
  private readonly motion = matchMedia('(prefers-reduced-motion: reduce)');
  private readonly events = new AbortController();
  private readonly stars = Array.from({ length: 65 }, () => ({
    x: Math.random(), y: Math.random() * 0.78,
    size: 0.38 + Math.random() ** 2 * 1.1, phase: Math.random() * 6.28,
  }));
  private readonly motes = Array.from({ length: 18 }, () => ({
    x: Math.random(), y: Math.random(), drift: 0.6 + Math.random(), phase: Math.random() * 6.28,
  }));

  private active = false;
  private frame = 0;
  private lastTime = 0;
  private elapsed = 0;
  private width = 1;
  private height = 1;
  private rotation = 0;
  private speed = 0;
  private pulseStarted: number | null = null;
  private aimX = 0;
  private aimY = 0;
  private panX = 0;
  private panY = 0;
  private pointer: { id: number; startX: number; startY: number; lastX: number; lastY: number; time: number } | null = null;
  private dragged = false;

  constructor(private readonly root: HTMLElement, private readonly onResonate: () => void) {
    this.atmosphere = root.querySelector<HTMLCanvasElement>('.title-atmosphere')!;
    this.ctx = this.atmosphere.getContext('2d');
    this.scenery = root.querySelector<HTMLElement>('.title-scenery')!;
    this.instrument = root.querySelector<HTMLButtonElement>('.title-instrument')!;
    this.astrolabe = new TitleAstrolabe(this.instrument.querySelector<HTMLCanvasElement>('.title-astrolabe')!);
    this.hint = root.querySelector<HTMLElement>('.title-orbit-hint');
    this.idleHint = this.hint?.textContent ?? '';
    const options = { signal: this.events.signal };
    window.addEventListener('resize', this.resize, options);
    document.addEventListener('visibilitychange', this.syncPlayback, options);
    this.motion.addEventListener('change', this.syncPlayback, options);
    root.addEventListener('pointermove', this.aim, options);
    root.addEventListener('pointerleave', () => { this.aimX = this.aimY = 0; }, options);
    this.instrument.addEventListener('pointerdown', this.beginDrag, options);
    this.instrument.addEventListener('pointermove', this.turn, options);
    this.instrument.addEventListener('pointerup', this.endDrag, options);
    this.instrument.addEventListener('pointercancel', this.cancelDrag, options);
    this.instrument.addEventListener('lostpointercapture', this.cancelDrag, options);
    this.instrument.addEventListener('keydown', this.onKey, options);
    this.instrument.addEventListener('click', this.resonate, options);
  }

  setActive(active: boolean): void {
    if (this.active === active) return;
    this.active = active;
    this.syncPlayback();
  }

  dispose(): void {
    this.setActive(false);
    this.events.abort();
  }

  private readonly syncPlayback = (): void => {
    cancelAnimationFrame(this.frame);
    this.frame = this.lastTime = 0;
    this.clearPointer();
    this.speed = this.aimX = this.aimY = this.panX = this.panY = 0;
    this.scenery.style.translate = '';
    this.finishPulse();
    if (this.active && !document.hidden) this.resize();
  };

  private readonly resize = (): void => {
    if (!this.active || document.hidden) return;
    this.width = Math.max(1, this.atmosphere.clientWidth);
    this.height = Math.max(1, this.atmosphere.clientHeight);
    // The diffuse sky needs less resolution than the sharp engraved instrument.
    const ratio = Math.min(devicePixelRatio, 1.5);
    this.atmosphere.width = Math.round(this.width * ratio);
    this.atmosphere.height = Math.round(this.height * ratio);
    this.ctx?.setTransform(ratio, 0, 0, ratio, 0, 0);
    this.requestFrame();
  };

  private requestFrame(): void {
    if (!this.frame && this.active && !document.hidden) this.frame = requestAnimationFrame(this.draw);
  }

  private readonly aim = (event: PointerEvent): void => {
    if (event.pointerType === 'touch' || this.motion.matches) return;
    this.aimX = event.clientX / this.width * 2 - 1;
    this.aimY = event.clientY / this.height * 2 - 1;
  };

  private readonly beginDrag = (event: PointerEvent): void => {
    if (event.button !== 0 || !event.isPrimary || this.pointer) return;
    this.pointer = { id: event.pointerId, startX: event.clientX, startY: event.clientY,
      lastX: event.clientX, lastY: event.clientY, time: event.timeStamp };
    this.dragged = false;
    this.speed = 0;
    this.instrument.setPointerCapture(event.pointerId);
  };

  private readonly turn = (event: PointerEvent): void => {
    const pointer = this.pointer;
    if (!pointer || event.pointerId !== pointer.id) return;
    if (!this.dragged && Math.hypot(event.clientX - pointer.startX, event.clientY - pointer.startY) < 6) return;
    this.dragged = true;
    this.instrument.classList.add('is-dragging');
    const delta = ((event.clientX - pointer.lastX) + (pointer.lastY - event.clientY) * 0.45)
      * 4.8 / Math.max(1, this.instrument.clientWidth);
    this.rotation += delta;
    this.speed = Math.max(-4.5, Math.min(4.5, delta / Math.max(0.008, (event.timeStamp - pointer.time) / 1000)));
    pointer.lastX = event.clientX;
    pointer.lastY = event.clientY;
    pointer.time = event.timeStamp;
    this.requestFrame();
  };

  private readonly endDrag = (event: PointerEvent): void => {
    if (this.pointer?.id !== event.pointerId) return;
    if (event.timeStamp - this.pointer.time > 100 || this.motion.matches) this.speed = 0;
    this.clearPointer();
  };

  private readonly cancelDrag = (event: PointerEvent): void => {
    if (this.pointer?.id !== event.pointerId) return;
    this.dragged = true;
    this.speed = 0;
    this.clearPointer();
  };

  private clearPointer(): void {
    const id = this.pointer?.id;
    this.pointer = null;
    if (id !== undefined && this.instrument.hasPointerCapture(id)) this.instrument.releasePointerCapture(id);
    this.instrument.classList.remove('is-dragging');
  }

  private readonly onKey = (event: KeyboardEvent): void => {
    if (event.key !== 'ArrowLeft' && event.key !== 'ArrowRight') return;
    event.preventDefault();
    event.stopPropagation();
    this.speed = 0;
    this.rotation += event.key === 'ArrowLeft' ? -0.23 : 0.23;
    this.requestFrame();
  };

  private readonly resonate = (event: MouseEvent): void => {
    if (!this.active || document.hidden || this.pulseStarted !== null) return;
    // Let assistive technology and native keyboard activation through after a drag.
    if (event.detail > 0 && this.dragged) return;
    this.pulseStarted = performance.now();
    this.root.classList.add('is-resonating');
    if (this.hint) this.hint.textContent = '星核共鸣';
    this.requestFrame();
    this.onResonate();
  };

  private finishPulse(): void {
    if (this.pulseStarted === null) return;
    this.pulseStarted = null;
    this.root.classList.remove('is-resonating');
    if (this.hint) this.hint.textContent = this.idleHint;
  }

  private readonly draw = (now: number): void => {
    this.frame = 0;
    if (!this.active || document.hidden) return;
    const dt = this.lastTime ? Math.min(0.05, (now - this.lastTime) / 1000) : 0;
    this.lastTime = now;
    const reduced = this.motion.matches;
    if (!reduced) {
      this.elapsed += dt;
      if (!this.pointer) {
        this.rotation += (0.38 + this.speed) * dt;
        this.speed *= Math.exp(-4.2 * dt);
      }
      const ease = 1 - Math.exp(-dt * 5);
      this.panX += (this.aimX - this.panX) * ease;
      this.panY += (this.aimY - this.panY) * ease;
      this.scenery.style.translate = (-this.panX * 6).toFixed(2) + 'px ' + (-this.panY * 4).toFixed(2) + 'px';
    }
    let pulse = 0;
    if (this.pulseStarted !== null) {
      pulse = Math.max(0, (now - this.pulseStarted) / RESONANCE_MS);
      if (pulse >= 1) {
        this.finishPulse();
        pulse = 0;
      }
    }
    this.drawSky(this.elapsed, reduced);
    this.astrolabe.draw(this.elapsed, this.rotation, pulse, reduced);
    if (!reduced || this.pulseStarted !== null) this.requestFrame();
  };

  private drawSky(time: number, reduced: boolean): void {
    const ctx = this.ctx;
    if (!ctx) return;
    const w = this.width, h = this.height;
    ctx.clearRect(0, 0, w, h);
    ctx.fillStyle = '#f6e9cf';
    for (const star of this.stars) {
      const x = star.x * w + this.panX * 2, y = star.y * h + this.panY;
      ctx.globalAlpha = (0.43 + Math.sin(time * 0.85 + star.phase) * 0.21) * (1 - star.y);
      ctx.fillRect(x, y, star.size, star.size);
      if (star.size > 1.35) {
        ctx.globalAlpha *= 0.25;
        ctx.fillRect(x - 2, y, 5, 1);
        ctx.fillRect(x, y - 2, 1, 5);
      }
    }
    ctx.fillStyle = '#f5c088';
    for (const mote of this.motes) {
      const x = ((mote.x + time * 0.003 * mote.drift) % 1) * w;
      const y = (1 - (mote.y + time * 0.013 * mote.drift) % 1) * h;
      const radius = 0.7 + mote.drift * 0.65;
      ctx.globalAlpha = (0.28 + Math.sin(time + mote.phase) * 0.1) * Math.sin(Math.PI * y / h);
      ctx.fillRect(x + Math.sin(time * 0.55 + mote.phase) * 4, y, radius, radius);
    }
    ctx.globalAlpha = 1;
    const passage = (time + 7) % 13;
    if (reduced || passage >= 0.9) return;
    const x = w * (0.69 - passage * 0.19), y = h * (0.06 + passage * 0.11);
    const trail = ctx.createLinearGradient(x, y, x + w * 0.065, y - h * 0.038);
    trail.addColorStop(0, '#fff5cf');
    trail.addColorStop(1, 'rgba(251,224,174,0)');
    ctx.globalAlpha = Math.sin(passage * Math.PI / 0.9) * 0.75;
    ctx.strokeStyle = trail;
    ctx.lineWidth = 1.3;
    ctx.beginPath();
    ctx.moveTo(x, y);
    ctx.lineTo(x + w * 0.065, y - h * 0.038);
    ctx.stroke();
    ctx.globalAlpha = 1;
  }
}
