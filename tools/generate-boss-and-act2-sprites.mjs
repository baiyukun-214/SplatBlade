#!/usr/bin/env node
// Generate the Act II Frost Wraith. Luna's painted base and portrait must
// stay intact. Run tools/draw_luna.py for her 80px animation strips.

import path from 'node:path';
import sharp from 'sharp';

const SPRITE_DIR = path.resolve(process.cwd(), 'splatblade_godot/assets/sprites');
async function loadRaw(p) {
  return sharp(p).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
}

/** Recolor a sprite strip or single sprite with a crisp pixel-art palette transform */
function recolorSprite(src, w, h, transformFn) {
  const out = Buffer.from(src);
  for (let i = 0; i < w * h; i++) {
    const p = i * 4;
    if (out[p + 3] < 20) continue;
    const [nr, ng, nb] = transformFn(out[p], out[p + 1], out[p + 2]);
    out[p] = Math.max(0, Math.min(255, Math.round(nr)));
    out[p + 1] = Math.max(0, Math.min(255, Math.round(ng)));
    out[p + 2] = Math.max(0, Math.min(255, Math.round(nb)));
  }
  return out;
}

// --- FROST WRAITH (Act II Enemy: Ethereal Ice-Cyan + Aurora Violet) ---
function frostWraithPalette(r, g, b) {
  const lum = 0.299 * r + 0.587 * g + 0.114 * b;
  if (lum > 150) {
    return [lum * 0.72, Math.min(255, lum * 1.05), Math.min(255, lum * 1.25)];
  }
  return [lum * 0.48, lum * 0.65, Math.min(255, lum * 1.28 + 25)];
}

async function deriveSprite(srcName, outName, paletteFn) {
  const srcPath = path.join(SPRITE_DIR, srcName);
  const { data, info } = await loadRaw(srcPath);
  const rec = recolorSprite(data, info.width, info.height, paletteFn);
  await sharp(rec, { raw: { width: info.width, height: info.height, channels: 4 } })
    .png()
    .toFile(path.join(SPRITE_DIR, outName));
  console.log(`Generated ${outName} (${info.width}x${info.height})`);
}

// Generate Frost Wraith (Act II Enemy)
await deriveSprite('enemy_raider.png', 'enemy_frost_wraith.png', frostWraithPalette);
await deriveSprite('enemy_raider_attack.png', 'enemy_frost_wraith_attack.png', frostWraithPalette);
