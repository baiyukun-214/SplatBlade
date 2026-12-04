// Modular 3D Environment GLB Asset Kit Loader (CC0 Kenney Fantasy Town Kit / Quaternius Medieval & Nature):
// Loads textured `.glb` environment props from `public/models/env/` with graceful fallback
// when not yet downloaded, plus clean caching & cloning for smooth 60 FPS placement.

import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';

const loader = new GLTFLoader();
const templateCache = new Map<string, Promise<THREE.Group | null>>();

export interface EnvPlacement {
  asset: string;
  x: number;
  y?: number;
  z: number;
  yaw?: number;
  scale?: number;
}

async function loadEnvTemplate(name: string): Promise<THREE.Group | null> {
  let cached = templateCache.get(name);
  if (cached) return cached;
  const url = `/models/env/${name}.glb`;
  cached = fetch(url, { method: 'HEAD' })
    .then(async (res) => {
      const ct = res.headers.get('content-type') ?? '';
      if (!res.ok || ct.includes('text/html')) return null;
      const gltf = await loader.loadAsync(url);
      gltf.scene.traverse((obj) => {
        const mesh = obj as THREE.Mesh;
        if (!mesh.isMesh) return;
        mesh.frustumCulled = false;
        const mats = Array.isArray(mesh.material) ? mesh.material : [mesh.material];
        for (const m of mats) {
          const std = m as THREE.MeshStandardMaterial;
          if (std && std.isMeshStandardMaterial) {
            std.roughness = Math.max(0.55, std.roughness ?? 0.78);
            std.metalness = Math.min(0.25, std.metalness ?? 0.08);
          }
        }
      });
      return gltf.scene;
    })
    .catch(() => null);
  templateCache.set(name, cached);
  return cached;
}

/**
 * Populates a THREE.Group with cloned CC0 `.glb` props from `public/models/env/`.
 * Returns the number of props successfully loaded (0 if the env pack hasn't been fetched yet).
 */
export async function populateEnvProps(target: THREE.Group, placements: readonly EnvPlacement[]): Promise<number> {
  const uniqueNames = [...new Set(placements.map((p) => p.asset))];
  const loaded = new Map<string, THREE.Group>();
  await Promise.all(
    uniqueNames.map(async (name) => {
      const tpl = await loadEnvTemplate(name);
      if (tpl) loaded.set(name, tpl);
    }),
  );

  let count = 0;
  for (const p of placements) {
    const tpl = loaded.get(p.asset);
    if (!tpl) continue;
    const inst = tpl.clone(true);
    inst.position.set(p.x, p.y ?? 0, p.z);
    if (p.yaw) inst.rotation.y = p.yaw;
    if (p.scale && p.scale !== 1) inst.scale.setScalar(p.scale);
    target.add(inst);
    count++;
  }
  return count;
}
