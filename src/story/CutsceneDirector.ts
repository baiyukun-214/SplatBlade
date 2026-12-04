import * as THREE from 'three';
import type { HdGlbActor } from '../world/HdGlbActor';
import type { CutsceneCue, StoryActorId } from './StoryData';

export interface StoryActor {
  root: THREE.Group;
  hdGlb: HdGlbActor | null;
}

type Cast = Partial<Record<StoryActorId, StoryActor | null>>;

interface StagedActor {
  actor: StoryActor;
  position: THREE.Vector3;
  rotation: THREE.Euler;
  visible: boolean;
  facing?: number;
  lookAt?: StoryActorId;
  step?: { from: THREE.Vector3; to: THREE.Vector3; duration: number; elapsed: number };
}

export class CutsceneDirector {
  private readonly cast = new Map<StoryActorId, StagedActor>();
  private cues: CutsceneCue[] = [];
  private time = 0;
  private readonly gaze = new THREE.Vector3();

  constructor(
    private readonly onCue: (cue: Extract<CutsceneCue, { kind: 'flash' | 'music' | 'sound' }>) => void,
    private readonly floorY: (x: number, z: number) => number,
  ) {}

  begin(cast: Cast, marks?: Partial<Record<StoryActorId, readonly [number, number]>>): void {
    this.end();
    for (const id of Object.keys(cast) as StoryActorId[]) {
      const actor = cast[id];
      if (!actor) continue;
      const { root } = actor;
      this.cast.set(id, { actor, position: root.position.clone(), rotation: root.rotation.clone(), visible: root.visible });
      const mark = marks?.[id];
      if (mark) {
        const [x, z] = mark;
        root.position.set(x, this.floorY(x, z), z);
        root.rotation.y = id === 'boss' || (id === 'silas' && z < 0) ? Math.PI : 0;
        root.visible = true;
        actor.hdGlb?.playPose('idle', true);
      }
    }
  }

  playLine(cues: readonly CutsceneCue[] = []): void {
    for (const entry of this.cast.values()) {
      if (entry.step) entry.actor.hdGlb?.playPose('idle');
      entry.step = undefined;
    }
    this.cues = [...cues].sort((a, b) => (a.at ?? 0) - (b.at ?? 0));
    this.time = 0;
    this.update(0);
  }

  update(dt: number): void {
    this.time += dt;
    while (this.cues.length > 0 && (this.cues[0].at ?? 0) <= this.time) {
      this.apply(this.cues.shift()!);
    }
    for (const { actor, step, facing, lookAt } of this.cast.values()) {
      const { root, hdGlb } = actor;
      if (facing !== undefined) {
        const delta = Math.atan2(Math.sin(facing - root.rotation.y), Math.cos(facing - root.rotation.y));
        root.rotation.y += delta * (1 - Math.exp(-12 * dt));
      }
      if (step && step.elapsed < step.duration) {
        step.elapsed = Math.min(step.duration, step.elapsed + dt);
        root.position.lerpVectors(step.from, step.to, THREE.MathUtils.smoothstep(step.elapsed, 0, step.duration));
        root.position.y = this.floorY(root.position.x, root.position.z);
        if (step.elapsed === step.duration) hdGlb?.playPose('idle');
      }
      if (lookAt) {
        const target = this.cast.get(lookAt)?.actor;
        if (target) hdGlb?.setGaze((target.hdGlb?.sockets.head ?? target.root).getWorldPosition(this.gaze));
      }
      if (root.visible) hdGlb?.update(dt);
    }
  }

  end(): void {
    this.cues = [];
    for (const { actor, position, rotation, visible } of this.cast.values()) {
      actor.root.position.copy(position);
      actor.root.rotation.copy(rotation);
      actor.root.visible = visible;
      actor.hdGlb?.setGaze(null);
      actor.hdGlb?.playPose('idle', true);
    }
    this.cast.clear();
  }

  private apply(cue: CutsceneCue): void {
    if (cue.kind === 'flash' || cue.kind === 'music' || cue.kind === 'sound') {
      this.onCue(cue);
      return;
    }
    const entry = this.cast.get(cue.actor);
    if (!entry?.actor.root.visible) return;
    if (cue.kind === 'pose') {
      entry.actor.hdGlb?.playPose(cue.pose, true);
      return;
    }
    const targetId = cue.kind === 'face' ? cue.target : cue.toward;
    const target = this.cast.get(targetId)?.actor.root;
    if (!target?.visible) return;
    const from = entry.actor.root.position;
    const direction = target.position.clone().sub(from).setY(0);
    if (direction.lengthSq() < 1e-5) return;
    entry.facing = Math.atan2(-direction.x, -direction.z);
    entry.lookAt = targetId;
    if (cue.kind === 'step') {
      entry.step = {
        from: from.clone(),
        to: from.clone().addScaledVector(direction.normalize(), THREE.MathUtils.clamp(cue.meters, -2, 2)),
        elapsed: 0,
        duration: Math.max(0.15, cue.duration ?? 0.6),
      };
      entry.actor.hdGlb?.playPose(cue.meters < 0 ? 'backstep' : 'walk');
    }
  }
}
