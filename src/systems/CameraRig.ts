// The camera: a 2.5D diorama view that defaults to 45° from the +z side,
// with smooth orbit (Q/E or right-drag), wheel zoom, dash FOV punch,
// decaying combat camera shake, and reset back to the default angle.

import * as THREE from 'three';

export interface CameraRigOptions {
  fov?: number;
  pitchDeg?: number;
  distance?: number;
  height?: number;
  lag?: number;
  lookAhead?: number;
  near?: number;
  far?: number;
}

const ZERO = new THREE.Vector3();
const MIN_DISTANCE = 10;
const MAX_DISTANCE = 64;
const DEFAULT_DISTANCE = 30;
const DEFAULT_PITCH = 42;
const ORBIT_KEY_SPEED = 1.6;
const DRAG_SENSITIVITY = 0.0065;

export class CameraRig {
  readonly camera: THREE.PerspectiveCamera;
  pitchDeg: number;
  distance: number;
  yaw = 0;

  private targetYaw = 0;
  private targetPitchDeg: number;
  private targetDistance: number;
  private readonly baseFov: number;
  private fovOffset = 0;
  private readonly offset = new THREE.Vector3();
  private readonly focus = new THREE.Vector3();
  private readonly wanted = new THREE.Vector3();
  private readonly shakeOffset = new THREE.Vector3();
  private readonly lookHeight: number;
  private readonly lag: number;
  private readonly lookAhead: number;

  private shakeTrauma = 0;
  private shakeDecay = 3.5;
  private shakeTime = 0;
  private zoomPunch = 0;
  private zoomPunchDecay = 3.2;

  // Cinematic cutscene director state
  private cutsceneActive = false;
  private cutsceneOrbitSpeed = 0.08;
  private cutsceneFov: number | null = null;
  private cutsceneLift = 0;
  private targetCutsceneLift = 0;
  private readonly cutsceneFocus = new THREE.Vector3();
  private savedDist = DEFAULT_DISTANCE;
  private savedPitch = DEFAULT_PITCH;
  private savedYaw = 0;

  constructor({
    fov = 30,
    pitchDeg = DEFAULT_PITCH,
    distance = DEFAULT_DISTANCE,
    height = 0.9,
    lag = 0.14,
    lookAhead = 1.5,
    near = 0.5,
    far = 260,
  }: CameraRigOptions = {}) {
    this.baseFov = fov;
    this.pitchDeg = pitchDeg;
    this.targetPitchDeg = pitchDeg;
    this.distance = distance;
    this.targetDistance = distance;
    this.lookHeight = height;
    this.lag = lag;
    this.lookAhead = lookAhead;
    this.camera = new THREE.PerspectiveCamera(fov, 1, near, far);
    this.recomputeOffset();
  }

  setAspect(aspect: number): void {
    if (this.camera.aspect === aspect) return;
    this.camera.aspect = aspect;
    this.camera.updateProjectionMatrix();
  }

  setPitchDeg(deg: number): void {
    this.pitchDeg = THREE.MathUtils.clamp(deg, 14, 68);
    this.targetPitchDeg = this.pitchDeg;
    this.recomputeOffset();
  }

  setDistance(dist: number): void {
    this.targetDistance = THREE.MathUtils.clamp(dist, MIN_DISTANCE, MAX_DISTANCE);
  }

  addShake(trauma: number, duration = 0.25): void {
    this.shakeTrauma = Math.min(1.2, Math.max(this.shakeTrauma, trauma));
    this.shakeDecay = Math.max(1.5, 1 / Math.max(duration, 0.08));
  }

  /** Subtle cinematic zoom-in punch (negative = zoom closer) for Ultimates & BREAK. */
  triggerZoomPunch(deltaDist = -4.2, duration = 0.55): void {
    this.zoomPunch = deltaDist;
    this.zoomPunchDecay = 1 / Math.max(duration, 0.12);
  }

  orbitKey(dir: number, dt: number): void {
    if (dir !== 0) this.targetYaw += dir * ORBIT_KEY_SPEED * dt;
  }

  orbitDrag(deltaPx: number): void {
    if (deltaPx !== 0) this.targetYaw -= deltaPx * DRAG_SENSITIVITY;
  }

  zoomWheel(delta: number): void {
    if (delta !== 0) {
      this.targetDistance = THREE.MathUtils.clamp(this.targetDistance + delta * 0.018, MIN_DISTANCE, MAX_DISTANCE);
    }
  }

  setPreset(distance: number, pitchDeg: number, resetYaw = true): void {
    this.cutsceneActive = false;
    this.cutsceneLift = 0;
    this.targetCutsceneLift = 0;
    if (resetYaw) this.targetYaw = 0;
    this.targetDistance = THREE.MathUtils.clamp(distance, MIN_DISTANCE, MAX_DISTANCE);
    this.pitchDeg = THREE.MathUtils.clamp(pitchDeg, 14, 68);
    this.targetPitchDeg = this.pitchDeg;
    this.recomputeOffset();
  }

  /** Smoothly glides the camera to a dramatic JRPG cutscene framing. */
  setCutsceneShot(opts: {
    focus: THREE.Vector3;
    distance?: number;
    pitchDeg?: number;
    yaw?: number;
    orbitSpeed?: number;
    shake?: number;
    fov?: number;
    lift?: number;
  }): void {
    if (!this.cutsceneActive) {
      this.savedDist = this.targetDistance;
      this.savedPitch = this.targetPitchDeg;
      this.savedYaw = this.targetYaw;
      this.cutsceneActive = true;
    }
    this.setCutsceneFocus(opts.focus);
    this.cutsceneFov = opts.fov === undefined ? null : THREE.MathUtils.clamp(opts.fov, 18, 48);
    this.targetCutsceneLift = opts.lift ?? 0;
    if (opts.distance !== undefined) this.targetDistance = THREE.MathUtils.clamp(opts.distance, 10, 56);
    if (opts.pitchDeg !== undefined) this.targetPitchDeg = THREE.MathUtils.clamp(opts.pitchDeg, 14, 62);
    if (opts.yaw !== undefined) this.targetYaw = opts.yaw;
    this.cutsceneOrbitSpeed = opts.orbitSpeed ?? 0.08;
    if (opts.shake) this.addShake(opts.shake, 0.35);
  }

  /** Instantly applies the current cutscene targets (hard cut). */
  snapCutsceneValues(): void {
    this.yaw = this.targetYaw;
    this.pitchDeg = this.targetPitchDeg;
    this.distance = this.targetDistance;
    this.cutsceneLift = this.targetCutsceneLift;
    this.recomputeOffset();
    this.lookPoint(this.cutsceneFocus, ZERO, this.focus);
    this.wanted.copy(this.focus);
    this.wanted.y += this.cutsceneLift;
    this.focus.copy(this.wanted);
    if (this.cutsceneFov !== null) {
      this.fovOffset = this.cutsceneFov - this.baseFov;
      this.camera.fov = this.baseFov + this.fovOffset;
      this.camera.updateProjectionMatrix();
    }
    this.place();
  }

  setCutsceneFocus(focus: THREE.Vector3): void {
    this.cutsceneFocus.copy(focus);
  }

  /** Restores the gameplay camera smoothly when a cutscene finishes. */
  endCutscene(): void {
    if (!this.cutsceneActive) return;
    this.cutsceneActive = false;
    this.targetDistance = this.savedDist;
    this.targetPitchDeg = this.savedPitch;
    this.targetYaw = this.savedYaw;
    this.targetCutsceneLift = 0;
  }

  resetView(distance = DEFAULT_DISTANCE, pitchDeg = DEFAULT_PITCH): void {
    this.setPreset(distance, pitchDeg, true);
  }

  snapTo(target: THREE.Vector3, velocity: THREE.Vector3 = ZERO): void {
    this.yaw = this.targetYaw;
    this.distance = this.targetDistance;
    this.recomputeOffset();
    this.lookPoint(target, velocity, this.focus);
    this.shakeTrauma = 0;
    this.shakeOffset.set(0, 0, 0);
    this.place();
  }

  update(dt: number, target: THREE.Vector3, velocity: THREE.Vector3 = ZERO, dashing = false): void {
    if (this.cutsceneActive && this.cutsceneOrbitSpeed !== 0) {
      this.targetYaw += this.cutsceneOrbitSpeed * dt;
    }
    const smooth = 1 - Math.exp(-dt * (this.cutsceneActive ? 3.8 : 12));
    this.yaw += (this.targetYaw - this.yaw) * smooth;
    this.pitchDeg += (this.targetPitchDeg - this.pitchDeg) * smooth;
    if (Math.abs(this.zoomPunch) > 0.01) {
      this.zoomPunch *= Math.exp(-dt * this.zoomPunchDecay * 3.2);
    } else {
      this.zoomPunch = 0;
    }
    const effTarget = THREE.MathUtils.clamp(this.targetDistance + this.zoomPunch, MIN_DISTANCE - 2, MAX_DISTANCE);
    this.distance += (effTarget - this.distance) * smooth;
    this.recomputeOffset();

    // Subtle FOV punch during dash
    const cinematicFov = this.cutsceneActive ? this.cutsceneFov : null;
    const wantFovOffset = cinematicFov !== null ? cinematicFov - this.baseFov : dashing ? 1.9 : 0;
    const fovSpeed = this.cutsceneActive ? 4.0 : dashing ? 18 : 9;
    this.fovOffset += (wantFovOffset - this.fovOffset) * (1 - Math.exp(-dt * fovSpeed));
    const nextFov = this.baseFov + this.fovOffset;
    if (Math.abs(this.camera.fov - nextFov) > 0.005) {
      this.camera.fov = nextFov;
      this.camera.updateProjectionMatrix();
    }

    // Decaying multi-frequency screen shake (runs smoothly even during hitstop)
    if (this.shakeTrauma > 0.001) {
      this.shakeTime += dt * 42;
      const amp = this.shakeTrauma * this.shakeTrauma * 0.42;
      this.shakeOffset.set(
        (Math.sin(this.shakeTime * 1.13) + Math.cos(this.shakeTime * 2.47) * 0.5) * amp,
        (Math.cos(this.shakeTime * 1.37) + Math.sin(this.shakeTime * 2.11) * 0.5) * amp * 0.75,
        Math.sin(this.shakeTime * 1.71) * amp * 0.5,
      );
      this.shakeTrauma = Math.max(0, this.shakeTrauma - this.shakeDecay * dt);
    } else {
      this.shakeOffset.set(0, 0, 0);
    }

    const activeTarget = this.cutsceneActive ? this.cutsceneFocus : target;
    this.lookPoint(activeTarget, this.cutsceneActive ? ZERO : velocity, this.wanted);
    this.cutsceneLift += (this.targetCutsceneLift - this.cutsceneLift) * (1 - Math.exp(-dt * 5));
    this.wanted.y += this.cutsceneLift;
    const followLag = this.cutsceneActive ? 0.34 : dashing ? this.lag * 0.85 : this.lag;
    this.focus.lerp(this.wanted, 1 - Math.exp(-dt / followLag));
    this.place();
  }

  private recomputeOffset(): void {
    const pitch = THREE.MathUtils.degToRad(this.pitchDeg);
    const horiz = Math.cos(pitch) * this.distance;
    const vert = Math.sin(pitch) * this.distance;
    this.offset.set(Math.sin(this.yaw) * horiz, vert, Math.cos(this.yaw) * horiz);
  }

  private lookPoint(target: THREE.Vector3, velocity: THREE.Vector3, out: THREE.Vector3): void {
    const speed = Math.hypot(velocity.x, velocity.z);
    const lead = speed > 0.01 ? Math.min(this.lookAhead, speed * 0.17) : 0;
    out.set(target.x, target.y + this.lookHeight, target.z);
    if (lead > 0) out.addScaledVector(velocity, lead / speed);
  }

  private place(): void {
    this.camera.position.copy(this.focus).add(this.offset).add(this.shakeOffset);
    this.camera.lookAt(
      this.focus.x + this.shakeOffset.x * 0.45,
      this.focus.y + this.shakeOffset.y * 0.45,
      this.focus.z + this.shakeOffset.z * 0.45,
    );
    this.camera.updateMatrixWorld();
  }
}
