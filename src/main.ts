import './styles.css';
import { Game } from './game/Game';

const canvas = document.querySelector<HTMLCanvasElement>('#game-canvas');
const overlay = document.querySelector<HTMLElement>('#overlay');
const fpsLabel = document.querySelector<HTMLElement>('#fps');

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

  const game = new Game(canvas);
  try {
    await game.init();
  } catch (error) {
    game.dispose();
    throw error;
  }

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
