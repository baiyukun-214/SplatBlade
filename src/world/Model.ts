// Converted models (.psf): the runtime end of the model pipeline.
//
//   glTF / GLB ──tools/convert-model.ts──▶ public/models/<name>.psf (+ <name>.rig.glb)
//                                        ──▶ fetchModel() ──▶ SplatMesh, lit every frame

import * as THREE from 'three';
import type { dyno, SplatMesh } from '@sparkjsdev/spark';
import { modelShade } from '../render/SplatShade';
import { parseModel, type SurfelData } from './format';
import { surfelsToMesh } from './Surfels';

export interface SplatModel {
  mesh: SplatMesh;
  /** Surfels drawn. */
  count: number;
  /** Surfels the file holds; the same as `count` unless thinned. */
  fileCount: number;
  extent: [number, number, number];
  pivot: THREE.Vector3;
  scale: number;
  skin: Uint8Array | null;
}

export interface ModelOptions {
  base?: string;
  height?: number;
  /** Optional 0..1 hit-flash uniform passed into modelShade. */
  flash?: ReturnType<typeof dyno.dynoFloat>;
  /**
   * Share of the file's surfels to draw, 1 = all of them. A splat costs the
   * GPU the same however small it is on screen, and at this art resolution a
   * hero is about eighty samples tall: fewer surfels, each enlarged to cover
   * the same surface, look the same for less.
   */
  detail?: number;
}

/**
 * Keeps an even share of the surfels and enlarges each by the square root of
 * the thinning, so the surface stays covered. The file lists surfels triangle
 * by triangle, so a stride through it is a fair sample of every part.
 */
function thin(surfels: SurfelData, skin: Uint8Array | null, detail: number): { surfels: SurfelData; skin: Uint8Array | null } {
  const total = surfels.count;
  const picks: number[] = [];
  for (let i = 0; i < total; i++) {
    if (Math.floor((i + 1) * detail) > Math.floor(i * detail)) picks.push(i);
  }
  const count = picks.length;
  const position = new Float32Array(count * 3), normal = new Int8Array(count * 4), color = new Uint8Array(count * 4);
  // four joint indices, then four weights, per surfel
  const weights = skin ? new Uint8Array(count * 8) : null;
  picks.forEach((src, dst) => {
    position.set(surfels.position.subarray(src * 3, src * 3 + 3), dst * 3);
    normal.set(surfels.normal.subarray(src * 4, src * 4 + 4), dst * 4);
    color.set(surfels.color.subarray(src * 4, src * 4 + 4), dst * 4);
    if (weights && skin) {
      weights.set(skin.subarray(src * 4, src * 4 + 4), dst * 4);
      weights.set(skin.subarray(total * 4 + src * 4, total * 4 + src * 4 + 4), count * 4 + dst * 4);
    }
  });
  return {
    surfels: { count, spacing: surfels.spacing / Math.sqrt(count / total), position, normal, color },
    skin: weights,
  };
}

/**
 * Loads `/models/<name>.psf` if it exists, otherwise resolves to null.
 */
export async function fetchModel(name: string, { base = '/models', height, flash, detail = 1 }: ModelOptions = {}): Promise<SplatModel | null> {
  const res = await fetch(`${base}/${name}.psf`);
  if (!res.ok || (res.headers.get('content-type') || '').includes('html')) return null;
  const parsed = parseModel(await res.arrayBuffer());
  const fileCount = parsed.surfels.count;
  const { surfels, box, skin } = detail > 0 && detail < 1 ? { ...thin(parsed.surfels, parsed.skin, detail), box: parsed.box } : parsed;
  const raw: [number, number, number] = [box[3] - box[0], box[4] - box[1], box[5] - box[2]];
  const scale = height && raw[1] > 0 ? height / raw[1] : 1;
  const pivot = new THREE.Vector3((box[0] + box[3]) / 2, box[1], (box[2] + box[5]) / 2);
  return {
    mesh: surfelsToMesh(surfels, modelShade({ flash }), { offset: pivot, scale }),
    count: surfels.count,
    fileCount,
    extent: [raw[0] * scale, raw[1] * scale, raw[2] * scale],
    pivot,
    scale,
    skin,
  };
}
