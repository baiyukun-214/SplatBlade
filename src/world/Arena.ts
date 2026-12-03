// Loading the arena: the baked world file, as SplatMeshes ready for the scene.

import type { SplatMesh } from '@sparkjsdev/spark';
import { swayFx } from '../render/SplatShade';
import { FREE_KIND, parseWorld, type WorldData, type WorldMeta } from './format';
import { freeSplatsToMesh, surfelsToMesh } from './Surfels';

export interface Arena {
  /** The court, pillars, rubble and the island's underside: lit at bake time. */
  mesh: SplatMesh;
  /** Things placed one splat at a time (grass), swaying in the wind. Version it every frame. */
  grass: SplatMesh | null;
  /** Light baked in, no motion. */
  still: SplatMesh | null;
  meta: WorldMeta;
  data: WorldData;
}

export async function loadArena(url = '/models/arena.dio'): Promise<Arena> {
  const res = await fetch(url);
  // a dev server answers a missing file with the page itself
  if (!res.ok || (res.headers.get('content-type') || '').includes('html')) {
    throw new Error(`The arena was not found at ${url}. Bake it first: npm run bake`);
  }
  const data = parseWorld(await res.arrayBuffer());
  const meta = data.meta;
  return {
    mesh: surfelsToMesh(data.surfels, undefined, { perSurfelSpacing: true }),
    grass: freeSplatsToMesh(data, [FREE_KIND.sway], undefined, swayFx()),
    still: freeSplatsToMesh(data, [FREE_KIND.lit, FREE_KIND.emissive]),
    meta,
    data,
  };
}
