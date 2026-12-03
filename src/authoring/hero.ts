// The hero's stand-in until a real model is converted: a little knight
// written as signed-distance shapes and sampled into surfels at start-up, the
// same representation a converted .psf loads into. So it goes through the
// same per-frame lighting, the same pixel pass and the same placement code,
// and `npm run convert -- hero.glb hero` replaces it without touching the
// Player.
//
// Chunky proportions on purpose: at thirty pixels tall a clear silhouette
// (horned/crested helm, glowing visor, flowing crimson cape, rune greatsword)
// reads better than realistic anatomy.
//
// Model space, like fetchModel(): metres, feet on y = 0, facing -z.

import { box, cone, ellipsoid, sampleSurface, shape, sphere, type Shape } from './sdf';
import { hexToRgb, type Rgb } from '../palette';
import type { SurfelData } from '../world/format';

/** To the top of the helm; used to scale a converted model to match. */
export const HERO_HEIGHT = 1.76;
/** Where a somersault turns about. */
export const HERO_HIP = 0.78;

const M = {
  steel: 0,
  steelDark: 1,
  steelLight: 2,
  crimson: 3,
  crimsonDark: 4,
  gold: 5,
  skin: 6,
  leather: 7,
  glowGold: 8,
  glowCrimson: 9,
} as const;

// albedos: lighting on the GPU makes the dark and light steps of each
const ALBEDO: Rgb[] = [
  hexToRgb('#5f6a80'), // steel
  hexToRgb('#262a35'), // steelDark: visor cavity, joints
  hexToRgb('#a9b4c8'), // steelLight: pauldrons, blade edge
  hexToRgb('#d8484e'), // crimson: bright plume, scarf accent
  hexToRgb('#4a121c'), // crimsonDark: deep cape
  hexToRgb('#a97a2a'), // gold: trim, crossguard
  hexToRgb('#d6a070'), // skin
  hexToRgb('#44363a'), // leather
  hexToRgb('#ecc453'), // glowGold: emissive visor eyes & blade runes
  hexToRgb('#d8484e'), // glowCrimson: emissive gem / hilt core
];

const isEmissive = (mat: number): boolean => mat === M.glowGold || mat === M.glowCrimson;

export function heroShape(): Shape {
  const s = shape();
  const side = [-1, 1];

  // armored legs & greaves
  for (const k of side) {
    s.add(cone([0.13 * k, 0.72, 0], [0.15 * k, 0.38, 0.01], 0.1, 0.085), M.steelDark);
    s.add(cone([0.15 * k, 0.38, 0.01], [0.15 * k, 0.1, -0.01], 0.09, 0.075), M.steel);
    s.add(sphere(0.15 * k, 0.4, -0.06, 0.055), M.gold); // knee guard
    s.add(box(0.15 * k, 0.055, -0.05, 0.09, 0.055, 0.15, 0.025), M.leather);
  }

  // torso & chestplate
  s.add(ellipsoid(0, 0.76, 0, 0.25, 0.13, 0.18), M.leather);
  s.add(ellipsoid(0, 1.04, 0, 0.31, 0.32, 0.21), M.steel);
  s.add(box(0, 0.8, 0, 0.28, 0.045, 0.2, 0.02), M.leather);
  s.add(box(0, 0.8, -0.19, 0.06, 0.055, 0.03, 0.01), M.gold); // belt buckle
  s.add(box(0, 0.6, -0.18, 0.13, 0.26, 0.03, 0.015), M.crimsonDark); // tabard
  s.add(box(0, 0.6, -0.19, 0.045, 0.23, 0.025, 0.01), M.gold); // tabard gold stripe
  s.add(sphere(0, 1.1, -0.21, 0.058), M.glowGold); // glowing chest crest

  // wide dramatic crimson mantle & fluttering cape
  s.add(cone([-0.32, 1.27, 0.06], [0.32, 1.27, 0.06], 0.075, 0.075), M.crimson);
  s.add(ellipsoid(0, 0.84, 0.27, 0.26, 0.44, 0.06), M.crimsonDark);
  s.add(ellipsoid(0, 0.56, 0.35, 0.28, 0.24, 0.045), M.crimson); // flared cape hem

  // heavy horned/layered pauldrons & gauntlets
  for (const k of side) {
    s.add(sphere(0.36 * k, 1.24, 0, 0.145), M.steelLight); // pauldron
    s.add(cone([0.38 * k, 1.32, 0], [0.49 * k, 1.44, 0.03], 0.045, 0.012), M.gold); // shoulder spike
    s.add(cone([0.36 * k, 1.2, 0], [0.42 * k, 0.98, 0.02], 0.075, 0.068), M.steelDark);
    s.add(cone([0.42 * k, 0.98, 0.02], [0.43 * k, 0.78, -0.06], 0.072, 0.065), M.steelLight);
    s.add(sphere(0.43 * k, 0.76, -0.06, 0.075), M.steelDark); // gauntlet
  }

  // helm, glowing visor slit, crown horns & tall flowing plume
  s.add(sphere(0, 1.54, 0, 0.215), M.steel);
  s.add(box(0, 1.52, -0.17, 0.145, 0.042, 0.08, 0.01), M.steelDark); // recessed visor
  s.add(box(0, 1.52, -0.21, 0.11, 0.022, 0.03, 0.008), M.glowGold); // glowing visor eyes
  // side helm horns
  for (const k of side) {
    s.add(cone([0.16 * k, 1.62, -0.02], [0.27 * k, 1.79, 0.08], 0.042, 0.012), M.gold);
  }
  // sweeping crimson crest plume
  s.add(ellipsoid(0, 1.76, 0.08, 0.042, 0.15, 0.24), M.crimson);
  s.add(ellipsoid(0, 1.65, 0.27, 0.036, 0.11, 0.16), M.crimsonDark);

  // oversized rune greatsword resting diagonally over the right shoulder
  s.add(cone([0.44, 0.88, -0.04], [0.64, 1.96, 0.24], 0.068, 0.032), M.steelLight); // broad blade
  s.add(cone([0.45, 0.96, -0.03], [0.61, 1.82, 0.2], 0.028, 0.016), M.glowGold); // glowing rune fuller
  s.add(cone([0.26, 0.86, -0.06], [0.62, 0.86, -0.06], 0.038, 0.032), M.gold); // wide crossguard
  s.add(sphere(0.44, 0.86, -0.07, 0.045), M.glowCrimson); // hilt gem
  s.add(cone([0.43, 0.84, -0.06], [0.4, 0.64, -0.1], 0.032, 0.032), M.leather); // grip
  s.add(sphere(0.39, 0.61, -0.11, 0.052), M.gold); // pommel

  return s;
}

/**
 * Samples the knight into surfels. Takes a few tens of milliseconds, so it
 * runs once at start-up rather than being shipped as a file: a converted
 * hero.psf, when present, wins over it (see world/Model.ts).
 */
export function bakeHeroPlaceholder(h = 0.022): SurfelData {
  const shape = heroShape();
  const sampled = sampleSurface(shape, [-0.68, -0.02, -0.34], [0.76, 2.08, 0.48], h, { ao: false });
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
    // alpha flag: 0.9 = emissive in SplatShade.ts, 1.0 = plain lit surface
    color[i * 4 + 3] = isEmissive(mat) ? Math.round(0.9 * 255) : 255;
  }
  return { count: sampled.count, spacing: h, position: sampled.position, normal, color };
}
