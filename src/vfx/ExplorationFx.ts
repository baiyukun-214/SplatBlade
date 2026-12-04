import * as THREE from 'three';
import { mulberry32 } from '../authoring/noise';

function linearColor(hex: number): THREE.Color {
  return new THREE.Color(hex).convertSRGBToLinear();
}

export class StarVortex {
  readonly mesh: THREE.Mesh<THREE.PlaneGeometry, THREE.ShaderMaterial>;

  constructor(radius: number, color: number, strength = 1) {
    const material = new THREE.ShaderMaterial({
      uniforms: THREE.UniformsUtils.merge([
        THREE.UniformsLib.fog,
        { uTime: { value: 0 }, uColor: { value: linearColor(color) }, uStrength: { value: strength } },
      ]),
      transparent: true,
      side: THREE.DoubleSide,
      blending: THREE.AdditiveBlending,
      depthWrite: false,
      fog: true,
      vertexShader: /* glsl */ `
        #include <fog_pars_vertex>
        varying vec2 vPortal;
        void main() {
          vPortal = uv * 2.0 - 1.0;
          vec4 mvPosition = modelViewMatrix * vec4(position, 1.0);
          gl_Position = projectionMatrix * mvPosition;
          #include <fog_vertex>
        }
      `,
      fragmentShader: /* glsl */ `
        #include <fog_pars_fragment>
        uniform float uTime;
        uniform float uStrength;
        uniform vec3 uColor;
        varying vec2 vPortal;

        void main() {
          float radius = length(vPortal);
          if (radius > 1.0) discard;
          float angle = atan(vPortal.y, vPortal.x + 0.0001);
          float twist = angle * 4.0 + radius * 15.0 + uTime * 2.2;
          float ripple = sin(angle * 9.0 - radius * 22.0 - uTime * 2.8) * 0.24;
          float wisps = pow(0.5 + 0.5 * cos(twist + ripple), 5.0);
          float haze = 0.52 + 0.48 * sin(twist * 2.0 - uTime * 0.8);
          float hole = smoothstep(0.085, 0.32, radius);
          float edge = 1.0 - smoothstep(0.87, 1.0, radius);
          float rimOffset = radius - 0.88 + 0.012 * cos(angle * 12.0 + uTime * 1.7);
          float rim = exp(-355.0 * rimOffset * rimOffset) * (0.67 + 0.33 * haze);
          float strands = edge * hole * (0.18 + wisps * 0.50 + haze * 0.10);
          vec3 color = uColor * (0.82 + wisps * 1.10) + vec3(0.5, 0.58, 0.70) * rim;
          gl_FragColor = vec4(color * uStrength, clamp(strands + rim * 0.55, 0.0, 0.90));
          #include <fog_fragment>
        }
      `,
    });
    this.mesh = new THREE.Mesh(new THREE.PlaneGeometry(radius * 2, radius * 2), material);
    this.mesh.name = 'Star-gate vortex';
  }

  update(time: number): void {
    this.mesh.material.uniforms.uTime.value = time;
  }
}

type ParticleKind = 'snow' | 'fireflies' | 'sparks' | 'starlight';
const PARTICLES = {
  snow: { count: 192, seed: 654, mode: 0, color: 0xcadfff },
  fireflies: { count: 52, seed: 125, mode: 1, color: 0xffd05c },
  sparks: { count: 34, seed: 831, mode: 2, color: 0xff722a },
  starlight: { count: 110, seed: 371, mode: 3, color: 0x9dccff },
} as const;

export class ExplorationParticles {
  readonly points: THREE.Points<THREE.BufferGeometry, THREE.ShaderMaterial>;

  constructor(kind: ParticleKind, floorY: (x: number, z: number) => number = () => 0) {
    const { count, seed, mode, color } = PARTICLES[kind];
    const random = mulberry32(seed);
    const positions = new Float32Array(count * 3);
    const params = new Float32Array(count * 3);
    for (let i = 0; i < count; i++) {
      const polar = kind === 'starlight' ? random() * Math.PI * 2 : 0.03 + random() * (Math.PI - 0.06);
      const radius = kind === 'starlight' ? Math.sqrt(random()) * 18 : 7 + Math.sqrt(random()) * 28;
      const x = kind === 'sparks' ? (random() - 0.5) * 0.42 : Math.cos(polar) * radius;
      const z = kind === 'sparks' ? (random() - 0.5) * 0.42 : Math.sin(polar) * radius * (kind === 'snow' ? -1 : 1);
      const y = kind === 'sparks' ? 0.36 : floorY(x, z) + 0.45 + random() * (kind === 'snow' ? 0.3 : 2.0);
      positions.set([x, y, z], i * 3);
      params.set([random() * Math.PI * 2, random(), random()], i * 3);
    }

    const geometry = new THREE.BufferGeometry();
    geometry.setAttribute('position', new THREE.BufferAttribute(positions, 3));
    geometry.setAttribute('aVariation', new THREE.BufferAttribute(params, 3));
    geometry.computeBoundingSphere();
    if (geometry.boundingSphere) geometry.boundingSphere.radius += kind === 'snow' ? 13 : 4;

    const material = new THREE.ShaderMaterial({
      uniforms: THREE.UniformsUtils.merge([
        THREE.UniformsLib.fog,
        { uTime: { value: 0 }, uMode: { value: mode }, uColor: { value: linearColor(color) }, uStrength: { value: 1 } },
      ]),
      transparent: true,
      blending: kind === 'snow' || kind === 'starlight' ? THREE.NormalBlending : THREE.AdditiveBlending,
      depthWrite: false,
      fog: true,
      vertexShader: /* glsl */ `
        #include <fog_pars_vertex>
        attribute vec3 aVariation;
        uniform float uTime;
        uniform float uMode;
        varying float vAlpha;

        void main() {
          vec3 p = position;
          float phase = aVariation.x;
          float rate = aVariation.y;
          float size = aVariation.z;
          float pulse = 0.5 + 0.5 * sin(uTime * (1.7 + rate * 1.4) + phase);
          float width;

          if (uMode < 0.5) {
            float age = fract(phase * 0.159155 - uTime * (0.045 + rate * 0.045));
            p.y += 11.0 * age;
            p.x += sin(uTime * 0.38 + phase) * 0.8 + (1.0 - age) * 1.7;
            p.z += cos(uTime * 0.59 + phase) * 0.65;
            vAlpha = min(smoothstep(0.0, 0.12, age), 1.0 - smoothstep(0.86, 1.0, age));
            width = 52.0 + 25.0 * size;
          } else if (uMode < 1.5 || uMode > 2.5) {
            float drift = uTime * (0.51 + rate * 0.23) + phase;
            p += vec3(sin(drift) * 0.83, sin(drift * 1.25 + phase) * 0.42, cos(drift * 1.1) * 0.76);
            vAlpha = 0.14 + 0.85 * pulse * pulse;
            width = uMode > 2.5 ? 52.0 + 30.0 * size : 68.0 + 20.0 * pulse;
          } else {
            float age = fract(phase * 0.159155 + uTime * (0.53 + rate * 0.21));
            p.y += age * (1.6 + 1.45 * rate);
            p.x += sin(phase + age * 2.6) * age * 0.74 + age * age * 0.46;
            p.z += cos(phase + age * 2.6) * age * 0.74;
            vAlpha = (1.0 - age) * smoothstep(0.0, 0.08, age);
            width = 68.0 + size * 36.0;
          }

          vec4 mvPosition = modelViewMatrix * vec4(p, 1.0);
          gl_Position = projectionMatrix * mvPosition;
          gl_PointSize = clamp(width / max(-mvPosition.z, 0.5), 1.5, 6.5);
          #include <fog_vertex>
        }
      `,
      fragmentShader: /* glsl */ `
        #include <fog_pars_fragment>
        uniform vec3 uColor;
        uniform float uMode;
        uniform float uStrength;
        varying float vAlpha;

        void main() {
          vec2 p = gl_PointCoord * 2.0 - 1.0;
          float shape = 1.0 - smoothstep(0.15, 1.0, length(p));
          float core = 1.0 - smoothstep(0.1, 0.52, length(p));
          if (uMode < 0.5) {
            float arms = 1.0 - smoothstep(0.05, 0.3, min(abs(p.x), abs(p.y)));
            shape *= 0.6 + 0.4 * arms;
            gl_FragColor = vec4(uColor, shape * vAlpha * 0.76);
          } else {
            gl_FragColor = vec4(uColor * (1.2 + core * 1.35) + core * vec3(0.24, 0.12, 0.075), shape * vAlpha);
          }
          gl_FragColor.a *= uStrength;
          #include <fog_fragment>
        }
      `,
    });
    this.points = new THREE.Points(geometry, material);
    this.points.name = kind;
  }

  update(time: number, strength = 1): void {
    this.points.material.uniforms.uTime.value = time;
    this.points.material.uniforms.uStrength.value = strength;
  }

  dispose(): void {
    this.points.geometry.dispose();
    this.points.material.dispose();
  }
}
