// Pixel-art Radar Minimap & District Landmark Banner for Dawnstar Citadel (晨星王都):
// - Displays only in Hub mode
// - Renders static 50m walled city layout (walls, towers, avenues, buildings) to an
//   offscreen canvas once, then overlays live markers for Player (position + facing),
//   North Star-Gate, West Royal Smithy, East Training Dummy, and Lyra.
// - Smoothly fades in the district banner at top-center/top-right when entering zones.

import type * as THREE from 'three';
import {
  KINGDOM,
  KINGDOM_BUILDINGS,
  KINGDOM_LANDMARKS,
  KINGDOM_TREES,
} from '../authoring/kingdomLayout';
import type { InteriorSpec } from '../authoring/interiors';
import { getDistrict, type DistrictId } from '../world/CityDistricts';

export interface MinimapZone {
  id: string;
  name: string;
  sub: string;
}

const ZONES: Record<string, MinimapZone> = {
  portal: { id: 'portal', name: '王城远征星门', sub: 'NORTH TRIUMPHAL SANCTUM' },
  smithy: { id: 'smithy', name: '王室铁匠铺', sub: 'WEST ROYAL SMITHY' },
  training: { id: 'training', name: '骑士团演武场', sub: "EAST KNIGHTS' YARD" },
  fountain: { id: 'fountain', name: '晨星喷泉广场', sub: 'CENTRAL PLAZA' },
  southGate: { id: 'southGate', name: '南门皇家大道', sub: 'SOUTH ROYAL AVENUE' },
  westQuarter: { id: 'westQuarter', name: '西城商铺街区', sub: 'WEST MARKET QUARTER' },
  eastQuarter: { id: 'eastQuarter', name: '东城骑士营区', sub: 'EAST GARRISON QUARTER' },
};

export function resolveKingdomZone(x: number, z: number): MinimapZone {
  if (z <= -10.5 && Math.abs(x) <= 7.8) return ZONES.portal;
  if (x <= -8.5 && Math.abs(z) <= 8.0) return ZONES.smithy;
  if (x >= 8.2 && Math.abs(z) <= 8.0) return ZONES.training;
  if (Math.hypot(x, z) <= 7.6) return ZONES.fountain;
  if (x < -4.5) return ZONES.westQuarter;
  if (x > 4.5) return ZONES.eastQuarter;
  return ZONES.southGate;
}

const SIZE = 148;
const PAD = 8;
const HALF_WORLD = KINGDOM.halfSize + 1.0; // +-26m covers outer walls & towers
const SCALE = (SIZE - PAD * 2) / (HALF_WORLD * 2);

const toMapX = (wx: number): number => SIZE * 0.5 + wx * SCALE;
const toMapY = (wz: number): number => SIZE * 0.5 + wz * SCALE;

export class KingdomMinimap {
  private readonly root: HTMLDivElement;
  private readonly mapBox: HTMLDivElement;
  private readonly canvas: HTMLCanvasElement;
  private readonly ctx: CanvasRenderingContext2D;
  private readonly bgCanvas: HTMLCanvasElement;
  private readonly zoneLabelEl: HTMLDivElement;
  private readonly bannerEl: HTMLDivElement;
  private readonly bannerNameEl: HTMLDivElement;
  private readonly bannerSubEl: HTMLDivElement;

  private visible = false;
  private currentZoneId = '';
  private districtId: DistrictId | null = null;
  private interiorSpec: InteriorSpec | null = null;
  private openedChests: readonly string[] = [];
  private bannerTimer = 0;

  constructor() {
    this.root = document.createElement('div');
    this.root.className = 'kingdom-ui hidden';

    // Top-center / upper district landmark floating plaque
    this.bannerEl = document.createElement('div');
    this.bannerEl.className = 'kingdom-zone-banner';
    this.bannerEl.innerHTML = `
      <div class="kzb-sub"></div>
      <div class="kzb-name"></div>
    `;
    this.bannerSubEl = this.bannerEl.querySelector('.kzb-sub')!;
    this.bannerNameEl = this.bannerEl.querySelector('.kzb-name')!;
    this.root.appendChild(this.bannerEl);

    // Top-right pixel radar minimap panel
    this.mapBox = document.createElement('div');
    this.mapBox.className = 'kingdom-minimap';
    this.mapBox.innerHTML = `
      <div class="km-head">
        <span class="km-title">晨星王都</span>
        <span class="km-dir">N ▲</span>
      </div>
      <div class="km-canvas-wrap"></div>
      <div class="km-zone-bar"></div>
      <div class="km-legend">
        <span><i style="background:#ecc453"></i>你</span>
        <span><i style="background:#a9b4c8"></i>星门</span>
        <span><i style="background:#ff9b4a"></i>铁匠</span>
        <span><i style="background:#d8484e"></i>木桩</span>
        <span><i style="background:#5fa8e8"></i>莱拉</span>
      </div>
    `;

    this.canvas = document.createElement('canvas');
    this.canvas.width = SIZE;
    this.canvas.height = SIZE;
    this.canvas.className = 'km-canvas';
    this.mapBox.querySelector('.km-canvas-wrap')!.appendChild(this.canvas);
    this.zoneLabelEl = this.mapBox.querySelector('.km-zone-bar')!;
    this.root.appendChild(this.mapBox);

    this.ctx = this.canvas.getContext('2d')!;
    this.bgCanvas = document.createElement('canvas');
    this.bgCanvas.width = SIZE;
    this.bgCanvas.height = SIZE;
    this.paintStaticBase();

    document.body.appendChild(this.root);
  }

  private paintStaticBase(): void {
    const g = this.bgCanvas.getContext('2d')!;
    g.imageSmoothingEnabled = false;

    // Outer countryside green
    g.fillStyle = '#182417';
    g.fillRect(0, 0, SIZE, SIZE);

    // 50m x 50m walled courtyard stone floor
    const x0 = toMapX(-24.5);
    const y0 = toMapY(-24.5);
    const w50 = 49 * SCALE;
    g.fillStyle = '#262933';
    g.fillRect(x0, y0, w50, w50);

    // Cross avenues
    g.fillStyle = '#454956';
    const roadW = 5.2 * SCALE;
    g.fillRect(toMapX(-2.6), y0, roadW, w50);
    g.fillRect(x0, toMapY(-2.6), w50, roadW);

    // North Royal Dais & stone steps tint
    g.fillStyle = '#5c6272';
    g.fillRect(toMapX(-7.4), toMapY(-23.2), 14.8 * SCALE, 11.7 * SCALE);

    // East Training Yard sandy arena circle
    g.fillStyle = '#6e5c45';
    g.beginPath();
    g.arc(toMapX(KINGDOM_LANDMARKS.dummyPos.x), toMapY(KINGDOM_LANDMARKS.dummyPos.z), 5.2 * SCALE, 0, Math.PI * 2);
    g.fill();
    g.strokeStyle = '#9d8662';
    g.lineWidth = 1;
    g.stroke();

    // West Smithy courtyard pad
    g.fillStyle = '#383b47';
    g.beginPath();
    g.arc(toMapX(-15.2), toMapY(-1.8), 4.2 * SCALE, 0, Math.PI * 2);
    g.fill();

    // Central Morning-Star Fountain circle
    g.fillStyle = '#364459';
    g.beginPath();
    g.arc(toMapX(0), toMapY(0), 2.1 * SCALE, 0, Math.PI * 2);
    g.fill();
    g.strokeStyle = '#a97a2a';
    g.stroke();

    // Buildings footprints
    for (const b of KINGDOM_BUILDINGS) {
      g.save();
      g.translate(toMapX(b.x), toMapY(b.z));
      g.rotate(-b.yaw);
      g.fillStyle = b.roof === 'crimson' ? '#8e2130' : b.roof === 'slate' ? '#4f5d73' : '#a97a2a';
      const bw = b.w * SCALE;
      const bd = b.d * SCALE;
      g.fillRect(-bw * 0.5, -bd * 0.5, bw, bd);
      g.strokeStyle = '#14161e';
      g.lineWidth = 1;
      g.strokeRect(-bw * 0.5, -bd * 0.5, bw, bd);
      g.restore();
    }

    // Inside avenue trees
    g.fillStyle = '#3c5a2c';
    for (const t of KINGDOM_TREES) {
      if (!t.inside) continue;
      g.beginPath();
      g.arc(toMapX(t.x), toMapY(t.z), Math.max(2, 1.05 * t.scale * SCALE), 0, Math.PI * 2);
      g.fill();
    }

    // 50m Citadel Stone Battlement Perimeter Walls
    g.strokeStyle = '#8b909c';
    g.lineWidth = 3;
    g.strokeRect(x0, y0, w50, w50);
    // South Gate opening
    g.fillStyle = '#454956';
    g.fillRect(toMapX(-3.2), toMapY(23.5), 6.4 * SCALE, 4);

    // 4 Corner Watchtowers + South Gate Towers
    g.fillStyle = '#b9bdc4';
    const ts = 4.2 * SCALE;
    for (const sx of [-1, 1]) {
      for (const sz of [-1, 1]) {
        g.fillRect(toMapX(sx * 24.1) - ts * 0.5, toMapY(sz * 24.1) - ts * 0.5, ts, ts);
      }
    }
    const gts = 3.0 * SCALE;
    for (const sx of [-4.5, 4.5]) {
      g.fillRect(toMapX(sx) - gts * 0.5, toMapY(23.6) - gts * 0.5, gts, gts);
    }
  }

  setVisible(on: boolean): void {
    if (this.visible === on) return;
    this.visible = on;
    this.root.classList.toggle('hidden', !on);
    if (!on) {
      this.currentZoneId = '';
      this.bannerEl.classList.remove('show');
    }
  }

  setDistrict(id: DistrictId | null): void {
    if (id === this.districtId) return;
    this.districtId = id;
    this.currentZoneId = '';
    this.syncMinimapChrome();
  }

  setInterior(spec: InteriorSpec | null, openedChests: readonly string[] = []): void {
    const changed = this.interiorSpec?.id !== spec?.id;
    this.interiorSpec = spec;
    this.openedChests = openedChests;
    if (changed) {
      this.currentZoneId = '';
      this.syncMinimapChrome();
    }
  }

  private syncMinimapChrome(): void {
    const titleEl = this.mapBox.querySelector('.km-title');
    if (titleEl) {
      titleEl.textContent = this.interiorSpec ? this.interiorSpec.name : '晨星王都';
    }
    this.mapBox.querySelector('.km-legend')?.classList.toggle('hidden', this.districtId !== null || this.interiorSpec !== null);
  }

  update(
    t: number,
    dt: number,
    playerPos: THREE.Vector3,
    playerFacing: THREE.Vector3,
    lyraActive: boolean,
    lyraPos?: THREE.Vector3,
  ): void {
    if (!this.visible) return;

    // 1. Update district / interior landmark banner when crossing into a new area
    const zone = this.interiorSpec
      ? { id: `interior:${this.interiorSpec.id}`, name: this.interiorSpec.name, sub: this.interiorSpec.subtitle }
      : this.districtId === 'hub_market'
        ? { id: this.districtId, name: '商业与酒馆街', sub: 'WEST MARKET' }
        : this.districtId === 'hub_observatory'
          ? { id: this.districtId, name: '观星露台与圣殿高地', sub: 'STAR TERRACE' }
          : this.districtId === 'hub_vault'
            ? { id: this.districtId, name: '王都地下 · 旧星核密库', sub: 'ASTRAL VAULT' }
            : this.districtId === 'hub_outpost'
              ? { id: this.districtId, name: '北境 · 霜风瞭望哨所', sub: 'FROSTWIND OUTPOST' }
              : resolveKingdomZone(playerPos.x, playerPos.z);
    if (zone.id !== this.currentZoneId) {
      this.currentZoneId = zone.id;
      this.zoneLabelEl.textContent = zone.name;
      this.bannerSubEl.textContent = zone.sub;
      this.bannerNameEl.textContent = `— ${zone.name} —`;
      this.bannerEl.classList.add('show');
      this.bannerTimer = 3.0;
    } else if (this.bannerTimer > 0) {
      this.bannerTimer -= dt;
      if (this.bannerTimer <= 0) {
        this.bannerEl.classList.remove('show');
      }
    }

    // 2. Redraw live markers on radar canvas
    const g = this.ctx;
    g.clearRect(0, 0, SIZE, SIZE);
    const pulse = 0.5 + 0.5 * Math.sin(t * 4.5);

    if (this.interiorSpec) {
      const spec = this.interiorSpec;
      const roomSpan = Math.max(spec.halfW, spec.halfD) + 1.4;
      const rScale = (SIZE - PAD * 2 - 10) / (roomSpan * 2);
      const rx = (wx: number): number => SIZE * 0.5 + wx * rScale;
      const ry = (wz: number): number => SIZE * 0.5 + wz * rScale;

      g.fillStyle = '#121622';
      g.fillRect(0, 0, SIZE, SIZE);

      const rw = spec.halfW * 2 * rScale;
      const rd = spec.halfD * 2 * rScale;
      const rx0 = rx(-spec.halfW);
      const ry0 = ry(-spec.halfD);
      g.fillStyle = '#252a38';
      g.fillRect(rx0, ry0, rw, rd);

      // Subtle stone tile grid
      g.strokeStyle = 'rgba(169, 180, 200, 0.09)';
      g.lineWidth = 1;
      for (let x = -Math.floor(spec.halfW) + 2; x < spec.halfW; x += 2) {
        g.beginPath();
        g.moveTo(rx(x), ry0);
        g.lineTo(rx(x), ry0 + rd);
        g.stroke();
      }
      for (let z = -Math.floor(spec.halfD) + 2; z < spec.halfD; z += 2) {
        g.beginPath();
        g.moveTo(rx0, ry(z));
        g.lineTo(rx0 + rw, ry(z));
        g.stroke();
      }

      // Interior furniture / pillar obstacles
      g.fillStyle = '#3d4356';
      for (const obs of spec.obstacles) {
        const or = Math.max(2.5, obs.r * rScale);
        g.beginPath();
        g.arc(rx(obs.x), ry(obs.z), or, 0, Math.PI * 2);
        g.fill();
      }

      // Cutaway room walls
      g.strokeStyle = '#a48a5b';
      g.lineWidth = 2;
      g.strokeRect(rx0, ry0, rw, rd);

      // Exit doorway marker (sky blue)
      const ex = rx(spec.exitDoorPos.x);
      const ey = ry(spec.exitDoorPos.z);
      g.fillStyle = '#7ee8ff';
      g.strokeStyle = '#0a0a12';
      g.lineWidth = 1.5;
      g.beginPath();
      g.arc(ex, ey, 4 + pulse * 0.9, 0, Math.PI * 2);
      g.fill();
      g.stroke();
      g.font = '9px sans-serif';
      g.textAlign = 'center';
      g.fillStyle = '#bfefff';
      g.fillText('出口', ex, ey - 6);

      // Unopened chests (gold squares)
      for (const chest of spec.chests) {
        if (this.openedChests.includes(chest.id)) continue;
        const cx = rx(chest.x);
        const cy = ry(chest.z);
        g.fillStyle = '#ffd86b';
        g.fillRect(cx - 3.5, cy - 3.5, 7, 7);
        g.strokeRect(cx - 3.5, cy - 3.5, 7, 7);
      }

      // Indoor NPCs (warm amber-cyan dots)
      for (const npc of spec.npcs) {
        const nx = rx(npc.x);
        const ny = ry(npc.z);
        g.fillStyle = '#6ad4ff';
        g.beginPath();
        g.arc(nx, ny, 3.6, 0, Math.PI * 2);
        g.fill();
        g.stroke();
        g.fillStyle = '#e8dec6';
        g.fillText(npc.name, nx, ny - 5);
      }

      // Player arrow inside room
      const ipx = rx(playerPos.x);
      const ipy = ry(playerPos.z);
      const ifl = Math.hypot(playerFacing.x, playerFacing.z) || 1;
      const ifx = playerFacing.x / ifl;
      const ifz = playerFacing.z / ifl;
      g.fillStyle = '#ecc453';
      g.strokeStyle = '#0a0a12';
      g.lineWidth = 1.5;
      g.beginPath();
      g.moveTo(ipx + ifx * 6.8, ipy + ifz * 6.8);
      g.lineTo(ipx - ifx * 4.2 + ifz * 4.2, ipy - ifz * 4.2 - ifx * 4.2);
      g.lineTo(ipx - ifx * 2.2, ipy - ifz * 2.2);
      g.lineTo(ipx - ifx * 4.2 - ifz * 4.2, ipy - ifz * 4.2 + ifx * 4.2);
      g.closePath();
      g.fill();
      g.stroke();
      return;
    }

    if (this.districtId) {
      const district = getDistrict(this.districtId);
      g.fillStyle = '#161b2c';
      g.fillRect(0, 0, SIZE, SIZE);
      g.strokeStyle = '#8b7353';
      g.beginPath();
      g.arc(SIZE * 0.5, SIZE * 0.5, district.bounds.playRadius * SCALE, 0, Math.PI * 2);
      g.stroke();
      g.strokeStyle = '#424355';
      g.lineWidth = 7;
      g.beginPath();
      g.moveTo(toMapX(0), toMapY(14));
      g.lineTo(toMapX(0), toMapY(-12));
      g.stroke();
      g.font = '10px sans-serif';
      g.textAlign = 'center';
      const landmarks = [[district.returnGate, '广场'], [district.tavern, '酒馆'], [district.smithy, '分坊'],
        [district.starView, '观星台'], [district.temple, '圣殿'], [district.vaultAltar, '星核祭坛'],
        [district.outpostLookout, '霜晶哨台'], [district.outpostFire, '营地篝火']] as const;
      for (const [anchor, name] of landmarks) {
        if (!anchor) continue;
        const x = toMapX(anchor.x), y = toMapY(anchor.z);
        g.fillStyle = '#dfc18b';
        g.fillRect(x - 2, y - 2, 4, 4);
        g.fillText(name, x, y - 5);
      }
    } else {
      g.drawImage(this.bgCanvas, 0, 0);
      g.fillStyle = '#dfc18b';
      g.font = '10px sans-serif';
      g.textAlign = 'center';
      g.fillText('商业街', toMapX(-19), toMapY(4.9));
      g.fillText('观星台', toMapX(17.7), toMapY(-5.6));
    }

    // North Star-Gate marker (diamond)
    if (!this.districtId) {
    const gx = toMapX(KINGDOM_LANDMARKS.portalPos.x);
    const gy = toMapY(KINGDOM_LANDMARKS.portalPos.z);
    g.fillStyle = '#a9b4c8';
    g.strokeStyle = '#0a0a12';
    g.lineWidth = 1.5;
    g.beginPath();
    g.moveTo(gx, gy - 5 - pulse * 1.2);
    g.lineTo(gx + 5 + pulse * 1.2, gy);
    g.lineTo(gx, gy + 5 + pulse * 1.2);
    g.lineTo(gx - 5 - pulse * 1.2, gy);
    g.closePath();
    g.fill();
    g.stroke();

    // West Royal Smithy marker (orange-gold square)
    const sx = toMapX(KINGDOM_LANDMARKS.smithyPos.x);
    const sy = toMapY(KINGDOM_LANDMARKS.smithyPos.z);
    g.fillStyle = '#ff9b4a';
    g.fillRect(sx - 3.5, sy - 3.5, 7, 7);
    g.strokeRect(sx - 3.5, sy - 3.5, 7, 7);

    // East Training Dummy marker (crimson circle)
    const dx = toMapX(KINGDOM_LANDMARKS.dummyPos.x);
    const dy = toMapY(KINGDOM_LANDMARKS.dummyPos.z);
    g.fillStyle = '#d8484e';
    g.beginPath();
    g.arc(dx, dy, 4, 0, Math.PI * 2);
    g.fill();
    g.stroke();
    }

    // Lyra position marker (arcane blue dot)
    if (lyraActive && lyraPos) {
      const lx = toMapX(lyraPos.x);
      const ly = toMapY(lyraPos.z);
      g.fillStyle = '#5fa8e8';
      g.beginPath();
      g.arc(lx, ly, 3.6, 0, Math.PI * 2);
      g.fill();
      g.stroke();
    }

    // Player position & directional arrow (bright gold)
    const px = toMapX(playerPos.x);
    const py = toMapY(playerPos.z);
    const fl = Math.hypot(playerFacing.x, playerFacing.z) || 1;
    const fx = playerFacing.x / fl;
    const fz = playerFacing.z / fl;

    g.fillStyle = '#ecc453';
    g.strokeStyle = '#0a0a12';
    g.lineWidth = 1.5;
    g.beginPath();
    g.moveTo(px + fx * 6.8, py + fz * 6.8);
    g.lineTo(px - fx * 4.2 + fz * 4.2, py - fz * 4.2 - fx * 4.2);
    g.lineTo(px - fx * 2.2, py - fz * 2.2);
    g.lineTo(px - fx * 4.2 - fz * 4.2, py - fz * 4.2 + fx * 4.2);
    g.closePath();
    g.fill();
    g.stroke();
  }

  dispose(): void {
    this.root.remove();
  }
}
