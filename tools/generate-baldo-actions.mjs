#!/usr/bin/env node
/**
 * Generates crisp HD-2D pixel-art combat action strips for Baldo
 * directly from the bespoke `hero_baldo.png` (128x128) so style & palette
 * match 100% seamlessly in Godot 4.7 TacticsSpriteAnimator.
 *
 * Outputs:
 *   - splatblade_godot/assets/sprites/hero_baldo_attack.png (768x128, 6 frames)
 *   - splatblade_godot/assets/sprites/hero_baldo_hurt.png   (256x128, 2 frames)
 *   - splatblade_godot/assets/sprites/hero_baldo_walk.png   (768x128, 6 frames)
 */

import fs from 'node:fs';
import path from 'node:path';
import sharp from 'sharp';

const SPRITE_DIR = path.resolve(process.cwd(), 'splatblade_godot/assets/sprites');
const BASE_PATH = path.join(SPRITE_DIR, 'hero_baldo.png');
const CELL = 128;

if (!fs.existsSync(BASE_PATH)) {
  console.error('Missing base sprite:', BASE_PATH);
  process.exit(1);
}

const { data: src, info } = await sharp(BASE_PATH).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
const W = info.width;
const H = info.height;

function createBuf(w, h) {
  return Buffer.alloc(w * h * 4);
}

function setPx(buf, w, h, x, y, r, g, b, a = 255) {
  const ix = Math.round(x);
  const iy = Math.round(y);
  if (ix < 0 || ix >= w || iy < 0 || iy >= h) return;
  const i = (iy * w + ix) * 4;
  if (a >= 255 || buf[i + 3] === 0) {
    buf[i] = r; buf[i + 1] = g; buf[i + 2] = b; buf[i + 3] = a;
  } else {
    const fa = a / 255;
    buf[i] = Math.round(buf[i] * (1 - fa) + r * fa);
    buf[i + 1] = Math.round(buf[i + 1] * (1 - fa) + g * fa);
    buf[i + 2] = Math.round(buf[i + 2] * (1 - fa) + b * fa);
    buf[i + 3] = Math.min(255, buf[i + 3] + a);
  }
}

function drawBlock(buf, w, h, cx, cy, sz, r, g, b, a = 255) {
  for (let dy = 0; dy < sz; dy++) {
    for (let dx = 0; dx < sz; dx++) {
      setPx(buf, w, h, cx + dx, cy + dy, r, g, b, a);
    }
  }
}

/**
 * Nearest-neighbor affine warp of src (128x128) into a 128x128 frame buffer.
 * Supports shear, rotation around pivot, scale, translation, and optional tint/flash.
 */
function warpBaldo({
  dx = 0,
  dy = 0,
  angleDeg = 0,
  shearX = 0,
  scaleX = 1.0,
  scaleY = 1.0,
  pivotX = 64,
  pivotY = 114,
  legShift = 0,
  flash = 0.0,
  warmGlow = 0.0,
} = {}) {
  const out = createBuf(CELL, CELL);
  const rad = (angleDeg * Math.PI) / 180;
  const cosA = Math.cos(-rad);
  const sinA = Math.sin(-rad);

  for (let y = 0; y < CELL; y++) {
    for (let x = 0; x < CELL; x++) {
      // Shift back to pivot
      let lx = (x - dx - pivotX) / scaleX;
      let ly = (y - dy - pivotY) / scaleY;
      // Inverse shear (upper body leans forward/back)
      lx -= shearX * ly;
      // Inverse rotation
      const rx = lx * cosA - ly * sinA + pivotX;
      const ry = lx * sinA + ly * cosA + pivotY;

      // Subtle leg stride displacement for walk frames
      let sx = Math.round(rx);
      let sy = Math.round(ry);
      if (legShift !== 0 && sy > 92) {
        if (sx < 64) {
          sx += legShift;
          sy -= Math.abs(legShift) > 1 ? 1 : 0;
        } else {
          sx -= legShift;
        }
      }

      if (sx < 0 || sx >= W || sy < 0 || sy >= H) continue;
      const si = (sy * W + sx) * 4;
      const a = src[si + 3];
      if (a < 20) continue;

      let r = src[si];
      let g = src[si + 1];
      let b = src[si + 2];

      if (warmGlow > 0) {
        // Highlight red-iron hammer & metal edges during charge/impact
        const isWarm = r > 125 && r > g + 25;
        const boost = isWarm ? warmGlow * 1.4 : warmGlow * 0.25;
        r = Math.min(255, Math.round(r + 120 * boost));
        g = Math.min(255, Math.round(g + 75 * boost));
        b = Math.min(255, Math.round(b + 20 * boost));
      }
      if (flash > 0) {
        r = Math.min(255, Math.round(r + (255 - r) * flash));
        g = Math.min(255, Math.round(g + (245 - g) * flash));
        b = Math.min(255, Math.round(b + (225 - b) * flash));
      }

      const oi = (y * CELL + x) * 4;
      out[oi] = r;
      out[oi + 1] = g;
      out[oi + 2] = b;
      out[oi + 3] = a;
    }
  }
  return out;
}

/** Draw a crisp pixel-art molten warhammer smash arc + sparks on impact frames */
function drawHammerArc(buf, intensity = 1.0, phase = 0) {
  const cx = 74;
  const cy = 62;
  const startDeg = phase === 0 ? -115 : -70;
  const endDeg = phase === 0 ? 15 : 58;
  for (let deg = startDeg; deg <= endDeg; deg += 2) {
    const rad = (deg * Math.PI) / 180;
    const t = (deg - startDeg) / (endDeg - startDeg);
    const radius = 36 + Math.sin(t * Math.PI) * 8;
    const px = cx + Math.cos(rad) * radius;
    const py = cy + Math.sin(rad) * radius;
    // Outer crimson-orange trail
    drawBlock(buf, CELL, CELL, px - 2, py - 2, 4, 245, 110, 32, Math.round(190 * intensity * Math.sin(t * Math.PI)));
    // Core white-gold molten edge
    drawBlock(buf, CELL, CELL, px, py, 2, 255, 232, 130, Math.round(240 * intensity * Math.sin(t * Math.PI)));
  }

  // Forge sparks near ground impact
  if (phase >= 1) {
    const sparks = [
      [88, 108, 3], [96, 102, 2], [104, 110, 3], [80, 114, 2],
      [112, 98, 2], [92, 92, 2], [100, 116, 2], [72, 112, 2],
    ];
    for (const [sx, sy, sz] of sparks) {
      drawBlock(buf, CELL, CELL, sx, sy, sz, 255, 195, 70, Math.round(235 * intensity));
      drawBlock(buf, CELL, CELL, sx, sy, Math.max(1, sz - 1), 255, 245, 190, Math.round(245 * intensity));
    }
  }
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
  const outPath = path.join(SPRITE_DIR, outName);
  await sharp(strip, { raw: { width: outW, height: CELL, channels: 4 } })
    .png()
    .toFile(outPath);
  console.log(`Generated ${outName} (${outW}x${CELL}, ${frames.length} frames)`);
}

// 1. 6-Frame Attack Strip (hero_baldo_attack.png)
// Frame 0: Ready guard stance
// Frame 1: Heavy windup leaning back, hammer glowing
// Frame 2: Mid-swing lunge forward with upper arc
// Frame 3: CONTACT frame — devastating downward molten slam + bright spark burst
// Frame 4: Follow-through crouched shockwave with lingering embers
// Frame 5: Recovery stepping back into guard stance
const attackFrames = [
  warpBaldo({ dx: -2, dy: 0, angleDeg: 0, shearX: 0.02, scaleY: 0.99 }),
  warpBaldo({ dx: -9, dy: -4, angleDeg: -12, shearX: -0.14, scaleX: 0.98, scaleY: 1.03, warmGlow: 0.45 }),
  warpBaldo({ dx: 6, dy: -2, angleDeg: 9, shearX: 0.14, scaleX: 1.04, scaleY: 0.98, warmGlow: 0.70 }),
  warpBaldo({ dx: 13, dy: 4, angleDeg: 17, shearX: 0.22, scaleX: 1.08, scaleY: 0.92, warmGlow: 0.95, flash: 0.12 }),
  warpBaldo({ dx: 10, dy: 5, angleDeg: 13, shearX: 0.16, scaleX: 1.05, scaleY: 0.94, warmGlow: 0.50 }),
  warpBaldo({ dx: 2, dy: 1, angleDeg: 3, shearX: 0.04, scaleX: 1.01, scaleY: 0.99, warmGlow: 0.12 }),
];
drawHammerArc(attackFrames[2], 0.72, 0);
drawHammerArc(attackFrames[3], 1.0, 1);
drawHammerArc(attackFrames[4], 0.55, 1);

// 2. 2-Frame Hurt Strip (hero_baldo_hurt.png)
const hurtFrames = [
  warpBaldo({ dx: -10, dy: -2, angleDeg: -14, shearX: -0.18, scaleX: 0.96, scaleY: 1.03, flash: 0.48 }),
  warpBaldo({ dx: -5, dy: 2, angleDeg: -6, shearX: -0.08, scaleX: 1.02, scaleY: 0.96, flash: 0.12 }),
];

// 3. 6-Frame Walk Strip (hero_baldo_walk.png)
const walkFrames = [
  warpBaldo({ dx: 0, dy: 0, angleDeg: 2, shearX: 0.04, legShift: 4 }),
  warpBaldo({ dx: 1, dy: -3, angleDeg: 4, shearX: 0.06, legShift: 2 }),
  warpBaldo({ dx: 2, dy: -1, angleDeg: 1, shearX: 0.02, legShift: 0 }),
  warpBaldo({ dx: 0, dy: 0, angleDeg: -1, shearX: 0.03, legShift: -4 }),
  warpBaldo({ dx: 1, dy: -3, angleDeg: 3, shearX: 0.05, legShift: -2 }),
  warpBaldo({ dx: 0, dy: -1, angleDeg: 0, shearX: 0.01, legShift: 0 }),
];

await packStrip(attackFrames, 'hero_baldo_attack.png');
await packStrip(hurtFrames, 'hero_baldo_hurt.png');
await packStrip(walkFrames, 'hero_baldo_walk.png');
