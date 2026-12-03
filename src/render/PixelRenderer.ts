// Everything that decides how big a pixel is, and how the picture is drawn:
//
//   scene (Spark depthWrite: true + DepthTexture) ──▶ low-resolution target (2× art res)
//         ──▶ pixel pass, once per art pixel ──▶ art-resolution picture
//         ──▶ optional ImpactPostPass (shockwave / impact-frame) ──▶ artPost
//         ──▶ nearest upscaling, once per device pixel ──▶ canvas

import * as THREE from 'three';
import { SparkRenderer } from '@sparkjsdev/spark';
import { ImpactPostPass } from './ImpactPostPass';
import { PixelPass } from './PixelPass';
import { UpscalePass } from './UpscalePass';

export class PixelRenderer {
  readonly renderer: THREE.WebGLRenderer;
  readonly spark: SparkRenderer;
  /** The scene is drawn here, supersampled, with a DepthTexture attached. */
  readonly target: THREE.WebGLRenderTarget;
  /** The finished picture, one texel per art pixel. */
  readonly art: THREE.WebGLRenderTarget;
  /** Post-impact art-resolution buffer (used only when ImpactPostPass is active). */
  readonly artPost: THREE.WebGLRenderTarget;
  readonly pass = new PixelPass();
  readonly impact = new ImpactPostPass();
  private readonly upscale = new UpscalePass();

  /** Source samples per art pixel, per side. 2 = four samples per pixel. */
  readonly supersample: number;
  /** Requested size of an art pixel in CSS pixels. */
  cssPixel: number;
  artWidth = 1;
  artHeight = 1;
  /** Device pixels per art pixel: cssPixel rounded onto the device grid. */
  devicePixel = 1;
  dpr = 1;

  constructor(
    readonly canvas: HTMLCanvasElement,
    { cssPixel = 3, supersample = 2 } = {},
  ) {
    THREE.ColorManagement.enabled = false;
    this.cssPixel = cssPixel;
    this.supersample = supersample >= 2 ? 2 : 1;

    this.renderer = new THREE.WebGLRenderer({ canvas, antialias: false, alpha: false, stencil: false, powerPreference: 'high-performance' });
    this.renderer.outputColorSpace = THREE.LinearSRGBColorSpace;
    this.renderer.setPixelRatio(1);
    this.renderer.autoClear = false;
    this.renderer.info.autoReset = false;

    // depthWrite: true lets arena pillars & floor write depth so 3D VFX billboards
    // and ground telegraphs depth-test cleanly against the baked splat geometry.
    this.spark = new SparkRenderer({ renderer: this.renderer, depthWrite: true });
    this.spark.falloff = 0;
    this.spark.maxStdDev = 1.5;
    this.spark.preBlurAmount = 0;
    this.spark.blurAmount = 0;

    const filtering = { minFilter: THREE.NearestFilter, magFilter: THREE.NearestFilter, stencilBuffer: false } as const;
    const depthTexture = new THREE.DepthTexture(1, 1, THREE.UnsignedIntType);
    this.target = new THREE.WebGLRenderTarget(1, 1, {
      ...filtering,
      type: THREE.HalfFloatType,
      depthBuffer: true,
      depthTexture,
    });
    this.art = new THREE.WebGLRenderTarget(1, 1, { ...filtering, type: THREE.UnsignedByteType, depthBuffer: false });
    this.artPost = new THREE.WebGLRenderTarget(1, 1, { ...filtering, type: THREE.UnsignedByteType, depthBuffer: false });
  }

  /** Fits the art grid to the window. Call on start and on resize. */
  resize(): void {
    this.dpr = Math.min(window.devicePixelRatio || 1, 3);
    this.devicePixel = Math.max(1, Math.round(this.cssPixel * this.dpr));
    const cssSize = this.devicePixel / this.dpr;
    this.artWidth = Math.max(1, Math.ceil(window.innerWidth / cssSize));
    this.artHeight = Math.max(1, Math.ceil(window.innerHeight / cssSize));

    this.renderer.setSize(this.artWidth * this.devicePixel, this.artHeight * this.devicePixel, false);
    this.canvas.style.width = `${this.artWidth * cssSize}px`;
    this.canvas.style.height = `${this.artHeight * cssSize}px`;

    this.target.setSize(this.artWidth * this.supersample, this.artHeight * this.supersample);
    this.art.setSize(this.artWidth, this.artHeight);
    this.artPost.setSize(this.artWidth, this.artHeight);
    this.pass.setSizes(this.artWidth, this.artHeight, this.supersample);
    this.impact.setAspect(this.artWidth / Math.max(this.artHeight, 1));
    this.upscale.setScale(this.devicePixel);
  }

  setCrisp(on: boolean): void {
    this.spark.falloff = on ? 0 : 1;
    this.spark.maxStdDev = on ? 1.5 : Math.sqrt(8);
    this.spark.preBlurAmount = on ? 0 : 0.3;
    this.spark.blurAmount = on ? 0 : 0.3;
    this.pass.setCrisp(on);
  }

  /** Starts a frame: the scene is drawn into the low-resolution target. */
  begin(): void {
    this.renderer.info.reset();
    this.renderer.setRenderTarget(this.target);
    this.renderer.setClearColor(0x000000, 0);
    this.renderer.clear(true, true, false);
  }

  /** Ends the frame: pixel pass → optional optical impact pass → nearest upscale. */
  end(): void {
    this.renderer.setRenderTarget(this.art);
    this.pass.render(this.renderer, this.target.texture);

    let finalTex = this.art.texture;
    if (this.impact.active) {
      this.renderer.setRenderTarget(this.artPost);
      this.impact.render(this.renderer, this.art.texture);
      finalTex = this.artPost.texture;
    }

    this.renderer.setRenderTarget(null);
    this.upscale.render(this.renderer, finalTex);
  }

  dispose(): void {
    this.spark.dispose();
    this.target.depthTexture?.dispose();
    this.target.dispose();
    this.art.dispose();
    this.artPost.dispose();
    this.pass.dispose();
    this.impact.dispose();
    this.upscale.dispose();
    this.renderer.dispose();
  }
}
