// The pixel pass: turns a small, supersampled render of hard-edged splats into
// pixel art, with dual contact shadows (hero + boss), palette voting, ink
// outlines, and a Bayer-dithered arcane night-void backdrop.

import * as THREE from 'three';
import { hexToRgb } from '../palette';

const MAX_COLOURS = 64;
const SOLID_ALPHA = 0.95;

export class PixelPass {
  private readonly uniforms = {
    source: { value: null as THREE.Texture | null },
    bloomSource: { value: null as THREE.Texture | null },
    bloomOn: { value: false },
    explorationBloomStrength: { value: 0.22 },
    filmicOn: { value: false },
    lowRes: { value: new THREE.Vector2(1, 1) },
    ss: { value: 2 },
    outline: { value: 1 },
    palette: { value: Array.from({ length: MAX_COLOURS }, () => new THREE.Vector3()) },
    paletteSize: { value: 0 },
    surfaceSize: { value: 0 },
    background: { value: new THREE.Vector3() },
    quantise: { value: 1 },
    crisp: { value: 1 },
    shadow: { value: new THREE.Vector4(0.5, 0.5, 0.1, 0.06) },
    shadowOn: { value: 1 },
    bossShadow: { value: new THREE.Vector4(0.5, 0.5, 0.1, 0.06) },
    bossShadowOn: { value: 0 },
    uTime: { value: 0 },
    uYaw: { value: 0 },
    uSky: { value: 1 },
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
      precision highp float;
      uniform sampler2D source;
      uniform sampler2D bloomSource;
      uniform bool bloomOn, filmicOn;
      uniform float explorationBloomStrength;
      uniform vec2 lowRes;
      uniform float quantise, crisp, ss, outline;
      uniform vec3 palette[${MAX_COLOURS}];
      uniform int paletteSize, surfaceSize;
      uniform vec3 background;
      uniform vec4 shadow;
      uniform float shadowOn;
      uniform vec4 bossShadow;
      uniform float bossShadowOn;
      uniform float uTime, uYaw, uSky;
      in vec2 vUv;
      out vec4 fragColor;

      #include <tonemapping_pars_fragment>

      bool useFilmic() {
        return filmicOn && quantise < 0.5;
      }

      vec3 workingColor(vec3 displayColor) {
        return useFilmic() ? sRGBTransferEOTF(vec4(displayColor, 1.0)).rgb : displayColor;
      }

      vec4 texel(vec2 t) {
        vec4 s = texture(source, (t + 0.5) / (lowRes * ss));
        if (useFilmic()) return s;
        if (s.a > 1.5) return vec4(pow(max(s.rgb, vec3(0.0)), vec3(1.0 / 2.2)), s.a);
        if (s.a > 0.0) s.rgb = pow(max(s.rgb / s.a, vec3(0.0)), vec3(1.0 / 2.2)) * s.a;
        return s;
      }

      float coverage(vec2 cell) {
        if (cell.x < 0.0 || cell.y < 0.0 || cell.x >= lowRes.x || cell.y >= lowRes.y) return 1.0;
        if (ss < 1.5) return step(${SOLID_ALPHA}, texel(cell).a);
        vec2 t = cell * 2.0;
        return 0.25 * (step(${SOLID_ALPHA}, texel(t).a) + step(${SOLID_ALPHA}, texel(t + vec2(1.0, 0.0)).a)
                     + step(${SOLID_ALPHA}, texel(t + vec2(0.0, 1.0)).a) + step(${SOLID_ALPHA}, texel(t + vec2(1.0, 1.0)).a));
      }

      int nearest(vec3 c, bool solid) {
        int best = 0; float bd = 1e9;
        for (int i = 0; i < ${MAX_COLOURS}; i++) {
          if (i >= surfaceSize) break;
          if (solid && paletteSize > 1 && distance(palette[i], background) < 0.004) continue;
          vec3 e = c - palette[i];
          vec3 w = e * vec3(0.30, 0.59, 0.11);
          float d = dot(w, w) + 0.25 * dot(e, e);
          if (d < bd) { bd = d; best = i; }
        }
        return best;
      }

      vec3 oklab(vec3 c) {
        c = pow(max(c, 0.0), vec3(2.2));
        vec3 lms = pow(vec3(0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b,
                            0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b,
                            0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b) + 1e-9, vec3(1.0 / 3.0));
        return vec3(0.2104542553 * lms.x + 0.793617785 * lms.y - 0.0040720468 * lms.z,
                    1.9779984951 * lms.x - 2.428592205 * lms.y + 0.4505937099 * lms.z,
                    0.0259040371 * lms.x + 0.7827717662 * lms.y - 0.8086757662 * lms.z);
      }
      vec2 hueDir(vec3 lab) { return lab.yz / (length(lab.yz) + 0.035); }

      vec3 haze(vec3 light, float a) {
        if (a < 0.3) return background;
        vec3 t = oklab(mix(background, light, min(1.0, a * 1.6)));
        vec2 h = hueDir(oklab(light));
        vec3 best = background; float bd = 1e9;
        for (int i = 0; i < ${MAX_COLOURS}; i++) {
          if (i >= paletteSize) break;
          vec3 p = oklab(palette[i]), e = t - p;
          vec2 dh = hueDir(p) - h;
          bool bg = distance(palette[i], background) < 0.004;
          float d = 1.4 * e.x * e.x + dot(e.yz, e.yz) + (bg ? 0.0 : 0.12 * dot(dh, dh));
          if (d < bd) { bd = d; best = palette[i]; }
        }
        return best;
      }

      vec3 ink(vec3 body) {
        vec3 tone = body * 0.64;
        tone = min(vec3(1.0), tone * max(1.0, 0.12 / max(dot(tone, vec3(0.30, 0.55, 0.15)), 0.001)));
        return mix(body, tone, 0.65);
      }

      float ellipseShadow(vec2 cell, vec4 shRect, float on) {
        if (on < 0.5) return 0.0;
        int n = ss < 1.5 ? 1 : 4, hits = 0;
        for (int i = 0; i < 4; i++) {
          if (i >= n) break;
          vec2 t = n == 1 ? cell : cell * 2.0 + vec2(float(i - (i / 2) * 2), float(i / 2));
          vec2 e = ((t + 0.5) / (lowRes * ss) - shRect.xy) / shRect.zw;
          hits += int(dot(e, e) < 1.0);
        }
        return float(hits) / float(n);
      }

      float bayer4(vec2 p) {
        ivec2 c = ivec2(mod(p, 4.0));
        int idx = c.y * 4 + c.x;
        const float m[16] = float[16](
           0.0,  8.0,  2.0, 10.0,
          12.0,  4.0, 14.0,  6.0,
           3.0, 11.0,  1.0,  9.0,
          15.0,  7.0, 13.0,  5.0
        );
        return (m[idx] + 0.5) / 16.0;
      }

      float hash21(vec2 p) {
        p = fract(p * vec2(123.34, 456.21));
        p += dot(p, p + 45.32);
        return fract(p.x * p.y);
      }

      vec3 voidSky(vec2 cell) {
        if (uSky < 0.5 || paletteSize <= surfaceSize) return background;
        vec2 uv = (cell + 0.5) / lowRes;
        vec2 d = (uv - vec2(0.5, 0.46)) * vec2(lowRes.x / max(lowRes.y, 1.0), 1.0);
        float dist = length(d);
        float breathe = 0.03 * sin(uTime * 0.7);
        float glow = clamp(1.05 - dist * 1.35 + breathe, 0.0, 1.0);
        float band = smoothstep(0.0, 0.45, uv.y) * smoothstep(1.0, 0.3, uv.y) * 0.25;
        float v = clamp(glow * 0.85 + band, 0.0, 1.0);

        float thresh = bayer4(cell);
        vec3 col = background;
        vec3 c1 = palette[surfaceSize];
        vec3 c2 = palette[min(surfaceSize + 1, paletteSize - 1)];
        if (v > 0.62 + thresh * 0.34) col = c2;
        else if (v > 0.22 + thresh * 0.36) col = c1;

        vec2 starCell = floor(cell + vec2(uYaw * 64.0, 0.0));
        float h = hash21(starCell);
        if (h > 0.9965) {
          float tw = 0.5 + 0.5 * sin(uTime * (1.5 + fract(h * 91.7) * 2.5) + h * 100.0);
          if (tw > 0.58) col = c2;
        }
        return col;
      }

      void main() {
        vec2 cell = floor(gl_FragCoord.xy);
        int N = ss < 1.5 ? 1 : 4;
        vec4 smp[4];
        vec4 sum = vec4(0.0), solidSum = vec4(0.0), hdSum = vec4(0.0);
        for (int i = 0; i < 4; i++) {
          if (i >= N) break;
          smp[i] = texel(N == 1 ? cell : cell * 2.0 + vec2(float(i - (i / 2) * 2), float(i / 2)));
          sum += useFilmic() ? vec4(smp[i].rgb, min(smp[i].a, 1.0)) : smp[i];
          if (smp[i].a > 1.5) hdSum += vec4(smp[i].rgb, 1.0);
          else if (smp[i].a > ${SOLID_ALPHA}) solidSum += vec4(smp[i].rgb / smp[i].a, 1.0);
        }
        sum /= float(N);
        float cov = (solidSum.a + hdSum.a) / float(N);
        vec3 col;

        if (hdSum.a >= float(N) * 0.5) {
          // True-color HD-2D sprite with subtle edge light-wrap into the underlying scene surface
          col = hdSum.rgb / hdSum.a;
          if (hdSum.a < float(N) && solidSum.a > 0.0) {
            col = mix(solidSum.rgb / solidSum.a, col, 0.84);
          }
        } else if (crisp < 0.5) {
          vec3 bg = workingColor(voidSky(cell));
          col = sum.rgb + bg * (1.0 - clamp(sum.a, 0.0, 1.0));
          if (quantise > 0.5) col = palette[nearest(col, false)];
        } else if (cov >= 0.5) {
          col = solidSum.rgb / solidSum.a;
          bool edge = false;
          if (outline > 0.5) {
            int n = int(coverage(cell + vec2(1.0, 0.0)) >= 0.5) + int(coverage(cell - vec2(1.0, 0.0)) >= 0.5)
                  + int(coverage(cell + vec2(0.0, 1.0)) >= 0.5) + int(coverage(cell - vec2(0.0, 1.0)) >= 0.5);
            edge = n > 0 && n < 4;
          }
          if (quantise > 0.5) {
            int lab[4];
            for (int i = 0; i < 4; i++) { lab[i] = -1; if (i < N && smp[i].a > ${SOLID_ALPHA}) lab[i] = nearest(smp[i].rgb / smp[i].a, true); }
            int best = -1, score = 0;
            for (int i = 0; i < 4; i++) {
              if (lab[i] < 0) continue;
              int n = 0;
              for (int j = 0; j < 4; j++) if (lab[j] == lab[i]) n++;
              if (n > score) { score = n; best = lab[i]; }
            }
            col = palette[best];
            if (edge) col = palette[nearest(ink(col), true)];
          } else if (edge) {
            col = mix(col, ink(col), 0.55);
          }
          float sh = max(ellipseShadow(cell, shadow, shadowOn), ellipseShadow(cell, bossShadow, bossShadowOn));
          if (sh > 0.0) {
            if (quantise > 0.5) col = palette[nearest(col * mix(1.0, 0.5, sh), true)];
            else col *= mix(1.0, 0.58, sh);
          }
        } else {
          float a = clamp(sum.a, 0.0, 1.0);
          if (a < 0.3) {
            col = workingColor(voidSky(cell));
          } else {
            col = workingColor(background) * (1.0 - a) + sum.rgb;
            if (quantise > 0.5) col = haze(sum.rgb / max(a, 1e-4), a);
          }
        }

        if (useFilmic()) {
          vec2 uv = (cell + 0.5) / lowRes;
          if (bloomOn) col += texture(bloomSource, uv).rgb * explorationBloomStrength;
          vec2 edge = (uv - 0.5) * 2.0;
          float vignette = 1.0 - 0.12 * smoothstep(0.36, 1.8, dot(edge, edge));
          // Resolve HDR before writing the display-encoded art buffer used by the impact pass.
          col = sRGBTransferOETF(vec4(ACESFilmicToneMapping(max(col, 0.0) * 0.72), 1.0)).rgb * vignette;
        } else if (quantise < 0.5) {
          // Keep the existing battle grade and compatibility with the pixel-art palette controls.
          float luma = dot(col, vec3(0.299, 0.587, 0.114));
          vec3 coolShadow = col * vec3(0.92, 0.96, 1.07);
          vec3 warmLight = col * vec3(1.06, 1.02, 0.94);
          col = mix(coolShadow, warmLight, smoothstep(0.18, 0.72, luma));
          col = mix(col, col * col * (3.0 - 2.0 * col), 0.22);
          float bright = smoothstep(0.76, 1.0, max(col.r, max(col.g, col.b)));
          col += col * bright * 0.18;
          vec2 uv = (cell + 0.5) / lowRes;
          vec2 v = (uv - 0.5) * vec2(1.15, 1.05);
          float vig = 1.0 - dot(v, v) * 0.42;
          col *= clamp(vig, 0.72, 1.0);
          if (bloomOn) {
            vec3 linear = sRGBTransferEOTF(vec4(clamp(col, 0.0, 1.0), 1.0)).rgb;
            linear += texture(bloomSource, uv).rgb * 0.16;
            col = sRGBTransferOETF(vec4(linear, 1.0)).rgb;
          }
        }
        fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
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

  setPalette(colours: readonly string[], glow: readonly string[] = []): void {
    const surface = [...new Set(colours)].slice(0, MAX_COLOURS);
    const list = [...surface, ...glow.filter((c) => !surface.includes(c))].slice(0, MAX_COLOURS);
    list.forEach((hex, i) => this.uniforms.palette.value[i].set(...hexToRgb(hex)));
    this.uniforms.paletteSize.value = list.length;
    this.uniforms.surfaceSize.value = surface.length;
  }

  setBackground(hex: string): void {
    this.uniforms.background.value.set(...hexToRgb(hex));
  }

  setSizes(width: number, height: number, ss: number): void {
    this.uniforms.lowRes.value.set(width, height);
    this.uniforms.ss.value = ss;
  }

  setOutline(on: boolean): void { this.uniforms.outline.value = on ? 1 : 0; }
  setQuantise(on: boolean): void { this.uniforms.quantise.value = on ? 1 : 0; }
  setFilmic(on: boolean): void { this.uniforms.filmicOn.value = on; }
  setExplorationBloomStrength(strength: number): void {
    this.uniforms.explorationBloomStrength.value = Math.max(0, strength);
  }
  wantsBloom(combatEffectActive: boolean): boolean {
    return this.uniforms.quantise.value === 0 && (this.uniforms.filmicOn.value || combatEffectActive);
  }
  setCrisp(on: boolean): void { this.uniforms.crisp.value = on ? 1 : 0; }
  setSky(on: boolean): void { this.uniforms.uSky.value = on ? 1 : 0; }
  setSkyState(time: number, yaw: number): void {
    this.uniforms.uTime.value = time;
    this.uniforms.uYaw.value = yaw;
  }
  setShadow(cx: number, cy: number, rx: number, ry: number, on: boolean): void {
    this.uniforms.shadow.value.set(cx, cy, Math.max(rx, 1e-4), Math.max(ry, 1e-4));
    this.uniforms.shadowOn.value = on ? 1 : 0;
  }
  setBossShadow(cx: number, cy: number, rx: number, ry: number, on: boolean): void {
    this.uniforms.bossShadow.value.set(cx, cy, Math.max(rx, 1e-4), Math.max(ry, 1e-4));
    this.uniforms.bossShadowOn.value = on ? 1 : 0;
  }

  render(renderer: THREE.WebGLRenderer, texture: THREE.Texture, bloom?: THREE.Texture): void {
    this.uniforms.source.value = texture;
    this.uniforms.bloomSource.value = bloom ?? null;
    this.uniforms.bloomOn.value = bloom !== undefined;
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
