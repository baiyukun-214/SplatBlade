import * as THREE from 'three';
import { dyno, type GsplatModifier, type SplatMesh } from '@sparkjsdev/spark';
import type { TimeOfDay, Weather, WorldClockState } from '../world/WorldClock';

export type ExplorationArea = 'hub' | 'wilderness';
export type AtmosphereDistrict = 'plaza' | 'forge' | 'memorial' | 'council' | 'wilderness';

const DAYLIGHT = {
  dawn: { horizon: 0xf1b69d, zenith: 0x547ca9, cloud: 0xffd0ad, sun: 0xffbc86, fill: 0xb8d4f6, direction: [0.84, 0.47, 0.34], key: 1.72, ambient: 0.84, terrain: 0.88, night: 0.26, bloom: 0.25 },
  noon: { horizon: 0xc6d9e6, zenith: 0x4f8bc6, cloud: 0xe7eef2, sun: 0xfff3d9, fill: 0xd1e6ff, direction: [-0.30, 0.86, 0.40], key: 2.35, ambient: 1.04, terrain: 1.05, night: 0, bloom: 0.20 },
  dusk: { horizon: 0xe9a88a, zenith: 0x445988, cloud: 0xffbeaa, sun: 0xffab76, fill: 0x9eb7e6, direction: [-0.86, 0.36, 0.37], key: 1.65, ambient: 0.76, terrain: 0.77, night: 0.54, bloom: 0.27 },
  night: { horizon: 0x455d82, zenith: 0x202e56, cloud: 0x57688b, sun: 0x8eaff8, fill: 0x91afe7, direction: [-0.55, 0.73, -0.39], key: 0.60, ambient: 0.56, terrain: 0.46, night: 1, bloom: 0.32 },
} as const satisfies Record<TimeOfDay, object>;

const DISTRICT_FOG: Record<AtmosphereDistrict, { density: number; tint: number; light: number }> = {
  plaza: { density: 0.011, tint: 0xe3bba4, light: 1.00 },
  forge: { density: 0.014, tint: 0xc9835e, light: 0.95 },
  memorial: { density: 0.018, tint: 0xbbb4d0, light: 0.90 },
  council: { density: 0.013, tint: 0xc6c7d9, light: 1.02 },
  wilderness: { density: 0.021, tint: 0xa6bac6, light: 0.9 },
};

const WEATHER_LIGHT = {
  clear: { tint: 0xd9e6f0, haze: 0, cloud: 0.49, light: 1, sky: 0, bloom: 0 },
  rain: { tint: 0x657f98, haze: 0.018, cloud: 0.85, light: 0.62, sky: 0.47, bloom: -0.05 },
  starlight_mist: { tint: 0x9d95cc, haze: 0.026, cloud: 0.63, light: 0.85, sky: 0.31, bloom: 0.13 },
} satisfies Record<Weather, object>;

function linearColor(hex: number): THREE.Color {
  const color = new THREE.Color(hex);
  return THREE.ColorManagement.enabled ? color : color.convertSRGBToLinear();
}

function makeLook(timeOfDay: TimeOfDay, weather: Weather, district: AtmosphereDistrict) {
  const day = DAYLIGHT[timeOfDay];
  const conditions = WEATHER_LIGHT[weather];
  const local = DISTRICT_FOG[district];
  const weatherTint = linearColor(conditions.tint);
  const horizon = linearColor(day.horizon).lerp(weatherTint, conditions.sky);
  return {
    horizon,
    zenith: linearColor(day.zenith).lerp(weatherTint, conditions.sky * 0.56),
    cloud: linearColor(day.cloud).lerp(weatherTint, conditions.sky * 1.35),
    fog: horizon.clone().lerp(linearColor(local.tint), 0.16 * (1 - day.night * 0.9)),
    sun: linearColor(day.sun).lerp(weatherTint, conditions.sky * 0.56),
    fill: linearColor(day.fill).lerp(weatherTint, conditions.sky * 0.5),
    direction: new THREE.Vector3(...day.direction).normalize(),
    key: day.key * conditions.light * local.light,
    ambient: day.ambient * (0.79 + conditions.light * 0.21),
    density: local.density + conditions.haze + day.night * 0.003,
    terrain: day.terrain * (0.75 + conditions.light * 0.25),
    night: day.night,
    bloom: day.bloom + conditions.bloom,
    clouds: conditions.cloud,
    shaft: conditions.light * (1 - day.night * 0.84),
  };
}

function terrainReceiver(radius: number, floorY: (x: number, z: number) => number, material: THREE.ShadowMaterial) {
  const size = radius * 2;
  const segments = Math.ceil(size / 0.65);
  const geometry = new THREE.PlaneGeometry(size, size, segments, segments);
  geometry.rotateX(-Math.PI / 2);
  const vertices = geometry.attributes.position;
  for (let i = 0; i < vertices.count; i++) {
    vertices.setY(i, floorY(vertices.getX(i), vertices.getZ(i)) + 0.075);
  }
  geometry.computeVertexNormals();
  const receiver = new THREE.Mesh(geometry, material);
  receiver.receiveShadow = true;
  receiver.renderOrder = 4;
  return receiver;
}

export class ExplorationAtmosphere {
  private readonly fog = new THREE.FogExp2(0xffffff);
  private readonly hemisphere = new THREE.HemisphereLight(0xd8e8ff, 0x3b304f, 1.2);
  private readonly sun = new THREE.DirectionalLight(0xfff0d4, 1.5);
  private readonly cameraPosition = dyno.dynoVec3(new THREE.Vector3());
  private readonly fogColor = dyno.dynoVec3(new THREE.Vector3());
  private readonly fogDensity = dyno.dynoFloat(0);
  private readonly terrainLight = dyno.dynoFloat(1);
  private readonly terrainTint = dyno.dynoVec3(new THREE.Vector3(1, 1, 1));
  private readonly cameraForward = dyno.dynoVec3(new THREE.Vector3());
  private readonly horizon = new THREE.Color();
  private readonly zenith = new THREE.Color();
  private readonly cloud = new THREE.Color();
  private readonly sunDirection = new THREE.Vector3(-0.48, 0.74, 0.36).normalize();
  private readonly up = new THREE.Vector3(0, 1, 0);
  private target = makeLook('dusk', 'clear', 'plaza');
  private clockState: Pick<WorldClockState, 'timeOfDay' | 'weather'> = { timeOfDay: 'dusk', weather: 'clear' };
  private district: AtmosphereDistrict = 'plaza';
  public nightLight = 0;
  public bloomStrength = 0.22;

  getSpriteEnvironment(): {
    topLight: THREE.Color;
    groundBounce: THREE.Color;
    fogColor: THREE.Color;
    fogDensity: number;
    exposure: number;
    groundTintStrength: number;
  } {
    const tLight = this.terrainLight.value;
    const tint = this.terrainTint.value;
    const topLight = new THREE.Color(
      THREE.MathUtils.lerp(1, this.sun.color.r * 0.62 + this.hemisphere.color.r * 0.52, 0.55) * tint.x,
      THREE.MathUtils.lerp(1, this.sun.color.g * 0.62 + this.hemisphere.color.g * 0.52, 0.55) * tint.y,
      THREE.MathUtils.lerp(1, this.sun.color.b * 0.62 + this.hemisphere.color.b * 0.52, 0.55) * tint.z,
    ).multiplyScalar(0.74 + tLight * 0.34);
    const groundBounce = new THREE.Color(
      (0.46 + this.hemisphere.color.r * 0.32) * tint.x,
      (0.45 + this.hemisphere.color.g * 0.32) * tint.y,
      (0.50 + this.hemisphere.color.b * 0.34) * tint.z,
    ).multiplyScalar(0.62 + tLight * 0.28);
    return {
      topLight,
      groundBounce,
      fogColor: this.fog.color,
      fogDensity: this.fog.density * 0.88,
      exposure: 0.92,
      groundTintStrength: 0.34,
    };
  }
  private readonly skyMaterial = new THREE.ShaderMaterial({
    side: THREE.BackSide,
    depthWrite: false,
    fog: false,
    uniforms: {
      horizon: { value: this.horizon },
      zenith: { value: this.zenith },
      cloud: { value: this.cloud },
      sunDirection: { value: this.sunDirection },
      time: { value: 0 },
      night: { value: 0 },
      cloudCover: { value: 0.49 },
      sunGlow: { value: 1 },
    },
    vertexShader: `
      varying vec3 vDirection;
      void main() {
        vDirection = position;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
      }
    `,
    fragmentShader: `
      varying vec3 vDirection;
      uniform vec3 horizon, zenith, cloud, sunDirection;
      uniform float time, night, cloudCover, sunGlow;
      float hash(vec2 p) {
        return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
      }
      float noise(vec2 p) {
        vec2 i = floor(p), f = fract(p);
        f = f * f * (3.0 - 2.0 * f);
        return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
                   mix(hash(i + vec2(0, 1)), hash(i + 1.0), f.x), f.y);
      }
      void main() {
        vec3 direction = normalize(vDirection);
        float height = max(0.0, direction.y);
        vec3 color = mix(horizon, zenith, smoothstep(0.0, 0.66, height));
        float sun = max(0.0, dot(direction, sunDirection));
        color += cloud * (0.18 * pow(sun, 8.0) + 0.9 * pow(sun, 320.0)) * sunGlow;
        vec2 drift = direction.xz * (6.0 / (height + 0.23)) + vec2(time * 0.035, 0.0);
        float vapor = 0.66 * noise(drift) + 0.24 * noise(drift * 2.15) + 0.1 * noise(drift * 4.3);
        float cloudBand = smoothstep(0.015, 0.16, height) * (1.0 - smoothstep(0.55, 0.86, height));
        float cover = cloudBand * smoothstep(0.62 - cloudCover * 0.26, 0.83 - cloudCover * 0.15, vapor);
        color = mix(color, cloud, cloudCover * cover);
        vec2 starCoordinate = vec2(atan(direction.z, direction.x), direction.y) * vec2(92.0, 142.0);
        vec2 cell = floor(starCoordinate);
        float star = smoothstep(0.994, 1.0, hash(cell));
        float pin = 1.0 - smoothstep(0.04, 0.27, length(fract(starCoordinate) - 0.5));
        float twinkle = 0.68 + 0.32 * sin(time * 1.9 + hash(cell + 12.0) * 6.28);
        color += vec3(0.60, 0.73, 1.0) * pin * star * twinkle * night * night * (1.0 - cover);
        gl_FragColor = vec4(color, 1.0);
      }
    `,
  });
  private readonly sky = new THREE.Mesh(new THREE.SphereGeometry(125, 32, 16), this.skyMaterial);
  private readonly shaft = new THREE.Mesh(
    new THREE.CylinderGeometry(0.25, 2.5, 17, 14, 1, true),
    new THREE.ShaderMaterial({
      transparent: true,
      blending: THREE.AdditiveBlending,
      depthWrite: false,
      uniforms: { tint: { value: this.cloud }, strength: { value: 1 } },
      vertexShader: `
        varying vec3 vNormal;
        varying vec3 vView;
        varying float vHeight;
        void main() {
          vec4 view = modelViewMatrix * vec4(position, 1.0);
          vNormal = normalMatrix * normal;
          vView = -view.xyz;
          vHeight = uv.y;
          gl_Position = projectionMatrix * view;
        }
      `,
      fragmentShader: `
        uniform vec3 tint;
        uniform float strength;
        varying vec3 vNormal;
        varying vec3 vView;
        varying float vHeight;
        void main() {
          float crossSection = abs(dot(normalize(vNormal), normalize(vView)));
          float lengthFade = smoothstep(0.0, 0.20, vHeight) * (1.0 - smoothstep(0.42, 1.0, vHeight));
          gl_FragColor = vec4(tint, crossSection * crossSection * lengthFade * strength * 0.13);
        }
      `,
    }),
  );
  private readonly shadowMaterial = new THREE.ShadowMaterial({ color: 0x201c27, opacity: 0.47, depthWrite: false });
  private readonly receivers: Partial<Record<ExplorationArea, ReturnType<typeof terrainReceiver>>> = {};
  private reflection: THREE.WebGLRenderTarget | null = null;
  private area: ExplorationArea | null = null;

  constructor(private readonly scene: THREE.Scene, private readonly renderer: THREE.WebGLRenderer) {
    this.sun.position.set(18, 30, 16);
    this.sun.shadow.mapSize.set(1024, 1024);
    const shadow = this.sun.shadow.camera;
    shadow.left = shadow.bottom = -16;
    shadow.right = shadow.top = 16;
    shadow.near = 0.5;
    shadow.far = 62;
    this.sun.shadow.normalBias = 0.045;
    this.sun.shadow.bias = -0.00018;
    this.sun.shadow.radius = 2.4;
    this.sky.renderOrder = -100;
    this.sky.visible = false;
    this.shaft.visible = false;
    this.shaft.quaternion.setFromUnitVectors(this.up, this.sunDirection);
    this.scene.add(this.hemisphere, this.sun, this.sun.target, this.sky, this.shaft);
    this.renderer.shadowMap.type = THREE.PCFShadowMap;
  }

  addGround(area: ExplorationArea, group: THREE.Group, radius: number, floorY: (x: number, z: number) => number): void {
    const receiver = terrainReceiver(radius, floorY, this.shadowMaterial);
    receiver.visible = false;
    this.receivers[area] = receiver;
    group.add(receiver);
  }

  applySplatFog(...meshes: (SplatMesh | null)[]): void {
    const modifier: GsplatModifier = dyno.dynoBlock(
      { gsplat: dyno.Gsplat }, { gsplat: dyno.Gsplat },
      ({ gsplat }) => {
        const node = new dyno.Dyno({
          inTypes: { gsplat: dyno.Gsplat, cam: 'vec3', look: 'vec3', fog: 'vec3', density: 'float', light: 'float', tint: 'vec3' },
          outTypes: { gsplat: dyno.Gsplat },
          inputs: {
            gsplat, cam: this.cameraPosition, look: this.cameraForward,
            fog: this.fogColor, density: this.fogDensity, light: this.terrainLight, tint: this.terrainTint,
          },
          statements: ({ inputs: i, outputs: o }) => [`
            ${o.gsplat} = ${i.gsplat};
            {
              float depth = max(0.0, dot(${o.gsplat}.center - ${i.cam}, ${i.look}));
              float haze = 1.0 - exp(-pow(depth * ${i.density}, 2.0));
              vec3 litColor = ${o.gsplat}.rgba.rgb * ${i.light} * ${i.tint};
              ${o.gsplat}.rgba.rgb = mix(litColor, ${i.fog}, haze);
            }
          `],
        });
        return { gsplat: node.outputs.gsplat };
      },
    );
    for (const mesh of meshes) {
      if (!mesh) continue;
      mesh.worldModifier = modifier;
      mesh.updateGenerator();
    }
  }

  setArea(area: ExplorationArea | null): void {
    if (area === this.area) return;
    this.area = area;
    this.sky.visible = area !== null;
    this.shaft.visible = area !== null;
    if (!area) {
      this.hemisphere.color.setHex(0xd8e8ff);
      this.hemisphere.groundColor.setHex(0x3b304f);
      this.hemisphere.intensity = 1.2;
      this.sun.color.setHex(0xfff0d4);
      this.scene.fog = null;
      this.scene.environment = null;
      this.sun.position.set(18, 30, 16);
      this.sun.target.position.set(0, 0, 0);
      this.sun.intensity = 1.5;
      return;
    }
    this.hemisphere.groundColor.setHex(0x514c68);
    this.district = area === 'wilderness' ? 'wilderness' : (this.district === 'wilderness' ? 'plaza' : this.district);
    this.target = makeLook(this.clockState.timeOfDay, this.clockState.weather, this.district);
    if (!this.reflection) {
      const look = this.target;
      this.target = makeLook('noon', 'clear', 'plaza');
      this.blendLook(1);
      this.reflection = this.makeReflection();
      this.target = look;
    }
    this.scene.fog = this.fog;
    this.scene.environment = this.reflection.texture;
    this.blendLook(1);
  }

  setClock(state: WorldClockState, district?: AtmosphereDistrict): void {
    const nextDistrict = district ?? (this.area === 'wilderness' ? 'wilderness' : 'plaza');
    if (state.timeOfDay === this.clockState.timeOfDay && state.weather === this.clockState.weather && nextDistrict === this.district) return;
    this.clockState = { timeOfDay: state.timeOfDay, weather: state.weather };
    this.district = nextDistrict;
    this.target = makeLook(state.timeOfDay, state.weather, nextDistrict);
  }

  update(camera: THREE.Camera, focus: THREE.Vector3, time: number, shadows: boolean, dt = 1 / 60): void {
    const active = this.area !== null;
    this.renderer.shadowMap.enabled = active && shadows;
    this.sun.castShadow = active && shadows;
    if (!active) return;
    this.blendLook(1 - Math.exp(-Math.max(0, dt) * 2.0));
    for (const [area, receiver] of Object.entries(this.receivers)) {
      receiver.visible = this.area === area && shadows;
    }
    this.sky.position.copy(camera.position);
    this.skyMaterial.uniforms.time.value = time;
    this.cameraPosition.value.copy(camera.position);
    camera.getWorldDirection(this.cameraForward.value);
    // Stabilize the map as the camera follows the player through the landscape.
    const texel = 32 / this.sun.shadow.mapSize.x;
    this.sun.target.position.set(Math.round(focus.x / texel) * texel, focus.y, Math.round(focus.z / texel) * texel);
    this.sun.position.copy(this.sun.target.position).addScaledVector(this.sunDirection, 30);
    this.shaft.quaternion.setFromUnitVectors(this.up, this.sunDirection);
    this.shaft.position
      .set(this.area === 'hub' ? 4.2 : -6.4, 0.15, this.area === 'hub' ? -10 : -2)
      .addScaledVector(this.sunDirection, 8.5);
  }

  private blendLook(alpha: number): void {
    const look = this.target;
    const lerp = THREE.MathUtils.lerp;
    this.horizon.lerp(look.horizon, alpha);
    this.zenith.lerp(look.zenith, alpha);
    this.cloud.lerp(look.cloud, alpha);
    this.sun.color.lerp(look.sun, alpha);
    this.sunDirection.lerp(look.direction, alpha).normalize();
    this.hemisphere.color.lerp(look.fill, alpha);
    this.sun.intensity = lerp(this.sun.intensity, look.key, alpha);
    this.hemisphere.intensity = lerp(this.hemisphere.intensity, look.ambient, alpha);
    this.fog.color.lerp(look.fog, alpha);
    this.fog.density = lerp(this.fog.density, look.density, alpha);
    this.fogDensity.value = this.fog.density;
    this.fogColor.value.set(this.fog.color.r, this.fog.color.g, this.fog.color.b);
    this.terrainLight.value = lerp(this.terrainLight.value, look.terrain, alpha);
    this.nightLight = lerp(this.nightLight, look.night, alpha);
    this.bloomStrength = lerp(this.bloomStrength, look.bloom, alpha);
    this.terrainTint.value.set(1 - this.nightLight * 0.17, 1 - this.nightLight * 0.08, 1 + this.nightLight * 0.12);
    this.scene.environmentIntensity = lerp(this.scene.environmentIntensity, 0.42 * look.terrain + 0.12, alpha);
    this.skyMaterial.uniforms.night.value = this.nightLight;
    this.skyMaterial.uniforms.cloudCover.value = lerp(this.skyMaterial.uniforms.cloudCover.value, look.clouds, alpha);
    this.skyMaterial.uniforms.sunGlow.value = lerp(this.skyMaterial.uniforms.sunGlow.value, look.shaft, alpha);
    this.shaft.material.uniforms.strength.value = this.skyMaterial.uniforms.sunGlow.value;
  }

  private makeReflection(): THREE.WebGLRenderTarget {
    const skyScene = new THREE.Scene();
    const sky = new THREE.Mesh(this.sky.geometry, this.skyMaterial);
    skyScene.add(sky);
    const pmrem = new THREE.PMREMGenerator(this.renderer);
    const reflection = pmrem.fromScene(skyScene, 0.025, 0.1, 150, { size: 64 });
    pmrem.dispose();
    return reflection;
  }

  dispose(): void {
    this.scene.remove(this.hemisphere, this.sun, this.sun.target, this.sky, this.shaft);
    this.scene.environment = null;
    this.reflection?.dispose();
    this.sun.shadow.dispose();
    this.sky.geometry.dispose();
    this.skyMaterial.dispose();
    this.shaft.geometry.dispose();
    this.shaft.material.dispose();
    this.shadowMaterial.dispose();
    for (const receiver of Object.values(this.receivers)) receiver.geometry.dispose();
  }
}
