// Dawnstar Citadel Plaza (晨星王都广场) 3D Props & Interactive Training Dummy:
// - Central Royal Brazier (0, 0, 0) with flickering golden flame
// - North Royal Expedition Gate (0, 0, -12.2) with rotating astral rings
// - West Royal Smithy (-9.6, 0, -1.5) with glowing forge core & iron anvil
// - East Knights' Training Dummy (10.2, 0, -1.5) you can slash, lightning-strike,
//   and fire-tornado right inside the Kingdom Plaza with live wobble & DPS tracking!
// - Royal crimson-gold banners fluttering beside the north gate

import * as THREE from 'three';

function palColor(hex: string): THREE.Color {
  const c = new THREE.Color(hex);
  c.r = Math.pow(c.r, 2.2);
  c.g = Math.pow(c.g, 2.2);
  c.b = Math.pow(c.b, 2.2);
  return c;
}

export class HubProps {
  readonly group = new THREE.Group();
  readonly portalPos = new THREE.Vector3(0, 0, -12.2);
  readonly smithyPos = new THREE.Vector3(-9.5, 0, -1.5);
  readonly dummyPos = new THREE.Vector3(10.2, 0, -1.5);
  readonly dummyRadius = 0.85;
  readonly campfirePos = new THREE.Vector3(0, 0, 0);

  private readonly flameCore: THREE.Mesh;
  private readonly forgeGlow: THREE.Mesh;
  private readonly portalRingOuter: THREE.Mesh;
  private readonly portalRingInner: THREE.Mesh;
  private readonly banners: THREE.Mesh[] = [];

  // Interactive Training Dummy state
  private readonly dummyPivot = new THREE.Group();
  private readonly dummyMats: THREE.MeshBasicMaterial[] = [];
  private readonly dummyBaseColors: THREE.Color[] = [];
  private dummyWobbleAmp = 0;
  private dummyWobblePhase = 0;
  private dummyWobbleDir = new THREE.Vector2(1, 0);
  private dummyFlashTimer = 0;
  private dpsLog: Array<{ t: number; dmg: number }> = [];
  private elapsed = 0;

  constructor() {
    this.group.visible = false;

    const goldColor = palColor('#ecc453');
    const flameColor = palColor('#ff8a2a');
    const darkSteel = palColor('#2e313b');
    const lightSteel = palColor('#8b909c');
    const crimson = palColor('#8e2130');
    const wood = palColor('#604d4e');

    // 1. Central Royal Brazier Flame (sits atop the baked stone pedestal at 0,0,0)
    this.flameCore = new THREE.Mesh(
      new THREE.OctahedronGeometry(0.42, 0),
      new THREE.MeshBasicMaterial({ color: goldColor }),
    );
    this.flameCore.position.set(0, 0.92, 0);
    this.group.add(this.flameCore);

    // 2. North Royal Expedition Star-Gate (z = -12.2)
    this.portalRingOuter = new THREE.Mesh(
      new THREE.TorusGeometry(1.85, 0.1, 6, 20),
      new THREE.MeshBasicMaterial({ color: goldColor }),
    );
    this.portalRingOuter.position.set(this.portalPos.x, 2.35, this.portalPos.z);
    this.group.add(this.portalRingOuter);

    this.portalRingInner = new THREE.Mesh(
      new THREE.TorusGeometry(1.18, 0.06, 6, 16),
      new THREE.MeshBasicMaterial({ color: palColor('#8ad2ff') }),
    );
    this.portalRingInner.position.set(this.portalPos.x, 2.35, this.portalPos.z);
    this.group.add(this.portalRingInner);

    // Royal banners flanking the North Expedition Arch
    for (const sx of [-4.6, 4.6]) {
      const pole = new THREE.Mesh(
        new THREE.CylinderGeometry(0.06, 0.06, 4.4, 6),
        new THREE.MeshBasicMaterial({ color: darkSteel }),
      );
      pole.position.set(sx, 2.2, -11.4);
      this.group.add(pole);

      const cloth = new THREE.Mesh(
        new THREE.BoxGeometry(0.85, 2.1, 0.06),
        new THREE.MeshBasicMaterial({ color: crimson }),
      );
      cloth.position.set(sx, 3.1, -11.2);
      this.group.add(cloth);
      this.banners.push(cloth);

      const trim = new THREE.Mesh(
        new THREE.BoxGeometry(0.9, 0.14, 0.08),
        new THREE.MeshBasicMaterial({ color: goldColor }),
      );
      trim.position.set(sx, 4.15, -11.2);
      this.group.add(trim);
    }

    // 3. West Royal Smithy Anvil & Glowing Forge Core (-9.5, 0, -1.5)
    this.forgeGlow = new THREE.Mesh(
      new THREE.OctahedronGeometry(0.38, 0),
      new THREE.MeshBasicMaterial({ color: flameColor }),
    );
    this.forgeGlow.position.set(-10.55, 1.05, -1.5);
    this.group.add(this.forgeGlow);

    const anvilBase = new THREE.Mesh(
      new THREE.BoxGeometry(0.75, 0.55, 0.55),
      new THREE.MeshBasicMaterial({ color: darkSteel }),
    );
    anvilBase.position.set(this.smithyPos.x + 0.6, 0.28, this.smithyPos.z);
    this.group.add(anvilBase);

    const anvilTop = new THREE.Mesh(
      new THREE.BoxGeometry(1.15, 0.26, 0.48),
      new THREE.MeshBasicMaterial({ color: lightSteel }),
    );
    anvilTop.position.set(this.smithyPos.x + 0.6, 0.66, this.smithyPos.z);
    this.group.add(anvilTop);

    // 4. East Knights' Training Dummy (10.2, 0, -1.5)
    this.dummyPivot.position.copy(this.dummyPos);
    this.group.add(this.dummyPivot);

    const addDummyPart = (geo: THREE.BufferGeometry, hex: string, x: number, y: number, z: number) => {
      const col = palColor(hex);
      const mat = new THREE.MeshBasicMaterial({ color: col.clone() });
      this.dummyMats.push(mat);
      this.dummyBaseColors.push(col);
      const m = new THREE.Mesh(geo, mat);
      m.position.set(x, y, z);
      this.dummyPivot.add(m);
    };

    // Base plinth + central timber post + cross arms + armored torso + helm
    addDummyPart(new THREE.CylinderGeometry(0.55, 0.65, 0.22, 8), '#454956', 0, 0.11, 0);
    addDummyPart(new THREE.CylinderGeometry(0.11, 0.13, 2.0, 6), '#604d4e', 0, 1.05, 0);
    addDummyPart(new THREE.BoxGeometry(1.35, 0.16, 0.16), '#604d4e', 0, 1.45, 0);
    addDummyPart(new THREE.CylinderGeometry(0.36, 0.3, 0.92, 8), '#8e2130', 0, 1.32, 0);
    addDummyPart(new THREE.BoxGeometry(0.76, 0.14, 0.42), '#ecc453', 0, 1.56, 0);
    addDummyPart(new THREE.BoxGeometry(0.42, 0.44, 0.42), '#8b909c', 0, 2.05, 0);
    // Decorative wood ring markers
    const ringMat = new THREE.MeshBasicMaterial({ color: wood });
    const ring = new THREE.Mesh(new THREE.TorusGeometry(0.95, 0.04, 5, 16), ringMat);
    ring.rotation.x = Math.PI / 2;
    ring.position.set(this.dummyPos.x, 0.04, this.dummyPos.z);
    this.group.add(ring);
  }

  /** Called when the hero's sword, lightning, or fire tornado hits the Training Dummy. */
  hitDummy(damage: number, fromPos: THREE.Vector3): { total5s: number; dps: number } {
    const dx = this.dummyPos.x - fromPos.x;
    const dz = this.dummyPos.z - fromPos.z;
    const len = Math.hypot(dx, dz) || 1;
    this.dummyWobbleDir.set(dx / len, dz / len);
    this.dummyWobbleAmp = Math.min(0.48, this.dummyWobbleAmp + 0.26);
    this.dummyWobblePhase = 0;
    this.dummyFlashTimer = 0.13;

    this.dpsLog.push({ t: this.elapsed, dmg: damage });
    this.pruneDps();
    const total5s = this.dpsLog.reduce((acc, e) => acc + e.dmg, 0);
    const span = this.dpsLog.length > 1 ? Math.max(1.0, this.elapsed - this.dpsLog[0].t) : 1.0;
    return { total5s, dps: Math.round(total5s / span) };
  }

  private pruneDps(): void {
    const cutoff = this.elapsed - 5.0;
    while (this.dpsLog.length > 0 && this.dpsLog[0].t < cutoff) {
      this.dpsLog.shift();
    }
  }

  setVisible(on: boolean): void {
    this.group.visible = on;
    if (!on) {
      this.dpsLog.length = 0;
      this.dummyWobbleAmp = 0;
      this.dummyPivot.rotation.set(0, 0, 0);
    }
  }

  update(t: number, dt = 1 / 60): void {
    if (!this.group.visible) return;
    this.elapsed = t;

    const flicker = 0.85 + 0.26 * Math.sin(t * 14) + 0.12 * Math.cos(t * 23);
    this.flameCore.scale.set(0.9, flicker * 1.28, 0.9);
    this.flameCore.rotation.y = t * 2.5;

    const forgeFlicker = 0.8 + 0.3 * Math.sin(t * 19 + 1.2);
    this.forgeGlow.scale.set(forgeFlicker, forgeFlicker * 1.2, forgeFlicker);
    this.forgeGlow.rotation.y = -t * 3.1;

    this.portalRingOuter.rotation.z = t * 0.55;
    this.portalRingInner.rotation.z = -t * 0.95;
    this.portalRingInner.rotation.y = Math.sin(t * 0.75) * 0.42;

    for (let i = 0; i < this.banners.length; i++) {
      this.banners[i].rotation.x = Math.sin(t * 2.4 + i * 1.3) * 0.08;
    }

    // Training dummy spring wobble & hit flash
    if (this.dummyWobbleAmp > 0.002) {
      this.dummyWobblePhase += dt * 24;
      const sway = Math.sin(this.dummyWobblePhase) * this.dummyWobbleAmp;
      this.dummyPivot.rotation.x = this.dummyWobbleDir.y * sway;
      this.dummyPivot.rotation.z = -this.dummyWobbleDir.x * sway;
      this.dummyWobbleAmp *= Math.exp(-dt * 6.5);
    } else {
      this.dummyPivot.rotation.set(0, 0, 0);
    }

    if (this.dummyFlashTimer > 0) {
      this.dummyFlashTimer = Math.max(0, this.dummyFlashTimer - dt);
      const flash = this.dummyFlashTimer > 0;
      for (let i = 0; i < this.dummyMats.length; i++) {
        if (flash) this.dummyMats[i].color.setRGB(1, 0.85, 0.35);
        else this.dummyMats[i].color.copy(this.dummyBaseColors[i]);
      }
    }
  }

  dispose(): void {
    this.group.traverse((o) => {
      const m = o as THREE.Mesh;
      if (m.geometry) m.geometry.dispose();
      if (m.material) (m.material as THREE.Material).dispose();
    });
  }
}
