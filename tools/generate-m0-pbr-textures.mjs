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

      // Sobel-style height -> normal map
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

// 1. Stone Cobble Bridge Deck (64x64)
await savePbrSet(
  'stone_cobble',
  64,
  (x, y) => {
    const row = Math.floor(y / 16);
    const ox = (x + (row % 2) * 8) % 16;
    const oy = y % 16;
    const isMortar = ox === 0 || oy === 0 || ox === 15;
    if (isMortar) return 0.15;
    const bevel = (ox === 1 || oy === 1 || oy === 14) ? 0.68 : 0.88;
    const brickSeed = row * 31 + Math.floor(((x + (row % 2) * 8) % 64) / 16);
    return bevel + (hash(x, y, brickSeed) - 0.5) * 0.14;
  },
  (x, y, h) => {
    const row = Math.floor(y / 16);
    const col = Math.floor(((x + (row % 2) * 8) % 64) / 16);
    const tone = (hash(col, row, 7) - 0.5) * 26;
    const moss = hash(x, y, 99) > 0.91 && h < 0.45;
    if (moss) return [68, 92, 52];
    if (h < 0.3) return [66, 58, 54];
    const speck = (hash(x, y, 3) - 0.5) * 14;
    return [142 + tone + speck, 130 + tone + speck, 118 + tone + speck];
  },
  (_x, _y, h) => (h < 0.3 ? 0.95 : 0.72 + (1.0 - h) * 0.18)
);

// 2. Weathered Stone Wall & Parapet (64x64)
await savePbrSet(
  'stone_wall',
  64,
  (x, y) => {
    const row = Math.floor(y / 16);
    const ox = (x + (row % 2) * 16) % 32;
    const oy = y % 16;
    if (ox === 0 || oy === 0) return 0.12;
    const bevel = (ox === 1 || oy === 1 || ox === 31 || oy === 15) ? 0.65 : 0.9;
    return bevel + (hash(x, y, 19) - 0.5) * 0.16;
  },
  (x, y, h) => {
    const row = Math.floor(y / 16);
    const col = Math.floor(((x + (row % 2) * 16) % 64) / 32);
    const tone = (hash(col, row, 42) - 0.5) * 24;
    if (h < 0.25) return [52, 48, 46];
    const moss = y > 46 && hash(x, y, 17) > 0.65;
    if (moss) return [64, 86, 48];
    const speck = (hash(x, y, 5) - 0.5) * 14;
    return [116 + tone + speck, 108 + tone + speck, 102 + tone + speck];
  },
  (_x, _y, h) => (h < 0.25 ? 0.96 : 0.78)
);

// 3. Mossy Dusk Riverbank Grass (64x64)
await savePbrSet(
  'grass_moss',
  64,
  (x, y) => 0.45 + hash(x, y, 11) * 0.45,
  (x, y, h) => {
    const n = hash(Math.floor(x / 2), Math.floor(y / 2), 23);
    const blade = hash(x, y, 53);
    if (blade > 0.84) return [124, 134, 62]; // warm golden grass tips
    if (n > 0.68) return [76, 98, 48];
    if (n < 0.22) return [82, 68, 46]; // earth patch
    return [62 + h * 26, 86 + h * 30, 44 + h * 12];
  },
  () => 0.9
);
