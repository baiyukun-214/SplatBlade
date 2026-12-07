// Renders any patch-gg/pixelfx module onto a camera-facing 3D Billboard using
// a NearestFilter DataTexture (zero DOM canvas overhead).
//
// Alignment modes:
//   - 'center': centers the sprite around the anchor point in 3D (best for slashes
//     & airborne hit sparks so they never drift sideways when facing N/S/E/W).
//   - 'ground': pins the sprite's pixelfx origin (ox, oy) onto the ground anchor
//     along world-Y so floor slams stay locked on top of GroundTelegraph circles.

import * as THREE from 'three';
import {
  clearFrame,
  composite,
  createFrame,
  createFx,
  type PixelFxFrame,
  type PixelFxInstance,
  type PixelFxModule,
} from '../vendor/pixelfx/core/fx.js';
import { getElementalLutTexture, type ElementalLutId } from './PixelLutPalettes';

export interface PixelFxBillboardOptions {
  /** World-space width in metres per pixel (default 0.032). */
  worldPerPixel?: number;
  /** Flip horizontally (mirror left/right). */
  flip?: boolean;
  /** How to align the sprite relative to `position`. Default: 'center'. */
  align?: 'center' | 'ground';
  /** Extra world-space Y offset applied after alignment. */
  yOffset?: number;
  /** Extra options passed straight to pixelfx createFx() (palette, seed, etc.). */
  fxOptions?: Record<string, unknown>;
  /** Additive light buffer intensity multiplier. */
  lightK?: number;
  /** Render order above splats. */
  renderOrder?: number;
  /** Optional explicit lifetime in seconds (required for looping fx like fire-tornado). */
  maxDuration?: number;
  /** Optional 1D elemental LUT recolor (fire, ice, lightning, holy, poison, shadow, astral). */
  lut?: ElementalLutId;
}

const SHARED_PLANE = new THREE.PlaneGeometry(1, 1);

export class PixelFxBillboard {
  readonly mesh: THREE.Mesh;
  private readonly fx: PixelFxInstance;
  private readonly frame: PixelFxFrame;
  private readonly rgba: Uint8Array;
  private readonly texture: THREE.DataTexture;
  private readonly material: THREE.ShaderMaterial;
  private readonly lightK: number;
  private readonly align: 'center' | 'ground';
  private readonly worldOffsetY: number;
  private readonly anchor = new THREE.Vector3();
  private readonly maxDuration: number | null;
  private age = 0;

  constructor(mod: PixelFxModule, position: THREE.Vector3, opts: PixelFxBillboardOptions = {}) {
    const [w, h] = mod.meta.size ?? [128, 128];
    const [ox, oy] = mod.meta.origin ?? [w / 2, h / 2];
    const scale = opts.worldPerPixel ?? 0.032;

    this.lightK = opts.lightK ?? 1.2;
    this.align = opts.align ?? 'center';
    this.maxDuration = opts.maxDuration ?? null;
    this.frame = createFrame(w, h, -ox, -oy);
    this.rgba = new Uint8Array(w * h * 4);
    this.fx = createFx(mod, {
      ...(opts.fxOptions ?? {}),
      flip: opts.flip ?? false,
    });

    this.texture = new THREE.DataTexture(this.rgba, w, h, THREE.RGBAFormat);
    this.texture.minFilter = THREE.NearestFilter;
    this.texture.magFilter = THREE.NearestFilter;
    this.texture.generateMipmaps = false;
    this.texture.flipY = true;
    this.texture.needsUpdate = true;

    const lutTex = opts.lut ? getElementalLutTexture(opts.lut) : null;
    this.material = new THREE.ShaderMaterial({
      uniforms: {
        uTex: { value: this.texture },
        uLut: { value: lutTex ?? this.texture },
        uUseLut: { value: lutTex ? 1.0 : 0.0 },
      },
      transparent: true,
      depthTest: true,
      depthWrite: false,
      side: THREE.DoubleSide,
      premultipliedAlpha: true,
      blending: THREE.CustomBlending,
      blendEquation: THREE.AddEquation,
      blendSrc: THREE.OneFactor,
      blendDst: THREE.OneMinusSrcAlphaFactor,
      vertexShader: /* glsl */ `
        varying vec2 vUv;
        void main() {
          vUv = uv;
          gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
        }
      `,
      fragmentShader: /* glsl */ `
        precision highp float;
        uniform sampler2D uTex;
        uniform sampler2D uLut;
        uniform float uUseLut;
        varying vec2 vUv;
        void main() {
          vec4 c = texture2D(uTex, vUv);
          if (c.a < 0.08) discard;
          vec3 col = c.rgb;
          if (uUseLut > 0.5) {
            float lum = clamp(dot(col, vec3(0.299, 0.587, 0.114)), 0.0, 1.0);
            col = texture2D(uLut, vec2(lum, 0.5)).rgb;
          }
          float a = c.a > 0.72 ? 1.0 : c.a;
          vec3 lin = pow(max(col, vec3(0.0)), vec3(2.2));
          gl_FragColor = vec4(lin * a, a);
        }
      `,
    });

    this.mesh = new THREE.Mesh(SHARED_PLANE, this.material);
    this.mesh.scale.set(w * scale, h * scale, 1);
    this.mesh.renderOrder = opts.renderOrder ?? 20;
    this.mesh.frustumCulled = false;

    // Ground-aligned effects shift along the camera's local UP vector by
    // (oy - h * 0.5) * scale so pixel (ox, oy) projects dead-center onto the
    // exact 3D grid tile regardless of camera pitch or orbit angle!
    this.worldOffsetY = (this.align === 'ground' ? (oy - h * 0.5) * scale : 0) + (opts.yOffset ?? 0);
    this.anchor.copy(position);
    this.mesh.position.set(position.x, position.y + this.worldOffsetY, position.z);

    this.rasterize();
  }

  get done(): boolean {
    if (this.maxDuration !== null && this.age >= this.maxDuration) return true;
    return this.fx.done();
  }

  setPosition(pos: THREE.Vector3): void {
    this.anchor.copy(pos);
    this.mesh.position.set(this.anchor.x, this.anchor.y + this.worldOffsetY, this.anchor.z);
  }

  update(dt: number, camera: THREE.Camera): void {
    this.age += dt;
    this.fx.update(dt);
    this.rasterize();
    this.mesh.quaternion.copy(camera.quaternion);
    if (this.align === 'ground') {
      const camUp = new THREE.Vector3(0, 1, 0).applyQuaternion(camera.quaternion);
      this.mesh.position.copy(this.anchor).addScaledVector(camUp, this.worldOffsetY);
    } else {
      this.mesh.position.set(this.anchor.x, this.anchor.y + this.worldOffsetY, this.anchor.z);
    }
  }

  dispose(): void {
    this.texture.dispose();
    this.material.dispose();
  }

  private rasterize(): void {
    clearFrame(this.frame);
    this.fx.draw(this.frame);
    composite(this.frame, this.rgba, null, this.lightK);
    this.texture.needsUpdate = true;
  }
}
