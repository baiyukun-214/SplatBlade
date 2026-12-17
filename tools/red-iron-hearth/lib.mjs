// Shared plumbing for the Red Iron hearth sample: where things live, how PixelFX is found and how files are
// written. The PixelFX lookup and the write follow tools/bake-godot-pixelfx.mjs (accepted, left as it is).
import { spawnSync } from 'node:child_process';
import { randomBytes } from 'node:crypto';
import { open, realpath, rename, rm, stat } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

export const repoRoot = path.resolve(fileURLToPath(new URL('../..', import.meta.url)));
export const defaultOut = path.join(repoRoot, 'artifacts', 'red-iron-hearth');
export const gameProject = path.join(repoRoot, 'splatblade_godot');
export const isFile = (file) => stat(file).then((s) => s.isFile(), () => false);
export const isInside = (parent, child) => child === parent || child.startsWith(parent + path.sep);

export function fail(message) {
  console.error(message);
  process.exit(1);
}

// The sample is made with Node 22 and sharp, like the rest of the project's JS tools.
export function requireNode22() {
  if (Number(process.versions.node.split('.')[0]) < 22) fail('This script needs Node 22 or newer; this is ' + process.version + '.');
}

// --<name> <value> (also --<name>=<value>) for the names given, and --help; anything else is a mistake worth
// saying so.
export function parseArgs(argv, usage, names = ['out']) {
  if (argv.includes('--help') || argv.includes('-h')) {
    console.log(usage);
    process.exit(0);
  }
  const values = {};
  for (let i = 0; i < argv.length; i++) {
    const arg = argv[i], eq = arg.indexOf('='), name = arg.startsWith('--') ? arg.slice(2, eq < 0 ? undefined : eq) : '';
    if (!names.includes(name)) fail('unexpected argument ' + arg + '\n' + usage);
    const value = eq < 0 ? argv[++i] : arg.slice(eq + 1);
    if (!value || value.startsWith('--')) fail('--' + name + ' needs a value\n' + usage);
    values[name] = value;
  }
  return values;
}

// The output directory as a real path, never inside the game project: the atlases are a sample to look at.
export async function resolveOutDir(out) {
  const dir = await realPath(out ? path.resolve(out) : defaultOut);
  const game = await realPath(gameProject);
  if (isInside(game, dir)) fail('Refusing to write into the game project (' + dir + '). The hearth sample is an offline preview; choose another --out directory.');
  return dir;
}

async function realPath(pathname) {
  try {
    return await realpath(pathname);
  } catch (e) {
    if (e.code !== 'ENOENT') throw e;
    return path.join(await realPath(path.dirname(pathname)), path.basename(pathname));
  }
}

// PixelFX is not vendored: $PIXELFX_ROOT, or refs/pixelfx beside the repository root.
export async function loadPixelfx() {
  const root = process.env.PIXELFX_ROOT || path.join(repoRoot, 'refs', 'pixelfx');
  const entry = path.join(root, 'src', 'fx', 'fire', '_lib.js');
  if (!(await isFile(entry))) {
    const fix = process.env.PIXELFX_ROOT
      ? 'Set PIXELFX_ROOT to the root directory of a PixelFX checkout, or unset it to use ' + path.join(repoRoot, 'refs', 'pixelfx') + '.'
      : 'Clone PixelFX there (git clone https://github.com/patch-gg/pixelfx.git ' + root + '), or set PIXELFX_ROOT to the root of another checkout.';
    fail('PixelFX source not found: ' + entry + ' does not exist.\n' + fix);
  }
  const real = await realpath(root);
  const load = (file) => import(pathToFileURL(path.join(real, 'src', file)).href);
  const [core, fire] = await Promise.all([load('core/index.js'), load('fx/fire/_lib.js')]);
  const pkg = JSON.parse(await (await import('node:fs/promises')).readFile(path.join(real, 'package.json'), 'utf8').catch(() => '{"version":"?"}'));
  const commit = spawnSync('git', ['-C', real, 'rev-parse', '--short', 'HEAD'], { encoding: 'utf8' });
  return { root: real, core, fire, version: pkg.version, commit: commit.status === 0 ? commit.stdout.trim() : '?' };
}

// Land a file at `file` without ever writing through what is there: produce(temp) writes a fresh file beside it
// (or fails), and that file is renamed over the entry.
export async function replaceFile(file, produce) {
  const temp = path.join(path.dirname(file), '.' + path.basename(file) + '.' + randomBytes(6).toString('hex') + '.tmp');
  try {
    await produce(temp);
    await rename(temp, file);
  } catch (e) {
    await rm(temp, { force: true });
    throw e;
  }
}

export const writeFileSafe = (file, data) =>
  replaceFile(file, async (temp) => {
    const handle = await open(temp, 'wx');
    try {
      await handle.writeFile(data);
    } finally {
      await handle.close();
    }
  });
export const writeJson = (file, value) => writeFileSafe(file, JSON.stringify(value, null, 2) + '\n');
