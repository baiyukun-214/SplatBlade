// Checks the hearth sample end to end: that the atlases bake the same twice; that every frame sits whole in its
// cell with clean transparent edges and the loop closes; that the composite draws fire only where the opening is
// seen, changes nothing away from the hearth and leaves what stands in front of the opening alone; that the fire
// never flickers as one surface; and that the tools refuse to write into the game project or through a link to
// another file.
// Usage: node tools/red-iron-hearth/verify-hearth.mjs
// Bakes into a temporary directory, which it removes, and reads the screenshot; it writes nothing in the repository.
// Needs Node 22+ and the project's dev dependencies (sharp).
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { link, mkdir, mkdtemp, readdir, readFile, rm, symlink, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import sharp from 'sharp';
import { fileURLToPath } from 'node:url';
import { gameProject, loadPixelfx, repoRoot } from './lib.mjs';
import { EMBERS, FIRE, FPS, FRAMES, ROOT, SEED, createHearth } from './hearth-fx.mjs';
import { ANCHOR, SOURCE } from './placement.mjs';
import { compositeFrame, hearthMask, loadShot, readAtlas } from './composite.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const BAKE = path.join(here, 'bake-hearth.mjs'), PREVIEW = path.join(here, 'compose-preview.mjs');
const FILES = ['hearth_fire.png', 'hearth_embers.png', 'hearth.json', 'LICENSE-pixelfx.txt', 'NOTICE-pixelfx.md'];
const LOOP = FRAMES / FPS;

let checks = 0, failures = 0;
function check(name, ok, detail = '') {
  checks++;
  if (!ok) failures++;
  console.log(`${ok ? 'ok  ' : 'FAIL'} ${name}${detail ? '   [' + detail + ']' : ''}`);
}
const sha = (data) => createHash('sha256').update(data).digest('hex');
const run = (script, args) => spawnSync(process.execPath, [script, ...args], { encoding: 'utf8' });
const luminance = (r, g, b) => 0.299 * r + 0.587 * g + 0.114 * b;

const work = await mkdtemp(path.join(tmpdir(), 'hearth-verify-'));
try {
  // ---- baked twice, into two directories
  const a = path.join(work, 'a'), b = path.join(work, 'b');
  const first = run(BAKE, ['--out', a]), second = run(BAKE, ['--out', b]);
  check('bake runs to the end both times (exit 0)', first.status === 0 && second.status === 0, (first.stderr || second.stderr || first.stdout.split('\n')[0] || '').trim());
  for (const file of FILES) {
    const [x, y] = await Promise.all([readFile(path.join(a, file)), readFile(path.join(b, file))]);
    check(`baked twice: ${file} is byte for byte the same`, x.equals(y), `${sha(x).slice(0, 12)} · ${x.length} bytes`);
  }
  const names = (await readdir(a)).sort();
  check('the output directory holds the five files and no temporary file', names.join() === [...FILES].sort().join(), names.join(' '));
  const meta = JSON.parse(await readFile(path.join(a, 'hearth.json'), 'utf8'));
  check(`hearth.json: ${FRAMES} frames at ${FPS} fps, a ${LOOP}-second loop, 6 × 4, seed ${SEED}`, meta.fps === FPS && meta.frames === FRAMES && meta.loopSeconds === LOOP && meta.layout.columns === 6 && meta.layout.rows === 4 && meta.seed === SEED);
  const layer = meta.layers;
  check(
    'hearth.json: both layers hang from the bottom-centre anchor (228, 268) of the crop',
    layer.fire.anchorInFrame.join() === [FIRE.w / 2, FIRE.h].join() && layer.embers.anchorInFrame.join() === [EMBERS.w / 2, EMBERS.h].join() && layer.fire.topLeftInCrop.join() === [ANCHOR.x - FIRE.w / 2, ANCHOR.y - FIRE.h].join() && layer.embers.topLeftInCrop.join() === [ANCHOR.x - EMBERS.w / 2, ANCHOR.y - EMBERS.h].join() && meta.preview.anchorInCrop.x === ANCHOR.x && meta.preview.anchorInCrop.y === ANCHOR.y,
    `fire ${layer.fire.frame.join('×')} at ${layer.fire.topLeftInCrop.join(',')}, embers ${layer.embers.frame.join('×')} at ${layer.embers.topLeftInCrop.join(',')}`,
  );
  check('hearth.json: the PixelFX version, commit and licence are recorded', /^\d+\.\d+\.\d+$/.test(meta.pixelfx.version) && /^[0-9a-f]{7,40}$/.test(meta.pixelfx.commit) && /MIT/.test(meta.pixelfx.licence), `${meta.pixelfx.version} ${meta.pixelfx.commit}`);
  const [licence, notice] = await Promise.all([readFile(path.join(repoRoot, 'refs', 'pixelfx', 'LICENSE')), readFile(path.join(repoRoot, 'refs', 'pixelfx', 'NOTICE.md'))]);
  const [licenceOut, noticeOut] = await Promise.all([readFile(path.join(a, 'LICENSE-pixelfx.txt')), readFile(path.join(a, 'NOTICE-pixelfx.md'))]);
  check('the licence files beside the atlases are PixelFX’s own', licenceOut.equals(licence) && noticeOut.equals(notice));

  // ---- the frames, cut out of the atlases
  const layers = {};
  for (const [key, spec] of [['fire', FIRE], ['embers', EMBERS]]) {
    const file = path.join(a, spec.name + '.png');
    const { info } = await sharp(file).raw().toBuffer({ resolveWithObject: true });
    check(`${key} atlas is ${spec.w * 6}×${spec.h * 4}: ${FRAMES} frames of ${spec.w}×${spec.h} in 6 × 4`, info.width === spec.w * 6 && info.height === spec.h * 4, `${info.width}×${info.height}`);
    layers[key] = await readAtlas(file, [spec.w, spec.h], meta.frames);
    check(`${key}: ${meta.frames} frames in the atlas`, layers[key].length === meta.frames);
  }
  for (const [key, frames] of Object.entries(layers)) {
    const w = key === 'fire' ? FIRE.w : EMBERS.w, h = key === 'fire' ? FIRE.h : EMBERS.h;
    let minVisible = Infinity, maxVisible = 0, onEdge = 0, faint = 0, onBottom = 0;
    for (const frame of frames) {
      let visible = 0;
      for (let p = 0; p < frame.length; p += 4) {
        const alpha = frame[p + 3], x = (p / 4) % w, y = Math.floor(p / 4 / w);
        if (alpha && alpha < 8) faint++;
        if (alpha >= 128) visible++;
        if (alpha && (x === 0 || x === w - 1 || y === 0)) onEdge++;
        if (alpha && y === h - 1) onBottom++;
      }
      minVisible = Math.min(minVisible, visible);
      maxVisible = Math.max(maxVisible, visible);
    }
    check(`${key}: every frame has something in it (opaque pixels per frame ${minVisible} … ${maxVisible})`, minVisible >= (key === 'fire' ? 2000 : 4));
    check(`${key}: the top row and both side columns of every frame are fully transparent, so nothing is cut off`, onEdge === 0, `${onEdge} pixels on an edge`);
    check(`${key}: no sub-visible alpha is left round the shapes`, faint === 0, `${faint} pixels`);
    console.log(`     ${key}: ${onBottom} opaque pixels on the frames' bottom row (the anchor row)`);
    if (key === 'embers') check('embers: nothing reaches the bottom row, the anchor far below the grate', onBottom === 0);
    if (key === 'fire') {
      // The grate's cells, 5 … 30 px above the roots: the fire and its glow fill them from end to end, so
      // nothing of the dimmed panel shows through there as a hole.
      let least = 100;
      for (const frame of frames) {
        let covered = 0, total = 0;
        for (let y = FIRE.h + ROOT - 30; y <= FIRE.h + ROOT - 5; y++)
          for (let x = FIRE.w / 2 - 34; x < FIRE.w / 2 + 38; x++) (total++, frame[(y * FIRE.w + x) * 4 + 3] >= 128 && covered++);
        least = Math.min(least, Math.round((covered / total) * 100));
      }
      check('fire: the fire and its glow fill the top of the grate’s cells (opaque cover of the band 5 … 30 px above the roots, least of all frames)', least === 100, `${least} %`);
    }
  }

  // ---- the loop closes: drawn again straight from PixelFX, one loop later and one frame earlier
  const fx = await loadPixelfx();
  const hearth = createHearth(fx);
  const drawn = (spec, draw, t) => {
    const frame = fx.core.createFrame(spec.w, spec.h, -spec.w / 2, -spec.h), rgba = Buffer.alloc(spec.w * spec.h * 4);
    fx.core.clearFrame(frame);
    draw(fx.core.painterFor(frame), t);
    fx.core.composite(frame, rgba);
    for (let k = 0; k < rgba.length; k += 4) if (rgba[k + 3] < 8) rgba.fill(0, k, k + 4);
    return rgba;
  };
  check('fire loop: drawn one loop later, t = 2 s and 2 s + 5 frames, it is frame 0 and frame 5 again, pixel for pixel', drawn(FIRE, hearth.drawFire, LOOP).equals(layers.fire[0]) && drawn(FIRE, hearth.drawFire, LOOP + 5 / FPS).equals(layers.fire[5]));
  check('embers loop: drawn one loop later, t = 2 s and 2 s + 17 frames, it is frame 0 and frame 17 again, pixel for pixel', drawn(EMBERS, hearth.drawEmbers, LOOP).equals(layers.embers[0]) && drawn(EMBERS, hearth.drawEmbers, LOOP + 17 / FPS).equals(layers.embers[17]));
  check('fire loop: drawn a frame before the start, t = −1/12 s, it is the last frame, pixel for pixel', drawn(FIRE, hearth.drawFire, -1 / FPS).equals(layers.fire[FRAMES - 1]));
  check('embers loop: drawn a frame before the start, t = −1/12 s, it is the last frame, pixel for pixel', drawn(EMBERS, hearth.drawEmbers, -1 / FPS).equals(layers.embers[FRAMES - 1]));
  for (const [key, frames] of Object.entries(layers)) {
    const diff = (p, q) => {
      let sum = 0;
      for (let i = 0; i < p.length; i += 4) sum += Math.abs(p[i] - q[i]) + Math.abs(p[i + 1] - q[i + 1]) + Math.abs(p[i + 2] - q[i + 2]) + Math.abs(p[i + 3] - q[i + 3]);
      return sum / (p.length / 4);
    };
    const steps = frames.slice(1).map((frame, i) => diff(frames[i], frame));
    const seam = diff(frames[FRAMES - 1], frames[0]), worst = Math.max(...steps);
    check(`${key} loop: the step from the last frame back to the first is no larger than the steps between the other frames (mean difference per pixel)`, seam <= worst * 1.15, `seam ${seam.toFixed(2)}; the other steps ${Math.min(...steps).toFixed(2)} … ${worst.toFixed(2)}`);
  }

  // ---- the fire does not flicker as one surface
  const correlate = (p, q) => {
    const n = p.length, mp = p.reduce((s, v) => s + v, 0) / n, mq = q.reduce((s, v) => s + v, 0) / n;
    let spq = 0, spp = 0, sqq = 0;
    for (let i = 0; i < n; i++) (spq += (p[i] - mp) * (q[i] - mq)), (spp += (p[i] - mp) ** 2), (sqq += (q[i] - mq) ** 2);
    return spq / Math.sqrt(spp * sqq || 1);
  };
  const heights = hearth.tongues;
  let pairs = 0, together = 0, closest = -2;
  for (let i = 0; i < heights.length; i++)
    for (let j = i + 1; j < heights.length; j++) {
      const c = correlate(heights[i], heights[j]);
      pairs++;
      if (c > 0.6) together++;
      closest = Math.max(closest, c);
    }
  check(`fire: the ${heights.length} tongues do not rise and fall as one (pairs whose heights track each other, correlation above 0.6)`, together <= pairs * 0.15, `${together} of ${pairs} pairs; the closest pair correlates at ${closest.toFixed(2)}`);
  const meanHeight = heights[0].map((_, i) => heights.reduce((s, h) => s + h[i], 0) / heights.length);
  const meanOf = meanHeight.reduce((s, v) => s + v, 0) / meanHeight.length, spread = Math.sqrt(meanHeight.reduce((s, v) => s + (v - meanOf) ** 2, 0) / meanHeight.length);
  check('fire: the fire as a whole only breathes (spread of its mean height under a quarter of it)', spread / meanOf < 0.25, `mean ${meanOf.toFixed(1)} px, spread ${spread.toFixed(2)} px`);
  const brightness = layers.fire.map((frame) => {
    let sum = 0, weight = 0;
    for (let i = 0; i < frame.length; i += 4) (sum += luminance(frame[i], frame[i + 1], frame[i + 2]) * frame[i + 3]), (weight += frame[i + 3]);
    return sum / weight;
  });
  const steps = brightness.slice(1).map((v, i) => Math.abs(v - brightness[i]) / brightness[i]);
  steps.push(Math.abs(brightness[0] - brightness[FRAMES - 1]) / brightness[0]);
  check('fire: the brightness of the layer does not jump from one frame to the next (largest step as a share of it)', Math.max(...steps) < 0.15, `${(Math.max(...steps) * 100).toFixed(1)} %`);
  // Yellow and near white only low in the fire. In the top two fifths of the flames the pale pixels there are are
  // the sparks that climb the hearth, a few pixels each, a handful per frame at most: a flame that ran pale up
  // there would be many more.
  let paleMin = Infinity, paleMax = 0;
  for (const frame of layers.fire) {
    let top = 0;
    for (let y = 0; y < FIRE.h; y++) for (let x = 0; x < FIRE.w; x++) if (frame[(y * FIRE.w + x) * 4 + 3] >= 128 && FIRE.h - y > top) top = FIRE.h - y;
    let pale = 0;
    for (let y = 0; y < FIRE.h - Math.round(top * 0.6); y++)
      for (let x = 0; x < FIRE.w; x++) {
        const o = (y * FIRE.w + x) * 4;
        if (frame[o + 3] >= 128 && frame[o] >= 240 && frame[o + 1] >= 220 && frame[o + 2] >= 120) pale++;
      }
    paleMin = Math.min(paleMin, pale);
    paleMax = Math.max(paleMax, pale);
  }
  check('fire: yellow and near white stay low in the fire (pale pixels in the top two fifths of the flames, per frame)', paleMax <= 12, `${paleMin} … ${paleMax} pixels per frame`);

  // ---- the composite
  const shot = await loadShot(path.join(repoRoot, SOURCE));
  const mask = hearthMask(shot);
  check('mask: the opening is found (pixels of the glowing panel seen between the bars)', mask.panelPixels > 1500 && mask.panelPixels < 4000, `${mask.panelPixels} pixels`);
  let onBars = 0;
  for (const x of [190, 191, 192, 209, 210, 211, 228, 229, 230, 248, 249, 250, 268, 269]) for (let y = 196; y <= 224; y++) onBars += mask.panel[y * shot.width + x];
  check('mask: the five bars are left out of the opening (panel pixels on their centre columns, rows 196–224)', onBars === 0, `${onBars} pixels`);
  // the pixels within 11 steps of the opening, found here rather than taken from the mask
  const reach = new Uint8Array(shot.width * shot.height);
  let frontier = [];
  for (let i = 0; i < mask.panel.length; i++) if (mask.panel[i]) frontier.push(i);
  for (let ring = 0; ring < 11 && frontier.length; ring++) {
    const next = [];
    for (const i of frontier) for (const j of [i - 1, i + 1, i - shot.width, i + shot.width]) if (j >= 0 && j < reach.length && !reach[j] && !mask.panel[j]) (reach[j] = 1), next.push(j);
    frontier = next;
  }
  const W = shot.width;
  const differing = (p, q) => {
    const out = [];
    for (let i = 0; i < p.length; i += 4) if (p[i] !== q[i] || p[i + 1] !== q[i + 1] || p[i + 2] !== q[i + 2]) out.push(i / 4);
    return out;
  };
  const noEmbers = Buffer.alloc(layers.embers[0].length);
  let away = 0, offPanel = 0, outsideLight = 0, strayEmbers = 0, minChanged = Infinity, maxChanged = 0, before = 0, after = 0;
  for (let i = 0; i < meta.frames; i++) {
    const full = compositeFrame(shot, mask, layers.fire[i], layers.embers[i], meta.surge[i]);
    const noAsh = compositeFrame(shot, mask, layers.fire[i], noEmbers, meta.surge[i]);
    const lightOnly = compositeFrame(shot, mask, layers.fire[i], noEmbers, meta.surge[i], { fire: false });
    if (i % 8 === 0) check(`composite frame ${i}: drawn twice, the same pixels`, full.equals(compositeFrame(shot, mask, layers.fire[i], layers.embers[i], meta.surge[i])));
    for (const p of differing(full, shot.data)) {
      const x = p % W, y = Math.floor(p / W);
      if (x < 168 || x > 288 || y < 104 || y > 280) away++;
    }
    let changed = 0;
    for (const p of differing(noAsh, lightOnly)) {
      changed++;
      if (!mask.panel[p]) offPanel++;
    }
    minChanged = Math.min(minChanged, changed);
    maxChanged = Math.max(maxChanged, changed);
    for (const p of differing(lightOnly, shot.data)) if (!reach[p]) outsideLight++;
    for (const p of differing(full, noAsh)) {
      const x = p % W, y = Math.floor(p / W), ex = x - (ANCHOR.x - EMBERS.w / 2), ey = y - (ANCHOR.y - EMBERS.h);
      // an ember may only be where the ember layer has one; its body must be above the top of the grate (row 192),
      // and only the faint halo of one just born may reach the top rows of the grate
      const alpha = ex < 0 || ex >= EMBERS.w || ey < 0 || ey >= EMBERS.h ? 0 : layers.embers[i][(ey * EMBERS.w + ex) * 4 + 3];
      if (!alpha || (y > 192 && alpha >= 128)) strayEmbers++;
    }
    if (i === 6)
      for (let p = 0; p < mask.panel.length; p++)
        if (mask.panel[p]) (before += luminance(shot.data[p * 4], shot.data[p * 4 + 1], shot.data[p * 4 + 2])), (after += luminance(full[p * 4], full[p * 4 + 1], full[p * 4 + 2]));
  }
  check('composite: nothing changes away from the hearth (pixels changed outside x 168–288, y 104–280, over all 24 frames)', away === 0, `${away} pixels`);
  check('composite: the fire is drawn only where the opening is seen (changed pixels outside the panel, over all 24 frames)', offPanel === 0, `${offPanel} pixels; ${minChanged} … ${maxChanged} panel pixels change per frame`);
  check('composite: the light of the fire reaches no further than 11 steps from the opening', outsideLight === 0, `${outsideLight} pixels`);
  check('composite: every ember is where the ember layer has one, and the body of every ember is above the grate (over all 24 frames)', strayEmbers === 0, `${strayEmbers} pixels`);
  check('composite: the fire is visible in every frame (panel pixels changed per frame)', minChanged > 800, `${minChanged} … ${maxChanged}`);
  console.log(`     the opening's mean luminance in frame 6: ${(before / mask.panelPixels).toFixed(0)} in the screenshot, ${(after / mask.panelPixels).toFixed(0)} in the composite, over ${mask.panelPixels} pixels`);

  // ---- the tools keep out of the game project and never write through a link
  const inside = path.join(gameProject, 'hearth-verify-must-not-exist');
  const refused = run(BAKE, ['--out', inside]);
  check('bake refuses to write into the game project', refused.status === 1 && /Refusing to write into the game project/.test(refused.stderr) && (await readdir(inside).catch(() => null)) === null, `exit ${refused.status}`);
  const linked = path.join(work, 'linked'), hard = path.join(work, 'original.bin'), soft = path.join(work, 'other.png');
  const HARD = 'a file outside the output directory, reached by a hard link', SOFT = 'another file outside the output directory, reached by a symbolic link';
  await Promise.all([writeFile(hard, HARD), writeFile(soft, SOFT), mkdir(linked)]);
  await link(hard, path.join(linked, 'hearth_fire.png'));
  await symlink(soft, path.join(linked, 'hearth_embers.png'));
  const through = run(BAKE, ['--out', linked]);
  const kept = (await readFile(hard, 'utf8')) === HARD && (await readFile(soft, 'utf8')) === SOFT;
  check(
    'bake replaces entries that link to files outside without writing through the links (hard link and symbolic link)',
    through.status === 0 && kept && (await readFile(path.join(linked, 'hearth_fire.png'))).equals(await readFile(path.join(a, 'hearth_fire.png'))) && (await readFile(path.join(linked, 'hearth_embers.png'))).equals(await readFile(path.join(a, 'hearth_embers.png'))),
    through.stderr.trim() || (kept ? 'the files behind the links are unchanged' : 'a file behind a link changed'),
  );
  const previewInside = path.join(gameProject, 'hearth-verify-must-not-exist.mp4');
  const previewRefused = run(PREVIEW, ['--atlas', a, '--out', previewInside]);
  check('compose-preview refuses to write into the game project', previewRefused.status === 1 && /Refusing to write into the game project/.test(previewRefused.stderr) && (await readFile(previewInside).catch(() => null)) === null, `exit ${previewRefused.status}`);
  const videoLink = path.join(work, 'preview.mp4');
  await symlink(soft, videoLink);
  const linkedVideo = run(PREVIEW, ['--atlas', a, '--out', videoLink]);
  check('compose-preview rejects a video symlink and preserves its target',
    linkedVideo.status === 1 && linkedVideo.stderr.includes('Refusing symbolic link as video output') && (await readFile(soft, 'utf8')) === SOFT);
  const helped = run(BAKE, ['--help']), misused = run(BAKE, ['--bogus']);
  check('--help prints the usage and exits 0; an unknown argument is refused', helped.status === 0 && /usage:/.test(helped.stdout) && misused.status === 1 && /unexpected argument/.test(misused.stderr));
  const other = spawnSync('node', ['--version'], { encoding: 'utf8' });
  const major = other.status === 0 ? Number(other.stdout.trim().slice(1).split('.')[0]) : null;
  if (major !== null && major < 22) {
    const tooOld = spawnSync('node', [BAKE, '--out', path.join(work, 'never')], { encoding: 'utf8' });
    check(`bake refuses to run on Node ${other.stdout.trim()} and says so`, tooOld.status === 1 && /needs Node 22/.test(tooOld.stderr) && (await readdir(path.join(work, 'never')).catch(() => null)) === null);
  } else console.log(`     (the node on the PATH is ${other.status === 0 ? other.stdout.trim() : 'not found'}: the Node 22 guard is not exercised here)`);
} catch (e) {
  failures++;
  console.error(e.stack || e);
} finally {
  await rm(work, { recursive: true, force: true });
}
console.log(`HEARTH_VERIFY checks=${checks} failures=${failures}`);
process.exit(failures ? 1 : 0);
