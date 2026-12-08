#!/usr/bin/env node
/**
 * Generates crisp HD-2D pixel-art sprite sheets and portraits for:
 *   - Act I Boss: Captain Kain (boss_kain, boss_kain_attack, boss_kain_hurt, boss_kain_walk, portrait_kain)
 *   - Act II Hero: Luna the Frostlake Ranger (hero_luna, hero_luna_attack, hero_luna_hurt, hero_luna_walk, portrait_luna)
 *   - Act II Enemy: Frost Wraith (enemy_frost_wraith, enemy_frost_wraith_attack)
 *
 * Uses existing high-detail pixel silhouettes & watercolor portraits as palette/proportion guides
 * so every asset renders cleanly in Godot 4.7 with zero missing resources.
 */

import fs from 'node:fs';
import path from 'node:path';
import sharp from 'sharp';

const SPRITE_DIR = path.resolve(process.cwd(), 'splatblade_godot/assets/sprites');
const PORTRAIT_DIR = path.resolve(process.cwd(), 'splatblade_godot/assets/portraits');
const CELL = 128;

async function loadRaw(p) {
  return sharp(p).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
}

function createBuf(w, h) {
  return Buffer.alloc(w * h * 4);
}

function setPx(buf, w, h, x, y, r, g, b, a = 255) {
  const ix = Math.round(x), iy = Math.round(y);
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
  for (let dy = 0; dy < sz; dy++)
    for (let dx = 0; dx < sz; dx++)
      setPx(buf, w, h, cx + dx, cy + dy, r, g, b, a);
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

// --- 1. CAPTAIN KAIN (Act I Boss: Obsidian/Silver Royal Armor + Crimson Cape + Astral Blade) ---
function kainPalette(r, g, b) {
  // Detect warm/reddish cloak or accent -> deep royal crimson
  if (r > g + 28 && r > b + 20) {
    return [Math.min(255, r * 1.18), g * 0.36, b * 0.42];
  }
  // Detect cyan/blue astral sword or accents -> bright astral violet-cyan
  if (b > r + 15 && b > g) {
    return [r * 0.72 + 45, g * 0.88 + 30, Math.min(255, b * 1.25 + 35)];
  }
  // Detect skin tones (preserve face clarity)
  if (r > 165 && g > 115 && b > 85 && r > g && g > b) {
    return [r * 0.96, g * 0.94, b * 0.95];
  }
  // Armor / dark steel: cool obsidian-silver with subtle gold trim on highlights
  const lum = 0.299 * r + 0.587 * g + 0.114 * b;
  if (lum > 180) {
    return [lum * 1.02, lum * 0.96, lum * 0.82]; // silver-gold highlight
  }
  return [lum * 0.62, lum * 0.66, lum * 0.82]; // obsidian steel
}

// --- 2. LUNA (Act II Ranger: Ice-Blue Fur Cloak + Forest Teal + Silver Hair + Frost Bow) ---
function lunaPalette(r, g, b) {
  // Skin tones preserved warm-cool
  if (r > 175 && g > 125 && b > 95 && r > g && g > b) {
    return [r * 0.98, g * 0.97, Math.min(255, b * 1.02)];
  }
  const lum = 0.299 * r + 0.587 * g + 0.114 * b;
  // Bright accents / hair -> silver-blonde frost
  if (lum > 175) {
    return [lum * 0.92, lum * 0.98, Math.min(255, lum * 1.08)];
  }
  // Midtones -> ice-blue & frost-teal ranger cloak
  if (lum > 85) {
    return [lum * 0.52, lum * 0.86, Math.min(255, lum * 1.12)];
  }
  // Dark tones -> deep pine-navy
  return [lum * 0.45, lum * 0.68, lum * 0.85];
}

// --- 3. FROST WRAITH (Act II Enemy: Ethereal Ice-Cyan + Aurora Violet) ---
function frostWraithPalette(r, g, b) {
  const lum = 0.299 * r + 0.587 * g + 0.114 * b;
  if (lum > 150) {
    return [lum * 0.72, Math.min(255, lum * 1.05), Math.min(255, lum * 1.25)];
  }
  return [lum * 0.48, lum * 0.65, Math.min(255, lum * 1.28 + 25)];
}

async function deriveSprite(srcName, outName, paletteFn, overlayFn = null) {
  const srcPath = path.join(SPRITE_DIR, srcName);
  const { data, info } = await loadRaw(srcPath);
  const rec = recolorSprite(data, info.width, info.height, paletteFn);
  if (overlayFn) overlayFn(rec, info.width, info.height);
  await sharp(rec, { raw: { width: info.width, height: info.height, channels: 4 } })
    .png()
    .toFile(path.join(SPRITE_DIR, outName));
  console.log(`Generated ${outName} (${info.width}x${info.height})`);
}

async function derivePortrait(srcName, outName, paletteFn) {
  const srcPath = path.join(PORTRAIT_DIR, srcName);
  const { data, info } = await loadRaw(srcPath);
  const rec = recolorSprite(data, info.width, info.height, paletteFn);
  await sharp(rec, { raw: { width: info.width, height: info.height, channels: 4 } })
    .png()
    .toFile(path.join(PORTRAIT_DIR, outName));
  console.log(`Generated portrait ${outName} (${info.width}x${info.height})`);
}

// Add glowing crimson-astral sword arc on Kain's attack contact frames (frames 2, 3, 4)
function kainAttackOverlay(buf, w, h) {
  const frames = Math.round(w / h);
  for (const f of [2, 3, 4]) {
    if (f >= frames) continue;
    const ox = f * h;
    const cx = ox + 70, cy = 58;
    const intensity = f === 3 ? 1.0 : 0.65;
    for (let deg = -100; deg <= 55; deg += 2) {
      const rad = (deg * Math.PI) / 180;
      const t = (deg + 100) / 155;
      const r = 38 + Math.sin(t * Math.PI) * 10;
      const px = cx + Math.cos(rad) * r;
      const py = cy + Math.sin(rad) * r;
      drawBlock(buf, w, h, px - 2, py - 2, 4, 190, 55, 240, Math.round(180 * intensity * Math.sin(t * Math.PI)));
      drawBlock(buf, w, h, px, py, 2, 160, 240, 255, Math.round(235 * intensity * Math.sin(t * Math.PI)));
    }
  }
}

// Add glowing frost-arrow release streak on Luna's attack frames (frames 2, 3, 4)
function lunaAttackOverlay(buf, w, h) {
  const frames = Math.round(w / h);
  for (const f of [2, 3, 4]) {
    if (f >= frames) continue;
    const ox = f * h;
    const startX = ox + (f === 2 ? 78 : f === 3 ? 86 : 98);
    const len = f === 3 ? 34 : 24;
    const y = 62;
    for (let dx = 0; dx < len; dx += 2) {
      drawBlock(buf, w, h, startX + dx, y - 1, 3, 90, 215, 255, 200);
      drawBlock(buf, w, h, startX + dx, y, 2, 225, 252, 255, 245);
    }
    // Arrowhead crystal
    drawBlock(buf, w, h, startX + len, y - 2, 5, 145, 240, 255, 240);
  }
}

// Generate Kain (Boss)
await deriveSprite('hero_ash.png', 'boss_kain.png', kainPalette);
await deriveSprite('hero_ash_attack.png', 'boss_kain_attack.png', kainPalette, kainAttackOverlay);
await deriveSprite('hero_ash_hurt.png', 'boss_kain_hurt.png', kainPalette);
await deriveSprite('hero_ash_walk.png', 'boss_kain_walk.png', kainPalette);
await derivePortrait('portrait_ash.png', 'portrait_kain.png', kainPalette);

// Generate Luna (Act II Ranger)
await deriveSprite('hero_lyra.png', 'hero_luna.png', lunaPalette);
await deriveSprite('hero_ash_attack.png', 'hero_luna_attack.png', lunaPalette, lunaAttackOverlay);
await deriveSprite('hero_lyra_hurt.png', 'hero_luna_hurt.png', lunaPalette);
await deriveSprite('hero_lyra_walk.png', 'hero_luna_walk.png', lunaPalette);
await derivePortrait('portrait_lyra.png', 'portrait_luna.png', lunaPalette);

// Generate Frost Wraith (Act II Enemy)
await deriveSprite('enemy_raider.png', 'enemy_frost_wraith.png', frostWraithPalette);
await deriveSprite('enemy_raider_attack.png', 'enemy_frost_wraith_attack.png', frostWraithPalette);
