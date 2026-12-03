// Procedural SDF Boss: "Obsidian Warden" (遗迹守卫)
// Towering ~2.9m armored stone/obsidian golem with glowing crimson/gold core,
// horned crown, floating rune pauldrons, and a massive warhammer.
// Sampled into surfels once at start-up so it shares the exact pixel-art Splat
// look and lighting pipeline as the hero and arena.

import { box, cone, ellipsoid, sampleSurface, shape, sphere, type Shape } from './sdf';
import { hexToRgb, type Rgb } from '../palette';
import type { SurfelData } from '../world/format';

export const BOSS_HEIGHT = 4.9;
export const BOSS_HIP = 2.05;

const M = {
  obsidian: 0,
  stone: 1,
  stoneLight: 2,
  gold: 3,
  crimsonDark: 4,
  glowGold: 5,
  glowCrimson: 6,
} as const;

const ALBEDO: Rgb[] = [
  hexToRgb('#1c1e26'), // obsidian body
  hexToRgb('#454956'), // stone armor plates
  hexToRgb('#8b909c'), // bevelled stone highlights
  hexToRgb('#a97a2a'), // ancient gold trim
  hexToRgb('#4a121c'), // dark crimson loincloth/banners
  hexToRgb('#ecc453'), // emissive gold runes & eyes
  hexToRgb('#d8484e'), // emissive crimson reactor core
];

const isEmissive = (mat: number): boolean => mat === M.glowGold || mat === M.glowCrimson;

export function bossShape(): Shape {
  const s = shape();
  const side = [-1, 1];

  // Heavy pillar-like legs
  for (const k of side) {
    s.add(cone([0.34 * k, 1.15, 0], [0.38 * k, 0.52, 0.04], 0.24, 0.21), M.obsidian);
    s.add(cone([0.38 * k, 0.52, 0.04], [0.38 * k, 0.14, -0.02], 0.23, 0.25), M.stone);
    s.add(box(0.38 * k, 0.1, -0.06, 0.22, 0.1, 0.28, 0.04), M.obsidian);
    s.add(sphere(0.38 * k, 0.56, -0.18, 0.1), M.gold); // knee boss
  }

  // Massive torso & glowing molten/rune chest core
  s.add(ellipsoid(0, 1.25, 0, 0.56, 0.26, 0.42), M.obsidian);
  s.add(box(0, 0.92, -0.34, 0.26, 0.46, 0.06, 0.02), M.crimsonDark); // front banner
  s.add(box(0, 0.92, -0.36, 0.09, 0.4, 0.04, 0.015), M.gold);
  s.add(ellipsoid(0, 1.85, 0, 0.72, 0.62, 0.48), M.stone); // upper chest
  s.add(box(0, 1.86, -0.42, 0.28, 0.28, 0.12, 0.05), M.obsidian); // recessed core housing
  s.add(sphere(0, 1.86, -0.47, 0.19), M.glowCrimson); // glowing crimson heart
  s.add(sphere(0, 1.86, -0.56, 0.09), M.glowGold); // hot golden core center

  // Towering horned stone pauldrons & heavy arms
  for (const k of side) {
    s.add(ellipsoid(0.84 * k, 2.24, 0, 0.34, 0.3, 0.34), M.stoneLight);
    s.add(cone([0.92 * k, 2.42, 0], [1.18 * k, 2.8, 0.08], 0.12, 0.025), M.gold); // shoulder horn
    s.add(cone([0.84 * k, 2.1, 0], [0.96 * k, 1.56, -0.06], 0.18, 0.16), M.obsidian);
    s.add(cone([0.96 * k, 1.56, -0.06], [0.98 * k, 1.05, -0.24], 0.21, 0.24), M.stone);
    s.add(sphere(0.98 * k, 0.98, -0.28, 0.22), M.obsidian); // stone fist
    s.add(box(0.98 * k, 1.28, -0.18, 0.22, 0.06, 0.22, 0.02), M.glowGold); // rune wrist band
  }

  // Crowned monolithic helm & twin glowing eyes
  s.add(box(0, 2.52, -0.04, 0.28, 0.3, 0.28, 0.06), M.obsidian);
  s.add(box(0, 2.52, -0.3, 0.22, 0.06, 0.05, 0.015), M.glowCrimson); // visor glow
  for (const k of side) {
    s.add(sphere(0.1 * k, 2.52, -0.33, 0.048), M.glowGold); // twin eyes
    s.add(cone([0.24 * k, 2.74, -0.02], [0.46 * k, 3.12, 0.12], 0.09, 0.018), M.gold); // crown horns
  }

  // Colossal ruin warhammer held in the right hand
  s.add(cone([1.02, 0.65, -0.35], [1.2, 2.65, -0.12], 0.075, 0.075), M.obsidian); // shaft
  s.add(box(1.22, 2.62, -0.12, 0.44, 0.28, 0.28, 0.05), M.stoneLight); // hammer head
  s.add(box(1.22, 2.62, -0.12, 0.14, 0.31, 0.31, 0.02), M.glowGold); // glowing rune band

  return s;
}

export function bakeBossModel(h = 0.036): SurfelData {
  const s = bossShape();
  const sampled = sampleSurface(s, [-1.35, -0.02, -0.75], [1.75, 3.2, 0.65], h, { ao: false });
  const normal = new Int8Array(sampled.count * 4);
  const color = new Uint8Array(sampled.count * 4);
  for (let i = 0; i < sampled.count; i++) {
    const mat = sampled.mat[i];
    const c = ALBEDO[mat];
    normal[i * 4] = Math.round(sampled.normal[i * 3] * 127);
    normal[i * 4 + 1] = Math.round(sampled.normal[i * 3 + 1] * 127);
    normal[i * 4 + 2] = Math.round(sampled.normal[i * 3 + 2] * 127);
    color[i * 4] = Math.round(c[0] * 255);
    color[i * 4 + 1] = Math.round(c[1] * 255);
    color[i * 4 + 2] = Math.round(c[2] * 255);
    color[i * 4 + 3] = isEmissive(mat) ? Math.round(0.9 * 255) : 255;
  }
  return { count: sampled.count, spacing: h, position: sampled.position, normal, color };
}
