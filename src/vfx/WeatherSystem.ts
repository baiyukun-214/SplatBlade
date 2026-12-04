import * as THREE from 'three';
import { mulberry32 } from '../authoring/noise';
import type { Weather } from '../world/WorldClock';
import { ExplorationParticles } from './ExplorationFx';

const RAIN_COUNT = 900;
const RAIN_RADIUS = 23;
const RAIN_HEIGHT = 17;
const SURFACE_SPACING = 2.0;
const SURFACE_GRID_RADIUS = 8;
const SURFACE_CELLS = (SURFACE_GRID_RADIUS * 2 + 1) ** 2;
const SURFACE_OFFSET = 0.09;

type FloorHeight = (worldX: number, worldZ: number) => number;

function makeRain(): THREE.Mesh<THREE.InstancedBufferGeometry, THREE.ShaderMaterial> {
  const random = mulberry32(2182);
  const seeds = new Float32Array(RAIN_COUNT * 4);
  for (let i = 0; i < RAIN_COUNT; i++) {
    seeds.set([(random() * 2 - 1) * RAIN_RADIUS, (random() * 2 - 1) * RAIN_RADIUS, random(), random()], i * 4);
  }

  const geometry = new THREE.InstancedBufferGeometry();
  geometry.instanceCount = RAIN_COUNT;
  geometry.setIndex([0, 1, 2, 0, 2, 3]);
  geometry.setAttribute('position', new THREE.Float32BufferAttribute([-1, 0, 0, 1, 0, 0, 1, 1, 0, -1, 1, 0], 3));
  geometry.setAttribute('aSeed', new THREE.InstancedBufferAttribute(seeds, 4));
  const material = new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    side: THREE.DoubleSide,
    fog: true,
    uniforms: THREE.UniformsUtils.merge([THREE.UniformsLib.fog, { uTime: { value: 0 }, uStrength: { value: 0 } }]),
    vertexShader: /* glsl */ `
      #include <fog_pars_vertex>
      attribute vec4 aSeed;
      uniform float uTime;
      varying vec2 vDrop;
      varying float vVisibility;
      void main() {
        float age = fract(aSeed.z + uTime * (0.75 + aSeed.w * 0.59));
        vec2 wind = vec2(2.6, 0.87);
        vec2 spread = aSeed.xy + wind * age;
        vec3 drop = vec3(spread.x, (1.0 - age) * ${RAIN_HEIGHT.toFixed(1)} - 0.35, spread.y);
        vec4 mvPosition = modelViewMatrix * vec4(drop, 1.0);
        float size = 0.42 + aSeed.w * 0.43;
        mvPosition.xyz += (mat3(modelViewMatrix) * vec3(-0.18, 1.0, -0.06)) * position.y * size;
        mvPosition.x += position.x * (0.019 + aSeed.w * 0.012);
        vDrop = vec2(position.x, position.y);
        vVisibility = (1.0 - smoothstep(14.0, ${RAIN_RADIUS.toFixed(1)}, length(spread))) *
          smoothstep(0.0, 0.045, age) * (1.0 - smoothstep(0.92, 1.0, age));
        gl_Position = projectionMatrix * mvPosition;
        #include <fog_vertex>
      }
    `,
    fragmentShader: /* glsl */ `
      #include <fog_pars_fragment>
      uniform float uStrength;
      varying vec2 vDrop;
      varying float vVisibility;
      void main() {
        float edge = 1.0 - smoothstep(0.18, 1.0, abs(vDrop.x));
        float streak = smoothstep(0.0, 0.11, vDrop.y) * (1.0 - smoothstep(0.38, 1.0, vDrop.y));
        gl_FragColor = vec4(vec3(0.57, 0.71, 0.93), edge * streak * vVisibility * uStrength * 0.56);
        #include <fog_fragment>
      }
    `,
  });
  const mesh = new THREE.Mesh(geometry, material);
  mesh.name = 'Rain streaks';
  mesh.frustumCulled = false;
  return mesh;
}

function makeWetGround() {
  const centers = new THREE.InstancedBufferAttribute(new Float32Array(SURFACE_CELLS * 4), 4).setUsage(THREE.DynamicDrawUsage);
  const shapes = new THREE.InstancedBufferAttribute(new Float32Array(SURFACE_CELLS * 4), 4).setUsage(THREE.DynamicDrawUsage);
  const geometry = new THREE.InstancedBufferGeometry();
  geometry.instanceCount = 0;
  geometry.setIndex([0, 1, 2, 0, 2, 3]);
  geometry.setAttribute('position', new THREE.Float32BufferAttribute([-1, 0, -1, 1, 0, -1, 1, 0, 1, -1, 0, 1], 3));
  geometry.setAttribute('aCenter', centers);
  geometry.setAttribute('aShape', shapes);
  const material = new THREE.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    side: THREE.DoubleSide,
    fog: true,
    uniforms: THREE.UniformsUtils.merge([
      THREE.UniformsLib.fog,
      { uTime: { value: 0 }, uRain: { value: 0 }, uWetness: { value: 0 } },
    ]),
    vertexShader: /* glsl */ `
      #include <fog_pars_vertex>
      attribute vec4 aCenter;
      attribute vec4 aShape;
      varying vec2 vFootprint;
      varying vec2 vRandom;
      varying float vGrazing;
      void main() {
        vec2 offset = position.xz * aCenter.w;
        vec3 local = aCenter.xyz + vec3(offset.x, dot(aShape.xy, offset), offset.y);
        vec4 mvPosition = modelViewMatrix * vec4(local, 1.0);
        vec3 slopeNormal = normalize(normalMatrix * vec3(-aShape.x, 1.0, -aShape.y));
        vGrazing = 1.0 - abs(dot(slopeNormal, normalize(-mvPosition.xyz)));
        vFootprint = position.xz;
        vRandom = aShape.zw;
        gl_Position = projectionMatrix * mvPosition;
        #include <fog_vertex>
      }
    `,
    fragmentShader: /* glsl */ `
      #include <fog_pars_fragment>
      uniform float uTime, uRain, uWetness;
      varying vec2 vFootprint;
      varying vec2 vRandom;
      varying float vGrazing;
      void main() {
        vec2 p = vFootprint;
        float angle = atan(p.y, p.x + 0.0001);
        float radius = length(p * vec2(0.93, 1.22));
        float edge = 0.77 + sin(angle * 3.0 + vRandom.x * 6.28) * 0.12 + cos(angle * 7.0) * 0.04;
        float puddle = 1.0 - smoothstep(edge * 0.71, edge, radius);
        float glint = (1.0 - smoothstep(0.04, 0.31, abs(p.x * 0.58 + p.y + 0.14))) * puddle;
        float sheen = puddle * uWetness * (0.13 + glint * (0.16 + vGrazing * 0.25));

        float age = fract(uTime * (0.76 + 0.56 * vRandom.y) + vRandom.x);
        float life = smoothstep(0.0, 0.08, age) * (1.0 - smoothstep(0.25, 0.80, age));
        vec2 contact = p - (vRandom - 0.5) * 0.45;
        float ripple = 1.0 - smoothstep(0.027, 0.085, abs(length(contact) - (0.03 + age * 0.62)));
        float splash = (1.0 - smoothstep(0.014, 0.105, length(contact))) * (1.0 - smoothstep(0.0, 0.19, age));
        float highlight = (ripple * life * 0.74 + splash * 0.51) * uRain;
        vec3 wetColor = mix(vec3(0.055, 0.09, 0.13), vec3(0.21, 0.32, 0.43), glint);
        vec3 color = mix(wetColor, vec3(0.48, 0.64, 0.83), clamp(highlight * 1.55, 0.0, 1.0));
        gl_FragColor = vec4(color, max(sheen, highlight));
        #include <fog_fragment>
      }
    `,
  });
  const mesh = new THREE.Mesh(geometry, material);
  mesh.name = 'Rain ripples and wet stone';
  mesh.frustumCulled = false;
  mesh.renderOrder = 5;
  return { mesh, centers, shapes };
}

export class WeatherSystem {
  readonly group = new THREE.Group();
  private readonly rain = makeRain();
  private readonly wetGround = makeWetGround();
  private readonly starlight = new ExplorationParticles('starlight');
  private readonly anchor = new THREE.Vector3(Infinity, Infinity, Infinity);
  private floorY: FloorHeight | undefined;
  private rainAmount = 0;
  private mistAmount = 0;
  private time = 0;
  private surfaceWetness = 0;

  constructor() {
    this.group.name = 'Outdoor weather';
    this.group.visible = false;
    this.group.add(this.rain, this.wetGround.mesh, this.starlight.points);
  }

  get wetness(): number { return this.surfaceWetness; }

  update(dt: number, focus: THREE.Vector3, weather: Weather, enabled: boolean, floorY?: FloorHeight): void {
    if (!enabled) {
      this.group.visible = false;
      this.anchor.set(Infinity, Infinity, Infinity);
      return;
    }
    const elapsed = Math.max(0, dt);
    const smoothing = 1 - Math.exp(-elapsed * 2.15);
    const raining = weather === 'rain';
    this.time += elapsed;
    this.rainAmount = THREE.MathUtils.lerp(this.rainAmount, Number(raining), smoothing);
    this.mistAmount = THREE.MathUtils.lerp(this.mistAmount, Number(weather === 'starlight_mist'), smoothing);
    this.surfaceWetness = THREE.MathUtils.lerp(this.surfaceWetness, Number(raining), 1 - Math.exp(-elapsed * (raining ? 1.25 : 0.44)));

    this.group.position.copy(focus);
    this.rain.visible = this.rainAmount > 0.015;
    this.rain.material.uniforms.uTime.value = this.time;
    this.rain.material.uniforms.uStrength.value = this.rainAmount;
    this.starlight.points.visible = this.mistAmount > 0.015;
    this.starlight.update(this.time, this.mistAmount);
    this.wetGround.mesh.visible = this.surfaceWetness > 0.015 || this.rain.visible;
    if (this.wetGround.mesh.visible) this.updateWetGround(focus, floorY);
    this.group.visible = this.rain.visible || this.starlight.points.visible || this.wetGround.mesh.visible;
  }

  private updateWetGround(focus: THREE.Vector3, floorY?: FloorHeight): void {
    const cellX = Math.floor(focus.x / SURFACE_SPACING);
    const cellZ = Math.floor(focus.z / SURFACE_SPACING);
    const worldX = cellX * SURFACE_SPACING;
    const worldZ = cellZ * SURFACE_SPACING;
    const worldY = floorY ? 0 : focus.y;
    const { mesh, centers, shapes } = this.wetGround;
    if (this.anchor.x !== worldX || this.anchor.y !== worldY || this.anchor.z !== worldZ || this.floorY !== floorY) {
      this.floorY = floorY;
      this.anchor.set(worldX, worldY, worldZ);
      let count = 0;
      for (let z = -SURFACE_GRID_RADIUS; z <= SURFACE_GRID_RADIUS; z++) {
        for (let x = -SURFACE_GRID_RADIUS; x <= SURFACE_GRID_RADIUS; x++) {
          const hash = Math.imul(x + cellX, 73_856_093) ^ Math.imul(z + cellZ, 19_349_663);
          const random = mulberry32(hash);
          const offsetX = (x + (random() - 0.5) * 0.92) * SURFACE_SPACING;
          const offsetZ = (z + (random() - 0.5) * 0.92) * SURFACE_SPACING;
          const px = offsetX + worldX;
          const pz = offsetZ + worldZ;
          const height = floorY ? floorY(px, pz) : worldY;
          if (!Number.isFinite(height)) continue;
          const dx = floorY ? (floorY(px + 0.25, pz) - height) * 4 : 0;
          const dz = floorY ? (floorY(px, pz + 0.25) - height) * 4 : 0;
          if (!Number.isFinite(dx) || !Number.isFinite(dz) || Math.abs(dx) > 0.9 || Math.abs(dz) > 0.9) continue;
          centers.setXYZW(count, offsetX, height - worldY + SURFACE_OFFSET, offsetZ, 0.42 + random() * 0.60);
          shapes.setXYZW(count, dx, dz, random(), random());
          count++;
        }
      }
      mesh.geometry.instanceCount = count;
      centers.needsUpdate = true;
      shapes.needsUpdate = true;
    }
    mesh.position.copy(this.anchor).sub(focus);
    mesh.material.uniforms.uTime.value = this.time;
    mesh.material.uniforms.uRain.value = this.rainAmount;
    mesh.material.uniforms.uWetness.value = this.surfaceWetness;
  }

  dispose(): void {
    this.group.removeFromParent();
    this.rain.geometry.dispose();
    this.rain.material.dispose();
    this.wetGround.mesh.geometry.dispose();
    this.wetGround.mesh.material.dispose();
    this.starlight.dispose();
  }
}
