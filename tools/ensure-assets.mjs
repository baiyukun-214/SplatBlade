#!/usr/bin/env node
// Re-bakes generated assets that are missing or older than their sources.
// `npm run dev` and `npm run build` run this first, so a fresh checkout always
// has an arena and a changed arena.ts always reaches the screen.
//
//   node tools/ensure-assets.mjs            # bake only what is stale
//   node tools/ensure-assets.mjs --force    # bake everything

import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');

const ASSETS = [
  {
    out: 'public/models/arena.dio',
    script: 'tools/bake-arena.ts',
    sources: [
      'tools/bake-arena.ts',
      'src/authoring/arena.ts',
      'src/authoring/sdf.ts',
      'src/authoring/noise.ts',
      'src/authoring/lighting.ts',
      'src/palette.ts',
      'src/world/format.ts',
    ],
  },
  {
    out: 'public/models/kingdom.dio',
    script: 'tools/bake-kingdom.ts',
    sources: [
      'tools/bake-kingdom.ts',
      'src/authoring/kingdom.ts',
      'src/authoring/kingdomLayout.ts',
      'src/authoring/sdf.ts',
      'src/authoring/noise.ts',
      'src/authoring/lighting.ts',
      'src/palette.ts',
      'src/world/format.ts',
    ],
  },
];

const force = process.argv.includes('--force');
const newest = (files) => Math.max(...files.map((file) => fs.statSync(path.join(root, file)).mtimeMs));

for (const asset of ASSETS) {
  const out = path.join(root, asset.out);
  const stale = force || !fs.existsSync(out) || fs.statSync(out).mtimeMs < newest(asset.sources);
  if (!stale) {
    console.log(`up to date: ${asset.out}`);
    continue;
  }
  console.log(`baking ${asset.out} (about a minute) ...`);
  const tsx = path.join(root, 'node_modules/tsx/dist/cli.mjs');
  const result = spawnSync(process.execPath, [tsx, asset.script], { cwd: root, stdio: 'inherit' });
  if (result.status !== 0) {
    console.error(`could not bake ${asset.out}`);
    process.exit(result.status ?? 1);
  }
}
