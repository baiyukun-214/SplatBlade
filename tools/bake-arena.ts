#!/usr/bin/env tsx
// Bake the arena: sample the SDF scene into surfels, bake the light into
// their colours, and write public/models/arena.dio.
//
//   npm run bake                 # full quality
//   npm run bake -- --h 0.1      # coarser surfels, for a faster look-dev pass
//
// The court (everything the fight is seen on) is sampled finely; the rock
// mass under the island, which only shows at the rim, at half the density.
// Each surfel remembers its own spacing, so they share one file and one mesh.
//
// The game never runs this: it loads the file. Re-bake when arena.ts or the
// palette changes (npm run dev / npm run build do it for you when they are
// newer than the file).

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { BACKGROUND, PALETTE, SURFACE_SIZE } from '../src/palette';
import { ARENA, PILLARS, buildArena, type ArenaScene } from '../src/authoring/arena';
import { mulberry32 } from '../src/authoring/noise';
import { makeLighting, type Rgb3 } from '../src/authoring/lighting';
import { sampleSurface, type Sampled } from '../src/authoring/sdf';
import { encodeWorld, type SurfelData } from '../src/world/format';

const args = process.argv.slice(2);
const opt = (name: string, def: number): number => {
  const i = args.indexOf(`--${name}`);
  return i >= 0 && args[i + 1] ? Number(args[i + 1]) : def;
};
const h = opt('h', 0.088);
const hUnder = h * 1.65;
/** Height where the fine court pass ends and the coarse underside pass begins. */
const SPLIT = -1.9;
const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const out = path.join(root, 'public/models/arena.dio');

const since = (t: number) => `${((Date.now() - t) / 1000).toFixed(1)} s`;
const started = Date.now();
const scene: ArenaScene = buildArena(mulberry32(20261203));
const ext = ARENA.radius + 5.5 * (ARENA.radius / 9);
// long occlusion probes: only real hollows (pillar feet, crevices) shade, not surface relief
const probes = { aoProbes: [5, 12] };
const court = sampleSurface(scene.shape, [-ext, SPLIT, -ext], [ext, scene.top + 0.6, ext], h, probes);
const under = sampleSurface(scene.shape, [-ext, scene.bottom, -ext], [ext, SPLIT, ext], hUnder, probes);
console.log(`sampled ${court.count.toLocaleString('en-US')} court surfels at h=${h.toFixed(3)} + ${under.count.toLocaleString('en-US')} underside at h=${hUnder.toFixed(3)} in ${since(started)}`);

// merge the two passes; each surfel carries its own spacing
const count = court.count + under.count;
const position = new Float32Array(count * 3), normal = new Float32Array(count * 3), ao = new Float32Array(count);
const mat = new Uint8Array(count), spacing = new Float32Array(count);
const merge = (from: Sampled, offset: number, h: number): void => {
  position.set(from.position, offset * 3);
  normal.set(from.normal, offset * 3);
  ao.set(from.ao, offset);
  mat.set(from.mat, offset);
  spacing.fill(h, offset, offset + from.count);
};
merge(court, 0, h);
merge(under, court.count, hUnder);

const lighting = makeLighting(scene.shape, [], PALETTE.slice(0, SURFACE_SIZE), { topY: scene.top + 0.5 });
const t1 = Date.now();
const normalOut = new Int8Array(count * 4);
const color = new Uint8Array(count * 4);
for (let i = 0; i < count; i++) {
  const x = position[i * 3], y = position[i * 3 + 1], z = position[i * 3 + 2];
  const nx = normal[i * 3], ny = normal[i * 3 + 1], nz = normal[i * 3 + 2];
  const painted = scene.paint(mat[i], x, y, z, [nx, ny, nz]);
  // emissive surfaces keep their paint; everything else gets sun, sky and shadow
  const c: Rgb3 = painted.emissive ? painted.c : lighting.shade(painted.c, x, y, z, nx, ny, nz, { ao: ao[i], leaf: painted.leaf });
  normalOut[i * 4] = Math.round(nx * 127);
  normalOut[i * 4 + 1] = Math.round(ny * 127);
  normalOut[i * 4 + 2] = Math.round(nz * 127);
  normalOut[i * 4 + 3] = painted.emissive ? 1 : 0;
  color[i * 4] = Math.min(255, Math.max(0, Math.round(c[0] * 255)));
  color[i * 4 + 1] = Math.min(255, Math.max(0, Math.round(c[1] * 255)));
  color[i * 4 + 2] = Math.min(255, Math.max(0, Math.round(c[2] * 255)));
  color[i * 4 + 3] = Math.round(spacing[i] * 512);
}
console.log(`lit them in ${since(t1)}`);

// free splats are lit as if they faced up, and grass lets light through
const free = new Float32Array(scene.free.length * 10), freeRgba = new Uint8Array(scene.free.length * 4);
scene.free.forEach((f, i) => {
  const sway = f.kind === 2, k = sway ? 0.78 : 1; // blades sit in each other's shade
  const c = lighting.shade([f.rgb[0] * k, f.rgb[1] * k, f.rgb[2] * k], f.p[0], f.p[1], f.p[2], 0, 1, 0, { leaf: sway });
  free.set([...f.p, ...f.s, ...f.q], i * 10);
  freeRgba[i * 4] = Math.min(255, Math.round(c[0] * 255));
  freeRgba[i * 4 + 1] = Math.min(255, Math.round(c[1] * 255));
  freeRgba[i * 4 + 2] = Math.min(255, Math.round(c[2] * 255));
  freeRgba[i * 4 + 3] = f.kind | (Math.round(f.opacity * 63) << 2);
});

const surfels: SurfelData = { count, spacing: h, position, normal: normalOut, color };
const bytes = encodeWorld(surfels, free, freeRgba, {
  baked: true,
  palette: [...PALETTE],
  background: BACKGROUND,
  R: ARENA.radius,
  top: scene.top,
  bottom: scene.bottom,
  playRadius: ARENA.playRadius,
  obstacles: PILLARS.map((p) => ({ ...p })),
  lamps: [],
});
fs.mkdirSync(path.dirname(out), { recursive: true });
fs.writeFileSync(out, bytes);
console.log(`wrote ${path.relative(root, out)}: ${count.toLocaleString('en-US')} surfels + ${scene.free.length} free splats, ${(bytes.byteLength / 1e6).toFixed(2)} MB, ${since(started)} total`);
