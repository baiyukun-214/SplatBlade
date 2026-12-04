const HALF_DURATION = 0.19;

export class ScreenFade {
  private readonly layer = document.createElement('div');
  private changeScene: (() => void) | null = null;
  private elapsed = 0;
  private running = false;

  constructor() {
    this.layer.className = 'district-fade';
    this.layer.hidden = true;
    this.layer.setAttribute('aria-hidden', 'true');
    document.body.append(this.layer);
  }

  get active(): boolean {
    return this.running;
  }

  start(changeScene: () => void): void {
    if (this.running) return;
    this.running = true;
    this.elapsed = 0;
    this.changeScene = changeScene;
    this.layer.style.opacity = '0';
    this.layer.hidden = false;
  }

  update(dt: number): void {
    this.elapsed += dt;
    if (this.changeScene && this.elapsed >= HALF_DURATION) {
      const changeScene = this.changeScene;
      this.changeScene = null;
      this.elapsed = HALF_DURATION;
      changeScene();
    }
    const opacity = this.elapsed <= HALF_DURATION
      ? this.elapsed / HALF_DURATION
      : 2 - this.elapsed / HALF_DURATION;
    this.layer.style.opacity = String(Math.max(0, opacity));
    if (this.elapsed >= 2 * HALF_DURATION) {
      this.layer.hidden = true;
      this.running = false;
    }
  }

  dispose(): void {
    this.layer.remove();
  }
}
