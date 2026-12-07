#!/usr/bin/env node
/**
 * 批量将纯白底像素立绘（PNG/JPG）转换为 SplatBlade 游戏资产：
 *   1. 从四边泛洪抠除纯白背景（不误伤角色衣服内部的白色高光）
 *   2. 轻度去白边（defringe）
 *   3. 自动裁切透明边距并输出：
 *      - public/art/cast/<name>.webp      （场景/战棋全身站立图）
 *      - public/art/speakers/<name>.webp  （对白半身头像裁切）
 *
 * 用法：
 *   把保存好的原图放进 public/art/raw-npcs/（如 torin.jpg, vivian.jpg ...）
 *   执行：node tools/process-npc-sprites.mjs
 */

import fs from 'node:fs/promises';
import path from 'node:path';
import sharp from 'sharp';

const ROOT = process.cwd();
const RAW_DIR = path.join(ROOT, 'public/art/raw-npcs');
const CAST_DIR = path.join(ROOT, 'public/art/cast');
const SPEAKER_DIR = path.join(ROOT, 'public/art/speakers');

const WHITE_THRESHOLD = 242; // 判定为纯白背景的 RGB 阈值
const FRINGE_THRESHOLD = 215; // 边缘去白边阈值

async function floodFillWhiteToTransparent(inputPath) {
  const { data, info } = await sharp(inputPath)
    .ensureAlpha()
    .raw()
    .toBuffer({ resolveWithObject: true });

  const { width, height, channels } = info;
  const buf = Buffer.from(data);
  const visited = new Uint8Array(width * height);
  const queue = new Int32Array(width * height);
  let head = 0;
  let tail = 0;

  const isBgWhite = (idx) => {
    const o = idx * channels;
    return (
      buf[o] >= WHITE_THRESHOLD &&
      buf[o + 1] >= WHITE_THRESHOLD &&
      buf[o + 2] >= WHITE_THRESHOLD
    );
  };

  const enqueue = (x, y) => {
    const idx = y * width + x;
    if (visited[idx] || !isBgWhite(idx)) return;
    visited[idx] = 1;
    queue[tail++] = idx;
  };

  // 从图像四条边入队，保证只抠外部背景，不误伤角色内部白色区域
  for (let x = 0; x < width; x++) {
    enqueue(x, 0);
    enqueue(x, height - 1);
  }
  for (let y = 0; y < height; y++) {
    enqueue(0, y);
    enqueue(width - 1, y);
  }

  while (head < tail) {
    const idx = queue[head++];
    const o = idx * channels;
    buf[o + 3] = 0;

    const x = idx % width;
    const y = (idx - x) / width;
    if (x > 0) enqueue(x - 1, y);
    if (x + 1 < width) enqueue(x + 1, y);
    if (y > 0) enqueue(x, y - 1);
    if (y + 1 < height) enqueue(x, y + 1);
  }

  // 单层边缘去白边（仅处理紧贴透明背景的浅白杂像素）
  const toClear = [];
  for (let y = 1; y < height - 1; y++) {
    for (let x = 1; x < width - 1; x++) {
      const idx = y * width + x;
      const o = idx * channels;
      if (buf[o + 3] === 0) continue;
      if (
        buf[o] >= FRINGE_THRESHOLD &&
        buf[o + 1] >= FRINGE_THRESHOLD &&
        buf[o + 2] >= FRINGE_THRESHOLD
      ) {
        const neighbors = [idx - 1, idx + 1, idx - width, idx + width];
        if (neighbors.some((n) => buf[n * channels + 3] === 0)) {
          toClear.push(o);
        }
      }
    }
  }
  for (const o of toClear) buf[o + 3] = 0;

  return sharp(buf, { raw: { width, height, channels } }).trim();
}

async function main() {
  await fs.mkdir(RAW_DIR, { recursive: true });
  await fs.mkdir(CAST_DIR, { recursive: true });
  await fs.mkdir(SPEAKER_DIR, { recursive: true });

  const entries = (await fs.readdir(RAW_DIR)).filter((f) =>
    /\.(png|jpe?g|webp)$/i.test(f),
  );

  if (entries.length === 0) {
    console.log(`请先将纯白底 NPC 原图放入 ${RAW_DIR}，再重新运行本脚本。`);
    return;
  }

  for (const file of entries) {
    const name = path.basename(file, path.extname(file)).toLowerCase();
    const inputPath = path.join(RAW_DIR, file);
    const trimmed = await floodFillWhiteToTransparent(inputPath);
    const trimmedPng = await trimmed.png().toBuffer();
    const meta = await sharp(trimmedPng).metadata();

    // 1. 导出全身站立图（限制最大高度 768px，贴合现有 cast/*.webp 体积与清晰度）
    const castOut = path.join(CAST_DIR, `${name}.webp`);
    await sharp(trimmedPng)
      .resize({ height: 768, withoutEnlargement: true, kernel: sharp.kernel.nearest })
      .webp({ quality: 90, alphaQuality: 100 })
      .toFile(castOut);

    // 2. 导出上半身对白立绘（取顶部 58% 区域）
    const speakerOut = path.join(SPEAKER_DIR, `${name}.webp`);
    const cropH = Math.max(1, Math.round((meta.height ?? 512) * 0.58));
    await sharp(trimmedPng)
      .extract({ left: 0, top: 0, width: meta.width ?? 512, height: cropH })
      .trim()
      .resize({ height: 512, withoutEnlargement: true, kernel: sharp.kernel.nearest })
      .webp({ quality: 90, alphaQuality: 100 })
      .toFile(speakerOut);

    console.log(`✔ ${name}: 已生成 cast/${name}.webp & speakers/${name}.webp`);
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
