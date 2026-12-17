// Paths and guards for the forge props tools. The Node check, argument parsing and safe writes are reused,
// read-only, from the accepted hearth sample; the output guards are this batch's own.
import path from 'node:path';
import { lstat, realpath } from 'node:fs/promises';
import * as hearth from '../red-iron-hearth/lib.mjs';

export const { repoRoot, gameProject, isFile, isInside, fail, requireNode22, parseArgs, replaceFile, writeFileSafe, writeJson } = hearth;

export const artifactsRoot = path.join(repoRoot, 'artifacts');
export const propsOut = path.join(artifactsRoot, 'red-iron-forge-props');
export const previewSheet = path.join(repoRoot, 'docs', 'visuals', 'red-iron-forge-props.png');
export const visualsDir = path.join(repoRoot, 'docs', 'visuals');
// Directories of the earlier batches: nothing here may write into them or across them.
const takenDirs = [hearth.defaultOut, path.join(artifactsRoot, 'red-iron-plumes')];

// The real path of a file or directory that may not exist yet: walk up to the first existing ancestor.
async function realPathOf(target) {
  let current = path.resolve(target), tail = [];
  for (;;) {
    try {
      return path.join(await realpath(current), ...tail);
    } catch (e) {
      if (e.code !== 'ENOENT') throw e;
      const parent = path.dirname(current);
      if (parent === current) return path.resolve(target);
      tail.unshift(path.basename(current));
      current = parent;
    }
  }
}

// Where the GLBs (and other scratch output) go: artifacts/red-iron-forge-props/ by default. Inside the
// repository that is only allowed under artifacts/, never in the game project or in the earlier samples' directories.
export async function resolvePropsDir(out) {
  const dir = await realPathOf(path.resolve(out ?? propsOut));
  if (isInside(await realPathOf(gameProject), dir)) fail('Refusing to write into the game project (' + dir + '). The props are not to be wired in by this tool.');
  for (const taken of takenDirs) {
    const real = await realPathOf(taken);
    if (isInside(real, dir) || isInside(dir, real)) fail('Refusing to write into ' + real + (dir === real ? '' : ' or across it') + '; the props have their own directory.');
  }
  if (isInside(await realPathOf(repoRoot), dir) && !isInside(await realPathOf(artifactsRoot), dir)) fail('Refusing to write into ' + dir + ': inside the repository, output goes under artifacts/ only.');
  if (isInside(dir, await realPathOf(artifactsRoot))) fail('Refusing to write into ' + dir + ': it contains artifacts/.');
  return dir;
}

// A single output file (the preview sheet): its parent passes resolvePropsDir unless it is the default docs/visuals
// sheet, and it must not be a symbolic link.
export async function resolvePropsFile(file, { defaultFile = null, allowedDir = null } = {}) {
  const target = path.resolve(file ?? defaultFile);
  const parent = await realPathOf(path.dirname(target));
  const inRepo = isInside(await realPathOf(repoRoot), parent);
  const inArtifacts = isInside(await realPathOf(artifactsRoot), parent);
  // Inside the repository the sheet goes to docs/visuals/ (or to artifacts/, which resolvePropsDir then vets);
  // a directory outside the repository, such as a temporary one, is left to the caller.
  if (inRepo && !isInside(await realPathOf(allowedDir), parent) && !inArtifacts) {
    fail('Refusing to write ' + target + ': inside the repository, output goes under ' + path.relative(repoRoot, allowedDir ?? artifactsRoot) + ' or artifacts/ only.');
  }
  if (inArtifacts) await resolvePropsDir(parent);
  if (isInside(await realPathOf(gameProject), await realPathOf(target))) fail('Refusing to write into the game project (' + target + ').');
  try {
    const info = await lstat(target);
    if (info.isSymbolicLink()) fail('Refusing symbolic link as output: ' + target);
    if (!info.isFile()) fail('Refusing to replace a directory: ' + target);
  } catch (e) {
    if (e.code !== 'ENOENT') throw e;
  }
  return target;
}
