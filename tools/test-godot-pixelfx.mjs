// Offline checks for bake-godot-pixelfx.mjs; no Godot, nothing written inside the repository. The five strips
// are baked from the project root and from another working directory into temporary directories and checked
// for their names, the single-row RGBA layout, 128×128 frames, visible pixels in every frame and identical
// pixels across runs. A PIXELFX_ROOT that is not a PixelFX checkout, and an --out inside the game project,
// must be refused; output entries that lead into the game project through a symlink or a hard link must be
// replaced without writing through them. The in-game atlases are only read, for a pixel-by-pixel comparison
// that is reported here: a missing one fails the run by name, changed pixels are for art to review and never
// a reason to copy the old files over.
// Run from the project root with Node 22+: node tools/test-godot-pixelfx.mjs
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { copyFile, link, lstat, mkdir, mkdtemp, readdir, readFile, rm, stat, symlink } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import sharp from 'sharp';

const repoRoot = path.resolve(fileURLToPath(new URL('..', import.meta.url)));
const TOOL = 'tools/bake-godot-pixelfx.mjs';
const TEST = 'tools/test-godot-pixelfx.mjs';
const script = path.join(repoRoot, TOOL);
const test = path.join(repoRoot, TEST);
const defaultRoot = path.join(repoRoot, 'refs', 'pixelfx');
const originals = path.join(repoRoot, 'splatblade_godot', 'assets', 'vfx');
const FRAME = 128;
// The strips the game uses and their frame counts, from docs/task-pixelfx-bake.md.
const STRIPS = [
  ['vfx_basic_slash.png', 8],
  ['vfx_shatter_slash.png', 10],
  ['vfx_azure_thunder.png', 9],
  ['vfx_starlight_heal.png', 10],
  ['vfx_hit_impact.png', 7],
];
const NAMES = STRIPS.map(([name]) => name);
const listed = (names) => names && [...names].sort().join() === [...NAMES].sort().join();
const listedNames = (names) => (names ? [...names].sort().join(' ') : 'directory missing');
const sha = (strip) => (strip ? 'sha256 ' + strip.sha.slice(0, 16) : 'missing');
// Set when a copy of this test is itself run by the reference scenarios below: that run does not nest further
// and always removes its sandbox, also when it is meant to fail.
const inner = process.env.PIXELFX_TEST_INNER === '1';

let checks = 0;
let failures = 0;

function check(label, ok, detail = '') {
  checks++;
  if (!ok) failures++;
  console.log((ok ? 'ok   ' : 'FAIL ') + label + (detail ? '   [' + detail + ']' : ''));
  return ok;
}

if (Number(process.versions.node.split('.')[0]) < 22) {
  console.error('This test needs Node 22 or newer; this is ' + process.version + '.');
  process.exit(1);
}

const exists = (file) => stat(file).then(() => true, () => false);

// One run of the tool, or of this test, with this Node and no inherited PIXELFX_ROOT unless root is given.
function run(file, args = [], { cwd = repoRoot, root, inner: nested = false } = {}) {
  const env = { ...process.env };
  delete env.PIXELFX_ROOT;
  if (root) env.PIXELFX_ROOT = root;
  if (nested) env.PIXELFX_TEST_INNER = '1';
  const result = spawnSync(process.execPath, [file, ...args], { cwd, env, encoding: 'utf8' });
  if (result.error) throw result.error;
  return result;
}

// A refusal counts only when the tool exits non-zero, prints nothing to stdout and says what is wrong.
function refuses(label, result, ...words) {
  const said = result.status > 0 && !result.stdout.trim() && words.every((w) => result.stderr.includes(w));
  check(label, said, result.stderr.trim().split('\n')[0] || 'exit ' + result.status);
}

// What a strip is, from its own PNG header (bit depth, colour type 6 = RGBA, interlace), with its SHA-256
// and the RGBA pixels sharp decodes it to. Null when the file is missing.
async function decode(file) {
  const png = await readFile(file).catch(() => null);
  if (!png) return null;
  const { data, info } = await sharp(png).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  return {
    sha: createHash('sha256').update(png).digest('hex'),
    header: { width: png.readUInt32BE(16), height: png.readUInt32BE(20), depth: png[24], type: png[25], interlace: png[28] },
    channels: info.channels,
    data,
  };
}

// The fewest and the most pixels with alpha that any frame of a strip has.
function visibleRange(data, count) {
  let least = Infinity;
  let most = 0;
  for (let i = 0; i < count; i++) {
    let n = 0;
    for (let y = 0; y < FRAME; y++) {
      const row = (y * count * FRAME + i * FRAME) * 4;
      for (let x = 0; x < FRAME; x++) if (data[row + x * 4 + 3]) n++;
    }
    least = Math.min(least, n);
    most = Math.max(most, n);
  }
  return [least, most];
}

// How many pixels differ between two decoded strips of the same size; -1 when the sizes differ.
function differing(a, b) {
  if (a.header.width !== b.header.width || a.header.height !== b.header.height) return -1;
  let n = 0;
  for (let k = 0; k < a.data.length; k += 4)
    if (a.data[k] !== b.data[k] || a.data[k + 1] !== b.data[k + 1] || a.data[k + 2] !== b.data[k + 2] || a.data[k + 3] !== b.data[k + 3]) n++;
  return n;
}

// The directory must hold exactly the five strips, each one row of 8-bit RGBA 128×128 frames with visible
// pixels in every frame. Returns the decoded strips by name.
async function inspect(label, dir) {
  const names = await readdir(dir).catch(() => null);
  check(`${label}: the directory holds exactly the five atlases`, listed(names), listedNames(names));
  const strips = {};
  for (const [name, count] of STRIPS) {
    const strip = (strips[name] = await decode(path.join(dir, name)));
    if (!strip) {
      check(`${label}: ${name} was written`, false);
      continue;
    }
    const { width, height, depth, type, interlace } = strip.header;
    check(`${label}: ${name} is one row of ${count} × ${FRAME}×${FRAME}`, width === count * FRAME && height === FRAME, `${width}×${height}`);
    check(`${label}: ${name} is 8-bit RGBA`, depth === 8 && type === 6 && interlace === 0 && strip.channels === 4, `colour type ${type}, ${strip.channels} channels decoded`);
    const [least, most] = visibleRange(strip.data, count);
    check(`${label}: ${name} has visible pixels in every frame`, least > 0, `${least}–${most} px per frame`);
  }
  return strips;
}

function samePixels(label, a, b) {
  check(label, !!a && !!b && a.data.equals(b.data), a && b ? sha(a) : 'a strip is missing');
}

// A throwaway "repository" with copies of the tool and of this test, so that the tool's defaults, its write
// guard and this test's own handling of the reference atlases can be exercised without touching this one:
// node_modules is linked in, refs/pixelfx too unless pixelfx is false, and the named reference atlases are
// copied from `from` into splatblade_godot/assets/vfx.
async function fakeRepo(sandbox, name, { pixelfx = true, reference = [], from = originals } = {}) {
  const root = await mkdtemp(path.join(sandbox, name + '-'));
  await mkdir(path.join(root, 'tools'), { recursive: true });
  await copyFile(script, path.join(root, TOOL));
  await copyFile(test, path.join(root, TEST));
  await symlink(path.join(repoRoot, 'node_modules'), path.join(root, 'node_modules'), 'dir');
  if (pixelfx) {
    await mkdir(path.join(root, 'refs'), { recursive: true });
    await symlink(defaultRoot, path.join(root, 'refs', 'pixelfx'), 'dir');
  }
  const vfx = path.join(root, 'splatblade_godot', 'assets', 'vfx');
  await mkdir(vfx, { recursive: true });
  for (const file of reference) await copyFile(path.join(from, path.basename(file)), path.join(vfx, path.basename(file)));
  return root;
}

// Change one visible pixel of a PNG in place: the smallest difference the comparison has to notice.
async function flipPixel(file) {
  const { data, info } = await sharp(file).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  const k = data.findIndex((v, i) => i % 4 === 3 && v === 255) - 3;
  data[k] ^= 1;
  await sharp(data, { raw: { width: info.width, height: info.height, channels: 4 } }).png().toFile(file);
}

const lastLine = (result) => (result.stdout + result.stderr).trim().split('\n').at(-1);
// Atlases that no longer match the reference copies, for art to review so counted but not failed, and the
// reference copies that are not there at all, which fail the run by name.
let review = 0;
let missing = [];
const sandbox = await mkdtemp(path.join(tmpdir(), 'pixelfx-bake-'));
try {
  const version = JSON.parse(await readFile(path.join(defaultRoot, 'package.json'), 'utf8').catch(() => '{"version":"?"}')).version;
  const commit = spawnSync('git', ['-C', defaultRoot, 'rev-parse', '--short', 'HEAD'], { encoding: 'utf8' });
  console.log(`node ${process.version} · sharp ${sharp.versions.sharp} · libvips ${sharp.versions.vips} · PixelFX ${version} (${commit.status === 0 ? commit.stdout.trim() : '?'}) at ${defaultRoot}`);
  if (inner) console.log('inner run: the scenarios that run a copy of this test are skipped');

  // The reference copies, each on its own: one that is missing is a failure by name, the rest are still compared.
  const reference = {};
  for (const name of NAMES) reference[name] = await decode(path.join(originals, name));
  missing = NAMES.filter((name) => !reference[name]);
  console.log(`reference atlases: ${originals} (read only)${missing.length ? ', missing: ' + missing.join(' ') : ', all five present'}`);

  console.log('\n== baked from the project root, default PixelFX root ==');
  const outRoot = path.join(sandbox, 'from-root');
  const runRoot = run(script, ['--out', outRoot]);
  check('project root: exits 0', runRoot.status === 0, lastLine(runRoot));
  console.log(runRoot.stdout.trim());
  const a = await inspect('project root', outRoot);

  console.log('\n== baked from another working directory, relative --out, default PixelFX root ==');
  const elsewhere = path.join(sandbox, 'elsewhere');
  await mkdir(elsewhere);
  const outElsewhere = path.join(elsewhere, 'from-elsewhere');
  const runElsewhere = run(script, ['--out', 'from-elsewhere'], { cwd: elsewhere });
  check('other directory: exits 0', runElsewhere.status === 0, lastLine(runElsewhere));
  const b = await inspect('other directory', outElsewhere);
  for (const name of NAMES) samePixels(`${name}: decodes to the same pixels from both directories`, a[name], b[name]);

  console.log('\n== baked with PIXELFX_ROOT set to another checkout ==');
  const outEnv = path.join(sandbox, 'from-env');
  const runEnv = run(script, ['--out=' + outEnv], { cwd: elsewhere, root: defaultRoot });
  check('PIXELFX_ROOT: exits 0', runEnv.status === 0, lastLine(runEnv));
  for (const name of NAMES) samePixels(`${name}: same pixels with PIXELFX_ROOT set`, a[name], await decode(path.join(outEnv, name)));

  console.log('\n== an ordinary preview directory is baked again ==');
  const runAgain = run(script, ['--out', outRoot]);
  const namesAgain = await readdir(outRoot).catch(() => null);
  check('baked again: exits 0 and the directory still holds exactly the five atlases', runAgain.status === 0 && listed(namesAgain), runAgain.status === 0 ? listedNames(namesAgain) : lastLine(runAgain));
  for (const name of NAMES) samePixels(`${name}: the same pixels after baking again`, a[name], await decode(path.join(outRoot, name)));

  console.log('\n== a PIXELFX_ROOT that is not a PixelFX checkout is refused ==');
  const empty = path.join(sandbox, 'empty');
  await mkdir(empty);
  const never = path.join(sandbox, 'never-written');
  for (const [label, root, ...words] of [
    ['a directory that does not exist', path.join(sandbox, 'no-such-checkout'), 'PIXELFX_ROOT', 'src/core/index.js'],
    ['a directory without src/core/index.js', empty, 'PIXELFX_ROOT', path.join(empty, 'src', 'core', 'index.js')],
    ['a file', script, 'PIXELFX_ROOT'],
  ]) {
    refuses(`PIXELFX_ROOT = ${label}`, run(script, ['--out', never], { root }), ...words);
    check(`PIXELFX_ROOT = ${label}: writes nothing`, !(await exists(never)));
  }

  console.log('\n== defaults, in a throwaway copy of the repository ==');
  const bare = await fakeRepo(sandbox, 'no-pixelfx', { pixelfx: false });
  refuses('no refs/pixelfx and no PIXELFX_ROOT', run(path.join(bare, TOOL)), 'PixelFX source not found', path.join(bare, 'refs', 'pixelfx', 'src', 'core', 'index.js'), 'PIXELFX_ROOT');
  const copy = await fakeRepo(sandbox, 'with-pixelfx');
  const runDefault = run(path.join(copy, TOOL), [], { cwd: elsewhere });
  check('no --out, no PIXELFX_ROOT: exits 0', runDefault.status === 0, lastLine(runDefault));
  const namesDefault = await readdir(path.join(copy, 'artifacts', 'pixelfx-preview')).catch(() => null);
  check('no --out: the five atlases land in artifacts/pixelfx-preview/ beside the tool', listed(namesDefault), listedNames(namesDefault));
  for (const name of NAMES) samePixels(`${name}: same pixels from the default output`, a[name], await decode(path.join(copy, 'artifacts', 'pixelfx-preview', name)));
  check('no --out: nothing lands in the working directory', !(await exists(path.join(elsewhere, 'artifacts'))));

  console.log('\n== an --out inside the game project is refused ==');
  const gameVfx = path.join(copy, 'splatblade_godot', 'assets', 'vfx');
  const linkToVfx = path.join(sandbox, 'link-to-vfx');
  await symlink(gameVfx, linkToVfx, 'dir');
  const tool = path.join(copy, TOOL);
  refuses('--out inside splatblade_godot/', run(tool, ['--out', gameVfx]), 'Refusing', 'splatblade_godot');
  refuses('--out reaching splatblade_godot/ through a symlink', run(tool, ['--out', linkToVfx]), 'Refusing');
  refuses('--out relative to a working directory inside splatblade_godot/', run(tool, ['--out', 'assets/vfx'], { cwd: path.join(copy, 'splatblade_godot') }), 'Refusing');
  check('the game directory is still empty after the refusals', (await readdir(gameVfx)).length === 0);

  console.log('\n== output entries that lead into the game project, in a throwaway copy of the repository ==');
  const linked = await fakeRepo(sandbox, 'linked');
  const game = path.join(linked, 'splatblade_godot', 'assets', 'vfx');
  // Use different freshly baked strips as link targets. The reference set may be incomplete.
  await copyFile(path.join(outRoot, NAMES[1]), path.join(game, NAMES[0]));
  await copyFile(path.join(outRoot, NAMES[2]), path.join(game, NAMES[3]));
  const outLinked = path.join(linked, 'outside');
  await mkdir(outLinked);
  await symlink(path.join(game, NAMES[0]), path.join(outLinked, NAMES[0]));
  await link(path.join(game, NAMES[3]), path.join(outLinked, NAMES[3]));
  const targets = [NAMES[0], NAMES[3]].map((name) => path.join(game, name));
  const linkedBefore = await Promise.all(targets.map(decode));
  check('linked entries: the files behind the links hold other pixels than the tool bakes', linkedBefore.every((strip, i) => strip && strip.sha !== a[NAMES[i]].sha), linkedBefore.map(sha).join(', '));
  const runLinked = run(path.join(linked, TOOL), ['--out', outLinked]);
  check('linked entries: exits 0', runLinked.status === 0, lastLine(runLinked));
  const linkedAfter = await Promise.all(targets.map(decode));
  check('a symlink in the output directory: the file it points to is unchanged', linkedAfter[0]?.sha === linkedBefore[0]?.sha, `${sha(linkedBefore[0])} -> ${sha(linkedAfter[0])}`);
  check('a hard link in the output directory: the file it is bound to is unchanged', linkedAfter[1]?.sha === linkedBefore[1]?.sha, `${sha(linkedBefore[1])} -> ${sha(linkedAfter[1])}`);
  const entries = await Promise.all(NAMES.map((name) => lstat(path.join(outLinked, name)).catch(() => null)));
  check('linked entries: the five outputs are plain files of their own', entries.every((s) => s?.isFile() && s.nlink === 1), entries.map((s) => (s ? (s.isSymbolicLink() ? 'symlink' : s.isFile() ? 'file, ' + s.nlink + ' link(s)' : 'neither') : 'missing')).join(' | '));
  for (const name of NAMES) samePixels(`linked entries: ${name} holds the baked atlas`, a[name], await decode(path.join(outLinked, name)));
  const namesLinked = await readdir(outLinked).catch(() => null);
  check('linked entries: no temporary file is left behind', listed(namesLinked), listedNames(namesLinked));
  const blocked = path.join(sandbox, 'blocked');
  await mkdir(path.join(blocked, NAMES[0]), { recursive: true });
  const runBlocked = run(script, ['--out', blocked]);
  const namesBlocked = await readdir(blocked).catch(() => null);
  check('an output entry that cannot be replaced: exits non-zero, names it, leaves no temporary file', runBlocked.status > 0 && runBlocked.stderr.includes(path.join(blocked, NAMES[0])) && namesBlocked?.join() === NAMES[0], namesBlocked?.join(' ') || 'directory missing');

  console.log('\n== arguments ==');
  refuses('--out without a directory', run(script, ['--out']), 'usage:');
  refuses('an unknown argument', run(script, ['--bogus']), 'unexpected argument --bogus');
  const help = run(script, ['--help']);
  check('--help prints the usage and exits 0', help.status === 0 && help.stdout.includes('PIXELFX_ROOT'));

  if (!inner) {
    // The reference copies in these repositories are the atlases baked above, so that the scenarios check this
    // test itself and not whether the tool still reproduces the reference art, which is for art to review only.
    console.log('\n== reference atlases missing or altered: this test is run in a throwaway copy of the repository ==');
    for (const absent of [[NAMES[0]], [NAMES[1], NAMES[2]]]) {
      const present = NAMES.filter((name) => !absent.includes(name));
      const partial = await fakeRepo(sandbox, 'partial', { reference: present, from: outRoot });
      const result = run(path.join(partial, TEST), [], { cwd: partial, inner: true });
      const lines = result.stdout.split('\n');
      const named = absent.every((name) => lines.some((line) => line.startsWith('FAIL ' + name + ': the reference copy exists')));
      const summary = `failures=${absent.length} review=0 missing=${absent.length}`;
      check(`missing ${absent.length} reference(s): exits non-zero and names each one`,
        result.status > 0 && named && lastLine(result).endsWith(summary), lastLine(result));
      check(`missing ${absent.length} reference(s): all remaining atlases are still compared`,
        present.every((name) => lines.some((line) => line.startsWith('same ') && line.split(/\s+/)[1] === name)));
    }
    const altered = await fakeRepo(sandbox, 'altered', { reference: NAMES, from: outRoot });
    await flipPixel(path.join(altered, 'splatblade_godot', 'assets', 'vfx', NAMES[4]));
    const runAltered = run(path.join(altered, TEST), [], { cwd: altered, inner: true });
    check(
      'an altered reference atlas: for art to review only, so the test still passes',
      runAltered.status === 0 && /^PIXELFX_BAKE checks=\d+ failures=0 review=1 missing=0$/m.test(runAltered.stdout) && /^DIFF\s+vfx_hit_impact\.png\s+7 frames\s+1 differing pixels/m.test(runAltered.stdout),
      lastLine(runAltered),
    );
  }

  console.log('\n== reference comparison: regenerated against splatblade_godot/assets/vfx, decoded RGBA ==');
  for (const [name, count] of STRIPS) {
    if (!reference[name]) {
      check(`${name}: the reference copy exists`, false, 'missing in ' + originals);
      continue;
    }
    if (!a[name]) continue; // nothing was generated: already a failure above
    const diff = differing(reference[name], a[name]);
    const same = diff === 0;
    review += !same;
    console.log(
      `${same ? 'same ' : 'DIFF '}  ${name}  ${count} frames  ${diff === -1 ? 'sizes differ' : diff + ' differing pixels'}` +
        (same && reference[name].sha === a[name].sha ? ', identical bytes' : '') +
        (same ? '' : '   <- flagged for art review'),
    );
  }
  const present = NAMES.filter((name) => reference[name]);
  const after = await Promise.all(present.map((name) => decode(path.join(originals, name))));
  check('the reference atlases are unchanged by the whole run', after.every((strip, i) => strip && strip.sha === reference[present[i]].sha));
  console.log(missing.length ? `missing from the reference copies: ${missing.join(' ')}` : review ? `${review} atlas(es) differ from the reference copies: for art to review, the originals stay as they are.` : 'no differences to review');

  if (failures && !inner) console.log('kept ' + sandbox);
  else await rm(sandbox, { recursive: true, force: true });
} catch (e) {
  failures++;
  console.log('FAIL the test itself could not finish: ' + (e.stack || e));
  if (inner) await rm(sandbox, { recursive: true, force: true });
  else console.log('kept ' + sandbox);
}
console.log(`\nPIXELFX_BAKE checks=${checks} failures=${failures} review=${review} missing=${missing.length}`);
process.exit(failures ? 1 : 0);
