// Bespoke 3D Biomes & Architectural Battle Stages for SplatBlade Tactics SRPG.
// Replaces the single repeated arena.dio silhouette with 4 distinct high-craft 3D stages:
// - 'ruin'  : Borderland Starlight Ruins (cracked stone courtyard, castle arches, oaks, camp braziers)
// - 'forge' : Molten Forge Rift (glowing obsidian magma floor, giant anvils, braziers, iron chains, embers)
// - 'frost' : Frost Sanctum (crystalline ice floor, translucent frost spires, snow pines, blue banners, snow)
// - 'void'  : Void Clocktower (astral rune floor, giant rotating brass gears, floating Prime Star Ring, motes)

import * as THREE from 'three';
import type { Obstacle } from '../authoring/arena';
import type { ChapterId } from './ChapterData';
import { EnvironmentAssets, type EnvPlacement } from './EnvAssetKit';

export type BattleTheme = 'ruin' | 'forge' | 'frost' | 'void';

const PARTICLE_COUNT = 56;

function makeProceduralFloorTexture(theme: BattleTheme): THREE.CanvasTexture {
  const c = document.createElement('canvas');
  c.width = 512;
  c.height = 512;
  const ctx = c.getContext('2d')!;

  if (theme === 'forge') {
    ctx.fillStyle = '#1b1214';
    ctx.fillRect(0, 0, 512, 512);
    // Obsidian flagstones
    ctx.strokeStyle = '#ff6b2b';
    ctx.lineWidth = 3;
    for (let y = 0; y < 512; y += 64) {
      for (let x = 0; x < 512; x += 64) {
        const off = (y / 64) % 2 === 0 ? 0 : 32;
        ctx.fillStyle = ((x + y) / 64) % 2 === 0 ? '#24181b' : '#1e1417';
        ctx.fillRect((x + off) % 512 + 2, y + 2, 60, 60);
      }
    }
    // Glowing magma cracks
    ctx.strokeStyle = 'rgba(255, 118, 42, 0.85)';
    ctx.lineWidth = 4;
    for (let i = 0; i < 6; i++) {
      ctx.beginPath();
      ctx.moveTo(i * 90, 0);
      ctx.lineTo(i * 90 + 28, 170);
      ctx.lineTo(i * 90 - 14, 340);
      ctx.lineTo(i * 90 + 20, 512);
      ctx.stroke();
    }
  } else if (theme === 'frost') {
    const grad = ctx.createRadialGradient(256, 256, 30, 256, 256, 256);
    grad.addColorStop(0, '#3a587a');
    grad.addColorStop(1, '#1b2c44');
    ctx.fillStyle = grad;
    ctx.fillRect(0, 0, 512, 512);
    ctx.strokeStyle = 'rgba(170, 224, 255, 0.35)';
    ctx.lineWidth = 2;
    for (let r = 48; r <= 240; r += 48) {
      ctx.beginPath();
      ctx.arc(256, 256, r, 0, Math.PI * 2);
      ctx.stroke();
    }
    for (let i = 0; i < 8; i++) {
      const a = (i / 8) * Math.PI * 2;
      ctx.beginPath();
      ctx.moveTo(256, 256);
      ctx.lineTo(256 + Math.cos(a) * 256, 256 + Math.sin(a) * 256);
      ctx.stroke();
    }
  } else if (theme === 'void') {
    const grad = ctx.createRadialGradient(256, 256, 20, 256, 256, 256);
    grad.addColorStop(0, '#2a1b4a');
    grad.addColorStop(1, '#110a20');
    ctx.fillStyle = grad;
    ctx.fillRect(0, 0, 512, 512);
    ctx.strokeStyle = 'rgba(236, 196, 83, 0.52)';
    ctx.lineWidth = 3;
    for (const r of [72, 148, 224]) {
      ctx.beginPath();
      ctx.arc(256, 256, r, 0, Math.PI * 2);
      ctx.stroke();
    }
    ctx.strokeStyle = 'rgba(168, 92, 240, 0.45)';
    ctx.lineWidth = 2;
    for (let i = 0; i < 12; i++) {
      const a = (i / 12) * Math.PI * 2;
      ctx.beginPath();
      ctx.moveTo(256 + Math.cos(a) * 72, 256 + Math.sin(a) * 72);
      ctx.lineTo(256 + Math.cos(a) * 240, 256 + Math.sin(a) * 240);
      ctx.stroke();
    }
  } else {
    // 'ruin' weathered starlight stone courtyard
    ctx.fillStyle = '#2d323e';
    ctx.fillRect(0, 0, 512, 512);
    for (let y = 0; y < 512; y += 48) {
      for (let x = 0; x < 512; x += 48) {
        ctx.fillStyle = ((x + y) / 48) % 2 === 0 ? '#3a4152' : '#2f3542';
        ctx.fillRect(x + 2, y + 2, 44, 44);
        ctx.fillStyle = 'rgba(255,255,255,0.04)';
        ctx.fillRect(x + 4, y + 4, 40, 3);
        ctx.fillStyle = 'rgba(0,0,0,0.12)';
        ctx.fillRect(x + 4, y + 40, 40, 4);
      }
    }
    // Moss freckles + gold ritual ring
    for (let i = 0; i < 70; i++) {
      ctx.fillStyle = i % 2 ? 'rgba(78, 110, 72, 0.22)' : 'rgba(40, 48, 38, 0.18)';
      ctx.fillRect((i * 73) % 512, (i * 97) % 512, 6 + (i % 5), 4);
    }
    ctx.strokeStyle = 'rgba(236, 196, 83, 0.32)';
    ctx.lineWidth = 3;
    ctx.beginPath();
    ctx.arc(256, 256, 195, 0, Math.PI * 2);
    ctx.stroke();
    ctx.strokeStyle = 'rgba(236, 196, 83, 0.14)';
    ctx.beginPath();
    ctx.arc(256, 256, 148, 0, Math.PI * 2);
    ctx.stroke();
  }

  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  return tex;
}

export function themeForChapter(id: ChapterId, spireFloor = 1): BattleTheme {
  if (id === 'act1' || id === 'wilderness_cave') return 'forge';
  if (id === 'act2' || id === 'rain_memorial') return 'frost';
  if (id === 'finale' || id === 'secret_shrine') return 'void';
  if (id === 'spire') {
    const cycle = Math.floor((spireFloor - 1) / 3) % 3;
    return cycle === 0 ? 'void' : cycle === 1 ? 'forge' : 'frost';
  }
  return 'ruin';
}

export class BattleStageBuilder {
  readonly group = new THREE.Group();
  private readonly assets = new EnvironmentAssets();
  private readonly stageRoot = new THREE.Group();
  private readonly animatedParts: Array<{ obj: THREE.Object3D; mode: 'spinY' | 'spinZ' | 'bob' | 'flicker'; speed: number; phase: number; baseY: number }> = [];
  private particlesMesh: THREE.InstancedMesh | null = null;
  private particleSeeds: Array<{ x: number; y: number; z: number; speed: number; phase: number; drift: number }> = [];
  private readonly dummy = new THREE.Object3D();
  private ownedTextures: THREE.Texture[] = [];
  private ownedGeos: THREE.BufferGeometry[] = [];
  private ownedMats: THREE.Material[] = [];
  private currentKey = '';

  constructor() {
    this.group.name = 'Bespoke 3D Battle Stage';
    this.group.visible = false;
    this.group.add(this.stageRoot);
  }

  setVisible(on: boolean): void {
    this.group.visible = on;
  }

  build(theme: BattleTheme, playRadius: number, obstacles: readonly Obstacle[]): void {
    const key = `${theme}:${playRadius.toFixed(1)}:${obstacles.length}`;
    if (key === this.currentKey) {
      this.group.visible = true;
      return;
    }
    this.currentKey = key;
    this.clearStage();
    this.group.visible = true;

    const tex = makeProceduralFloorTexture(theme);
    this.ownedTextures.push(tex);
    const floorMat = new THREE.MeshStandardMaterial({
      map: tex,
      roughness: theme === 'frost' ? 0.35 : theme === 'void' ? 0.45 : 0.82,
      metalness: theme === 'void' ? 0.35 : theme === 'frost' ? 0.18 : 0.08,
      emissive: new THREE.Color(theme === 'forge' ? 0x3b1206 : theme === 'void' ? 0x160a2e : theme === 'frost' ? 0x0b1c2e : 0x080a10),
      emissiveIntensity: theme === 'forge' ? 0.55 : 0.3,
    });
    this.ownedMats.push(floorMat);

    // Sculpted circular battle platform + bevelled underside cliff
    const discGeo = new THREE.CylinderGeometry(playRadius + 1.2, playRadius + 0.4, 0.8, 48);
    this.ownedGeos.push(discGeo);
    const disc = new THREE.Mesh(discGeo, floorMat);
    disc.position.y = -0.4;
    disc.receiveShadow = true;
    this.stageRoot.add(disc);

    const rimColor = theme === 'forge' ? 0xff7b33 : theme === 'frost' ? 0x7ad4ff : theme === 'void' ? 0xecc453 : 0x8b909c;
    const rimMat = new THREE.MeshStandardMaterial({ color: rimColor, roughness: 0.45, metalness: 0.65, emissive: rimColor, emissiveIntensity: 0.22 });
    this.ownedMats.push(rimMat);
    const rimGeo = new THREE.TorusGeometry(playRadius + 1.15, 0.18, 8, 56);
    rimGeo.rotateX(Math.PI / 2);
    this.ownedGeos.push(rimGeo);
    const rim = new THREE.Mesh(rimGeo, rimMat);
    rim.position.y = 0.02;
    this.stageRoot.add(rim);

    // Outer floating cliff skirt
    const cliffMat = new THREE.MeshStandardMaterial({
      color: theme === 'forge' ? 0x261414 : theme === 'frost' ? 0x1e2e44 : theme === 'void' ? 0x1b122c : 0x2a2e38,
      roughness: 0.92,
    });
    this.ownedMats.push(cliffMat);
    const underGeo = new THREE.ConeGeometry(playRadius + 0.6, 7.5, 20);
    underGeo.rotateX(Math.PI);
    this.ownedGeos.push(underGeo);
    const under = new THREE.Mesh(underGeo, cliffMat);
    under.position.y = -4.55;
    this.stageRoot.add(under);

    // Themed lighting
    const hemi = new THREE.HemisphereLight(
      theme === 'frost' ? 0xaad8ff : theme === 'forge' ? 0xffb37a : theme === 'void' ? 0xc299ff : 0xcbd8eb,
      theme === 'forge' ? 0x4a1608 : 0x121520,
      1.15,
    );
    this.stageRoot.add(hemi);

    const keyLight = new THREE.DirectionalLight(
      theme === 'forge' ? 0xff9e5e : theme === 'frost' ? 0xd8f0ff : theme === 'void' ? 0xffe08a : 0xfff0d4,
      1.35,
    );
    keyLight.position.set(14, 22, 10);
    this.stageRoot.add(keyLight);

    // Match tactical collision pillars 1-to-1 with theme-sculpted pillars!
    this.buildThemePillars(theme, obstacles);

    // Theme-specific 3D perimeter architecture & epic sky landmarks
    if (theme === 'forge') this.buildForgeStage(playRadius);
    else if (theme === 'frost') this.buildFrostStage(playRadius);
    else if (theme === 'void') this.buildVoidClocktowerStage(playRadius);
    else this.buildRuinStage(playRadius);

    // Theme ambient particles (rising embers / drifting snow / golden astral motes)
    this.buildAmbientParticles(theme, playRadius);
  }

  private buildThemePillars(theme: BattleTheme, obstacles: readonly Obstacle[]): void {
    const placements: EnvPlacement[] = [];
    for (let i = 0; i < obstacles.length; i++) {
      const ob = obstacles[i];
      if (theme === 'frost') {
        // Kit stone pillars with icy tint + a translucent crystal crown (keeps readable collision height).
        placements.push({
          asset: i % 2 === 0 ? 'pillar-stone' : 'castle-pillar',
          x: ob.x,
          z: ob.z,
          targetHeight: 2.85 + (i % 2) * 0.25,
          yaw: i * 0.9,
          tint: 0xa8d8f5,
        });
        const iceMat = new THREE.MeshPhysicalMaterial({
          color: 0x7fd8ff,
          emissive: 0x1c5c8a,
          emissiveIntensity: 0.35,
          roughness: 0.16,
          metalness: 0.1,
          transparent: true,
          opacity: 0.78,
        });
        this.ownedMats.push(iceMat);
        const crown = new THREE.Mesh(new THREE.OctahedronGeometry(ob.r * 0.55, 0), iceMat);
        crown.position.set(ob.x, 3.15, ob.z);
        this.ownedGeos.push(crown.geometry);
        this.stageRoot.add(crown);
      } else if (theme === 'forge') {
        placements.push({
          asset: 'castle-pillar',
          x: ob.x,
          z: ob.z,
          targetHeight: 2.7,
          yaw: i * 0.9,
          tint: 0x5a3834,
        });
        const glowMat = new THREE.MeshStandardMaterial({
          color: 0xff6b2b,
          emissive: 0xff6b2b,
          emissiveIntensity: 1.35,
          roughness: 0.4,
          metalness: 0.2,
        });
        this.ownedMats.push(glowMat);
        const flameGeo = new THREE.OctahedronGeometry(0.42, 0);
        this.ownedGeos.push(flameGeo);
        const flame = new THREE.Mesh(flameGeo, glowMat);
        flame.position.set(ob.x, 3.05, ob.z);
        this.animatedParts.push({ obj: flame, mode: 'flicker', speed: 12, phase: i * 1.4, baseY: 3.05 });
        this.stageRoot.add(flame);
      } else if (theme === 'void') {
        placements.push({
          asset: 'castle-pillar',
          x: ob.x,
          z: ob.z,
          targetHeight: 2.95,
          yaw: i * 0.9,
          tint: 0xb88b3a,
        });
        const crystalMat = new THREE.MeshStandardMaterial({
          color: 0xb47aff,
          emissive: 0x7a3fd0,
          emissiveIntensity: 0.95,
          roughness: 0.28,
          metalness: 0.35,
        });
        this.ownedMats.push(crystalMat);
        const ringGeo = new THREE.TorusGeometry(ob.r * 0.85, 0.08, 6, 18);
        this.ownedGeos.push(ringGeo);
        const halo = new THREE.Mesh(ringGeo, crystalMat);
        halo.position.set(ob.x, 3.3, ob.z);
        this.animatedParts.push({ obj: halo, mode: 'spinY', speed: 1.5, phase: i, baseY: 3.3 });
        this.stageRoot.add(halo);
      } else {
        placements.push({ asset: 'castle-pillar', x: ob.x, z: ob.z, targetHeight: 2.9, yaw: i * 0.9 });
        if (i % 2 === 0) {
          placements.push({
            asset: 'boulder-slab',
            x: ob.x + 0.85,
            z: ob.z - 0.55,
            targetHeight: 1.05,
            yaw: i * 0.4,
            castShadow: false,
          });
        }
      }
    }
    if (placements.length > 0) void this.assets.populate(this.stageRoot, placements);
  }

  private buildRuinStage(r: number): void {
    const ring = r + 2.4;
    const placements: EnvPlacement[] = [
      { asset: 'castle-arch', x: 0, z: -ring, targetHeight: 5.2, yaw: 0 },
      { asset: 'castle-arch', x: -ring * 0.86, z: -ring * 0.5, targetHeight: 4.4, yaw: Math.PI / 3 },
      { asset: 'castle-arch', x: ring * 0.86, z: -ring * 0.5, targetHeight: 4.4, yaw: -Math.PI / 3 },
      { asset: 'pillar-stone', x: -ring * 0.55, z: ring * 0.35, targetHeight: 3.4, yaw: 0.2 },
      { asset: 'pillar-stone', x: ring * 0.55, z: ring * 0.35, targetHeight: 3.4, yaw: -0.2 },
      { asset: 'oak-canopy', x: -ring * 0.95, z: 3.5, targetHeight: 6.0, yaw: 0.4, castShadow: false },
      { asset: 'twisted-oak', x: ring * 0.95, z: 2.8, targetHeight: 5.4, yaw: -0.6, castShadow: false },
      { asset: 'boulder-moss', x: -6.5, z: -ring * 0.92, targetHeight: 2.8, yaw: 0.8, castShadow: false },
      { asset: 'boulder-slab', x: 6.5, z: -ring * 0.92, targetHeight: 3.1, yaw: -0.4, castShadow: false },
      { asset: 'rock-large', x: -3.2, z: ring * 0.72, targetHeight: 1.55, yaw: 0.7, castShadow: false },
      { asset: 'rock-large', x: 3.4, z: ring * 0.7, targetHeight: 1.45, yaw: -0.5, castShadow: false },
      { asset: 'fern-verge', x: -5.2, z: -ring + 1.4, targetHeight: 0.85, castShadow: false },
      { asset: 'shrub-flowers', x: 5.0, z: -ring + 1.5, targetHeight: 0.9, castShadow: false },
      { asset: 'village-bonfire', x: -4.2, z: -ring + 0.5, targetHeight: 1.15, castShadow: false },
      { asset: 'village-bonfire', x: 4.2, z: -ring + 0.5, targetHeight: 1.15, castShadow: false },
      { asset: 'dungeon-chest', x: 0.2, z: -ring + 1.8, targetHeight: 0.85, yaw: 0.15, castShadow: false },
    ];
    void this.assets.populate(this.stageRoot, placements);
  }

  private buildForgeStage(r: number): void {
    const ring = r + 2.5;
    const placements: EnvPlacement[] = [
      { asset: 'castle-arch', x: 0, z: -ring, targetHeight: 5.8, yaw: 0, tint: 0x6e443c },
      { asset: 'smithy-anvil', x: -5.2, z: -ring + 0.6, targetHeight: 1.65, yaw: 0.35, castShadow: false },
      { asset: 'smithy-anvil', x: 5.2, z: -ring + 0.6, targetHeight: 1.65, yaw: -0.35, castShadow: false },
      { asset: 'boulder-slab', x: -ring * 0.9, z: -3.5, targetHeight: 4.5, yaw: 0.4, tint: 0x45221d, castShadow: false },
      { asset: 'boulder-slab', x: ring * 0.9, z: -3.5, targetHeight: 4.5, yaw: -0.4, tint: 0x45221d, castShadow: false },
      { asset: 'boulder-slab', x: -ring * 0.75, z: 5.5, targetHeight: 3.4, yaw: 1.1, tint: 0x3b1e1a, castShadow: false },
      { asset: 'boulder-slab', x: ring * 0.75, z: 5.5, targetHeight: 3.4, yaw: -1.1, tint: 0x3b1e1a, castShadow: false },
    ];
    void this.assets.populate(this.stageRoot, placements);

    // Towering molten forge furnace ring behind north edge + warm point lights
    const furnaceMat = new THREE.MeshStandardMaterial({ color: 0xff6e2b, emissive: 0xff6e2b, emissiveIntensity: 1.1, transparent: true, opacity: 0.82, roughness: 0.4, metalness: 0.2 });
    const chainMat = new THREE.MeshStandardMaterial({ color: 0x3a2a2c, roughness: 0.6, metalness: 0.8 });
    this.ownedMats.push(furnaceMat, chainMat);
    const haloGeo = new THREE.TorusGeometry(3.8, 0.24, 10, 32);
    this.ownedGeos.push(haloGeo);
    const halo = new THREE.Mesh(haloGeo, furnaceMat);
    halo.position.set(0, 5.2, -ring - 1.2);
    this.animatedParts.push({ obj: halo, mode: 'spinZ', speed: 0.35, phase: 0, baseY: 5.2 });
    this.stageRoot.add(halo);

    for (const sx of [-7.5, 7.5]) {
      const light = new THREE.PointLight(0xff6b2b, 14, 18, 1.8);
      light.position.set(sx, 3.8, -ring * 0.65);
      this.stageRoot.add(light);
    }
  }

  private buildFrostStage(r: number): void {
    const ring = r + 2.5;
    const placements: EnvPlacement[] = [
      { asset: 'castle-arch', x: 0, z: -ring, targetHeight: 5.4, yaw: 0, tint: 0xaad4f5 },
      { asset: 'pine-highland', x: -ring * 0.85, z: -5.5, targetHeight: 6.4, yaw: 0.3, tint: 0xbde4ff, castShadow: false },
      { asset: 'pine-slender', x: -ring * 0.95, z: 1.2, targetHeight: 5.6, yaw: 1.2, tint: 0xcceeff, castShadow: false },
      { asset: 'pine-highland', x: ring * 0.85, z: -5.5, targetHeight: 6.4, yaw: -0.4, tint: 0xbde4ff, castShadow: false },
      { asset: 'pine-slender', x: ring * 0.95, z: 1.2, targetHeight: 5.6, yaw: -1.1, tint: 0xcceeff, castShadow: false },
      { asset: 'boulder-slab', x: -5.8, z: -ring * 0.9, targetHeight: 3.4, tint: 0x9ac8eb, castShadow: false },
      { asset: 'boulder-slab', x: 5.8, z: -ring * 0.9, targetHeight: 3.4, tint: 0x9ac8eb, castShadow: false },
    ];
    void this.assets.populate(this.stageRoot, placements);

    // Floating crystalline frost monoliths around the outer rim
    const crystalMat = new THREE.MeshPhysicalMaterial({
      color: 0x8be2ff,
      emissive: 0x2268a8,
      emissiveIntensity: 0.45,
      roughness: 0.14,
      transparent: true,
      opacity: 0.85,
    });
    this.ownedMats.push(crystalMat);
    const shardGeo = new THREE.OctahedronGeometry(0.95, 0);
    this.ownedGeos.push(shardGeo);
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * Math.PI * 2 + 0.3;
      const shard = new THREE.Mesh(shardGeo, crystalMat);
      shard.scale.set(0.65, 2.6, 0.65);
      shard.position.set(Math.cos(a) * (ring + 1.8), 3.6 + (i % 2) * 1.1, Math.sin(a) * (ring + 1.8));
      this.animatedParts.push({ obj: shard, mode: 'bob', speed: 1.4, phase: i * 1.1, baseY: shard.position.y });
      this.stageRoot.add(shard);
    }

    const frostLight = new THREE.PointLight(0x78d2ff, 12, 24, 1.6);
    frostLight.position.set(0, 6.5, -ring * 0.7);
    this.stageRoot.add(frostLight);
  }

  private buildVoidClocktowerStage(r: number): void {
    const ring = r + 2.6;
    const placements: EnvPlacement[] = [
      { asset: 'castle-arch', x: 0, z: -ring, targetHeight: 6.2, yaw: 0, tint: 0x7c5ca8 },
      { asset: 'castle-pillar', x: -ring * 0.8, z: -ring * 0.55, targetHeight: 5.2, tint: 0x7c5ca8, castShadow: false },
      { asset: 'castle-pillar', x: ring * 0.8, z: -ring * 0.55, targetHeight: 5.2, tint: 0x7c5ca8, castShadow: false },
      { asset: 'castle-pillar', x: -ring * 0.88, z: 3.6, targetHeight: 4.6, tint: 0x7c5ca8, castShadow: false },
      { asset: 'castle-pillar', x: ring * 0.88, z: 3.6, targetHeight: 4.6, tint: 0x7c5ca8, castShadow: false },
    ];
    void this.assets.populate(this.stageRoot, placements);

    // Giant rotating brass clocktower gears & suspended Prime Star Ring!
    const brassMat = new THREE.MeshStandardMaterial({ color: 0xecc453, roughness: 0.3, metalness: 0.82, emissive: 0x7a4e10, emissiveIntensity: 0.25 });
    const voidGlowMat = new THREE.MeshStandardMaterial({ color: 0xb87dff, emissive: 0x7a3fd0, emissiveIntensity: 1.0, transparent: true, opacity: 0.82, roughness: 0.35, metalness: 0.25 });
    this.ownedMats.push(brassMat, voidGlowMat);

    const bigRingGeo = new THREE.TorusGeometry(6.8, 0.22, 10, 48);
    const innerRingGeo = new THREE.TorusGeometry(4.4, 0.14, 8, 36);
    const gearGeo = new THREE.TorusGeometry(2.6, 0.26, 6, 12);
    this.ownedGeos.push(bigRingGeo, innerRingGeo, gearGeo);

    const primeOuter = new THREE.Mesh(bigRingGeo, brassMat);
    primeOuter.position.set(0, 7.6, -ring - 2.2);
    this.animatedParts.push({ obj: primeOuter, mode: 'spinZ', speed: 0.28, phase: 0, baseY: 7.6 });
    this.stageRoot.add(primeOuter);

    const primeInner = new THREE.Mesh(innerRingGeo, voidGlowMat);
    primeInner.position.set(0, 7.6, -ring - 2.2);
    this.animatedParts.push({ obj: primeInner, mode: 'spinY', speed: -0.65, phase: 0.5, baseY: 7.6 });
    this.stageRoot.add(primeInner);

    for (const [gx, gy, gz, spd] of [
      [-8.5, 4.2, -ring - 0.5, 0.45],
      [8.5, 4.2, -ring - 0.5, -0.45],
      [-11.5, 2.2, 2.0, -0.35],
      [11.5, 2.2, 2.0, 0.35],
    ] as const) {
      const gear = new THREE.Mesh(gearGeo, brassMat);
      gear.position.set(gx, gy, gz);
      gear.rotation.y = gx < 0 ? 0.5 : -0.5;
      this.animatedParts.push({ obj: gear, mode: 'spinZ', speed: spd, phase: gx, baseY: gy });
      this.stageRoot.add(gear);
    }

    const astralLight = new THREE.PointLight(0xb87dff, 16, 26, 1.5);
    astralLight.position.set(0, 7.2, -ring * 0.6);
    this.stageRoot.add(astralLight);
  }

  private buildAmbientParticles(theme: BattleTheme, r: number): void {
    const color =
      theme === 'forge' ? 0xff7a33 : theme === 'frost' ? 0xcceeff : theme === 'void' ? 0xffda66 : 0xecc453;
    const geo = new THREE.OctahedronGeometry(theme === 'frost' ? 0.08 : 0.1, 0);
    const mat = new THREE.MeshBasicMaterial({ color, transparent: true, opacity: 0.85 });
    this.ownedGeos.push(geo);
    this.ownedMats.push(mat);

    const mesh = new THREE.InstancedMesh(geo, mat, PARTICLE_COUNT);
    mesh.frustumCulled = false;
    this.particleSeeds = [];
    for (let i = 0; i < PARTICLE_COUNT; i++) {
      const a = (i / PARTICLE_COUNT) * Math.PI * 2 + (i % 5) * 0.4;
      const dist = 2.0 + ((i * 3.7) % (r + 3.5));
      this.particleSeeds.push({
        x: Math.cos(a) * dist,
        y: 0.5 + ((i * 1.19) % 7.5),
        z: Math.sin(a) * dist,
        speed: 0.45 + (i % 4) * 0.18,
        phase: i * 0.87,
        drift: theme === 'frost' ? -0.9 : 0.85,
      });
    }
    this.particlesMesh = mesh;
    this.stageRoot.add(mesh);
  }

  update(t: number): void {
    if (!this.group.visible) return;
    for (const part of this.animatedParts) {
      if (part.mode === 'spinY') {
        part.obj.rotation.y = t * part.speed + part.phase;
      } else if (part.mode === 'spinZ') {
        part.obj.rotation.z = t * part.speed + part.phase;
      } else if (part.mode === 'bob') {
        part.obj.position.y = part.baseY + Math.sin(t * part.speed + part.phase) * 0.35;
        part.obj.rotation.y = t * 0.6 + part.phase;
      } else if (part.mode === 'flicker') {
        const s = 0.85 + 0.25 * Math.sin(t * part.speed + part.phase);
        part.obj.scale.set(s, s * 1.35, s);
        part.obj.rotation.y = t * 2.5 + part.phase;
      }
    }

    if (this.particlesMesh) {
      for (let i = 0; i < this.particleSeeds.length; i++) {
        const s = this.particleSeeds[i];
        const yRaw = (s.y + t * s.speed * s.drift) % 8.0;
        const y = yRaw < 0 ? yRaw + 8.0 : yRaw;
        this.dummy.position.set(
          s.x + Math.sin(t * 0.9 + s.phase) * 0.45,
          y + 0.3,
          s.z + Math.cos(t * 0.8 + s.phase) * 0.45,
        );
        this.dummy.rotation.set(t + s.phase, t * 1.2, 0);
        this.dummy.scale.setScalar(0.65 + 0.45 * Math.sin(t * 3.0 + s.phase));
        this.dummy.updateMatrix();
        this.particlesMesh.setMatrixAt(i, this.dummy.matrix);
      }
      this.particlesMesh.instanceMatrix.needsUpdate = true;
    }
  }

  private clearStage(): void {
    this.animatedParts.length = 0;
    this.particlesMesh = null;
    this.particleSeeds = [];
    while (this.stageRoot.children.length > 0) {
      this.stageRoot.remove(this.stageRoot.children[0]);
    }
    for (const g of this.ownedGeos) g.dispose();
    for (const m of this.ownedMats) m.dispose();
    for (const tx of this.ownedTextures) tx.dispose();
    this.ownedGeos = [];
    this.ownedMats = [];
    this.ownedTextures = [];
  }

  dispose(): void {
    this.clearStage();
    this.assets.dispose();
    this.group.removeFromParent();
  }
}
