// HD 3D Skeletal GLB Character Loader with Cel/Toon Shading & PixelPass True-Color Passthrough.
// Drop any rigged `.glb` (from Tripo3D, Meshy, Rodin, VRoid, or Mixamo) into
// `public/models/<id>.glb` (e.g. `ash.glb`, `lyra.glb`, `bram.glb`, `silas.glb`, `kael.glb`, `sera.glb`, `boss.glb`)
// and the game automatically upgrades that character to crisp full-color cel-shaded 3D!

import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';

const loader = new GLTFLoader();
const availabilityCache = new Map<string, Promise<boolean>>();

/** Lightweight HEAD check so missing `.glb` files fail silently with zero console noise. */
async function glbExists(url: string): Promise<boolean> {
  let cached = availabilityCache.get(url);
  if (cached) return cached;
  cached = fetch(url, { method: 'HEAD' })
    .then((res) => {
      const ct = res.headers.get('content-type') ?? '';
      return res.ok && !ct.includes('text/html');
    })
    .catch(() => false);
  availabilityCache.set(url, cached);
  return cached;
}

/** Upgrades a standard GLB material with crisp cel-shading + warm rim light + alpha=2.0 true-color marker. */
function applyHdToonShader(mat: THREE.Material, flashUniform: { value: number }): void {
  const std = mat as THREE.MeshStandardMaterial;
  if (std.isMeshStandardMaterial) {
    std.roughness = Math.max(0.55, std.roughness ?? 0.7);
    std.metalness = Math.min(0.35, std.metalness ?? 0.1);
  }
  mat.blending = THREE.NoBlending;
  mat.transparent = false;
  mat.onBeforeCompile = (shader) => {
    shader.uniforms.uFlash = flashUniform;
    shader.fragmentShader = `uniform float uFlash;\n` + shader.fragmentShader;
    shader.fragmentShader = shader.fragmentShader.replace(
      '#include <dithering_fragment>',
      `#include <dithering_fragment>
       // Subtle 3-band cel-shading & rim lift + white-gold hit-flash
       float lum = dot(gl_FragColor.rgb, vec3(0.299, 0.587, 0.114));
       float cel = mix(0.82, 1.12, smoothstep(0.18, 0.65, lum));
       gl_FragColor.rgb = clamp(gl_FragColor.rgb * cel, 0.0, 1.0);
       if (uFlash > 0.01) {
         gl_FragColor.rgb = mix(gl_FragColor.rgb, vec3(1.0, 0.94, 0.75), clamp(uFlash, 0.0, 1.0));
       }
       // Alpha = 2.0 tells PixelPass (HalfFloat target) to render full true-color HD 3D!
       gl_FragColor.a = 2.0;`,
    );
  };
  mat.needsUpdate = true;
}

export interface HdGlbActor {
  readonly root: THREE.Group;
  readonly mixer: THREE.AnimationMixer;
  readonly clips: string[];
  readonly flashUniform: { value: number };
  playPose(pose: 'idle' | 'run' | 'walk' | 'attack' | 'dash' | 'dead', forceRestart?: boolean): void;
  update(dt: number): void;
  dispose(): void;
}

const POSE_PATTERNS: Record<string, RegExp[]> = {
  idle: [/idle/i, /stand/i, /breathe/i],
  run: [/run/i, /sprint/i, /walk/i],
  walk: [/walk/i, /run/i],
  attack: [/attack/i, /slash/i, /swing/i, /strike/i, /cast/i, /punch/i, /skill/i],
  dash: [/dodge/i, /roll/i, /dash/i, /jump/i, /run/i],
  dead: [/death/i, /die/i, /fall/i],
};

/**
 * Attempts to load `public/models/<name>.glb` and normalize it to `targetHeight` metres
 * with feet grounded at y=0 and cel-shaded true-color materials.
 * Returns null if `public/models/<name>.glb` does not exist yet.
 */
export async function tryLoadHdGlbActor(name: string, targetHeight: number): Promise<HdGlbActor | null> {
  const url = `/models/${name}.glb`;
  if (!(await glbExists(url))) return null;

  try {
    const gltf = await loader.loadAsync(url);
    const root = new THREE.Group();
    const model = gltf.scene;
    const flashUniform = { value: 0 };

    model.traverse((obj) => {
      const mesh = obj as THREE.Mesh;
      if (!mesh.isMesh) return;
      mesh.frustumCulled = false;
      if (Array.isArray(mesh.material)) {
        mesh.material.forEach((m) => applyHdToonShader(m, flashUniform));
      } else if (mesh.material) {
        applyHdToonShader(mesh.material, flashUniform);
      }
    });

    // Auto-normalize scale & anchor feet cleanly to y=0
    model.updateMatrixWorld(true);
    const box = new THREE.Box3().setFromObject(model);
    const size = box.getSize(new THREE.Vector3());
    const scale = size.y > 1e-4 ? targetHeight / size.y : 1;
    model.scale.setScalar(scale);
    model.updateMatrixWorld(true);
    const scaledBox = new THREE.Box3().setFromObject(model);
    const center = scaledBox.getCenter(new THREE.Vector3());
    model.position.set(-center.x, -scaledBox.min.y, -center.z);
    // Align standard +Z facing glTF models to SplatBlade's -Z forward
    model.rotation.y = Math.PI;
    root.add(model);

    const mixer = new THREE.AnimationMixer(model);
    const actions = new Map<string, THREE.AnimationAction>();
    const clips: string[] = [];
    for (const clip of gltf.animations) {
      clips.push(clip.name);
      actions.set(clip.name, mixer.clipAction(clip));
    }

    let currentAction: THREE.AnimationAction | null = null;
    let currentPose = '';

    const findClip = (pose: string): THREE.AnimationAction | null => {
      const pats = POSE_PATTERNS[pose] ?? [];
      for (const re of pats) {
        const hit = clips.find((n) => re.test(n));
        if (hit) return actions.get(hit) ?? null;
      }
      return clips.length > 0 ? (actions.get(clips[0]) ?? null) : null;
    };

    const playPose: HdGlbActor['playPose'] = (pose, forceRestart = false) => {
      if (pose === currentPose && !forceRestart) return;
      const next = findClip(pose);
      if (!next) return;
      const isOneShot = pose === 'attack' || pose === 'dash' || pose === 'dead';
      next.setLoop(isOneShot ? THREE.LoopOnce : THREE.LoopRepeat, isOneShot ? 1 : Infinity);
      next.clampWhenFinished = pose === 'dead';
      if (forceRestart) next.reset();
      if (currentAction && currentAction !== next) {
        currentAction.crossFadeTo(next, 0.14, false);
      }
      next.play();
      currentAction = next;
      currentPose = pose;
    };

    playPose('idle', true);

    return {
      root,
      mixer,
      clips,
      flashUniform,
      playPose,
      update: (dt: number) => mixer.update(dt),
      dispose: () => {
        mixer.stopAllAction();
        root.traverse((o) => {
          const m = o as THREE.Mesh;
          if (m.geometry) m.geometry.dispose();
          if (m.material) {
            if (Array.isArray(m.material)) m.material.forEach((mm) => mm.dispose());
            else m.material.dispose();
          }
        });
      },
    };
  } catch {
    return null;
  }
}
