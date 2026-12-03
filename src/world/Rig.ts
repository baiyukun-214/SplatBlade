// Animate a skinned model.
//
// <name>.rig.glb holds only the skeleton and its animation clips (the
// converter strips meshes and textures). three.js plays the clips; each frame
// the bone poses go to Spark's dual-quaternion splat skinning, which moves
// every splat on the GPU and rotates its normal with the bone, so the
// lighting follows the motion.

import * as THREE from 'three';
import { GLTFLoader, type GLTFParser } from 'three/addons/loaders/GLTFLoader.js';
import { SplatSkinning } from '@sparkjsdev/spark';
import type { SplatModel } from './Model';

export interface PlayOptions {
  /** Locomotion repeats (the default); an action plays once and holds its last frame. */
  loop?: boolean;
  /** Time scale: 1 is the recorded speed. */
  speed?: number;
  /** Seconds of cross-fade out of the clip playing now. */
  fade?: number;
  /** Where to start, in clip seconds: skips part of a long wind-up. */
  start?: number;
}

export interface Rig {
  readonly clips: readonly string[];
  /** The clip playing now. */
  readonly current: string | null;
  /** True once the clip playing now has run to its end and does not repeat. */
  readonly finished: boolean;
  /**
   * Plays a clip by name, cross-fading from the current one. Unknown names
   * change nothing and return 0; otherwise it returns how long the clip takes
   * at this speed.
   */
  play(clip: string, options?: PlayOptions): number;
  /** Changes the time scale of the clip playing now. */
  setSpeed(speed: number): void;
  /** Advances the animation to time t (seconds) and uploads the bone poses. */
  update(t: number): void;
}

const P = new THREE.Vector3(), Q = new THREE.Quaternion(), S = new THREE.Vector3(), T = new THREE.Vector3();
const M = new THREE.Matrix4(), D = new THREE.Quaternion();
const MIN_FADE = 0.04, MIN_SPEED = 0.05;

/** Loads `<name>.rig.glb` beside a model; null when the model has no skeleton. */
export async function loadRig(name: string, model: SplatModel, base = '/models'): Promise<Rig | null> {
  const { mesh, count, skin, pivot, scale } = model;
  const res = await fetch(`${base}/${name}.rig.glb`);
  // a dev server answers a missing file with the page itself
  if (!res.ok || (res.headers.get('content-type') || '').includes('html')) return null;
  if (!skin) throw new Error(`${name}.rig.glb exists but ${name}.psf carries no skin weights; convert the two together`);

  const gltf = await new GLTFLoader().parseAsync(await res.arrayBuffer(), '');
  const parser: GLTFParser = gltf.parser;
  const skeletons: THREE.Skeleton[] = await Promise.all(((parser.json.skins ?? []) as unknown[]).map((_, i) => parser.getDependency('skin', i) as Promise<THREE.Skeleton>));
  const bones = skeletons.flatMap((s) => s.bones), inverses = skeletons.flatMap((s) => s.boneInverses);
  if (bones.length === 0) return null;

  await mesh.initialized;
  const skinning = new SplatSkinning({ mesh, numSplats: count, numBones: bones.length });
  const idx = new THREE.Vector4(), w = new THREE.Vector4();
  for (let i = 0; i < count; i++) {
    idx.set(skin[i * 4], skin[i * 4 + 1], skin[i * 4 + 2], skin[i * 4 + 3]);
    w.set(skin[count * 4 + i * 4], skin[count * 4 + i * 4 + 1], skin[count * 4 + i * 4 + 2], skin[count * 4 + i * 4 + 3]).multiplyScalar(1 / 255);
    skinning.setSplatBones(i, idx, w);
  }
  skinning.skinTexture.needsUpdate = true;
  mesh.skinning = skinning;
  mesh.updateGenerator();

  // rest pose of each bone, in the same space as the splats (metres, feet at the origin)
  const rest = bones.map((_, i) => {
    M.copy(inverses[i]).invert().decompose(P, Q, S);
    return { invQuat: Q.clone().invert(), pos: P.clone().sub(pivot).multiplyScalar(scale) };
  });

  const mixer = new THREE.AnimationMixer(gltf.scene);
  const actions = new Map(gltf.animations.map((clip) => [clip.name, mixer.clipAction(clip)]));
  const durations = new Map(gltf.animations.map((clip) => [clip.name, clip.duration]));
  let current: string | null = null, lastT = 0, finished = false;
  mixer.addEventListener('finished', (event: { action: THREE.AnimationAction }) => {
    // a clip fading out may finish too; only the one asked for counts
    if (current !== null && event.action === actions.get(current)) finished = true;
  });

  return {
    clips: [...actions.keys()],
    get current() { return current; },
    get finished() { return finished; },
    play(clip, { loop = true, speed = 1, fade = 0.2, start = 0 } = {}) {
      const next = actions.get(clip), duration = durations.get(clip);
      if (!next || duration === undefined) return 0;
      next.reset();
      next.setLoop(loop ? THREE.LoopRepeat : THREE.LoopOnce, loop ? Infinity : 1);
      next.clampWhenFinished = !loop;
      next.timeScale = Math.max(MIN_SPEED, speed);
      next.time = Math.min(Math.max(start, 0), duration);
      next.fadeIn(Math.max(fade, MIN_FADE)).play();
      if (current !== null && current !== clip) actions.get(current)?.fadeOut(Math.max(fade, MIN_FADE));
      current = clip;
      finished = false;
      return (duration - next.time) / next.timeScale;
    },
    setSpeed(speed) {
      if (current !== null) actions.get(current)!.timeScale = Math.max(MIN_SPEED, speed);
    },
    update(t) {
      mixer.update(Math.max(0, t - lastT));
      lastT = t;
      gltf.scene.updateMatrixWorld(true);
      // A bone moves a point as p' = R·p + t, with R = current · rest⁻¹ and
      // t = position − R · restPosition. As a dual quaternion: real = R,
      // dual = ½ · t · R. (Spark's own setBoneQuatPos assumes bones rest at the
      // origin, so the bone texture is written directly.)
      const data = skinning.boneData;
      for (let i = 0; i < bones.length; i++) {
        bones[i].matrixWorld.decompose(P, Q, S);
        Q.multiply(rest[i].invQuat);
        P.sub(pivot).multiplyScalar(scale).sub(T.copy(rest[i].pos).applyQuaternion(Q));
        D.set(P.x, P.y, P.z, 0).multiply(Q);
        const o = i * 16;
        data[o] = Q.x; data[o + 1] = Q.y; data[o + 2] = Q.z; data[o + 3] = Q.w;
        data[o + 4] = 0.5 * D.x; data[o + 5] = 0.5 * D.y; data[o + 6] = 0.5 * D.z; data[o + 7] = 0.5 * D.w;
      }
      skinning.updateBones();
    },
  };
}
