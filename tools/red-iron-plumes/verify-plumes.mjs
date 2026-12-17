// Checks the Red Iron smoke and steam sample, all of it outside the game: that two fresh bakes are the same
// pixel for pixel and match what was delivered; that each atlas is what the generator draws at the times the
// metadata lists, with nothing in PixelFX's light buffer; the loop's seam, the single burst, the edges and the
// colours; that the composites change nothing but where the layers are; that eight steams do not stack into a
// wall; that the tools refuse to write where they must not, even through a link; and that the video encodes the
// same twice. Last, it breaks the sample in known ways and requires the checks that should notice to fail: a
// check that cannot fail proves nothing.
// Usage: node tools/red-iron-plumes/verify-plumes.mjs [--atlas <dir>] [--video <file>] [--keep]
// Bakes and renders into a temporary directory and deletes it again (kept with --keep). Needs Node 22+, the
// project's dev dependencies, ffmpeg and ffprobe on the PATH, and the PixelFX checkout.
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { link, lstat, mkdir, mkdtemp, readdir, readFile, rm, stat, symlink, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { createRequire } from 'node:module';
import { defaultOut as hearthDir } from '../red-iron-hearth/lib.mjs';
import { gameProject, loadPixelfx, plumesOut, previewVideo, repoRoot, requireNode22 } from './plumes-lib.mjs';
import { FPS, SEED, SMOKE, STEAM, createPlumes } from './plume-fx.mjs';
import { CELL, FOUNDRY, GRATE, LIGHTS, MOUTH, TOWN } from './placement.mjs';
import { blend, board, keepLights, lavaFramesOn, loadShot, readAtlas } from './composite.mjs';

const require = createRequire(import.meta.url);
const sharp = require('sharp');

const USAGE = `usage: node tools/red-iron-plumes/verify-plumes.mjs [--atlas <dir>] [--video <file>] [--keep]
  --atlas <dir>    the baked sample to check; default artifacts/red-iron-plumes/
  --video <file>   the video to check; default docs/visuals/red-iron-plumes-preview.mp4
  --keep           keep the temporary directory the checks bake and render into`;
requireNode22();
const argv = process.argv.slice(2);
if (argv.includes('--help') || argv.includes('-h')) {
  console.log(USAGE);
  process.exit(0);
}
const args = {};
for (let i = 0; i < argv.length; i++) {
  const a = argv[i];
  if (a === '--keep') args.keep = true;
  else if ((a === '--atlas' || a === '--video') && argv[i + 1] && !argv[i + 1].startsWith('--')) args[a.slice(2)] = argv[++i];
  else {
    console.error('unexpected argument ' + a + '\n' + USAGE);
    process.exit(1);
  }
}
const atlasDir = path.resolve(args.atlas ?? plumesOut), videoFile = path.resolve(args.video ?? previewVideo);
const here = path.join(repoRoot, 'tools', 'red-iron-plumes');
const bake = path.join(here, 'bake-plumes.mjs'), compose = path.join(here, 'compose-preview.mjs');
const BAKED = ['forge_smoke.png', 'grate_steam.png', 'plumes.json', 'LICENSE-pixelfx.txt', 'NOTICE-pixelfx.md'];
const STILLS = ['preview-smoke.png', 'preview-plume.png', 'preview-steam.png', 'preview-board.png', 'preview-atlases.png'];
// The video's plan, as compose-preview.mjs cuts it: a second held on the town, one loop of the smoke, two of
// the whole column, then the steam and the board, each a second's rest, the burst and a rest on its last frame,
// twice.
const HELD = 12, CYCLE = 30, PLAN = HELD + SMOKE.frames + SMOKE.frames * 2 + CYCLE * 2 * 2, W = 1920, H = 1080;

// ---- reporting
let failures = 0, total = 0;
function check(name, pass, detail = '') {
  total++;
  if (!pass) failures++;
  console.log(`${pass ? 'ok  ' : 'FAIL'} ${name}${detail ? '   ' + detail : ''}`);
  return pass;
}
const section = (title) => console.log('\n— ' + title);
const report = (results) => {
  for (const r of results) check(r.name, r.pass, r.detail);
};
const hex = (buf, n = 12) => createHash('sha256').update(buf).digest('hex').slice(0, n);
const pct = (v) => (v * 100).toFixed(1) + '%';
const run = (script, scriptArgs, command = process.execPath) => spawnSync(command, [script, ...scriptArgs], { encoding: 'utf8' });
const both = (r) => (r.stdout || '') + (r.stderr || '');
const read = (file) => readFile(file).catch((e) => (e.code === 'ENOENT' ? null : Promise.reject(e)));
const exists = (p) => stat(p).then(() => true, () => false);

// ---- measures
function measure(frame, w, h) {
  let visible = 0, sum = 0, x0 = w, y0 = h, x1 = -1, y1 = -1;
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      const a = frame[(y * w + x) * 4 + 3];
      if (!a) continue;
      visible++;
      sum += a;
      if (x < x0) x0 = x;
      if (x > x1) x1 = x;
      if (y < y0) y0 = y;
      if (y > y1) y1 = y;
    }
  return { visible, sum, box: [x0, y0, x1, y1] };
}
const spread = (list) => (Math.max(...list) - Math.min(...list)) / (list.reduce((s, v) => s + v, 0) / list.length);
function changedPixels(a, b) {
  let n = 0;
  for (let p = 0; p < a.length; p += 4) if (a[p] !== b[p] || a[p + 1] !== b[p + 1] || a[p + 2] !== b[p + 2] || a[p + 3] !== b[p + 3]) n++;
  return n;
}
const luma = (r, g, b) => (0.299 * r + 0.587 * g + 0.114 * b) / 255;
const css = (f, p) => '#' + [f[p], f[p + 1], f[p + 2]].map((v) => v.toString(16).padStart(2, '0')).join('');
// The connected stretches of a mask (neighbours touching diagonally count): size, centre and, when an
// `owners` mask is given, the bits set on its pixels; largest first.
function blobs(mask, w, h, owners) {
  const seen = new Uint8Array(mask.length), out = [];
  for (let i = 0; i < mask.length; i++) {
    if (!mask[i] || seen[i]) continue;
    const stack = [i], pixels = [];
    seen[i] = 1;
    while (stack.length) {
      const p = stack.pop(), x = p % w, y = (p / w) | 0;
      pixels.push(p);
      for (let dy = -1; dy <= 1; dy++)
        for (let dx = -1; dx <= 1; dx++) {
          const nx = x + dx, ny = y + dy;
          if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
          const q = ny * w + nx;
          if (mask[q] && !seen[q]) {
            seen[q] = 1;
            stack.push(q);
          }
        }
    }
    let sx = 0, sy = 0, who = 0;
    for (const p of pixels) {
      sx += p % w;
      sy += (p / w) | 0;
      if (owners) who |= owners[p];
    }
    out.push({ size: pixels.length, cx: sx / pixels.length, cy: sy / pixels.length, owners: who });
  }
  return out.sort((a, b) => b.size - a.size);
}
const maskOf = (frame, test) => {
  const m = new Uint8Array(frame.length / 4);
  for (let i = 0; i < m.length; i++) m[i] = test(frame[i * 4 + 3], i) ? 1 : 0;
  return m;
};
// Mean number of opaque pixels in a row of a band, over the frames.
function solidWidth(frames, w, y0, y1) {
  let n = 0;
  for (const f of frames) for (let y = y0; y <= y1; y++) for (let x = 0; x < w; x++) if (f[(y * w + x) * 4 + 3] >= 190) n++;
  return n / frames.length / (y1 - y0 + 1);
}
function meanX(frames, w, y0, y1) {
  let sx = 0, n = 0;
  for (const f of frames)
    for (let y = y0; y <= y1; y++)
      for (let x = 0; x < w; x++)
        if (f[(y * w + x) * 4 + 3]) {
          sx += x;
          n++;
        }
  return n ? sx / n : NaN;
}
async function snapshot(dir) {
  const lines = [];
  const walk = async (d, rel) => {
    for (const e of (await readdir(d, { withFileTypes: true })).sort((a, b) => a.name.localeCompare(b.name))) {
      if (e.isDirectory()) await walk(path.join(d, e.name), rel + e.name + '/');
      else {
        const s = await stat(path.join(d, e.name));
        lines.push(`${rel}${e.name}:${s.size}:${s.mtimeMs}`);
      }
    }
  };
  await walk(dir, '');
  return lines.join('\n');
}

const tmp = await mkdtemp(path.join(tmpdir(), 'red-iron-plumes-verify-'));
try {
  const fx = await loadPixelfx();
  const { createFrame, composite, painterFor } = fx.core;
  const plumes = createPlumes(fx);
  console.log(`checking ${atlasDir}\nvideo    ${videoFile}\ntemp     ${tmp}`);
  console.log(`versions node ${process.version}  sharp ${sharp.versions.sharp}  libvips ${sharp.versions.vips}  PixelFX ${fx.version} (${fx.commit})`);

  // ------------------------------------------------------------------ two fresh bakes, and the delivered sample
  section('two bakes, and the delivered sample');
  const bakeA = path.join(tmp, 'bake-a'), bakeB = path.join(tmp, 'bake-b');
  for (const dir of [bakeA, bakeB]) {
    const r = run(bake, ['--out', dir]);
    check(`bake-plumes.mjs --out ${path.basename(dir)} exits 0`, r.status === 0, r.status === 0 ? r.stdout.trim().split('\n').length + ' lines' : both(r).trim().slice(0, 300));
  }
  const same = (a, b) => !!a && !!b && a.equals(b);
  const fresh = {};
  for (const f of BAKED) {
    fresh[f] = await read(path.join(bakeA, f));
    const b = await read(path.join(bakeB, f));
    check(`two bakes agree byte for byte: ${f}`, same(fresh[f], b), `${fresh[f]?.length} bytes, sha256 ${hex(fresh[f])}`);
  }
  // Another libvips may encode the same pixels into different bytes: the pixels are what must match.
  async function samePicture(a, b) {
    if (same(a, b)) return 'bytes identical';
    if (!a || !b) return null;
    const [pa, pb] = await Promise.all([sharp(a).ensureAlpha().raw().toBuffer(), sharp(b).ensureAlpha().raw().toBuffer()]);
    return pa.equals(pb) ? 'pixels identical' : null;
  }
  const delivered = {};
  for (const f of BAKED) {
    delivered[f] = await read(path.join(atlasDir, f));
    const how = f.endsWith('.png') ? await samePicture(fresh[f], delivered[f]) : same(fresh[f], delivered[f]) ? 'bytes identical' : null;
    check(`delivered ${f} is the fresh bake`, !!how, how ?? (delivered[f] ? 'differs' : 'missing'));
  }
  const names = (await readdir(atlasDir)).sort();
  check('the sample directory holds the bake and the stills, nothing else', names.join() === [...BAKED, ...STILLS].sort().join(), names.join(' '));

  // ------------------------------------------------------------------ the metadata
  section('the metadata (plumes.json)');
  const meta = JSON.parse(delivered['plumes.json'].toString('utf8'));
  check('the metadata is the fresh bake\'s', JSON.stringify(JSON.parse(fresh['plumes.json'].toString('utf8'))) === JSON.stringify(meta));
  const eq = (a, b) => JSON.stringify(a) === JSON.stringify(b);
  function metaChecks(m) {
    const s = m.layers?.smoke, t = m.layers?.steam;
    return [
      ['generator', m.generator === 'tools/red-iron-plumes/bake-plumes.mjs'],
      ['seed', m.seed === SEED],
      ['fps', m.fps === FPS],
      ['layout order', m.layout?.order === 'left to right, then top to bottom'],
      ['anchor note', /anchorInFrame/.test(m.anchor)],
      ['blending note', /alpha/.test(m.blending) && /glow/.test(m.blending)],
      ['smoke frame size', eq(s?.frame, [SMOKE.w, SMOKE.h])],
      ['smoke atlas size', eq(s?.atlas, [SMOKE.w * SMOKE.cols, SMOKE.h * SMOKE.rows])],
      ['smoke anchor', eq(s?.anchorInFrame, [SMOKE.anchorX, SMOKE.anchorY])],
      ['smoke grid', s?.columns === SMOKE.cols && s?.rows === SMOKE.rows],
      ['smoke loops', s?.playback === 'loop' && s?.seconds === SMOKE.seconds],
      ['smoke placement on the town screenshot', eq(s?.topLeftInCrop, [MOUTH.x - SMOKE.anchorX, MOUTH.y - SMOKE.anchorY])],
      ['smoke puffs', s?.puffs === plumes.smoke.puffs],
      ['smoke colours', eq(s?.colours, plumes.smoke.palette) && eq(s?.translucentColours, plumes.smoke.soft)],
      ['steam frame size', eq(t?.frame, [STEAM.w, STEAM.h])],
      ['steam atlas size', eq(t?.atlas, [STEAM.w * STEAM.cols, STEAM.h * STEAM.rows])],
      ['steam anchor', eq(t?.anchorInFrame, [STEAM.anchorX, STEAM.anchorY])],
      ['steam grid', t?.columns === STEAM.cols && t?.rows === STEAM.rows],
      ['steam plays once', t?.playback === 'once' && t?.holdLastFrame === true && t?.emptyLastFrame === true && t?.seconds === STEAM.frames / FPS],
      ['steam placement on the furnace screenshot', eq(t?.topLeftInCrop, [GRATE.anchor.x - STEAM.anchorX, GRATE.anchor.y - STEAM.anchorY])],
      ['steam puffs', t?.puffs === plumes.steam.puffs],
      ['steam colours', eq(t?.colours, plumes.steam.palette) && eq(t?.translucentColours, plumes.steam.soft)],
      ['display sizes', eq(m.display?.smoke?.pixels, [SMOKE.w, SMOKE.h]) && eq(m.display?.steam?.pixels, [STEAM.w, STEAM.h]) && m.display?.smoke?.worldUnits?.length === 2 && m.display?.steam?.worldUnits?.length === 2 && !!m.display?.smoke?.from && !!m.display?.steam?.from],
      ['sources', eq([m.preview?.town?.source, m.preview?.town?.crop], [TOWN.source, TOWN.crop]) && eq([m.preview?.foundry?.source, m.preview?.foundry?.crop], [FOUNDRY.source, FOUNDRY.crop]) && eq(m.preview?.town?.anchorInCrop, [MOUTH.x, MOUTH.y]) && eq(m.preview?.foundry?.anchorInCrop, [GRATE.anchor.x, GRATE.anchor.y])],
      ['PixelFX', m.pixelfx?.version === fx.version && m.pixelfx?.commit === fx.commit && /MIT/.test(m.pixelfx?.licence)],
    ].map(([name, pass]) => ({ name: 'metadata: ' + name, pass, detail: '' }));
  }
  report(metaChecks(meta));
  const licence = await readFile(path.join(fx.root, 'LICENSE')), notice = await readFile(path.join(fx.root, 'NOTICE.md'));
  const licenceCheck = (l, n) => ({ name: 'PixelFX\'s licence travels with the sample', pass: same(l, licence) && same(n, notice), detail: `MIT, PixelFX ${fx.version} ${fx.commit}` });
  report([licenceCheck(delivered['LICENSE-pixelfx.txt'], delivered['NOTICE-pixelfx.md'])]);

  // ------------------------------------------------------------------ the atlases are what the generator draws
  section('the atlases are what the generator draws, with no glow');
  const smoke = await readAtlas(path.join(atlasDir, meta.layers.smoke.file), [SMOKE.w, SMOKE.h], SMOKE.frames);
  const steam = await readAtlas(path.join(atlasDir, meta.layers.steam.file), [STEAM.w, STEAM.h], STEAM.frames);

  // A painter that refuses everything but the translucent pixel write: the moment a layer tries a dithered
  // put, an additive add or a glow, the drawing stops.
  const guarded = (p) =>
    new Proxy(p, {
      get(target, prop) {
        if (typeof target[prop] !== 'function') return target[prop];
        if (prop !== 'blendPx') return () => {
          throw new Error('the layer used the painter\'s ' + String(prop));
        };
        return target.blendPx.bind(target);
      },
    });
  // Draw one moment into a fresh frame: the RGBA picture, and whether anything went into the light buffer.
  function draw(drawer, spec, t, guard = false) {
    const frame = createFrame(spec.w, spec.h, -spec.anchorX, -spec.anchorY);
    drawer(guard ? guarded(painterFor(frame)) : painterFor(frame), t);
    const rgba = Buffer.alloc(spec.w * spec.h * 4);
    composite(frame, rgba);
    return { rgba, lit: frame.light.some((v) => v !== 0) };
  }
  function layoutChecks(frames, spec, drawer, label, guard = false) {
    let differ = 0, first = -1, lit = 0;
    for (let i = 0; i < spec.frames; i++) {
      const d = draw(drawer, spec, i / FPS, guard);
      if (d.lit) lit++;
      if (!d.rgba.equals(frames[i])) {
        differ++;
        if (first < 0) first = i;
      }
    }
    const how = guard ? ' (through the guarded painter)' : '';
    return [
      { name: `${label}: every atlas frame is a fresh drawing at its own time${how}`, pass: differ === 0, detail: differ ? `${differ} frames differ, the first is ${first}` : `${spec.frames} frames identical` },
      { name: `${label}: nothing goes into the light buffer${how}`, pass: lit === 0, detail: `${lit} of ${spec.frames} frames lit` },
    ];
  }
  report(layoutChecks(smoke, SMOKE, plumes.drawSmoke, 'smoke'));
  report(layoutChecks(steam, STEAM, plumes.drawSteam, 'steam'));
  report(layoutChecks(smoke, SMOKE, plumes.drawSmoke, 'smoke', true));
  report(layoutChecks(steam, STEAM, plumes.drawSteam, 'steam', true));
  // The loop: the same time in the next loop, and the frame before the first, draw the same pictures; a second
  // instance of the generator, as a later run would build it, draws the same frames.
  {
    let bad = 0;
    const trials = [[SMOKE.seconds, 0], [SMOKE.seconds + 5 / FPS, 5], [SMOKE.seconds + 17 / FPS, 17], [2 * SMOKE.seconds + 35 / FPS, 35], [-1 / FPS, SMOKE.frames - 1]];
    for (const [t, i] of trials) if (!draw(plumes.drawSmoke, SMOKE, t).rgba.equals(smoke[i])) bad++;
    check('the smoke has a 3-second period: t + 3 s and t − 1/12 s draw the atlas frames', bad === 0, `${trials.length} times tried, ${bad} differ`);
    const again = createPlumes(fx);
    let other = 0;
    for (const [frames, spec, mine, theirs, i] of [[smoke, SMOKE, plumes.drawSmoke, again.drawSmoke, 7], [steam, STEAM, plumes.drawSteam, again.drawSteam, 4]]) {
      const first = draw(theirs, spec, i / FPS).rgba;
      if (!draw(mine, spec, i / FPS).rgba.equals(first) || !first.equals(frames[i])) other++;
    }
    check('a second instance of the generator draws the same frames', other === 0, `${other} differ`);
    const lingering = [0.8, 1, 2, 30].filter((t) => draw(plumes.drawSteam, STEAM, t).rgba.some((v) => v));
    check('the steam is over for good: nothing at 0.8 s, 1 s, 2 s or 30 s', lingering.length === 0, lingering.length ? 'still drawn at ' + lingering.join(', ') + ' s' : 'empty at all four');
  }

  // ------------------------------------------------------------------ the smoke, frame by frame
  section('the smoke: mass, seam, edges, lumps, shape');
  function smokeChecks(frames, colours, soft) {
    const { w, h, anchorX, anchorY } = SMOKE;
    const m = frames.map((f) => measure(f, w, h)), vis = m.map((x) => x.visible), sums = m.map((x) => x.sum);
    const alphas = new Set(), palette = new Set(colours), softSet = new Set(soft);
    let stray = 0, faint = 0, outside = 0, deep = 0;
    for (const f of frames)
      for (let p = 0; p < f.length; p += 4) {
        const a = f[p + 3];
        alphas.add(a);
        if (!a) {
          if (f[p] | f[p + 1] | f[p + 2]) stray++;
          continue;
        }
        if (a < 8) faint++;
        const colour = css(f, p);
        if (!palette.has(colour)) outside++;
        if (a < 255 && !softSet.has(colour)) deep++;
      }
    const sorted = [...alphas].sort((a, b) => a - b);
    const steps = frames.map((f, i) => changedPixels(f, frames[(i + 1) % frames.length])), inner = steps.slice(0, -1), seam = steps[steps.length - 1];
    const lo = Math.min(...inner), hi = Math.max(...inner), mean = inner.reduce((s, v) => s + v, 0) / inner.length;
    // the visible lumps of a frame (separate stretches, so detached wisps count), and the transparent pixels
    // cut into a row between its first and last visible pixel: the notches between lumps
    const lumps = frames.map((f) => blobs(maskOf(f, (a) => a > 0), w, h)), counts = lumps.map((l) => l.length);
    const notches = frames.map((f) => {
      let n = 0;
      for (let y = 0; y < h; y++) {
        let x0 = -1, x1 = -1, vis = 0;
        for (let x = 0; x < w; x++)
          if (f[(y * w + x) * 4 + 3]) {
            if (x0 < 0) x0 = x;
            x1 = x;
            vis++;
          }
        if (x0 >= 0) n += x1 - x0 + 1 - vis;
      }
      return n;
    });
    // the radii of the puffs alive in a frame, from the generator
    const ratios = frames.map((_, i) => {
      const r = plumes.smoke.state(i / FPS).map((s) => s.r);
      return Math.max(...r) / Math.min(...r);
    });
    const root = solidWidth(frames, w, anchorY - 10, anchorY - 1), low = solidWidth(frames, w, anchorY - 35, anchorY - 11), mid = solidWidth(frames, w, anchorY - 70, anchorY - 36), top = solidWidth(frames, w, anchorY - 120, anchorY - 71);
    const rootX = meanX(frames, w, anchorY - 8, anchorY - 1), topX = meanX(frames, w, anchorY - 120, anchorY - 60);
    let lit = 0, shade = 0;
    for (const f of frames) {
      let l = 0, s = 0;
      for (let p = 0; p < f.length; p += 4) {
        if (f[p + 3] !== 255) continue;
        const v = luma(f[p], f[p + 1], f[p + 2]);
        if (v > 0.5) l++;
        else if (v < 0.3) s++;
      }
      if (l >= 50) lit++;
      if (s >= 50) shade++;
    }
    const left = Math.min(...m.map((x) => x.box[0])), right = Math.min(...m.map((x) => w - 1 - x.box[2])), up = Math.min(...m.map((x) => x.box[1])), down = Math.min(...m.map((x) => h - 1 - x.box[3]));
    return [
      { name: 'smoke: 36 frames', pass: frames.length === SMOKE.frames, detail: `${frames.length}` },
      { name: 'smoke: a column of smoke in every frame', pass: Math.min(...vis) >= 2200 && Math.max(...vis) <= 3800, detail: `${Math.min(...vis)}–${Math.max(...vis)} visible pixels, mean ${Math.round(vis.reduce((s, v) => s + v) / vis.length)}` },
      { name: 'smoke: no whole-mass flicker', pass: spread(sums) <= 0.18 && spread(vis) <= 0.28, detail: `mass per frame spread ${pct(spread(sums))} (limit 18%), visible pixels ${pct(spread(vis))} (limit 28%)` },
      { name: 'smoke: alpha in four steps', pass: sorted.join() === '0,63,127,191,255', detail: sorted.join(',') },
      { name: 'smoke: transparent pixels carry no colour', pass: stray === 0, detail: `${stray} stray` },
      { name: 'smoke: no near-invisible alpha', pass: faint === 0, detail: `${faint} pixels under 8` },
      { name: 'smoke: every colour is from the listed palette', pass: outside === 0, detail: `${outside} outside ${palette.size} colours` },
      { name: 'smoke: the deep tone never sits on a translucent pixel', pass: deep === 0, detail: `${deep} offenders (no dark fringe)` },
      { name: 'smoke: the whole column is inside the frame', pass: Math.min(left, right, up, down) >= 2, detail: `margins left ${left}, right ${right}, top ${up}, bottom ${down} px` },
      { name: 'smoke: the loop seam is an ordinary step', pass: seam >= lo * 0.75 && seam <= hi * 1.25 && seam <= mean * 1.15, detail: `frame 36 → 1 changes ${seam} pixels; the other 35 steps ${lo}–${hi}, mean ${Math.round(mean)}` },
      { name: 'smoke: detached wisps in some frames, never a spray of dots', pass: Math.max(...counts) >= 2 && Math.min(...counts) >= 1 && Math.max(...counts) <= 16, detail: `${Math.min(...counts)}–${Math.max(...counts)} visible lumps per frame, ${counts.filter((c) => c > 1).length} frames with a detached wisp` },
      { name: 'smoke: notches between the lumps', pass: notches.reduce((a, b) => a + b, 0) / notches.length >= 20, detail: `transparent pixels cut into the column: mean ${Math.round(notches.reduce((a, b) => a + b, 0) / notches.length)} a frame, ${Math.min(...notches)}–${Math.max(...notches)}` },
      { name: 'smoke: puffs of different sizes alive in every frame', pass: Math.min(...ratios) >= 2.5, detail: `largest/smallest live radius ${Math.min(...ratios).toFixed(1)}–${Math.max(...ratios).toFixed(1)} in the 36 frames` },
      { name: 'smoke: narrow at the root, wide above', pass: root * 2 <= mid && low > root, detail: `opaque pixels per row: root ${root.toFixed(1)}, lower ${low.toFixed(1)}, middle ${mid.toFixed(1)}, top ${top.toFixed(1)}` },
      { name: 'smoke: the root sits on the anchor', pass: Math.abs(rootX - anchorX) <= 4, detail: `mean x of the root ${rootX.toFixed(1)}, anchor ${anchorX}` },
      { name: 'smoke: leans to the right as it rises', pass: topX - rootX >= 6, detail: `mean x at the top ${topX.toFixed(1)}, at the root ${rootX.toFixed(1)}` },
      { name: 'smoke: lit faces and shadows in every frame', pass: lit === frames.length && shade === frames.length, detail: `${lit} frames with lit faces, ${shade} with shadow` },
    ];
  }
  const smokeChecksFor = (frames) => smokeChecks(frames, meta.layers.smoke.colours, meta.layers.smoke.translucentColours);
  report(smokeChecksFor(smoke));

  // ------------------------------------------------------------------ the steam, frame by frame
  section('the steam: one burst, a clear start, gone at the end');
  function steamChecks(frames, colours) {
    const { w, anchorX, anchorY } = STEAM;
    const m = frames.map((f) => measure(f, w, w)), vis = m.map((x) => x.visible), sums = m.map((x) => x.sum), peak = Math.max(...vis);
    // the slit pixels of rows row0…row1 (from a slit's far end) with at least that alpha
    const onSlit = (frame, row0, row1, atLeast) => {
      let n = 0;
      for (const sx of GRATE.slitX)
        for (let row = row0; row <= row1; row++) {
          const u = row / GRATE.slitLength, x = Math.round(anchorX + sx + GRATE.slitLean * u), y = anchorY + GRATE.slitTop + row;
          if (frame[(y * w + x) * 4 + 3] >= atLeast || frame[(y * w + x + 1) * 4 + 3] >= atLeast) n++;
        }
      return n;
    };
    const flash = onSlit(frames[0], 0, GRATE.slitLength, 127), lower = 6 * (GRATE.slitLength - 13);
    const covered = Math.max(...frames.slice(3).map((f) => onSlit(f, 14, GRATE.slitLength, 1)));
    const foot = frames.reduce((low, f) => Math.min(low, measure(f, w, w).box[3]), w * 2);
    // what stands above the slits in the third frame: the three streams
    const streams = blobs(maskOf(frames[2], (a, i) => a > 0 && ((i / w) | 0) < anchorY + GRATE.slitTop + 6), w, w).sort((a, b) => a.cx - b.cx);
    const head = sums.slice(0, 5), tail = sums.slice(4);
    const jets = GRATE.jets.map((s) => anchorX + GRATE.slitX[s]);
    const palette = new Set(colours);
    let stray = 0, faint = 0, outside = 0, dark = 0;
    for (const f of frames)
      for (let p = 0; p < f.length; p += 4) {
        const a = f[p + 3];
        if (!a) {
          if (f[p] | f[p + 1] | f[p + 2]) stray++;
          continue;
        }
        if (a < 8) faint++;
        if (a === 255 && !palette.has(css(f, p))) outside++;
        if (a < 255 && luma(f[p], f[p + 1], f[p + 2]) < 0.5) dark++;
      }
    return [
      { name: 'steam: 10 frames', pass: frames.length === STEAM.frames, detail: `${frames.length}` },
      { name: 'steam: the last frame is empty', pass: vis[9] === 0, detail: `${vis[9]} visible pixels in frame 10` },
      { name: 'steam: the frame before is a last wisp', pass: vis[8] > 0 && vis[8] <= 0.1 * peak, detail: `frame 9: ${vis[8]} pixels, ${pct(vis[8] / peak)} of the fullest frame` },
      { name: 'steam: rises to a peak, then thins to nothing', pass: head.every((v, i) => !i || v > head[i - 1]) && tail.every((v, i) => !i || v < tail[i - 1]), detail: `mass per frame ${sums.map((v) => Math.round(v / 1000) + 'k').join(' ')}` },
      { name: 'steam: a burst of some size', pass: peak >= 900, detail: `fullest frame ${peak} visible pixels` },
      { name: 'steam: the slits light up at the first frame', pass: flash >= 100, detail: `${flash} lit slit pixels in frame 1 (of ${6 * (GRATE.slitLength + 1)})` },
      { name: 'steam: the foot of the cell stays clear (the lines underfoot)', pass: foot <= anchorY + 13, detail: `the lowest steam pixel is at frame row ${Math.max(...frames.map((f) => measure(f, w, w).box[3]))}; the cell's near edge is at row ${anchorY + 15}` },
      { name: 'steam: the near end of the slits is uncovered again from the fourth frame', pass: covered <= 6, detail: `at most ${covered} of ${lower} lower slit pixels touched from frame 4 on` },
      { name: 'steam: three streams rise from alternate slits', pass: streams.length === 3 && streams.every((s, k) => Math.abs(s.cx - jets[k]) <= 5), detail: `${streams.length} streams in frame 3, centres x ${streams.map((s) => s.cx.toFixed(1)).join(', ')}; slits 1, 3, 5 at x ${jets.join(', ')}` },
      { name: 'steam: transparent pixels carry no colour', pass: stray === 0, detail: `${stray} stray` },
      { name: 'steam: no near-invisible alpha', pass: faint === 0, detail: `${faint} pixels under 8` },
      { name: 'steam: opaque pixels take the listed colours only', pass: outside === 0, detail: `${outside} outside ${palette.size} colours` },
      { name: 'steam: translucent pixels are light (no dark fringe)', pass: dark === 0, detail: `${dark} offenders` },
    ];
  }
  const steamChecksFor = (frames) => steamChecks(frames, meta.layers.steam.colours);
  report(steamChecksFor(steam));

  // ------------------------------------------------------------------ the composites
  section('the composites change nothing but where the layers are');
  const town = await loadShot(TOWN), foundry = await loadShot(FOUNDRY);
  // Each frame over the screenshot at (left, top): a pixel may change only where the frame has alpha, and
  // the layer must actually show (a changed pixel can keep its colour only if the layer's colour is the
  // screenshot's own).
  function compositeChecks(original, frames, spec, at, keep, name) {
    let outside = 0, least = 1;
    for (let i = 0; i < frames.length; i++) {
      const shot = { data: Buffer.from(original.data), width: original.width, height: original.height }, f = frames[i];
      blend(shot, f, spec.w, spec.h, ...at);
      if (keep) keepLights(shot, original, { left: Math.max(0, at[0]), top: Math.max(0, at[1]), width: Math.min(shot.width, at[0] + spec.w) - Math.max(0, at[0]), height: Math.min(shot.height, at[1] + spec.h) - Math.max(0, at[1]) });
      let changed = 0, inView = 0;
      for (let y = 0; y < original.height; y++)
        for (let x = 0; x < original.width; x++) {
          const p = (y * original.width + x) * 3;
          const fx0 = x - at[0], fy0 = y - at[1];
          const a = fx0 >= 0 && fy0 >= 0 && fx0 < spec.w && fy0 < spec.h ? f[(fy0 * spec.w + fx0) * 4 + 3] : 0;
          if (a) inView++;
          if (shot.data[p] !== original.data[p] || shot.data[p + 1] !== original.data[p + 1] || shot.data[p + 2] !== original.data[p + 2]) {
            changed++;
            if (!a) outside++;
          }
        }
      if (inView >= 20) least = Math.min(least, changed / inView); // the empty last frame has nothing to show
    }
    return [
      { name: `${name}: nothing changes outside the layer, or under a transparent pixel`, pass: outside === 0, detail: `${outside} unexplained changed pixels in ${frames.length} frames` },
      { name: `${name}: the layer shows (its visible pixels change the picture)`, pass: least >= 0.9, detail: `at least ${pct(least)} of the visible pixels change the picture` },
    ];
  }
  report(compositeChecks(town, smoke, SMOKE, meta.layers.smoke.topLeftInCrop, true, 'town'));
  {
    // the string-light bulb in front of the smoke, by its coordinates
    const at = meta.layers.smoke.topLeftInCrop, p = (LIGHTS.bulb.y * town.width + LIGHTS.bulb.x) * 3;
    let kept = 0, bulb = true;
    for (let i = 0; i < smoke.length; i++) {
      const shot = { data: Buffer.from(town.data), width: town.width, height: town.height };
      blend(shot, smoke[i], SMOKE.w, SMOKE.h, ...at);
      kept = Math.max(kept, keepLights(shot, town, { left: Math.max(0, at[0]), top: Math.max(0, at[1]), width: Math.min(town.width, at[0] + SMOKE.w) - Math.max(0, at[0]), height: Math.min(town.height, at[1] + SMOKE.h) - Math.max(0, at[1]) }));
      if (shot.data[p] !== town.data[p] || shot.data[p + 1] !== town.data[p + 1] || shot.data[p + 2] !== town.data[p + 2]) bulb = false;
    }
    check('town: the string-light bulb in front of the smoke stays on top', bulb && kept >= 1, `${kept} light pixels kept; the bulb at (${LIGHTS.bulb.x}, ${LIGHTS.bulb.y}) unchanged in all ${smoke.length} frames`);
  }
  report(compositeChecks(foundry, steam, STEAM, meta.layers.steam.topLeftInCrop, false, 'furnace'));
  {
    // the character beside the demo grate, at the left of the inset: not one pixel of it changes
    let touched = 0;
    for (let i = 0; i < steam.length; i++) {
      const shot = { data: Buffer.from(foundry.data), width: foundry.width, height: foundry.height };
      blend(shot, steam[i], STEAM.w, STEAM.h, ...meta.layers.steam.topLeftInCrop);
      for (let y = CELL.top; y < CELL.top + CELL.height; y++)
        for (let x = CELL.left; x < CELL.left + 22; x++) {
          const p = (y * foundry.width + x) * 3;
          if (shot.data[p] !== foundry.data[p] || shot.data[p + 1] !== foundry.data[p + 1] || shot.data[p + 2] !== foundry.data[p + 2]) touched++;
        }
    }
    check('furnace: the character beside the grate is not touched', touched === 0, `${touched} pixels of the 22 × ${CELL.height} strip beside the cell changed`);
  }

  // ------------------------------------------------------------------ eight at once
  section('eight steams at once on the simple board');
  // Every frame: how much of the board the eight make fully opaque, and whether the opaque core of one
  // grate's steam joins another's. Each pixel remembers which grates make it opaque on their own, so a core
  // (a connected opaque stretch) with more than one grate behind it is two steams run together.
  function boardChecks(frames, anchorInFrame) {
    const plate = board([15, 18, 22]), at = lavaFramesOn(plate, anchorInFrame), n = plate.width * plate.height;
    let worst = { solid: 0 }, joined = 0, ratio = 0;
    frames.forEach((f, i) => {
      const alpha = new Float32Array(n), owners = new Uint8Array(n);
      for (const [g, [x, y]] of at.entries())
        for (let yy = 0; yy < STEAM.h; yy++)
          for (let xx = 0; xx < STEAM.w; xx++) {
            const sx = x + xx, sy = y + yy;
            if (sx < 0 || sy < 0 || sx >= plate.width || sy >= plate.height) continue;
            const a = f[(yy * STEAM.w + xx) * 4 + 3] / 255;
            alpha[sy * plate.width + sx] = 1 - (1 - alpha[sy * plate.width + sx]) * (1 - a);
            if (a > 0.95) owners[sy * plate.width + sx] |= 1 << g;
          }
      const solid = Uint8Array.from(alpha, (a) => (a > 0.95 ? 1 : 0)), cores = blobs(solid, plate.width, plate.height, owners);
      const count = cores.reduce((sum, c) => sum + c.size, 0);
      if (count > worst.solid) worst = { solid: count, frame: i };
      joined += cores.filter((c) => c.owners > 1 && (c.owners & (c.owners - 1)) !== 0).length;
      const single = blobs(Uint8Array.from({ length: STEAM.w * STEAM.h }, (_, p) => (f[p * 4 + 3] > 242 ? 1 : 0)), STEAM.w, STEAM.h)[0]?.size ?? 0;
      if (single >= 40) ratio = Math.max(ratio, cores[0].size / single);
    });
    const share = worst.solid / n;
    return [
      { name: 'board: eight steams cover little of the board', pass: share <= 0.04, detail: `frame ${worst.frame + 1}: ${worst.solid} fully opaque pixels of ${n}, ${pct(share)} (limit 4%)` },
      { name: 'board: no opaque core is fed by two grates, in any frame', pass: joined === 0, detail: `${joined} cores joined across grates in ${frames.length} frames` },
      { name: 'board: the largest opaque core on the board is one steam\'s own', pass: ratio <= 1.3, detail: `at most ${ratio.toFixed(2)}× the largest opaque stretch of a single steam in the same frame` },
    ];
  }

  report(boardChecks(steam, meta.layers.steam.anchorInFrame));

  // ------------------------------------------------------------------ where the tools will not write
  section('the tools refuse to write where they must not');
  const hearthBefore = await snapshot(hearthDir);
  const hearthUntouched = async () => (await snapshot(hearthDir)) === hearthBefore;
  const gameFiles = [];
  const noGameFile = async () => (await Promise.all(gameFiles.map(exists))).every((e) => !e);
  async function refuses(name, script, scriptArgs, expect, intact) {
    const r = run(script, scriptArgs);
    const text = both(r), line = (text.split('\n').find((l) => /Refusing|unexpected argument|needs Node/.test(l)) || '').replace(/\. The (smoke and steam|hearth) sample is an offline preview.*$/, '.');
    const pass = r.status === 1 && expect.every((e) => text.includes(e)) && (!intact || (await intact()));
    check(name, pass, pass ? line.trim() : `exit ${r.status}, said: ${text.trim().slice(0, 200)}`);
  }
  const game = (...parts) => path.join(gameProject, ...parts);
  gameFiles.push(game('plumes-must-not-exist'), game('plumes.mp4'), game('x'));
  await refuses('bake --out inside the game project: refused', bake, ['--out', game('plumes-must-not-exist')], ['Refusing to write into the game project'], noGameFile);
  await refuses('bake --out is the hearth directory: refused', bake, ['--out', hearthDir], ['Refusing to write into the hearth sample directory'], hearthUntouched);
  await refuses('bake --out is inside the hearth directory: refused', bake, ['--out', path.join(hearthDir, 'nested')], ['Refusing'], hearthUntouched);
  await refuses('bake --out is the directory above the hearth directory: refused', bake, ['--out', path.dirname(hearthDir)], ['Refusing'], hearthUntouched);
  await refuses('bake --out is the repository root: refused', bake, ['--out', repoRoot], ['Refusing'], hearthUntouched);
  const linkDir = path.join(tmp, 'links');
  await mkdir(linkDir);
  await symlink(hearthDir, path.join(linkDir, 'to-hearth'), 'dir');
  await symlink(gameProject, path.join(linkDir, 'to-game'), 'dir');
  gameFiles.push(game('x'));
  await refuses('bake --out reaches the hearth directory through a symlink: refused', bake, ['--out', path.join(linkDir, 'to-hearth')], ['Refusing'], hearthUntouched);
  await refuses('bake --out reaches the hearth directory through a symlink, one level down: refused', bake, ['--out', path.join(linkDir, 'to-hearth', 'deeper')], ['Refusing'], hearthUntouched);
  await refuses('bake --out reaches the game project through a symlink: refused', bake, ['--out', path.join(linkDir, 'to-game', 'x')], ['Refusing'], noGameFile);
  const sentinel = path.join(tmp, 'sentinel.txt'), sentinel2 = path.join(tmp, 'sentinel-2.txt');
  await writeFile(sentinel, 'do not touch\n');
  await writeFile(sentinel2, 'do not touch either\n');
  {
    const dir = path.join(tmp, 'link-at-file');
    await mkdir(dir);
    await symlink(sentinel, path.join(dir, 'forge_smoke.png'), 'file');
    const r = run(bake, ['--out', dir]), entry = await lstat(path.join(dir, 'forge_smoke.png'));
    check('bake replaces a symlink standing where a bake file goes; the link\'s target is untouched', r.status === 0 && !entry.isSymbolicLink() && (await readFile(sentinel, 'utf8')) === 'do not touch\n', r.status === 0 ? 'the target still says "do not touch"' : both(r).trim().slice(0, 200));
  }
  {
    const dir = path.join(tmp, 'hard-link');
    await mkdir(dir);
    await link(sentinel2, path.join(dir, 'plumes.json'));
    const r = run(bake, ['--out', dir]);
    check('bake replaces a hard link standing where a bake file goes; the other name is untouched', r.status === 0 && (await readFile(sentinel2, 'utf8')) === 'do not touch either\n' && JSON.parse(await readFile(path.join(dir, 'plumes.json'), 'utf8')).seed === SEED, r.status === 0 ? 'the other name still says "do not touch either"' : both(r).trim().slice(0, 200));
  }
  await refuses('compose --out inside the game project: refused', compose, ['--out', game('plumes.mp4')], ['Refusing to write into the game project'], noGameFile);
  await refuses('compose --out inside the hearth directory: refused', compose, ['--out', path.join(hearthDir, 'plumes.mp4')], ['Refusing'], hearthUntouched);
  await refuses('compose --atlas inside the game project: refused', compose, ['--atlas', game('x')], ['Refusing to write into the game project'], noGameFile);
  await refuses('compose --stills inside the game project: refused', compose, ['--stills', game('x')], ['Refusing to write into the game project'], noGameFile);
  await refuses('compose --out reaches the hearth directory through a symlink: refused', compose, ['--out', path.join(linkDir, 'to-hearth', 'plumes.mp4')], ['Refusing'], hearthUntouched);
  {
    const target = path.join(tmp, 'link-to-sentinel.mp4');
    await symlink(sentinel, target, 'file');
    const r = run(compose, ['--atlas', atlasDir, '--out', target, '--stills', tmp]);
    check('compose --out is a symlink: refused, its target untouched', r.status === 1 && /Refusing symbolic link/.test(both(r)) && (await readFile(sentinel, 'utf8')) === 'do not touch\n', both(r).trim().slice(0, 120));
  }
  {
    const bakeHelp = run(bake, ['--help']), composeHelp = run(compose, ['--help']);
    check('--help prints the usage, with the default paths', bakeHelp.status === 0 && composeHelp.status === 0 && both(bakeHelp).includes('artifacts/red-iron-plumes/') && both(composeHelp).includes(path.relative(repoRoot, previewVideo)) && both(composeHelp).includes('artifacts/red-iron-plumes/'), both(composeHelp).trim().split('\n').slice(1).join(' / '));
    await refuses('an unknown argument is a mistake', bake, ['--bogus', '1'], ['unexpected argument --bogus']);
    // the node a plain shell finds first, if it is older than 22
    const old = spawnSync('node', [bake, '--out', path.join(tmp, 'never')], { encoding: 'utf8' }), oldVersion = /v(\d+)\./.exec((old.stdout || '') + (old.stderr || ''))?.[1] ?? /v(\d+)\./.exec(spawnSync('node', ['--version'], { encoding: 'utf8' }).stdout || '')?.[1];
    if (old.error || Number(oldVersion) >= 22) console.log(`     (skipped: the node first on the PATH is ${old.error ? 'missing' : 'v' + oldVersion}, not an old one)`);
    else check(`Node ${oldVersion}, first on the PATH, is turned away`, old.status === 1 && /needs Node 22 or newer/.test(both(old)) && !(await exists(path.join(tmp, 'never'))), both(old).trim().split('\n')[0]);
  }
  check('the defaults are the sample\'s own directory and the review video, not the hearth directory', plumesOut === path.join(repoRoot, 'artifacts', 'red-iron-plumes') && previewVideo === path.join(repoRoot, 'docs', 'visuals', 'red-iron-plumes-preview.mp4') && hearthDir !== plumesOut, path.relative(repoRoot, plumesOut) + ', ' + path.relative(repoRoot, previewVideo));
  check('the hearth sample is as it was', await hearthUntouched());

  // ------------------------------------------------------------------ the video
  section('the video: the same twice, and what it shows');
  const videos = [];
  for (const name of ['video-a', 'video-b']) {
    const dir = path.join(tmp, name), file = path.join(dir, 'preview.mp4');
    const r = run(compose, ['--atlas', atlasDir, '--out', file, '--stills', dir]);
    check(`compose-preview.mjs into ${name} exits 0`, r.status === 0, r.status === 0 ? (r.stdout.match(/PLUMES_PREVIEW .*/) || [''])[0] : both(r).replace(/Fontconfig[^\n]*\n?/g, '').trim().slice(0, 300));
    videos.push({ dir, bytes: await read(file) });
  }
  check('the video encodes the same twice, byte for byte', same(videos[0].bytes, videos[1].bytes), `sha256 ${hex(videos[0].bytes)}`);
  const deliveredVideo = await read(videoFile);
  check('the delivered video is that encode', same(deliveredVideo, videos[0].bytes), deliveredVideo ? `${deliveredVideo.length} bytes, sha256 ${hex(deliveredVideo)}` : 'missing: ' + videoFile);
  for (const f of STILLS) {
    const a = await read(path.join(videos[0].dir, f)), b = await read(path.join(atlasDir, f));
    check(`the delivered still ${f} is what compose writes`, same(a, b), a ? `${a.length} bytes` : 'missing');
  }
  if (deliveredVideo) {
    const probe = spawnSync('ffprobe', ['-v', 'error', '-select_streams', 'v:0', '-count_frames', '-show_entries', 'stream=width,height,r_frame_rate,nb_read_frames,duration', '-of', 'default=nw=1', videoFile], { encoding: 'utf8' });
    const facts = Object.fromEntries((probe.stdout || '').trim().split('\n').map((l) => l.split('=')));
    check('the video is 1920×1080, 12 fps, every frame of the plan, 20 seconds', facts.width === String(W) && facts.height === String(H) && facts.r_frame_rate === `${FPS}/1` && Number(facts.nb_read_frames) === PLAN && Math.abs(Number(facts.duration) - PLAN / FPS) < 0.01, `${facts.width}×${facts.height}, ${facts.r_frame_rate || '?'} fps, ${facts.nb_read_frames} frames, ${facts.duration} s (plan ${PLAN})`);
    const decode = (n) => spawnSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-i', videoFile, '-vf', `select=eq(n\\,${n})`, '-fps_mode', 'passthrough', '-frames:v', '1', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], { maxBuffer: 64 * 1024 * 1024 }).stdout;
    // the stills are the video's frames 12 + 6, 48 + 9, 120 + 9 and 180 + 9, counted from zero
    for (const [n, f] of [[HELD + 6, 'preview-smoke.png'], [HELD + SMOKE.frames + 9, 'preview-plume.png'], [HELD + SMOKE.frames * 3 + 9, 'preview-steam.png'], [HELD + SMOKE.frames * 3 + CYCLE * 2 + 9, 'preview-board.png']]) {
      const still = await sharp(path.join(atlasDir, f)).removeAlpha().raw().toBuffer(), frame = decode(n);
      let diff = 0;
      for (let i = 0; i < Math.min(still.length, frame.length); i++) diff += Math.abs(still[i] - frame[i]);
      check(`video frame ${n + 1} is the still ${f}`, frame.length === still.length && diff / still.length <= 3, `mean difference ${(diff / still.length).toFixed(2)} of 255`);
    }
    // the caption of every shot, top right, in its own colour
    const alert = [255, 154, 98];
    const captioned = []; // a frame is 6 MB: the default buffer of a spawned command is smaller
    for (const n of [HELD, HELD + SMOKE.frames, HELD + SMOKE.frames * 3, HELD + SMOKE.frames * 3 + CYCLE]) {
      const frame = decode(n);
      let count = 0;
      for (let y = 20; y < 70; y++)
        for (let x = 1480; x < 1900; x++) {
          const p = (y * W + x) * 3;
          if (Math.abs(frame[p] - alert[0]) <= 24 && Math.abs(frame[p + 1] - alert[1]) <= 24 && Math.abs(frame[p + 2] - alert[2]) <= 24) count++;
        }
      captioned.push(count >= 50);
    }
    check('every shot is captioned as an offline composite, not the game', captioned.every(Boolean), `caption in ${captioned.filter(Boolean).length} of the 4 shots' first frames`);
  }

  // ------------------------------------------------------------------ the checks can fail
  section('the checks notice a broken sample');
  const clone = (frames) => frames.map((f) => Buffer.from(f));
  function mutation(name, results, by) {
    const failed = results.filter((x) => !x.pass).map((x) => x.name);
    const caught = by.filter((b) => failed.some((f) => f.includes(b)));
    const missed = by.filter((b) => !caught.includes(b));
    check(`mutation noticed: ${name}`, missed.length === 0, `caught by "${caught.join('", "')}"${missed.length ? `; MISSED by "${missed.join('", "')}"` : ''}${failed.length > caught.length ? ` (and by "${failed.filter((f) => !caught.some((c) => f.includes(c))).join('", "')}")` : ''}`);
  }
  const firstOpaque = (frame) => {
    for (let p = 0; p < frame.length; p += 4) if (frame[p + 3] === 255) return p;
    return -1;
  };
  const paint = (frame, test, rgba) => {
    for (let p = 0; p < frame.length; p += 4) if (test(p)) frame.set(rgba, p);
  };
  {
    const m = clone(smoke);
    m[5][firstOpaque(m[5])] ^= 1;
    mutation('one bit of one opaque smoke pixel flipped', smokeChecksFor(m), ['every colour is from the listed palette']);
  }
  {
    const m = clone(smoke);
    let p = -1;
    for (let q = 0; q < m[0].length && p < 0; q += 4) if (!m[0][q + 3]) p = q;
    m[0][p] = 90;
    mutation('colour hidden under a transparent pixel', smokeChecksFor(m), ['transparent pixels carry no colour']);
  }
  {
    const m = clone(smoke);
    [m[5], m[6]] = [m[6], m[5]];
    mutation('two smoke frames swapped in the atlas', layoutChecks(m, SMOKE, plumes.drawSmoke, 'smoke'), ['every atlas frame is a fresh drawing']);
  }
  {
    const m = clone(smoke);
    m[0] = Buffer.from(m[3]);
    const seam = smokeChecksFor(m).concat(layoutChecks(m, SMOKE, plumes.drawSmoke, 'smoke'));
    mutation('the loop seam broken (frame 1 replaced by frame 4)', seam, ['loop seam is an ordinary step', 'every atlas frame is a fresh drawing']);
  }
  {
    const m = clone(smoke);
    paint(m[10], (p) => m[10][p + 3] === 63, [0, 0, 0, 63]);
    mutation('a black fringe on the thin edge', smokeChecksFor(m), ['the deep tone never sits on a translucent pixel', 'every colour is from the listed palette']);
  }
  {
    const m = clone(smoke);
    const at = firstOpaque(m[12]);
    m[12].set([255, 255, 255, 255], at + 4 * 4 * SMOKE.w);
    mutation('a pure white pixel added, as a glow would leave', smokeChecksFor(m), ['every colour is from the listed palette']);
  }
  {
    const m = clone(smoke);
    for (const f of m.slice(0, 6)) for (let p = 3; p < f.length; p += 4) if (f[p]) f[p] = f[p] >> 1;
    mutation('half the loop faded: the mass flickers once a loop', smokeChecksFor(m), ['no whole-mass flicker']);
  }
  {
    const m = clone(smoke);
    const dark = meta.layers.smoke.colours[0];
    for (const f of m) for (let y = SMOKE.anchorY - 10; y < SMOKE.anchorY; y++) for (let x = 6; x <= 34; x++) f.set([...[1, 3, 5].map((i) => parseInt(dark.slice(i, i + 2), 16)), 255], (y * SMOKE.w + x) * 4);
    mutation('the root widened to 29 pixels', smokeChecksFor(m), ['narrow at the root, wide above']);
  }
  {
    const m = clone(smoke);
    for (const f of m)
      for (let y = 0; y < SMOKE.h; y++) {
        let x0 = -1, x1 = -1;
        for (let x = 0; x < SMOKE.w; x++) if (f[(y * SMOKE.w + x) * 4 + 3]) x0 = x0 < 0 ? x : x0, (x1 = x);
        for (let x = x0; x >= 0 && x <= x1; x++) f.set([90, 77, 67, 255], (y * SMOKE.w + x) * 4);
      }
    mutation('every gap in the column filled', smokeChecksFor(m), ['notches between the lumps']);
  }
  {
    const m = clone(steam);
    m[9] = Buffer.from(m[8]);
    mutation('the steam\'s last frame not empty', steamChecksFor(m), ['the last frame is empty']);
  }
  {
    const m = clone(steam);
    m[8] = Buffer.from(m[4]);
    mutation('the steam still thick in frame 9', steamChecksFor(m), ['the frame before is a last wisp']);
  }
  {
    const m = clone(steam);
    for (const f of m.slice(3, 7)) for (const sx of GRATE.slitX) for (let row = 14; row <= GRATE.slitLength; row++) f.set([255, 255, 255, 255], ((STEAM.anchorY + GRATE.slitTop + row) * STEAM.w + Math.round(STEAM.anchorX + sx + (GRATE.slitLean * row) / GRATE.slitLength)) * 4);
    mutation('the steam covering the near end of the slits', steamChecksFor(m), ['the near end of the slits is uncovered again']);
  }
  {
    const m = clone(steam);
    m[1] = Buffer.from(m[6]);
    mutation('the steam starting thick instead of with a start', steamChecksFor(m), ['rises to a peak, then thins to nothing']);
  }
  {
    const m = clone(steam);
    for (const [i, f] of m.entries())
      for (let y = 0; y < STEAM.h; y++)
        for (let x = 0; x < STEAM.w; x++) if (i < 9 && Math.hypot(x - STEAM.anchorX, y - STEAM.anchorY + 6) <= 24) f.set([255, 255, 255, 255], (y * STEAM.w + x) * 4);
    mutation('each steam a solid disc as wide as its cell (a white wall eight times over)', boardChecks(m, meta.layers.steam.anchorInFrame), ['eight steams cover little of the board', 'no opaque core is fed by two grates', 'the largest opaque core on the board']);
  }
  {
    const m = clone(smoke);
    paint(m[20], (p) => ((p / 4) | 0) % SMOKE.w === 0 && m[20][p + 3] === 0, [70, 60, 50, 255]);
    mutation('a column of smoke added at the frame\'s left edge', smokeChecksFor(m), ['the whole column is inside the frame']);
  }
  {
    const broken = JSON.parse(JSON.stringify(meta));
    broken.layers.smoke.playback = 'once';
    broken.layers.steam.seconds = 1;
    broken.layers.smoke.anchorInFrame = [40, 68];
    broken.layers.smoke.topLeftInCrop = [100, 100];
    mutation('the metadata says the smoke plays once, the steam lasts a second, the anchor is elsewhere', metaChecks(broken), ['smoke loops', 'steam plays once', 'smoke anchor', 'smoke placement on the town screenshot']);
  }
  check('mutation noticed: the licence file replaced', !licenceCheck(Buffer.from('not the licence'), delivered['NOTICE-pixelfx.md']).pass, 'caught by "PixelFX\'s licence travels with the sample"');
} finally {
  if (args.keep) console.log('\nkept ' + tmp);
  else await rm(tmp, { recursive: true, force: true });
}
console.log(`\n${total - failures} of ${total} checks passed${failures ? ', ' + failures + ' FAILED' : ''}.`);
process.exitCode = failures ? 1 : 0;
