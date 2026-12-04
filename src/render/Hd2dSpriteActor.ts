import * as THREE from 'three';
import type { ActorPose, ActorSockets, HdGlbActor } from '../world/HdGlbActor';

// Marks in the trimmed illustration, measured from the bottom left.
type Mark = readonly [number, number];
interface Drawing { grip: Mark; tip: Mark; head: Mark; offhand?: Mark }
const DRAWINGS: Record<string, Drawing> = {
  ash:   { grip: [.53,.46], tip: [.98,.15], head: [.54,.88] },
  lyra:  { grip: [.72,.60], tip: [.92,.83], head: [.56,.88] },
  bram:  { grip: [.56,.47], tip: [.96,.47], head: [.50,.88] },
  silas: { grip: [.38,.45], tip: [.82,.29], head: [.65,.90], offhand: [.83,.54] },
  kael:  { grip: [.82,.66], tip: [.98,.69], head: [.52,.83] },
  sera:  { grip: [.50,.38], tip: [.85,.18], head: [.48,.88], offhand: [.23,.49] },
  boss:  { grip: [.13,.48], tip: [.78,.02], head: [.51,.87] },
  grunt: { grip: [.55,.45], tip: [.91,.60], head: [.5,.83] },
  caster:{ grip: [.69,.44], tip: [.88,.83], head: [.5,.82] },
  brute: { grip: [.61,.48], tip: [.86,.86], head: [.48,.82] },
  mia:   { grip: [.6,.48], tip: [.65,.50], head: [.5,.83] },
};
const ALIASES: Record<string, string> = { patrol: 'grunt', boss_warden: 'boss', boss_silas: 'silas' };
const loader = new THREE.TextureLoader();
const textures = new Map<string, { pending: Promise<THREE.Texture>; users: number }>();
const actors = new Set<Hd2dSpriteActor>();
const world = new THREE.Vector3(), right = new THREE.Vector3(), forward = new THREE.Vector3();
const parentRotation = new THREE.Quaternion(), view = new THREE.Euler(0, 0, 0, 'YXZ');
const durations: Partial<Record<ActorPose, number>> = { attack: .57, cast: .88, draw: .64, react: .42, dash: .45 };

export function frameIllustratedActors(camera: THREE.PerspectiveCamera, night: number, wet: boolean): void {
  right.set(1, 0, 0).applyQuaternion(camera.quaternion);
  for (const actor of actors) {
    let parent: THREE.Object3D | null = actor.root;
    while (parent?.visible) parent = parent.parent;
    if (!parent && actor.root.parent) actor.faceCamera(camera, night, wet);
  }
}

export async function loadIllustratedActor(name: string, height: number): Promise<HdGlbActor | null> {
  const id = ALIASES[name] ?? name;
  const drawing = DRAWINGS[id];
  if (!drawing) return null;
  let entry = textures.get(id);
  if (!entry) {
    const pending = loader.loadAsync('/art/cast/' + id + '.webp').then(texture => {
      texture.colorSpace = THREE.SRGBColorSpace;
      texture.anisotropy = 4;
      return texture;
    });
    textures.set(id, entry = { pending, users: 0 });
  }
  entry.users++;
  const release = () => {
    if (--entry.users !== 0) return;
    textures.delete(id);
    void entry.pending.then(texture => texture.dispose(), () => {});
  };
  try {
    return new Hd2dSpriteActor(id, await entry.pending, height, drawing, release);
  } catch {
    release();
    return null;
  }
}

class Hd2dSpriteActor implements HdGlbActor {
  readonly root = new THREE.Group();
  readonly assetSource = 'illustration';
  readonly isExternalOverride = false;
  readonly clips = Object.keys(durations);
  readonly flashUniform = { value: 0 };
  readonly sockets: ActorSockets;
  private readonly frame = new THREE.Group();
  private readonly artwork: THREE.Mesh<THREE.PlaneGeometry, THREE.MeshBasicMaterial>;
  private readonly contact: THREE.Mesh<THREE.PlaneGeometry, THREE.ShaderMaterial>;
  private readonly base: THREE.BufferAttribute;
  private readonly uvMarks: [THREE.Object3D, Mark][] = [];
  private readonly gaze = new THREE.Vector3();
  private watching = false;
  private pose: ActorPose = 'idle';
  private elapsed = 0;
  private time = 0;
  private facing = 1;
  private readonly width: number;

  constructor(id: string, texture: THREE.Texture, private readonly height: number, drawing: Drawing, private readonly release: () => void) {
    this.root.name = 'Illustrated ' + id;
    const image = texture.image as HTMLImageElement;
    this.width = height * image.naturalWidth / image.naturalHeight;
    const geometry = new THREE.PlaneGeometry(this.width, height, 16, 18);
    geometry.translate(0, height / 2, 0);
    this.base = geometry.getAttribute('position').clone() as THREE.BufferAttribute;
    const material = new THREE.MeshBasicMaterial({ map: texture, alphaTest: .44, side: THREE.DoubleSide });
    material.onBeforeCompile = shader => {
      shader.uniforms.hitFlash = this.flashUniform;
      shader.fragmentShader = 'uniform float hitFlash;\n' + shader.fragmentShader.replace(
        '#include <opaque_fragment>',
        'outgoingLight = mix(outgoingLight, vec3(1.25,1.06,.88), clamp(hitFlash,0.,1.)*.8);\n#include <opaque_fragment>\ngl_FragColor.a = 2.;'
      );
    };
    this.artwork = new THREE.Mesh(geometry, material);
    this.artwork.castShadow = true;
    const shadow = new THREE.ShaderMaterial({
      transparent: true, depthWrite: false,
      vertexShader: 'varying vec2 v; void main(){v=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
      fragmentShader: 'varying vec2 v; void main(){float a=1.-smoothstep(.06,.49,length(v-.5));gl_FragColor=vec4(.016,.021,.027,.36*a*a);}',
    });
    this.contact = new THREE.Mesh(new THREE.PlaneGeometry(height * .66, height * .32).rotateX(-Math.PI/2), shadow);
    this.contact.position.y = .022;
    this.root.add(this.contact);
    this.frame.add(this.artwork);
    this.root.add(this.frame);
    const mark = (uv: Mark) => {
      const anchor = new THREE.Object3D();
      this.frame.add(anchor);
      this.uvMarks.push([anchor, uv]);
      return anchor;
    };
    const weaponBase = mark(drawing.grip), weaponTip = mark(drawing.tip);
    this.sockets = { head: mark(drawing.head), weaponBase, weaponTip, cast: weaponTip,
      offhandBase: drawing.offhand && mark(drawing.offhand), offhandTip: drawing.offhand && mark([drawing.offhand[0]+.12,drawing.offhand[1]-.1]) };
    this.update(0);
    actors.add(this);
  }

  playPose(next: ActorPose, restart = false): void {
    if (this.pose === next && !restart) return;
    this.pose = next;
    this.elapsed = 0;
  }

  setGaze(target: THREE.Vector3 | null): void {
    this.watching = target !== null;
    if (target) this.gaze.copy(target);
  }

  faceCamera(camera: THREE.PerspectiveCamera, night: number, wet: boolean): void {
    this.root.getWorldPosition(world);
    this.root.getWorldQuaternion(parentRotation);
    if (this.watching) forward.copy(this.gaze).sub(world);
    else forward.set(0,0,-1).applyQuaternion(parentRotation);
    const direction = forward.dot(right);
    if (Math.abs(direction) > .19) this.facing = Math.sign(direction);
    const dx = camera.position.x - world.x, dz = camera.position.z - world.z;
    view.set(-Math.min(.60, Math.atan2(camera.position.y-world.y, Math.hypot(dx,dz)) * .65), Math.atan2(dx,dz), 0, 'YXZ');
    this.frame.quaternion.setFromEuler(view).premultiply(parentRotation.invert());
    this.frame.scale.x = this.facing;
    const shade = wet ? .09 : 0;
    this.artwork.material.color.setRGB(1 - .35*night-shade, .96 - .29*night-shade, .92 - .10*night);
  }

  update(dt: number): void {
    this.time += dt;
    this.elapsed += dt;
    const duration = durations[this.pose];
    if (duration && this.elapsed >= duration) this.playPose('idle');
    const moving = this.pose === 'run' || this.pose === 'walk' || this.pose === 'backstep';
    const stride = moving ? Math.sin(this.time * (this.pose === 'run' ? 13 : 8)) : 0;
    const beat = duration ? Math.sin(Math.PI * Math.min(1,this.elapsed / duration)) : 0;
    const swing = this.pose === 'attack' ? -Math.sin(2*Math.PI*this.elapsed/.57)*beat*.23
      : this.pose === 'react' ? -.13*beat : this.pose === 'dash' ? .18*beat : this.pose === 'draw' ? -.07*beat : 0;
    const lift = this.pose === 'cast' ? .07*beat : 0;
    const breath = Math.sin(this.time*2.6)*.007;
    const fall = this.pose === 'dead' ? Math.min(1,this.elapsed/.5) : 0;
    const coords = this.artwork.geometry.getAttribute('position') as THREE.BufferAttribute;
    const place = (x: number, y: number, out: THREE.Vector3) => {
      const leg = 1 - THREE.MathUtils.smoothstep(y, .03,.46);
      const side = Math.tanh(x * 12);
      const step = leg * stride * side;
      const nx = x + swing*y*y + step*.052 + fall*y*.40;
      const ny = y*(1 + breath + lift - fall*.75) + Math.max(0,step)*.063 + Math.abs(stride)*.018;
      return out.set(nx*this.width, ny*this.height, 0);
    };
    for (let i=0; i<coords.count; i++) {
      place(this.base.getX(i)/this.width, this.base.getY(i)/this.height, world);
      coords.setXYZ(i,world.x,world.y,0);
    }
    coords.needsUpdate = true;
    for (const [anchor, uv] of this.uvMarks) place(uv[0]-.5, uv[1], anchor.position);
  }

  dispose(): void {
    if (!actors.delete(this)) return;
    this.root.removeFromParent();
    this.contact.geometry.dispose();
    this.contact.material.dispose();
    this.artwork.geometry.dispose();
    this.artwork.material.dispose();
    this.release();
  }
}
