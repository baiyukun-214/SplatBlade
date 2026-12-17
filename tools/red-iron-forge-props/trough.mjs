// The stone quench trough: a thick-walled masonry tank with a real cavity (inner walls that lean in towards a
// flat floor, a fillet at their foot), a worn and chipped rim, and the water staining that says what it is for. One closed shell, swept as a
// profile around a rounded rectangle; the origin is the centre of the bottom face. The same chip and joint data
// drive the geometry and the texture, so a notch in the silhouette is also a patch of fresh stone.
import { Shell, join } from './mesh.mjs';
import { bowl, clamp, fbm, hash, hex, mix, noise, shade, smooth } from './atlas.mjs';

export const TROUGH = {
  length: 1.02, depth: 0.68, height: 0.54, // outer envelope, metres
  wall: 0.065, // thickness of every wall under the lip; the opening at the rim is 0.89 × 0.55, and the walls thicken downwards
  floorY: 0.17, // the cavity floor
  batter: 0.03, // the inner walls lean in by this much from the lip down to the floor, so the cavity is narrowest at the bottom
  chamfer: 0.016, // the top outer edge
  waterY: 0.44, // suggested water level: 0.10 below the rim
  waterSize: [0.88, 0.54], // suggested water plane; at that level its edges run 3 mm into the stone on every side
};

const H = TROUGH.height, F = TROUGH.floorY, Wt = TROUGH.wall, B = TROUGH.batter, C = TROUGH.chamfer, RF = 0.035;
const NL = 48, NS = 30, NC = 3; // ring samples: long sides, ends, per corner arc

// The profile, from the foot up the outside, over the rim and down inside to the floor edge: [inset, y, corner radius].
const inner = (y) => Wt + (B * (H - 0.007 - y)) / (H - 0.007 - F);
// The opening of the cavity at height y, length × depth.
export const openingAt = (y) => [TROUGH.length - 2 * inner(y), TROUGH.depth - 2 * inner(y)];
const STATIONS = [
  [0.01, 0.0, 0.04],
  [0, 0.01, 0.036],
  [0, 0.19, 0.036],
  [0, 0.37, 0.036],
  [0, H - C, 0.036],
  [C, H, 0.035],
  [0.032, H, 0.034],
  [0.049, H, 0.032],
  [0.058, H - 0.002, 0.031],
  [Wt, H - 0.007, 0.03],
  [inner(TROUGH.waterY), TROUGH.waterY, 0.03],
  [inner(0.3), 0.3, 0.03],
  [Wt + B, F + RF, 0.032],
  [Wt + B + RF + RF * Math.cos((Math.PI * 7) / 6), F + RF + RF * Math.sin((Math.PI * 7) / 6), 0.04],
  [Wt + B + RF + RF * Math.cos((Math.PI * 4) / 3), F + RF + RF * Math.sin((Math.PI * 4) / 3), 0.05],
  [Wt + B + RF, F, 0.06],
];
const V = [0]; // arc length along the profile
for (let k = 1; k < STATIONS.length; k++) V.push(V[k - 1] + Math.hypot(STATIONS[k][0] - STATIONS[k - 1][0], STATIONS[k][1] - STATIONS[k - 1][1]));
const SPLIT = 5; // stations below it are the outside, from it on the rim and the inside

// Chips along the rim: plan position of the centre, radius, depth. The last one is the wide smooth dip where
// tongs have been rested, on the rim of the +X end.
const CHIPS = [
  [0.14, 0.34, 0.03, 0.013],
  [-0.36, 0.335, 0.022, 0.009],
  [0.51, -0.12, 0.026, 0.011],
  [-0.2, -0.335, 0.024, 0.008],
  [-0.05, 0.27, 0.02, 0.01],
  [0.475, 0.0, 0.055, 0.01],
];
export function chipDepth(x, z) {
  let d = 0;
  for (const [cx, cz, r, depth] of CHIPS) d += depth * bowl(Math.hypot(x - cx, z - cz), r);
  return d;
}

function outline(inset, r) {
  const hx = TROUGH.length / 2 - inset, hz = TROUGH.depth / 2 - inset;
  const line = (x0, z0, x1, z1, n) => Array.from({ length: n + 1 }, (_, k) => [x0 + ((x1 - x0) * k) / n, z0 + ((z1 - z0) * k) / n]);
  const arc = (cx, cz, a0, a1) => Array.from({ length: NC + 1 }, (_, k) => [cx + r * Math.cos(a0 + ((a1 - a0) * k) / NC), cz + r * Math.sin(a0 + ((a1 - a0) * k) / NC)]);
  const pts = join(
    arc(-hx + r, -hz + r, Math.PI, Math.PI * 1.5), // BL, from the left end round to the back
    line(-hx + r, -hz, hx - r, -hz, NL),
    arc(hx - r, -hz + r, Math.PI * 1.5, Math.PI * 2),
    line(hx, -hz + r, hx, hz - r, NS),
    arc(hx - r, hz - r, 0, Math.PI / 2),
    line(hx - r, hz, -hx + r, hz, NL),
    arc(-hx + r, hz - r, Math.PI / 2, Math.PI),
    line(-hx, hz - r, -hx, -hz + r, NS),
  );
  pts.pop(); // the last point is the first again
  return pts;
}
const OUTER = outline(0, 0.036);
const N = OUTER.length;
const U = [0]; // arc length around the outside
for (let i = 1; i <= N; i++) U.push(U[i - 1] + Math.hypot(OUTER[i % N][0] - OUTER[i - 1][0], OUTER[i % N][1] - OUTER[i - 1][1]));
export const PERIMETER = U[N];
const I_SPLIT = N - NS - NC - NL; // the first point of the front side: the outside is split into two patches there
export const U_SPLIT = U[I_SPLIT];

// Where a texture coordinate (u around, inset in) lies in plan, and the outward direction there.
function planAt(u, inset) {
  let i = 0;
  while (i < N - 1 && U[i + 1] <= u) i++;
  const t = (u - U[i]) / (U[i + 1] - U[i] || 1);
  const a = OUTER[i], b = OUTER[(i + 1) % N];
  const x = a[0] + (b[0] - a[0]) * t, z = a[1] + (b[1] - a[1]) * t;
  const p = OUTER[(i - 1 + N) % N], q = OUTER[(i + 2) % N];
  let nx = q[1] - p[1], nz = -(q[0] - p[0]);
  const len = Math.hypot(nx, nz) || 1;
  nx /= len;
  nz /= len;
  if (nx * x + nz * z < 0) {
    nx = -nx;
    nz = -nz;
  }
  return { x: x - nx * inset, z: z - nz * inset, nx, nz };
}

// The hand-dressed surface: hollows in the walls and a rim that is not quite level, both only ever cutting into
// the block so that the bounding box stays at the given 1.02 × 0.68 × 0.54; and the chips, which do the same.
const bulge = (u, y) => Math.min(0, (fbm((u * 6) / PERIMETER, y * 5, 11, 2, 6) - 0.5) * 0.011);
const uneven = (u) => -Math.max(0, (noise((u * 40) / PERIMETER, 0, 21, 40) - 0.45) * 0.008);

export function buildTrough() {
  const shell = new Shell('trough');
  const rows = STATIONS.map(([inset, y, r], k) =>
    outline(inset, r).map(([x, z], i) => {
      const u = U[i];
      let dy = 0, dr = 0;
      if (k <= 4) dr = bulge(u, y) * (k === 0 ? 0.9 : 1); // the outside follows the bulge
      else if (k <= 8) {
        dr = bulge(u, y) * [0, 0.8, 0.5, 0.25, 0.1][k - 4];
        dy = uneven(u) * (k === 8 ? 0.6 : 1);
      }
      if (k >= 4 && k <= 9) {
        const plan = planAt(u, inset);
        const chip = chipDepth(plan.x, plan.z);
        dy -= chip * (k === 9 ? 0.6 : 1); // a broken inner edge is shallower; the bite shows as the lowered rim
      }
      const { x: px, z: pz, nx, nz } = planAt(u, inset);
      const v = V[k];
      if (k < SPLIT) {
        const name = i < I_SPLIT ? 'wall_a' : 'wall_b';
        return shell.corner(px + nx * dr, y + dy, pz + nz * dr, name, u - (i < I_SPLIT ? 0 : U_SPLIT), v);
      }
      const name = i < I_SPLIT ? 'rim_a' : 'rim_b';
      return shell.corner(px + nx * dr, y + dy, pz + nz * dr, name, u - (i < I_SPLIT ? 0 : U_SPLIT), v - V[SPLIT]);
    }),
  );
  shell.strip(rows, true);
  // the bottom and the floor: flat, closed by a fan from the centre
  for (const [k, patch, off, y] of [
    [0, 'under', 0.15, 0],
    [STATIONS.length - 1, 'floor', 0.445, F],
  ]) {
    const corners = rows[k].map((corner, i) => {
      const [inset] = STATIONS[k];
      const { x, z } = planAt(U[i], inset);
      return shell.at(corner[0], patch, x + off, z + (patch === 'floor' ? 0.275 : off));
    });
    shell.fan(corners, patch, [0, y, 0]);
  }
  return [shell];
}

// ---- texture
// Two courses of ashlar and their vertical joints, in metres around the outside; each list closes on itself.
const COURSES = [[0, 0.265], [0.265, H]];
const JOINTS = [
  [0.44, 0.84, 1.3, 1.71, 2.14, 2.53, 2.98],
  [0.21, 0.63, 1.02, 1.47, 1.88, 2.31, 2.71, 3.15],
];
const JOINT_HALF = 0.0045, DRAFT = 0.02;
const STONE = ['#5a5e62', '#64676a', '#6d7072', '#75787a', '#7d8081', '#858787', '#8e908f'].map(hex);
const MORTAR = hex('#34383b'), DIRT = hex('#3a3530'), DRIP = hex('#3c4544'), LIME = hex('#a3a496'), FRESH = hex('#939694');
const DRIPS = [ // [u, half width, length down the wall]
  [1.86, 0.024, 0.27],
  [2.31, 0.017, 0.18],
  [1.33, 0.02, 0.22],
  [2.94, 0.015, 0.14],
];
const BROKEN = [ // chipped corners of blocks: course, block, corner (1 top left, 2 top right), size
  [0, 2, 2, 0.035],
  [1, 4, 1, 0.03],
  [0, 5, 1, 0.026],
  [1, 6, 2, 0.024],
];

function blockAt(u, course) {
  const js = JOINTS[course];
  let k = -1;
  for (let i = 0; i < js.length; i++) if (js[i] <= u) k = i;
  const a = k < 0 ? js[js.length - 1] - PERIMETER : js[k];
  const b = k + 1 < js.length ? js[k + 1] : js[0] + PERIMETER;
  return { index: (k + js.length) % js.length, before: u - a, after: b - u };
}
// The block a point of the wall or the inner face belongs to, with its distances from the joints.
function block(u, y, course) {
  const { index, before, after } = blockAt(u, course);
  const [bottom, top] = COURSES[course];
  return { index, fromLeft: before - JOINT_HALF, fromRight: after - JOINT_HALF, fromBottom: y - bottom - JOINT_HALF, fromTop: top - y - JOINT_HALF };
}
// A dressed block: its own tone, a smooth margin at the edges, diagonal chisel marks on the face, a few pits, and
// the lit top edge and shadowed bottom edge that make the joints read as recessed.
function blockFace(u, y, course, out) {
  const b = block(u, y, course);
  const t = hash(b.index, course, 5);
  let c = STONE[Math.min(STONE.length - 1, Math.floor(t * STONE.length))];
  const odd = hash(b.index, course, 6);
  if (odd > 0.72) c = mix(c, hex('#8a8072'), 0.3); // the odd warm block
  if (odd < 0.12) c = mix(c, hex('#4f5c62'), 0.25); // or a cool one
  const edge = Math.min(b.fromLeft, b.fromRight, b.fromBottom, b.fromTop);
  const face = smooth(DRAFT - 0.003, DRAFT, edge); // 0 in the margin, 1 on the face
  const phase = hash(b.index, course, 7) * 6.283, tilt = 0.6 + hash(b.index, course, 8) * 0.5;
  const marks = Math.sin((u * Math.cos(tilt) + y * Math.sin(tilt)) * ((Math.PI * 2) / 0.014) + phase);
  c = mix(shade(c, 1.09), shade(c, 1 + 0.05 * marks - 0.02), face);
  if (b.fromTop < 0.004) c = shade(c, 1.14);
  if (b.fromBottom < 0.003) c = shade(c, 0.8);
  if (b.fromRight < 0.003 || b.fromLeft < 0.003) c = shade(c, 0.9);
  if (hash(Math.floor(u / 0.013), Math.floor(y / 0.013), course + 40) < 0.025) c = shade(c, 0.86);
  out.rough = 0.74 + 0.08 * face;
  // a corner broken off shows fresh stone inside a dark edge
  for (const [cCourse, cIndex, corner, size] of BROKEN) {
    if (cCourse !== course || cIndex !== b.index) continue;
    const d = (corner === 1 ? b.fromLeft : b.fromRight) + b.fromTop;
    if (d < size) {
      c = d > size - 0.004 ? hex('#303436') : FRESH;
      out.rough = 0.86;
    }
  }
  return c;
}
const onJoint = (u, y) => {
  for (let course = 0; course < 2; course++) {
    const { before, after } = blockAt(u, course);
    if (Math.min(before, after) < JOINT_HALF && y > COURSES[course][0] - JOINT_HALF && y < COURSES[course][1] + JOINT_HALF) return true;
  }
  return false;
};
// Water running over the rim and down the outside: a dark streak with a line of lime where it dried.
function drips(c, u, y, out) {
  const down = H - C - y;
  for (let d = 0; d < DRIPS.length; d++) {
    const [u0, half, length] = DRIPS[d];
    const across = Math.abs(u - u0 - (noise(y * 18, d * 7, 41) - 0.5) * 0.014);
    const mask = (1 - smooth(half * 0.4, half, across)) * (1 - smooth(length - 0.07, length, down));
    if (mask <= 0) continue;
    c = mix(c, DRIP, 0.72 * Math.min(1, mask * 1.4));
    out.rough -= 0.1 * mask;
    if (down > length - 0.02 && down < length - 0.004) c = mix(c, LIME, 0.6 * mask);
  }
  return c;
}

function sweepPaint(u, v, out) {
  let k = 0;
  while (k < STATIONS.length - 2 && V[k + 1] <= v) k++;
  const t = clamp((v - V[k]) / (V[k + 1] - V[k] || 1));
  const y = STATIONS[k][1] + (STATIONS[k + 1][1] - STATIONS[k][1]) * t;
  const inset = STATIONS[k][0] + (STATIONS[k + 1][0] - STATIONS[k][0]) * t;
  const plan = planAt(u, inset);
  out.rough = 0.82;
  out.metal = 0;
  let c;
  if (k <= 4) {
    // the outside: blocks in two courses, damp under the rim, stained by drips, dirty at the foot
    const course = y < 0.265 ? 0 : 1;
    c = blockFace(u, y, course, out);
    if (onJoint(u, y) && y < H - C - 0.001) {
      c = mix(MORTAR, shade(c, 0.7), 0.2);
      out.rough = 0.92;
    }
    // a chip shows fresh stone, but only where the rim actually broke: the top three centimetres of the wall
    const chip = chipDepth(plan.x, plan.z) * smooth(H - C - 0.032, H - C + 0.004, y);
    if (chip > 0.0005) {
      c = chip < 0.0016 ? mix(c, hex('#2c3032'), 0.75) : mix(c, FRESH, clamp(chip / 0.004));
      out.rough = 0.86;
    }
    const worn = smooth(H - C - 0.012, H - C + 0.004, y); // the chamfer is worn smooth and light
    c = mix(c, shade(c, 1.16), worn);
    out.rough -= 0.2 * worn;
    c = mix(c, hex('#4a5456'), 0.36 * smooth(0.43, 0.524, y));
    c = drips(c, u, y, out);
    const dirt = Math.round(smooth(0.09, 0.02, y + (noise((u * 30) / PERIMETER, 3, 31, 30) - 0.5) * 0.06) * 3) / 3;
    c = mix(c, DIRT, 0.82 * dirt);
  } else if (k <= 8) {
    // the rim: the tops of the upper blocks, worn light on the outside, dark with water on the inside
    c = shade(blockFace(u, 0.4, 1, out), 0.92);
    const q = clamp((inset - C) / (Wt - 0.007 - C));
    const worn = 1 - smooth(0.18, 0.5, q);
    c = mix(c, shade(c, 1.22), worn);
    out.rough = 0.84 - 0.26 * worn;
    const damp = smooth(0.28, 0.9, q);
    c = mix(c, mix(hex('#3d4746'), hex('#2f3836'), smooth(0.7, 1, q)), 0.9 * damp);
    out.rough -= 0.32 * damp;
    const { before, after } = blockAt(u, 1);
    if (Math.min(before, after) < JOINT_HALF) {
      c = mix(MORTAR, hex('#262c2b'), damp);
      out.rough = 0.92;
    }
    const chip = chipDepth(plan.x, plan.z);
    if (chip > 0.0005) {
      c = chip < 0.0016 ? mix(c, hex('#33383a'), 0.7) : mix(c, FRESH, clamp(chip / 0.004));
      out.rough = 0.86;
    }
  } else {
    // inside: the blocks' inner faces, wet; a crust at the water line; dark below it; silt in the fillet
    const course = y < 0.265 ? 0 : 1;
    const { index } = blockAt(u, course);
    c = mix(hex('#333c3a'), hex('#434b48'), hash(index, course + 2, 9));
    c = mix(c, hex('#28302e'), 0.55 * smooth(0.533, 0.45, y));
    if (onJoint(u, y)) c = hex('#1c2224');
    const line = 0.4385 + (noise((u * 46) / PERIMETER, 0, 51, 46) - 0.5) * 0.005;
    const crust = smooth(0.0065, 0.002, Math.abs(y - line));
    c = mix(c, hex('#7e8d7c'), 0.8 * crust);
    out.rough = 0.46 - 0.06 * crust;
    const below = smooth(0.428, 0.33, y);
    c = mix(c, mix(hex('#232a28'), hex('#1b201e'), noise((u * 90) / PERIMETER, y * 9, 61, 90)), below);
    out.rough -= 0.1 * below;
    c = mix(c, hex('#1d1c19'), smooth(F + 0.05, F + 0.005, y));
  }
  out.r = c[0];
  out.g = c[1];
  out.b = c[2];
}

const wallW = U_SPLIT, wallV = V[SPLIT];
const rimW = PERIMETER - U_SPLIT, rimV = V[V.length - 1] - V[SPLIT];
export function troughPatches() {
  const sweep = { roughness: 0.82, metallic: 0, paint: sweepPaint };
  const patches = [
    { name: 'wall_a', w: wallW, h: wallV, ...sweep, paint: (u, v, out) => sweepPaint(u, v, out) },
    { name: 'wall_b', w: rimW, h: wallV, ...sweep, paint: (u, v, out) => sweepPaint(u + U_SPLIT, v, out) },
    { name: 'rim_a', w: wallW, h: rimV, ...sweep, paint: (u, v, out) => sweepPaint(u, v + V[SPLIT], out) },
    { name: 'rim_b', w: rimW, h: rimV, ...sweep, paint: (u, v, out) => sweepPaint(u + U_SPLIT, v + V[SPLIT], out) },
    { name: 'floor', w: 0.89, h: 0.55, roughness: 0.9, metallic: 0, paint: floorPaint },
    { name: 'under', w: 0.3, h: 0.3, roughness: 0.9, metallic: 0, paint: (u, v, out) => Object.assign(out, { r: 42, g: 44, b: 45 }) },
  ];
  return patches;
}
const FLAKES = [[0.25, 0.1], [0.29, 0.08], [0.22, 0.13], [0.31, 0.12], [-0.3, -0.14], [-0.26, -0.1]];
function floorPaint(u, v, out) {
  const x = u - 0.445, z = v - 0.275;
  let c = mix(hex('#1d1b18'), hex('#2b2722'), Math.round(fbm(x * 7, z * 7, 71, 3) * 4) / 4);
  if (hash(Math.floor((x + 0.5) / 0.02), Math.floor((z + 0.3) / 0.02), 73) < 0.012) c = hex('#4f4b43'); // a little grit
  for (const [fx, fz] of FLAKES) if (Math.hypot((x - fx) * 1.6, z - fz) < 0.0045) c = hex('#0d0e10'); // hammer scale
  Object.assign(out, { r: c[0], g: c[1], b: c[2], rough: 0.9, metal: 0 });
}
