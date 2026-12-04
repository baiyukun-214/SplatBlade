import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';

const loader = new GLTFLoader();

interface CachedEnvTemplate {
  scene: THREE.Group;
  size: THREE.Vector3;
}

const templateCache = new Map<string, Promise<CachedEnvTemplate | null>>();
let openAssetSets = 0;

export interface EnvPlacement {
  asset: string;
  x: number;
  y?: number;
  z: number;
  yaw?: number;
  rotX?: number;
  rotZ?: number;
  /** Uniform scale multiplier (ignored when targetHeight is provided). */
  scale?: number;
  /** Desired world height in meters; automatically computes uniform scale from asset Box3. */
  targetHeight?: number;
  /** Optional multiplicative color tint (e.g. 0xd8ecff for frost biome trees). */
  tint?: number;
  castShadow?: boolean;
}

async function loadEnvTemplate(name: string): Promise<CachedEnvTemplate | null> {
  let cached = templateCache.get(name);
  if (cached) return cached;
  const url = `/models/env/${name}.glb`;
  cached = fetch(url)
    .then(async (res) => {
      const ct = res.headers.get('content-type') ?? '';
      if (!res.ok || ct.includes('text/html')) return null;
      const gltf = await loader.parseAsync(await res.arrayBuffer(), THREE.LoaderUtils.extractUrlBase(url));

      gltf.scene.updateMatrixWorld(true);
      const box = new THREE.Box3().setFromObject(gltf.scene);
      const size = new THREE.Vector3();
      const center = new THREE.Vector3();
      box.getSize(size);
      box.getCenter(center);

      // Wrap in a normalized pivot with bottom resting cleanly at y = 0 and X/Z centered
      const wrapper = new THREE.Group();
      gltf.scene.position.set(-center.x, -box.min.y, -center.z);
      wrapper.add(gltf.scene);

      return { scene: wrapper, size };
    })
    .catch(() => null);
  templateCache.set(name, cached);
  return cached;
}

function disposeTemplate(template: CachedEnvTemplate | null): void {
  if (!template) return;
  const geometries = new Set<THREE.BufferGeometry>();
  const materials = new Set<THREE.Material>();
  const textures = new Set<THREE.Texture>();
  template.scene.traverse((object) => {
    if (!(object instanceof THREE.Mesh)) return;
    geometries.add(object.geometry);
    for (const material of [object.material].flat() as THREE.Material[]) materials.add(material);
  });
  for (const material of materials) {
    for (const value of Object.values(material)) {
      if (value instanceof THREE.Texture) textures.add(value);
    }
    material.dispose();
  }
  for (const texture of textures) texture.dispose();
  for (const geometry of geometries) geometry.dispose();
}

export class EnvironmentAssets {
  private readonly instances = new Set<THREE.Group>();
  private readonly tints = new Map<THREE.Material, Map<number, THREE.Material>>();
  private disposed = false;

  constructor() {
    openAssetSets++;
  }

  private makeInstance(name: string, template: CachedEnvTemplate, castShadow: boolean, tint?: number): THREE.Group {
    const instance = template.scene.clone(true);
    instance.name = name;
    instance.traverse((object) => {
      if (!(object instanceof THREE.Mesh)) return;
      const materials = [object.material].flat() as THREE.Material[];
      object.castShadow = castShadow && materials.some((mat) => !mat.transparent);
      object.receiveShadow = true;
      if (tint === undefined) return;
      const tinted = materials.map((mat) => {
        let byColor = this.tints.get(mat);
        if (!byColor) {
          byColor = new Map();
          this.tints.set(mat, byColor);
        }
        let result = byColor.get(tint);
        if (!result) {
          const copy = mat.clone() as THREE.MeshStandardMaterial;
          copy.color?.multiply(new THREE.Color(tint));
          byColor.set(tint, copy);
          result = copy;
        }
        return result;
      });
      object.material = Array.isArray(object.material) ? tinted : tinted[0];
    });
    this.instances.add(instance);
    return instance;
  }

  async fitted(name: string, targetSize: { w: number; h: number; d: number }): Promise<THREE.Group | null> {
    if (this.disposed) return null;
    const template = await loadEnvTemplate(name);
    if (this.disposed || !template) return null;
    const instance = this.makeInstance(name, template, true);
    const { x, y, z } = template.size;
    if (x > 0.01 && y > 0.01 && z > 0.01) {
      instance.scale.setScalar(Math.min(targetSize.w / x, targetSize.h / y, targetSize.d / z));
    }
    return instance;
  }

  async populate(target: THREE.Group, placements: readonly EnvPlacement[]): Promise<void> {
    if (this.disposed) return;
    const names = [...new Set(placements.map((placement) => placement.asset))];
    const templates = new Map(await Promise.all(names.map(async (name) => [name, await loadEnvTemplate(name)] as const)));
    if (this.disposed) return;

    for (const placement of placements) {
      const template = templates.get(placement.asset);
      if (!template) continue;
      const instance = this.makeInstance(placement.asset, template, placement.castShadow ?? true, placement.tint);
      instance.position.set(placement.x, placement.y ?? 0, placement.z);
      instance.rotation.set(placement.rotX ?? 0, placement.yaw ?? 0, placement.rotZ ?? 0);
      const height = placement.targetHeight;
      instance.scale.setScalar(height && template.size.y > 0.01 ? height / template.size.y : (placement.scale ?? 1));
      target.add(instance);
    }
  }

  dispose(): void {
    if (this.disposed) return;
    this.disposed = true;
    for (const instance of this.instances) instance.removeFromParent();
    this.instances.clear();
    for (const colors of this.tints.values()) {
      for (const material of colors.values()) material.dispose();
    }
    this.tints.clear();
    if (--openAssetSets === 0) {
      for (const template of templateCache.values()) void template.then(disposeTemplate);
      templateCache.clear();
    }
  }
}
