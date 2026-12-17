// Texture atlases for the props. A prop declares patches by their size in metres and a paint function evaluated at
// every texel in metre coordinates (u to the right, v upwards); the patches are packed on shelves, painted into one
// base-colour atlas and one metallic-roughness atlas (G roughness, B metallic). Every texel outside the patches
// takes the values of the nearest patch texel, so that filtering and mipmaps never pull in black: seen from far
// away, where the deepest mip levels average a patch with its surroundings, roughness stays rough and colour
// stays in the patch's family.
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const sharp = require('sharp');

export const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
export const lerp = (a, b, t) => a + (b - a) * t;
export const smooth = (a, b, x) => {
  const t = clamp((x - a) / (b - a));
  return t * t * (3 - 2 * t);
};
export const hex = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
export const mix = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
export const shade = (c, k) => [c[0] * k, c[1] * k, c[2] * k];
// A ramp through stops [[t, colour], ...] in sRGB.
export function ramp(stops, t) {
  if (t <= stops[0][0]) return stops[0][1];
  for (let i = 1; i < stops.length; i++)
    if (t <= stops[i][0]) return mix(stops[i - 1][1], stops[i][1], (t - stops[i - 1][0]) / (stops[i][0] - stops[i - 1][0]));
  return stops[stops.length - 1][1];
}
// Distance from a point to a segment and the signed side of it.
export function segmentDistance(px, py, ax, ay, bx, by) {
  const dx = bx - ax, dy = by - ay;
  const t = clamp(((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy || 1));
  return Math.hypot(px - ax - dx * t, py - ay - dy * t);
}

export function hash(i, j, seed = 0) {
  let h = Math.imul(i | 0, 0x27d4eb2d) ^ Math.imul(j | 0, 0x165667b1) ^ Math.imul(seed + 1, 0x9e3779b1);
  h = Math.imul(h ^ (h >>> 15), 0x85ebca6b);
  h = Math.imul(h ^ (h >>> 13), 0xc2b2ae35);
  return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
}
// Value noise in [0, 1]. With periodX the lattice wraps along x after that many whole cells, so a texture that runs
// around a ring joins up.
export function noise(x, y, seed = 0, periodX = 0) {
  let ix = Math.floor(x);
  const iy = Math.floor(y);
  const fx = x - ix, fy = y - iy;
  const sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy);
  const wrap = (i) => (periodX > 0 ? ((i % periodX) + periodX) % periodX : i);
  const a = hash(wrap(ix), iy, seed), b = hash(wrap(ix + 1), iy, seed), c = hash(wrap(ix), iy + 1, seed), d = hash(wrap(ix + 1), iy + 1, seed);
  return lerp(lerp(a, b, sx), lerp(c, d, sx), sy);
}
export function fbm(x, y, seed = 0, octaves = 3, periodX = 0) {
  let sum = 0, amp = 0.5, norm = 0;
  for (let o = 0; o < octaves; o++) {
    sum += amp * noise(x, y, seed + o * 101, periodX << o);
    norm += amp;
    x *= 2;
    y *= 2;
    amp *= 0.5;
  }
  return sum / norm;
}
// A smooth bowl used for chips and dents: 1 at the centre, 0 at radius r.
export const bowl = (d, r) => (d >= r ? 0 : Math.pow(1 - (d * d) / (r * r), 1.4));

export function makeAtlas({ width, patches, gap = 2, margin = 2, density: defaultDensity = 256 }) {
  // gap: texels between patches on a shelf; margin: texels left free at the edges of the atlas
  const items = patches.map((patch) => {
    const density = patch.density ?? defaultDensity;
    const w = Math.max(1, Math.round(patch.w * density)), h = Math.max(1, Math.round(patch.h * density));
    return { patch, density, w, h };
  });
  // shelves, tallest first
  items.sort((a, b) => b.h - a.h || b.w - a.w || a.patch.name.localeCompare(b.patch.name));
  let x = margin, y = margin, shelfHeight = 0;
  const rects = {};
  for (const item of items) {
    if (x + item.w > width - margin && x > margin) {
      y += shelfHeight + gap;
      x = margin;
      shelfHeight = 0;
    }
    if (item.w > width - 2 * margin) throw new Error('patch ' + item.patch.name + ' (' + item.w + ' px) is wider than the atlas');
    rects[item.patch.name] = { x, y, w: item.w, h: item.h, density: item.density };
    x += item.w + gap;
    shelfHeight = Math.max(shelfHeight, item.h);
  }
  let height = 64;
  while (height < y + shelfHeight + margin) height *= 2;
  const size = width * height;
  const base = new Uint8Array(size * 3), mr = new Uint8Array(size * 3);
  const filled = new Uint8Array(size);
  const out = { r: 0, g: 0, b: 0, rough: 0.8, metal: 0 };
  for (const item of items) {
    const rect = rects[item.patch.name];
    for (let py = 0; py < item.h; py++)
      for (let px = 0; px < item.w; px++) {
        out.rough = item.patch.roughness ?? 0.8;
        out.metal = item.patch.metallic ?? 0;
        item.patch.paint((px + 0.5) / item.density, (item.h - 1 - py + 0.5) / item.density, out);
        const at = ((rect.y + py) * width + rect.x + px) * 3;
        base[at] = Math.round(clamp(out.r, 0, 255));
        base[at + 1] = Math.round(clamp(out.g, 0, 255));
        base[at + 2] = Math.round(clamp(out.b, 0, 255));
        mr[at] = 255;
        mr[at + 1] = Math.round(clamp(out.rough, 0, 1) * 255);
        mr[at + 2] = Math.round(clamp(out.metal, 0, 1) * 255);
        filled[(rect.y + py) * width + rect.x + px] = 1;
      }
  }
  // every texel outside the patches takes the values of the nearest patch texel: a flood outward from all the
  // patches at once, in order of distance
  const queue = new Int32Array(size);
  let head = 0, tail = 0;
  for (let i = 0; i < size; i++) if (filled[i]) queue[tail++] = i;
  while (head < tail) {
    const i = queue[head++], px = i % width, py = (i / width) | 0;
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const x = px + dx, y = py + dy;
      if (x < 0 || x >= width || y < 0 || y >= height) continue;
      const j = y * width + x;
      if (filled[j]) continue;
      filled[j] = 1;
      for (let c = 0; c < 3; c++) (base[j * 3 + c] = base[i * 3 + c]), (mr[j * 3 + c] = mr[i * 3 + c]);
      queue[tail++] = j;
    }
  }
  const used = items.reduce((s, item) => s + item.w * item.h, 0);
  return {
    width,
    height,
    rects,
    base,
    mr,
    used,
    fill: used / size,
    // Texture coordinate of a point of a patch, in metres inside the patch, as the GLB stores it: glTF's origin
    // is the top-left corner of the image with v downwards, so the top row of a patch is its highest v.
    uv(name, u, v) {
      const r = rects[name], patch = items.find((item) => item.patch.name === name).patch;
      const px = r.x + clamp(u / patch.w) * r.w, py = r.y + (1 - clamp(v / patch.h)) * r.h;
      return [px / width, py / height];
    },
    async png() {
      const encode = (data, channels) =>
        sharp(Buffer.from(data), { raw: { width, height, channels } })
          .png({ compressionLevel: 9 })
          .toBuffer();
      return { baseColor: await encode(base, 3), metallicRoughness: await encode(mr, 3) };
    },
  };
}
