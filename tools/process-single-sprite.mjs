import fs from 'node:fs';
import path from 'node:path';
import sharp from 'sharp';

const inputArg = process.argv[2] || 'splatblade_godot/assets/sprites/raw_enemy_raider.jpg';
const outputArg = process.argv[3] || 'splatblade_godot/assets/sprites/enemy_raider.png';
const INPUT = path.resolve(process.cwd(), inputArg);
const OUTPUT = path.resolve(process.cwd(), outputArg);

if (!fs.existsSync(INPUT)) {
  console.error(`Missing source image: ${INPUT}`);
  process.exit(1);
}

const { data, info } = await sharp(INPUT).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
const { width, height } = info;
const visited = new Uint8Array(width * height);
const queue = [];

const isBg = (idx) => {
  const r = data[idx * 4], g = data[idx * 4 + 1], b = data[idx * 4 + 2];
  const maxC = Math.max(r, g, b), minC = Math.min(r, g, b);
  return r > 232 && g > 232 && b > 232 && (maxC - minC) < 22;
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

// Also clear enclosed white pockets in lower 65%
const minClearY = Math.floor(height * 0.35);
for (let y = minClearY; y < height; y++) {
  for (let x = 0; x < width; x++) {
    const idx = (y * width + x) * 4;
    if (data[idx + 3] === 0) continue;
    const r = data[idx], g = data[idx + 1], b = data[idx + 2];
    const maxC = Math.max(r, g, b), minC = Math.min(r, g, b);
    if (r > 238 && g > 238 && b > 238 && (maxC - minC) < 14) {
      data[idx + 3] = 0;
    }
  }
}

const out = await sharp(data, { raw: { width, height, channels: 4 } })
  .trim()
  .resize({ width: 120, height: 120, fit: 'inside', kernel: sharp.kernel.nearest })
  .extend({ top: 4, bottom: 4, left: 4, right: 4, background: { r: 0, g: 0, b: 0, alpha: 0 } })
  .png()
  .toFile(OUTPUT);

console.log(`Exported sprite: ${OUTPUT} (${out.width}x${out.height})`);
