#!/usr/bin/env node
/**
 * Smart 2D Connected-Component HD-2D Sprite Sheet Slicer & Packer
 * Designed for automated use by Antigravity / AI Agents.
 *
 * Usage:
 *   node tools/slice-sheet-smart.mjs <input_jpg_or_png> <output_png> [--cols N] [--rows M] [--cell 128] [--clear-upper] [--check <qa_png>]
 *
 * Examples:
 *   node tools/slice-sheet-smart.mjs splatblade_godot/assets/sprites/raw_mia_4dir.jpg splatblade_godot/assets/sprites/hero_mia_4dir.png --cols 4 --rows 1
 *   node tools/slice-sheet-smart.mjs splatblade_godot/assets/sprites/raw_ash_walk_6f.jpg splatblade_godot/assets/sprites/hero_ash_walk.png --cols 3 --rows 2
 *   node tools/slice-sheet-smart.mjs splatblade_godot/assets/sprites/raw_enemy.jpg splatblade_godot/assets/sprites/enemy.png --cols 1 --rows 1
 */

import fs from 'node:fs';
import path from 'node:path';
import sharp from 'sharp';

const args = process.argv.slice(2);
if (args.length < 2) {
  console.error('Usage: node tools/slice-sheet-smart.mjs <input> <output> [--cols N] [--rows M] [--cell 128] [--clear-upper] [--check <qa.png>]');
  process.exit(1);
}

const INPUT = path.resolve(process.cwd(), args[0]);
const OUTPUT = path.resolve(process.cwd(), args[1]);

function getFlag(name, fallback) {
  const idx = args.indexOf(name);
  if (idx !== -1 && idx + 1 < args.length) return args[idx + 1];
  return fallback;
}

const COLS = Number(getFlag('--cols', '4'));
const ROWS = Number(getFlag('--rows', '1'));
const CELL = Number(getFlag('--cell', '128'));
const TOTAL = COLS * ROWS;
const CLEAR_UPPER = args.includes('--clear-upper');
const CHECK_OUT = getFlag('--check', '');

if (!fs.existsSync(INPUT)) {
  console.error(`Missing source image: ${INPUT}`);
  process.exit(1);
}

fs.mkdirSync(path.dirname(OUTPUT), { recursive: true });

const { data, info } = await sharp(INPUT).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
const { width, height } = info;

// 1. Flood-fill remove outer white background
const visited = new Uint8Array(width * height);
const queue = [];
const isBg = (idx) => {
  const r = data[idx * 4], g = data[idx * 4 + 1], b = data[idx * 4 + 2];
  const maxC = Math.max(r, g, b), minC = Math.min(r, g, b);
  return r > 230 && g > 230 && b > 230 && (maxC - minC) < 22;
};

for (let x = 0; x < width; x++) queue.push(x, (height - 1) * width + x);
for (let y = 0; y < height; y++) queue.push(y * width, y * width + (width - 1));

while (queue.length > 0) {
  const idx = queue.pop();
  if (visited[idx]) continue;
  visited[idx] = 1;
  if (!isBg(idx)) continue;
  data[idx * 4 + 3] = 0;
  const x = idx % width, y = Math.floor(idx / width);
  if (x > 0) queue.push(idx - 1);
  if (x + 1 < width) queue.push(idx + 1);
  if (y > 0) queue.push(idx - width);
  if (y + 1 < height) queue.push(idx + width);
}

// 2. 2D Connected-Component Labeling on opaque pixels
const labels = new Int32Array(width * height);
const comps = [];
let curLabel = 0;

for (let i = 0; i < width * height; i++) {
  if (data[i * 4 + 3] <= 20 || labels[i] !== 0) continue;
  curLabel++;
  let minX = width, maxX = 0, minY = height, maxY = 0, count = 0, sumX = 0, sumY = 0;
  const q = [i];
  labels[i] = curLabel;
  while (q.length > 0) {
    const idx = q.pop();
    const x = idx % width, y = Math.floor(idx / width);
    count++;
    sumX += x;
    sumY += y;
    if (x < minX) minX = x;
    if (x > maxX) maxX = x;
    if (y < minY) minY = y;
    if (y > maxY) maxY = y;
    if (x > 0 && labels[idx - 1] === 0 && data[(idx - 1) * 4 + 3] > 20) { labels[idx - 1] = curLabel; q.push(idx - 1); }
    if (x + 1 < width && labels[idx + 1] === 0 && data[(idx + 1) * 4 + 3] > 20) { labels[idx + 1] = curLabel; q.push(idx + 1); }
    if (y > 0 && labels[idx - width] === 0 && data[(idx - width) * 4 + 3] > 20) { labels[idx - width] = curLabel; q.push(idx - width); }
    if (y + 1 < height && labels[idx + width] === 0 && data[(idx + width) * 4 + 3] > 20) { labels[idx + width] = curLabel; q.push(idx + width); }
  }
  comps.push({ id: curLabel, count, cx: sumX / count, cy: sumY / count, minX, maxX, minY, maxY });
}

if (comps.length < TOTAL) {
  console.error(`Expected at least ${TOTAL} character components, found ${comps.length}`);
  process.exit(1);
}

// Pick the N largest character bodies and sort in reading order (row by row, left to right)
const topBodies = comps.sort((a, b) => b.count - a.count).slice(0, TOTAL);
const rowBand = height / Math.max(ROWS, 1);
topBodies.sort((a, b) => {
  const rowA = Math.floor(a.cy / rowBand);
  const rowB = Math.floor(b.cy / rowBand);
  if (rowA !== rowB) return rowA - rowB;
  return a.cx - b.cx;
});

const bodySlotMap = new Map(topBodies.map((c, idx) => [c.id, idx]));
const labelToSlot = new Int16Array(curLabel + 1).fill(-1);

for (const c of comps) {
  if (bodySlotMap.has(c.id)) {
    labelToSlot[c.id] = bodySlotMap.get(c.id);
  } else if (c.count >= 4) {
    // Attach floating sparkles / motion lines to the nearest main body in 2D space
    let bestSlot = 0;
    let bestDist = Infinity;
    for (let s = 0; s < TOTAL; s++) {
      const d = Math.hypot(c.cx - topBodies[s].cx, (c.cy - topBodies[s].cy) * 1.4);
      if (d < bestDist) {
        bestDist = d;
        bestSlot = s;
      }
    }
    labelToSlot[c.id] = bestSlot;
  }
}

// 3. Extract each frame cleanly, clear enclosed pure-white background pockets, and pack bottom-aligned
const composites = [];
const pad = Math.round(Math.min(width, height) * 0.08);

for (let s = 0; s < TOTAL; s++) {
  const b = topBodies[s];
  const x0 = Math.max(0, b.minX - pad);
  const x1 = Math.min(width, b.maxX + pad);
  const y0 = Math.max(0, b.minY - pad);
  const y1 = Math.min(height, b.maxY + pad);
  const cw = x1 - x0;
  const ch = y1 - y0;
  const cropBuf = Buffer.alloc(cw * ch * 4);

  for (let y = 0; y < ch; y++) {
    for (let x = 0; x < cw; x++) {
      const gi = (y0 + y) * width + (x0 + x);
      const lbl = labels[gi];
      if (lbl > 0 && labelToSlot[lbl] === s) {
        const p = (y * cw + x) * 4;
        cropBuf[p] = data[gi * 4];
        cropBuf[p + 1] = data[gi * 4 + 1];
        cropBuf[p + 2] = data[gi * 4 + 2];
        cropBuf[p + 3] = data[gi * 4 + 3];
      }
    }
  }

  // Clear enclosed flat pure-white background pockets (e.g. between staff/skirt/legs/arms)
  const minClearY = Math.floor(ch * (CLEAR_UPPER ? 0.24 : 0.36));
  for (let y = minClearY; y < ch; y++) {
    for (let x = 0; x < cw; x++) {
      const p = (y * cw + x) * 4;
      if (cropBuf[p + 3] === 0) continue;
      const r = cropBuf[p], g = cropBuf[p + 1], b2 = cropBuf[p + 2];
      if (r > 242 && g > 242 && b2 > 242 && (Math.max(r, g, b2) - Math.min(r, g, b2)) < 12) {
        cropBuf[p + 3] = 0;
      }
    }
  }

  const maxW = CELL - 8;
  const maxH = CELL - 12;
  const frameBuf = await sharp(cropBuf, { raw: { width: cw, height: ch, channels: 4 } })
    .trim()
    .resize({ width: maxW, height: maxH, fit: 'inside', kernel: sharp.kernel.nearest })
    .png()
    .toBuffer({ resolveWithObject: true });

  const left = s * CELL + Math.floor((CELL - frameBuf.info.width) / 2);
  const top = CELL - 6 - frameBuf.info.height;
  composites.push({ input: frameBuf.data, left, top });
}

const outW = CELL * TOTAL;
await sharp({
  create: { width: outW, height: CELL, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } },
})
  .composite(composites)
  .png()
  .toFile(OUTPUT);

console.log(`Exported ${TOTAL}-frame sprite strip: ${OUTPUT} (${outW}x${CELL})`);

if (CHECK_OUT) {
  const checkPath = path.resolve(process.cwd(), CHECK_OUT);
  await sharp({
    create: { width: outW, height: CELL, channels: 4, background: { r: 24, g: 20, b: 32, alpha: 1 } },
  })
    .composite([{ input: OUTPUT }])
    .png()
    .toFile(checkPath);
  console.log(`Saved dark QA preview: ${checkPath}`);
}
