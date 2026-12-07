// 3D HD-2D Pixel Tactical Grid Overlay, Path Preview Trail & Active Unit Ring.
// Projects crisp pixel-framed squares with corner brackets & hazard stripes directly
// onto arena.dio (y = 0.06), auto-detecting stone pillars as collision obstacles!

import * as THREE from 'three';
import type { Obstacle } from '../authoring/arena';
import { TACTICAL_TILE_SIZE, borderSurfaceY, getBorderTile } from '../world/BorderCrossing';
import type { GridCoord, TileTrap } from './TacticsTypes';

export const TILE_SIZE = TACTICAL_TILE_SIZE;
export const GRID_HALF = 5; // [-5..5] -> 11x11 clipped to circular arena

export type EscortCue = 'guarded' | 'blocked' | 'danger' | 'clear';

function makeCueMaterial(cue: EscortCue): THREE.SpriteMaterial {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = 16;
  const ctx = canvas.getContext('2d')!;
  const palette = { guarded: '#86e6b3', blocked: '#ffd27e', danger: '#ffa28a', clear: '#b7e3eb' };
  const patterns: Record<EscortCue, string[]> = {
    guarded: ['1111111','1100011','1100011','1100011','0110110','0011100','0001000'],
    blocked: ['0000000','1010101','1111111','1010101','1111111','1010101','0000000'],
    danger:  ['0001000','0011100','0010100','0110110','0111110','1110111','1111111'],
    clear:   ['0001000','0011100','0111110','1101011','0001000','0001000','0001000'],
  };
  ctx.fillStyle = '#17242b';
  ctx.fillRect(0, 1, 16, 14);
  ctx.fillRect(1, 0, 14, 16);
  ctx.fillStyle = palette[cue];
  patterns[cue].forEach((row, y) => [...row].forEach((bit, x) => {
    if (bit === '1') ctx.fillRect(1 + x * 2, 1 + y * 2, 2, 2);
  }));
  const map = new THREE.CanvasTexture(canvas);
  map.magFilter = map.minFilter = THREE.NearestFilter;
  map.generateMipmaps = false;
  map.colorSpace = THREE.SRGBColorSpace;
  return new THREE.SpriteMaterial({ map, transparent: true, depthTest: false, depthWrite: false });
}

export type TileState = 'none' | 'move' | 'range' | 'aoe' | 'hazard' | 'active' | 'hover';

interface TileCell {
  gx: number;
  gz: number;
  walkable: boolean;
  isPillar: boolean;
  worldX: number;
  worldZ: number;
  mesh: THREE.Mesh;
  mat: THREE.MeshBasicMaterial;
}

const STATE_COLORS: Record<TileState, { color: number; opacity: number }> = {
  none: { color: 0xa8b4a8, opacity: 0.10 },
  move: { color: 0x4cb8ff, opacity: 0.56 },
  range: { color: 0xf5ae80, opacity: 0.50 },
  aoe: { color: 0xffcf4d, opacity: 0.78 },
  hazard: { color: 0xff4518, opacity: 0.74 },
  active: { color: 0x6ae89c, opacity: 0.72 },
  hover: { color: 0xffffff, opacity: 0.85 },
};

export function tileKey(gx: number, gz: number): string {
  return `${gx},${gz}`;
}

export function manhattan(a: GridCoord, b: GridCoord): number {
  return Math.abs(a.gx - b.gx) + Math.abs(a.gz - b.gz);
}

/** Creates a crisp 32×32 pixel-art tactical tile texture with bevel & corner brackets. */
function makePixelTileTexture(striped: boolean): THREE.CanvasTexture {
  const c = document.createElement('canvas');
  c.width = 32;
  c.height = 32;
  const ctx = c.getContext('2d')!;
  ctx.clearRect(0, 0, 32, 32);

  // Inner soft fill
  ctx.fillStyle = striped ? 'rgba(255,255,255,0.48)' : 'rgba(255,255,255,0.16)';
  ctx.fillRect(2, 2, 28, 28);

  if (striped) {
    // Diagonal warning stripes for Boss telegraphed hazard tiles
    ctx.fillStyle = 'rgba(255,255,255,0.92)';
    for (let i = -32; i < 64; i += 8) {
      ctx.beginPath();
      ctx.moveTo(i, 2);
      ctx.lineTo(i + 4, 2);
      ctx.lineTo(i - 24, 30);
      ctx.lineTo(i - 28, 30);
      ctx.closePath();
      ctx.fill();
    }
  }

  // Crisp outer 1px border
  ctx.strokeStyle = 'rgba(255,255,255,0.75)';
  ctx.lineWidth = 2;
  ctx.strokeRect(1, 1, 30, 30);

  // Bright 4px corner brackets
  ctx.fillStyle = '#ffffff';
  const corners = [
    [1, 1],
    [25, 1],
    [1, 25],
    [25, 25],
  ];
  for (const [cx, cy] of corners) {
    ctx.fillRect(cx, cy, 6, 2);
    ctx.fillRect(cx, cy, 2, 6);
  }

  const tex = new THREE.CanvasTexture(c);
  tex.minFilter = THREE.NearestFilter;
  tex.magFilter = THREE.NearestFilter;
  tex.generateMipmaps = false;
  return tex;
}

/** Pixel chevrons follow the actual affected cells of a line skill. */
function makeLineStamp(direction: number): THREE.CanvasTexture {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = 32;
  const ctx = canvas.getContext('2d')!;
  ctx.translate(16, 16);
  ctx.rotate(direction * Math.PI / 2);
  ctx.fillStyle = '#152332';
  ctx.fillRect(-16, -3, 32, 6);
  ctx.fillRect(-1, -6, 5, 12);
  ctx.fillStyle = '#9edfff';
  ctx.fillRect(-16, -1, 32, 2);
  ctx.fillStyle = '#fff3cc';
  ctx.fillRect(-2, -6, 3, 3);
  ctx.fillRect(1, -4, 3, 3);
  ctx.fillRect(4, -2, 3, 4);
  ctx.fillRect(1, 1, 3, 3);
  ctx.fillRect(-2, 3, 3, 3);
  ctx.strokeStyle = '#f9ddb3';
  ctx.strokeRect(-15.5, -15.5, 31, 31);
  const tex = new THREE.CanvasTexture(canvas);
  tex.magFilter = tex.minFilter = THREE.NearestFilter;
  tex.generateMipmaps = false;
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function makeEscortMark(flag: boolean): THREE.CanvasTexture {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = 16;
  const ctx = canvas.getContext('2d')!;
  if (flag) {
    ctx.fillStyle = '#473023';
    ctx.fillRect(2, 0, 3, 16);
    ctx.fillRect(5, 1, 9, 6);
    ctx.fillStyle = '#e9bd72';
    ctx.fillRect(3, 0, 1, 16);
    ctx.fillStyle = '#fff5ce';
    ctx.fillRect(5, 2, 8, 3);
    ctx.fillRect(5, 5, 5, 1);
  } else {
    for (const [x, y] of [[2, 2], [9, 6]]) {
      ctx.fillStyle = '#6a4026';
      ctx.fillRect(x, y, 5, 8);
      ctx.fillStyle = '#ffcf74';
      ctx.fillRect(x + 1, y + 1, 3, 2);
      ctx.fillRect(x + 1, y + 4, 3, 3);
    }
  }
  const tex = new THREE.CanvasTexture(canvas);
  tex.magFilter = tex.minFilter = THREE.NearestFilter;
  tex.generateMipmaps = false;
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

/** Paired light/dark chevrons leave the centre free for movement and escort glyphs. */
function makeWardenStamp(): THREE.MeshBasicMaterial {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = 32;
  const ctx = canvas.getContext('2d')!;
  for (let side = 0; side < 4; side++) {
    ctx.save();
    ctx.translate(16, 16);
    ctx.rotate(side * Math.PI / 2);
    ctx.fillStyle = '#302027';
    ctx.fillRect(-13, -15, 26, 6);
    ctx.fillRect(-14, -13, 5, 4);
    ctx.fillStyle = '#fff0aa';
    for (let x = -11; x < 10; x += 8) {
      ctx.fillRect(x, -14, 5, 2);
      ctx.fillRect(x + 2, -12, 5, 2);
    }
    ctx.restore();
  }
  const map = new THREE.CanvasTexture(canvas);
  map.minFilter = map.magFilter = THREE.NearestFilter;
  map.generateMipmaps = false;
  map.colorSpace = THREE.SRGBColorSpace;
  return new THREE.MeshBasicMaterial({ map, transparent: true, depthWrite: false, toneMapped: false });
}

export class TacticsGrid {
  readonly group = new THREE.Group();
  private readonly cells = new Map<string, TileCell>();
  private readonly deepWater = new Set<string>();
  private borderCrossing = false;
  private pickHeights = [0];
  private readonly tileGeo: THREE.PlaneGeometry;
  private readonly normalTex: THREE.CanvasTexture;
  private readonly lineTextures = [0, 1, 2, 3].map(makeLineStamp);
  private lineDirection: number | null = null;
  private readonly wardenMarks = new THREE.Group();
  private wardenStamp: THREE.MeshBasicMaterial | null = null;
  private readonly hazardTex: THREE.CanvasTexture;
  private readonly activeRing: THREE.Mesh;
  private readonly pathGroup = new THREE.Group();
  private readonly trapGroup = new THREE.Group();
  private readonly escortGroup = new THREE.Group();
  private readonly cueMaterials = new Map<EscortCue, THREE.SpriteMaterial>();
  private readonly cueSprite = new THREE.Sprite();
  private readonly footprintTex = makeEscortMark(false);
  private readonly footprintMat = new THREE.MeshBasicMaterial({ map: this.footprintTex, transparent: true, depthWrite: false });
  private readonly flagTex = makeEscortMark(true);
  private readonly flagMat = new THREE.SpriteMaterial({ map: this.flagTex, transparent: true, depthWrite: false });
  private readonly dotGeo: THREE.OctahedronGeometry;
  private readonly dotMat: THREE.MeshBasicMaterial;
  private readonly raycaster = new THREE.Raycaster();
  private readonly groundPlane = new THREE.Plane(new THREE.Vector3(0, 1, 0), 0);
  private readonly invMatrix = new THREE.Matrix4();
  private readonly hitPoint = new THREE.Vector3();

  private hazardKeys = new Set<string>();
  private moveKeys = new Set<string>();
  private rangeKeys = new Set<string>();
  private aoeKeys = new Set<string>();
  private activeKey: string | null = null;
  private hoverKey: string | null = null;

  constructor() {
    this.group.visible = false;
    this.tileGeo = new THREE.PlaneGeometry(TILE_SIZE * 0.92, TILE_SIZE * 0.92);
    this.tileGeo.rotateX(-Math.PI / 2);
    this.normalTex = makePixelTileTexture(false);
    this.hazardTex = makePixelTileTexture(true);

    // Glowing octagonal selection ring under active unit
    const ringGeo = new THREE.RingGeometry(0.62, 0.82, 8);
    ringGeo.rotateX(-Math.PI / 2);
    const ringMat = new THREE.MeshBasicMaterial({
      color: 0xecc453,
      transparent: true,
      opacity: 0.92,
      side: THREE.DoubleSide,
      depthWrite: false,
    });
    this.activeRing = new THREE.Mesh(ringGeo, ringMat);
    this.activeRing.position.y = 0.1;
    this.activeRing.visible = false;
    this.group.add(this.activeRing);

    this.dotGeo = new THREE.OctahedronGeometry(0.18, 0);
    this.dotMat = new THREE.MeshBasicMaterial({ color: 0x8ad8ff });
    this.group.add(this.pathGroup, this.wardenMarks);
    this.group.add(this.trapGroup);
    this.group.add(this.escortGroup, this.cueSprite);
    this.cueSprite.visible = false;
    this.cueSprite.scale.setScalar(.79);
    this.cueSprite.renderOrder = 8;
    this.cueSprite.material.dispose();
  }

  /** Builds the circular tactical board from arena radius & pillar obstacles. */
  build(playRadius: number, obstacles: readonly Obstacle[], borderCrossing = false): void {
    this.clearMeshes();
    this.deepWater.clear();
    this.borderCrossing = borderCrossing;
    const pickHeights = new Set<number>();
    const maxR = Math.min(playRadius - 0.3, (GRID_HALF + 0.35) * TILE_SIZE);

    for (let gz = -GRID_HALF; gz <= GRID_HALF; gz++) {
      for (let gx = -GRID_HALF; gx <= GRID_HALF; gx++) {
        const wx = gx * TILE_SIZE;
        const wz = gz * TILE_SIZE;
        if (Math.hypot(wx, wz) > maxR) continue;
        const key = tileKey(gx, gz);
        if (borderCrossing && getBorderTile(gx, gz) === 'water') {
          this.deepWater.add(key);
          continue;
        }

        let isPillar = false;
        for (const ob of obstacles) {
          if (Math.hypot(wx - ob.x, wz - ob.z) < ob.r + TILE_SIZE * 0.35) {
            isPillar = true;
            break;
          }
        }

        const mat = new THREE.MeshBasicMaterial({
          map: this.normalTex,
          color: isPillar ? 0x6b4a3a : STATE_COLORS.none.color,
          transparent: true,
          opacity: isPillar ? 0.14 : STATE_COLORS.none.opacity,
          depthWrite: false,
          side: THREE.DoubleSide,
        });
        const mesh = new THREE.Mesh(this.tileGeo, mat);
        mesh.position.set(wx, this.surfaceY(gx, gz) + 0.06, wz);
        pickHeights.add(borderCrossing ? mesh.position.y : 0);
        this.group.add(mesh);

        this.cells.set(key, {
          gx,
          gz,
          walkable: !isPillar,
          isPillar,
          worldX: wx,
          worldZ: wz,
          mesh,
          mat,
        });
      }
    }
    this.pickHeights = [...pickHeights].sort((a, b) => b - a);
  }

  setVisible(on: boolean): void {
    this.group.visible = on;
    if (!on) {
      this.activeRing.visible = false;
      this.setPreviewPath([]);
    }
  }

  hasTile(gx: number, gz: number): boolean {
    return this.cells.has(tileKey(gx, gz));
  }

  isWalkable(gx: number, gz: number): boolean {
    return !!this.cells.get(tileKey(gx, gz))?.walkable;
  }

  isPillar(gx: number, gz: number): boolean {
    return !!this.cells.get(tileKey(gx, gz))?.isPillar;
  }

  get isBorderCrossing(): boolean {
    return this.borderCrossing;
  }

  isDeepWater(gx: number, gz: number): boolean {
    return this.deepWater.has(tileKey(gx, gz));
  }

  /** A single push or pull step cannot cut a diagonal across a river corner. */
  crossesDeepWater(from: GridCoord, to: GridCoord): boolean {
    if (!this.borderCrossing) return false;
    if (this.isDeepWater(to.gx, to.gz)) return true;
    return from.gx !== to.gx && from.gz !== to.gz &&
      (this.isDeepWater(from.gx, to.gz) || this.isDeepWater(to.gx, from.gz));
  }

  private surfaceY(gx: number, gz: number): number {
    return this.borderCrossing ? borderSurfaceY(gx, gz) : 0;
  }

  gridToWorld(gx: number, gz: number, out = new THREE.Vector3()): THREE.Vector3 {
    return out.set(gx * TILE_SIZE, this.surfaceY(gx, gz), gz * TILE_SIZE);
  }

  setEscortRoute(remaining: readonly GridCoord[]): void {
    this.escortGroup.clear();
    this.cueSprite.visible = false;
    for (const [i, tile] of remaining.entries()) {
      const prints = new THREE.Mesh(this.tileGeo, this.footprintMat);
      this.gridToWorld(tile.gx, tile.gz, prints.position);
      prints.position.y += 0.13;
      prints.scale.setScalar(i === 0 ? 0.84 : 0.63);
      prints.renderOrder = 2;
      this.escortGroup.add(prints);
      if (i === remaining.length - 1 && !this.borderCrossing) {
        const flag = new THREE.Sprite(this.flagMat);
        flag.position.copy(prints.position);
        flag.position.x += TILE_SIZE * 0.33;
        flag.center.set(0.25, 0);
        flag.scale.setScalar(1.2);
        this.escortGroup.add(flag);
      }
    }
  }

  setEscortCue(cue: EscortCue | null, mia: GridCoord, next?: GridCoord): void {
    this.cueSprite.visible = cue !== null;
    if (!cue) return;
    let material = this.cueMaterials.get(cue);
    if (!material) {
      material = makeCueMaterial(cue);
      this.cueMaterials.set(cue, material);
    }
    this.cueSprite.material = material;
    const tile = cue === 'blocked' && next ? next : mia;
    this.gridToWorld(tile.gx, tile.gz, this.cueSprite.position);
    this.cueSprite.position.y += cue === 'blocked' ? .6 : 1.85;
  }

  /** Renders glowing 3D terrain trap markers (lava fissure, frost rune, starlight pad). */
  setTraps(traps: readonly TileTrap[]): void {
    this.clearTraps();
    for (const trap of traps) {
      if (this.isDeepWater(trap.gx, trap.gz)) continue;
      const holder = new THREE.Group();
      this.gridToWorld(trap.gx, trap.gz, holder.position);
      holder.position.y += 0.09;
      const color =
        trap.kind === 'lava' ? 0xff521b : trap.kind === 'frost_rune' ? 0x5ee0ff : 0xecc453;
      const opacity = trap.used ? 0.16 : 0.85;

      const ringGeo = new THREE.RingGeometry(0.42, 0.66, trap.kind === 'frost_rune' ? 6 : 8);
      ringGeo.rotateX(-Math.PI / 2);
      const ringMat = new THREE.MeshBasicMaterial({
        color,
        transparent: true,
        opacity,
        side: THREE.DoubleSide,
        depthWrite: false,
      });
      const ring = new THREE.Mesh(ringGeo, ringMat);
      holder.add(ring);

      if (!trap.used) {
        const gemGeo =
          trap.kind === 'lava'
            ? new THREE.ConeGeometry(0.16, 0.36, 5)
            : new THREE.OctahedronGeometry(0.17, 0);
        const gemMat = new THREE.MeshBasicMaterial({ color, transparent: true, opacity: 0.92 });
        const gem = new THREE.Mesh(gemGeo, gemMat);
        gem.position.y = 0.28;
        gem.name = 'trapGem';
        holder.add(gem);
      }
      this.trapGroup.add(holder);
    }
  }

  private clearTraps(): void {
    while (this.trapGroup.children.length > 0) {
      const child = this.trapGroup.children[0];
      this.trapGroup.remove(child);
      child.traverse((obj) => {
        const m = obj as THREE.Mesh;
        if (!m.isMesh) return;
        m.geometry.dispose();
        for (const mat of Array.isArray(m.material) ? m.material : [m.material]) mat.dispose();
      });
    }
  }

  /** Renders glowing 3D stepping diamonds along the hovered BFS move path. */
  setPreviewPath(path: GridCoord[]): void {
    while (this.pathGroup.children.length > 0) {
      this.pathGroup.remove(this.pathGroup.children[0]);
    }
    if (path.length <= 1) return;
    for (let i = 1; i < path.length; i++) {
      if (this.isDeepWater(path[i].gx, path[i].gz)) break;
      const m = new THREE.Mesh(this.dotGeo, this.dotMat);
      const isLast = i === path.length - 1;
      this.gridToWorld(path[i].gx, path[i].gz, m.position);
      m.position.y += isLast ? 0.34 : 0.22;
      m.scale.setScalar(isLast ? 1.45 : 0.9);
      this.pathGroup.add(m);
    }
  }

  /** Raycasts screen NDC coordinates onto the tactical grid in local island space. */
  pickTile(ndcX: number, ndcY: number, camera: THREE.Camera): GridCoord | null {
    if (!this.group.visible) return null;
    this.raycaster.setFromCamera(new THREE.Vector2(ndcX, ndcY), camera);
    this.group.updateWorldMatrix(true, false);
    this.invMatrix.copy(this.group.matrixWorld).invert();
    const localRay = this.raycaster.ray.clone().applyMatrix4(this.invMatrix);
    for (const height of this.pickHeights) {
      this.groundPlane.constant = -height;
      if (!localRay.intersectPlane(this.groundPlane, this.hitPoint)) continue;
      const gx = Math.round(this.hitPoint.x / TILE_SIZE);
      const gz = Math.round(this.hitPoint.z / TILE_SIZE);
      const cell = this.cells.get(tileKey(gx, gz));
      if (cell && (!this.borderCrossing || cell.mesh.position.y === height)) return { gx, gz };
    }
    return null;
  }

  /** BFS reachable tiles within `moveRange`, avoiding pillars and `blockedKeys`. */
  getReachable(start: GridCoord, moveRange: number, blockedKeys: Set<string>): Map<string, GridCoord[]> {
    const paths = new Map<string, GridCoord[]>();
    const startK = tileKey(start.gx, start.gz);
    paths.set(startK, [start]);
    const queue: Array<{ gx: number; gz: number; dist: number }> = [{ gx: start.gx, gz: start.gz, dist: 0 }];
    const dirs = [
      [1, 0],
      [-1, 0],
      [0, 1],
      [0, -1],
    ];

    while (queue.length > 0) {
      const cur = queue.shift()!;
      if (cur.dist >= moveRange) continue;
      const curPath = paths.get(tileKey(cur.gx, cur.gz))!;
      for (const [dx, dz] of dirs) {
        const nx = cur.gx + dx;
        const nz = cur.gz + dz;
        const nk = tileKey(nx, nz);
        if (paths.has(nk)) continue;
        if (!this.isWalkable(nx, nz)) continue;
        if (blockedKeys.has(nk)) continue;
        paths.set(nk, [...curPath, { gx: nx, gz: nz }]);
        queue.push({ gx: nx, gz: nz, dist: cur.dist + 1 });
      }
    }
    paths.delete(startK);
    return paths;
  }

  /** Returns all walkable tiles within Manhattan [minR, maxR] of origin. */
  getTilesInRange(origin: GridCoord, minR: number, maxR: number): GridCoord[] {
    const out: GridCoord[] = [];
    for (const cell of this.cells.values()) {
      if (!cell.walkable) continue;
      const d = Math.abs(cell.gx - origin.gx) + Math.abs(cell.gz - origin.gz);
      if (d >= minR && d <= maxR) out.push({ gx: cell.gx, gz: cell.gz });
    }
    return out;
  }

  /** Computes AOE tiles affected by a skill cast from `origin` toward `target`. */
  getSkillAoe(
    origin: GridCoord,
    target: GridCoord,
    shape: 'single' | 'line' | 'cross' | 'diamond' | 'around_self',
    size: number,
  ): GridCoord[] {
    const out: GridCoord[] = [];
    const addIfValid = (gx: number, gz: number) => {
      if (this.isWalkable(gx, gz)) out.push({ gx, gz });
    };

    if (shape === 'single') {
      addIfValid(target.gx, target.gz);
    } else if (shape === 'line') {
      const dx = target.gx - origin.gx;
      const dz = target.gz - origin.gz;
      let sx = 0;
      let sz = 0;
      if (Math.abs(dx) >= Math.abs(dz)) sx = dx >= 0 ? 1 : -1;
      else sz = dz >= 0 ? 1 : -1;
      for (let i = 1; i <= size; i++) {
        const gx = origin.gx + sx * i;
        const gz = origin.gz + sz * i;
        if (this.isPillar(gx, gz)) break;
        addIfValid(gx, gz);
      }
    } else if (shape === 'cross') {
      addIfValid(target.gx, target.gz);
      for (let i = 1; i <= size; i++) {
        addIfValid(target.gx + i, target.gz);
        addIfValid(target.gx - i, target.gz);
        addIfValid(target.gx, target.gz + i);
        addIfValid(target.gx, target.gz - i);
      }
    } else if (shape === 'diamond' || shape === 'around_self') {
      const center = shape === 'around_self' ? origin : target;
      for (let dz = -size; dz <= size; dz++) {
        for (let dx = -size; dx <= size; dx++) {
          if (Math.abs(dx) + Math.abs(dz) <= size) {
            addIfValid(center.gx + dx, center.gz + dz);
          }
        }
      }
    }
    return out;
  }

  setWardenTargets(tiles: readonly GridCoord[]): void {
    this.wardenMarks.clear();
    if (!tiles.length) return;
    this.wardenStamp ??= makeWardenStamp();
    for (const tile of tiles) {
      const mark = new THREE.Mesh(this.tileGeo, this.wardenStamp);
      this.gridToWorld(tile.gx, tile.gz, mark.position);
      mark.position.y += .16;
      mark.renderOrder = 3;
      this.wardenMarks.add(mark);
    }
  }

  setHighlights(opts: {
    move?: Iterable<string>;
    range?: Iterable<string>;
    aoe?: Iterable<string>;
    hazard?: Iterable<string>;
    active?: string | null;
    hover?: string | null;
    lineDirection?: number;
  }): void {
    if (opts.aoe !== undefined) this.lineDirection = opts.lineDirection ?? null;
    if (opts.move !== undefined) this.moveKeys = new Set(opts.move);
    if (opts.range !== undefined) this.rangeKeys = new Set(opts.range);
    if (opts.aoe !== undefined) this.aoeKeys = new Set(opts.aoe);
    if (opts.hazard !== undefined) this.hazardKeys = new Set(opts.hazard);
    if (opts.active !== undefined) this.activeKey = opts.active;
    if (opts.hover !== undefined) this.hoverKey = opts.hover;

    if (this.activeKey && this.cells.has(this.activeKey)) {
      const c = this.cells.get(this.activeKey)!;
      this.activeRing.position.set(c.worldX, c.mesh.position.y + 0.04, c.worldZ);
      this.activeRing.visible = true;
    } else {
      this.activeRing.visible = false;
    }
  }

  updateVisuals(t: number): void {
    if (!this.group.visible) return;
    const pulse = 0.85 + 0.15 * Math.sin(t * 5.0);
    const hazardPulse = 0.74 + 0.26 * Math.sin(t * 7.8);

    if (this.activeRing.visible) {
      this.activeRing.rotation.y = t * 1.4;
      const s = 0.96 + 0.06 * Math.sin(t * 5.5);
      this.activeRing.scale.set(s, 1, s);
    }

    for (let i = 0; i < this.pathGroup.children.length; i++) {
      const m = this.pathGroup.children[i];
      m.rotation.y = t * 3.5 + i * 0.6;
    }

    for (let i = 0; i < this.trapGroup.children.length; i++) {
      const holder = this.trapGroup.children[i];
      const gem = holder.getObjectByName('trapGem');
      if (gem) {
        gem.rotation.y = t * 2.4 + i;
        gem.position.y = 0.26 + Math.sin(t * 4.2 + i) * 0.08;
      }
    }

    for (const [key, cell] of this.cells) {
      if (cell.isPillar) {
        cell.mat.color.setHex(0x6b4a3a);
        cell.mat.opacity = 0.14;
        continue;
      }
      const isHazard = this.hazardKeys.has(key);
      let st: TileState = 'none';
      if (key === this.hoverKey) st = 'hover';
      else if (this.aoeKeys.has(key)) st = 'aoe';
      else if (isHazard && !(this.wardenMarks.children.length && this.moveKeys.has(key))) st = 'hazard';
      else if (this.rangeKeys.has(key)) st = 'range';
      else if (this.moveKeys.has(key)) st = 'move';
      else if (key === this.activeKey) st = 'active';

      const line = this.lineDirection !== null && this.aoeKeys.has(key) && !isHazard
        ? this.lineTextures[this.lineDirection] : null;
      const wantTex = isHazard ? this.hazardTex : line ?? this.normalTex;
      if (cell.mat.map !== wantTex) {
        cell.mat.map = wantTex;
        cell.mat.needsUpdate = true;
      }

      const cfg = STATE_COLORS[st];
      cell.mat.color.setHex(line ? 0xffffff : cfg.color);
      let intensity = pulse;
      if (st === 'none') intensity = 1;
      if (st === 'hazard') intensity = this.wardenMarks.children.length ? 1 : hazardPulse;
      cell.mat.opacity = line ? .95 : cfg.opacity * intensity;
    }
  }

  private clearMeshes(): void {
    for (const cell of this.cells.values()) {
      this.group.remove(cell.mesh);
      cell.mat.dispose();
    }
    this.cells.clear();
  }

  dispose(): void {
    this.clearMeshes();
    this.clearTraps();
    this.setPreviewPath([]);
    this.tileGeo.dispose();
    this.normalTex.dispose();
    for (const texture of this.lineTextures) texture.dispose();
    this.hazardTex.dispose();
    this.wardenStamp?.map?.dispose();
    this.wardenStamp?.dispose();
    this.wardenMarks.clear();
    this.dotGeo.dispose();
    this.dotMat.dispose();
    this.escortGroup.clear();
    for (const material of this.cueMaterials.values()) {
      material.map?.dispose();
      material.dispose();
    }
    this.footprintTex.dispose();
    this.footprintMat.dispose();
    this.flagTex.dispose();
    this.flagMat.dispose();
    (this.activeRing.geometry as THREE.BufferGeometry).dispose();
    (this.activeRing.material as THREE.Material).dispose();
  }
}
