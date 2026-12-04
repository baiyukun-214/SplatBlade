// Ambient world atmosphere & kinetic hero micro-VFX:
// 1. Orbiting floating ruin rocks & rune shards around the island perimeter
// 2. Rising arcane embers & void dust motes drifting up from the abyss
// 3. Zero-allocation pooled dash trail sparks, landing dust, and footsteps
//
// All meshes use opaque palette colours (linearised to match Spark's target)
// so they naturally go through the PixelPass palette-vote & outline shader.

import * as THREE from 'three';

function paletteLinearColor(hex: string): THREE.Color {
  // PixelPass undoes a 2.2 gamma when reading from the target; store hex^2.2
  // so the exact palette colour arrives after PixelPass's gamma decode.
  const c = new THREE.Color(hex);
  c.r = Math.pow(c.r, 2.2);
  c.g = Math.pow(c.g, 2.2);
  c.b = Math.pow(c.b, 2.2);
  return c;
}

function mulberry32(seed: number): () => number {
  let a = seed >>> 0;
  return () => {
    a |= 0;
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

interface FloatingRock {
  radius: number;
  angle: number;
  orbitSpeed: number;
  baseY: number;
  bobAmp: number;
  bobSpeed: number;
  bobPhase: number;
  sx: number;
  sy: number;
  sz: number;
  rx: number;
  ry: number;
  rz: number;
  spinX: number;
  spinY: number;
}

interface DustMote {
  radius: number;
  angle: number;
  driftSpeed: number;
  y: number;
  minY: number;
  maxY: number;
  riseSpeed: number;
  size: number;
  phase: number;
}

interface TrailParticle {
  active: boolean;
  x: number;
  y: number;
  z: number;
  vx: number;
  vy: number;
  vz: number;
  age: number;
  life: number;
  size: number;
  rotY: number;
  color: THREE.Color;
}

const ROCK_COUNT = 22;
const MOTE_COUNT = 88;
const TRAIL_MAX = 128;

export class AmbientAndHeroFx {
  readonly worldGroup = new THREE.Group();
  readonly islandFxGroup = new THREE.Group();

  private readonly rocksMesh: THREE.InstancedMesh;
  private readonly rocks: FloatingRock[] = [];
  private readonly motesMesh: THREE.InstancedMesh;
  private readonly motes: DustMote[] = [];
  private readonly trailMesh: THREE.InstancedMesh;
  private readonly trail: TrailParticle[] = [];
  private trailCursor = 0;

  private readonly dummy = new THREE.Object3D();
  private readonly colStoneDark = paletteLinearColor('#2e313b');
  private readonly colStoneMid = paletteLinearColor('#454956');
  private readonly colRock = paletteLinearColor('#44363a');
  private readonly colGold = paletteLinearColor('#ecc453');
  private readonly colCrimson = paletteLinearColor('#d8484e');
  private readonly colSteel = paletteLinearColor('#a9b4c8');
  private readonly colDust = paletteLinearColor('#636877');
  private readonly colAbyssLight = paletteLinearColor('#2c2a4a');

  private dashEmitTimer = 0;
  private stepEmitTimer = 0;
  private bladeEmitTimer = 0;
  private readonly bladePosition = new THREE.Vector3();
  private islandAmbientOn = true;

  constructor(seed = 4207) {
    const rand = mulberry32(seed);

    // 1. Orbiting outer floating rocks & rune crystals
    const rockGeo = new THREE.DodecahedronGeometry(0.55, 0);
    const rockMat = new THREE.MeshBasicMaterial({ color: 0xffffff });
    this.rocksMesh = new THREE.InstancedMesh(rockGeo, rockMat, ROCK_COUNT);
    this.rocksMesh.frustumCulled = false;

    const rockPalette = [this.colStoneDark, this.colStoneMid, this.colRock, this.colGold];
    for (let i = 0; i < ROCK_COUNT; i++) {
      const isRune = i % 5 === 0;
      const radius = 12.2 + rand() * 8.5;
      const angle = (i / ROCK_COUNT) * Math.PI * 2 + (rand() - 0.5) * 0.35;
      const scale = isRune ? 0.32 + rand() * 0.22 : 0.45 + rand() * 0.95;
      this.rocks.push({
        radius,
        angle,
        orbitSpeed: (0.025 + rand() * 0.04) * (rand() > 0.25 ? 1 : -1),
        baseY: -4.2 + rand() * 6.2,
        bobAmp: 0.28 + rand() * 0.45,
        bobSpeed: 0.55 + rand() * 0.65,
        bobPhase: rand() * Math.PI * 2,
        sx: scale * (isRune ? 0.55 : 0.8 + rand() * 0.5),
        sy: scale * (isRune ? 1.55 : 0.6 + rand() * 0.6),
        sz: scale * (isRune ? 0.55 : 0.8 + rand() * 0.5),
        rx: rand() * Math.PI,
        ry: rand() * Math.PI,
        rz: rand() * Math.PI,
        spinX: (rand() - 0.5) * 0.25,
        spinY: (rand() - 0.5) * 0.4,
      });
      this.rocksMesh.setColorAt(i, isRune ? this.colGold : rockPalette[Math.floor(rand() * 3)]);
    }
    if (this.rocksMesh.instanceColor) this.rocksMesh.instanceColor.needsUpdate = true;
    this.worldGroup.add(this.rocksMesh);

    // 2. Rising arcane embers & void dust motes
    const moteGeo = new THREE.BoxGeometry(1, 1, 1);
    const moteMat = new THREE.MeshBasicMaterial({ color: 0xffffff });
    this.motesMesh = new THREE.InstancedMesh(moteGeo, moteMat, MOTE_COUNT);
    this.motesMesh.frustumCulled = false;

    for (let i = 0; i < MOTE_COUNT; i++) {
      const minY = -6.5 - rand() * 3;
      const maxY = 4.5 + rand() * 4;
      const rRoll = rand();
      const radius = rRoll < 0.3 ? 3 + rand() * 8 : 9.5 + rand() * 13;
      this.motes.push({
        radius,
        angle: rand() * Math.PI * 2,
        driftSpeed: (rand() - 0.5) * 0.08,
        y: minY + rand() * (maxY - minY),
        minY,
        maxY,
        riseSpeed: 0.35 + rand() * 0.65,
        size: 0.065 + rand() * 0.075,
        phase: rand() * Math.PI * 2,
      });
      const cRoll = rand();
      const col = cRoll < 0.32 ? this.colGold : cRoll < 0.55 ? this.colCrimson : cRoll < 0.8 ? this.colAbyssLight : this.colSteel;
      this.motesMesh.setColorAt(i, col);
    }
    if (this.motesMesh.instanceColor) this.motesMesh.instanceColor.needsUpdate = true;
    this.worldGroup.add(this.motesMesh);

    // 3. Pooled hero dash sparks, afterimages & footsteps (lives in island space)
    const trailGeo = new THREE.BoxGeometry(1, 1, 1);
    const trailMat = new THREE.MeshBasicMaterial({ color: 0xffffff });
    this.trailMesh = new THREE.InstancedMesh(trailGeo, trailMat, TRAIL_MAX);
    this.trailMesh.frustumCulled = false;

    for (let i = 0; i < TRAIL_MAX; i++) {
      this.trail.push({
        active: false,
        x: 0,
        y: -100,
        z: 0,
        vx: 0,
        vy: 0,
        vz: 0,
        age: 0,
        life: 0.3,
        size: 0.1,
        rotY: 0,
        color: this.colGold,
      });
      this.dummy.position.set(0, -100, 0);
      this.dummy.scale.set(0, 0, 0);
      this.dummy.updateMatrix();
      this.trailMesh.setMatrixAt(i, this.dummy.matrix);
      this.trailMesh.setColorAt(i, this.colGold);
    }
    this.trailMesh.instanceMatrix.needsUpdate = true;
    if (this.trailMesh.instanceColor) this.trailMesh.instanceColor.needsUpdate = true;
    this.islandFxGroup.add(this.trailMesh);
  }

  emitDashBurst(pos: THREE.Vector3, facing: THREE.Vector3): void {
    // Burst of crisp crimson/gold sparks + stone dust behind the launch point
    for (let i = 0; i < 10; i++) {
      const a = (i / 10) * Math.PI * 2 + (Math.random() - 0.5) * 0.4;
      const spd = 1.6 + Math.random() * 2.4;
      const col = i % 3 === 0 ? this.colGold : i % 3 === 1 ? this.colCrimson : this.colDust;
      this.spawnTrail(
        pos.x - facing.x * 0.25 + (Math.random() - 0.5) * 0.3,
        0.18 + Math.random() * 0.45,
        pos.z - facing.z * 0.25 + (Math.random() - 0.5) * 0.3,
        Math.cos(a) * spd - facing.x * 1.4,
        1.1 + Math.random() * 1.6,
        Math.sin(a) * spd - facing.z * 1.4,
        0.24 + Math.random() * 0.16,
        0.11 + Math.random() * 0.08,
        col,
      );
    }
  }

  emitReadyPulse(pos: THREE.Vector3): void {
    // Crisp golden ring ping around feet when dash cooldown completes
    for (let i = 0; i < 8; i++) {
      const a = (i / 8) * Math.PI * 2;
      this.spawnTrail(
        pos.x + Math.cos(a) * 0.42,
        0.12,
        pos.z + Math.sin(a) * 0.42,
        Math.cos(a) * 0.9,
        0.9,
        Math.sin(a) * 0.9,
        0.2,
        0.09,
        this.colGold,
      );
    }
  }

  setIslandAmbient(on: boolean): void {
    this.islandAmbientOn = on;
    this.rocksMesh.visible = on;
    this.motesMesh.visible = on;
  }

  update(
    dt: number,
    t: number,
    playerPos: THREE.Vector3,
    playerFacing: THREE.Vector3,
    dashing: boolean,
    running: boolean,
    bladeTip?: THREE.Object3D,
  ): void {
    if (this.islandAmbientOn) {
      // 1. Update orbiting floating rocks
      for (let i = 0; i < ROCK_COUNT; i++) {
        const r = this.rocks[i];
        r.angle += r.orbitSpeed * dt;
        const y = r.baseY + Math.sin(t * r.bobSpeed + r.bobPhase) * r.bobAmp;
        this.dummy.position.set(Math.cos(r.angle) * r.radius, y, Math.sin(r.angle) * r.radius);
        this.dummy.rotation.set(r.rx + t * r.spinX, r.ry + t * r.spinY, r.rz);
        this.dummy.scale.set(r.sx, r.sy, r.sz);
        this.dummy.updateMatrix();
        this.rocksMesh.setMatrixAt(i, this.dummy.matrix);
      }
      this.rocksMesh.instanceMatrix.needsUpdate = true;

      // 2. Update rising embers & dust motes
      for (let i = 0; i < MOTE_COUNT; i++) {
        const m = this.motes[i];
        m.y += m.riseSpeed * dt;
        m.angle += m.driftSpeed * dt;
        if (m.y > m.maxY) m.y = m.minY;
        const sway = Math.sin(t * 1.4 + m.phase) * 0.25;
        const lifeNorm = (m.y - m.minY) / (m.maxY - m.minY);
        const fade = Math.sin(lifeNorm * Math.PI); // grow in, shrink out
        const s = m.size * (0.4 + 0.8 * fade);
        this.dummy.position.set(Math.cos(m.angle) * m.radius + sway, m.y, Math.sin(m.angle) * m.radius - sway);
        this.dummy.rotation.set(0, t * 0.6 + m.phase, 0);
        this.dummy.scale.set(s, s, s);
        this.dummy.updateMatrix();
        this.motesMesh.setMatrixAt(i, this.dummy.matrix);
      }
      this.motesMesh.instanceMatrix.needsUpdate = true;
    }

    // 3. Emit continuous dash trail / run footsteps
    if (dashing) {
      this.dashEmitTimer -= dt;
      if (this.dashEmitTimer <= 0) {
        this.dashEmitTimer = 0.022;
        const col = Math.random() < 0.55 ? this.colCrimson : this.colGold;
        this.spawnTrail(
          playerPos.x - playerFacing.x * 0.2 + (Math.random() - 0.5) * 0.35,
          0.35 + Math.random() * 0.65,
          playerPos.z - playerFacing.z * 0.2 + (Math.random() - 0.5) * 0.35,
          -playerFacing.x * 0.6 + (Math.random() - 0.5) * 0.8,
          0.4 + Math.random() * 0.7,
          -playerFacing.z * 0.6 + (Math.random() - 0.5) * 0.8,
          0.22 + Math.random() * 0.12,
          0.14 + Math.random() * 0.09,
          col,
        );
      }
    } else if (running) {
      this.stepEmitTimer -= dt;
      if (this.stepEmitTimer <= 0) {
        this.stepEmitTimer = 0.14;
        this.spawnTrail(
          playerPos.x - playerFacing.x * 0.18 + (Math.random() - 0.5) * 0.24,
          0.08,
          playerPos.z - playerFacing.z * 0.18 + (Math.random() - 0.5) * 0.24,
          -playerFacing.x * 0.5 + (Math.random() - 0.5) * 0.6,
          0.55 + Math.random() * 0.4,
          -playerFacing.z * 0.5 + (Math.random() - 0.5) * 0.6,
          0.22,
          0.09 + Math.random() * 0.04,
          this.colDust,
        );
      }
    }

    if (bladeTip) {
      this.bladeEmitTimer -= dt;
      if (this.bladeEmitTimer <= 0) {
        this.bladeEmitTimer = running || dashing ? 0.04 : 0.1;
        bladeTip.getWorldPosition(this.bladePosition);
        this.islandFxGroup.worldToLocal(this.bladePosition);
        const { x, y, z } = this.bladePosition;
        this.spawnTrail(x, y, z, -0.18 * playerFacing.x, 0.2, -0.18 * playerFacing.z, 0.33, 0.062, this.colGold);
      }
    }

    // 4. Step pooled trail particles
    let dirtyColor = false;
    for (let i = 0; i < TRAIL_MAX; i++) {
      const p = this.trail[i];
      if (!p.active) continue;
      p.age += dt;
      if (p.age >= p.life) {
        p.active = false;
        this.dummy.position.set(0, -100, 0);
        this.dummy.scale.set(0, 0, 0);
        this.dummy.updateMatrix();
        this.trailMesh.setMatrixAt(i, this.dummy.matrix);
        continue;
      }
      p.vy -= 2.8 * dt;
      p.x += p.vx * dt;
      p.y = Math.max(0.04, p.y + p.vy * dt);
      p.z += p.vz * dt;
      const k = 1 - p.age / p.life;
      const s = p.size * k;
      this.dummy.position.set(p.x, p.y, p.z);
      this.dummy.rotation.set(0, p.rotY + p.age * 3, 0);
      this.dummy.scale.set(s, s, s);
      this.dummy.updateMatrix();
      this.trailMesh.setMatrixAt(i, this.dummy.matrix);
      this.trailMesh.setColorAt(i, p.color);
      dirtyColor = true;
    }
    this.trailMesh.instanceMatrix.needsUpdate = true;
    if (dirtyColor && this.trailMesh.instanceColor) this.trailMesh.instanceColor.needsUpdate = true;
  }

  dispose(): void {
    for (const m of [this.rocksMesh, this.motesMesh, this.trailMesh]) {
      m.geometry.dispose();
      (m.material as THREE.Material).dispose();
    }
  }

  private spawnTrail(
    x: number,
    y: number,
    z: number,
    vx: number,
    vy: number,
    vz: number,
    life: number,
    size: number,
    color: THREE.Color,
  ): void {
    const p = this.trail[this.trailCursor];
    this.trailCursor = (this.trailCursor + 1) % TRAIL_MAX;
    p.active = true;
    p.x = x;
    p.y = y;
    p.z = z;
    p.vx = vx;
    p.vy = vy;
    p.vz = vz;
    p.age = 0;
    p.life = life;
    p.size = size;
    p.rotY = Math.random() * Math.PI * 2;
    p.color = color;
  }
}
