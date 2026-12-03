// 3D Ground Telegraphs (anticipation beats for heavy slams & boss bull-charges):
// - GroundTelegraph: circular AoE ring filling radially outward
// - ChargeTelegraph: directional floor lane with animated forward chevrons so
//   players can clearly read & bait Boss Stone Charge into arena pillars!

import * as THREE from 'three';

const SHARED_PLANE = new THREE.PlaneGeometry(2, 2);

export interface TelegraphLike {
  readonly mesh: THREE.Mesh;
  readonly done: boolean;
  update(dt: number, t: number): void;
  dispose(): void;
}

export class GroundTelegraph implements TelegraphLike {
  readonly mesh: THREE.Mesh;
  readonly position = new THREE.Vector3();
  private readonly material: THREE.ShaderMaterial;
  private age = 0;
  private readonly duration: number;
  private readonly onComplete?: () => void;
  private completed = false;

  constructor(position: THREE.Vector3, radius: number, duration: number, onComplete?: () => void) {
    this.position.copy(position);
    this.duration = Math.max(duration, 0.05);
    this.onComplete = onComplete;

    this.material = new THREE.ShaderMaterial({
      uniforms: {
        uProgress: { value: 0 },
        uTime: { value: 0 },
      },
      transparent: true,
      depthTest: true,
      depthWrite: false,
      premultipliedAlpha: true,
      blending: THREE.CustomBlending,
      blendEquation: THREE.AddEquation,
      blendSrc: THREE.OneFactor,
      blendDst: THREE.OneMinusSrcAlphaFactor,
      vertexShader: /* glsl */ `
        varying vec2 vLocal;
        void main() {
          vLocal = position.xy;
          gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
        }
      `,
      fragmentShader: /* glsl */ `
        precision highp float;
        uniform float uProgress;
        uniform float uTime;
        varying vec2 vLocal;

        vec3 toLin(vec3 c) { return pow(max(c, vec3(0.0)), vec3(2.2)); }

        void main() {
          float r = length(vLocal);
          if (r > 1.0) discard;

          float ang = atan(vLocal.y, vLocal.x);
          float outerRim = smoothstep(0.91, 0.94, r) * (1.0 - smoothstep(0.985, 1.0, r));
          float fillEdge = smoothstep(uProgress - 0.06, uProgress, r) * step(r, uProgress);
          float innerFill = step(r, uProgress) * 0.42;
          float tick = step(0.84, cos(ang * 8.0 + uTime * 3.5)) * smoothstep(0.76, 0.8, r) * step(r, 0.92);

          vec3 crimson = toLin(vec3(0.847, 0.282, 0.306));
          vec3 gold = toLin(vec3(0.925, 0.769, 0.325));
          float finalFlash = smoothstep(0.82, 1.0, uProgress);

          float solidMask = clamp(outerRim + fillEdge + tick, 0.0, 1.0);
          float alpha = max(solidMask > 0.45 ? 1.0 : 0.0, innerFill);
          if (alpha < 0.05) discard;

          vec3 col = mix(crimson, gold, clamp(fillEdge * 0.85 + tick * 0.9 + finalFlash * 0.85, 0.0, 1.0));
          gl_FragColor = vec4(col * alpha, alpha);
        }
      `,
    });

    this.mesh = new THREE.Mesh(SHARED_PLANE, this.material);
    this.mesh.rotation.x = -Math.PI / 2;
    this.mesh.position.set(position.x, 0.04, position.z);
    this.mesh.scale.set(radius, radius, 1);
    this.mesh.renderOrder = 12;
  }

  get done(): boolean {
    return this.completed;
  }

  update(dt: number, t: number): void {
    if (this.completed) return;
    this.age += dt;
    const p = Math.min(1, this.age / this.duration);
    this.material.uniforms.uProgress.value = p;
    this.material.uniforms.uTime.value = t;
    if (this.age >= this.duration) {
      this.completed = true;
      this.onComplete?.();
    }
  }

  dispose(): void {
    this.material.dispose();
  }
}

export class ChargeTelegraph implements TelegraphLike {
  readonly mesh: THREE.Mesh;
  private readonly material: THREE.ShaderMaterial;
  private age = 0;
  private readonly duration: number;
  private completed = false;

  constructor(origin: THREE.Vector3, dir: THREE.Vector3, width: number, length: number, duration: number) {
    this.duration = Math.max(duration, 0.05);

    this.material = new THREE.ShaderMaterial({
      uniforms: {
        uProgress: { value: 0 },
        uTime: { value: 0 },
      },
      transparent: true,
      depthTest: true,
      depthWrite: false,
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
        uniform float uProgress;
        uniform float uTime;
        varying vec2 vUv;

        vec3 toLin(vec3 c) { return pow(max(c, vec3(0.0)), vec3(2.2)); }

        void main() {
          // Side rails
          float rail = step(vUv.x, 0.09) + step(0.91, vUv.x);
          // Forward sweeping chevrons pointing along +vUv.y
          float chev = fract(vUv.y * 5.0 - abs(vUv.x - 0.5) * 2.2 - uTime * 4.5);
          float arrow = step(0.76, chev) * step(0.12, vUv.x) * step(vUv.x, 0.88);
          // Progressive fill from start (0) to end (1)
          float fill = step(vUv.y, uProgress) * 0.42;

          vec3 crimson = toLin(vec3(0.847, 0.282, 0.306));
          vec3 gold = toLin(vec3(0.925, 0.769, 0.325));
          float flash = smoothstep(0.8, 1.0, uProgress);

          float solid = clamp(rail + arrow, 0.0, 1.0);
          float alpha = max(solid > 0.45 ? 1.0 : 0.0, fill);
          if (alpha < 0.05) discard;

          vec3 col = mix(crimson, gold, clamp(arrow * 0.9 + flash * 0.8, 0.0, 1.0));
          gl_FragColor = vec4(col * alpha, alpha);
        }
      `,
    });

    this.mesh = new THREE.Mesh(SHARED_PLANE, this.material);
    this.mesh.rotation.order = 'YXZ';
    const yaw = Math.atan2(dir.x, dir.z);
    this.mesh.rotation.set(-Math.PI / 2, yaw, 0);
    // PlaneGeometry(2, 2) scaled to (width/2, length/2); shift forward by length/2
    this.mesh.scale.set(width * 0.5, length * 0.5, 1);
    this.mesh.position.set(origin.x + dir.x * (length * 0.5), 0.045, origin.z + dir.z * (length * 0.5));
    this.mesh.renderOrder = 12;
  }

  get done(): boolean {
    return this.completed;
  }

  update(dt: number, t: number): void {
    if (this.completed) return;
    this.age += dt;
    this.material.uniforms.uProgress.value = Math.min(1, this.age / this.duration);
    this.material.uniforms.uTime.value = t;
    if (this.age >= this.duration) this.completed = true;
  }

  dispose(): void {
    this.material.dispose();
  }
}
