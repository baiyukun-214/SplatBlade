// Elemental 1D LUT palette library & hard-band heat-field remapper for PixelFxBillboard
// and procedural VFX. Combines Master MagicFX's LUT recoloring architecture with
// Pixel VFX Forge's hard-band pixel ramp aesthetic so one pixelfx effect can cleanly
// render Fire, Ice, Lightning, Holy, Poison, Shadow, and Astral variants.

import * as THREE from 'three';

export type ElementalLutId =
  | 'fire'
  | 'ice'
  | 'lightning'
  | 'holy'
  | 'poison'
  | 'shadow'
  | 'astral';

/** 6-stop dark-to-bright pixel ramps (index 0 = outline/cool shadow, index 5 = hot core). */
export const ELEMENTAL_RAMPS: Record<ElementalLutId, readonly [string, string, string, string, string, string]> = {
  fire:      ['#1a0c0e', '#5c1818', '#b8361c', '#e86e24', '#ffcf4d', '#fff7d6'],
  ice:       ['#0a1426', '#1a3860', '#2e6eb8', '#68b8f0', '#b8ebff', '#f5fcff'],
  lightning: ['#0e1228', '#243470', '#4876d6', '#7ec8ff', '#fff08a', '#ffffff'],
  holy:      ['#261c12', '#6e4c14', '#b88628', '#ecc453', '#fff0a8', '#ffffff'],
  poison:    ['#0e1b14', '#1f4224', '#3c7a30', '#6ec445', '#b9f068', '#ecffd1'],
  shadow:    ['#0d0718', '#26133d', '#4d2178', '#8342bd', '#c77dff', '#f5dcff'],
  astral:    ['#0b1024', '#262d66', '#5647a8', '#9a6be6', '#ffda66', '#ffffff'],
};

const lutTextureCache = new Map<ElementalLutId, THREE.DataTexture>();

/**
 * Builds a 6x1 NearestFilter RGBA DataTexture for hard-band 1D LUT lookup in GLSL:
 *   float lum = dot(src.rgb, vec3(0.299, 0.587, 0.114));
 *   vec3 recolored = texture2D(uLut, vec2(clamp(lum, 0.0, 1.0), 0.5)).rgb;
 * NearestFilter guarantees crisp pixel-art color bands without muddy interpolation.
 */
export function getElementalLutTexture(id: ElementalLutId): THREE.DataTexture {
  const cached = lutTextureCache.get(id);
  if (cached) return cached;

  const ramp = ELEMENTAL_RAMPS[id];
  const data = new Uint8Array(ramp.length * 4);
  const c = new THREE.Color();

  for (let i = 0; i < ramp.length; i++) {
    c.set(ramp[i]);
    data[i * 4] = Math.round(c.r * 255);
    data[i * 4 + 1] = Math.round(c.g * 255);
    data[i * 4 + 2] = Math.round(c.b * 255);
    data[i * 4 + 3] = 255;
  }

  const tex = new THREE.DataTexture(data, ramp.length, 1, THREE.RGBAFormat);
  tex.minFilter = THREE.NearestFilter;
  tex.magFilter = THREE.NearestFilter;
  tex.generateMipmaps = false;
  tex.wrapS = THREE.ClampToEdgeWrapping;
  tex.wrapT = THREE.ClampToEdgeWrapping;
  tex.needsUpdate = true;

  lutTextureCache.set(id, tex);
  return tex;
}

/**
 * Converts a pixelfx-compatible hex palette array from an elemental LUT ID,
 * ready to pass directly into `PixelFxBillboardOptions.fxOptions.palette`.
 */
export function getPixelfxPalette(id: ElementalLutId): string[] {
  return [...ELEMENTAL_RAMPS[id]];
}

export function disposeElementalLuts(): void {
  for (const tex of lutTextureCache.values()) tex.dispose();
  lutTextureCache.clear();
}
