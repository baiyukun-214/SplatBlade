#!/usr/bin/env node
/**
 * Generates crisp 6-frame walk cycles for existing wilderness enemies AND a brand-new
 * 3rd Wilderness Enemy Archetype: Obsidian Magma Golem (荒原熔岩巨傀) so wilderness
 * mobs have distinct silhouettes, grounded footsteps, and real walk/attack animations.
 *
 * Outputs:
 *   - enemy_raider_walk.png       (768x128, 6 frames)
 *   - enemy_frost_wraith_walk.png (768x128, 6 frames)
 *   - enemy_golem.png             (128x128, heavy obsidian-magma construct)
 *   - enemy_golem_walk.png        (768x128, 6 frames heavy stomp cycle)
 *   - enemy_golem_attack.png      (768x128, 6 frames molten slam)
 */

import path from 'node:path';
import sharp from 'sharp';

const SPRITE_DIR = path.resolve(process.cwd(), 'splatblade_godot/assets/sprites');
const CELL = 128;

async function loadRaw(name) {
  return sharp(path.join(SPRITE_DIR, name)).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
}

function createBuf(w, h) {
  return Buffer.alloc(w * h * 4);
}

function warpFrame(src, W, H, { dx = 0, dy = 0, angleDeg = 0, shearX = 0, legShift = 0, scaleX = 1.0, scaleY = 1.0 } = {}) {
  const out = createBuf(CELL, CELL);
  const rad = (angleDeg * Math.PI) / 180;
  const cosA = Math.cos(-rad);
  const sinA = Math.sin(-rad);
  const offsetX = Math.floor((CELL - W) / 2);
  const offsetY = CELL - H - 2;
  const pivotX = W / 2;
  const pivotY = H - 8;

  for (let y = 0; y < CELL; y++) {
    for (let x = 0; x < CELL; x++) {
      let lx = (x - offsetX - dx - pivotX) / scaleX;
      let ly = (y - offsetY - dy - pivotY) / scaleY;
      lx -= shearX * ly;
      const rx = lx * cosA - ly * sinA + pivotX;
      const ry = lx * sinA + ly * cosA + pivotY;
      let sx = Math.round(rx);
      let sy = Math.round(ry);
      if (legShift !== 0 && sy > H * 0.72) {
        if (sx < W * 0.5) {
          sx += legShift;
          sy -= Math.abs(legShift) > 1 ? 1 : 0;
        } else {
          sx -= legShift;
        }
      }
      if (sx < 0 || sx >= W || sy < 0 || sy >= H) continue;
      const si = (sy * W + sx) * 4;
      if (src[si + 3] < 20) continue;
      const oi = (y * CELL + x) * 4;
      out[oi] = src[si];
      out[oi + 1] = src[si + 1];
      out[oi + 2] = src[si + 2];
      out[oi + 3] = src[si + 3];
    }
  }
  return out;
}

async function packStrip(frames, outName) {
  const outW = CELL * frames.length;
  const strip = createBuf(outW, CELL);
  for (let f = 0; f < frames.length; f++) {
    const fb = frames[f];
    for (let y = 0; y < CELL; y++) {
      for (let x = 0; x < CELL; x++) {
        const si = (y * CELL + x) * 4;
        const di = (y * outW + (f * CELL + x)) * 4;
        strip[di] = fb[si];
        strip[di + 1] = fb[si + 1];
        strip[di + 2] = fb[si + 2];
        strip[di + 3] = fb[si + 3];
      }
    }
  }
  await sharp(strip, { raw: { width: outW, height: CELL, channels: 4 } })
    .png()
    .toFile(path.join(SPRITE_DIR, outName));
  console.log(`Generated ${outName} (${outW}x${CELL})`);
}

async function makeWalkStrip(srcName, outName, bobAmp = 3, strideAmp = 4) {
  const { data, info } = await loadRaw(srcName);
  const frames = [
    warpFrame(data, info.width, info.height, { dy: 0, angleDeg: 2, shearX: 0.05, legShift: strideAmp }),
    warpFrame(data, info.width, info.height, { dy: -bobAmp, angleDeg: 4, shearX: 0.07, legShift: Math.round(strideAmp * 0.5) }),
    warpFrame(data, info.width, info.height, { dy: -1, angleDeg: 1, shearX: 0.02, legShift: 0 }),
    warpFrame(data, info.width, info.height, { dy: 0, angleDeg: -1, shearX: 0.04, legShift: -strideAmp }),
    warpFrame(data, info.width, info.height, { dy: -bobAmp, angleDeg: 3, shearX: 0.06, legShift: -Math.round(strideAmp * 0.5) }),
    warpFrame(data, info.width, info.height, { dy: -1, angleDeg: 0, shearX: 0.02, legShift: 0 }),
  ];
  await packStrip(frames, outName);
}

// Transform Baldo's broad armored silhouette into a dark basalt-magma Obsidian Golem
function golemPalette(r, g, b) {
  const lum = 0.299 * r + 0.587 * g + 0.114 * b;
  // Turn bright/warm skin & hammer highlights into glowing molten magma veins!
  if (r > 165 && g > 105 && r > b + 35) {
    return [255, Math.min(255, g * 1.15), 42];
  }
  if (lum > 165) {
    return [245, 130, 38]; // molten core highlight
  }
  // Dark volcanic basalt stone body
  return [lum * 0.36 + 12, lum * 0.32 + 10, lum * 0.42 + 18];
}

function recolorBuf(data, w, h, fn) {
  const out = Buffer.from(data);
  for (let i = 0; i < w * h; i++) {
    const p = i * 4;
    if (out[p + 3] < 20) continue;
    const [nr, ng, nb] = fn(out[p], out[p + 1], out[p + 2]);
    out[p] = Math.max(0, Math.min(255, Math.round(nr)));
    out[p + 1] = Math.max(0, Math.min(255, Math.round(ng)));
    out[p + 2] = Math.max(0, Math.min(255, Math.round(nb)));
  }
  return out;
}

// 1. 6-frame walk cycles for Dark-Iron Raider & Frost Wraith
await makeWalkStrip('enemy_raider.png', 'enemy_raider_walk.png', 3, 5);
await makeWalkStrip('enemy_frost_wraith.png', 'enemy_frost_wraith_walk.png', 4, 2);

// 2. Brand-new 3rd Wilderness Enemy: Obsidian Magma Golem (荒原熔岩巨傀)
for (const [src, dst] of [
  ['hero_baldo.png', 'enemy_golem.png'],
  ['hero_baldo_walk.png', 'enemy_golem_walk.png'],
  ['hero_baldo_attack.png', 'enemy_golem_attack.png'],
]) {
  const { data, info } = await loadRaw(src);
  const rec = recolorBuf(data, info.width, info.height, golemPalette);
  await sharp(rec, { raw: { width: info.width, height: info.height, channels: 4 } })
    .png()
    .toFile(path.join(SPRITE_DIR, dst));
  console.log(`Generated ${dst} (${info.width}x${info.height})`);
}
