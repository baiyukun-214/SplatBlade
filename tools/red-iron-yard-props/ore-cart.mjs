// The ore cart of the plaza. A wooden tub, wider at the top than at the bottom, stands on a frame over four
// flanged iron wheels that sit on the plaza's rails; old iron straps hold the tub together where it takes the
// strain. The tub has a real cavity. The ore and the deck cover are separate parts (OreLoad, DeckCover), each its
// own node, to be shown one at a time: the ore while the mine is sealed, the cover once it has been cleared.
// The seal and the shift tag the game hangs on the front are not part of this file: the front is kept clear for
// them, and an iron socket under the tag's post is. Origin: the centre of the footprint on the ground, where
// ORE_CART stands; the cart runs along X and shows its +Z side to the plaza.
import { Shell } from '../red-iron-forge-props/mesh.mjs';
import { fbm, hash, hex, mix, noise, shade, smooth } from '../red-iron-forge-props/atlas.mjs';
import { addFacets, facetMesh, frame, lumpPoints, placed, revolve, slab, tube } from './shapes.mjs';
import { settleTouch, distanceToSurface, surfaceGap } from './solid.mjs';
import { endGrain, iron, plank, put } from './paint.mjs';

export const CART = {
  // as RedIronTownBuilder.gd lays the tramway: rail centres at ±0.36, the rail's top at 0.078, sleepers under them
  rails: { z: 0.36, topY: 0.078, headHalfWidth: 0.032, capHalfWidth: 0.023, sleeperTopY: 0.033, sleeperHalfWidth: 0.535, sleeperHalfLength: 0.075, spacing: 0.411 },
  axle: { x: 0.45, y: 0.26, radius: 0.022, halfLength: 0.4165 },
  wheel: { tread: 0.182, flange: 0.202, treadHalf: 0.034, flangeThickness: 0.011, innerRadius: 0.152, spokes: 8, segments: 32 },
  tub: { floorTop: 0.462, wallTop: 0.855, rimTop: 0.9, thick: 0.03, courses: 3, sideOut: [0.311, 0.4], endOut: [0.585, 0.745], cap: { height: 0.045, thick: 0.035, lip: 0.005 } },
  // where TownHoist.gd hangs the seal (CourtSeal) and the shift tag (ShiftTag) relative to ORE_CART, and the
  // tag's lantern post (its lower end stands in the socket on the front of the tub)
  hang: { seal: [0, 0.59, 0.526], tag: [0, 0.74, 0.47], post: { x: [0.578, 0.634], yBottom: 0.789, z: [0.338, 0.394] } },
  frame: { sill: { halfLength: 0.62, z: [0.21, 0.295], y: [0.315, 0.395] }, bolster: { halfWidth: 0.045, y: [0.395, 0.435], halfLength: 0.295 }, journal: { halfX: 0.06, y: [0.2, 0.315] }, buffer: { x: [0.62, 0.67], y: [0.3, 0.4], halfZ: 0.3 }, drawbar: { x: [0.6, 0.77], y: [0.335, 0.375], halfZ: 0.025 } },
};
const T = CART.tub, H = T.wallTop - T.floorTop;
const Ks = (T.sideOut[1] - T.sideOut[0]) / H, Ke = (T.endOut[1] - T.endOut[0]) / H; // how far each wall leans out per metre of height
const thetaS = Math.atan(Ks), thetaE = Math.atan(Ke), ctS = Math.cos(thetaS), stS = Math.sin(thetaS), ctE = Math.cos(thetaE), stE = Math.sin(thetaE);
const zOut = (y) => T.sideOut[0] + Ks * (y - T.floorTop), xOut = (y) => T.endOut[0] + Ke * (y - T.floorTop);
const zIn = (y) => zOut(y) - T.thick / ctS, xIn = (y) => xOut(y) - T.thick / ctE;
// the opening inside the tub at a height: [along the cart, across it]
export const openingAt = (y) => {
  const t = Math.max(0, y - T.floorTop);
  return [2 * (T.endOut[0] + Ke * t) - 2 * T.thick / ctE, 2 * (T.sideOut[0] + Ks * t) - 2 * T.thick / ctS];
};

// The four walls. u runs along the wall, v up its face, w (u × v) out of it; a piece's place on the wall is given
// as (height, distance along the wall's axis) and lies on the wall's outer plane. `cross` is the wall that meets
// it at the corners, whose planes a board's ends have to follow.
const WALLS = {
  front: { sgn: 1, u: [1, 0, 0], v: [0, ctS, stS], n: [0, -stS, ctS], theta: thetaS, point: (y, a) => [a, y, zOut(y)], crossSlope: Ke, crossInner: xIn },
  back: { sgn: -1, u: [-1, 0, 0], v: [0, ctS, -stS], n: [0, -stS, -ctS], theta: thetaS, point: (y, a) => [a, y, -zOut(y)], crossSlope: Ke, crossInner: xIn },
  right: { sgn: -1, u: [0, 0, -1], v: [stE, ctE, 0], n: [ctE, -stE, 0], theta: thetaE, point: (y, a) => [xOut(y), y, a], crossSlope: Ks, crossInner: zIn },
  left: { sgn: 1, u: [0, 0, 1], v: [-stE, ctE, 0], n: [-ctE, -stE, 0], theta: thetaE, point: (y, a) => [-xOut(y), y, a], crossSlope: Ks, crossInner: zIn },
};

// A board, strap or cap lying on a wall between distances a0 and a1 along it, its middle at height y, its inner
// face `gap` off the wall's plane. Where it runs into the wall that meets it at the corner, its ends are sheared
// to follow that wall's leaning face, so that the corner closes.
function onWall(shell, wall, { y, a0, a1, width, thick, gap = 0, shear = true, along = 10, across = 2, chamfer = 0.0025, patches }) {
  const ac = (a0 + a1) / 2, L = a1 - a0, p = wall.point(y, ac);
  const f = frame([p[0] + wall.n[0] * (gap - thick / 2), p[1] + wall.n[1] * (gap - thick / 2), p[2] + wall.n[2] * (gap - thick / 2)], wall.u, wall.v);
  const k = wall.crossSlope * Math.cos(wall.theta), aIn = wall.crossInner(y);
  const warp = (a, b, c) => {
    // over the last 14 cm before the cross wall the ends ease into that wall's plane: the top edge moves outwards
    // (along the wall) at the +axis end and inwards at the −axis end
    // the slab's length runs along u, which is the axis of the wall or against it (sgn)
    const aw = ac + wall.sgn * a, reach = shear ? smooth(aIn - 0.14, aIn, Math.abs(aw)) * Math.sign(aw || 1) : 0;
    // the inner face is slid down by what the lean raises it (the piece's centre sits gap - thick / 2 off the wall,
    // which the lean lowers too), so that the ends of the piece are level at the heights asked for: one course lies
    // flat on the next, the cap rail flat on the top course, and a strap stepped over a band meets the next run
    return [a + wall.sgn * k * b * reach, b + (gap + c - thick / 2) * Math.tan(wall.theta), c];
  };
  return slab(shell, { length: L, width, thick, at: f, chamfer, along: Math.max(2, Math.round((along * L) / 1.2)), across, warp, patches });
}
// A cap rail on the rim: level on top and underneath, where the cover boards lie, with its faces following the
// lean of the wall it caps and its ends sheared into the wall that meets it at the corner, like a board's.
function capOnWall(shell, wall, { y, a0, a1, height, thick, centre, along = 10, patches }) {
  const ac = (a0 + a1) / 2, L = a1 - a0, p = wall.point(y, ac), ct = Math.cos(wall.theta), out = [wall.n[0] / ct, 0, wall.n[2] / ct];
  const f = frame([p[0] + out[0] * centre, p[1], p[2] + out[2] * centre], wall.u, [0, 1, 0]);
  const aIn = wall.crossInner(y), lean = Math.tan(wall.theta);
  const warp = (a, b, c) => {
    const aw = ac + wall.sgn * a, reach = smooth(aIn - 0.14, aIn, Math.abs(aw)) * Math.sign(aw || 1);
    return [a + wall.sgn * wall.crossSlope * b * reach, b, c + b * lean];
  };
  return slab(shell, { length: L, width: height, thick: thick / ct, at: f, chamfer: 0.004, along, across: 2, warp, patches });
}
// A piece standing up a wall (a batten, a strap): its length runs up the face from y0 to y1 at distance a.
function upWall(shell, wall, { y0, y1, a, width, thick, gap = 0, along = 3, patches }) {
  const y = (y0 + y1) / 2, p = wall.point(y, a);
  const f = frame([p[0] + wall.n[0] * (gap - thick / 2), p[1] + wall.n[1] * (gap - thick / 2), p[2] + wall.n[2] * (gap - thick / 2)], wall.v, [-wall.u[0], -wall.u[1], -wall.u[2]]);
  const lean = Math.tan(wall.theta);
  // the same levelling of the ends as on a board lying along the wall, for the run asked for whatever its distance
  // from the wall
  return slab(shell, { length: (y1 - y0) / Math.cos(wall.theta), width, thick, at: f, along, across: 2, patches, warp: (a, b, c) => [a + (gap - thick / 2 + c) * lean, b, c] });
}
const IRON_FACES = { outer: 'iron', inner: 'iron', edgeA: 'iron', edgeB: 'iron', end: 'iron' };
// A board-shaped box with chamfered edges: along x from x0 to x1, y from y0 to y1, through z from z0 to z1.
function board(shell, [x0, x1, y0, y1, z0, z1], patches, chamfer = 0.004) {
  return slab(shell, { length: x1 - x0, width: y1 - y0, thick: z1 - z0, at: frame([(x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2], [1, 0, 0], [0, 1, 0]), chamfer, along: 2, across: 2, patches: typeof patches === 'string' ? { outer: patches, inner: patches, edgeA: patches, edgeB: patches, end: patches } : patches });
}
// A domed rivet head standing on a face that looks along n.
function rivetHead(shell, centre, n, r = 0.0065, h = 0.0035) {
  let u = Math.abs(n[0]) < 0.9 ? [1, 0, 0] : [0, 0, 1];
  const k = u[0] * n[0] + u[1] * n[1] + u[2] * n[2];
  u = [u[0] - n[0] * k, u[1] - n[1] * k, u[2] - n[2] * k];
  const v = [n[1] * u[2] - n[2] * u[1], n[2] * u[0] - n[0] * u[2], n[0] * u[1] - n[1] * u[0]];
  revolve(shell, { profile: [[0, 0], [r, 0], [r * 0.97, h * 0.4], [r * 0.74, h * 0.82], [0, h]], at: frame(centre, u, v), segments: 10, patch: 'rivet' });
  return shell;
}
const sortBy = (pair) => pair.slice().sort((a, b) => a - b);

// ---- running gear
// One wheel on the axle at (sx, sz): the tyre with its flange on the inside of the rail, eight spokes and a hub
// with its boss facing outwards. The tyre is a 32-gon with a vertex at the very bottom, so that it meets the rail's
// top exactly, and every spoke runs into the middle of one of the facets of its inner surface, so that a spoke's
// flat end meets the tyre with no gap and nothing passing through.
function buildWheel(sx, sz) {
  const { tread: R, flange: F, treadHalf, flangeThickness, innerRadius, spokes, segments } = CART.wheel;
  const axle = [sx * CART.axle.x, CART.axle.y, sz * CART.rails.z], mirror = sz > 0 ? 1 : -1;
  const about = frame(axle, [1, 0, 0], [0, 1, 0]); // w = +z
  const zi = -treadHalf - flangeThickness;
  const mirrorProfile = (profile) => profile.map(([r, z]) => [r, z * mirror]); // the flange goes towards the inside of the rail
  const tyre = new Shell('tyre');
  revolve(tyre, { profile: mirrorProfile([[innerRadius, zi], [F - 0.004, zi], [F, zi + 0.004], [F, -treadHalf], [R, -treadHalf + 0.001], [R, treadHalf - 0.003], [R - 0.003, treadHalf], [innerRadius, treadHalf]]), at: about, segments, phase: -Math.PI / 2, patch: 'wheel', period: 2 * Math.PI * R });
  const hub = new Shell('hub');
  revolve(hub, { profile: mirrorProfile([[0, -0.04], [0.03, -0.04], [0.044, -0.034], [0.047, -0.026], [0.047, 0.018], [0.04, 0.028], [0.03, 0.032], [0.029, 0.052], [0.021, 0.058], [0, 0.058]]), at: about, segments: 20, patch: 'iron' });
  const shells = [tyre, hub];
  const inner = innerRadius * Math.cos(Math.PI / segments); // the plane of the tyre's inner facets, from the axle
  for (let k = 0; k < spokes; k++) {
    const a = ((k + 0.5) * Math.PI * 2) / spokes - Math.PI / 2, dir = [Math.cos(a), Math.sin(a), 0], z = axle[2] - 0.003 * mirror;
    const at = (r) => [axle[0] + dir[0] * r, axle[1] + dir[1] * r, z];
    const spoke = new Shell('spoke');
    // eight spokes round a hub leave room for each other from 36 mm out; the root sits inside the hub
    tube(spoke, { path: [at(0.036), at(0.09), at(inner)], section: (t) => [0.0138 - 0.0038 * t, 0.0125 - 0.0045 * t], up: [0, 0, 1], sides: 8, patch: 'iron', caps: [{ patch: 'iron' }, { patch: 'iron' }] });
    shells.push(spoke);
  }
  return shells;
}
function buildRunningGear() {
  const shells = [];
  const { radius, halfLength } = CART.axle, { sill, journal } = CART.frame;
  for (const sx of [-1, 1]) {
    const rod = new Shell('axle');
    tube(rod, { path: [[sx * CART.axle.x, CART.axle.y, -halfLength], [sx * CART.axle.x, CART.axle.y, halfLength]], section: () => [radius, radius], up: [0, 1, 0], sides: 10, patch: 'axle', caps: [{ patch: 'iron' }, { patch: 'iron' }] });
    shells.push(rod);
    for (const sz of [-1, 1]) shells.push(...buildWheel(sx, sz));
    // journal boxes under the ends of the sills, between the wheels
    for (const sz of [-1, 1]) shells.push(board(new Shell('journal'), [sx * CART.axle.x - journal.halfX, sx * CART.axle.x + journal.halfX, ...journal.y, ...sortBy(sill.z.map((z) => z * sz))], 'frameDark', 0.004));
  }
  return shells;
}

// ---- frame and buffers
function buildFrame() {
  const shells = [];
  const { sill, bolster, buffer, drawbar } = CART.frame;
  for (const sz of [-1, 1]) shells.push(board(new Shell('sill'), [-sill.halfLength, sill.halfLength, ...sill.y, ...sortBy(sill.z.map((z) => z * sz))], { outer: 'frame', inner: 'frame', edgeA: 'frame', edgeB: 'frame', end: 'endgrain' }));
  for (const x of [-CART.axle.x, 0, CART.axle.x]) shells.push(slab(new Shell('bolster'), { length: 2 * bolster.halfLength, width: 2 * bolster.halfWidth, thick: bolster.y[1] - bolster.y[0], at: frame([x, (bolster.y[0] + bolster.y[1]) / 2, 0], [0, 0, 1], [1, 0, 0]), chamfer: 0.004, along: 4, across: 1, patches: { outer: 'frame', inner: 'frame', edgeA: 'frame', edgeB: 'frame', end: 'frame' } }));
  for (const sx of [-1, 1]) {
    const [x0, x1] = sortBy(buffer.x.map((x) => x * sx)), y = (buffer.y[0] + buffer.y[1]) / 2;
    shells.push(slab(new Shell('buffer'), { length: 2 * buffer.halfZ, width: buffer.y[1] - buffer.y[0], thick: x1 - x0, at: frame([(x0 + x1) / 2, y, 0], [0, 0, -sx], [0, 1, 0]), chamfer: 0.004, along: 4, across: 2, patches: { outer: 'frame', inner: 'frame', edgeA: 'frame', edgeB: 'frame', end: 'frame' } }));
    const [d0, d1] = sortBy(drawbar.x.map((x) => x * sx));
    shells.push(board(new Shell('drawbar'), [d0, d1, ...drawbar.y, -drawbar.halfZ, drawbar.halfZ], IRON_FACES, 0.003));
    const pin = new Shell('pin');
    revolve(pin, { profile: [[0, 0], [0.012, 0], [0.012, 0.143], [0.019, 0.143], [0.019, 0.155], [0, 0.155]], at: frame([sx * 0.73, 0.3, 0], [1, 0, 0], [0, 0, -1]), segments: 14, patch: 'iron' });
    shells.push(pin);
  }
  return shells;
}

// ---- the tub: floor, walls of three courses with staggered butt joints, battens behind the joints, cap rails
const JOINTS = { side: [0.18, -0.12, 0.4], end: [-0.11, 0.02, 0.14] }; // one butt joint per course; no two battens overlap
export const BATTEN = { width: 0.07, thick: 0.022 };
export const BATTENS = [...JOINTS.side.map((at) => ({ along: true, at })), ...JOINTS.end.map((at) => ({ along: false, at }))]; // along: on a long wall
// which rows of the side / end banks a course's two boards take: the outside in rows 0–5, the inside in 6–11
const faces = (bank, row) => ({ outer: { name: bank, vShift: row * 0.142 }, inner: { name: bank, vShift: (row + 6) * 0.142 }, edgeA: { name: bank, vShift: row * 0.142 }, edgeB: { name: bank, vShift: row * 0.142 }, end: 'endgrain' });
const FRAME_FACES = { outer: 'frame', inner: 'frame', edgeA: 'frame', edgeB: 'frame', end: 'frame' };

function buildTub() {
  const shells = [], courseH = H / T.courses;
  // the floor: five boards along the cart, their ends flush with the end walls
  const halfZ0 = T.sideOut[0];
  for (let i = 0; i < 5; i++) {
    const z0 = -halfZ0 + (2 * halfZ0 * i) / 5 + (i ? 0.0008 : 0), z1 = -halfZ0 + (2 * halfZ0 * (i + 1)) / 5 - (i < 4 ? 0.0008 : 0);
    const row = { name: 'floor', vShift: i * 0.135 };
    shells.push(slab(new Shell('floor' + i), { length: 2 * T.endOut[0], width: z1 - z0, thick: T.floorTop - CART.frame.bolster.y[1], at: frame([0, (T.floorTop + CART.frame.bolster.y[1]) / 2, (z0 + z1) / 2], [1, 0, 0], [0, 0, -1]), chamfer: 0.002, along: 8, across: 2, patches: { outer: row, inner: { name: 'floor', vShift: 5 * 0.135 }, edgeA: row, edgeB: row, end: 'endgrain' } }));
  }
  for (let c = 0; c < T.courses; c++) {
    const y = T.floorTop + courseH * (c + 0.5), sidesThrough = c !== 1;
    // long walls: their boards run through at the corners in the bottom and top courses, between the end walls' in the middle one
    for (const name of ['front', 'back']) {
      const wall = WALLS[name], half = sidesThrough ? xOut(y) : xIn(y) - 0.0015, j = JOINTS.side[c];
      shells.push(onWall(new Shell(name + c + 'a'), wall, { y, a0: -half, a1: j - 0.001, width: courseH / ctS, thick: T.thick, patches: faces('side', c * 2) }));
      shells.push(onWall(new Shell(name + c + 'b'), wall, { y, a0: j + 0.001, a1: half, width: courseH / ctS, thick: T.thick, patches: faces('side', c * 2 + 1) }));
    }
    for (const name of ['right', 'left']) {
      const wall = WALLS[name], half = sidesThrough ? zIn(y) - 0.0015 : zOut(y), j = JOINTS.end[c];
      shells.push(onWall(new Shell(name + c + 'a'), wall, { y, a0: -half, a1: j - 0.001, width: courseH / ctE, thick: T.thick, patches: faces('end', c * 2) }));
      shells.push(onWall(new Shell(name + c + 'b'), wall, { y, a0: j + 0.001, a1: half, width: courseH / ctE, thick: T.thick, patches: faces('end', c * 2 + 1) }));
    }
  }
  // the battens behind every butt joint, on the inside, from the floor to the rim
  for (const b of BATTENS)
    for (const name of b.along ? ['front', 'back'] : ['right', 'left']) shells.push(upWall(new Shell(name + 'Batten' + (b.at > 0 ? '+' : '-')), WALLS[name], { y0: T.floorTop, y1: T.wallTop, a: b.at, width: BATTEN.width, thick: BATTEN.thick, gap: -T.thick, patches: FRAME_FACES }));
  // cap rails on the rim: front and back run through, the ends fit between them. All four are level on top.
  const capY = (T.wallTop + T.rimTop) / 2, { height, thick, lip } = T.cap;
  const capFaces = (row) => ({ outer: { name: 'cap', vShift: row * 0.05 }, inner: { name: 'cap', vShift: row * 0.05 }, edgeA: { name: 'cap', vShift: row * 0.05 }, edgeB: { name: 'cap', vShift: row * 0.05 }, end: 'endgrain' });
  const centre = { front: (lip - thick / 2) / ctS, back: (lip - thick / 2) / ctS, right: (lip - thick / 2) / ctE, left: (lip - thick / 2) / ctE };
  for (const [row, name] of [[0, 'front'], [1, 'back']]) shells.push(capOnWall(new Shell(name + 'Cap'), WALLS[name], { y: capY, a0: -(xOut(capY) + lip), a1: xOut(capY) + lip, height, thick, centre: centre[name], along: 14, patches: capFaces(row) }));
  for (const [row, name] of [[2, 'right'], [3, 'left']]) {
    const half = zOut(capY) + lip - thick / ctS - 0.0015;
    shells.push(capOnWall(new Shell(name + 'Cap'), WALLS[name], { y: capY, a0: -half, a1: half, height, thick, centre: centre[name], along: 8, patches: capFaces(row) }));
  }
  return shells;
}

// ---- old iron: two straps round the tub at the course joints, two down each end, rivets everywhere, and the
// socket the shift tag's post stands in
const STRAP = { width: 0.038, thick: 0.005 };
function buildIron() {
  const shells = [], courseH = H / T.courses;
  const strapFaces = { outer: 'strap', inner: 'strap', edgeA: 'strap', edgeB: 'strap', end: 'strap' };
  const rivets = (wall, y, half) => {
    const shell = new Shell('rivets');
    for (let a = -Math.floor(half / 0.23) * 0.23; a <= half - 0.04 + 1e-9; a += 0.23) {
      const p = wall.point(y, a), n = wall.n;
      rivetHead(shell, [p[0] + n[0] * STRAP.thick, p[1] + n[1] * STRAP.thick, p[2] + n[2] * STRAP.thick], n);
    }
    return shell;
  };
  for (const c of [1, 2]) {
    const y = T.floorTop + courseH * c;
    for (const name of ['front', 'back']) {
      const wall = WALLS[name], half = xOut(y) + STRAP.thick;
      shells.push(onWall(new Shell(name + 'Strap' + c), wall, { y, a0: -half, a1: half, ...STRAP, gap: STRAP.thick, chamfer: 0.0012, along: 14, patches: strapFaces }));
      shells.push(rivets(wall, y, xIn(y) - 0.02));
    }
    for (const name of ['right', 'left']) {
      const wall = WALLS[name], half = zOut(y) - 0.0005;
      shells.push(onWall(new Shell(name + 'Strap' + c), wall, { y, a0: -half, a1: half, ...STRAP, gap: STRAP.thick, chamfer: 0.0012, along: 8, patches: strapFaces }));
      shells.push(rivets(wall, y, zIn(y) - 0.02));
    }
  }
  for (const name of ['right', 'left'])
    for (const a of [-0.15, 0.15]) {
      const wall = WALLS[name];
      // the strap lies on the boards and steps over the two bands that cross it, as a strap would be laid
      const y1 = [T.floorTop + courseH - 0.019, T.floorTop + 2 * courseH - 0.019], y2 = [y1[0] + STRAP.width, y1[1] + STRAP.width], top = T.wallTop - 0.004;
      const runs = [[T.floorTop + 0.008, y1[0], 0.006], [y1[0], y2[0], 0.011], [y2[0], y1[1], 0.006], [y1[1], y2[1], 0.011], [y2[1], top, 0.006]];
      runs.forEach(([y0, y1, gap], k) => shells.push(upWall(new Shell(name + 'Strap' + (a > 0 ? '+' : '-') + k), wall, { y0, y1, a, width: 0.04, thick: 0.006, gap, patches: strapFaces })));
      for (const y of [0.5, 0.66, 0.82]) {
        const p = wall.point(y, a), shell = new Shell('rivets');
        rivetHead(shell, [p[0] + wall.n[0] * 0.006, p[1] + wall.n[1] * 0.006, p[2] + wall.n[2] * 0.006], wall.n);
        shells.push(shell);
      }
    }
  // the socket for the shift tag's post, on the front of the tub to the right of the seal: a bracket of four iron
  // plates standing 5 cm proud of the wall, open at the top. The post's bottom end is 23 mm above its floor plate.
  {
    const post = CART.hang.post, wall = WALLS.front, x0 = post.x[0] - 0.012, x1 = post.x[1] + 0.012;
    const y0 = post.yBottom - 0.023, y1 = T.wallTop - 0.0015, ym = (y0 + y1) / 2, plate = 0.006;
    const depth = (post.z[1] + 0.006 - zOut(ym)) / ctS; // from the wall's plane to the inner face of the front plate
    const tall = { width: (y1 - y0) / ctS, thick: depth, gap: depth };
    shells.push(onWall(new Shell('socketLeft'), wall, { y: ym, a0: x0, a1: x0 + plate, ...tall, shear: false, patches: IRON_FACES }));
    shells.push(onWall(new Shell('socketRight'), wall, { y: ym, a0: x1 - plate, a1: x1, ...tall, shear: false, patches: IRON_FACES }));
    // the floor plate lies under the other three, its top at y0
    shells.push(onWall(new Shell('socketFloor'), wall, { y: y0 - plate / ctS / 2, a0: x0, a1: x1, width: plate / ctS, thick: depth + plate, gap: depth + plate, shear: false, patches: IRON_FACES }));
    shells.push(onWall(new Shell('socketFront'), wall, { y: ym, a0: x0, a1: x1, width: tall.width, thick: plate, gap: depth + plate, shear: false, chamfer: 0.0015, patches: IRON_FACES }));
    const shell = new Shell('rivets');
    for (const x of [x0 + 0.014, x1 - 0.014]) {
      const p = wall.point(y1 - 0.012, x), n = wall.n, d = depth + plate;
      rivetHead(shell, [p[0] + n[0] * d, p[1] + n[1] * d, p[2] + n[2] * d], n, 0.006, 0.0032);
    }
    shells.push(shell);
  }
  return shells;
}

// ---- the load: lumps of red ore heaped in the tub
// [x, z, size x, y, z, seed, big flat faces]: a bottom layer of eight on the floor, five bridging the gaps between
// them, five on top and a crown of three
const ORE = [
  [-0.41, -0.125, 0.25, 0.21, 0.24, 11, 2], [-0.14, -0.13, 0.26, 0.22, 0.25, 12, 3], [0.14, -0.12, 0.25, 0.205, 0.24, 13, 2], [0.41, -0.125, 0.24, 0.21, 0.23, 14, 3],
  [-0.41, 0.125, 0.24, 0.215, 0.24, 15, 3], [-0.14, 0.13, 0.26, 0.21, 0.25, 16, 2], [0.14, 0.125, 0.25, 0.22, 0.24, 17, 3], [0.41, 0.125, 0.24, 0.205, 0.23, 18, 2],
  [-0.275, 0, 0.26, 0.21, 0.23, 21, 3], [0, 0.005, 0.27, 0.22, 0.23, 22, 2], [0.275, 0, 0.26, 0.21, 0.23, 23, 3], [-0.14, 0.2, 0.21, 0.17, 0.19, 24, 2], [0.14, -0.19, 0.21, 0.17, 0.19, 25, 3],
  [-0.36, 0, 0.23, 0.19, 0.21, 26, 3], [-0.14, 0.01, 0.25, 0.2, 0.22, 31, 3], [0.15, 0, 0.24, 0.2, 0.21, 32, 2], [0.36, -0.01, 0.23, 0.19, 0.21, 27, 3], [0, 0.11, 0.22, 0.18, 0.2, 33, 3],
  [-0.2, -0.03, 0.21, 0.17, 0.19, 34, 2], [0.05, 0.06, 0.22, 0.18, 0.19, 35, 3], [0.24, -0.02, 0.2, 0.16, 0.18, 36, 2],
];
// small pieces that fell into the gaps
const ORE_SMALL = [[-0.27, -0.17, 0.09, 41], [0.03, 0.17, 0.08, 42], [0.3, 0.17, 0.09, 43], [0.3, -0.17, 0.09, 44], [-0.53, 0, 0.08, 45], [0.53, -0.02, 0.08, 46], [-0.2, 0.21, 0.075, 47], [0.05, -0.21, 0.075, 48]];
// How far a lump has to move, in x and z, to lie inside the tub: clear of the walls' inner faces, which lean
// outwards, and of the battens behind the joints (it is the lump's lowest point that sets how far the inner face
// is out: above that the wall only gives more room).
function intoTub(points, margin = 0.004) {
  let sx = 0, sz = 0, yMin = Infinity;
  for (let i = 1; i < points.length; i += 3) yMin = Math.min(yMin, points[i]);
  const take = (along, s) => {
    if (Math.abs(s) > Math.abs(along ? sx : sz)) (along ? (sx = s) : (sz = s));
  };
  for (let i = 0; i < points.length; i += 3) {
    const x = points[i], y = points[i + 1], z = points[i + 2], lx = xIn(y) - margin, lz = zIn(y) - margin;
    if (x > lx) take(1, lx - x);
    else if (x < -lx) take(1, -lx - x);
    if (z > lz) take(0, lz - z);
    else if (z < -lz) take(0, -lz - z);
    for (const b of BATTENS) {
      if (b.along) {
        const limit = zIn(yMin) - BATTEN.thick - margin;
        if (Math.abs(x - b.at) < BATTEN.width / 2 + margin && Math.abs(z) > limit) take(0, (Math.abs(z) - limit) * -Math.sign(z));
      } else {
        const limit = xIn(yMin) - BATTEN.thick - margin;
        if (Math.abs(z - b.at) < BATTEN.width / 2 + margin && Math.abs(x) > limit) take(1, (Math.abs(x) - limit) * -Math.sign(x));
      }
    }
  }
  return [sx, sz];
}
export function buildOreLoad() {
  const shells = [], pieces = [];
  let index = 0;
  const add = (x, z, size, seed, facets, divide, cup) => {
    const base = lumpPoints({ size, seed, count: facets > 1 ? 30 : 14, facets, flatness: 0.9, roundness: 0.28 });
    const mesh = facetMesh(base, { divide, rough: 0.04, cup, cupShare: 0.5, seed, scale: 15 });
    const yaw = hash(index, 1, 91) * Math.PI * 2;
    // set it down on the floor and the lumps already there; if it fouls a wall or a batten, move it inwards and set
    // it down again
    const setDown = (mx, mz) => {
      let piece = null, move = [mx, mz];
      for (let round = 0; round < 12; round++) {
        piece = settleTouch(placed(mesh.points, { yaw, move: [move[0], 0, move[1]] }), mesh.tris, 'ore' + index, pieces, { start: 1.3, floor: T.floorTop });
        if (!piece) return null;
        const hull = Array.from(piece.hull.verts).flatMap((i) => [piece.points[i * 3], piece.points[i * 3 + 1], piece.points[i * 3 + 2]]);
        const [dx, dz] = intoTub(hull);
        if (Math.abs(dx) < 1e-9 && Math.abs(dz) < 1e-9) return piece;
        (move = [move[0] + dx, move[1] + dz]), (piece = null);
      }
      return null;
    };
    // whether something already there holds it up from beneath: the surface of one of them comes up to a corner
    // or the middle of an edge of this one, at least 5 mm under its middle
    const rests = (piece) => {
      const n = piece.points.length / 3, c = [0, 1, 2].map((k) => { let t = 0; for (let i = 0; i < n; i++) t += piece.points[k + i * 3]; return t / n; });
      const samples = [];
      for (let i = 0; i < n; i++) samples.push([piece.points[i * 3], piece.points[i * 3 + 1], piece.points[i * 3 + 2]]);
      for (let t = 0; t < mesh.tris.length; t += 3) for (let k = 0; k < 3; k++) { const a = samples[mesh.tris[t + k]], b = samples[mesh.tris[t + (k + 1) % 3]]; samples.push([(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2]); }
      return pieces.some((q) => surfaceGap(piece, q) <= 0.001 && samples.some((v) => v[1] <= c[1] - 0.005 && distanceToSurface(q, v) <= 0.004));
    };
    let piece = setDown(x, z);
    if (!piece) throw new Error('ore lump ' + index + ' has nowhere to go');
    // one that came to rest against the side of a lump, with nothing beneath it, would in truth have rolled on:
    // try it a little way round about and keep the lowest seat that has something under it
    if (Math.abs(piece.min[1] - T.floorTop) > 0.0005 && !rests(piece)) {
      let chosen = null;
      for (const [dx, dz] of [[0.04, 0], [-0.04, 0], [0, 0.04], [0, -0.04], [0.03, 0.03], [-0.03, 0.03], [0.03, -0.03], [-0.03, -0.03]]) {
        const trial = setDown(x + dx, z + dz);
        if (trial && rests(trial) && (!chosen || trial.max[1] < chosen.max[1])) chosen = trial;
      }
      if (chosen) piece = chosen;
    }
    const shell = new Shell('ore' + index);
    addFacets(shell, { ...mesh, points: piece.points }, { patch: 'ore', offset: [0.02 + ((index * 0.37) % 0.9), 0.02 + ((index * 0.53) % 0.9)], swap: hash(index, 2, 91) < 0.5, flip: hash(index, 3, 91) < 0.5 });
    (shells.push(shell), pieces.push(piece), index++);
  };
  for (const [x, z, sx, sy, sz, seed, facets] of ORE) add(x, z, [sx, sy, sz], seed, facets, 3, 0.012);
  for (const [x, z, s, seed] of ORE_SMALL) add(x, z, [s, s * 0.8, s], seed, 1, 1, 0);
  const top = pieces.reduce((m, p) => Math.max(m, p.max[1]), 0);
  return { shells, top };
}

// ---- the deck cover: boards laid across from the front cap to the back one, two battens, hinges at the back
// the cover lies over the rim: its boards run from the back cap to the front one and rest on both, and cover the end caps
export const COVER = { halfZ: 0.405, halfX: 0.757, thick: 0.03, boards: 7, hinges: [-0.4, 0.4] };
export function buildDeckCover() {
  const shells = [], { halfZ, halfX, thick, hinges } = COVER, y0 = T.rimTop, post = CART.hang.post;
  // [x0, x1, how far towards the front]: five boards of a width from the left end to the notch, the notched board,
  // which stops short of the front where the tag's post stands, and a narrow one out to the right end
  const notch = [post.x[0] - 0.012, post.x[1] + 0.012], gap = 0.01, width = (notch[0] + halfX - 5 * gap) / 5;
  const boards = [...Array.from({ length: 5 }, (_, i) => [-halfX + i * (width + gap), -halfX + i * (width + gap) + width, halfZ]), [notch[0], notch[1], post.z[0] - 0.008], [notch[1] + gap, halfX, halfZ]];
  boards.forEach(([x0, x1, z1], i) => {
    const row = { name: 'cover', vShift: i * 0.3 };
    shells.push(slab(new Shell('cover' + i), { length: z1 + halfZ, width: x1 - x0, thick, at: frame([(x0 + x1) / 2, y0 + thick / 2, (z1 - halfZ) / 2], [0, 0, 1], [1, 0, 0]), chamfer: 0.0025, along: 5, across: 2, patches: { outer: row, inner: { name: 'cover', vShift: 7 * 0.3 }, edgeA: row, edgeB: row, end: 'endgrain' } }));
  });
  // battens across the boards
  for (const z of [-0.2, 0.2]) shells.push(slab(new Shell('coverBatten' + (z > 0 ? '+' : '-')), { length: 2 * (halfX - 0.03), width: 0.05, thick: 0.028, at: frame([0, y0 + thick + 0.014, z], [1, 0, 0], [0, 0, -1]), chamfer: 0.003, along: 8, across: 1, patches: FRAME_FACES }));
  // nail heads through the battens into the boards
  for (const [x, z] of [[-0.6, -0.2], [-0.2, -0.2], [0.2, -0.2], [0.6, -0.2], [-0.6, 0.2], [-0.2, 0.2], [0.2, 0.2], [0.6, 0.2]]) shells.push(rivetHead(new Shell('nails'), [x, y0 + thick + 0.028, z], [0, 1, 0], 0.005, 0.0025));
  // hinges: a strap up the back of the back cap, a barrel on top of it, and a strap over the cover boards
  const back = WALLS.back, lip = T.cap.lip, r = 0.0085;
  const capOuter = zOut(y0) + lip; // the back cap's outer face at the rim
  for (const x of hinges) {
    const strapFaces = { outer: 'iron', inner: 'iron', edgeA: 'iron', edgeB: 'iron', end: 'iron' };
    shells.push(upWall(new Shell('hingeStrap'), back, { y0: 0.78, y1: T.wallTop, a: x, width: 0.04, thick: 0.01, gap: 0.01, patches: strapFaces }));
    shells.push(onWall(new Shell('hingePlate'), back, { y: (T.wallTop + y0) / 2, a0: x - 0.02, a1: x + 0.02, width: T.cap.height / ctS, thick: 0.005, gap: lip + 0.005, shear: false, chamfer: 0.001, patches: IRON_FACES }));
    const barrel = new Shell('hingeBarrel');
    tube(barrel, { path: [[x - 0.028, y0 + r, -(capOuter + 0.005 + 0.00425)], [x + 0.028, y0 + r, -(capOuter + 0.005 + 0.00425)]], section: () => [r, r], up: [0, 1, 0], sides: 10, patch: 'iron', caps: [{ patch: 'iron' }, { patch: 'iron' }] });
    shells.push(barrel);
    const zBarrel = capOuter + 0.005 + 0.00425;
    shells.push(board(new Shell('hingeRiser'), [x - 0.018, x + 0.018, y0 + 2 * r, y0 + thick, -(zBarrel + r), -(zBarrel - r)], IRON_FACES, 0.001));
    // the top strap is let 1.5 mm into the riser and the boards it lies on, so that no two faces share a place
    shells.push(board(new Shell('hingeTop'), [x - 0.018, x + 0.018, y0 + thick - 0.0015, y0 + thick + 0.0035, -(zBarrel + r), -halfZ + 0.1], IRON_FACES, 0.001));
  }
  return shells;
}

export function buildCart() {
  const body = [...buildRunningGear(), ...buildFrame(), ...buildTub(), ...buildIron()];
  const ore = buildOreLoad();
  const cover = buildDeckCover();
  const wheels = [];
  for (const sx of [-1, 1]) for (const sz of [-1, 1]) wheels.push({ centre: [sx * CART.axle.x, CART.axle.y, sz * CART.rails.z] });
  return {
    parts: [
      { name: 'CartBody', shells: body },
      { name: 'OreLoad', shells: ore.shells },
      { name: 'DeckCover', shells: cover },
    ],
    patches: cartPatches(),
    crease: 36,
    extra: {
      nodes: {
        root: 'ore_cart',
        parts: ['CartBody', 'OreLoad', 'DeckCover'],
        states: [
          { flag: 'mine_cleared=false', show: ['CartBody', 'OreLoad'], hide: ['DeckCover'], gameKeeps: 'CourtSeal shown, ShiftTag hidden' },
          { flag: 'mine_cleared=true', show: ['CartBody', 'DeckCover'], hide: ['OreLoad'], gameKeeps: 'CourtSeal hidden, ShiftTag shown' },
        ],
      },
      rails: CART.rails,
      wheels,
      wheel: { treadRadius: CART.wheel.tread, flangeRadius: CART.wheel.flange, treadBottomY: CART.axle.y - CART.wheel.tread, flangeBottomY: CART.axle.y - CART.wheel.flange, treadInnerFace: CART.rails.z - CART.wheel.treadHalf, treadOuterFace: CART.rails.z + CART.wheel.treadHalf, flangeInnerFace: CART.rails.z - CART.wheel.treadHalf - CART.wheel.flangeThickness, flangeOuterFace: CART.rails.z - CART.wheel.treadHalf },
      tub: { ...T, lean: { side: Ks, end: Ke }, openingAtFloor: openingAt(T.floorTop).map((v) => +v.toFixed(4)), openingAtRim: openingAt(T.wallTop).map((v) => +v.toFixed(4)), battens: BATTENS.map((b) => ({ wall: b.along ? 'front/back' : 'right/left', at: b.at, width: BATTEN.width, thick: BATTEN.thick })) },
      hang: CART.hang,
      oreTop: +ore.top.toFixed(4),
      oreLumps: ORE.length + ORE_SMALL.length,
      cover: { ...COVER },
    },
  };
}

// ---- texture
// A bank of boards: one patch holds rows of boards, each row painted to its own seed; a board picks its row.
function bank({ rows, rowHeight, length, make }) {
  const painters = Array.from({ length: rows }, (_, row) => plank({ width: rowHeight, length, ...make(row) }));
  return (u, v, out) => {
    const row = Math.min(rows - 1, Math.max(0, Math.floor(v / rowHeight)));
    const c = painters[row](u, v - row * rowHeight, out);
    (out.r = c[0]), (out.g = c[1]), (out.b = c[2]);
    return c;
  };
}
const ORE_DUST = { colour: '#7a3b2a', amount: 0.6 };
const GREY = [0.5, 0.2, 0.42, 0.14, 0.46, 0.3]; // how silvered each board in a wall is: no two alike
const WOOD = { roughness: 0.9, metallic: 0, density: 220 };
export function cartPatches() {
  const patches = [];
  // the long walls: rows 0–5 the outside (weathered, mud near the bottom), rows 6–11 the inside (ore dust, damp)
  patches.push({ name: 'side', w: 1.36, h: 1.704, ...WOOD, paint: put(bank({ rows: 12, rowHeight: 0.142, length: 1.36, make: (row) => ({ seed: 101 + row, grey: GREY[row % 6] * (row < 6 ? 1 : 0.15), dark: 0.78 + 0.14 * ((row * 5) % 3) / 2, worn: 0.35, dirt: row % 6 === 0 ? 0.9 : 0.15, dust: row >= 6 ? ORE_DUST : { colour: '#4a3a2c', amount: 0.3 } }) })) });
  patches.push({ name: 'end', w: 0.9, h: 1.704, ...WOOD, paint: put(bank({ rows: 12, rowHeight: 0.142, length: 0.9, make: (row) => ({ seed: 131 + row, grey: GREY[(row + 3) % 6] * (row < 6 ? 1 : 0.15), dark: 0.8 + 0.12 * ((row * 7) % 3) / 2, worn: 0.3, dirt: row % 6 === 0 ? 0.9 : 0.15, dust: row >= 6 ? ORE_DUST : null }) })) });
  patches.push({ name: 'cap', w: 1.54, h: 0.2, ...WOOD, density: 256, paint: put(bank({ rows: 4, rowHeight: 0.05, length: 1.54, make: (row) => ({ seed: 161 + row, grey: 0.4, worn: 0.5, dirt: 0.05, roughness: 0.8 }) })) });
  patches.push({ name: 'floor', w: 1.19, h: 0.81, ...WOOD, paint: put(bank({ rows: 6, rowHeight: 0.135, length: 1.19, make: (row) => ({ seed: 171 + row, grey: 0.1, dark: 0.7, worn: 0.2, dirt: row === 5 ? 0.5 : 0.3, dust: row === 5 ? { colour: '#2e2620', amount: 0.4 } : { colour: '#6e382a', amount: 0.75 } }) })) });
  patches.push({ name: 'cover', w: 0.8, h: 2.4, ...WOOD, paint: put(bank({ rows: 8, rowHeight: 0.3, length: 0.8, make: (row) => ({ seed: 181 + row, grey: row === 7 ? 0.2 : 0.5, dark: row === 7 ? 0.7 : 0.85, worn: 0.7, dirt: 0.1, dust: row === 7 ? { colour: '#6e382a', amount: 0.5 } : null }) })) });
  patches.push({ name: 'frame', w: 1.5, h: 0.6, ...WOOD, paint: put(bank({ rows: 5, rowHeight: 0.12, length: 1.5, make: (row) => ({ seed: 191 + row, grey: 0.15, dark: 0.65, worn: 0.25, dirt: 0.6, soot: 0.3 }) })) });
  patches.push({ name: 'frameDark', w: 0.14, h: 0.14, roughness: 0.9, metallic: 0, density: 256, paint: put(plank({ seed: 201, width: 0.14, length: 0.14, grey: 0.1, dark: 0.5, dirt: 0.7, soot: 0.5 })) });
  patches.push({ name: 'endgrain', w: 0.3, h: 0.3, roughness: 0.9, metallic: 0, density: 256, paint: put(endGrain({ seed: 211, width: 0.3, thick: 0.1, dirt: 0.35, dust: { colour: '#3a2c22', amount: 0.3 } })) });
  // the tyre: its circumference wraps; the tread is rubbed bright by the rail, the flange and the sides are rusty
  const { tread: R, flange: F, treadHalf, flangeThickness, innerRadius } = CART.wheel, zi = -treadHalf - flangeThickness;
  const tyreProfile = [[innerRadius, zi], [F - 0.004, zi], [F, zi + 0.004], [F, -treadHalf], [R, -treadHalf + 0.001], [R, treadHalf - 0.003], [R - 0.003, treadHalf], [innerRadius, treadHalf]];
  const s = [0];
  for (let i = 1; i <= tyreProfile.length; i++) s.push(s[i - 1] + Math.hypot(tyreProfile[i % tyreProfile.length][0] - tyreProfile[i - 1][0], tyreProfile[i % tyreProfile.length][1] - tyreProfile[i - 1][1]));
  patches.push({ name: 'wheel', w: 2 * Math.PI * R, h: 0.2, roughness: 0.6, metallic: 0.4, density: 384, paint: put(tyrePaint(s[4], s[6])) });
  patches.push({ name: 'iron', w: 0.5, h: 0.24, roughness: 0.6, metallic: 0.4, density: 320, paint: put(iron({ seed: 221, rust: 0.16, worn: 0.42, blotch: 40, rustFreq: 30, roughness: 0.55, metallic: 0.45 })) });
  patches.push({ name: 'axle', w: 0.9, h: 0.14, roughness: 0.6, metallic: 0.4, density: 320, paint: put(iron({ seed: 226, rust: 0.24, worn: 0.3, blotch: 16, rustFreq: 20, roughness: 0.58, metallic: 0.42 })) });
  patches.push({ name: 'strap', w: 1.5, h: 0.06, roughness: 0.7, metallic: 0.3, density: 320, paint: put(iron({ seed: 231, rust: 0.2, worn: 0.45, blotch: 22, rustFreq: 30, streak: 'u', roughness: 0.66, metallic: 0.35 })) });
  patches.push({ name: 'rivet', w: 0.045, h: 0.015, roughness: 0.5, metallic: 0.5, density: 2500, paint: put(domePaint) });
  patches.push({ name: 'ore', w: 1.28, h: 1.28, roughness: 0.8, metallic: 0.1, density: 256, paint: put(orePaint) });
  return patches;
}
// A rivet head seen from the side: v runs along its profile, 6 mm of flat foot (in the strap) and then the dome.
function domePaint(u, v, out) {
  const t = Math.min(1, Math.max(0, (v - 0.006) / 0.0072));
  out.rough = 0.58 - 0.2 * t;
  out.metal = 0.45 + 0.35 * t;
  return t > 0.75 ? hex('#a4a9ae') : t > 0.2 ? hex('#62666c') : hex('#3a2a1e');
}
function tyrePaint(treadFrom, treadTo) {
  const base = iron({ seed: 241, rust: 0.32, worn: 0.1, period: 2 * Math.PI * CART.wheel.tread, blotch: 9 }), circ = 2 * Math.PI * CART.wheel.tread;
  return (u, v, out) => {
    let c = base(u, v, out);
    // wear: on the tread it is polished steel, in a band that wanders a little
    const wander = 0.0015 * Math.sin((u / circ) * Math.PI * 6);
    // the rail's cap is 46 mm wide where the tyre is 68: a finger's width of rust stays on either side of the band
    if (v > treadFrom + 0.012 + wander && v < treadTo - 0.011 - wander) {
      c = mix(c, hex('#8a8f95'), 0.6 + 0.2 * noise(u * 40, 0, 242));
      out.rough = 0.5;
      out.metal = 0.78;
    }
    return c;
  };
}
// Red ore over a field of metres: dark shale with the red-brown of hematite where it is richest, dull and earthy,
// pitted, with here and there a dusty pale face. Warm, where the coal is blue-black.
const SHALE = ['#3b3033', '#43363a', '#4a3c40'].map(hex), HEMATITE = ['#8e4230', '#9e4a32', '#b45f3b', '#6b3a2c'].map(hex);
const clamp01 = (x) => Math.min(1, Math.max(0, x));
function orePaint(u, v, out) {
  const rich = smooth(0.4, 0.66, fbm(u * 5, v * 5, 301, 3)), veins = 1 - smooth(0.0, 0.05, Math.abs(fbm(u * 11, v * 11, 302, 2) - 0.5));
  let c = shade(SHALE[Math.min(2, Math.floor(clamp01(fbm(u * 26, v * 26, 303, 2)) * 3))], 0.9 + 0.2 * noise(u * 60, v * 60, 304));
  c = mix(c, HEMATITE[Math.min(3, Math.floor(clamp01(fbm(u * 9, v * 9, 305, 2)) * 4))], rich * 0.9);
  c = mix(c, hex('#c47a4a'), 0.5 * veins * rich);
  const pit = hash(Math.floor(u / 0.006), Math.floor(v / 0.006), 306);
  if (pit < 0.05) c = shade(c, 0.55);
  else if (pit < 0.059) c = mix(c, hex('#8f8274'), 0.55); // dust
  out.rough = 0.82 - 0.1 * rich;
  out.metal = 0.2 * rich;
  return c;
}
