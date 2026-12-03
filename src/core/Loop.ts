// The frame loop: requestAnimationFrame with a clamped delta, plus the frame
// statistics the diagnostics report.
//
// Two different numbers matter for "how fast is it":
//   frameMs  the interval between frames, which a vsync-ed display pins at
//            16.7 ms and a missed frame shows as 33 ms
//   workMs   the time update + render actually took on the CPU thread

export interface FrameStats {
  fps: number;
  /** Over the last 120 frames. */
  frameMs: { avg: number; max: number };
  workMs: { avg: number; max: number };
}

const WINDOW = 120;
const FPS_INTERVAL = 500;

export class Loop {
  private frameId = 0;
  private lastTime = 0;
  private running = false;

  private readonly frameTimes = new Float32Array(WINDOW);
  private readonly workTimes = new Float32Array(WINDOW);
  private ring = 0;
  private filled = 0;

  private fpsFrames = 0;
  private fpsSince = 0;
  private fps = 0;

  constructor(
    private readonly update: (deltaSeconds: number, elapsedSeconds: number) => void,
    private readonly render: () => void,
  ) {}

  start(): void {
    if (this.running) return;
    this.running = true;
    this.lastTime = performance.now();
    this.fpsSince = this.lastTime;
    this.frameId = requestAnimationFrame(this.tick);
  }

  stop(): void {
    this.running = false;
    cancelAnimationFrame(this.frameId);
  }

  stats(): FrameStats {
    const stat = (times: Float32Array): { avg: number; max: number } => {
      let sum = 0, max = 0;
      for (let i = 0; i < this.filled; i++) {
        sum += times[i];
        if (times[i] > max) max = times[i];
      }
      return { avg: this.filled ? sum / this.filled : 0, max };
    };
    return { fps: this.fps, frameMs: stat(this.frameTimes), workMs: stat(this.workTimes) };
  }

  private readonly tick = (time: number): void => {
    if (!this.running) return;
    const frameMs = time - this.lastTime;
    // a tab that was in the background must not fast-forward the simulation
    const deltaSeconds = Math.min(frameMs / 1000, 0.05);
    this.lastTime = time;

    const workStart = performance.now();
    this.update(deltaSeconds, time / 1000);
    this.render();
    const workMs = performance.now() - workStart;

    this.frameTimes[this.ring] = frameMs;
    this.workTimes[this.ring] = workMs;
    this.ring = (this.ring + 1) % WINDOW;
    if (this.filled < WINDOW) this.filled++;

    this.fpsFrames++;
    if (time - this.fpsSince >= FPS_INTERVAL) {
      this.fps = (this.fpsFrames * 1000) / (time - this.fpsSince);
      this.fpsFrames = 0;
      this.fpsSince = time;
    }

    this.frameId = requestAnimationFrame(this.tick);
  };
}
