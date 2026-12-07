// Runtime manager for the 7 enterable cutaway interior dioramas of Dawnstar Citadel
// (tavern, archive, armory, barracks, manor, market, cottage).
// Handles lazy .dio loading, HD-2D NPC spawning with day/night schedules,
// ambient chatter bubbles, glowing chest/egg/door markers, and [F] interactions.

import * as THREE from 'three';
import {
  INTERIOR_SPECS,
  type InteriorChestSpec,
  type InteriorEasterEggSpec,
  type InteriorId,
  type InteriorNpcSpawn,
  type InteriorSpec,
} from '../authoring/interiors';
import type { Obstacle } from '../authoring/arena';
import type { TimeOfDay } from './WorldClock';
import { loadArena, type Arena } from './Arena';
import { tryLoadHdGlbActor, type HdGlbActor } from './HdGlbActor';

export type InteriorInteractTarget =
  | { kind: 'exit'; prompt: string }
  | { kind: 'npc'; npc: InteriorNpcSpawn; prompt: string }
  | { kind: 'chest'; chest: InteriorChestSpec; prompt: string }
  | { kind: 'easter_egg'; egg: InteriorEasterEggSpec; prompt: string };

interface ActiveNpcEntry {
  spec: InteriorNpcSpawn;
  actor: HdGlbActor;
  chatterCd: number;
}

export class InteriorManager {
  readonly group = new THREE.Group();
  private readonly dioCache = new Map<InteriorId, Arena>();
  private readonly markerGroup = new THREE.Group();
  private readonly npcGroup = new THREE.Group();
  private activeId: InteriorId | null = null;
  private activeArena: Arena | null = null;
  private activeNpcs: ActiveNpcEntry[] = [];
  private chestRings = new Map<string, THREE.Mesh>();
  private pulseMeshes: THREE.Mesh[] = [];
  private loadToken = 0;

  constructor() {
    this.group.name = 'InteriorDioramaRoot';
    this.group.visible = false;
    this.group.add(this.markerGroup);
    this.group.add(this.npcGroup);
  }

  get currentId(): InteriorId | null {
    return this.activeId;
  }

  get currentSpec(): InteriorSpec | null {
    return this.activeId ? INTERIOR_SPECS[this.activeId] : null;
  }

  get active(): boolean {
    return this.activeId !== null;
  }

  /** Finds an enterable building doorway in Dawnstar Citadel near `playerPos`. */
  findExteriorDoorNear(playerPos: THREE.Vector3, radius = 2.6): InteriorSpec | null {
    for (const spec of Object.values(INTERIOR_SPECS)) {
      const d = Math.hypot(playerPos.x - spec.exteriorDoorPos.x, playerPos.z - spec.exteriorDoorPos.z);
      if (d <= radius) return spec;
    }
    return null;
  }

  async enter(
    id: InteriorId,
    timeOfDay: TimeOfDay,
    openedChests: readonly string[],
  ): Promise<InteriorSpec | null> {
    const token = ++this.loadToken;
    this.leave();
    this.loadToken = token;

    const spec = INTERIOR_SPECS[id];
    let arena = this.dioCache.get(id);
    if (!arena) {
      try {
        arena = await loadArena(`/models/interiors/${id}.dio`);
        this.dioCache.set(id, arena);
      } catch {
        return null;
      }
    }
    if (token !== this.loadToken) return null;

    this.activeId = id;
    this.activeArena = arena;
    this.group.add(arena.mesh);
    this.group.visible = true;

    this.buildMarkers(spec, openedChests);
    await this.spawnNpcs(spec, timeOfDay, token);
    if (token !== this.loadToken) return null;
    return spec;
  }

  leave(): void {
    this.loadToken++;
    if (this.activeArena) {
      this.group.remove(this.activeArena.mesh);
      this.activeArena = null;
    }
    for (const entry of this.activeNpcs) {
      entry.actor.dispose();
    }
    this.activeNpcs = [];
    this.npcGroup.clear();
    this.clearMarkers();
    this.activeId = null;
    this.group.visible = false;
  }

  getBounds(): { playRadius: number; obstacles: readonly Obstacle[] } {
    const spec = this.currentSpec;
    if (!spec) return { playRadius: 5, obstacles: [] };
    // Box-clamp obstacles around room edges are handled via clampToRoom; return interior obstacles here.
    return {
      playRadius: Math.hypot(spec.halfW, spec.halfD),
      obstacles: spec.obstacles,
    };
  }

  clampToRoom(pos: THREE.Vector3): void {
    const spec = this.currentSpec;
    if (!spec) return;
    const margin = 0.65;
    pos.x = THREE.MathUtils.clamp(pos.x, -spec.halfW + margin, spec.halfW - margin);
    pos.z = THREE.MathUtils.clamp(pos.z, -spec.halfD + margin, spec.halfD - margin);
    pos.y = 0;
  }

  syncOpenedChests(openedChests: readonly string[]): void {
    for (const [id, ring] of this.chestRings) {
      ring.visible = !openedChests.includes(id);
    }
  }

  update(
    dt: number,
    t: number,
    playerPos: THREE.Vector3,
    timeOfDay: TimeOfDay,
    onChatter: (speaker: string, text: string) => void,
  ): void {
    if (!this.activeId) return;
    const isNight = timeOfDay === 'night';

    for (let i = 0; i < this.pulseMeshes.length; i++) {
      const m = this.pulseMeshes[i];
      if (!m.visible) continue;
      const s = 1 + 0.1 * Math.sin(t * 3.2 + i * 1.4);
      m.scale.set(s, s, 1);
    }

    for (const entry of this.activeNpcs) {
      const visible =
        !entry.spec.schedule ||
        entry.spec.schedule === 'always' ||
        (entry.spec.schedule === 'night' && isNight) ||
        (entry.spec.schedule === 'day' && !isNight);
      entry.actor.root.visible = visible;
      if (!visible) continue;
      entry.actor.update(dt);

      if (entry.chatterCd > 0) entry.chatterCd -= dt;
      const d = Math.hypot(playerPos.x - entry.spec.x, playerPos.z - entry.spec.z);
      if (d < 3.4 && entry.chatterCd <= 0 && entry.spec.chatter && entry.spec.chatter.length > 0) {
        const line = entry.spec.chatter[Math.floor(Math.random() * entry.spec.chatter.length)];
        onChatter(entry.spec.id, `${entry.spec.name}：${line}`);
        entry.chatterCd = 16;
      }
    }
  }

  findInteractNear(
    playerPos: THREE.Vector3,
    openedChests: readonly string[],
  ): InteriorInteractTarget | null {
    const spec = this.currentSpec;
    if (!spec) return null;

    if (Math.hypot(playerPos.x - spec.exitDoorPos.x, playerPos.z - spec.exitDoorPos.z) < 1.85) {
      return { kind: 'exit', prompt: `按 [F] 或点击 · 离开「${spec.name}」返回晨星王都` };
    }

    let nearestNpc: { entry: ActiveNpcEntry; d: number } | null = null;
    for (const entry of this.activeNpcs) {
      if (!entry.actor.root.visible) continue;
      const d = Math.hypot(playerPos.x - entry.spec.x, playerPos.z - entry.spec.z);
      if (d < 2.2 && (!nearestNpc || d < nearestNpc.d)) {
        nearestNpc = { entry, d };
      }
    }
    if (nearestNpc) {
      const npc = nearestNpc.entry.spec;
      return {
        kind: 'npc',
        npc,
        prompt: `按 [F] 或点击 · 与「${npc.name}（${npc.role}）」交谈`,
      };
    }

    let nearestChest: { chest: InteriorChestSpec; d: number } | null = null;
    for (const chest of spec.chests) {
      if (openedChests.includes(chest.id)) continue;
      const d = Math.hypot(playerPos.x - chest.x, playerPos.z - chest.z);
      if (d < 2.15 && (!nearestChest || d < nearestChest.d)) {
        nearestChest = { chest, d };
      }
    }
    if (nearestChest) {
      const chest = nearestChest.chest;
      return {
        kind: 'chest',
        chest,
        prompt: `按 [F] 或点击 · 开启「${chest.name}」`,
      };
    }

    let nearestEgg: { egg: InteriorEasterEggSpec; d: number } | null = null;
    for (const egg of spec.easterEggs) {
      const d = Math.hypot(playerPos.x - egg.x, playerPos.z - egg.z);
      if (d < 2.05 && (!nearestEgg || d < nearestEgg.d)) {
        nearestEgg = { egg, d };
      }
    }
    if (nearestEgg) {
      const egg = nearestEgg.egg;
      return {
        kind: 'easter_egg',
        egg,
        prompt: `按 [F] 或点击 · 调查「${egg.name}」`,
      };
    }

    return null;
  }

  private async spawnNpcs(spec: InteriorSpec, timeOfDay: TimeOfDay, token: number): Promise<void> {
    const isNight = timeOfDay === 'night';
    const loaded = await Promise.all(
      spec.npcs.map(async (npc) => {
        const height = npc.id === 'luna' ? 1.42 : npc.id === 'torin' || npc.id === 'renn' ? 1.98 : 1.84;
        const actor = await tryLoadHdGlbActor(npc.id, height);
        return actor ? { spec: npc, actor, chatterCd: 3.5 } : null;
      }),
    );
    if (token !== this.loadToken) {
      for (const item of loaded) item?.actor.dispose();
      return;
    }
    for (const item of loaded) {
      if (!item) continue;
      item.actor.root.position.set(item.spec.x, 0, item.spec.z);
      item.actor.root.rotation.y = item.spec.facingYaw;
      item.actor.root.visible =
        !item.spec.schedule ||
        item.spec.schedule === 'always' ||
        (item.spec.schedule === 'night' && isNight) ||
        (item.spec.schedule === 'day' && !isNight);
      this.npcGroup.add(item.actor.root);
      this.activeNpcs.push(item);
    }
  }

  private buildMarkers(spec: InteriorSpec, openedChests: readonly string[]): void {
    this.clearMarkers();
    const makeRing = (x: number, z: number, color: number, radius: number): THREE.Mesh => {
      const geo = new THREE.RingGeometry(radius * 0.72, radius, 24);
      const mat = new THREE.MeshBasicMaterial({
        color,
        transparent: true,
        opacity: 0.72,
        side: THREE.DoubleSide,
        depthWrite: false,
      });
      const mesh = new THREE.Mesh(geo, mat);
      mesh.rotation.x = -Math.PI / 2;
      mesh.position.set(x, 0.04, z);
      this.markerGroup.add(mesh);
      this.pulseMeshes.push(mesh);
      return mesh;
    };

    // Exit door ring (soft sky blue)
    makeRing(spec.exitDoorPos.x, spec.exitDoorPos.z, 0x7ee8ff, 0.78);

    // Chest rings (warm gold)
    for (const chest of spec.chests) {
      const ring = makeRing(chest.x, chest.z, 0xffd86b, 0.85);
      ring.visible = !openedChests.includes(chest.id);
      this.chestRings.set(chest.id, ring);
    }

    // Easter egg rings (subtle astral violet)
    for (const egg of spec.easterEggs) {
      makeRing(egg.x, egg.z, 0xc38bff, 0.65);
    }
  }

  private clearMarkers(): void {
    for (const m of this.pulseMeshes) {
      m.geometry.dispose();
      (m.material as THREE.Material).dispose();
    }
    this.markerGroup.clear();
    this.chestRings.clear();
    this.pulseMeshes = [];
  }

  dispose(): void {
    this.leave();
    for (const arena of this.dioCache.values()) {
      arena.mesh.dispose?.();
    }
    this.dioCache.clear();
  }
}
