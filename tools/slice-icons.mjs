#!/usr/bin/env node
/**
 * 将 4x4 纯白底像素图标图集切分为独立透明背景 64x64 .webp 图标，
 * 输出到 public/art/icons/<id>.webp。
 *
 * 支持两批图集（存在哪批自动切哪批）：
 *   - public/art/raw-icons/items-4x4.jpg         (第 1 批：16 枚核心武器/防具/遗物/状态)
 *   - public/art/raw-icons/items-batch2-4x4.jpg  (第 2 批：16 枚食材/料理/牌局/成就/状态)
 *
 * 执行：node tools/slice-icons.mjs
 */

import fs from 'node:fs/promises';
import path from 'node:path';
import sharp from 'sharp';

const ROOT = process.cwd();
const RAW_DIR = path.join(ROOT, 'public/art/raw-icons');
const OUT_DIR = path.join(ROOT, 'public/art/icons');

const BATCHES = [
  {
    file: 'items-4x4.jpg',
    ids: [
      'rust_greatsword',
      'warden_emberblade',
      'starlight_astrolabe',
      'bram_warhammer',
      'armor_citadel_chainmail',
      'relic_morningstar_seal',
      'starlight_oath_ring',
      'relic_tipsy_dice',
      'relic_stardew_vial',
      'forge_roast',
      'frost_soup',
      'relic_star_lantern_charm',
      'status_shield',
      'status_vuln',
      'spell_ground_slam',
      'spell_chain_lightning',
    ],
  },
  {
    file: 'items-batch2-4x4.jpg',
    ids: [
      'ing_starberry',
      'ing_frost_shroom',
      'ing_wild_meat',
      'ing_dawn_spice',
      'meal_ranger_skewer',
      'meal_knight_stew',
      'meal_starlight_tea',
      'meal_dark_mystery',
      'card_star_ring',
      'ach_finale',
      'ach_perfect_forge',
      'ach_wild_treasure',
      'silas_frostblade',
      'void_end_blade',
      'status_stun',
      'status_heal',
    ],
  },
  {
    file: 'skills-4x4.jpg',
    ids: [
      'skill_ash_slash',
      'skill_ash_thunder',
      'skill_ash_tornado',
      'skill_ash_meteor',
      'skill_lyra_bolt',
      'skill_lyra_heal',
      'skill_bram_knock',
      'skill_bram_shield',
      'skill_bram_quake',
      'skill_silas_step',
      'skill_silas_chill',
      'skill_silas_exec',
      'skill_kael_shot',
      'skill_kael_rain',
      'skill_sera_aegis',
      'skill_sera_sanctuary',
    ],
  },
];

const WHITE_THRESHOLD = 240;

async function floodFillCutout(buf, width, height, channels) {
  const out = Buffer.from(buf);
  const visited = new Uint8Array(width * height);
  const queue = new Int32Array(width * height);
  let head = 0;
  let tail = 0;

  const isWhite = (idx) => {
    const o = idx * channels;
    return out[o] >= WHITE_THRESHOLD && out[o + 1] >= WHITE_THRESHOLD && out[o + 2] >= WHITE_THRESHOLD;
  };
  const push = (x, y) => {
    const idx = y * width + x;
    if (visited[idx] || !isWhite(idx)) return;
    visited[idx] = 1;
    queue[tail++] = idx;
  };

  for (let x = 0; x < width; x++) {
    push(x, 0);
    push(x, height - 1);
  }
  for (let y = 0; y < height; y++) {
    push(0, y);
    push(width - 1, y);
  }
  while (head < tail) {
    const idx = queue[head++];
    out[idx * channels + 3] = 0;
    const x = idx % width;
    const y = (idx - x) / width;
    if (x > 0) push(x - 1, y);
    if (x + 1 < width) push(x + 1, y);
    if (y > 0) push(x, y - 1);
    if (y + 1 < height) push(x, y + 1);
  }
  return sharp(out, { raw: { width, height, channels } }).trim();
}

async function processBatch(file, ids) {
  const rawPath = path.join(RAW_DIR, file);
  try {
    await fs.access(rawPath);
  } catch {
    console.log(`跳过 ${file}（尚未保存至 ${rawPath}）`);
    return;
  }

  const meta = await sharp(rawPath).metadata();
  const w = meta.width ?? 1024;
  const h = meta.height ?? 1024;
  const cellW = Math.floor(w / 4);
  const cellH = Math.floor(h / 4);

  for (let i = 0; i < ids.length; i++) {
    const id = ids[i];
    const col = i % 4;
    const row = Math.floor(i / 4);
    const { data, info } = await sharp(rawPath)
      .extract({ left: col * cellW, top: row * cellH, width: cellW, height: cellH })
      .ensureAlpha()
      .raw()
      .toBuffer({ resolveWithObject: true });

    const trimmed = await floodFillCutout(data, info.width, info.height, info.channels);
    const outPath = path.join(OUT_DIR, `${id}.webp`);
    await trimmed
      .resize(64, 64, { fit: 'contain', background: { r: 0, g: 0, b: 0, alpha: 0 }, kernel: sharp.kernel.nearest })
      .webp({ quality: 95, alphaQuality: 100 })
      .toFile(outPath);
    console.log(`✔ icons/${id}.webp`);
  }
}

async function main() {
  await fs.mkdir(RAW_DIR, { recursive: true });
  await fs.mkdir(OUT_DIR, { recursive: true });
  for (const batch of BATCHES) {
    await processBatch(batch.file, batch.ids);
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
