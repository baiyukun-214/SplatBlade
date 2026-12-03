// Scales the art-resolution picture up to the canvas with nearest sampling:
// each art pixel becomes a square of `scale` device pixels.
//
// This is the only per-device-pixel work in the frame, and it is one texel
// fetch. The pixel pass itself runs once per art pixel (see PixelRenderer).

import * as THREE from 'three';

export class UpscalePass {
  private readonly uniforms = {
    source: { value: null as THREE.Texture | null },
    scale: { value: 1 },
  };

  private readonly material = new THREE.ShaderMaterial({
    uniforms: this.uniforms,
    glslVersion: THREE.GLSL3,
    depthTest: false,
    depthWrite: false,
    vertexShader: /* glsl */ `
      void main() {
        gl_Position = vec4(position.xy, 0.0, 1.0);
      }
    `,
    fragmentShader: /* glsl */ `
      precision highp float;
      uniform sampler2D source;
      uniform float scale;
      out vec4 fragColor;

      void main() {
        fragColor = texelFetch(source, ivec2(floor(gl_FragCoord.xy / scale)), 0);
      }
    `,
  });

  private readonly scene = new THREE.Scene();
  private readonly camera = new THREE.Camera();

  constructor() {
    const quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), this.material);
    quad.frustumCulled = false;
    this.scene.add(quad);
  }

  /** Device pixels per art pixel. */
  setScale(scale: number): void {
    this.uniforms.scale.value = scale;
  }

  render(renderer: THREE.WebGLRenderer, texture: THREE.Texture): void {
    this.uniforms.source.value = texture;
    renderer.render(this.scene, this.camera);
  }

  dispose(): void {
    this.material.dispose();
    this.scene.traverse((o) => {
      const mesh = o as THREE.Mesh;
      if (mesh.geometry) mesh.geometry.dispose();
    });
  }
}
