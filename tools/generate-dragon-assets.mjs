#!/usr/bin/env node
/**
 * Generates crisp, imposing HD-2D pixel-art assets for the Ancient Astral Dragon
 * Valhara (苍穹星龙 · 瓦尔哈拉):
 *   - splatblade_godot/assets/sprites/dragon_astral_valhara.png (512x384 giant boss & summon sprite)
 *   - splatblade_godot/assets/portraits/portrait_dragon.png     (512x512 dialogue & Cut-In portrait)
 */

import path from 'node:path';
import sharp from 'sharp';

const SPRITE_OUT = path.resolve(process.cwd(), 'splatblade_godot/assets/sprites/dragon_astral_valhara.png');
const PORTRAIT_OUT = path.resolve(process.cwd(), 'splatblade_godot/assets/portraits/portrait_dragon.png');

// Draw on a 128x96 pixel-art canvas, then upscale 4x with nearest-neighbor to 512x384 for crisp HD-2D pixels!
const W = 128;
const H = 96;
const buf = Buffer.alloc(W * H * 4);

function px(x, y, r, g, b, a = 255) {
  const ix = Math.round(x), iy = Math.round(y);
  if (ix < 0 || ix >= W || iy < 0 || iy >= H) return;
  const i = (iy * W + ix) * 4;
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

function fillEllipse(cx, cy, rx, ry, r, g, b, a = 255) {
  for (let y = Math.floor(cy - ry); y <= Math.ceil(cy + ry); y++) {
    for (let x = Math.floor(cx - rx); x <= Math.ceil(cx + rx); x++) {
      const d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2;
      if (d <= 1.0) px(x, y, r, g, b, a);
    }
  }
}

function drawLine(x0, y0, x1, y1, thickness, r, g, b, a = 255) {
  const steps = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0)) * 2 + 1;
  for (let s = 0; s <= steps; s++) {
    const t = s / steps;
    const x = x0 + (x1 - x0) * t;
    const y = y0 + (y1 - y0) * t;
    fillEllipse(x, y, thickness, thickness, r, g, b, a);
  }
}

function fillTriangle(x0, y0, x1, y1, x2, y2, r, g, b, a = 255) {
  const minX = Math.max(0, Math.floor(Math.min(x0, x1, x2)));
  const maxX = Math.min(W - 1, Math.ceil(Math.max(x0, x1, x2)));
  const minY = Math.max(0, Math.floor(Math.min(y0, y1, y2)));
  const maxY = Math.min(H - 1, Math.ceil(Math.max(y0, y1, y2)));
  const area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0);
  if (Math.abs(area) < 0.001) return;
  for (let y = minY; y <= maxY; y++) {
    for (let x = minX; x <= maxX; x++) {
      const w0 = ((x1 - x) * (y2 - y) - (x2 - x) * (y1 - y)) / area;
      const w1 = ((x2 - x) * (y0 - y) - (x0 - x) * (y2 - y)) / area;
      const w2 = 1 - w0 - w1;
      if (w0 >= 0 && w1 >= 0 && w2 >= 0) {
        px(x, y, r, g, b, a);
      }
    }
  }
}

// 1. Massive Starry Outspread Wings (Deep Indigo-Cyan membrane + Gold-White Starry veins)
// Left Wing
fillTriangle(58, 42, 6, 10, 14, 58, 28, 52, 102, 255);
fillTriangle(56, 46, 14, 58, 34, 68, 22, 42, 86, 255);
// Right Wing
fillTriangle(70, 42, 122, 10, 114, 58, 28, 52, 102, 255);
fillTriangle(72, 46, 114, 58, 94, 68, 22, 42, 86, 255);

// Glowing Cyan-Violet Astral Wing Inner Glow
fillTriangle(54, 42, 14, 18, 22, 50, 56, 128, 204, 195);
fillTriangle(74, 42, 114, 18, 106, 50, 56, 128, 204, 195);

// Wing Bone Ribs (Dark Sapphire + Silver-Gold edge)
drawLine(58, 42, 6, 10, 2.2, 20, 32, 68);
drawLine(58, 42, 6, 10, 1.0, 145, 220, 255);
drawLine(56, 44, 14, 56, 1.5, 42, 88, 156);
drawLine(56, 46, 32, 65, 1.3, 42, 88, 156);

drawLine(70, 42, 122, 10, 2.2, 20, 32, 68);
drawLine(70, 42, 122, 10, 1.0, 145, 220, 255);
drawLine(72, 44, 114, 56, 1.5, 42, 88, 156);
drawLine(72, 46, 96, 65, 1.3, 42, 88, 156);

// Constellations / Stars speckled inside the wings
const stars = [
  [18, 24], [26, 32], [35, 28], [22, 44], [32, 50], [42, 40],
  [110, 24], [102, 32], [93, 28], [106, 44], [96, 50], [86, 40],
];
for (const [sx, sy] of stars) {
  px(sx, sy, 255, 248, 200);
  px(sx + 1, sy, 145, 232, 255, 180);
  px(sx, sy + 1, 145, 232, 255, 180);
}

// 2. Sweeping Serpentine Tail
drawLine(64, 68, 48, 82, 4.5, 26, 48, 92);
drawLine(48, 82, 74, 88, 3.6, 32, 62, 115);
drawLine(74, 88, 96, 80, 2.4, 48, 92, 155);
fillTriangle(94, 79, 106, 74, 101, 86, 255, 210, 95); // Golden tail blade

// 3. Armored Chest, Shoulders & Glowing Astral Core
fillEllipse(64, 52, 14, 18, 24, 42, 82);
fillEllipse(64, 50, 11, 15, 44, 82, 142);
// Chest scales (golden-ivory plates)
for (let row = 0; row < 5; row++) {
  fillEllipse(64, 43 + row * 4.5, 7 - row * 0.5, 2.2, 224, 198, 132);
}
// Radiant Star Core in Dragon's Chest
fillEllipse(64, 49, 5.0, 5.0, 120, 235, 255, 210);
fillEllipse(64, 49, 2.8, 2.8, 255, 252, 220, 255);

// 4. Muscular Forelegs & Golden Claws
drawLine(52, 56, 42, 72, 3.5, 26, 48, 92);
drawLine(76, 56, 86, 72, 3.5, 26, 48, 92);
fillTriangle(39, 72, 35, 78, 43, 76, 240, 206, 118);
fillTriangle(89, 72, 93, 78, 85, 76, 240, 206, 118);

// 5. Regal Neck, Horned Dragon Head & Blazing Eyes
drawLine(64, 38, 64, 24, 6.2, 28, 52, 98);
drawLine(64, 38, 64, 24, 4.0, 52, 98, 168);
fillEllipse(64, 21, 9.5, 7.5, 32, 62, 118);
fillEllipse(64, 23, 7.5, 5.2, 52, 108, 182);

// Twin Swept Golden Astral Horns
drawLine(58, 17, 46, 5, 2.0, 242, 204, 104);
drawLine(58, 17, 46, 5, 0.9, 255, 244, 190);
drawLine(70, 17, 82, 5, 2.0, 242, 204, 104);
drawLine(70, 17, 82, 5, 0.9, 255, 244, 190);
// Crown Crest
fillTriangle(64, 8, 60, 16, 68, 16, 120, 235, 255);

// Fierce Glowing Eyes & Jaw
fillEllipse(60, 20, 1.8, 1.1, 255, 235, 95);
fillEllipse(68, 20, 1.8, 1.1, 255, 235, 95);
px(60, 20, 255, 255, 240);
px(68, 20, 255, 255, 240);
// Glowing breath mouth slit
drawLine(60, 26, 68, 26, 1.0, 145, 244, 255);

// 6. Crisp 1px Dark Outline pass around opaque dragon pixels
const outlined = Buffer.from(buf);
for (let y = 1; y < H - 1; y++) {
  for (let x = 1; x < W - 1; x++) {
    const i = (y * W + x) * 4;
    if (buf[i + 3] > 20) continue;
    const touches =
      buf[((y - 1) * W + x) * 4 + 3] > 40 ||
      buf[((y + 1) * W + x) * 4 + 3] > 40 ||
      buf[(y * W + (x - 1)) * 4 + 3] > 40 ||
      buf[(y * W + (x + 1)) * 4 + 3] > 40;
    if (touches) {
      outlined[i] = 14;
      outlined[i + 1] = 18;
      outlined[i + 2] = 36;
      outlined[i + 3] = 255;
    }
  }
}

await sharp(outlined, { raw: { width: W, height: H, channels: 4 } })
  .resize(512, 384, { kernel: sharp.kernel.nearest })
  .png()
  .toFile(SPRITE_OUT);

// Also export a centered 512x512 portrait for Dialogue & Dragon Pact Cut-In
await sharp({
  create: { width: 512, height: 512, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } },
})
  .composite([{ input: SPRITE_OUT, left: 0, top: 64 }])
  .png()
  .toFile(PORTRAIT_OUT);

console.log('Generated giant Astral Dragon sprite (512x384) and portrait (512x512).');
