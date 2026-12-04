import './styles.css';
import { Game } from './game/Game';

const canvas = document.querySelector<HTMLCanvasElement>('#game-canvas');
const overlay = document.querySelector<HTMLElement>('#overlay');
const bootFill = document.querySelector<HTMLElement>('#boot-fill');
const bootStatus = document.querySelector<HTMLElement>('#boot-status');
const fpsLabel = document.querySelector<HTMLElement>('#fps');

function setBootProgress(pct: number, label: string): void {
  const clamped = Math.max(0, Math.min(100, Math.round(pct)));
  if (bootFill) bootFill.style.width = `${clamped}%`;
  if (bootStatus) bootStatus.textContent = `${label} ${clamped}%`;
}

function fail(error: unknown): never {
  const message = error instanceof Error ? error.message : String(error);
  if (overlay) {
    overlay.classList.remove('hidden');
    overlay.classList.add('error');
    overlay.textContent = `SplatBlade could not start.\n\n${message}\n\nIt needs WebGL 2 and a baked arena (npm run bake).`;
  }
  throw error;
}

async function boot(): Promise<void> {
  if (!canvas) throw new Error('Missing #game-canvas element.');

  setBootProgress(8, '正在初始化 3D 渲染引擎…');
  const game = new Game(canvas);
  try {
    await game.init(setBootProgress);
  } catch (error) {
    game.dispose();
    throw error;
  }

  setBootProgress(100, '进入晨星世界…');
  overlay?.classList.add('hidden');
  game.start();

  // a small readout; the same numbers, with more detail, are on window.__SPLATBLADE__
  let lastShown = 0;
  const showFps = (now: number): void => {
    if (fpsLabel && now - lastShown > 250) {
      lastShown = now;
      const d = window.__SPLATBLADE__;
      fpsLabel.textContent = d ? `${Math.round(d.fps)} fps · ${d.render.artWidth}×${d.render.artHeight}` : '';
    }
    requestAnimationFrame(showFps);
  };
  requestAnimationFrame(showFps);

  if (import.meta.hot) {
    import.meta.hot.dispose(() => game.dispose());
  }
}

boot().catch(fail);
