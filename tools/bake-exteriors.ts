#!/usr/bin/env tsx
// Bake all 3 large-scale exterior diorama maps (Red Forge, Frost Lake, Astral Rift)
// into public/models/exteriors/<id>.dio + manifest.json.
//
// Usage:
//   node --import ./node_modules/tsx/dist/esm/index.mjs tools/bake-exteriors.ts

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { BACKGROUND, PALETTE, SURFACE_SIZE } from '../src/palette';
import { EXTERIOR_SPECS, type ExteriorId, type ExteriorSpec } from '../src/authoring/exteriors';
import { mulberry32 } from '../src/authoring/noise';
import { makeLighting, type Rgb3 } from '../src/authoring/lighting';
import { sampleSurface } from '../src/authoring/sdf';
import { encodeWorld, type SurfelData } from '../src/world/format';

const ALL_IDS: ExteriorId[] = ['red_forge', 'frost_lake', 'ashen_coast', 'astral_rift'];

const args = process.argv.slice(2);
const onlyIdx = args.indexOf('--only');
const onlyId = onlyIdx >= 0 ? (args[onlyIdx + 1] as ExteriorId | undefined) : undefined;
const hIdx = args.indexOf('--h');
const spacing = hIdx >= 0 && args[hIdx + 1] ? Number(args[hIdx + 1]) : 0.19;

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const outDir = path.join(root, 'public/models/exteriors');
fs.mkdirSync(outDir, { recursive: true });

function bakeExterior(spec: ExteriorSpec, h: number): { file: string; surfels: number; sizeMb: string } {
  const started = Date.now();
  const scene = spec.build(mulberry32(20261207));
  const ext = spec.halfExtent + 0.8;

  const sampled = sampleSurface(
    scene.shape,
    [-ext, scene.bottom, -ext],
    [ext, scene.top, ext],
    h,
    { aoProbes: [4, 9] },
  );

  const lamps = spec.lamps.map((l) => ({
    pos: [...l.pos] as [number, number, number],
    color: [...l.color] as [number, number, number],
    power: l.power,
  }));

  const lighting = makeLighting(scene.shape, lamps, PALETTE.slice(0, SURFACE_SIZE), {
    topY: scene.top,
  });

  const { count, position, normal, ao, mat } = sampled;
  const normalOut = new Int8Array(count * 4);
  const color = new Uint8Array(count * 4);
  const spacingByte = Math.min(255, Math.round(h * 512));

  for (let i = 0; i < count; i++) {
    const x = position[i * 3];
    const y = position[i * 3 + 1];
    const z = position[i * 3 + 2];
    const nx = normal[i * 3];
    const ny = normal[i * 3 + 1];
    const nz = normal[i * 3 + 2];
    const painted = scene.paint(mat[i], x, y, z, [nx, ny, nz]);
    const c: Rgb3 = painted.emissive
      ? painted.c
      : lighting.shade(painted.c, x, y, z, nx, ny, nz, { ao: ao[i], leaf: painted.leaf });

    normalOut[i * 4] = Math.round(nx * 127);
    normalOut[i * 4 + 1] = Math.round(ny * 127);
    normalOut[i * 4 + 2] = Math.round(nz * 127);
    normalOut[i * 4 + 3] = painted.emissive ? 1 : 0;

    color[i * 4] = Math.min(255, Math.max(0, Math.round(c[0] * 255)));
    color[i * 4 + 1] = Math.min(255, Math.max(0, Math.round(c[1] * 255)));
    color[i * 4 + 2] = Math.min(255, Math.max(0, Math.round(c[2] * 255)));
    color[i * 4 + 3] = spacingByte;
  }

  const surfels: SurfelData = { count, spacing: h, position, normal: normalOut, color };
  const bytes = encodeWorld(surfels, new Float32Array(0), new Uint8Array(0), {
    baked: true,
    palette: [...PALETTE],
    background: BACKGROUND,
    R: spec.halfExtent,
    top: scene.top,
    bottom: scene.bottom,
    playRadius: spec.playRadius,
    obstacles: spec.obstacles.map((o) => ({ ...o })),
    lamps,
  });

  const outFile = path.join(outDir, `${spec.id}.dio`);
  fs.writeFileSync(outFile, bytes);
  const elapsed = ((Date.now() - started) / 1000).toFixed(1);
  const sizeMb = (bytes.byteLength / 1e6).toFixed(2);
  console.log(`✔ ${spec.id} (${spec.name}): ${count.toLocaleString('en-US')} surfels, ${sizeMb} MB, ${elapsed}s`);
  return { file: `/models/exteriors/${spec.id}.dio`, surfels: count, sizeMb };
}

const ids: ExteriorId[] = onlyId ? [onlyId] : ALL_IDS;
const manifest: Record<string, unknown> = { version: '1.0.0', spacing, maps: {} };

for (const id of ids) {
  const spec = EXTERIOR_SPECS[id];
  if (!spec) {
    console.error(`Unknown exterior id: ${id}`);
    process.exit(1);
  }
  const baked = bakeExterior(spec, spacing);
  (manifest.maps as Record<string, unknown>)[id] = {
    id: spec.id,
    name: spec.name,
    regionId: spec.regionId,
    subtitle: spec.subtitle,
    modelUrl: baked.file,
    halfExtent: spec.halfExtent,
    playRadius: spec.playRadius,
    spawnPos: spec.spawnPos,
    terrainTags: spec.terrainTags,
    landmarks: spec.landmarks,
  };
}

const manifestPath = path.join(outDir, 'manifest.json');
fs.writeFileSync(manifestPath, JSON.stringify(manifest, null, 2) + '\n');
console.log(`✔ wrote ${path.relative(root, manifestPath)}`);
