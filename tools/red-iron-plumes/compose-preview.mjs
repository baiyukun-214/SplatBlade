// Cuts the review video. In order: the town frame at its real pixel size, original on the left and the smoke
// composited on the right, with the chimney corner enlarged below; the whole smoke column on a dark and on a
// light plain background for two loops running; the furnace frame the same way with the steam on one grate,
// labelled as a cooling illustration; and the eight grates spraying together on a simple board. The steam plays
// once and then rests on its empty last frame, twice, so the single burst can be watched. Every frame carries
// the caption that this is an offline composite, not the game.
// Usage: node tools/red-iron-plumes/compose-preview.mjs [--atlas <dir>] [--out <file>] [--stills <dir>]
// Needs Node 22+, the project's dev dependencies (sharp) and ffmpeg with libx264 on the PATH.
// Reads artifacts/red-iron-plumes/ by default and writes docs/visuals/red-iron-plumes-preview.mp4, plus the
// stills preview-smoke.png, preview-plume.png, preview-steam.png, preview-board.png and preview-atlases.png.
import { spawn, spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { mkdir, readFile, stat } from 'node:fs/promises';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fail, isFile, parseArgs, previewVideo, replaceFile, repoRoot, requireNode22, resolvePlumesDir, resolvePlumesFile, writeFileSafe } from './plumes-lib.mjs';
import { FPS, SMOKE, STEAM } from './plume-fx.mjs';
import { CELL, CHIMNEY, FOUNDRY, MOUTH, TOWN } from './placement.mjs';
import { blend, board, coverage, keepLights, lavaFramesOn, loadShot, readAtlas } from './composite.mjs';

const require = createRequire(import.meta.url);
const sharp = require('sharp');

const USAGE = `usage: node tools/red-iron-plumes/compose-preview.mjs [--atlas <dir>] [--out <file>] [--stills <dir>]
  --atlas <dir>    where bake-plumes.mjs wrote the atlases; default artifacts/red-iron-plumes/
  --out <file>     the video to write; default docs/visuals/red-iron-plumes-preview.mp4
  --stills <dir>   where to write the preview stills; default the atlas directory`;
requireNode22();
const args = parseArgs(process.argv.slice(2), USAGE, ['atlas', 'out', 'stills']);
const atlasDir = await resolvePlumesDir(args.atlas);
const target = await resolvePlumesFile(args.out ?? previewVideo);
const stillsDir = await resolvePlumesDir(args.stills ?? args.atlas);

const W = 1920, H = 1080, BG = '#0f1216';
const INK = '#ece4d4', DIM = '#a89c88', GOLD = '#ffd257', ALERT = '#ff9a62';
const DARK_BG = '#1a2030', LIGHT_BG = '#d8d2c4'; // the two plain backgrounds of the full-column check
const FONT = path.join(repoRoot, 'splatblade_godot', 'assets', 'fonts', 'fusion_pixel_12px_mono.ttf');
// Each burst on the video: [frames held on the untouched picture, the ten frames of the burst, frames rested on
// its empty last frame]; played twice.
const WAIT = 6, REST = 14, CYCLE = WAIT + STEAM.frames + REST, CYCLES = 2, LOOPS = 2;

const ffmpeg = spawnSync('ffmpeg', ['-hide_banner', '-version'], { encoding: 'utf8' });
if (ffmpeg.error || ffmpeg.status !== 0) fail('ffmpeg was not found on the PATH, or does not run; it is needed to encode the video.\n' + (ffmpeg.error?.message ?? ffmpeg.stderr ?? ''));
const ffmpegVersion = (ffmpeg.stdout.match(/^ffmpeg version (\S+)/) || [])[1] ?? '?';
if (!(await isFile(FONT))) fail('The pixel font the game uses was not found: ' + FONT);
// sharp's text rendering goes through fontconfig, which has no default configuration file on a Mac that never
// installed one and says so on stderr. The captions do not depend on it: the font is loaded from its own file.
console.error('note: a "Fontconfig error: Cannot load default config file" line from libvips is harmless here; the captions use ' + path.relative(repoRoot, FONT));

// ---- text, in the game's own pixel font at whole multiples of its 12 px
const texts = new Map();
const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
function text(str, size, colour) {
  const key = size + '|' + colour + '|' + str;
  if (!texts.has(key))
    texts.set(
      key,
      sharp({ text: { text: `<span foreground="${colour}">${esc(str)}</span>`, fontfile: FONT, font: 'Fusion Pixel 12px Monospaced zh_hans', dpi: (size * 72) / 12, rgba: true } })
        .png()
        .toBuffer({ resolveWithObject: true })
        .then(({ data, info }) => ({ input: data, width: info.width })),
    );
  return texts.get(key);
}
// A text block with its left edge, its middle ('centre') or its right edge ('right') at x.
async function label(str, x, y, size = 24, colour = INK, align = 'left') {
  const t = await text(str, size, colour);
  return { input: t.input, left: Math.round(align === 'left' ? x : align === 'centre' ? x - t.width / 2 : x - t.width), top: y };
}
// A text block of several lines, 34 px apart; an empty line is just a gap.
async function note(lines, x, y, colour = DIM) {
  const out = [];
  for (const [k, line] of lines.entries()) if (line) out.push(await label(line, x, y + k * 34, 24, colour));
  return out;
}
const rgb = (colour) => [1, 3, 5].map((i) => parseInt(colour.slice(i, i + 2), 16));
const png = (img) => img.png().toBuffer();
const raw = (data, width, height) => sharp(data, { raw: { width, height, channels: 3 } });
const nearest = (img, width) => img.resize({ width, kernel: 'nearest' });
// A plain rectangle, as a layer at (x, y).
const box = async (width, height, colour, x, y) => {
  const [r, g, b] = rgb(colour), data = Buffer.alloc(width * height * 3);
  for (let i = 0; i < width * height; i++) data.set([r, g, b], i * 3);
  return { input: await png(raw(data, width, height)), left: x, top: y };
};
// A 1 px frame round a picture of w × h, as layers to put with its top-left corner at (x, y).
async function framed(pngLayer, w, h, x, y) {
  const ow = w + 2, oh = h + 2, data = Buffer.alloc(ow * oh * 4), edge = [107, 95, 77, 255];
  for (let i = 0; i < ow; i++) data.set(edge, i * 4), data.set(edge, ((oh - 1) * ow + i) * 4);
  for (let i = 0; i < oh; i++) data.set(edge, i * ow * 4), data.set(edge, (i * ow + ow - 1) * 4);
  const outline = await sharp(data, { raw: { width: ow, height: oh, channels: 4 } }).png().toBuffer();
  return [{ ...pngLayer, left: x + 1, top: y + 1 }, { input: outline, left: x, top: y }];
}
// A layer over a plain colour, nearest-neighbour at an integer scale, as a layer at (x, y).
async function over(frame, w, h, colour, scale, x, y) {
  const [r, g, b] = rgb(colour), out = Buffer.alloc(w * h * 3);
  for (let i = 0; i < w * h; i++) {
    const a = frame[i * 4 + 3] / 255;
    out[i * 3] = Math.round(frame[i * 4] * a + r * (1 - a));
    out[i * 3 + 1] = Math.round(frame[i * 4 + 1] * a + g * (1 - a));
    out[i * 3 + 2] = Math.round(frame[i * 4 + 2] * a + b * (1 - a));
  }
  return { input: await png(scale === 1 ? raw(out, w, h) : nearest(raw(out, w, h), w * scale)), left: x, top: y };
}
// A 1 px horizontal rule, as a layer at (x, y).
const rule = async (width, colour, x, y) => ({ input: await png(raw(Buffer.alloc(width * 3).fill(Buffer.from(rgb(colour))), width, 1)), left: x, top: y });

// ---- the screenshots, the atlases, and the composites
const meta = JSON.parse(await readFile(path.join(atlasDir, 'plumes.json'), 'utf8'));
const smoke = await readAtlas(path.join(atlasDir, meta.layers.smoke.file), meta.layers.smoke.frame, SMOKE.frames);
const steam = await readAtlas(path.join(atlasDir, meta.layers.steam.file), meta.layers.steam.frame, STEAM.frames);
const [SW, SH] = meta.layers.smoke.frame, [TW, TH] = meta.layers.steam.frame;
const town = await loadShot(TOWN), foundry = await loadShot(FOUNDRY);
const copy = (shot) => ({ ...shot, data: Buffer.from(shot.data) });

// The town with smoke frame i on it; the one string-light bulb in front of the smoke is put back.
function townWith(i) {
  const shot = copy(town), [left, top] = meta.layers.smoke.topLeftInCrop;
  blend(shot, smoke[i], SW, SH, left, top);
  keepLights(shot, town, { left: Math.max(0, left), top: Math.max(0, top), width: Math.min(shot.width, left + SW) - Math.max(0, left), height: Math.min(shot.height, top + SH) - Math.max(0, top) });
  return shot;
}
// The furnace with steam frame i on the demo grate.
function foundryWith(i) {
  const shot = copy(foundry);
  blend(shot, steam[i], TW, TH, ...meta.layers.steam.topLeftInCrop);
  return shot;
}
// A picture as the shots need it: whole at 1×, and a region of it at k×.
async function views(shot, region, k) {
  return { whole: await png(raw(shot.data, shot.width, shot.height)), close: await png(nearest(raw(shot.data, shot.width, shot.height).extract(region), region.width * k)) };
}
const TOWN_INSET = 5, GRATE_INSET = 4;
const townBefore = await views(town, CHIMNEY, TOWN_INSET), foundryBefore = await views(foundry, CELL, GRATE_INSET);
const townAfter = [], foundryAfter = [];
for (let i = 0; i < SMOKE.frames; i++) townAfter.push(await views(townWith(i), CHIMNEY, TOWN_INSET));
for (let i = 0; i < STEAM.frames; i++) foundryAfter.push(await views(foundryWith(i), CELL, GRATE_INSET));

// The simple board, plain and with the eight steams of frame i; and how much they stack.
const plate = board([15, 18, 22]);
const steamAt = lavaFramesOn(plate, meta.layers.steam.anchorInFrame);
const platePlain = await views({ data: plate.data, width: plate.width, height: plate.height }, { left: 0, top: 0, width: plate.width, height: plate.height }, 2);
const plateAfter = [];
let worst = { solid: 0 };
for (let i = 0; i < STEAM.frames; i++) {
  const shot = { data: Buffer.from(plate.data), width: plate.width, height: plate.height };
  for (const [x, y] of steamAt) blend(shot, steam[i], TW, TH, x, y);
  plateAfter.push(await views(shot, { left: 0, top: 0, width: plate.width, height: plate.height }, 2));
  const c = coverage(steam, TW, TH, steamAt.map(([x, y]) => [i, x, y]), plate);
  if (c.solid > worst.solid) worst = { solid: c.solid, frame: i };
}

// ---- the shots
const TITLE = '红铁镇 · 烟囱浓烟与炉栅蒸汽', CAPTION = '离线合成样片 · 非实机';
const { width: cw, height: ch } = TOWN.crop;
async function heading(step) {
  return [await label(TITLE, 44, 26, 36, GOLD), await label(step, 44, 70, 24, DIM), await label(CAPTION, W - 44, 26, 36, ALERT, 'right')];
}
// The two 1× panels, original and composite, with one region of each enlarged below them, the notes beside
// and, for the steam, what the burst is doing on the step's line.
async function pair(step, status, before, after, region, k, name, notes) {
  const x = [44, 972], y = 134, iy = 594, ix = [60, 60 + region.width * k + 40], nx = ix[1] + region.width * k + 40;
  return [
    ...(await heading(step)),
    await label('左：原图（1×，与截图等大）', x[0], y - 30),
    await label(`右：合成（1×）· 只在${name}附近有改动`, x[1], y - 30),
    ...(await framed({ input: before.whole }, cw, ch, x[0], y)),
    ...(await framed({ input: after.whole }, cw, ch, x[1], y)),
    ...(status ? [await label(status, W - 44, 70, 24, ALERT, 'right')] : []),
    await label(`原图局部 · ${k}×`, ix[0], iy - 28, 24, DIM),
    await label(`合成局部 · ${k}×`, ix[1], iy - 28, 24, DIM),
    ...(await framed({ input: before.close }, region.width * k, region.height * k, ix[0], iy)),
    ...(await framed({ input: after.close }, region.width * k, region.height * k, ix[1], iy)),
    ...(await note(notes, nx, iy - 6)),
  ];
}
async function smokeShot(i, loop) {
  const step = loop < 0 ? '01 大锻炉 · 连续烟柱 · 实际显示比例前后对照（先静帧）' : `01 大锻炉 · 连续烟柱 · 实际显示比例前后对照 · 第 ${loop + 1} 轮循环`;
  return pair(step, '', townBefore, townAfter[i], CHIMNEY, TOWN_INSET, '烟囱口', [
    `烟囱口在裁图 (${MOUTH.x}, ${MOUTH.y})，`,
    '紧贴画面上沿：原机位只露出',
    '烟柱下段，向上自然出画。',
    '',
    `烟柱层 ${SW}×${SH} · ${SMOKE.frames} 帧 · ${FPS} 帧/秒`,
    `${SMOKE.seconds} 秒无缝循环 · 普通透明混合，无发光`,
    '',
    '同一截图、同一构图与曝光。',
    '烟囱前的那盏串灯保留在烟的前面。',
  ]);
}
// The whole column, four times: on the dark background at 5× and 1×, then on the light one.
async function plumeShot(i, loop) {
  const k = 5, xs = [268, 728, 1088, 1548], y = 170, y4 = y + SMOKE.anchorY * k, y1 = y4 - SMOKE.anchorY, edge = SMOKE.anchorY - MOUTH.y;
  return [
    ...(await heading(`01 完整烟柱 · 深浅两种纯色底 · 连续 ${LOOPS} 轮循环 · 第 ${loop + 1} 轮`)),
    await box(SW * k, SH * k, DARK_BG, xs[0], y), await box(SW, SH, DARK_BG, xs[1], y1),
    await box(SW * k, SH * k, LIGHT_BG, xs[2], y), await box(SW, SH, LIGHT_BG, xs[3], y1),
    await over(smoke[i], SW, SH, DARK_BG, k, xs[0], y), await over(smoke[i], SW, SH, DARK_BG, 1, xs[1], y1),
    await over(smoke[i], SW, SH, LIGHT_BG, k, xs[2], y), await over(smoke[i], SW, SH, LIGHT_BG, 1, xs[3], y1),
    await rule(SW * k, ALERT, xs[0], y + edge * k), await rule(SW, ALERT, xs[1], y1 + edge),
    await rule(SW * k, ALERT, xs[2], y + edge * k), await rule(SW, ALERT, xs[3], y1 + edge),
    await label('深色底 · 5×', xs[0], y - 32, 24, DIM), await label('深色底 · 1×', xs[1], y1 - 32, 24, DIM),
    await label('浅色底 · 5×', xs[2], y - 32, 24, DIM), await label('浅色底 · 1×', xs[3], y1 - 32, 24, DIM),
    ...(await note([
      '橙色横线是原机位的画面上沿：线以上的部分在游戏里看不到。',
      '看三件事：浅底上边缘没有黑边；第 36 帧接回第 1 帧时没有跳动；',
      '烟团大小不一、彼此留缝，根部狭窄、遇风向右偏，没有整团明灭。',
    ], 268, y + SH * k + 22)),
  ];
}
// The steam frame shown at video frame n of the bursts: −1 for the untouched picture while it waits, the
// burst's own frame while it plays, and its empty last frame while it rests.
const steamIndex = (n) => (n % CYCLE < WAIT ? -1 : Math.min(STEAM.frames - 1, (n % CYCLE) - WAIT));
async function steamShot(n) {
  const i = steamIndex(n), burst = Math.floor(n / CYCLE) + 1;
  const status = i < 0 ? `第 ${burst} 次：原图静置，随后喷汽一次` : `第 ${burst} 次：单次喷汽 ${STEAM.frames} 帧 / ${(STEAM.frames / FPS).toFixed(2)} 秒，播完停在空的末帧（当前第 ${i + 1} 帧${i === STEAM.frames - 1 ? '，已完全消散' : ''}）`;
  return [
    ...(await pair('02 熔炉核心 · 炉栅冷却 · 冷却效果示意 · 实际显示比例前后对照', status, foundryBefore, i < 0 ? foundryBefore : foundryAfter[i], CELL, GRATE_INSET, '这一格炉栅', [
      `蒸汽层 ${TW}×${TH} · ${STEAM.frames} 帧 · ${FPS} 帧/秒 · 播一次`,
      '六条栅缝先亮，三股冷白水汽快速抬起，',
      '向外扩散，末帧完全消散。',
      '',
      '栅缝、格线和相邻角色的轮廓都保留。',
      '原截图记录的是另一条分支，只借用地形与镜头。',
      '炉栅 0.36 秒内转青由引擎材质完成，不在本样片内。',
    ])),
  ];
}
async function plateShot(n) {
  const i = steamIndex(n), after = i < 0 ? platePlain : plateAfter[i], y = 150;
  return [
    ...(await heading('02 八处炉栅同时喷汽 · 简易底板')),
    await label('2×', 100, y - 30, 24, DIM), await label('1×', 1290, y - 30, 24, DIM),
    ...(await framed({ input: after.close }, plate.width * 2, plate.height * 2, 100, y)),
    ...(await framed({ input: after.whole }, plate.width, plate.height, 1290, y)),
    ...(await note([
      '底板是示意图：十乘六的格子、八处炉栅的位置与间距取自截图量测。',
      `最浓的第 ${worst.frame + 1} 帧，八处合计完全不透明的像素 ${worst.solid} 个，`,
      `占底板 ${((worst.solid / (plate.width * plate.height)) * 100).toFixed(1)}%：各格各成一团，没有一团不透明的地方连着两格。`,
      i < 0 ? '静置，随后八格同时喷汽一次' : `八格同时喷汽 · 当前第 ${i + 1} 帧${i === STEAM.frames - 1 ? '（末帧，已完全消散）' : ''}`,
    ], 100, y + plate.height * 2 + 26)),
  ];
}
const DRAW = { smoke: smokeShot, plume: plumeShot, steam: steamShot, plate: plateShot };

// The frames of the video, in order.
function* plan() {
  for (let n = 0; n < WAIT * 2; n++) yield ['smoke', 0, -1];
  for (let loop = 0; loop < 1; loop++) for (let i = 0; i < SMOKE.frames; i++) yield ['smoke', i, loop];
  for (let loop = 0; loop < LOOPS; loop++) for (let i = 0; i < SMOKE.frames; i++) yield ['plume', i, loop];
  for (let n = 0; n < CYCLE * CYCLES; n++) yield ['steam', n, 0];
  for (let n = 0; n < CYCLE * CYCLES; n++) yield ['plate', n, 0];
}
// A video frame as RGB bytes (compositing adds an alpha channel, which is dropped again here).
const render = (layers) => sharp({ create: { width: W, height: H, channels: 3, background: BG } }).composite(layers).removeAlpha().raw().toBuffer();

// ---- the stills
async function stills() {
  await mkdir(stillsDir, { recursive: true });
  const still = async (name, layers) => writeFileSafe(path.join(stillsDir, name), await png(raw(await render(layers), W, H)));
  await still('preview-smoke.png', await smokeShot(6, 0));
  await still('preview-plume.png', await plumeShot(9, 0));
  await still('preview-steam.png', await steamShot(WAIT + 3));
  await still('preview-board.png', await plateShot(WAIT + 3));
  // every frame of both atlases over the dark background: the smoke at 2×, the steam at 4×
  const gap = 8, tiles = [await label(`forge_smoke.png · ${SMOKE.frames} 帧 · ${SW}×${SH} · 2×`, 44, 20, 24, GOLD)];
  for (let i = 0; i < SMOKE.frames; i++) tiles.push(await over(smoke[i], SW, SH, DARK_BG, 2, 44 + (i % SMOKE.cols) * (SW * 2 + gap), 60 + Math.floor(i / SMOKE.cols) * (SH * 2 + gap)));
  const right = 44 + SMOKE.cols * (SW * 2 + gap) + 24;
  tiles.push(await label(`grate_steam.png · ${STEAM.frames} 帧 · ${TW}×${TH} · 4×`, right, 20, 24, GOLD));
  for (let i = 0; i < STEAM.frames; i++) tiles.push(await over(steam[i], TW, TH, DARK_BG, 4, right + (i % STEAM.cols) * (TW * 4 + gap), 60 + Math.floor(i / STEAM.cols) * (TH * 4 + gap)));
  const [cr, cg, cb] = rgb('#1c1712'), width = right + STEAM.cols * (TW * 4 + gap) + 20, height = 60 + SMOKE.rows * (SH * 2 + gap);
  const canvas = Buffer.alloc(width * height * 3);
  for (let i = 0; i < canvas.length; i += 3) canvas.set([cr, cg, cb], i);
  await writeFileSafe(path.join(stillsDir, 'preview-atlases.png'), await png(sharp(canvas, { raw: { width, height, channels: 3 } }).composite(tiles)));
}

// ---- the video: raw frames piped to ffmpeg, which writes a fresh file that is renamed over the target
let count = 0;
const digest = createHash('sha256');
try {
  await mkdir(path.dirname(target), { recursive: true });
  await replaceFile(target, async (temp) => {
    const ff = spawn('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', `${W}x${H}`, '-r', String(FPS), '-i', '-', '-an', '-c:v', 'libx264', '-preset', 'slow', '-crf', '15', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', '-f', 'mp4', temp], { stdio: ['pipe', 'inherit', 'inherit'] });
    const stopped = new Promise((resolve, reject) => {
      ff.on('error', reject);
      ff.on('close', (code, signal) => (code === 0 ? resolve() : reject(new Error(`ffmpeg exited with ${signal ?? code}`))));
    });
    ff.stdin.on('error', () => {}); // ffmpeg is gone: its exit is reported by `stopped`
    try {
      for (const [name, i, loop] of plan()) {
        const frame = await render(await DRAW[name](i, loop));
        digest.update(frame);
        count++;
        if (!ff.stdin.write(frame)) await new Promise((resolve) => ff.stdin.once('drain', resolve));
      }
      ff.stdin.end();
    } catch (e) {
      ff.stdin.destroy();
      ff.kill('SIGTERM');
      await stopped.catch(() => {});
      throw e;
    }
    await stopped;
  });
  await stills();
  const { size } = await stat(target);
  console.log(`PLUMES_PREVIEW frames=${count} seconds=${count / FPS} ${W}x${H} ${FPS} fps digest=${digest.digest('hex').slice(0, 16)}`);
  console.log(`video   ${target} (${size} bytes)`);
  console.log(`stills  ${stillsDir}`);
  console.log(`versions  node ${process.version}  sharp ${sharp.versions.sharp}  libvips ${sharp.versions.vips}  ffmpeg ${ffmpegVersion}  PixelFX ${meta.pixelfx.version} (${meta.pixelfx.commit})`);
} catch (e) {
  process.exitCode = 1;
  console.error(e.message || e);
}
