import * as THREE from 'three';
import { dyno, type GsplatModifier, type SplatMesh } from '@sparkjsdev/spark';

export type ExplorationArea = 'hub' | 'wilderness';

const PROFILES = {
  hub: { horizon: 0xe1b998, zenith: 0x4e759f, cloud: 0xffdfbb, density: 0.014, light: 2.2 },
  wilderness: { horizon: 0xa7b9c5, zenith: 0x3c6087, cloud: 0xd6d8e0, density: 0.023, light: 1.85 },
};
const SUN_DIRECTION = new THREE.Vector3(-0.48, 0.74, 0.36).normalize();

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
  private readonly cameraForward = dyno.dynoVec3(new THREE.Vector3());
  private readonly horizon = new THREE.Color();
  private readonly zenith = new THREE.Color();
  private readonly cloud = new THREE.Color();
  private readonly skyMaterial = new THREE.ShaderMaterial({
    side: THREE.BackSide,
    depthWrite: false,
    fog: false,
    uniforms: {
      horizon: { value: this.horizon },
      zenith: { value: this.zenith },
      cloud: { value: this.cloud },
      sunDirection: { value: SUN_DIRECTION },
      time: { value: 0 },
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
      uniform float time;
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
        color += cloud * (0.18 * pow(sun, 8.0) + 0.9 * pow(sun, 320.0));
        vec2 drift = direction.xz * (6.0 / (height + 0.23)) + vec2(time * 0.035, 0.0);
        float vapor = 0.66 * noise(drift) + 0.24 * noise(drift * 2.15) + 0.1 * noise(drift * 4.3);
        float cloudBand = smoothstep(0.015, 0.16, height) * (1.0 - smoothstep(0.55, 0.86, height));
        color = mix(color, cloud, 0.54 * cloudBand * smoothstep(0.5, 0.78, vapor));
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
      uniforms: { tint: { value: this.cloud } },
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
        varying vec3 vNormal;
        varying vec3 vView;
        varying float vHeight;
        void main() {
          float crossSection = abs(dot(normalize(vNormal), normalize(vView)));
          float lengthFade = smoothstep(0.0, 0.20, vHeight) * (1.0 - smoothstep(0.42, 1.0, vHeight));
          gl_FragColor = vec4(tint, crossSection * crossSection * lengthFade * 0.13);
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
    this.shaft.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), SUN_DIRECTION);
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
          inTypes: { gsplat: dyno.Gsplat, cam: 'vec3', look: 'vec3', fog: 'vec3', density: 'float' },
          outTypes: { gsplat: dyno.Gsplat },
          inputs: {
            gsplat, cam: this.cameraPosition, look: this.cameraForward,
            fog: this.fogColor, density: this.fogDensity,
          },
          statements: ({ inputs: i, outputs: o }) => [`
            ${o.gsplat} = ${i.gsplat};
            {
              float depth = max(0.0, dot(${o.gsplat}.center - ${i.cam}, ${i.look}));
              float haze = 1.0 - exp(-pow(depth * ${i.density}, 2.0));
              ${o.gsplat}.rgba.rgb = mix(${o.gsplat}.rgba.rgb, ${i.fog}, haze);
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
    this.hemisphere.color.setHex(area ? 0xcbdfff : 0xd8e8ff);
    this.hemisphere.groundColor.setHex(area ? 0x514c68 : 0x3b304f);
    this.hemisphere.intensity = area ? 0.93 : 1.2;
    this.sun.color.setHex(area ? 0xffdab4 : 0xfff0d4);
    if (!area) {
      this.scene.fog = null;
      this.scene.environment = null;
      this.sun.position.set(18, 30, 16);
      this.sun.target.position.set(0, 0, 0);
      this.sun.intensity = 1.5;
      return;
    }
    const profile = PROFILES[area];
    this.shaft.position
      .set(area === 'hub' ? 4.2 : -6.4, 0.15, area === 'hub' ? -10 : -2)
      .addScaledVector(SUN_DIRECTION, 8.5);
    this.horizon.setHex(profile.horizon).convertSRGBToLinear();
    this.zenith.setHex(profile.zenith).convertSRGBToLinear();
    this.cloud.setHex(profile.cloud).convertSRGBToLinear();
    this.fog.color.copy(this.horizon);
    this.fog.density = profile.density;
    this.fogDensity.value = profile.density;
    this.fogColor.value.set(this.horizon.r, this.horizon.g, this.horizon.b);
    this.scene.fog = this.fog;
    this.scene.environment = (this.reflection ??= this.makeReflection()).texture;
    this.scene.environmentIntensity = 0.55;
    this.sun.intensity = profile.light;
  }

  update(camera: THREE.Camera, focus: THREE.Vector3, time: number, shadows: boolean): void {
    const active = this.area !== null;
    this.renderer.shadowMap.enabled = active && shadows;
    this.sun.castShadow = active && shadows;
    if (!active) return;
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
    this.sun.position.copy(this.sun.target.position).addScaledVector(SUN_DIRECTION, 30);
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
