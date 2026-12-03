// Turning surfel arrays (the body of a .dio or .psf, or a procedural model)
// into SplatMeshes.
//
// A surfel becomes a splat that is wide enough to overlap its neighbours and
// thin along the normal: scale (0.66 h, 0.66 h, 0.3 h) at spacing h, with the
// Gaussian falloff switched off and a 1.5-standard-deviation cut-off, which
// makes a flat disc about 2 h across.

import * as THREE from 'three';
import { SplatMesh, type GsplatModifier } from '@sparkjsdev/spark';
import { FREE_KIND, SPACING_UNIT, type SurfelData, type WorldData } from './format';

const WIDE = 0.66, THIN = 0.3;
const Z_AXIS = new THREE.Vector3(0, 0, 1);
const p = new THREE.Vector3(), n = new THREE.Vector3(), s = new THREE.Vector3();
const q = new THREE.Quaternion(), c = new THREE.Color();

const surfelScale = (spacing: number): THREE.Vector3 => s.set(WIDE * spacing, WIDE * spacing, THIN * spacing);

/** Flags ride in the opacity channel: 1 plain · 0.9 emissive · 0.8 two-sided · 0.7 both. */
export const opacityOf = (flags: number): number => 1 - 0.1 * (flags & 1) - 0.2 * ((flags >> 1) & 1);

export interface SurfelMeshOptions {
  /** World files store a spacing per surfel; model files store none. */
  perSurfelSpacing?: boolean;
  /** Uniform scale applied to every splat, about the origin. */
  scale?: number;
  /** Subtract this from every position first (in file units), to move a model's pivot. */
  offset?: THREE.Vector3;
}

/** One SplatMesh from surfel arrays. `modifier`, if any, runs on the GPU every frame. */
export function surfelsToMesh(data: SurfelData, modifier?: GsplatModifier, { perSurfelSpacing = false, scale = 1, offset }: SurfelMeshOptions = {}): SplatMesh {
  const { count, position, normal, color } = data;
  const ox = offset?.x ?? 0, oy = offset?.y ?? 0, oz = offset?.z ?? 0;
  const mesh = new SplatMesh({
    constructSplats: (splats) => {
      for (let i = 0; i < count; i++) {
        const code = perSurfelSpacing ? color[i * 4 + 3] : 0;
        p.set((position[i * 3] - ox) * scale, (position[i * 3 + 1] - oy) * scale, (position[i * 3 + 2] - oz) * scale);
        n.set(normal[i * 4], normal[i * 4 + 1], normal[i * 4 + 2]);
        if (n.lengthSq() === 0) n.set(0, 0, 1); // an unsampled normal must not make a NaN quaternion
        q.setFromUnitVectors(Z_AXIS, n.normalize());
        c.setRGB(color[i * 4] / 255, color[i * 4 + 1] / 255, color[i * 4 + 2] / 255);
        splats.pushSplat(p, surfelScale((code ? code * SPACING_UNIT : data.spacing) * scale), q, opacityOf(normal[i * 4 + 3]), c);
      }
    },
  });
  if (modifier) mesh.worldModifier = modifier;
  mesh.updateGenerator();
  return mesh;
}

/** Free splats of the given kinds, as one SplatMesh; null when there are none. */
export function freeSplatsToMesh(
  world: WorldData,
  kinds: readonly number[],
  worldModifier?: GsplatModifier,
  objectModifier?: GsplatModifier,
): SplatMesh | null {
  const { free, freeRgba, meta } = world;
  const kept: number[] = [];
  for (let i = 0; i < meta.free; i++) if (kinds.includes(freeRgba[i * 4 + 3] & 3)) kept.push(i);
  if (kept.length === 0) return null;

  const mesh = new SplatMesh({
    constructSplats: (splats) => {
      for (const i of kept) {
        const o = i * 10, code = freeRgba[i * 4 + 3], kind = code & 3;
        p.set(free[o], free[o + 1], free[o + 2]);
        s.set(free[o + 3], free[o + 4], free[o + 5]);
        q.set(free[o + 6], free[o + 7], free[o + 8], free[o + 9]);
        c.setRGB(freeRgba[i * 4] / 255, freeRgba[i * 4 + 1] / 255, freeRgba[i * 4 + 2] / 255);
        const opacity = kind === FREE_KIND.glow ? (code >> 2) / 63 : kind === FREE_KIND.emissive ? 0.9 : 1;
        splats.pushSplat(p, s, q, opacity, c);
      }
    },
  });
  if (worldModifier) mesh.worldModifier = worldModifier;
  if (objectModifier) mesh.objectModifier = objectModifier;
  mesh.updateGenerator();
  return mesh;
}
