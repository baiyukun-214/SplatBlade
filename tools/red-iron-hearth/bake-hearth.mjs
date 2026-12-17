// Bakes the two hearth layers into transparent RGBA atlases: 24 frames at 12 fps, a seamless 2-second loop,
// 6 columns × 4 rows. Every frame is drawn around the same bottom-centre anchor.
// Usage: node tools/red-iron-hearth/bake-hearth.mjs [--out <dir>]
// Writes hearth_fire.png, hearth_embers.png, hearth.json and PixelFX's licence; default artifacts/red-iron-hearth/.
// Run from any directory with Node 22+ and the project's dev dependencies installed.
import { mkdir, readFile } from 'node:fs/promises';
import path from 'node:path';
import sharp from 'sharp';
import { loadPixelfx, parseArgs, requireNode22, resolveOutDir, writeFileSafe, writeJson } from './lib.mjs';
import { COLS, EMBERS, FIRE, FPS, FRAMES, ROWS, SEED, createHearth } from './hearth-fx.mjs';
import { ANCHOR, CROP, SOURCE } from './placement.mjs';

const USAGE = `usage: node tools/red-iron-hearth/bake-hearth.mjs [--out <dir>]
  --out <dir>   where to write the atlases; default artifacts/red-iron-hearth/ under the repository root
  PIXELFX_ROOT  root of a PixelFX checkout; default refs/pixelfx under the repository root`;
requireNode22();
const { out } = parseArgs(process.argv.slice(2), USAGE);
const directory = await resolveOutDir(out);
const fx = await loadPixelfx();
const { createFrame, clearFrame, composite, painterFor } = fx.core;
const hearth = createHearth(fx);
await mkdir(directory, { recursive: true });

// One layer: every frame rendered on the anchor and blitted into its cell of the atlas.
async function layer(spec, draw) {
  const { w, h } = spec, W = w * COLS, H = h * ROWS;
  const atlas = Buffer.alloc(W * H * 4), rgba = Buffer.alloc(w * h * 4);
  const frame = createFrame(w, h, -w / 2, -h); // the frame's top-left corner, so (0, 0) is the bottom-centre anchor
  let visible = 0;
  for (let i = 0; i < FRAMES; i++) {
    clearFrame(frame);
    draw(painterFor(frame), i / FPS);
    composite(frame, rgba);
    // Sub-visible pixels are dropped so the edges of the frame and the gaps stay clean and transparent.
    for (let k = 0; k < rgba.length; k += 4) {
      if (rgba[k + 3] < 8) rgba.fill(0, k, k + 4);
      else visible++;
    }
    const ox = (i % COLS) * w, oy = Math.floor(i / COLS) * h;
    for (let y = 0; y < h; y++) rgba.copy(atlas, ((oy + y) * W + ox) * 4, y * w * 4, (y + 1) * w * 4);
  }
  const png = await sharp(atlas, { raw: { width: W, height: H, channels: 4 } }).png().toBuffer();
  await writeFileSafe(path.join(directory, spec.name + '.png'), png);
  console.log(`${spec.name}.png  ${FRAMES} frames of ${w}×${h} in ${COLS}×${ROWS} = ${W}×${H}, ${png.length} bytes, ${visible} visible pixels in all`);
  return { file: spec.name + '.png', frame: [w, h], atlas: [W, H], anchorInFrame: [w / 2, h], topLeftInCrop: [ANCHOR.x - w / 2, ANCHOR.y - h] };
}

try {
  const fire = await layer(FIRE, hearth.drawFire);
  const embers = await layer(EMBERS, hearth.drawEmbers);
  await writeJson(path.join(directory, 'hearth.json'), {
    generator: 'tools/red-iron-hearth/bake-hearth.mjs',
    seed: SEED,
    fps: FPS,
    frames: FRAMES,
    loopSeconds: FRAMES / FPS,
    layout: { columns: COLS, rows: ROWS, order: 'left to right, then top to bottom' },
    anchor: 'bottom-centre of every frame, shared by both layers (anchorInFrame; y grows downwards)',
    layers: { fire, embers },
    // How high the fire stands in each frame, 0 … 1: the preview uses it for the light that spills onto the iron.
    surge: hearth.surge.map((v) => Math.round(v * 1000) / 1000),
    preview: { source: SOURCE, crop: CROP, anchorInCrop: ANCHOR },
    pixelfx: { version: fx.version, commit: fx.commit, licence: 'MIT, see LICENSE-pixelfx.txt and NOTICE-pixelfx.md' },
  });
  await writeFileSafe(path.join(directory, 'LICENSE-pixelfx.txt'), await readFile(path.join(fx.root, 'LICENSE')));
  await writeFileSafe(path.join(directory, 'NOTICE-pixelfx.md'), await readFile(path.join(fx.root, 'NOTICE.md')));
  console.log('written to', directory);
} catch (e) {
  process.exitCode = 1;
  console.error(e.message || e);
}
