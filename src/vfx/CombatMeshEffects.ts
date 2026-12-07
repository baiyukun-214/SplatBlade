import * as THREE from 'three';
import type { ActorSockets } from '../world/HdGlbActor';

type Element = 'lightning' | 'fire' | 'frost' | 'meteor';

interface Effect {
  root: THREE.Object3D;
  age: number;
  duration: number;
  animate: (progress: number) => void;
  light?: THREE.PointLight;
}

const MAX_EFFECTS = 28;
const TRAIL_SAMPLES = 14;
const ELEMENTS = {
  lightning: { color: '#5ea9ff', radius: 1.25, height: 4.8, duration: 0.56 },
  fire: { color: '#ff6a27', radius: 1.38, height: 3.5, duration: 0.78 },
  frost: { color: '#6dcbff', radius: 1.45, height: 1.85, duration: 0.62 },
  meteor: { color: '#ffa044', radius: 3.6, height: 3.5, duration: 0.88 },
} satisfies Record<Element, { color: string; radius: number; height: number; duration: number }>;

const SURFACE_VERTEX = /* glsl */ `
  varying vec2 vUv;
  void main() {
    vUv = uv;
    gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
  }
`;

const ADDITIVE = {
  transparent: true,
  blending: THREE.CustomBlending,
  blendSrc: THREE.SrcAlphaFactor,
  blendDst: THREE.OneFactor,
  // Keep the scene's alpha=2 character tag when several effects overlap.
  blendEquationAlpha: THREE.MaxEquation,
  depthWrite: false,
  side: THREE.DoubleSide,
  toneMapped: false,
} as const;

function linearColor(hex: string): THREE.Color {
  const color = new THREE.Color(hex);
  return THREE.ColorManagement.enabled ? color : color.convertSRGBToLinear();
}

function ribbonMaterial(color: string, live: boolean): THREE.ShaderMaterial {
  return new THREE.ShaderMaterial({
    ...ADDITIVE,
    uniforms: {
      uColor: { value: linearColor(color) },
      uProgress: { value: 0 },
      uLive: { value: live },
    },
    vertexShader: SURFACE_VERTEX,
    fragmentShader: /* glsl */ `
      uniform vec3 uColor;
      uniform float uProgress;
      uniform bool uLive;
      varying vec2 vUv;

      void main() {
        float u = vUv.x;
        float warp = sin(u * 28.0 - uProgress * 12.0) * 0.055;
        float edge = abs(vUv.y - 0.67 + warp * (1.0 - vUv.y));
        float veil = (1.0 - smoothstep(0.04, 0.64, edge)) * smoothstep(0.0, 0.11, vUv.y);
        float core = (1.0 - smoothstep(0.02, 0.20, edge));
        float front = smoothstep(0.02, 0.19, uProgress) * 1.30;
        float head = uLive ? smoothstep(0.0, 0.8, u) : smoothstep(-0.06, 0.08, front - u);
        float tail = uLive ? 1.0 : smoothstep(0.0, 0.23, u) * smoothstep(-0.04, 0.28, u - uProgress * 1.26 + 0.44);
        float fade = (1.0 - smoothstep(0.21, 1.0, uProgress)) * head * tail;
        vec3 color = mix(uColor * 1.6, vec3(2.25, 2.17, 1.96), core);
        gl_FragColor = vec4(color, fade * (veil * 0.52 + core * 0.54));
      }
    `,
  });
}

function ribbonGeometry(samples: number): THREE.BufferGeometry {
  const geometry = new THREE.BufferGeometry();
  const positions = new THREE.BufferAttribute(new Float32Array(samples * 6), 3).setUsage(THREE.DynamicDrawUsage);
  const uv = new Float32Array(samples * 4);
  const indices = new Uint16Array((samples - 1) * 6);
  for (let i = 0; i < samples; i++) {
    uv.set([i / (samples - 1), 0, i / (samples - 1), 1], i * 4);
    if (i < samples - 1) indices.set([i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2], i * 6);
  }
  geometry.setAttribute('position', positions);
  geometry.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
  geometry.setIndex(new THREE.BufferAttribute(indices, 1));
  return geometry;
}

export class CombatMeshEffects {
  private readonly effects: Effect[] = [];
  private readonly lights: THREE.PointLight[];
  private readonly ownedLights = new Set<THREE.PointLight>();
  private readonly floorGeometry = new THREE.PlaneGeometry(2, 2);
  private readonly columnGeometry = new THREE.CylinderGeometry(0.18, 0.66, 1, 14, 1, true);
  private readonly iceGeometry = new THREE.ConeGeometry(0.18, 1.3, 5);

  constructor(private readonly group: THREE.Group) {
    this.lights = Array.from({ length: 2 }, () => new THREE.PointLight(0xffffff, 0, 5.5, 2));
    this.group.add(...this.lights);
  }

  get active(): boolean {
    return this.effects.length > 0;
  }

  slash(center: THREE.Vector3, facing: THREE.Vector3, color: string, strong: boolean, reverse: boolean, sockets?: ActorSockets): void {
    const count = 25;
    const geometry = ribbonGeometry(count);
    const position = geometry.getAttribute('position');
    const yaw = Math.atan2(facing.x, facing.z);
    const radius = strong ? 1.66 : 1.3;
    const direction = reverse ? -1 : 1;
    for (let i = 0; i < count; i++) {
      const u = i / (count - 1);
      const angle = yaw + direction * (u - 0.5) * 2.63;
      const taper = Math.sin(Math.PI * u);
      const height = (u - 0.5) * direction * 0.78 + Math.cos(angle - yaw) * 0.12;
      const inner = radius - 0.15 - taper * (strong ? 0.49 : 0.38);
      position.setXYZ(i * 2, Math.sin(angle) * inner, height - 0.09 * taper, Math.cos(angle) * inner);
      position.setXYZ(i * 2 + 1, Math.sin(angle) * radius, height + 0.08 * taper, Math.cos(angle) * radius);
    }
    const material = ribbonMaterial(color, false);
    const mesh = new THREE.Mesh(geometry, material);
    mesh.position.copy(center);
    this.add(mesh, strong ? 0.38 : 0.29, (progress) => { material.uniforms.uProgress.value = progress; });
    if (sockets?.weaponBase && sockets.weaponTip) {
      this.trackBlade(sockets.weaponBase, sockets.weaponTip, color, strong ? 0.42 : 0.35);
    }
    if (sockets?.offhandBase && sockets.offhandTip) {
      this.trackBlade(sockets.offhandBase, sockets.offhandTip, color, 0.34);
    }
  }

  hit(position: THREE.Vector3, color: string, strong: boolean): void {
    const spark = this.makeSparks(color, strong ? 32 : 16, strong ? 2.55 : 1.6, false);
    spark.position.copy(position);
    this.add(spark, strong ? 0.48 : 0.34, (progress) => { spark.material.uniforms.uProgress.value = progress; });
  }

  bolt(from: THREE.Vector3, to: THREE.Vector3, color: string) {
    const root = new THREE.Group();
    const direction = to.clone().sub(from);
    const distance = direction.length();
    const crest = Math.min(.44, distance * .09);
    const tangent = new THREE.Vector3();
    const up = new THREE.Vector3(0, 1, 0);
    // Each diamond follows the same low arc. The tail grows out of the staff.
    for (let i = 0; i < 3; i++) {
      const shard = new THREE.Mesh(
        new THREE.OctahedronGeometry(.14 - i * .032),
        new THREE.MeshBasicMaterial({ color: i === 0 ? '#f3ffff' : color, toneMapped: false }),
      );
      shard.scale.y = i === 0 ? 1.5 : 1.9;
      root.add(shard);
    }
    this.group.add(root);
    const draw = (progress: number) => {
      root.children.forEach((shard, i) => {
        const t = Math.max(0, progress - i * .25 / Math.max(.3, distance));
        shard.visible = i === 0 || t > 0;
        shard.position.lerpVectors(from, to, t);
        shard.position.y += 4 * crest * t * (1 - t);
        tangent.copy(direction);
        tangent.y += 4 * crest * (1 - 2 * t);
        if (tangent.lengthSq() > 0) shard.quaternion.setFromUnitVectors(up, tangent.normalize());
      });
    };
    draw(0);
    return { draw, dispose: () => {
      root.removeFromParent();
      for (const shard of root.children as THREE.Mesh<THREE.OctahedronGeometry, THREE.MeshBasicMaterial>[]) {
        shard.geometry.dispose();
        shard.material.dispose();
      }
    } };
  }

  rune(position: THREE.Vector3, element: Element, duration: number, scale = 1): void {
    const shape = this.makeRune(ELEMENTS[element].color, ELEMENTS[element].radius * scale, true);
    shape.position.copy(position);
    shape.position.y += 0.035;
    this.add(shape, duration, (progress) => { shape.material.uniforms.uProgress.value = progress; });
  }

  burst(position: THREE.Vector3, element: Element, scale = 1): void {
    const style = ELEMENTS[element];
    const root = new THREE.Group();
    root.position.copy(position);
    const rune = this.makeRune(style.color, style.radius * scale, false);
    rune.position.y = 0.055;
    const column = this.makeColumn(style.color, style.height * Math.sqrt(scale), scale);
    const sparks = this.makeSparks(style.color, scale > 0.9 ? 29 : 16, style.radius * scale * 1.3, true);
    sparks.position.y = 0.12;
    const accents = element === 'lightning'
      ? this.makeArc(new THREE.Vector3(0, 0.08, 0), new THREE.Vector3(0.26, style.height * Math.sqrt(scale), 0.06), style.color, 0.38)
      : element === 'frost' ? this.makeFrost(style.color, scale) : null;
    root.add(rune, column, sparks);
    if (accents) root.add(accents);

    const light = this.acquireLight(position, style.color);
    this.add(root, style.duration, (progress) => {
      rune.material.uniforms.uProgress.value = progress;
      column.material.uniforms.uProgress.value = progress;
      sparks.material.uniforms.uProgress.value = progress;
      if (accents) accents.material.opacity = (1 - progress) ** 2 * 0.85;
      if (light) light.intensity = Math.exp(-progress * 5) * (element === 'meteor' ? 62 : 34) * scale;
    }, light);
  }

  thrustSegment(from: THREE.Vector3, to: THREE.Vector3, hit: boolean, reduced: boolean): void {
    const axis = to.clone().sub(from);
    const length = axis.length();
    if (length < .001) return;
    const root = new THREE.Group();
    root.position.lerpVectors(from, to, .5);
    root.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), axis.divideScalar(length));
    const lances = ['#36c7ff', '#efffff'].map((color, i) => {
      const material = new THREE.MeshBasicMaterial({ ...ADDITIVE, color, toneMapped: false });
      const mesh = new THREE.Mesh(new THREE.OctahedronGeometry(1), material);
      const width = i === 0 ? .115 : .05;
      mesh.scale.set(width, length * .5, width);
      root.add(mesh);
      return mesh;
    });
    this.add(root, reduced ? .14 : .22, progress => {
      for (const mesh of lances) mesh.material.opacity = 1 - progress;
    });
    if (reduced) return;
    const arc = this.makeArc(from, to, '#7edbff', .13);
    this.add(arc, .24, progress => { arc.material.opacity = (1 - progress) ** 2; });
    if (hit) this.hit(to, '#9be9ff', false);
  }

  link(from: THREE.Vector3, to: THREE.Vector3): void {
    const arc = this.makeArc(from, to, ELEMENTS.lightning.color, 0.21);
    this.add(arc, 0.27, (progress) => { arc.material.opacity = (1 - progress) ** 2; });
  }

  update(dt: number): void {
    if (dt <= 0) return;
    for (let i = this.effects.length - 1; i >= 0; i--) {
      const effect = this.effects[i];
      effect.age += dt;
      if (effect.age >= effect.duration) this.remove(i);
      else effect.animate(effect.age / effect.duration);
    }
  }

  clear(): void {
    while (this.effects.length > 0) this.remove(this.effects.length - 1);
  }

  dispose(): void {
    this.clear();
    this.group.remove(...this.lights);
    this.floorGeometry.dispose();
    this.columnGeometry.dispose();
    this.iceGeometry.dispose();
  }

  private trackBlade(base: THREE.Object3D, tip: THREE.Object3D, color: string, duration: number): void {
    const geometry = ribbonGeometry(TRAIL_SAMPLES);
    geometry.setDrawRange(0, 0);
    const positions = geometry.getAttribute('position');
    const material = ribbonMaterial(color, true);
    const mesh = new THREE.Mesh(geometry, material);
    mesh.frustumCulled = false;
    const basePoint = new THREE.Vector3();
    const tipPoint = new THREE.Vector3();
    const previous = new THREE.Vector3(Infinity, Infinity, Infinity);
    const points = positions.array as Float32Array;
    let count = 0;

    this.add(mesh, duration, (progress) => {
      material.uniforms.uProgress.value = progress;
      this.group.worldToLocal(tip.getWorldPosition(tipPoint));
      if (previous.distanceToSquared(tipPoint) < 0.0012) return;
      this.group.worldToLocal(base.getWorldPosition(basePoint));
      basePoint.lerp(tipPoint, 0.48);
      if (count === TRAIL_SAMPLES) points.copyWithin(0, 6);
      else count++;
      positions.setXYZ((count - 1) * 2, basePoint.x, basePoint.y, basePoint.z);
      positions.setXYZ((count - 1) * 2 + 1, tipPoint.x, tipPoint.y, tipPoint.z);
      positions.needsUpdate = true;
      const uv = geometry.getAttribute('uv');
      for (let i = 0; i < count; i++) {
        const u = i / Math.max(1, count - 1);
        uv.setXY(i * 2, u, 0);
        uv.setXY(i * 2 + 1, u, 1);
      }
      uv.needsUpdate = true;
      previous.copy(tipPoint);
      geometry.setDrawRange(0, (count - 1) * 6);
    });
  }

  private makeRune(color: string, radius: number, charging: boolean): THREE.Mesh<THREE.PlaneGeometry, THREE.ShaderMaterial> {
    const material = new THREE.ShaderMaterial({
      ...ADDITIVE,
      uniforms: {
        uColor: { value: linearColor(color) },
        uProgress: { value: 0 },
        uCharging: { value: charging },
      },
      vertexShader: SURFACE_VERTEX,
      fragmentShader: /* glsl */ `
        uniform vec3 uColor;
        uniform float uProgress;
        uniform bool uCharging;
        varying vec2 vUv;

        float lineBand(float value, float target, float width) {
          return 1.0 - smoothstep(width * 0.4, width, abs(value - target));
        }

        void main() {
          vec2 p = (vUv - 0.5) * 2.0;
          float radius = length(p);
          float angle = atan(p.y, p.x);
          float spin = angle + uProgress * 0.6;
          float circles = lineBand(radius, 0.43, 0.018) + lineBand(radius, 0.69, 0.018);
          float ticks = lineBand(sin(spin * 12.0), 0.0, 0.14) * smoothstep(0.69, 0.73, radius) * (1.0 - smoothstep(0.78, 0.84, radius));
          float sigil = lineBand(radius, 0.29 + 0.10 * cos(spin * 6.0), 0.022);
          float runes = clamp(circles + ticks + sigil, 0.0, 1.0);
          float wave = lineBand(radius, mix(0.15, 0.97, 1.0 - pow(1.0 - uProgress, 2.0)), 0.055);
          float life = uCharging ? smoothstep(0.0, 0.25, uProgress) * (0.68 + 0.32 * sin(uProgress * 27.0))
                                 : (1.0 - uProgress) * (0.67 * runes + wave);
          float alpha = uCharging ? life * runes : life;
          gl_FragColor = vec4(uColor * 2.15, alpha * 0.71);
        }
      `,
    });
    const mesh = new THREE.Mesh(this.floorGeometry, material);
    mesh.rotation.x = -Math.PI / 2;
    mesh.scale.setScalar(radius);
    return mesh;
  }

  private makeColumn(color: string, height: number, radius: number): THREE.Mesh<THREE.CylinderGeometry, THREE.ShaderMaterial> {
    const material = new THREE.ShaderMaterial({
      ...ADDITIVE,
      uniforms: { uColor: { value: linearColor(color) }, uProgress: { value: 0 } },
      vertexShader: SURFACE_VERTEX,
      fragmentShader: /* glsl */ `
        uniform vec3 uColor;
        uniform float uProgress;
        varying vec2 vUv;
        void main() {
          float helix = 0.5 + 0.5 * sin(vUv.x * 37.7 + vUv.y * 24.0 - uProgress * 26.0);
          float core = smoothstep(0.36, 0.96, helix);
          float reach = 1.0 - smoothstep(0.12 + uProgress * 1.7, 0.43 + uProgress * 1.7, vUv.y);
          float taper = 1.0 - smoothstep(0.22, 1.0, vUv.y);
          float fade = 1.0 - smoothstep(0.14, 0.76, uProgress);
          vec3 color = mix(uColor * 1.54, vec3(2.5, 2.3, 1.94), core * taper * 0.68);
          gl_FragColor = vec4(color, reach * taper * fade * (0.15 + core * 0.32));
        }
      `,
    });
    const mesh = new THREE.Mesh(this.columnGeometry, material);
    mesh.position.y = height * 0.5;
    mesh.scale.set(radius, height, radius);
    return mesh;
  }

  private makeSparks(color: string, count: number, reach: number, upward: boolean): THREE.Points<THREE.BufferGeometry, THREE.ShaderMaterial> {
    const geometry = new THREE.BufferGeometry();
    const positions = new Float32Array(count * 3);
    const velocity = new Float32Array(count * 3);
    const size = new Float32Array(count);
    for (let i = 0; i < count; i++) {
      const angle = i * 2.399963;
      const speed = reach * (0.35 + 0.65 * ((i * 19) % count) / count);
      positions[i * 3] = Math.cos(angle) * 0.10;
      positions[i * 3 + 2] = Math.sin(angle) * 0.10;
      velocity[i * 3] = Math.cos(angle) * speed;
      velocity[i * 3 + 1] = (upward ? 1.0 : 0.35) + (i * 7 % 13) * 0.112;
      velocity[i * 3 + 2] = Math.sin(angle) * speed;
      size[i] = 3.1 + (i * 7 % 5) * 0.8;
    }
    geometry.setAttribute('position', new THREE.BufferAttribute(positions, 3));
    geometry.setAttribute('aVelocity', new THREE.BufferAttribute(velocity, 3));
    geometry.setAttribute('aSize', new THREE.BufferAttribute(size, 1));
    const material = new THREE.ShaderMaterial({
      ...ADDITIVE,
      uniforms: { uColor: { value: linearColor(color) }, uProgress: { value: 0 } },
      vertexShader: /* glsl */ `
        attribute vec3 aVelocity;
        attribute float aSize;
        uniform float uProgress;
        varying float vFade;
        void main() {
          vec3 p = position + aVelocity * uProgress;
          p.y -= uProgress * uProgress * 0.64;
          vec4 mv = modelViewMatrix * vec4(p, 1.0);
          gl_Position = projectionMatrix * mv;
          vFade = 1.0 - uProgress;
          gl_PointSize = aSize * (0.55 + 0.45 * vFade);
        }
      `,
      fragmentShader: /* glsl */ `
        uniform vec3 uColor;
        varying float vFade;
        void main() {
          vec2 p = abs(gl_PointCoord - 0.5);
          float diamond = 1.0 - smoothstep(0.14, 0.46, p.x + p.y);
          float core = 1.0 - smoothstep(0.02, 0.18, length(p));
          gl_FragColor = vec4(mix(uColor * 1.7, vec3(2.8, 2.7, 2.5), core), diamond * vFade * vFade);
        }
      `,
    });
    const points = new THREE.Points(geometry, material);
    points.frustumCulled = false;
    return points;
  }

  private makeArc(from: THREE.Vector3, to: THREE.Vector3, color: string, jitter: number): THREE.LineSegments<THREE.BufferGeometry, THREE.LineBasicMaterial> {
    const vertices: number[] = [];
    let last = from;
    for (let i = 1; i <= 9; i++) {
      const portion = i / 9;
      const next = new THREE.Vector3().lerpVectors(from, to, portion);
      if (i !== 9) {
        next.x += Math.sin(i * 7.31) * jitter;
        next.y += Math.cos(i * 4.2) * jitter * 0.54;
        next.z += Math.cos(i * 8.2) * jitter;
      }
      vertices.push(...last.toArray(), ...next.toArray());
      if (i % 3 === 0 && i < 9) {
        const fork = next.clone().add(new THREE.Vector3(jitter * 1.7, -0.36, -jitter * 0.77));
        vertices.push(...next.toArray(), ...fork.toArray());
      }
      last = next;
    }
    const geometry = new THREE.BufferGeometry();
    geometry.setAttribute('position', new THREE.Float32BufferAttribute(vertices, 3));
    const material = new THREE.LineBasicMaterial({ ...ADDITIVE, color: linearColor(color).multiplyScalar(3.2) });
    return new THREE.LineSegments(geometry, material);
  }

  private makeFrost(color: string, scale: number): THREE.InstancedMesh<THREE.ConeGeometry, THREE.MeshBasicMaterial> {
    const material = new THREE.MeshBasicMaterial({ ...ADDITIVE, color: linearColor(color).multiplyScalar(2.4) });
    const mesh = new THREE.InstancedMesh(this.iceGeometry, material, 8);
    const transform = new THREE.Object3D();
    for (let i = 0; i < mesh.count; i++) {
      const angle = i * 2.399963;
      const radius = (0.38 + (i % 3) * 0.26) * scale;
      transform.position.set(Math.sin(angle) * radius, 0.33 + (i % 4) * 0.15, Math.cos(angle) * radius);
      transform.rotation.set(Math.cos(angle) * 0.48, angle, -Math.sin(angle) * 0.48);
      transform.scale.set(0.8, 0.56 + (i % 4) * 0.19, 0.8);
      transform.updateMatrix();
      mesh.setMatrixAt(i, transform.matrix);
    }
    return mesh;
  }

  private acquireLight(position: THREE.Vector3, color: string): THREE.PointLight | undefined {
    const light = this.lights.find((point) => !this.ownedLights.has(point));
    if (!light) return undefined;
    this.ownedLights.add(light);
    light.color.copy(linearColor(color));
    light.position.copy(position);
    light.position.y += 1.05;
    return light;
  }

  private add(root: THREE.Object3D, duration: number, animate: Effect['animate'], light?: THREE.PointLight): void {
    if (this.effects.length >= MAX_EFFECTS) this.remove(0);
    this.group.add(root);
    this.effects.push({ root, duration, animate, age: 0, light });
    animate(0);
  }

  private remove(index: number): void {
    const { root, light } = this.effects[index];
    this.effects.splice(index, 1);
    this.group.remove(root);
    root.traverse((object) => {
      const part = object as THREE.Mesh;
      if (!part.geometry || !part.material) return;
      if (part.geometry !== this.floorGeometry && part.geometry !== this.columnGeometry && part.geometry !== this.iceGeometry) {
        part.geometry.dispose();
      }
      const instanced = part as THREE.InstancedMesh;
      if (instanced.isInstancedMesh) instanced.dispose();
      if (Array.isArray(part.material)) part.material.forEach((material) => material.dispose());
      else part.material.dispose();
    });
    if (light) {
      light.intensity = 0;
      this.ownedLights.delete(light);
    }
  }
}
