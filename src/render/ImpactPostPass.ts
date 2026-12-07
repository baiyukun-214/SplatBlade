// Optical VFX Post-Processing Pass adapted from threejs-aaa-vfx-builder (MIT).
// Runs at art-pixel resolution (between PixelPass and UpscalePass) so shockwaves,
// chromatic aberration, radial flash, and 1-3 frame anime impact cuts stay crisp
// on the exact pixel-art grid. Zero-cost skip when dormant.

import * as THREE from 'three';

const _projTmp = new THREE.Vector3();

export class ImpactPostPass {
  readonly uniforms = {
    tDiffuse: { value: null as THREE.Texture | null },
    tDepth: { value: null as THREE.DepthTexture | null },
    uFocus: { value: 0 },
    uClip: { value: new THREE.Vector2(0.5, 260) },
    uArtPixel: { value: new THREE.Vector2(1, 1) },
    uTime: { value: 0 },
    uAspect: { value: 16 / 9 },
    uTargetUV: { value: new THREE.Vector2(0.5, 0.5) },
    uImpactFrame: { value: 0 },
    uImpactMode: { value: 1 },
    uImpactAngle: { value: -0.45 },
    uColorWash: { value: 0 },
    uWashColorA: { value: new THREE.Color('#d8484e') },
    uWashColorB: { value: new THREE.Color('#ecc453') },
    uChroma: { value: 0 },
    uFlash: { value: 0 },
    uShockwaveProgress: { value: 0 },
    uShockwaveStrength: { value: 0 },
    uHeatHaze: { value: 0 },
    uCineGrade: { value: 0 },
    uVignette: { value: 0.42 },
    uGrain: { value: 0.045 },
  };

  private readonly material = new THREE.ShaderMaterial({
    uniforms: this.uniforms,
    depthTest: false,
    depthWrite: false,
    vertexShader: /* glsl */ `
      varying vec2 vUv;
      void main() {
        vUv = uv;
        gl_Position = vec4(position.xy, 0.0, 1.0);
      }
    `,
    fragmentShader: /* glsl */ `
      precision highp float;
      uniform sampler2D tDiffuse;
      uniform sampler2D tDepth;
      uniform float uFocus;
      uniform vec2 uClip;
      uniform vec2 uArtPixel;
      uniform float uTime;
      uniform float uAspect;
      uniform vec2 uTargetUV;
      uniform float uImpactFrame;
      uniform float uImpactMode;
      uniform float uImpactAngle;
      uniform float uColorWash;
      uniform vec3 uWashColorA;
      uniform vec3 uWashColorB;
      uniform float uChroma;
      uniform float uFlash;
      uniform float uShockwaveProgress;
      uniform float uShockwaveStrength;
      uniform float uHeatHaze;
      uniform float uCineGrade;
      uniform float uVignette;
      uniform float uGrain;
      varying vec2 vUv;

      float sq(float x) { return x * x; }

      float hash11(float p) {
        p = fract(p * 0.1031);
        p *= p + 33.33;
        p *= p + p;
        return fract(p);
      }

      float angularNoise(float ang, float freq, float seed) {
        float x = (ang / 6.2831853 + 0.5) * freq;
        float i = floor(x);
        float f = fract(x);
        float u = f * f * (3.0 - 2.0 * f);
        float a = hash11(mod(i, freq) + seed * 37.0);
        float b = hash11(mod(i + 1.0, freq) + seed * 37.0);
        return mix(a, b, u);
      }

      float speedLines(float ang, float r, float seed) {
        float l1 = angularNoise(ang, 120.0, 2.0 + seed);
        float l2 = angularNoise(ang, 220.0, 8.0 + seed);
        float base = clamp(l1 * 0.5 + l2 * 0.65, 0.0, 1.0);
        return pow(max(0.0001, base), 3.0) * smoothstep(0.12, 0.36, r);
      }

      vec3 sceneColor(vec2 uv) {
        vec3 color = texture2D(tDiffuse, uv).rgb;
        if (uFocus <= 0.0) return color;
        float depth = texture2D(tDepth, uv).x;
        float distance = uClip.x * uClip.y / mix(uClip.y, uClip.x, depth);
        float nearSoft = smoothstep(0.35, 1.35, uFocus - distance);
        float farSoft = smoothstep(1.4, 6.5, abs(distance - uFocus));
        float blur = max(nearSoft * 0.75, farSoft);
        if (blur <= 0.0) return color;
        float spanScale = 1.0 + (3.0 + 2.5 * uCineGrade) * blur;
        vec2 span = uArtPixel * spanScale;
        vec3 surrounding = texture2D(tDiffuse, uv + vec2(span.x, 0.0)).rgb +
                           texture2D(tDiffuse, uv - vec2(span.x, 0.0)).rgb +
                           texture2D(tDiffuse, uv + vec2(0.0, span.y)).rgb +
                           texture2D(tDiffuse, uv - vec2(0.0, span.y)).rgb +
                           texture2D(tDiffuse, uv + span).rgb +
                           texture2D(tDiffuse, uv - span).rgb;
        return mix(color, surrounding / 6.0, blur * (0.5 + 0.22 * uCineGrade));
      }

      void main() {
        float activeSum = uImpactFrame + uColorWash + uChroma + uFlash + uShockwaveStrength + uHeatHaze + uCineGrade + uFocus;
        if (activeSum <= 0.001) {
          gl_FragColor = vec4(texture2D(tDiffuse, vUv).rgb, 1.0);
          return;
        }

        vec2 uv = vUv;
        vec2 toTarget = uv - uTargetUV;
        vec2 toAspect = vec2(toTarget.x * uAspect, toTarget.y);
        float r = length(toAspect);
        float ang = atan(toAspect.y, toAspect.x);
        vec2 radDir = (r > 1e-4) ? (toTarget / max(length(toTarget), 1e-4)) : vec2(0.0);

        // 1. Expanding radial optical shockwave refraction
        float shockCa = 0.0;
        if (uShockwaveStrength > 0.001 && uShockwaveProgress > 0.001 && uShockwaveProgress < 0.999) {
          float waveR = uShockwaveProgress * 1.15;
          float distWave = r - waveR;
          float bandArg = distWave / 0.068;
          float waveBand = exp(-(bandArg * bandArg));
          float fadeWave = (1.0 - uShockwaveProgress) * uShockwaveStrength;
          uv += radDir * sin(distWave * 40.0) * waveBand * 0.026 * fadeWave;
          shockCa = waveBand * fadeWave * 0.015;
        }

        // 2. Localized thermal heat-haze shimmer
        if (uHeatHaze > 0.001) {
          float heatMask = exp(-r * r * 5.2) * uHeatHaze;
          float hX = sin(uv.y * 54.0 - uTime * 14.0 + uv.x * 16.0);
          float hY = cos(uv.x * 42.0 - uTime * 11.5);
          uv += vec2(hX, hY) * 0.004 * heatMask;
        }

        // 3. Radial chromatic aberration
        float totalCa = uChroma + shockCa;
        vec3 col;
        if (totalCa > 0.0005) {
          vec2 caOff = radDir * totalCa;
          col.r = texture2D(tDiffuse, clamp(uv + caOff, 0.001, 0.999)).r;
          col.g = texture2D(tDiffuse, clamp(uv, 0.001, 0.999)).g;
          col.b = texture2D(tDiffuse, clamp(uv - caOff, 0.001, 0.999)).b;
        } else {
          col = sceneColor(clamp(uv, 0.001, 0.999));
        }

        // 4. Color wash & radial flash
        if (uColorWash > 0.001) {
          vec3 wash = mix(uWashColorA, uWashColorB, smoothstep(0.1, 0.9, vUv.x + vUv.y * 0.35));
          col = mix(col, col * wash * 1.35 + wash * 0.14, clamp(uColorWash, 0.0, 0.85));
        }
        if (uFlash > 0.001) {
          float radialFlash = exp(-r * r * 2.2) * uFlash;
          col += mix(uWashColorB, vec3(1.0), 0.55) * radialFlash * 0.85;
        }

        // 5. 1-3 frame anime graphic impact cuts
        if (uImpactFrame > 0.001) {
          float lum = dot(col, vec3(0.299, 0.587, 0.114));
          float lines = speedLines(ang, r, floor(uImpactMode + 0.5));
          vec3 impactCol = col;
          if (uImpactMode < 0.5) {
            // Mode 0: Radial dial burst
            float dial = exp(-sq((r - 0.34) * 38.0)) + exp(-sq((r - 0.44) * 32.0));
            float ink = step(0.38, 1.0 - lum);
            impactCol = mix(vec3(0.04, 0.04, 0.07), uWashColorB, ink) + uWashColorA * (dial + lines * 0.9);
          } else if (uImpactMode < 1.5) {
            // Mode 1: Diagonal dimension-cut slash inversion
            float ca = cos(uImpactAngle), sa = sin(uImpactAngle);
            vec2 rot = vec2(toAspect.x * ca - toAspect.y * sa, toAspect.x * sa + toAspect.y * ca);
            float cut = exp(-abs(rot.y) * 50.0);
            float sideInvert = step(0.0, rot.y);
            vec3 hi = mix(vec3(0.04, 0.02, 0.04), uWashColorA, step(0.32, lum));
            impactCol = mix(hi, 1.0 - hi, sideInvert * 0.72) + vec3(1.0) * cut * 1.7 + uWashColorB * lines * 0.8;
          } else {
            // Mode 2: Pitch-black eclipse corona
            float sun = 1.0 - smoothstep(0.16, 0.2, r);
            float corona = exp(-sq((r - 0.21) * 18.0)) * (1.2 + lines * 2.0);
            impactCol = mix(vec3(0.03, 0.02, 0.04), uWashColorA * 1.4, corona + lines * 0.7) * (1.0 - sun);
          }
          col = mix(col, impactCol, clamp(uImpactFrame, 0.0, 1.0));
        }

        // Cinematic morning-mist grade: cool shadows, soft gold mids, vignette, grain.
        if (uCineGrade > 0.001) {
          float luma = dot(col, vec3(0.299, 0.587, 0.114));
          vec3 cool = mix(col, vec3(0.55, 0.64, 0.78) * luma, 0.28);
          vec3 warm = mix(cool, cool * vec3(1.08, 1.02, 0.92), smoothstep(0.22, 0.7, luma));
          col = mix(col, warm, uCineGrade);
          col = mix(col, col * col * (3.0 - 2.0 * col), 0.08 * uCineGrade);
          float vig = smoothstep(0.95, 0.15, length((vUv - 0.5) * vec2(uAspect, 1.0)));
          col *= mix(1.0, vig, uVignette * uCineGrade);
          float g = hash11(dot(vUv * 1100.0, vec2(12.7, 45.1)) + uTime * 0.7);
          col += (g - 0.5) * uGrain * uCineGrade;
        }

        gl_FragColor = vec4(col, 1.0);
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

  get active(): boolean {
    const u = this.uniforms;
    if (u.uFocus.value > 0 || u.uCineGrade.value > 0.001) return true;
    return (
      u.uImpactFrame.value +
        u.uColorWash.value +
        u.uChroma.value +
        u.uFlash.value +
        u.uShockwaveStrength.value +
        u.uHeatHaze.value >
      0.001
    );
  }

  setAspect(aspect: number): void {
    this.uniforms.uAspect.value = aspect;
  }

  setFocus(distance: number, camera: THREE.PerspectiveCamera, depth: THREE.DepthTexture | null, width: number, height: number): void {
    this.uniforms.uFocus.value = depth ? distance : 0;
    this.uniforms.uClip.value.set(camera.near, camera.far);
    this.uniforms.uArtPixel.value.set(1 / width, 1 / height);
    this.uniforms.tDepth.value = depth;
  }

  /** 0..1 prologue / cutscene film look (vignette, grade, grain). Fades with gameplay. */
  setCinematicGrade(amount: number, time = 0): void {
    this.uniforms.uCineGrade.value = Math.max(0, Math.min(1, amount));
    this.uniforms.uTime.value = time;
  }

  setTargetWorldPos(worldPos: THREE.Vector3, camera: THREE.Camera): boolean {
    _projTmp.copy(worldPos).project(camera);
    if (_projTmp.z > 1.0) return false;
    this.uniforms.uTargetUV.value.set(_projTmp.x * 0.5 + 0.5, _projTmp.y * 0.5 + 0.5);
    return true;
  }

  reset(): void {
    const u = this.uniforms;
    u.uImpactFrame.value = 0;
    u.uColorWash.value = 0;
    u.uChroma.value = 0;
    u.uFlash.value = 0;
    u.uShockwaveProgress.value = 0;
    u.uShockwaveStrength.value = 0;
    u.uHeatHaze.value = 0;
    u.uCineGrade.value = 0;
  }

  render(renderer: THREE.WebGLRenderer, texture: THREE.Texture): void {
    this.uniforms.tDiffuse.value = texture;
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
