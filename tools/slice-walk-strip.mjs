import fs from 'node:fs';
import path from 'node:path';
import sharp from 'sharp';

// Usage: node tools/slice-walk-strip.mjs <raw_image_path> <output_png_path> [cols] [rows]
const inputArg = process.argv[2] || 'splatblade_godot/assets/sprites/raw_ash_walk_6f.jpg';
const outputArg = process.argv[3] || 'splatblade_godot/assets/sprites/hero_ash_walk.png';
const COLS = Number(process.argv[4] || 3);
const ROWS = Number(process.argv[5] || 2);
const INPUT = path.resolve(process.cwd(), inputArg);
const OUTPUT = path.resolve(process.cwd(), outputArg);

if (!fs.existsSync(INPUT)) {
  console.error(`Missing source image: ${INPUT}`);
  process.exit(1);
}

const { data, info } = await sharp(INPUT).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
const { width, height } = info;

// 1. Flood-fill remove outer white background across the whole sheet
const visited = new Uint8Array(width * height);
const queue = [];
const isBg = (idx) => {
  const r = data[idx * 4], g = data[idx * 4 + 1], b = data[idx * 4 + 2];
  const maxC = Math.max(r, g, b), minC = Math.min(r, g, b);
  return r > 230 && g > 230 && b > 230 && (maxC - minC) < 24;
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

function findSpans(counts, minLen) {
  const spans = [];
  let inSpan = false, start = 0;
  for (let i = 0; i < counts.length; i++) {
    if (counts[i] > 3 && !inSpan) {
      inSpan = true;
      start = i;
    } else if (counts[i] <= 3 && inSpan) {
      if (i - start > minLen) spans.push([start, i]);
      inSpan = false;
    }
  }
  if (inSpan && counts.length - start > minLen) spans.push([start, counts.length]);
  return spans;
}

// 2. Find vertical row spans
const rowOpaque = new Uint32Array(height);
for (let y = 0; y < height; y++) {
  for (let x = 0; x < width; x++) {
    if (data[(y * width + x) * 4 + 3] > 20) rowOpaque[y]++;
  }
}
const rowSpans = findSpans(rowOpaque, 40);
if (rowSpans.length !== ROWS) {
  console.error(`Expected ${ROWS} rows, found ${rowSpans.length}:`, rowSpans);
  process.exit(1);
}

// 3. For each row, find horizontal column spans
const boxes = [];
for (const [ry0, ry1] of rowSpans) {
  const colOpaque = new Uint32Array(width);
  for (let y = ry0; y < ry1; y++) {
    for (let x = 0; x < width; x++) {
      if (data[(y * width + x) * 4 + 3] > 20) colOpaque[x]++;
    }
  }
  const colSpans = findSpans(colOpaque, 40);
  if (colSpans.length !== COLS) {
    console.error(`Expected ${COLS} cols in row ${ry0}..${ry1}, found ${colSpans.length}:`, colSpans);
    process.exit(1);
  }
  for (const [cx0, cx1] of colSpans) {
    boxes.push({ x0: cx0, y0: ry0, x1: cx1, y1: ry1 });
  }
}

// 4. Clear enclosed pure-white background pockets inside each character (e.g. between staff, arm, skirt & boot)
// Restrict to lower 68% of sprite height so eye/crystal highlights in the upper region stay intact
const CELL = 128;
const composites = [];

for (let i = 0; i < boxes.length; i++) {
  const { x0, y0, x1, y1 } = boxes[i];
  const cw = x1 - x0;
  const ch = y1 - y0;
  const cropBuf = Buffer.alloc(cw * ch * 4);
  for (let y = 0; y < ch; y++) {
    data.copy(cropBuf, y * cw * 4, ((y0 + y) * width + x0) * 4, ((y0 + y) * width + x0 + cw) * 4);
  }

  const minClearY = Math.floor(ch * 0.34);
  for (let y = minClearY; y < ch; y++) {
    for (let x = 0; x < cw; x++) {
      const idx = (y * cw + x) * 4;
      if (cropBuf[idx + 3] === 0) continue;
      const r = cropBuf[idx], g = cropBuf[idx + 1], b = cropBuf[idx + 2];
      const maxC = Math.max(r, g, b), minC = Math.min(r, g, b);
      if (r > 236 && g > 236 && b > 236 && (maxC - minC) < 16) {
        cropBuf[idx + 3] = 0;
      }
    }
  }

  const frameBuf = await sharp(cropBuf, { raw: { width: cw, height: ch, channels: 4 } })
    .trim()
    .resize({ width: 112, height: 116, fit: 'inside', kernel: sharp.kernel.nearest })
    .png()
    .toBuffer({ resolveWithObject: true });

  const left = i * CELL + Math.floor((CELL - frameBuf.info.width) / 2);
  const top = CELL - 6 - frameBuf.info.height;
  composites.push({ input: frameBuf.data, left, top });
}

await sharp({
  create: { width: CELL * boxes.length, height: CELL, channels: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } },
})
  .composite(composites)
  .png()
  .toFile(OUTPUT);

console.log(`Exported ${boxes.length}-frame walk strip: ${OUTPUT} (${CELL * boxes.length}x${CELL})`);
