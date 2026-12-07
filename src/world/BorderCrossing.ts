/** Island-local coordinates shared by the bridge set, opening walk and tactical board. */
export const TACTICAL_TILE_SIZE = 1.9;
export const BRIDGE_X = -2 * TACTICAL_TILE_SIZE;
export const FORD_X = TACTICAL_TILE_SIZE;
export const RIVER_Z = TACTICAL_TILE_SIZE;
export const RIVER_HALF_WIDTH = 1.16;
export const ESCORT_STEP_SECONDS = .45;

export function riverCenterZ(x: number): number {
  return RIVER_Z + .18 * Math.sin((x - BRIDGE_X) * .42);
}

export function getBorderTile(gx: number, gz: number): 'land' | 'bridge' | 'ford' | 'water' {
  const x = gx * TACTICAL_TILE_SIZE;
  if (Math.abs(gz * TACTICAL_TILE_SIZE - riverCenterZ(x)) > RIVER_HALF_WIDTH) return 'land';
  if (x === BRIDGE_X) return 'bridge';
  if (x === FORD_X) return 'ford';
  return 'water';
}

export function borderSurfaceY(gx: number, gz: number): number {
  const tile = getBorderTile(gx, gz);
  if (tile === 'bridge') return .14;
  if (tile === 'ford') return .08;
  return 0;
}

/** Slide along a bank or railing while the opening scene uses continuous movement. */
export function constrainBorderWalk(fromX: number, fromZ: number, to: { x: number; y: number; z: number }, radius: number): void {
  const bridgeClearance = .89 - radius;
  const fordClearance = .59 - radius * .5;
  const bankEdge = RIVER_HALF_WIDTH + radius * .5;
  const length = Math.hypot(to.x - fromX, to.z - fromZ);
  // A diagonal dash can hit a railing and leave through its end in a single frame.
  const steps = Math.max(1, Math.ceil(length / .20));
  const dx = (to.x - fromX) / steps, dz = (to.z - fromZ) / steps;
  let x = fromX, z = fromZ;
  for (let i = 0; i < steps; i++) {
    let nextX = x + dx, nextZ = z + dz;
    const centre = riverCenterZ(nextX);
    if (Math.abs(nextZ - centre) < bankEdge && Math.abs(nextX - BRIDGE_X) > bridgeClearance && Math.abs(nextX - FORD_X) > fordClearance) {
      const oldOffset = z - riverCenterZ(x);
      if (Math.abs(oldOffset) < bankEdge - 1e-6) {
        const bridge = Math.abs(x - BRIDGE_X) <= bridgeClearance + 1e-6;
        const lane = bridge ? BRIDGE_X : FORD_X;
        const clearance = bridge ? bridgeClearance : fordClearance;
        nextX = lane + Math.max(-clearance, Math.min(clearance, nextX - lane));
      } else {
        nextZ = centre + Math.sign(oldOffset) * bankEdge;
      }
    }
    x = nextX;
    z = nextZ;
  }
  to.x = x;
  to.z = z;
  const fromMidspan = Math.abs(z - RIVER_Z);
  if (Math.abs(x - BRIDGE_X) <= bridgeClearance + 1e-6) {
    to.y = .14 * Math.max(0, Math.min(1, (TACTICAL_TILE_SIZE + .18 - fromMidspan) / .18));
  } else if (Math.abs(x - FORD_X) <= fordClearance + 1e-6) {
    to.y = .08 * Math.max(0, 1 - fromMidspan / TACTICAL_TILE_SIZE);
  } else {
    to.y = 0;
  }
}
