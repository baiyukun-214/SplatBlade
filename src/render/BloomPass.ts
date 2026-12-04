import * as THREE from 'three';

/** Extracts HDR highlights and blurs them on two small, depth-free targets. */
export class BloomPass {
  private readonly highlights = new THREE.WebGLRenderTarget(1, 1, {
    type: THREE.HalfFloatType,
    minFilter: THREE.LinearFilter,
    magFilter: THREE.LinearFilter,
    depthBuffer: false,
  });
  private readonly scratch = this.highlights.clone();
  private readonly uniforms = {
    source: { value: null as THREE.Texture | null },
    sampleStep: { value: new THREE.Vector2() },
    extract: { value: true },
  };
  private readonly material = new THREE.ShaderMaterial({
    uniforms: this.uniforms,
    glslVersion: THREE.GLSL3,
    toneMapped: false,
    depthTest: false,
    depthWrite: false,
    vertexShader: /* glsl */ `
      out vec2 vUv;
      void main() {
        vUv = uv;
        gl_Position = vec4(position.xy, 0.0, 1.0);
      }
    `,
    fragmentShader: /* glsl */ `
      uniform sampler2D source;
      uniform vec2 sampleStep;
      uniform bool extract;
      in vec2 vUv;
      out vec4 fragColor;

      vec3 highlight(vec2 uv) {
        vec3 color = max(texture(source, uv).rgb, vec3(0.0));
        float intensity = max(color.r, max(color.g, color.b));
        // Soft threshold keeps a warm or cool emissive highlight from clipping at the edge.
        float weight = smoothstep(0.85, 1.7, intensity);
        return color * weight;
      }

      void main() {
        vec3 color;
        if (extract) {
          vec2 offset = sampleStep * 0.25;
          color = (highlight(vUv + offset) + highlight(vUv - offset)
            + highlight(vUv + vec2(offset.x, -offset.y))
            + highlight(vUv + vec2(-offset.x, offset.y))) * 0.25;
        } else {
          // Linear sampling combines adjacent Gaussian taps.
          vec2 nearTap = sampleStep * 1.384615;
          vec2 farTap = sampleStep * 3.230769;
          color = texture(source, vUv).rgb * 0.227027;
          color += (texture(source, vUv + nearTap).rgb + texture(source, vUv - nearTap).rgb) * 0.316216;
          color += (texture(source, vUv + farTap).rgb + texture(source, vUv - farTap).rgb) * 0.070270;
        }
        fragColor = vec4(color, 1.0);
      }
    `,
  });
  private readonly scene = new THREE.Scene();
  private readonly camera = new THREE.Camera();
  private readonly quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), this.material);

  constructor() {
    this.quad.frustumCulled = false;
    this.scene.add(this.quad);
  }

  resize(width: number, height: number): void {
    const scale = Math.min(0.5, 640 / Math.max(width, height));
    const bloomWidth = Math.max(1, Math.ceil(width * scale));
    const bloomHeight = Math.max(1, Math.ceil(height * scale));
    this.highlights.setSize(bloomWidth, bloomHeight);
    this.scratch.setSize(bloomWidth, bloomHeight);
  }

  render(renderer: THREE.WebGLRenderer, source: THREE.Texture): THREE.Texture {
    const stepX = 1 / this.highlights.width;
    const stepY = 1 / this.highlights.height;
    this.uniforms.extract.value = true;
    this.uniforms.sampleStep.value.set(stepX, stepY);
    this.draw(renderer, source, this.highlights);

    this.uniforms.extract.value = false;
    this.uniforms.sampleStep.value.set(stepX, 0);
    this.draw(renderer, this.highlights.texture, this.scratch);

    this.uniforms.sampleStep.value.set(0, stepY);
    this.draw(renderer, this.scratch.texture, this.highlights);
    return this.highlights.texture;
  }

  private draw(renderer: THREE.WebGLRenderer, source: THREE.Texture, target: THREE.WebGLRenderTarget): void {
    this.uniforms.source.value = source;
    this.material.uniformsNeedUpdate = true;
    renderer.setRenderTarget(target);
    renderer.render(this.scene, this.camera);
  }

  dispose(): void {
    this.highlights.dispose();
    this.scratch.dispose();
    this.material.dispose();
    this.quad.geometry.dispose();
  }
}
