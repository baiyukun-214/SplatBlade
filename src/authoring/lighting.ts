// Baked lighting for static worlds.
//
// The arena never moves, so its light is worked out once, at bake time, for
// every surfel, and the surfel stores its final palette colour. That makes it
// affordable to do what a per-frame shader cannot:
//
//   - sun shadows: march from the surfel towards the sun through the scene's
//     signed distance field; a soft shadow from how close the ray passes
//   - ambient occlusion measured by the sampler
//   - colour ramps: the lit colour is matched to the palette in OKLab with a
//     penalty for leaving the surface's own hue, so a shaded grey becomes a
//     cooler grey, never a brown that happens to be close. Shadows lean cool
//     and lit sides warm, the way a pixel artist shifts hues.

import { hexToRgb, type Rgb } from '../palette';
import type { Shape } from './sdf';

/** Same direction as the key light in the per-frame shader (render/SplatShade.ts). */
export const SUN: Vec3 = (() => {
  const v = [0.45, 0.8, 0.4];
  const l = Math.hypot(...v);
  return [v[0] / l, v[1] / l, v[2] / l];
})();
export const LIGHT = { ambLow: 0.5, ambHigh: 0.66, sun: 0.72, lamp: 1.0 };

type Vec3 = [number, number, number];
export type Rgb3 = Rgb;

export interface Lamp { pos: Vec3; color: Rgb3; power: number }

// ---- colour ------------------------------------------------------------------
const toLin = (c: number) => (c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4);
export function oklab([r, g, b]: Rgb3): Rgb3 {
  r = toLin(Math.max(0, r)); g = toLin(Math.max(0, g)); b = toLin(Math.max(0, b));
  const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
  const m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
  const s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  return [0.2104542553 * l + 0.793617785 * m - 0.0040720468 * s, 1.9779984951 * l - 2.428592205 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.8086757662 * s];
}
const smooth = (a: number, b: number, x: number) => { const t = Math.max(0, Math.min(1, (x - a) / (b - a))); return t * t * (3 - 2 * t); };
/** Hue as a direction in the a/b plane, shrunk towards 0 for greys. */
const hueDir = (lab: Rgb3): [number, number] => { const c = Math.hypot(lab[1], lab[2]), k = 1 / (c + 0.035); return [lab[1] * k, lab[2] * k]; };

/**
 * Colour ramps over a palette: the first entry is the background and is never
 * picked. `pick(target, base, pull)` maps a wanted lit colour onto the palette
 * while keeping the base colour's own hue.
 */
export function makeRamps(palette: readonly string[], { huePenalty = 0.12 } = {}) {
  const cols = palette.slice(1).map(hexToRgb), labs = cols.map((c) => oklab(c)), dirs = labs.map(hueDir);
  return function pick(target: Rgb3, base: Rgb3, pull = 0): Rgb3 {
    // the hue only binds a colourful surface, and binds less in deep shadow:
    // grey and white shade into whatever cool grey fits, darks may go navy
    const t = oklab(target), bl = oklab(base), hb = hueDir(bl);
    const sat = smooth(0.025, 0.07, Math.hypot(bl[1], bl[2])), lit = smooth(0.06, 0.3, t[0]);
    const pen = huePenalty * (1 - pull) * sat * lit;
    let best = 0, bd = Infinity;
    for (let i = 0; i < labs.length; i++) {
      const L = labs[i], dl = t[0] - L[0], da = t[1] - L[1], db = t[2] - L[2];
      const hx = dirs[i][0] - hb[0], hy = dirs[i][1] - hb[1];
      const c2 = L[1] * L[1] + L[2] * L[2]; // a grey surface stays out of strong colours
      const d = 1.4 * dl * dl + da * da + db * db + pen * (hx * hx + hy * hy) + 8 * (1 - sat) * c2;
      if (d < bd) { bd = d; best = i; }
    }
    return cols[best];
  };
}

// ---- light ---------------------------------------------------------------------
export interface ShadeOptions { ao?: number; leaf?: boolean }

export interface LightingOptions {
  /** Nothing is above this height, so a sun ray that gets there is unobstructed. */
  topY?: number;
}

export function makeLighting(sh: Shape, lights: readonly Lamp[], palette: readonly string[], { topY = Infinity }: LightingOptions = {}) {
  const pick = makeRamps(palette);

  // soft shadow: 1 = in full sun, 0 = fully shadowed
  function sunVis(x: number, y: number, z: number, nx: number, ny: number, nz: number, maxT = 40): number {
    let t = 0.08, vis = 1;
    const ox = x + nx * 0.06, oy = y + ny * 0.06, oz = z + nz * 0.06;
    for (let i = 0; i < 48 && t < maxT; i++) {
      if (oy + SUN[1] * t > topY) break;
      const hgt = sh.dist(ox + SUN[0] * t, oy + SUN[1] * t, oz + SUN[2] * t);
      if (hgt < 0.008) return 0;
      vis = Math.min(vis, (10 * hgt) / t);
      t += Math.min(Math.max(hgt, 0.03), 0.5);
    }
    return Math.max(0, Math.min(1, vis));
  }
  // can a lamp see this point? (hard-ish, with a little softness)
  function lampVis(x: number, y: number, z: number, nx: number, ny: number, nz: number, l: Vec3, dist: number): number {
    const dx = (l[0] - x) / dist, dy = (l[1] - y) / dist, dz = (l[2] - z) / dist;
    let t = 0.08, vis = 1;
    const ox = x + nx * 0.06, oy = y + ny * 0.06, oz = z + nz * 0.06;
    for (let i = 0; i < 32 && t < dist - 0.3; i++) {
      const hgt = sh.dist(ox + dx * t, oy + dy * t, oz + dz * t);
      if (hgt < 0.008) return 0.1;
      vis = Math.min(vis, (6 * hgt) / t);
      t += Math.max(hgt, 0.03);
    }
    return 0.1 + 0.9 * Math.max(0, Math.min(1, vis));
  }

  /**
   * base: the surface colour (0-1) · x, y, z and nx, ny, nz: position and normal
   * o.leaf: foliage, lit through · o.ao: 0-1 occlusion from the sampler
   */
  function shade(base: Rgb3, x: number, y: number, z: number, nx: number, ny: number, nz: number, o: ShadeOptions = {}): Rgb3 {
    const ao = o.ao ?? 1;
    let ndl = nx * SUN[0] + ny * SUN[1] + nz * SUN[2];
    if (o.leaf) ndl = 0.45 + 0.55 * Math.abs(ndl); // light comes through
    let sun = Math.max(0, ndl);
    if (sun > 0) {
      const v = sunVis(x, y, z, o.leaf ? SUN[0] : nx, o.leaf ? SUN[1] : ny, o.leaf ? SUN[2] : nz);
      sun *= o.leaf ? 0.35 + 0.65 * v : v;
    }
    const sky = LIGHT.ambLow + (LIGHT.ambHigh - LIGHT.ambLow) * (ny * 0.5 + 0.5);
    const k = sky * (0.55 + 0.45 * ao) + LIGHT.sun * sun;

    // lamps: warm light that can recolour what is right next to them
    let wr = 0, wg = 0, wb = 0;
    for (const l of lights) {
      const dx = l.pos[0] - x, dy = l.pos[1] - y, dz = l.pos[2] - z, d = Math.hypot(dx, dy, dz);
      if (d > 16 || d < 1e-4) continue;
      const facing = (nx * dx + ny * dy + nz * dz) / d;
      let w = ((Math.max(facing, 0) * 0.85 + 0.15) / (1 + d * d * 0.09)) * l.power * LIGHT.lamp;
      if (w < 0.01) continue;
      if (facing > -0.1) w *= lampVis(x, y, z, nx, ny, nz, l.pos, d);
      else w *= 0.3;
      wr += l.color[0] * w; wg += l.color[1] * w; wb += l.color[2] * w;
    }

    // cool shadows, warm light: shift the hue with how lit the surface is
    const lit = Math.min(1, sun / 0.5);
    const tint = [0.86 + 0.18 * lit, 0.92 + 0.08 * lit, 1.1 - 0.17 * lit];
    const target: Rgb3 = [base[0] * k * tint[0] + wr * (base[0] * 0.85 + 0.1), base[1] * k * tint[1] + wg * (base[1] * 0.85 + 0.1), base[2] * k * tint[2] + wb * (base[2] * 0.85 + 0.1)];
    const lampLum = 0.3 * wr + 0.59 * wg + 0.11 * wb;
    const pull = Math.min(1, Math.max(0, (lampLum - 0.12) / 0.5));
    return pick(target, base, pull);
  }
  return { shade, sunVis, pick };
}
