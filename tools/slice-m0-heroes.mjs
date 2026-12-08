import fs from 'node:fs';
import path from 'node:path';
import sharp from 'sharp';

const ROOT = process.cwd();
const INPUT = path.join(ROOT, 'splatblade_godot/assets/sprites/raw_m0_heroes.jpg');
const OUT_DIR = path.join(ROOT, 'splatblade_godot/assets/sprites');
const NAMES = ['hero_ash', 'hero_lyra', 'hero_mia'];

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
  return r > 232 && g > 232 && b > 232 && (maxC - minC) < 22;
};

for (let x = 0; x < width; x++) {
  queue.push(x, (height - 1) * width + x);
}
for (let y = 0; y < height; y++) {
  queue.push(y * width, y * width + (width - 1));
}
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

// 2. Find horizontal non-empty spans (columns containing opaque pixels)
const colOpaque = new Uint32Array(width);
for (let y = 0; y < height; y++) {
  for (let x = 0; x < width; x++) {
    if (data[(y * width + x) * 4 + 3] > 20) {
      colOpaque[x]++;
    }
  }
}

const spans = [];
let inSpan = false;
let startX = 0;
for (let x = 0; x < width; x++) {
  if (colOpaque[x] > 3 && !inSpan) {
    inSpan = true;
    startX = x;
  } else if (colOpaque[x] <= 3 && inSpan) {
    if (x - startX > 40) spans.push([startX, x]);
    inSpan = false;
  }
}
if (inSpan && width - startX > 40) spans.push([startX, width]);

if (spans.length !== 3) {
  console.error(`Expected 3 character spans, found ${spans.length}:`, spans);
  process.exit(1);
}

for (let i = 0; i < 3; i++) {
  const [sx, ex] = spans[i];
  const cw = ex - sx;
  const cropBuf = Buffer.alloc(cw * height * 4);
  for (let y = 0; y < height; y++) {
    const srcOffset = (y * width + sx) * 4;
    const dstOffset = y * cw * 4;
    data.copy(cropBuf, dstOffset, srcOffset, srcOffset + cw * 4);
  }

  const trimmed = await sharp(cropBuf, {
    raw: { width: cw, height, channels: 4 },
  })
    .trim()
    .resize({ width: 116, height: 116, fit: 'inside', kernel: sharp.kernel.nearest })
    .extend({
      top: 6,
      bottom: 6,
      left: 6,
      right: 6,
      background: { r: 0, g: 0, b: 0, alpha: 0 },
    })
    .png()
    .toFile(path.join(OUT_DIR, `${NAMES[i]}.png`));

  console.log(`Exported ${NAMES[i]}.png (${trimmed.width}x${trimmed.height}) from x=${sx}..${ex}`);
}
