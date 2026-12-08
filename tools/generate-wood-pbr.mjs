import fs from 'node:fs';
import path from 'node:path';
import sharp from 'sharp';

const OUT = path.join(process.cwd(), 'splatblade_godot/assets/textures');
fs.mkdirSync(OUT, { recursive: true });

function hash(x, y, seed = 0) {
  let n = Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(seed, 1442695041);
  n = (n ^ (n >>> 13)) * 1274126177;
  return ((n ^ (n >>> 16)) >>> 0) / 4294967295;
}

async function savePbrSet(name, size, heightFn, colorFn, roughFn) {
  const albedo = Buffer.alloc(size * size * 4);
  const rough = Buffer.alloc(size * size * 4);
  const normal = Buffer.alloc(size * size * 4);
  const heights = new Float32Array(size * size);

  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      heights[y * size + x] = heightFn(x, y, size);
    }
  }

  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const idx = (y * size + x) * 4;
      const h = heights[y * size + x];
      const [r, g, b] = colorFn(x, y, h, size);
      albedo[idx] = Math.max(0, Math.min(255, Math.round(r)));
      albedo[idx + 1] = Math.max(0, Math.min(255, Math.round(g)));
      albedo[idx + 2] = Math.max(0, Math.min(255, Math.round(b)));
      albedo[idx + 3] = 255;

      const rv = Math.max(0, Math.min(255, Math.round(roughFn(x, y, h, size) * 255)));
      rough[idx] = rv;
      rough[idx + 1] = rv;
      rough[idx + 2] = rv;
      rough[idx + 3] = 255;

      const hL = heights[y * size + ((x - 1 + size) % size)];
      const hR = heights[y * size + ((x + 1) % size)];
      const hU = heights[((y - 1 + size) % size) * size + x];
      const hD = heights[((y + 1) % size) * size + x];
      const strength = 3.2;
      let nx = (hL - hR) * strength;
      let ny = (hU - hD) * strength;
      let nz = 1.0;
      const len = Math.hypot(nx, ny, nz);
      nx /= len; ny /= len; nz /= len;
      normal[idx] = Math.round((nx * 0.5 + 0.5) * 255);
      normal[idx + 1] = Math.round((ny * 0.5 + 0.5) * 255);
      normal[idx + 2] = Math.round((nz * 0.5 + 0.5) * 255);
      normal[idx + 3] = 255;
    }
  }

  await sharp(albedo, { raw: { width: size, height: size, channels: 4 } }).png().toFile(path.join(OUT, `${name}_albedo.png`));
  await sharp(normal, { raw: { width: size, height: size, channels: 4 } }).png().toFile(path.join(OUT, `${name}_normal.png`));
  await sharp(rough, { raw: { width: size, height: size, channels: 4 } }).png().toFile(path.join(OUT, `${name}_roughness.png`));
  console.log(`Generated PBR pixel texture set: ${name} (${size}x${size})`);
}

// 4. Medieval Oak Wood Planks (64x64)
await savePbrSet(
  'wood_plank',
  64,
  (x, y) => {
    const oy = y % 16;
    if (oy === 0) return 0.12;
    const grain = Math.sin(x * 0.45 + hash(Math.floor(x / 4), Math.floor(y / 16), 31) * 6.0) * 0.08;
    const bevel = (oy === 1 || oy === 15) ? 0.62 : 0.86;
    return bevel + grain + (hash(x, y, 71) - 0.5) * 0.08;
  },
  (x, y, h) => {
    const plank = Math.floor(y / 16);
    const tone = (hash(plank, 1, 88) - 0.5) * 20;
    if (h < 0.25) return [42, 26, 16];
    const grain = (hash(Math.floor(x / 2), y, 13) - 0.5) * 14;
    return [112 + tone + grain, 74 + tone * 0.7 + grain * 0.7, 46 + tone * 0.4 + grain * 0.5];
  },
  (_x, _y, h) => (h < 0.25 ? 0.95 : 0.76)
);
