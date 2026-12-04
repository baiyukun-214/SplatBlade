#!/usr/bin/env tsx
// Bake the 80m x 80m Borderland Wilderness & Frost Ancient Road (边境荒野与霜雪古道)
// into public/models/wilderness.dio using dual-density sampling.

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { BACKGROUND, PALETTE, SURFACE_SIZE } from '../src/palette';
import {
  WILDERNESS,
  WILDERNESS_LANDMARKS,
  WILDERNESS_OBSTACLES,
  buildWilderness,
} from '../src/authoring/wilderness';
import { WILDERNESS_BRAZIERS, wildernessFloorY } from '../src/authoring/wildernessLayout';
import { mulberry32 } from '../src/authoring/noise';
import { makeLighting, type Lamp, type Rgb3 } from '../src/authoring/lighting';
import { sampleSurface, type Sampled, type Shape, type Vec3 } from '../src/authoring/sdf';
import { encodeWorld, type SurfelData } from '../src/world/format';

const args = process.argv.slice(2);
const opt = (name: string, def: number): number => {
  const i = args.indexOf(`--${name}`);
  return i >= 0 && args[i + 1] ? Number(args[i + 1]) : def;
};

// Inner exploration spacing & outer border ridge spacing (both <= 255 / 512 = 0.498m)
const hInner = opt('h', 0.23);
const hOuter = opt('hOuter', 0.42);
const INNER_EXT = 38.8;

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const out = path.join(root, 'public/models/wilderness.dio');

/** Samples the outer terrain ring (> INNER_EXT) without creating a vertical cut seam. */
function sampleOuterRing(sh: Shape, min: Vec3, max: Vec3, h: number, skipHalf: number): Sampled {
  const p: number[] = [];
  const n: number[] = [];
  const occ: number[] = [];
  const mat: number[] = [];
  const B = 4;
  const bh = B * h;
  const e = h * 0.5;
  const gx = [0, 0, 0];
  const aoProbes = [4, 10];
  const grad = (x: number, y: number, z: number): number => {
    gx[0] = sh.dist(x + e, y, z) - sh.dist(x - e, y, z);
    gx[1] = sh.dist(x, y + e, z) - sh.dist(x, y - e, z);
    gx[2] = sh.dist(x, y, z + e) - sh.dist(x, y, z - e);
    return Math.sqrt(gx[0] * gx[0] + gx[1] * gx[1] + gx[2] * gx[2]) / (2 * e) || 1;
  };

  for (let bz = min[2]; bz < max[2]; bz += bh) {
    for (let by = min[1]; by < max[1]; by += bh) {
      for (let bx = min[0]; bx < max[0]; bx += bh) {
        if (Math.abs(bx + bh * 0.5) < skipHalf - bh && Math.abs(bz + bh * 0.5) < skipHalf - bh) continue;
        if (Math.abs(sh.dist(bx + bh / 2, by + bh / 2, bz + bh / 2)) > bh * 1.6) continue;
        for (let k = 0; k < B; k++) {
          for (let j = 0; j < B; j++) {
            for (let i = 0; i < B; i++) {
              let x = bx + (i + 0.5) * h;
              let y = by + (j + 0.5) * h;
              let z = bz + (k + 0.5) * h;
              if (Math.abs(x) < skipHalf && Math.abs(z) < skipHalf) continue;
              let d = sh.dist(x, y, z);
              if (Math.abs(d) > h * 1.2) continue;
              let gl = grad(x, y, z);
              if (Math.abs(d) / gl > h * 0.6) continue;
              for (let it = 0; it < 2; it++) {
                const s = d / (gl * gl) / (2 * e);
                x -= gx[0] * s;
                y -= gx[1] * s;
                z -= gx[2] * s;
                d = sh.dist(x, y, z);
                gl = grad(x, y, z);
              }
              if (Math.abs(x) < skipHalf - h * 0.5 && Math.abs(z) < skipHalf - h * 0.5) continue;
              const inv = 1 / (gl * 2 * e);
              const nx = gx[0] * inv;
              const ny = gx[1] * inv;
              const nz = gx[2] * inv;
              let o = 0;
              for (const s of aoProbes) {
                const dd = sh.dist(x + nx * s * h, y + ny * s * h, z + nz * s * h);
                o += Math.max(0, 1 - dd / (s * h));
              }
              p.push(x, y, z);
              n.push(nx, ny, nz);
              occ.push(Math.max(0, 1 - o / (0.733 * aoProbes.length)));
              mat.push(sh.mat(x, y, z));
            }
          }
        }
      }
    }
  }
  return {
    count: mat.length,
    position: new Float32Array(p),
    normal: new Float32Array(n),
    ao: new Float32Array(occ),
    mat: new Uint8Array(mat),
  };
}

const since = (t: number) => `${((Date.now() - t) / 1000).toFixed(1)} s`;
const started = Date.now();
const scene = buildWilderness(mulberry32(20261205));
const probes = { aoProbes: [5, 11] };

// 1. Sample 80m x 80m playable wilderness region
const inner = sampleSurface(
  scene.shape,
  [-INNER_EXT, -0.45, -INNER_EXT],
  [INNER_EXT, scene.top + 0.5, INNER_EXT],
  hInner,
  probes,
);
// 2. Sample outer border cliffs & forested ridges out to 46m
const outerExt = WILDERNESS.radius + 0.6;
const outer = sampleOuterRing(
  scene.shape,
  [-outerExt, -0.45, -outerExt],
  [outerExt, scene.top + 0.5, outerExt],
  hOuter,
  INNER_EXT - 0.35,
);

console.log(
  `sampled ${inner.count.toLocaleString('en-US')} inner wilderness surfels (h=${hInner.toFixed(3)}) + ${outer.count.toLocaleString('en-US')} outer ridge surfels (h=${hOuter.toFixed(3)}) in ${since(started)}`,
);

const count = inner.count + outer.count;
const position = new Float32Array(count * 3);
const normal = new Float32Array(count * 3);
const ao = new Float32Array(count);
const mat = new Uint8Array(count);
const spacing = new Float32Array(count);

const merge = (from: Sampled, offset: number, sp: number): void => {
  position.set(from.position, offset * 3);
  normal.set(from.normal, offset * 3);
  ao.set(from.ao, offset);
  mat.set(from.mat, offset);
  spacing.fill(sp, offset, offset + from.count);
};
merge(inner, 0, hInner);
merge(outer, inner.count, hOuter);

// Warm campfire/road braziers + cool frost crystal cave glow
const lamps: Lamp[] = [
  {
    pos: [WILDERNESS_LANDMARKS.campPos.x, 1.3, WILDERNESS_LANDMARKS.campPos.z],
    color: [1.0, 0.58, 0.2],
    power: 3.2,
  },
  {
    pos: [WILDERNESS_LANDMARKS.secretCavePos.x, 1.8, WILDERNESS_LANDMARKS.secretCavePos.z],
    color: [0.58, 0.78, 1.0],
    power: 2.0,
  },
  ...WILDERNESS_BRAZIERS.filter((b) => b.lit).map((b): Lamp => {
    const gy = wildernessFloorY(b.x, b.z);
    const isCave = b.z < -10;
    return {
      pos: [b.x, gy + 1.85, b.z],
      color: isCave ? [0.6, 0.8, 1.0] : [1.0, 0.74, 0.34],
      power: isCave ? 1.55 : 1.75,
    };
  }),
];

const lighting = makeLighting(scene.shape, lamps, PALETTE.slice(0, SURFACE_SIZE), { topY: scene.top + 0.5 });
const t1 = Date.now();
const normalOut = new Int8Array(count * 4);
const color = new Uint8Array(count * 4);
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
  color[i * 4 + 3] = Math.min(255, Math.round(spacing[i] * 512));
}
console.log(`lit wilderness in ${since(t1)}`);

const free = new Float32Array(scene.free.length * 10);
const freeRgba = new Uint8Array(scene.free.length * 4);
scene.free.forEach((f, i) => {
  const sway = f.kind === 2;
  const k = sway ? 0.78 : 1;
  const c = lighting.shade([f.rgb[0] * k, f.rgb[1] * k, f.rgb[2] * k], f.p[0], f.p[1], f.p[2], 0, 1, 0, { leaf: sway });
  free.set([...f.p, ...f.s, ...f.q], i * 10);
  freeRgba[i * 4] = Math.min(255, Math.round(c[0] * 255));
  freeRgba[i * 4 + 1] = Math.min(255, Math.round(c[1] * 255));
  freeRgba[i * 4 + 2] = Math.min(255, Math.round(c[2] * 255));
  freeRgba[i * 4 + 3] = f.kind | (Math.round(f.opacity * 63) << 2);
});

const surfels: SurfelData = { count, spacing: hInner, position, normal: normalOut, color };
const bytes = encodeWorld(surfels, free, freeRgba, {
  baked: true,
  palette: [...PALETTE],
  background: BACKGROUND,
  R: WILDERNESS.radius,
  top: scene.top,
  bottom: scene.bottom,
  playRadius: WILDERNESS.playRadius,
  obstacles: WILDERNESS_OBSTACLES.map((p) => ({ ...p })),
  lamps: lamps.map((l) => ({
    pos: [...l.pos] as [number, number, number],
    color: [...l.color] as [number, number, number],
    power: l.power,
  })),
});
fs.mkdirSync(path.dirname(out), { recursive: true });
fs.writeFileSync(out, bytes);
console.log(
  `wrote ${path.relative(root, out)}: ${count.toLocaleString('en-US')} surfels + ${scene.free.length} free splats, ${(bytes.byteLength / 1e6).toFixed(2)} MB, ${since(started)} total`,
);
