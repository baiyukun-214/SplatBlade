// Shared plumbing for the chimney smoke and the grate steam. Reuses the hearth sample's lib.mjs read-only
// (Node 22 check, arguments, PixelFX lookup, temp-file-then-rename writes) and adds the rules this batch needs
// on top: its output never lands in the game project or in the hearth sample's directory, by default or by
// accident, and never through a link.
import path from 'node:path';
import { lstat, realpath } from 'node:fs/promises';
import * as hearth from '../red-iron-hearth/lib.mjs';

export const { repoRoot, gameProject, isFile, isInside, fail, requireNode22, parseArgs, loadPixelfx, replaceFile, writeFileSafe, writeJson } = hearth;

export const plumesOut = path.join(repoRoot, 'artifacts', 'red-iron-plumes');
export const previewVideo = path.join(repoRoot, 'docs', 'visuals', 'red-iron-plumes-preview.mp4');

// The path with every link that exists resolved; the rest of a new path is kept as written. Reads only.
async function realPathOf(file) {
  try {
    return await realpath(file);
  } catch (e) {
    if (e.code !== 'ENOENT') throw e;
    return path.join(await realPathOf(path.dirname(file)), path.basename(file));
  }
}

// The directory this batch writes to, as a real path: `out` when given, else artifacts/red-iron-plumes/. The
// path is always passed on explicitly, because the shared resolver would fall back to the hearth's directory;
// the game project is refused, and so is any directory that overlaps the hearth's (inside it, or containing it).
export async function resolvePlumesDir(out) {
  const dir = await realPathOf(path.resolve(out ?? plumesOut));
  if (isInside(await realPathOf(gameProject), dir)) fail('Refusing to write into the game project (' + dir + '). The smoke and steam sample is an offline preview; choose another --out directory.');
  const taken = await realPathOf(hearth.defaultOut);
  if (isInside(taken, dir) || isInside(dir, taken)) fail('Refusing to write into the hearth sample directory (' + taken + '); the smoke and steam sample has its own directory.');
  return dir;
}

// A file inside this batch's directories: the parent resolved like an output directory, a symbolic link in place
// of the file refused (writing through it would overwrite whatever it points at).
export async function resolvePlumesFile(file) {
  const target = path.join(await resolvePlumesDir(path.dirname(file)), path.basename(file));
  try {
    if ((await lstat(target)).isSymbolicLink()) fail('Refusing symbolic link as output: ' + target);
  } catch (e) {
    if (e.code !== 'ENOENT') throw e;
  }
  return target;
}
