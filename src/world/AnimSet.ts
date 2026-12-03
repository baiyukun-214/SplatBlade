// Maps what an entity is doing (idle, run, slash, ...) onto the clips its
// model actually has. A pose the model has no clip for reports false, so the
// entity falls back to its procedural motion for that pose only.

import type { Rig } from './Rig';

export interface ClipChoice {
  /** Matched against the clip names in order; the first pattern with a hit decides. */
  clip: RegExp | readonly RegExp[];
  /** Locomotion repeats (the default); an action plays once and holds its last frame. */
  loop?: boolean;
  /** Time scale: 1 is the recorded speed. */
  speed?: number;
  /** Where to start, in clip seconds: trims a long wind-up. */
  start?: number;
  /** Seconds of cross-fade into the clip. */
  fade?: number;
}

export class AnimSet {
  private active: string | null = null;
  private instance = -1;
  private speed = 1;

  constructor(private readonly rig: Rig, private readonly poses: Readonly<Record<string, ClipChoice>>) {}

  /** The pose whose clip is playing, or null when the last pose asked for had no clip. */
  get current(): string | null { return this.active; }
  /** True when the action playing now has run to its end. */
  get finished(): boolean { return this.rig.finished; }

  /**
   * Makes sure the clip for `pose` is playing. `instance` tells repeated
   * actions apart, so each new slash restarts its clip; `speed` overrides
   * the pose's own. Returns false when the model has no clip for the pose.
   */
  pose(pose: string, instance = 0, speed?: number): boolean {
    const choice = this.poses[pose];
    const patterns: readonly RegExp[] | undefined = choice && (choice.clip instanceof RegExp ? [choice.clip] : choice.clip);
    // patterns come in order of preference, the clips in no particular order
    const name = patterns?.map((pattern) => this.rig.clips.find((clip) => pattern.test(clip))).find(Boolean);
    if (!choice || !name) {
      this.active = null;
      return false;
    }
    const rate = speed ?? choice.speed ?? 1;
    const once = choice.loop === false;
    if (this.active === pose && (!once || this.instance === instance)) {
      if (rate !== this.speed) this.rig.setSpeed(rate);
      this.speed = rate;
      return true;
    }
    this.rig.play(name, { loop: !once, speed: rate, start: choice.start, fade: choice.fade });
    this.active = pose;
    this.instance = instance;
    this.speed = rate;
    return true;
  }
}
