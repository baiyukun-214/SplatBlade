import fs from 'node:fs';
import path from 'node:path';
import sharp from 'sharp';

const DIR = path.join(process.cwd(), 'splatblade_godot/assets/portraits');
const IDS = ['ash', 'lyra', 'mia'];

for (const id of IDS) {
  const input = path.join(DIR, `raw_portrait_${id}.jpg`);
  const output = path.join(DIR, `portrait_${id}.png`);
  if (!fs.existsSync(input)) {
    console.warn(`Skipping missing portrait: ${input}`);
    continue;
  }

  const { data, info } = await sharp(input).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  const { width, height } = info;
  const visited = new Uint8Array(width * height);
  const queue = [];

  const isBg = (idx) => {
    const r = data[idx * 4], g = data[idx * 4 + 1], b = data[idx * 4 + 2];
    const maxC = Math.max(r, g, b), minC = Math.min(r, g, b);
    return r > 236 && g > 236 && b > 236 && (maxC - minC) < 18;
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

  // Softly fade 1px white fringe touching transparent pixels
  for (let y = 1; y < height - 1; y++) {
    for (let x = 1; x < width - 1; x++) {
      const idx = y * width + x;
      if (data[idx * 4 + 3] === 0) continue;
      const nearTrans =
        data[(idx - 1) * 4 + 3] === 0 ||
        data[(idx + 1) * 4 + 3] === 0 ||
        data[(idx - width) * 4 + 3] === 0 ||
        data[(idx + width) * 4 + 3] === 0;
      if (nearTrans) {
        const r = data[idx * 4], g = data[idx * 4 + 1], b = data[idx * 4 + 2];
        if (r > 215 && g > 215 && b > 215) {
          data[idx * 4 + 3] = Math.round(data[idx * 4 + 3] * 0.35);
        }
      }
    }
  }

  await sharp(data, { raw: { width, height, channels: 4 } })
    .trim()
    .resize({ width: 768, height: 768, fit: 'inside' })
    .png()
    .toFile(output);

  console.log(`Exported clean portrait: portrait_${id}.png`);
}
