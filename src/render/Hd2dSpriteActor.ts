import * as THREE from 'three';
import type { ActorPose, ActorSockets, HdGlbActor } from '../world/HdGlbActor';

// Marks in the trimmed illustration, measured from the bottom left.
type Mark = readonly [number, number];
interface Drawing { grip: Mark; tip: Mark; head: Mark; offhand?: Mark }
const DRAWINGS: Record<string, Drawing> = {
  ash:   { grip: [.53,.46], tip: [.98,.15], head: [.54,.88] },
  lyra:  { grip: [.72,.60], tip: [.92,.83], head: [.56,.88] },
  bram:  { grip: [.56,.47], tip: [.96,.47], head: [.50,.88] },
  silas: { grip: [.38,.45], tip: [.82,.29], head: [.65,.90], offhand: [.83,.54] },
  kael:  { grip: [.82,.66], tip: [.98,.69], head: [.52,.83] },
  sera:  { grip: [.50,.38], tip: [.85,.18], head: [.48,.88], offhand: [.23,.49] },
  boss:  { grip: [.13,.48], tip: [.78,.02], head: [.51,.87] },
  grunt: { grip: [.55,.45], tip: [.91,.60], head: [.5,.83] },
  caster:{ grip: [.69,.44], tip: [.88,.83], head: [.5,.82] },
  brute: { grip: [.61,.48], tip: [.86,.86], head: [.48,.82] },
  mia:   { grip: [.6,.48], tip: [.65,.50], head: [.5,.83] },
  // Dawnstar Citadel functional & townsfolk NPCs
  torin:  { grip: [.72,.66], tip: [.86,.88], head: [.52,.86] },
  vivian: { grip: [.74,.62], tip: [.84,.82], head: [.52,.86] },
  melle:  { grip: [.72,.52], tip: [.88,.56], head: [.50,.84] },
  orin:   { grip: [.80,.58], tip: [.86,.90], head: [.52,.86] },
  baldo:  { grip: [.78,.54], tip: [.88,.62], head: [.56,.82] },
  renn:   { grip: [.76,.54], tip: [.84,.94], head: [.44,.86] },
  lucian: { grip: [.70,.58], tip: [.84,.72], head: [.52,.86] },
  martha: { grip: [.78,.54], tip: [.84,.58], head: [.56,.84] },
  luna:   { grip: [.66,.54], tip: [.74,.62], head: [.52,.82] },
  corvin: { grip: [.76,.56], tip: [.82,.92], head: [.50,.86] },
  // Astral Rift & Act I bosses/enemies
  boss_forge_lord:       { grip: [.38,.44], tip: [.12,.48], head: [.55,.86] },
  astral_scout:          { grip: [.76,.58], tip: [.90,.46], head: [.56,.86] },
  chained_monolith:      { grip: [.34,.42], tip: [.78,.14], head: [.58,.86] },
  boss_shattered_archon: { grip: [.46,.42], tip: [.94,.08], head: [.62,.84] },
};
const ALIASES: Record<string, string> = { patrol: 'grunt', boss_warden: 'boss', boss_silas: 'silas' };
// Frame marks are pixel coordinates from the top left. All strips use the same
// ground pivot and pixels per standing height so extending a blade never moves a foot.
const CELL_WIDTH = 160, CELL_HEIGHT = 112, GROUND_Y = 101, STANDING_HEIGHT = 80;
type ThrustView = 'thrust' | 'thrustAway' | 'thrustToward';
interface MotionSheet {
  columns?: number;
  drawnBladeArc?: boolean;
  frames: Drawing[];
  clips: Partial<Record<ActorPose | ThrustView, [frameIndex: number, untilSeconds: number][]>>;
}
const sheets = import.meta.glob<MotionSheet>('./motion/*.json', { eager: true, import: 'default' });
const loader = new THREE.TextureLoader();
interface Artwork { texture: THREE.Texture; sheet?: MotionSheet }
const textures = new Map<string, { pending: Promise<Artwork>; users: number }>();
const actors = new Set<Hd2dSpriteActor>();
const world = new THREE.Vector3(), right = new THREE.Vector3(), forward = new THREE.Vector3();
const cameraUp = new THREE.Vector3();
const parentRotation = new THREE.Quaternion(), view = new THREE.Euler(0, 0, 0, 'YXZ');
const durations: Partial<Record<ActorPose, number>> = { attack: .57, thrust: .76, slam: .55, cast: .88, draw: .64, react: .42, dash: .45 };

export interface SpriteLightingEnv {
  topLight?: THREE.ColorRepresentation;
  groundBounce?: THREE.ColorRepresentation;
  fogColor?: THREE.ColorRepresentation;
  fogDensity?: number;
  exposure?: number;
  groundTintStrength?: number;
  shadowAlpha?: number;
}

// Shared scene-matched lighting uniforms updated once per frame in frameIllustratedActors().
const sharedEnvUniforms = {
  uSpriteTopLight: { value: new THREE.Color(1.02, 0.98, 0.92) },
  uSpriteGroundBounce: { value: new THREE.Color(0.62, 0.64, 0.72) },
  uSpriteFogColor: { value: new THREE.Color(0.72, 0.77, 0.84) },
  uSpriteFogDensity: { value: 0.0 },
  uSpriteExposure: { value: 0.92 },
  uSpriteGroundTintStrength: { value: 0.32 },
  uShadowAlphaScale: { value: 1.0 },
  uShadowTint: { value: new THREE.Color(0.014, 0.017, 0.028) },
  uCameraWorldPos: { value: new THREE.Vector3() },
};

/**
 * Bakes high-res painted `/art/cast/*.webp` portraits into crisp HD-2D pixel sprites
 * matching the ~80-96px standing density and 1px dark ink silhouette of `motion/*.png` strips.
 */
function pixelizeCastIllustration(id: string, sourceTex: THREE.Texture): THREE.Texture {
  const img = sourceTex.image as HTMLImageElement | ImageBitmap | HTMLCanvasElement | undefined;
  const srcW = (img as HTMLImageElement | undefined)?.naturalWidth || img?.width || 0;
  const srcH = (img as HTMLImageElement | undefined)?.naturalHeight || img?.height || 0;
  if (!img || srcW < 4 || srcH < 4 || typeof document === 'undefined') {
    sourceTex.magFilter = sourceTex.minFilter = THREE.NearestFilter;
    sourceTex.generateMipmaps = false;
    return sourceTex;
  }

  const isLargeBoss = id === 'boss' || id.startsWith('boss_') || id === 'chained_monolith';
  const targetH = isLargeBoss ? 128 : 94;
  const targetW = Math.max(16, Math.round((targetH * srcW) / srcH));

  // Two-step area-like downsample avoids harsh single-step aliasing on fine linework
  const midCanvas = document.createElement('canvas');
  midCanvas.width = targetW * 2;
  midCanvas.height = targetH * 2;
  const midCtx = midCanvas.getContext('2d')!;
  midCtx.imageSmoothingEnabled = true;
  midCtx.imageSmoothingQuality = 'high';
  midCtx.drawImage(img as CanvasImageSource, 0, 0, midCanvas.width, midCanvas.height);

  const canvas = document.createElement('canvas');
  canvas.width = targetW;
  canvas.height = targetH;
  const ctx = canvas.getContext('2d')!;
  ctx.imageSmoothingEnabled = true;
  ctx.imageSmoothingQuality = 'medium';
  ctx.drawImage(midCanvas, 0, 0, targetW, targetH);

  const imageData = ctx.getImageData(0, 0, targetW, targetH);
  const px = imageData.data;
  const total = targetW * targetH;
  const solid = new Uint8Array(total);
  const ALPHA_CUTOFF = 108;
  const QUANT_STEPS = 28;

  for (let i = 0; i < total; i++) {
    const o = i * 4;
    if (px[o + 3] >= ALPHA_CUTOFF) {
      solid[i] = 1;
      // Gently compress harsh pure-white highlights and quantize into warm pixel-art bands
      let r = px[o] / 255;
      let g = px[o + 1] / 255;
      let b = px[o + 2] / 255;
      r = (r * 0.96) / (1 + r * 0.06);
      g = (g * 0.96) / (1 + g * 0.06);
      b = (b * 0.96) / (1 + b * 0.06);
      px[o] = Math.min(246, Math.round((Math.round(r * QUANT_STEPS) / QUANT_STEPS) * 255));
      px[o + 1] = Math.min(245, Math.round((Math.round(g * QUANT_STEPS) / QUANT_STEPS) * 255));
      px[o + 2] = Math.min(246, Math.round((Math.round(b * QUANT_STEPS) / QUANT_STEPS) * 255));
      px[o + 3] = 255;
    } else {
      px[o] = px[o + 1] = px[o + 2] = px[o + 3] = 0;
    }
  }

  // Crisp 1px dark warm-ink silhouette around solid pixels + subtle inner edge tuck
  for (let y = 0; y < targetH; y++) {
    for (let x = 0; x < targetW; x++) {
      const idx = y * targetW + x;
      const o = idx * 4;
      const up = y > 0 ? solid[idx - targetW] : 0;
      const dn = y + 1 < targetH ? solid[idx + targetW] : 0;
      const lf = x > 0 ? solid[idx - 1] : 0;
      const rt = x + 1 < targetW ? solid[idx + 1] : 0;
      if (solid[idx]) {
        if (!up || !dn || !lf || !rt) {
          px[o] = Math.round(px[o] * 0.86);
          px[o + 1] = Math.round(px[o + 1] * 0.85);
          px[o + 2] = Math.round(px[o + 2] * 0.88);
        }
      } else if (up || dn || lf || rt) {
        px[o] = 24;
        px[o + 1] = 20;
        px[o + 2] = 32;
        px[o + 3] = 255;
      }
    }
  }

  ctx.putImageData(imageData, 0, 0);
  sourceTex.dispose();

  const baked = new THREE.CanvasTexture(canvas);
  baked.colorSpace = THREE.SRGBColorSpace;
  baked.magFilter = baked.minFilter = THREE.NearestFilter;
  baked.generateMipmaps = false;
  baked.needsUpdate = true;
  return baked;
}

export const TACTICS_MELEE_CONTACT_SECONDS = .15;
export const TACTICS_CAST_RELEASE_SECONDS = .28;
export const TACTICS_THRUST_RELEASE_SECONDS = .25;

// Held poses in illustration space. The contact drawing starts on the damage beat.
interface CombatFrame { until: number; reach: number; lift: number; angle: number }
const combatFrames: Partial<Record<ActorPose, CombatFrame[]>> = {
  attack: [
    { until: .06, reach: -.035, lift: -.012, angle: .045 },
    { until: TACTICS_MELEE_CONTACT_SECONDS, reach: -.08, lift: -.03, angle: .11 },
    { until: .23, reach: .13, lift: -.018, angle: -.16 },
    { until: .32, reach: .09, lift: -.025, angle: -.12 },
    { until: .42, reach: .045, lift: -.013, angle: -.06 },
    { until: .51, reach: .014, lift: -.005, angle: -.02 },
  ],
  react: [
    { until: .085, reach: -.095, lift: .01, angle: .15 },
    { until: .18, reach: -.06, lift: -.014, angle: .09 },
    { until: .29, reach: -.025, lift: -.015, angle: .035 },
    { until: .37, reach: -.008, lift: -.005, angle: .012 },
  ],
};

export function frameIllustratedActors(
  camera: THREE.PerspectiveCamera,
  night: number,
  wet: boolean,
  env?: SpriteLightingEnv,
): void {
  right.set(1, 0, 0).applyQuaternion(camera.quaternion);
  cameraUp.set(0, 1, 0).applyQuaternion(camera.quaternion);
  sharedEnvUniforms.uCameraWorldPos.value.copy(camera.position);

  const shade = wet ? 0.08 : 0;
  if (env?.topLight !== undefined) {
    sharedEnvUniforms.uSpriteTopLight.value.set(env.topLight);
  } else {
    sharedEnvUniforms.uSpriteTopLight.value.setRGB(
      1.02 - 0.34 * night - shade,
      0.98 - 0.27 * night - shade,
      0.94 - 0.08 * night,
    );
  }
  if (env?.groundBounce !== undefined) {
    sharedEnvUniforms.uSpriteGroundBounce.value.set(env.groundBounce);
  } else {
    sharedEnvUniforms.uSpriteGroundBounce.value.setRGB(
      0.66 - 0.24 * night - shade * 0.6,
      0.67 - 0.20 * night - shade * 0.5,
      0.74 - 0.10 * night,
    );
  }
  if (env?.fogColor !== undefined) {
    sharedEnvUniforms.uSpriteFogColor.value.set(env.fogColor);
  }
  sharedEnvUniforms.uSpriteFogDensity.value = env?.fogDensity ?? 0;
  sharedEnvUniforms.uSpriteExposure.value = env?.exposure ?? 0.92;
  sharedEnvUniforms.uSpriteGroundTintStrength.value = env?.groundTintStrength ?? 0.32;
  sharedEnvUniforms.uShadowAlphaScale.value = env?.shadowAlpha ?? 1.0;

  for (const actor of actors) {
    let parent: THREE.Object3D | null = actor.root;
    while (parent?.visible) parent = parent.parent;
    if (!parent && actor.root.parent) actor.faceCamera(camera);
  }
}

async function loadArtwork(id: string): Promise<Artwork> {
  const sheet = sheets['./motion/' + id + '.json'];
  if (sheet) {
    try {
      const texture = await loader.loadAsync('/art/motion/' + id + '.png');
      texture.colorSpace = THREE.SRGBColorSpace;
      texture.magFilter = texture.minFilter = THREE.NearestFilter;
      texture.generateMipmaps = false;
      return { texture, sheet };
    } catch {
      // Older/offline asset caches can still display the original illustration.
    }
  }
  const rawTexture = await loader.loadAsync('/art/cast/' + id + '.webp');
  rawTexture.colorSpace = THREE.SRGBColorSpace;
  return { texture: pixelizeCastIllustration(id, rawTexture) };
}

export async function loadIllustratedActor(name: string, height: number): Promise<HdGlbActor | null> {
  const id = ALIASES[name] ?? name;
  const drawing = DRAWINGS[id];
  if (!drawing) return null;
  let entry = textures.get(id);
  if (!entry) {
    textures.set(id, entry = { pending: loadArtwork(id), users: 0 });
  }
  entry.users++;
  const release = () => {
    if (--entry.users !== 0) return;
    textures.delete(id);
    void entry.pending.then(art => art.texture.dispose(), () => {});
  };
  try {
    const { texture, sheet } = await entry.pending;
    return new Hd2dSpriteActor(id, texture, height, drawing, release, sheet);
  } catch {
    release();
    return null;
  }
}

class Hd2dSpriteActor implements HdGlbActor {
  readonly root = new THREE.Group();
  readonly assetSource = 'illustration';
  readonly isExternalOverride = false;
  readonly clips = Object.keys(durations);
  readonly flashUniform = { value: 0 };
  readonly sockets: ActorSockets;
  private readonly frame = new THREE.Group();
  private readonly artwork: THREE.Mesh<THREE.PlaneGeometry, THREE.MeshBasicMaterial>;
  private readonly contact: THREE.Mesh<THREE.PlaneGeometry, THREE.ShaderMaterial>;
  private readonly base: THREE.BufferAttribute;
  private readonly uvMarks: [THREE.Object3D, Mark, keyof Drawing | undefined][] = [];
  private readonly gaze = new THREE.Vector3();
  private readonly recoil = new THREE.Vector3();
  private watching = false;
  private pose: ActorPose = 'idle';
  private elapsed = 0;
  private time = 0;
  private facing = 1;
  private thrustView: ThrustView = 'thrust';
  private readonly width: number;
  private frameIndex = -1;

  constructor(id: string, texture: THREE.Texture, private readonly height: number, drawing: Drawing, private readonly release: () => void, private readonly sheet?: MotionSheet) {
    this.root.name = 'Illustrated ' + id;
    const image = texture.image as { naturalWidth?: number; naturalHeight?: number; width?: number; height?: number };
    const imgW = image.naturalWidth || image.width || CELL_WIDTH;
    const imgH = image.naturalHeight || image.height || CELL_HEIGHT;
    this.width = sheet ? height * CELL_WIDTH / STANDING_HEIGHT : height * imgW / imgH;
    const planeHeight = sheet ? height * CELL_HEIGHT / STANDING_HEIGHT : height;
    const geometry = new THREE.PlaneGeometry(this.width, planeHeight, 16, 18);
    geometry.translate(0, sheet ? height * (GROUND_Y - CELL_HEIGHT / 2) / STANDING_HEIGHT : height / 2, 0);
    this.base = geometry.getAttribute('position').clone() as THREE.BufferAttribute;
    const actorHeightUniform = { value: Math.max(0.25, height) };
    const material = new THREE.MeshBasicMaterial({ map: texture, alphaTest: .44, side: THREE.DoubleSide });
    material.onBeforeCompile = shader => {
      shader.uniforms.hitFlash = this.flashUniform;
      shader.uniforms.uActorHeight = actorHeightUniform;
      shader.uniforms.uSpriteTopLight = sharedEnvUniforms.uSpriteTopLight;
      shader.uniforms.uSpriteGroundBounce = sharedEnvUniforms.uSpriteGroundBounce;
      shader.uniforms.uSpriteFogColor = sharedEnvUniforms.uSpriteFogColor;
      shader.uniforms.uSpriteFogDensity = sharedEnvUniforms.uSpriteFogDensity;
      shader.uniforms.uSpriteExposure = sharedEnvUniforms.uSpriteExposure;
      shader.uniforms.uSpriteGroundTintStrength = sharedEnvUniforms.uSpriteGroundTintStrength;
      shader.uniforms.uCameraWorldPos = sharedEnvUniforms.uCameraWorldPos;

      shader.vertexShader =
        'uniform float uActorHeight;\nuniform vec3 uCameraWorldPos;\nvarying float vSpriteH;\nvarying float vSpriteCamDist;\n' +
        shader.vertexShader.replace(
          '#include <project_vertex>',
          `#include <project_vertex>
          vSpriteH = clamp(transformed.y / uActorHeight, 0.0, 1.0);
          vec4 spriteWorldPos = modelMatrix * vec4(transformed, 1.0);
          vSpriteCamDist = distance(spriteWorldPos.xyz, uCameraWorldPos);`,
        );

      shader.fragmentShader =
        `uniform float hitFlash;
         uniform vec3 uSpriteTopLight;
         uniform vec3 uSpriteGroundBounce;
         uniform vec3 uSpriteFogColor;
         uniform float uSpriteFogDensity;
         uniform float uSpriteExposure;
         uniform float uSpriteGroundTintStrength;
         varying float vSpriteH;
         varying float vSpriteCamDist;\n` +
        shader.fragmentShader.replace(
          '#include <opaque_fragment>',
          `// Soft albedo compression so bright sprite whites sit in the same tonal range as baked surfels
           outgoingLight = (outgoingLight * uSpriteExposure) / (vec3(1.0) + outgoingLight * 0.15);
           // Foot-to-ground ambient occlusion & ground bounce color anchoring
           float footBand = 1.0 - smoothstep(0.0, 0.36, vSpriteH);
           float crownBand = smoothstep(0.45, 1.0, vSpriteH);
           float groundAo = mix(1.0, 0.66, footBand * footBand);
           vec3 verticalLight = mix(uSpriteGroundBounce, uSpriteTopLight, smoothstep(0.05, 0.82, vSpriteH));
           outgoingLight *= verticalLight * groundAo;
           outgoingLight = mix(outgoingLight, outgoingLight * 0.54 + uSpriteGroundBounce * 0.18, footBand * uSpriteGroundTintStrength);
           outgoingLight += outgoingLight * uSpriteTopLight * (crownBand * 0.08);
           // Hit flash
           outgoingLight = mix(outgoingLight, vec3(1.25, 1.06, 0.88), clamp(hitFlash, 0.0, 1.0) * 0.82);
           // Scene atmospheric fog integration
           float spriteFog = 1.0 - exp(-pow(uSpriteFogDensity * vSpriteCamDist, 2.0));
           outgoingLight = mix(outgoingLight, uSpriteFogColor, clamp(spriteFog, 0.0, 0.76));
           #include <opaque_fragment>
           gl_FragColor.a = 2.0;`,
        );
    };
    material.customProgramCacheKey = () => 'hd2d-sprite-actor-v2';
    this.artwork = new THREE.Mesh(geometry, material);
    this.artwork.castShadow = true;
    const shadow = new THREE.ShaderMaterial({
      transparent: true,
      depthWrite: false,
      polygonOffset: true,
      polygonOffsetFactor: -2,
      polygonOffsetUnits: -4,
      uniforms: {
        uShadowTint: sharedEnvUniforms.uShadowTint,
        uShadowAlphaScale: sharedEnvUniforms.uShadowAlphaScale,
      },
      vertexShader: 'varying vec2 v; void main(){v=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
      fragmentShader: `
        varying vec2 v;
        uniform vec3 uShadowTint;
        uniform float uShadowAlphaScale;
        void main() {
          vec2 d = (v - vec2(0.5, 0.48)) * vec2(1.0, 1.06);
          float r = length(d);
          float core = 1.0 - smoothstep(0.04, 0.27, r);
          float penumbra = 1.0 - smoothstep(0.10, 0.50, r);
          float a = clamp(core * 0.44 + penumbra * penumbra * 0.30, 0.0, 0.68) * uShadowAlphaScale;
          gl_FragColor = vec4(uShadowTint, a);
        }`,
    });
    this.contact = new THREE.Mesh(new THREE.PlaneGeometry(height * .82, height * .45).rotateX(-Math.PI / 2), shadow);
    this.contact.position.y = .068;
    this.contact.renderOrder = 6;
    this.root.add(this.contact);
    this.frame.add(this.artwork);
    this.root.add(this.frame);
    const mark = (uv: Mark, key?: keyof Drawing) => {
      const anchor = new THREE.Object3D();
      this.frame.add(anchor);
      this.uvMarks.push([anchor, uv, key]);
      return anchor;
    };
    const weaponBase = mark(drawing.grip, 'grip'), weaponTip = mark(drawing.tip, 'tip');
    this.sockets = { drawnBladeArc: sheet?.drawnBladeArc, head: mark(drawing.head, 'head'), weaponBase, weaponTip, cast: weaponTip,
      offhandBase: drawing.offhand && mark(drawing.offhand), offhandTip: drawing.offhand && mark([drawing.offhand[0]+.12,drawing.offhand[1]-.1]) };
    this.update(0);
    actors.add(this);
  }

  playPose(next: ActorPose, restart = false, hitFromWorld?: THREE.Vector3): void {
    if (this.pose === next && !restart) return;
    this.pose = next;
    this.elapsed = 0;
    this.recoil.set(0, 0, 0);
    this.frame.position.set(0, 0, 0);
    if (next === 'react' && hitFromWorld) {
      // Recoil only the picture. Its owning unit keeps its grid cell and guard facing.
      this.root.worldToLocal(this.recoil.copy(hitFromWorld));
      this.recoil.y = 0;
      this.recoil.normalize().multiplyScalar(-this.height * .13);
    }
    if (this.sheet?.clips[next]) this.update(0);
  }

  setGaze(target: THREE.Vector3 | null): void {
    this.watching = target !== null;
    if (target) this.gaze.copy(target);
  }

  faceCamera(camera: THREE.PerspectiveCamera): void {
    this.root.getWorldPosition(world);
    this.root.getWorldQuaternion(parentRotation);
    if (this.watching) forward.copy(this.gaze).sub(world);
    else forward.set(0,0,-1).applyQuaternion(parentRotation);
    const direction = forward.dot(right);
    const screenY = forward.dot(cameraUp);
    this.thrustView = Math.abs(direction) >= Math.abs(screenY) ? 'thrust' : screenY > 0 ? 'thrustAway' : 'thrustToward';
    if (Math.abs(direction) > .19) this.facing = Math.sign(direction);
    const dx = camera.position.x - world.x, dz = camera.position.z - world.z;
    view.set(-Math.min(.60, Math.atan2(camera.position.y-world.y, Math.hypot(dx,dz)) * .65), Math.atan2(dx,dz), 0, 'YXZ');
    this.frame.quaternion.setFromEuler(view).premultiply(parentRotation.invert());
    this.frame.scale.x = this.facing;
  }

  update(dt: number): void {
    this.time += dt;
    this.elapsed += dt;
    if (this.pose === 'react') {
      this.frame.position.copy(this.recoil).multiplyScalar(Math.max(0, 1 - this.elapsed / .24) ** 2);
    }
    const duration = durations[this.pose];
    if (duration && this.elapsed >= duration) this.playPose('idle');
    const clip = this.sheet?.clips[this.pose === 'thrust' ? this.thrustView : this.pose] ?? this.sheet?.clips[this.pose];
    const frameIndex = clip?.find(([, until]) => this.elapsed + Number.EPSILON < until)?.[0]
      ?? (this.pose === 'charge' ? clip?.at(-1)?.[0] : 0) ?? 0;
    const frameChanged = this.frameIndex !== frameIndex;
    if (this.sheet && frameChanged) {
      const uv = this.artwork.geometry.getAttribute('uv') as THREE.BufferAttribute;
      const columns = this.sheet.columns ?? this.sheet.frames.length;
      const rows = Math.ceil(this.sheet.frames.length / columns);
      for (let i = 0; i < uv.count; i++) {
        const cellU = this.base.getX(i) / this.width + .5;
        const cellV = 1 - (GROUND_Y - this.base.getY(i) * STANDING_HEIGHT / this.height) / CELL_HEIGHT;
        uv.setXY(i, (frameIndex % columns + cellU) / columns, (rows - 1 - Math.floor(frameIndex / columns) + cellV) / rows);
      }
      uv.needsUpdate = true;
      this.frameIndex = frameIndex;
    }
    // Authored frames have their own footing, weight shift and weapon silhouette.
    if (clip && this.sheet) {
      if (frameChanged || this.geometryDeformed) {
        const coords = this.artwork.geometry.getAttribute('position') as THREE.BufferAttribute;
        coords.copyArray(this.base.array);
        coords.needsUpdate = true;
        this.geometryDeformed = false;
      }
      this.placeDrawnSockets(this.sheet.frames[frameIndex]);
      return;
    }
    const moving = this.pose === 'run' || this.pose === 'walk' || this.pose === 'backstep';
    const stride = moving ? Math.sin(this.time * (this.pose === 'run' ? 13 : 8)) : 0;
    const beat = duration ? Math.sin(Math.PI * Math.min(1,this.elapsed / duration)) : 0;
    const swing = this.pose === 'dash' ? .18*beat : this.pose === 'draw' ? -.07*beat : 0;
    const lift = this.pose === 'cast' ? .07*beat : 0;
    const breath = Math.sin(this.time*2.6)*.007;
    const fall = this.pose === 'dead' ? Math.min(1,this.elapsed/.5) : 0;
    const frame = combatFrames[this.pose]?.find(frame => this.elapsed < frame.until);
    const sin = frame ? Math.sin(frame.angle) : 0;
    const cos = frame ? Math.cos(frame.angle) : 1;
    const coords = this.artwork.geometry.getAttribute('position') as THREE.BufferAttribute;
    const place = (x: number, y: number, out: THREE.Vector3) => {
      const leg = 1 - THREE.MathUtils.smoothstep(y, .03,.46);
      const side = Math.tanh(x * 12);
      const step = leg * stride * side;
      const nx = x + swing*y*y + step*.052 + fall*y*.40;
      const ny = y*(1 + breath + lift - fall*.75) + Math.max(0,step)*.063 + Math.abs(stride)*.018;
      out.set(nx*this.width, ny*this.height, 0);
      if (frame) {
        const upperBody = 1 - leg;
        const localX = x * this.width;
        const localY = (y - .46) * this.height;
        out.x += upperBody * ((cos - 1) * localX - sin * localY + frame.reach * this.height);
        out.y += upperBody * (sin * localX + (cos - 1) * localY + frame.lift * this.height);
      }
      return out;
    };
    for (let i=0; i<coords.count; i++) {
      place(this.base.getX(i)/this.width, this.base.getY(i)/this.height, world);
      coords.setXYZ(i,world.x,world.y,0);
    }
    coords.needsUpdate = true;
    this.geometryDeformed = true;
    for (const [anchor, uv, key] of this.uvMarks) {
      const pixel = key && this.sheet?.frames[0][key];
      if (pixel) place(pixel[0]/CELL_WIDTH-.5, (GROUND_Y-pixel[1])/STANDING_HEIGHT, anchor.position);
      else place(uv[0]-.5, uv[1], anchor.position);
    }
  }

  private geometryDeformed = false;

  private placeDrawnSockets(frame: Drawing): void {
    const scale = this.height / STANDING_HEIGHT;
    for (const [anchor, , key] of this.uvMarks) {
      const pixel = key && frame[key];
      if (pixel) anchor.position.set((pixel[0] - CELL_WIDTH/2)*scale, (GROUND_Y - pixel[1])*scale, 0);
    }
  }

  dispose(): void {
    if (!actors.delete(this)) return;
    this.root.removeFromParent();
    this.contact.geometry.dispose();
    this.contact.material.dispose();
    this.artwork.geometry.dispose();
    this.artwork.material.dispose();
    this.release();
  }
}
