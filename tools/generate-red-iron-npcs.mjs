#!/usr/bin/env node
/**
 * Generates distinct pixel-art sprites + 6-frame walk cycles for Red Iron Town NPCs
 * matching the exact 128x128 HD-2D pixel density of hero_ash.png / npc_gareth.png:
 *   - npc_martha.png          (Tavern Innkeeper — burgundy apron & auburn hair)
 *   - npc_atie.png            (Veteran Miner — brass lantern helm & brown work vest)
 *   - npc_lorin.png           (Wandering Bard — emerald & gold traveling cloak)
 *   - npc_guard.png + _walk   (Red Iron Guard — steel armor & crimson tabard)
 *   - npc_merchant.png + _walk(Ore Merchant — warm ochre hooded tunic)
 *   - npc_townswoman.png + _walk (Townswoman — sage-cream shawl)
 *   - npc_mechanic.png + _walk(Steam Apprentice — copper-olive work gear)
 */

import path from 'node:path';
import sharp from 'sharp';

const SPRITE_DIR = path.resolve(process.cwd(), 'splatblade_godot/assets/sprites');
const CELL = 128;

async function loadRaw(name) {
  return sharp(path.join(SPRITE_DIR, name)).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
}

function createBuf(w, h) {
  return Buffer.alloc(w * h * 4);
}

function rgbToHsl(r, g, b) {
  r /= 255; g /= 255; b /= 255;
  const max = Math.max(r, g, b), min = Math.min(r, g, b);
  let h = 0, s = 0, l = (max + min) / 2;
  if (max !== min) {
    const d = max - min;
    s = l > 0.5 ? d / (2 - max - min) : d / (max + min);
    if (max === r) h = ((g - b) / d + (g < b ? 6 : 0)) / 6;
    else if (max === g) h = ((b - r) / d + 2) / 6;
    else h = ((r - g) / d + 4) / 6;
  }
  return [h * 360, s, l];
}

function hslToRgb(h, s, l) {
  h = ((h % 360) + 360) % 360 / 360;
  if (s === 0) {
    const v = Math.round(l * 255);
    return [v, v, v];
  }
  const q = l < 0.5 ? l * (1 + s) : l + s - l * s;
  const p = 2 * l - q;
  const hue2rgb = (t) => {
    if (t < 0) t += 1;
    if (t > 1) t -= 1;
    if (t < 1 / 6) return p + (q - p) * 6 * t;
    if (t < 1 / 2) return q;
    if (t < 2 / 3) return p + (q - p) * (2 / 3 - t) * 6;
    return p;
  };
  return [Math.round(hue2rgb(h + 1 / 3) * 255), Math.round(hue2rgb(h) * 255), Math.round(hue2rgb(h - 1 / 3) * 255)];
}

function isSkin(r, g, b) {
  return r > 155 && g > 100 && b > 65 && r > g + 12 && g > b + 6 && (r - b) < 120;
}

function recolorSprite(data, w, h, transformFn) {
  const out = Buffer.from(data);
  for (let i = 0; i < w * h; i++) {
    const p = i * 4;
    if (out[p + 3] < 24) continue;
    const r = out[p], g = out[p + 1], b = out[p + 2];
    // Preserve crisp dark pixel outlines and facial skin tones
    if (r + g + b < 95 || isSkin(r, g, b)) continue;
    const [nr, ng, nb] = transformFn(r, g, b);
    out[p] = Math.max(0, Math.min(255, Math.round(nr)));
    out[p + 1] = Math.max(0, Math.min(255, Math.round(ng)));
    out[p + 2] = Math.max(0, Math.min(255, Math.round(nb)));
  }
  return out;
}

function warpFrame(src, W, H, { dy = 0, angleDeg = 0, shearX = 0, legShift = 0 } = {}) {
  const out = createBuf(CELL, CELL);
  const rad = (angleDeg * Math.PI) / 180;
  const cosA = Math.cos(-rad);
  const sinA = Math.sin(-rad);
  const offsetX = Math.floor((CELL - W) / 2);
  const offsetY = CELL - H - 2;
  const pivotX = W / 2;
  const pivotY = H - 8;

  for (let y = 0; y < CELL; y++) {
    for (let x = 0; x < CELL; x++) {
      let lx = x - offsetX - pivotX;
      let ly = y - offsetY - dy - pivotY;
      lx -= shearX * ly;
      const rx = lx * cosA - ly * sinA + pivotX;
      const ry = lx * sinA + ly * cosA + pivotY;
      let sx = Math.round(rx);
      let sy = Math.round(ry);
      if (legShift !== 0 && sy > H * 0.72) {
        if (sx < W * 0.5) { sx += legShift; sy -= Math.abs(legShift) > 1 ? 1 : 0; }
        else { sx -= legShift; }
      }
      if (sx < 0 || sx >= W || sy < 0 || sy >= H) continue;
      const si = (sy * W + sx) * 4;
      if (src[si + 3] < 20) continue;
      const oi = (y * CELL + x) * 4;
      out[oi] = src[si]; out[oi + 1] = src[si + 1]; out[oi + 2] = src[si + 2]; out[oi + 3] = src[si + 3];
    }
  }
  return out;
}

async function saveWalkStrip(buf, W, H, outName) {
  const frames = [
    warpFrame(buf, W, H, { dy: 0, angleDeg: 2, shearX: 0.04, legShift: 4 }),
    warpFrame(buf, W, H, { dy: -3, angleDeg: 3, shearX: 0.05, legShift: 2 }),
    warpFrame(buf, W, H, { dy: -1, angleDeg: 1, shearX: 0.02, legShift: 0 }),
    warpFrame(buf, W, H, { dy: 0, angleDeg: -1, shearX: 0.03, legShift: -4 }),
    warpFrame(buf, W, H, { dy: -3, angleDeg: 2, shearX: 0.05, legShift: -2 }),
    warpFrame(buf, W, H, { dy: -1, angleDeg: 0, shearX: 0.02, legShift: 0 }),
  ];
  const outW = CELL * frames.length;
  const strip = createBuf(outW, CELL);
  for (let f = 0; f < frames.length; f++) {
    const fb = frames[f];
    for (let y = 0; y < CELL; y++) {
      for (let x = 0; x < CELL; x++) {
        const si = (y * CELL + x) * 4;
        const di = (y * outW + (f * CELL + x)) * 4;
        strip[di] = fb[si]; strip[di + 1] = fb[si + 1]; strip[di + 2] = fb[si + 2]; strip[di + 3] = fb[si + 3];
      }
    }
  }
  await sharp(strip, { raw: { width: outW, height: CELL, channels: 4 } }).png().toFile(path.join(SPRITE_DIR, outName));
  console.log(`Generated ${outName}`);
}

const specs = [
  // 3 Story NPCs replacing duplicate hero sprites
  {
    src: 'hero_mia.png', dst: 'npc_martha.png', walk: false,
    fn: (r, g, b) => {
      const [h, s, l] = rgbToHsl(r, g, b);
      // Warm burgundy tavern apron & auburn hair
      if (h > 140 && h < 260) return hslToRgb(348, Math.min(0.68, s + 0.18), l * 0.88);
      return hslToRgb(18, Math.min(0.60, s + 0.10), l * 0.96);
    },
  },
  {
    src: 'hero_baldo.png', dst: 'npc_atie.png', walk: false,
    fn: (r, g, b) => {
      const [h, s, l] = rgbToHsl(r, g, b);
      // Soot-brown miner vest + golden brass lantern accents
      if (l > 0.62) return hslToRgb(42, 0.72, l);
      return hslToRgb(28, Math.min(0.42, s), l * 0.86);
    },
  },
  {
    src: 'hero_luna.png', dst: 'npc_lorin.png', walk: false,
    fn: (r, g, b) => {
      const [h, s, l] = rgbToHsl(r, g, b);
      // Forest-emerald & gold wandering bard cloak
      return hslToRgb(152, Math.min(0.62, s + 0.16), l * 0.94);
    },
  },
  // 4 Patrolling Townsfolk / Guard Archetypes (with 6-frame walk cycles)
  {
    src: 'npc_wagner.png', dst: 'npc_guard.png', walk: true,
    fn: (r, g, b) => {
      const [h, s, l] = rgbToHsl(r, g, b);
      // Steel grey + crimson Red Iron tabard
      if (s > 0.25) return hslToRgb(6, 0.62, l * 0.92);
      return hslToRgb(215, 0.14, l * 1.05);
    },
  },
  {
    src: 'npc_gareth.png', dst: 'npc_merchant.png', walk: true,
    fn: (r, g, b) => {
      const [h, s, l] = rgbToHsl(r, g, b);
      // Warm ochre / amber ore-merchant cloak
      return hslToRgb(38, Math.min(0.58, s + 0.14), l * 0.98);
    },
  },
  {
    src: 'hero_lyra.png', dst: 'npc_townswoman.png', walk: true,
    fn: (r, g, b) => {
      const [h, s, l] = rgbToHsl(r, g, b);
      // Sage-warm cream market shawl
      if (h > 170 && h < 260) return hslToRgb(95, 0.32, l * 0.92);
      return hslToRgb(32, Math.min(0.45, s), l * 0.94);
    },
  },
  {
    src: 'npc_gareth.png', dst: 'npc_mechanic.png', walk: true,
    fn: (r, g, b) => {
      const [h, s, l] = rgbToHsl(r, g, b);
      // Slate-teal steam workshop apprentice gear
      return hslToRgb(196, Math.min(0.48, s + 0.12), l * 0.92);
    },
  },
];

for (const sp of specs) {
  const { data, info } = await loadRaw(sp.src);
  const rec = recolorSprite(data, info.width, info.height, sp.fn);
  await sharp(rec, { raw: { width: info.width, height: info.height, channels: 4 } })
    .png()
    .toFile(path.join(SPRITE_DIR, sp.dst));
  console.log(`Generated ${sp.dst} (${info.width}x${info.height})`);
  if (sp.walk) {
    await saveWalkStrip(rec, info.width, info.height, sp.dst.replace('.png', '_walk.png'));
  }
}
