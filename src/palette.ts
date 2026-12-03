// The one palette every pixel on screen is drawn from. The bake snaps lit
// surfels to it, the pixel pass votes every art pixel into it, and outlines
// are its darker shades. Keep the whole game on this list.
//
// Order: background, surface colours, then colours only translucent light
// over the background may take.

export const BACKGROUND = '#0a0a12';

/** May colour solid surfaces. Ramps go dark -> light. */
export const SURFACE = [
  // stone: the arena floor and its pillars (cool grey)
  '#1c1e26',
  '#2e313b',
  '#454956',
  '#636877',
  '#8b909c',
  '#b9bdc4',
  // rock: the island's underside and loose rubble (warm brown-grey)
  '#1a1519',
  '#2c2327',
  '#44363a',
  '#604d4e',
  // moss and dry grass
  '#22331f',
  '#3c5a2c',
  '#649140',
  // worn gold inlays
  '#5c3f1a',
  '#a97a2a',
  '#ecc453',
  // hero: crimson
  '#4a121c',
  '#8e2130',
  '#d8484e',
  // hero: steel
  '#262a35',
  '#5f6a80',
  '#a9b4c8',
  // skin
  '#d6a070',
] as const;

/** Only translucent light over the background (glow, haze) may take these. */
export const LIGHT_ONLY = ['#1d1d33', '#2c2a4a'] as const;

/**
 * Surface colours for converted models only. The arena is baked without
 * them; the pixel pass accepts them. KayKit's skin, bone and polished steel
 * are lighter than anything above: a lit face would otherwise be voted gold
 * and bone or a helm grey, peach or each other's colour.
 */
export const MODEL_EXTRA = ['#f3c9a4', '#ece4d2', '#e3e9ef'] as const;

export const PALETTE: readonly string[] = [BACKGROUND, ...SURFACE, ...LIGHT_ONLY];

/** Entries before this index may colour surfaces; the rest are light only. */
export const SURFACE_SIZE = 1 + SURFACE.length;

export type Rgb = readonly [number, number, number];

export function hexToRgb(hex: string): Rgb {
  const n = parseInt(hex.slice(1), 16);
  return [((n >> 16) & 255) / 255, ((n >> 8) & 255) / 255, (n & 255) / 255];
}
