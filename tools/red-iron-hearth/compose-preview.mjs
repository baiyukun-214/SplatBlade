// Puts the two hearth layers onto the cropped screenshot and cuts the before/after video: the whole dialogue
// frame with the original on the left and the composite on the right, a 2× inset of the hearth under each; then
// the hearth at 4×, left and right again; then the composite alone at 2×. Each shot runs the 2-second loop
// several times over so the join from the last frame back to the first can be watched, and every frame carries
// the caption that this is an offline composite, not the game.
// Usage: node tools/red-iron-hearth/compose-preview.mjs [--atlas <dir>] [--out <file>] [--stills <dir>]
// Needs Node 22+, the project's dev dependencies (sharp) and ffmpeg with libx264 on the PATH.
// Reads artifacts/red-iron-hearth/ by default and writes docs/visuals/red-iron-hearth-preview.mp4, plus the
// stills preview-wide.png, preview-closeup.png and preview-atlas.png next to the atlases.
import { spawn, spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { lstat, mkdir, readFile, stat } from 'node:fs/promises';
import path from 'node:path';
import sharp from 'sharp';
import { fail, isFile, parseArgs, replaceFile, repoRoot, requireNode22, resolveOutDir, writeFileSafe } from './lib.mjs';
import { FPS, FRAMES } from './hearth-fx.mjs';
import { CLOSE, CROP, SOURCE } from './placement.mjs';
import { compositeFrame, hearthMask, loadShot, readAtlas } from './composite.mjs';

const USAGE = `usage: node tools/red-iron-hearth/compose-preview.mjs [--atlas <dir>] [--out <file>] [--stills <dir>]
  --atlas <dir>    where bake-hearth.mjs wrote the atlases; default artifacts/red-iron-hearth/
  --out <file>     the video to write; default docs/visuals/red-iron-hearth-preview.mp4
  --stills <dir>   where to write the preview stills; default the atlas directory`;
requireNode22();
const args = parseArgs(process.argv.slice(2), USAGE, ['atlas', 'out', 'stills']);
const atlasDir = await resolveOutDir(args.atlas);
const target = await resolveOutFile(args.out);
const stillsDir = await resolveOutDir(args.stills ?? args.atlas);

const W = 1920, H = 1080, BG = '#0f1216';
const INK = '#ece4d4', DIM = '#a89c88', GOLD = '#ffd257', ALERT = '#ff9a62';
const FONT = path.join(repoRoot, 'splatblade_godot', 'assets', 'fonts', 'fusion_pixel_12px_mono.ttf');
const LOOP = FRAMES / FPS;
// The shots, as [seconds held still before the loops, loops]: the whole frame at 1× with a 2× inset of the hearth
// under each side, the hearth at 4×, the composite alone at 2×.
const SHOTS = { wide: [1, 3], closeup: [0, 4], alone: [0, 2] };

// Resolve the parent only. Following the last link would rename over its target.
async function resolveOutFile(out) {
  const file = path.resolve(out ?? path.join(repoRoot, 'docs', 'visuals', 'red-iron-hearth-preview.mp4'));
  const dest = path.join(await resolveOutDir(path.dirname(file)), path.basename(file));
  try {
    if ((await lstat(dest)).isSymbolicLink()) fail('Refusing symbolic link as video output: ' + dest);
  } catch (e) {
    if (e.code !== 'ENOENT') throw e;
  }
  return dest;
}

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
// A text block with its left edge (align 'left'), its middle ('centre') or its right edge ('right') at x.
async function label(str, x, y, size = 24, colour = INK, align = 'left') {
  const t = await text(str, size, colour);
  return { input: t.input, left: Math.round(align === 'left' ? x : align === 'centre' ? x - t.width / 2 : x - t.width), top: y };
}
// A 1 px frame round a picture of w × h, as layers to put with its top-left corner at (x, y).
async function framed(png, w, h, x, y) {
  const ow = w + 2, oh = h + 2, data = Buffer.alloc(ow * oh * 4), edge = [107, 95, 77, 255];
  for (let i = 0; i < ow; i++) data.set(edge, i * 4), data.set(edge, ((oh - 1) * ow + i) * 4);
  for (let i = 0; i < oh; i++) data.set(edge, i * ow * 4), data.set(edge, (i * ow + ow - 1) * 4);
  const outline = await sharp(data, { raw: { width: ow, height: oh, channels: 4 } }).png().toBuffer();
  return [{ input: png, left: x + 1, top: y + 1 }, { input: outline, left: x, top: y }];
}
const rgba = (data, width, height) => sharp(data, { raw: { width, height, channels: 4 } });
const png = (img) => img.png().toBuffer();
const nearest = (img, width) => img.resize({ width, kernel: 'nearest' });

// ---- the screenshot, the atlases, and the composite of each frame
const shot = await loadShot(path.join(repoRoot, SOURCE));
const mask = hearthMask(shot);
const meta = JSON.parse(await readFile(path.join(atlasDir, 'hearth.json'), 'utf8'));
const fire = await readAtlas(path.join(atlasDir, meta.layers.fire.file), meta.layers.fire.frame, meta.frames);
const embers = await readAtlas(path.join(atlasDir, meta.layers.embers.file), meta.layers.embers.frame, meta.frames);

// One picture of the cropped frame at the four sizes the shots need: whole at 1× and 2×, the hearth at 2× and 4×.
async function views(data) {
  const hearth = () => rgba(data, CROP.width, CROP.height).extract(CLOSE);
  return {
    whole: await png(rgba(data, CROP.width, CROP.height)),
    whole2: await png(nearest(rgba(data, CROP.width, CROP.height), CROP.width * 2)),
    close2: await png(nearest(hearth(), CLOSE.width * 2)),
    close4: await png(nearest(hearth(), CLOSE.width * 4)),
  };
}
const original = await views(shot.data);
const composited = [];
for (let i = 0; i < meta.frames; i++) composited.push(await views(compositeFrame(shot, mask, fire[i], embers[i], meta.surge[i])));

// ---- the shots
const { width: cw, height: ch } = CROP, { width: sw, height: sh } = CLOSE;
const TITLE = '红铁镇大锻炉 · 炉火与余烬', CAPTION = '离线合成样片 · 非实机';
async function heading() {
  return [await label(TITLE, 44, 36, 36, GOLD), await label(CAPTION, W - 44, 36, 36, ALERT, 'right')];
}
async function wideShot(i, loop) {
  const x = [44, 972], y = 150, iy = y + ch + 24, ix = [x[0] + (cw - sw * 2) / 2, x[1] + (cw - sw * 2) / 2];
  const step = loop < 0 ? '先静帧 1 秒对照细节' : `第 ${loop + 1} / ${SHOTS.wide[1]} 轮循环`;
  return [
    ...(await heading()),
    await label('左：原图（1×）', x[0], 112),
    await label('右：合成 · 炉火 + 余烬（1×）', x[1], 112),
    ...(await framed(original.whole, cw, ch, x[0], y)),
    ...(await framed(composited[i].whole, cw, ch, x[1], y)),
    ...(await framed(original.close2, sw * 2, sh * 2, ix[0], iy)),
    ...(await framed(composited[i].close2, sw * 2, sh * 2, ix[1], iy)),
    await label('炉口插图 · 2×\n12 fps · 24 帧\n2 秒无缝循环', x[0] + 16, iy + 8, 24, DIM),
    await label(`炉火层 ${meta.layers.fire.frame.join('×')}\n余烬层 ${meta.layers.embers.frame.join('×')}\nPixelFX ${meta.pixelfx.version}`, x[1] + 16, iy + 8, 24, DIM),
    await label(`整幅对比：同一截图、同一构图与曝光，只有炉口附近有改动。${step}`, 44, 1016, 24, DIM),
  ];
}
async function closeupShot(i, loop) {
  const x = [140, 980], y = 170;
  return [
    ...(await heading()),
    await label('左：原图 · 炉口局部（4×）', x[0], 128),
    await label('右：合成 · 炉口局部（4×）', x[1], 128),
    ...(await framed(original.close4, sw * 4, sh * 4, x[0], y)),
    ...(await framed(composited[i].close4, sw * 4, sh * 4, x[1], y)),
    await label('火焰只在栅条后燃烧，前方铁件与煤块不变；余烬从炉口升起，随风略向右偏，渐暗熄灭。', 140, 996, 24, DIM),
    await label(`第 ${loop + 1} / ${SHOTS.closeup[1]} 轮循环 · 每轮 ${LOOP} 秒，第 ${FRAMES} 帧之后回到第 1 帧`, 140, 1032, 24, DIM),
  ];
}
async function aloneShot(i, loop) {
  return [
    ...(await heading()),
    await label('合成后整幅（2×）· 只看整体观感，非对比', 56, 84),
    ...(await framed(composited[i].whole2, cw * 2, ch * 2, 56, 120)),
    await label(`同一截图、同一构图与曝光，只有炉口附近有改动。第 ${loop + 1} / ${SHOTS.alone[1]} 轮循环`, 56, 986, 24, DIM),
  ];
}
const DRAW = { wide: wideShot, closeup: closeupShot, alone: aloneShot };

// The frames of the video, in order: each shot holds still for its first frame, then loops.
function* plan() {
  for (const [name, [hold, loops]] of Object.entries(SHOTS)) {
    for (let k = 0; k < hold * FPS; k++) yield { name, i: 0, loop: -1 };
    for (let loop = 0; loop < loops; loop++) for (let i = 0; i < meta.frames; i++) yield { name, i, loop };
  }
}
// A video frame as RGB bytes (compositing adds an alpha channel, which is dropped again here).
const render = (layers) => sharp({ create: { width: W, height: H, channels: 3, background: BG } }).composite(layers).removeAlpha().raw().toBuffer();

// ---- the stills: one frame of the wide shot and of the close-up, and every frame of both atlases
async function stills() {
  await mkdir(stillsDir, { recursive: true });
  await writeFileSafe(path.join(stillsDir, 'preview-wide.png'), await png(sharp(await render(await wideShot(6, 0)), { raw: { width: W, height: H, channels: 3 } })));
  await writeFileSafe(path.join(stillsDir, 'preview-closeup.png'), await png(sharp(await render(await closeupShot(6, 0)), { raw: { width: W, height: H, channels: 3 } })));
  const gap = 8, columns = 6, rows = Math.ceil(meta.frames / columns), tiles = [];
  const blocks = [
    { frames: fire, size: meta.layers.fire.frame, factor: 3, title: `炉火层 ${meta.layers.fire.file} · ${meta.frames} 帧 · ${meta.layers.fire.frame.join('×')} · 3×` },
    { frames: embers, size: meta.layers.embers.frame, factor: 2, title: `余烬层 ${meta.layers.embers.file} · ${meta.frames} 帧 · ${meta.layers.embers.frame.join('×')} · 2×` },
  ];
  let ox = gap, width = 0, height = 0;
  for (const b of blocks) {
    const [fw, fh] = b.size, bw = columns * (fw * b.factor + gap), bh = rows * (fh * b.factor + gap);
    tiles.push(await label(b.title, ox, 0, 24, GOLD));
    for (let i = 0; i < b.frames.length; i++) tiles.push({ input: await png(nearest(rgba(b.frames[i], fw, fh), fw * b.factor)), left: ox + (i % columns) * (fw * b.factor + gap), top: 44 + Math.floor(i / columns) * (fh * b.factor + gap) });
    ox += bw + 32;
    width = ox;
    height = Math.max(height, bh);
  }
  await writeFileSafe(path.join(stillsDir, 'preview-atlas.png'), await png(sharp({ create: { width, height: 44 + height + gap, channels: 3, background: '#1c1712' } }).composite(tiles)));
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
      for (const { name, i, loop } of plan()) {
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
  console.log(`HEARTH_PREVIEW frames=${count} seconds=${count / FPS} ${W}x${H} ${FPS} fps digest=${digest.digest('hex').slice(0, 16)}`);
  console.log(`video   ${target} (${size} bytes)`);
  console.log(`stills  ${stillsDir}`);
  console.log(`versions  node ${process.version}  sharp ${sharp.versions.sharp}  libvips ${sharp.versions.vips}  ffmpeg ${ffmpegVersion}  PixelFX ${meta.pixelfx.version} (${meta.pixelfx.commit})`);
} catch (e) {
  process.exitCode = 1;
  console.error(e.message || e);
}
