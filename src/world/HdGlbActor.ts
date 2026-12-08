// Loads authored GLB actors for exploration, cutscenes and tactics.

import * as THREE from 'three';
import { loadIllustratedActor } from '../render/Hd2dSpriteActor';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { applyActorMaterial, attachActorOutline, createActorOutlineMaterial } from './ActorMaterials';
import { attachStylizedCharacterMeshes, CHARACTER_LOOKS } from './StylizedCharacterBuilder';

const loader = new GLTFLoader();
const availabilityCache = new Map<string, Promise<boolean>>();
const SHIPPED_RIGS = new Set(['hero', 'lyra', 'bram', 'silas', 'kael', 'sera', 'boss']);
const ALLOW_CUSTOM_GLB_OVERRIDES =
  typeof location !== 'undefined' && new URLSearchParams(location.search).get('customModels') === '1';

/** Lightweight HEAD check so missing `.glb` files fail silently with zero console noise. */
async function glbExists(url: string): Promise<boolean> {
  let cached = availabilityCache.get(url);
  if (cached) return cached;
  cached = fetch(url, { method: 'HEAD' })
    .then((res) => {
      const ct = res.headers.get('content-type') ?? '';
      return res.ok && !ct.includes('text/html');
    })
    .catch(() => false);
  availabilityCache.set(url, cached);
  return cached;
}

interface WeaponSpec {
  nodes: readonly string[];
  axis?: 'y' | 'z';
  trail?: boolean;
}

interface ActorAsset {
  weapon: WeaponSpec;
  offhand?: WeaponSpec;
  cape?: string;
  hide?: readonly string[];
  eyes?: string;
}

const ACTOR_ASSETS: Readonly<Partial<Record<string, ActorAsset>>> = {
  ash: { weapon: { nodes: ['2H_Sword'] }, cape: 'Knight_Cape', hide: ['Knight_Helmet'] },
  lyra: { weapon: { nodes: ['2H_Staff', '1H_Wand'] }, cape: 'Mage_Cape' },
  bram: { weapon: { nodes: ['2H_Axe'] }, cape: 'Barbarian_Cape' },
  silas: { weapon: { nodes: ['Knife'] }, offhand: { nodes: ['Knife_Offhand'] }, cape: 'Rogue_Cape' },
  kael: { weapon: { nodes: ['2H_Bow', '2H_Crossbow'], axis: 'z' }, cape: 'Rogue_Cape' },
  patrol: { weapon: { nodes: ['1H_Sword'] }, eyes: 'Skeleton_Warrior_Eyes' },
  sera: {
    weapon: { nodes: ['1H_Hammer', '1H_Sword'] },
    offhand: { nodes: ['Badge_Shield', 'Rectangle_Shield'], trail: false },
    cape: 'Knight_Cape',
  },
  boss: {
    weapon: { nodes: ['2H_Mace', '2H_Sword', '2H_Axe', 'Skeleton_Warrior_Sword', '1H_Sword'] },
    offhand: { nodes: ['Skeleton_Warrior_Shield', 'Round_Shield'], trail: false },
    eyes: 'Skeleton_Warrior_Eyes',
  },
};

function findNode(model: THREE.Group, names: readonly string[]): THREE.Object3D | undefined {
  for (const name of names) {
    const node = model.getObjectByName(THREE.PropertyBinding.sanitizeNodeName(name));
    if (node) return node;
  }
  return undefined;
}

function isWithin(node: THREE.Object3D, parent: THREE.Object3D): boolean {
  for (let current: THREE.Object3D | null = node; current; current = current.parent) {
    if (current === parent) return true;
  }
  return false;
}

function addSocket(parent: THREE.Object3D, name: string, position = new THREE.Vector3()): THREE.Object3D {
  const socket = new THREE.Object3D();
  socket.name = name;
  socket.position.copy(position);
  parent.add(socket);
  return socket;
}

function addWeaponTip(weapon: THREE.Object3D | undefined, axis: 'y' | 'z' = 'y'): THREE.Object3D | undefined {
  if (!weapon) return undefined;
  weapon.updateWorldMatrix(true, true);
  const bounds = new THREE.Box3();
  const local = new THREE.Matrix4().copy(weapon.matrixWorld).invert();
  const meshBounds = new THREE.Box3();
  const transform = new THREE.Matrix4();
  weapon.traverseVisible((part) => {
    const mesh = part as THREE.Mesh;
    if (!mesh.isMesh) return;
    if (!mesh.geometry.boundingBox) mesh.geometry.computeBoundingBox();
    if (mesh.geometry.boundingBox) {
      transform.multiplyMatrices(local, mesh.matrixWorld);
      bounds.union(meshBounds.copy(mesh.geometry.boundingBox).applyMatrix4(transform));
    }
  });
  if (bounds.isEmpty()) return undefined;
  const tip = bounds.getCenter(new THREE.Vector3());
  tip[axis] = bounds.max[axis];
  return addSocket(weapon, 'BladeTip', tip);
}

export interface ActorSockets {
  readonly drawnBladeArc?: boolean;
  readonly weaponBase?: THREE.Object3D;
  readonly weaponTip?: THREE.Object3D;
  readonly offhandBase?: THREE.Object3D;
  readonly offhandTip?: THREE.Object3D;
  readonly cast?: THREE.Object3D;
  readonly head?: THREE.Object3D;
}

function bindEquipment(model: THREE.Group, name: string, asset: ActorAsset | undefined, bundled: boolean): {
  sockets: ActorSockets;
  held: THREE.Object3D[];
} {
  const rightHand = findNode(model, ['handslot.r', 'RightHandSocket', 'mixamorigRightHand']);
  const leftHand = findNode(model, ['handslot.l', 'LeftHandSocket', 'mixamorigLeftHand']);
  const weapon = findNode(model, asset?.weapon.nodes ?? []);
  const offhand = findNode(model, asset?.offhand?.nodes ?? []);

  if (bundled && (weapon || offhand)) {
    for (const slot of [rightHand, leftHand]) {
      for (const part of slot?.children ?? []) {
        if ((part as THREE.Mesh).isMesh) part.visible = part === weapon || part === offhand;
      }
    }
    for (const hidden of asset?.hide ?? []) {
      const node = findNode(model, [hidden]);
      if (node) node.visible = false;
    }
  }

  const weaponTip = findNode(model, ['WeaponTrailTip', 'WeaponTip', 'BladeTip', 'Muzzle'])
    ?? addWeaponTip(weapon, asset?.weapon.axis);
  const offhandTip = findNode(model, ['OffhandTrailTip', 'OffhandTip'])
    ?? (asset?.offhand?.trail === false ? undefined : addWeaponTip(offhand, asset?.offhand?.axis));
  // Subtle starlight enchantment glint on hero/party weapons for sharper silhouette & fantasy craft
  if (weaponTip && (name === 'ash' || name === 'lyra' || name === 'bram' || name === 'silas' || name === 'kael' || name === 'sera')) {
    const tintMap: Record<string, number> = {
      ash: 0xffd86b,
      lyra: 0x7fd4ff,
      bram: 0xff8a3d,
      silas: 0x9ce8ff,
      kael: 0x7ae89a,
      sera: 0xffe484,
    };
    const glint = new THREE.Mesh(
      new THREE.OctahedronGeometry(0.065, 0),
      new THREE.MeshBasicMaterial({ color: tintMap[name] ?? 0xffd86b, transparent: true, opacity: 0.78 }),
    );
    glint.name = 'WeaponStarGlint';
    weaponTip.add(glint);
  } else if (weaponTip && (name === 'boss' || name === 'patrol')) {
    const emberCore = new THREE.Mesh(
      new THREE.OctahedronGeometry(name === 'boss' ? 0.14 : 0.085, 0),
      new THREE.MeshBasicMaterial({ color: 0xff6b24, transparent: true, opacity: 0.88 }),
    );
    emberCore.name = 'BossWeaponFlame';
    const emberHalo = new THREE.Mesh(
      new THREE.TorusGeometry(name === 'boss' ? 0.22 : 0.13, 0.025, 6, 16),
      new THREE.MeshBasicMaterial({ color: 0xffcf4d, transparent: true, opacity: 0.75 }),
    );
    emberHalo.name = 'BossWeaponHalo';
    weaponTip.add(emberCore, emberHalo);
  }
  return {
    sockets: {
      weaponBase: findNode(model, ['WeaponTrailBase', 'WeaponBase', 'BladeBase']) ?? weapon ?? rightHand,
      weaponTip,
      offhandBase: findNode(model, ['OffhandTrailBase', 'OffhandBase']) ?? offhand ?? leftHand,
      offhandTip,
      cast: findNode(model, ['CastSocket', 'SpellSocket', 'Muzzle'])
        ?? (name === 'lyra' || name === 'kael' ? weaponTip : undefined)
        ?? rightHand,
      head: findNode(model, ['LookSocket', 'EyeLine', 'head', 'Head', 'mixamorigHead']),
    },
    held: [rightHand, leftHand, weapon, offhand].filter((node) => node !== undefined),
  };
}

export type ActorPose = 'idle' | 'run' | 'walk' | 'backstep' | 'attack' | 'thrust' | 'dash' | 'dead' | 'draw' | 'cast' | 'react' | 'charge' | 'slam';

export interface HdGlbActor {
  readonly root: THREE.Group;
  readonly mixer?: THREE.AnimationMixer;
  readonly clips: string[];
  readonly flashUniform: { value: number };
  readonly sockets: ActorSockets;
  readonly assetSource: 'override' | 'bundled' | 'rig' | 'illustration';
  readonly isExternalOverride: boolean;
  playPose(pose: ActorPose, forceRestart?: boolean, hitFromWorld?: THREE.Vector3): void;
  setGaze(worldTarget: THREE.Vector3 | null): void;
  update(dt: number): void;
  dispose(): void;
}

const DEFAULT_POSE_PATTERNS: Record<ActorPose, RegExp[]> = {
  idle: [/^Idle$/, /^Idle_Combat$/, /idle/i, /stand/i, /breathe/i],
  run: [/^Running_A$/, /^Running_B$/, /run/i, /sprint/i, /walk/i],
  walk: [/^Walking_A$/, /^Running_A$/, /walk/i, /run/i],
  backstep: [/^Walking_Backwards$/, /step.*back|walk.*back/i, /^Walking_A$/],
  thrust: [/thrust/i, /stab/i, /attack/i, /strike/i],
  attack: [/^1H_Melee_Attack_Slice_Diagonal$/, /^2H_Melee_Attack_Slice$/, /attack/i, /slash/i, /swing/i, /strike/i, /cast/i],
  dash: [/^Dodge_Forward$/, /dodge/i, /roll/i, /dash/i, /jump/i, /run/i],
  dead: [/^Death_A$/, /death/i, /die/i, /fall/i],
  draw: [/^Draw(?:_Weapon)?$/i, /^Equip(?:_Weapon)?$/i, /^Block$/, /^2H_Melee_Idle$/, /draw|equip|guard|combat.?idle/i],
  cast: [/^Spellcast_Raise$/, /^Spellcast_Shoot$/, /^Spellcast_Long$/, /spell|cast/i],
  charge: [/^2H_Melee_Idle$/, /^Block$/, /guard|combat.?idle/i],
  slam: [/^2H_Melee_Attack_Chop$/, /chop|slam|attack/i],
  react: [/^Hit_A$/, /^Hit_B$/, /^Dodge_Backward$/, /recoil|stagger|flinch|hurt/i],
};

const RETURN_TO_IDLE = new Set<ActorPose>(['attack', 'thrust', 'dash', 'draw', 'cast', 'react', 'slam']);

const ROLE_ATTACK_PATTERNS: Record<string, RegExp[]> = {
  ash: [/^2H_Melee_Attack_Slice$/, /^1H_Melee_Attack_Slice_Diagonal$/, /^2H_Melee_Attack_Chop$/],
  lyra: [/^Spellcast_Shoot$/, /^Spellcast_Raise$/, /^Spellcasting$/],
  bram: [/^2H_Melee_Attack_Chop$/, /^2H_Melee_Attack_Spin$/, /^1H_Melee_Attack_Chop$/],
  silas: [/^Dualwield_Melee_Attack_Slice$/, /^Dualwield_Melee_Attack_Stab$/, /^1H_Melee_Attack_Stab$/],
  kael: [/^2H_Ranged_Shoot$/, /^1H_Ranged_Shoot$/, /^2H_Ranged_Aiming$/],
  sera: [/^1H_Melee_Attack_Chop$/, /^1H_Melee_Attack_Stab$/, /^Block_Attack$/],
  boss: [/^2H_Melee_Attack_Chop$/, /^1H_Melee_Attack_Jump_Chop$/, /^2H_Melee_Attack_Spin$/],
};

function normalizeAndBindActor(
  model: THREE.Group,
  animations: THREE.AnimationClip[],
  name: string,
  targetHeight: number,
  assetSource: HdGlbActor['assetSource'],
): HdGlbActor {
  const root = new THREE.Group();
  const flashUniform = { value: 0 };
  const asset = ACTOR_ASSETS[name];
  const bundled = assetSource === 'bundled';
  const { sockets, held } = bindEquipment(model, name, asset, bundled);
  const visual = new THREE.Group();
  visual.rotation.y = Math.PI;
  visual.add(model);
  root.add(visual);
  root.updateMatrixWorld(true);

  // Fit the visible body to the gameplay height. Oversized weapons and hidden variants
  // otherwise change the actor's scale and move the ground pivot away from their feet.
  const bounds = new THREE.Box3();
  const meshBounds = new THREE.Box3();
  const visibleMeshes: THREE.Mesh[] = [];
  const eyes = bundled && asset?.eyes ? findNode(model, [asset.eyes]) : undefined;
  model.traverseVisible((obj) => {
    const mesh = obj as THREE.Mesh;
    if (!mesh.isMesh) return;
    visibleMeshes.push(mesh);
    if (!held.some((prop) => isWithin(mesh, prop))) {
      const skinned = mesh as THREE.SkinnedMesh;
      if (skinned.isSkinnedMesh) skinned.computeBoundingBox();
      else if (!mesh.geometry.boundingBox) mesh.geometry.computeBoundingBox();
      const localBounds = skinned.isSkinnedMesh ? skinned.boundingBox : mesh.geometry.boundingBox;
      if (localBounds) bounds.union(meshBounds.copy(localBounds).applyMatrix4(mesh.matrixWorld));
    }
    if (eyes && isWithin(mesh, eyes)) {
      const eyeMaterial = (material: THREE.Material): THREE.Material => {
        const physical = material as THREE.MeshStandardMaterial;
        if (!physical.isMeshStandardMaterial) return material;
        const copy = physical.clone();
        copy.emissive.setRGB(0.68, 0.27, 0.08);
        copy.emissiveIntensity = 0.55;
        return copy;
      };
      mesh.material = Array.isArray(mesh.material) ? mesh.material.map(eyeMaterial) : eyeMaterial(mesh.material);
    }
  });
  if (bounds.isEmpty()) bounds.setFromObject(model);
  const height = bounds.max.y - bounds.min.y;
  if (height > 1e-4 && Number.isFinite(height)) {
    const scale = targetHeight / height;
    const center = bounds.getCenter(new THREE.Vector3());
    visual.scale.setScalar(scale);
    visual.position.set(-center.x * scale, -bounds.min.y * scale, -center.z * scale);
  }

  const outline = createActorOutlineMaterial();
  const shadedMaterials = new Set<THREE.Material>();
  for (const mesh of visibleMeshes) {
    const materials = Array.isArray(mesh.material) ? mesh.material : [mesh.material];
    mesh.castShadow = materials.some((part) => !part.transparent || part.alphaTest > 0);
    mesh.receiveShadow = true;
    mesh.frustumCulled = false;
    for (const material of materials) {
      if (shadedMaterials.has(material)) continue;
      applyActorMaterial(material, flashUniform);
      shadedMaterials.add(material);
    }
    if (bundled && mesh !== eyes) attachActorOutline(mesh, outline);
  }

  const cape = bundled && asset?.cape ? findNode(model, [asset.cape]) : undefined;
  const capeHasAnimation = cape && animations.some((clip) => clip.tracks.some((track) => track.name.startsWith(`${cape.name}.`)));
  const capeRest = cape && !capeHasAnimation ? cape.rotation.clone() : undefined;

  // Persistent Boss & Elite Monster VFX Aura (rotating ground rune ring, rising embers & pulsing point light)
  const isMonster = name === 'boss' || name === 'patrol';
  let auraOuterRing: THREE.Mesh | null = null;
  let auraInnerRing: THREE.Mesh | null = null;
  let auraLight: THREE.PointLight | null = null;
  const auraWisps: Array<{ mesh: THREE.Mesh; radius: number; speed: number; phase: number; maxY: number }> = [];
  if (isMonster) {
    const isBigBoss = name === 'boss';
    const primaryHex = isBigBoss ? 0xff4a1f : 0xd8484e;
    const accentHex = isBigBoss ? 0xffc44d : 0xff7a4d;
    const baseR = isBigBoss ? 1.15 : 0.68;

    auraOuterRing = new THREE.Mesh(
      new THREE.RingGeometry(baseR * 0.86, baseR, 28),
      new THREE.MeshBasicMaterial({ color: primaryHex, transparent: true, opacity: 0.62, side: THREE.DoubleSide, depthWrite: false }),
    );
    auraOuterRing.rotation.x = -Math.PI / 2;
    auraOuterRing.position.y = 0.05;
    root.add(auraOuterRing);

    auraInnerRing = new THREE.Mesh(
      new THREE.RingGeometry(baseR * 0.52, baseR * 0.6, 6),
      new THREE.MeshBasicMaterial({ color: accentHex, transparent: true, opacity: 0.72, side: THREE.DoubleSide, depthWrite: false }),
    );
    auraInnerRing.rotation.x = -Math.PI / 2;
    auraInnerRing.position.y = 0.07;
    root.add(auraInnerRing);

    const wispCount = isBigBoss ? 12 : 6;
    const wispGeo = new THREE.OctahedronGeometry(isBigBoss ? 0.095 : 0.06, 0);
    const wispMatPrimary = new THREE.MeshBasicMaterial({ color: primaryHex, transparent: true, opacity: 0.88 });
    const wispMatAccent = new THREE.MeshBasicMaterial({ color: accentHex, transparent: true, opacity: 0.92 });
    for (let i = 0; i < wispCount; i++) {
      const m = new THREE.Mesh(wispGeo, i % 2 === 0 ? wispMatPrimary : wispMatAccent);
      root.add(m);
      auraWisps.push({
        mesh: m,
        radius: baseR * (0.55 + (i % 3) * 0.22),
        speed: 1.15 + (i % 4) * 0.24,
        phase: (i / wispCount) * Math.PI * 2,
        maxY: targetHeight * 1.08,
      });
    }

    auraLight = new THREE.PointLight(primaryHex, isBigBoss ? 8.5 : 4.2, isBigBoss ? 8.5 : 5.0, 1.8);
    auraLight.position.set(0, targetHeight * 0.62, 0.25);
    root.add(auraLight);
  }

  const mixer = new THREE.AnimationMixer(model);
  const actions = new Map<string, THREE.AnimationAction>();
  const clips: string[] = [];
  for (const clip of animations) {
    clips.push(clip.name);
    actions.set(clip.name, mixer.clipAction(clip));
  }

  let currentAction: THREE.AnimationAction | null = null;
  let currentPose: ActorPose = 'idle';
  let oneShotReturnTimer = 0;
  let actorTime = 0;
  const head = sockets.head as THREE.Bone | undefined;
  const gazeTarget = new THREE.Vector3();
  const localGaze = new THREE.Vector3();
  const headPose = new THREE.Quaternion();
  const gazeRotation = new THREE.Quaternion();
  const gazeAxis = new THREE.Vector3();
  let gazeActive = false;
  let gazeApplied = false;

  const clearGazePose = () => {
    if (head && gazeApplied) head.quaternion.copy(headPose);
    gazeApplied = false;
  };

  const findClip = (pose: ActorPose): THREE.AnimationAction | null => {
    const pats =
      pose === 'attack' && ROLE_ATTACK_PATTERNS[name]
        ? [...ROLE_ATTACK_PATTERNS[name], ...DEFAULT_POSE_PATTERNS.attack]
        : DEFAULT_POSE_PATTERNS[pose];
    for (const re of pats) {
      const hit = clips.find((n) => re.test(n));
      if (hit) return actions.get(hit) ?? null;
    }
    if (pose === 'draw' || pose === 'cast' || pose === 'react' || pose === 'charge') return findClip('idle');
    return actions.get(clips[0]) ?? null;
  };

  const playPose: HdGlbActor['playPose'] = (pose, forceRestart = false) => {
    if (pose === currentPose && !forceRestart) return;
    const next = findClip(pose);
    if (!next) return;
    const returnsToIdle = RETURN_TO_IDLE.has(pose);
    const isOneShot = returnsToIdle || pose === 'dead';
    next.setLoop(isOneShot ? THREE.LoopOnce : THREE.LoopRepeat, isOneShot ? 1 : Infinity);
    next.clampWhenFinished = pose === 'dead';
    next.timeScale = pose === 'attack' ? 1.65 : pose === 'dash' ? 1.45 : 1.0;
    if (forceRestart || isOneShot) next.reset();
    // A finished cross-fade disables its previous action, including reusable idle loops.
    next.enabled = true;
    next.paused = false;
    if (currentAction && currentAction !== next) {
      currentAction.crossFadeTo(next, isOneShot ? 0.08 : 0.16, false);
    }
    next.play();
    currentAction = next;
    currentPose = pose;
    oneShotReturnTimer = returnsToIdle ? next.getClip().duration / Math.max(0.5, next.timeScale) : 0;
  };

  playPose('idle', true);

  return {
    root,
    mixer,
    clips,
    flashUniform,
    sockets,
    assetSource,
    isExternalOverride: assetSource === 'override',
    playPose,
    setGaze: (target) => {
      gazeActive = target !== null;
      if (target) gazeTarget.copy(target);
      else clearGazePose();
    },
    update: (dt: number) => {
      clearGazePose();
      mixer.update(dt);
      actorTime += dt;
      if (gazeActive && head?.isBone && head.parent) {
        const direction = root.worldToLocal(localGaze.copy(gazeTarget));
        const turn = THREE.MathUtils.clamp(Math.atan2(-direction.x, -direction.z), -0.37, 0.37);
        head.parent.getWorldQuaternion(gazeRotation).invert();
        gazeAxis.set(0, 1, 0).applyQuaternion(gazeRotation);
        headPose.copy(head.quaternion);
        head.quaternion.premultiply(gazeRotation.setFromAxisAngle(gazeAxis, turn));
        gazeApplied = true;
      }
      if (cape && capeRest) {
        const running = currentPose === 'run' || currentPose === 'dash';
        cape.rotation.x = capeRest.x - (running ? 0.14 : 0.0) + Math.sin(actorTime * (running ? 6.1 : 2.6)) * 0.045;
        cape.rotation.z = capeRest.z + Math.sin(actorTime * 2.8) * 0.025;
      }
      if (auraOuterRing && auraInnerRing) {
        auraOuterRing.rotation.z = actorTime * 0.75;
        auraInnerRing.rotation.z = -actorTime * 1.25;
        const pulse = 0.94 + 0.09 * Math.sin(actorTime * 4.5);
        auraOuterRing.scale.setScalar(pulse);
      }
      if (auraLight) {
        auraLight.intensity = (name === 'boss' ? 8.5 : 4.2) * (0.82 + 0.28 * Math.sin(actorTime * 6.4));
      }
      for (let i = 0; i < auraWisps.length; i++) {
        const w = auraWisps[i];
        const u = (actorTime * 0.42 * w.speed + i / auraWisps.length) % 1;
        const ang = actorTime * w.speed + w.phase;
        const r = w.radius * (1.0 - u * 0.28);
        w.mesh.position.set(Math.cos(ang) * r, 0.12 + u * w.maxY, Math.sin(ang) * r);
        w.mesh.rotation.set(actorTime * 2.4 + w.phase, actorTime * 3.1, 0);
        w.mesh.scale.setScalar(Math.sin(u * Math.PI) * 1.25);
      }
      const flame = sockets.weaponTip?.getObjectByName('BossWeaponFlame');
      const halo = sockets.weaponTip?.getObjectByName('BossWeaponHalo');
      if (flame) {
        const s = 0.85 + 0.3 * Math.sin(actorTime * 12);
        flame.scale.set(s, s * 1.35, s);
        flame.rotation.y = actorTime * 3.5;
      }
      if (halo) {
        halo.rotation.z = actorTime * 2.2;
        halo.rotation.x = Math.sin(actorTime * 1.8) * 0.6;
      }
      if (oneShotReturnTimer > 0) {
        oneShotReturnTimer -= dt;
        if (oneShotReturnTimer <= 0 && RETURN_TO_IDLE.has(currentPose)) {
          playPose('idle');
        }
      }
    },
    dispose: () => {
      root.removeFromParent();
      mixer.stopAllAction();
      mixer.uncacheRoot(model);
      const geometries = new Set<THREE.BufferGeometry>();
      const materials = new Set<THREE.Material>([outline]);
      const textures = new Set<THREE.Texture>();
      const skeletons = new Set<THREE.Skeleton>();
      root.traverse((o) => {
        const m = o as THREE.Mesh;
        if (!m.isMesh) return;
        geometries.add(m.geometry);
        for (const material of Array.isArray(m.material) ? m.material : [m.material]) materials.add(material);
        const skinned = m as THREE.SkinnedMesh;
        if (skinned.isSkinnedMesh) skeletons.add(skinned.skeleton);
      });
      for (const material of materials) {
        for (const value of Object.values(material)) if (value?.isTexture) textures.add(value as THREE.Texture);
        material.dispose();
      }
      for (const geometry of geometries) geometry.dispose();
      for (const texture of textures) texture.dispose();
      for (const skeleton of skeletons) skeleton.dispose();
    },
  };
}

export async function tryLoadHdGlbActor(name: string, targetHeight: number): Promise<HdGlbActor | null> {
  // Custom drop-in models take precedence when explicitly enabled via ?customModels=1.
  const overrideUrl = `/models/${name}.glb`;
  if (ALLOW_CUSTOM_GLB_OVERRIDES && (await glbExists(overrideUrl))) {
    try {
      const gltf = await loader.loadAsync(overrideUrl);
      return normalizeAndBindActor(gltf.scene, gltf.animations, name, targetHeight, 'override');
    } catch {
      // The default model can still load if a customization cannot be parsed.
    }
  }

  const illustrated = await loadIllustratedActor(name, targetHeight);
  if (illustrated) return illustrated;

  if (ACTOR_ASSETS[name]) {
    try {
      const gltf = await loader.loadAsync(`/models/actors/${name}.glb`);
      return normalizeAndBindActor(gltf.scene, gltf.animations, name, targetHeight, 'bundled');
    } catch {
      // The rig fallback also permits starting with an incomplete local asset directory.
    }
  }

  const look = CHARACTER_LOOKS[name];
  if (!look) return null;
  const rigUrl = `/models/${look.rigFile}.rig.glb`;
  if (!SHIPPED_RIGS.has(look.rigFile) && !(ALLOW_CUSTOM_GLB_OVERRIDES && (await glbExists(rigUrl)))) return null;

  try {
    const gltf = await loader.loadAsync(rigUrl);
    attachStylizedCharacterMeshes(gltf.scene, name);
    return normalizeAndBindActor(gltf.scene, gltf.animations, name, targetHeight, 'rig');
  } catch {
    return null;
  }
}
