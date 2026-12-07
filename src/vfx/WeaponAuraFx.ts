// Lightweight 3D weapon-socket enchantment aura & tip-sparkle VFX for epic/legendary gear.
// Reads `sockets.weaponBase` -> `sockets.weaponTip` from Hd2dSpriteActor (or 3D rig)
// so equipping a legendary sword immediately shows blade glow & rising elemental motes
// both in Dawnstar Citadel exploration and on the Tactics battlefield.

import * as THREE from 'three';
import type { GearItem } from '../story/StoryData';
import type { ActorSockets } from '../world/HdGlbActor';

export type WeaponAuraStyle = 'none' | 'ember' | 'frost' | 'void' | 'aurora';

interface AuraPalette {
  core: string;
  spark: string;
  driftY: number;
  count: number;
  size: number;
}

const AURA_STYLES: Record<Exclude<WeaponAuraStyle, 'none'>, AuraPalette> = {
  ember:  { core: '#ff8a2a', spark: '#ffe66d', driftY: 0.72, count: 18, size: 0.14 },
  frost:  { core: '#68b8f0', spark: '#d6f4ff', driftY: -0.38, count: 18, size: 0.13 },
  void:   { core: '#a85cf0', spark: '#ffda66', driftY: 0.42, count: 22, size: 0.15 },
  aurora: { core: '#48c77e', spark: '#ffda66', driftY: 0.52, count: 22, size: 0.15 },
};

export function resolveWeaponAura(item: GearItem | undefined): WeaponAuraStyle {
  if (!item || item.slot !== 'weapon') return 'none';
  if (item.id === 'silas_frostblade') return 'frost';
  if (item.id === 'void_end_blade' || item.id === 'weapon_starbreaker_proto') return 'void';
  if (item.id === 'astral_twinblade' || item.id === 'ancient_star_blade') return 'aurora';
  if (item.id === 'warden_emberblade' || item.rarity === 'legendary') return 'ember';
  if (item.rarity === 'epic' && item.slashPalette) return 'void';
  return 'none';
}

interface ParticleSlot {
  age: number;
  life: number;
  pos: THREE.Vector3;
  vel: THREE.Vector3;
}

export class WeaponAuraFx {
  readonly group = new THREE.Group();
  private style: WeaponAuraStyle = 'none';
  private readonly maxParticles = 24;
  private readonly slots: ParticleSlot[] = [];
  private readonly positions: Float32Array;
  private readonly colors: Float32Array;
  private readonly geo: THREE.BufferGeometry;
  private readonly mat: THREE.PointsMaterial;
  private readonly points: THREE.Points;
  private readonly tipFlare: THREE.Mesh<THREE.OctahedronGeometry, THREE.MeshBasicMaterial>;
  private readonly baseW = new THREE.Vector3();
  private readonly tipW = new THREE.Vector3();
  private readonly tmpColorA = new THREE.Color();
  private readonly tmpColorB = new THREE.Color();
  private spawnAcc = 0;

  constructor() {
    this.group.name = 'WeaponAuraFx';
    this.group.visible = false;

    this.positions = new Float32Array(this.maxParticles * 3);
    this.colors = new Float32Array(this.maxParticles * 3);
    for (let i = 0; i < this.maxParticles; i++) {
      this.slots.push({
        age: 1,
        life: 0.5,
        pos: new THREE.Vector3(0, -99, 0),
        vel: new THREE.Vector3(),
      });
    }

    this.geo = new THREE.BufferGeometry();
    this.geo.setAttribute('position', new THREE.BufferAttribute(this.positions, 3));
    this.geo.setAttribute('color', new THREE.BufferAttribute(this.colors, 3));

    this.mat = new THREE.PointsMaterial({
      size: 0.14,
      vertexColors: true,
      transparent: true,
      opacity: 0.92,
      blending: THREE.AdditiveBlending,
      depthWrite: false,
      sizeAttenuation: true,
    });

    this.points = new THREE.Points(this.geo, this.mat);
    this.points.frustumCulled = false;
    this.points.renderOrder = 22;
    this.group.add(this.points);

    this.tipFlare = new THREE.Mesh(
      new THREE.OctahedronGeometry(0.11, 0),
      new THREE.MeshBasicMaterial({
        color: '#ffe66d',
        transparent: true,
        opacity: 0.82,
        blending: THREE.AdditiveBlending,
        depthWrite: false,
      }),
    );
    this.tipFlare.renderOrder = 23;
    this.group.add(this.tipFlare);
  }

  setWeapon(item: GearItem | undefined): void {
    const next = resolveWeaponAura(item);
    if (next === this.style) return;
    this.style = next;
    this.group.visible = next !== 'none';
    if (next === 'none') return;
    const cfg = AURA_STYLES[next];
    this.mat.size = cfg.size;
    this.tipFlare.material.color.set(cfg.spark);
    this.tmpColorA.set(cfg.core);
    this.tmpColorB.set(cfg.spark);
  }

  update(dt: number, t: number, sockets: ActorSockets | undefined, visible = true): void {
    if (this.style === 'none' || !visible || !sockets?.weaponBase || !sockets?.weaponTip) {
      this.group.visible = false;
      return;
    }
    this.group.visible = true;
    const cfg = AURA_STYLES[this.style];

    sockets.weaponBase.getWorldPosition(this.baseW);
    sockets.weaponTip.getWorldPosition(this.tipW);

    // Pulsing star-glint at the weapon tip
    const pulse = 0.72 + 0.35 * Math.sin(t * 7.2);
    this.tipFlare.position.copy(this.tipW);
    this.tipFlare.rotation.y = t * 3.4;
    this.tipFlare.rotation.z = t * 2.1;
    this.tipFlare.scale.setScalar(pulse);

    // Emit elemental motes along the blade segment (weaponBase -> weaponTip)
    this.spawnAcc = Math.min(this.spawnAcc + dt * cfg.count * 1.9, this.maxParticles);
    while (this.spawnAcc >= 1) {
      this.spawnAcc -= 1;
      const dead = this.slots.find((s) => s.age >= s.life);
      if (!dead) {
        this.spawnAcc = 0;
        break;
      }
      const u = 0.15 + Math.random() * 0.85;
      dead.pos.lerpVectors(this.baseW, this.tipW, u);
      dead.pos.x += (Math.random() - 0.5) * 0.12;
      dead.pos.y += (Math.random() - 0.5) * 0.12;
      dead.pos.z += (Math.random() - 0.5) * 0.12;
      dead.vel.set(
        (Math.random() - 0.5) * 0.28,
        cfg.driftY * (0.65 + Math.random() * 0.7),
        (Math.random() - 0.5) * 0.28,
      );
      dead.age = 0;
      dead.life = 0.32 + Math.random() * 0.38;
    }

    for (let i = 0; i < this.maxParticles; i++) {
      const slot = this.slots[i];
      if (slot.age < slot.life) {
        slot.age += dt;
        slot.pos.addScaledVector(slot.vel, dt);
        const fade = Math.max(0, 1 - slot.age / slot.life);
        const c = i % 2 === 0 ? this.tmpColorA : this.tmpColorB;
        this.positions[i * 3] = slot.pos.x;
        this.positions[i * 3 + 1] = slot.pos.y;
        this.positions[i * 3 + 2] = slot.pos.z;
        this.colors[i * 3] = c.r * fade;
        this.colors[i * 3 + 1] = c.g * fade;
        this.colors[i * 3 + 2] = c.b * fade;
      } else {
        this.positions[i * 3 + 1] = -999;
      }
    }
    this.geo.attributes.position.needsUpdate = true;
    this.geo.attributes.color.needsUpdate = true;
  }

  dispose(): void {
    this.geo.dispose();
    this.mat.dispose();
    this.tipFlare.geometry.dispose();
    this.tipFlare.material.dispose();
  }
}
