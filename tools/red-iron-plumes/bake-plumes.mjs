// Bakes the two layers into transparent RGBA atlases: the chimney smoke (36 frames, 12 fps, a seamless 3-second
// loop, 6 × 6) and the grate steam (10 frames, played once, 5 × 2). Each frame is drawn around its own anchor.
// Usage: node tools/red-iron-plumes/bake-plumes.mjs [--out <dir>]
// Writes forge_smoke.png, grate_steam.png, plumes.json and PixelFX's licence; default artifacts/red-iron-plumes/.
// Run from any directory with Node 22+ and the project's dev dependencies installed.
import { mkdir, readFile } from 'node:fs/promises';
import path from 'node:path';
import { createRequire } from 'node:module';
import { loadPixelfx, parseArgs, requireNode22, resolvePlumesDir, writeFileSafe, writeJson } from './plumes-lib.mjs';
import { FPS, SEED, SMOKE, STEAM, createPlumes } from './plume-fx.mjs';
import { FOUNDRY, GRATE, MOUTH, TOWN } from './placement.mjs';

const require = createRequire(import.meta.url);
const sharp = require('sharp');

const USAGE = `usage: node tools/red-iron-plumes/bake-plumes.mjs [--out <dir>]
  --out <dir>   where to write the atlases; default artifacts/red-iron-plumes/ under the repository root
  PIXELFX_ROOT  root of a PixelFX checkout; default refs/pixelfx under the repository root`;
requireNode22();
const { out } = parseArgs(process.argv.slice(2), USAGE);
const directory = await resolvePlumesDir(out);
const fx = await loadPixelfx();
const { createFrame, clearFrame, composite, painterFor } = fx.core;
const plumes = createPlumes(fx);
await mkdir(directory, { recursive: true });

// One layer: every frame rendered on the anchor and blitted into its cell of the atlas.
async function layer(spec, draw, meta) {
  const { w, h } = spec, W = w * spec.cols, H = h * spec.rows;
  const atlas = Buffer.alloc(W * H * 4), rgba = Buffer.alloc(w * h * 4);
  const frame = createFrame(w, h, -spec.anchorX, -spec.anchorY); // the frame's anchor sits at local (0, 0)
  let visible = 0;
  for (let i = 0; i < spec.frames; i++) {
    clearFrame(frame);
    draw(painterFor(frame), i / FPS);
    composite(frame, rgba);
    const ox = (i % spec.cols) * w, oy = Math.floor(i / spec.cols) * h;
    for (let y = 0; y < h; y++) {
      rgba.copy(atlas, ((oy + y) * W + ox) * 4, y * w * 4, (y + 1) * w * 4);
      for (let x = 0; x < w; x++) if (rgba[(y * w + x) * 4 + 3]) visible++;
    }
  }
  const png = await sharp(atlas, { raw: { width: W, height: H, channels: 4 } }).png().toBuffer();
  await writeFileSafe(path.join(directory, spec.name + '.png'), png);
  console.log(`${spec.name}.png  ${spec.frames} frames of ${w}×${h} in ${spec.cols}×${spec.rows} = ${W}×${H}, ${png.length} bytes, ${visible} visible pixels in all`);
  return {
    file: spec.name + '.png', frame: [w, h], atlas: [W, H], anchorInFrame: [spec.anchorX, spec.anchorY], columns: spec.cols, rows: spec.rows,
    ...meta,
  };
}

try {
  const smoke = await layer(SMOKE, plumes.drawSmoke, {
    playback: 'loop', seconds: SMOKE.seconds,
    topLeftInCrop: [MOUTH.x - SMOKE.anchorX, MOUTH.y - SMOKE.anchorY], // where the frame sits on the town screenshot
    puffs: plumes.smoke.puffs, colours: plumes.smoke.palette, translucentColours: plumes.smoke.soft,
  });
  const steam = await layer(STEAM, plumes.drawSteam, {
    playback: 'once', holdLastFrame: true, seconds: STEAM.frames / FPS, emptyLastFrame: true,
    topLeftInCrop: [GRATE.anchor.x - STEAM.anchorX, GRATE.anchor.y - STEAM.anchorY], // on the furnace screenshot
    puffs: plumes.steam.puffs, colours: plumes.steam.palette, translucentColours: plumes.steam.soft,
  });
  await writeJson(path.join(directory, 'plumes.json'), {
    generator: 'tools/red-iron-plumes/bake-plumes.mjs',
    seed: SEED,
    fps: FPS,
    layout: { order: 'left to right, then top to bottom' },
    anchor: 'each layer\'s anchorInFrame, in frame pixels from the top-left (y grows downwards)',
    blending: 'ordinary alpha, straight (not premultiplied); neither layer uses additive glow',
    layers: { smoke, steam },
    // Recommended display size: one atlas pixel is one pixel of the 904 × 420 screenshot the sample was
    // composed on, so show each frame at its own pixel size on that screenshot and scale it with the world
    // (not with the screen) at other camera distances. The world sizes are estimates from the scene's own
    // geometry and are to be confirmed in the engine.
    display: {
      smoke: { pixels: [SMOKE.w, SMOKE.h], worldUnits: [3.8, 6.5], from: '21 px per world unit: a hoop of the stack, about 1.4 units across, measures 29 px on the town screenshot' },
      steam: { pixels: [STEAM.w, STEAM.h], worldUnits: [2.06, 2.06], from: '31 px per world unit: a grate cell, 1.48 units across, measures about 45 px on the furnace screenshot' },
    },
    preview: {
      town: { source: TOWN.source, crop: TOWN.crop, anchorInCrop: [MOUTH.x, MOUTH.y] },
      foundry: { source: FOUNDRY.source, crop: FOUNDRY.crop, anchorInCrop: [GRATE.anchor.x, GRATE.anchor.y] },
    },
    pixelfx: { version: fx.version, commit: fx.commit, licence: 'MIT, see LICENSE-pixelfx.txt and NOTICE-pixelfx.md' },
  });
  await writeFileSafe(path.join(directory, 'LICENSE-pixelfx.txt'), await readFile(path.join(fx.root, 'LICENSE')));
  await writeFileSafe(path.join(directory, 'NOTICE-pixelfx.md'), await readFile(path.join(fx.root, 'NOTICE.md')));
  console.log('written to', directory);
} catch (e) {
  process.exitCode = 1;
  console.error(e.message || e);
}
