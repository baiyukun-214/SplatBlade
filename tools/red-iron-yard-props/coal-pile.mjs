// A heap of coal. A bed of fines with a flat foot and a low crown lies on the ground; the big broken lumps are
// seated on it and lean on each other, smaller lumps in the valleys and at the foot of the big ones, flats of
// fines and spilled pieces on the ground round its rim. The lumps are blocky, with large flat faces turned to the
// their middles cupped like the fracture of coal. Every piece is set down on the ground, the bed or a piece under
// it. Origin: the centre of the footprint on the ground.
import { Shell, TAU } from '../red-iron-forge-props/mesh.mjs';
import { fbm, hash, hex, mix, noise, shade, smooth } from '../red-iron-forge-props/atlas.mjs';
import { addFacets, facetMesh, faceTowards, lumpPoints, placed } from './shapes.mjs';
import { overlap, rayHits, settleTouch } from './solid.mjs';
import { put } from './paint.mjs';

const HEAP = [0.06, -0.02]; // the middle of the mass, off the centre of the footprint
// The bed of fines under the lumps: wider than it is deep, running out to a low shoulder towards -X, its crown
// under the lumps towards +X.
const BED = { at: [-0.01, -0.02], size: [0.86, 0.135, 0.5], seed: 5, crown: [0.1, 0.01] };
const REACH = { x: 0.5, z: 0.44 }; // the footprint every piece is kept inside
// A big lump: where its middle goes, its size, a seed, how many big flat faces it breaks along, and the direction
// the largest of them is turned to (x, y, z): front and a little up, so that the display side shows the fracture.
// Each is brought up to the heap until it leans on the lumps already there; `ride` is how far up their sides it
// may be held, above the bed.
const BIG = [
  { at: [0.15, -0.02], size: [0.36, 0.26, 0.32], seed: 11, facets: 4, face: [0.25, 0.35, 1], roll: 0.3, ride: 0.012 },
  { at: [-0.1, 0.11], size: [0.27, 0.18, 0.24], seed: 12, facets: 3, face: [0.75, 0.3, 0.6], roll: 1.1, ride: 0.03 },
  { at: [0.36, -0.09], size: [0.25, 0.17, 0.23], seed: 13, facets: 3, face: [0.7, 0.3, -0.6], roll: 2.0, ride: 0.03 },
  { at: [-0.01, -0.21], size: [0.28, 0.17, 0.24], seed: 14, facets: 3, face: [-0.2, 0.4, 1], roll: 0.7, ride: 0.03 },
  { at: [0.29, 0.19], size: [0.24, 0.15, 0.21], seed: 15, facets: 2, face: [-0.5, 0.5, 0.8], roll: 1.6, ride: 0.03 },
  { at: [-0.24, -0.07], size: [0.22, 0.15, 0.19], seed: 16, facets: 2, face: [-0.8, 0.4, 0.5], roll: 2.5, ride: 0.03 },
];
// lumps lying in the valleys between the big ones
const TOP = [
  { at: [-0.07, -0.1], size: [0.19, 0.1, 0.15], seed: 21, facets: 3, face: [0.5, 0.6, 0.6], roll: 0.9 },
  { at: [0.34, -0.02], size: [0.17, 0.11, 0.14], seed: 22, facets: 2, face: [-0.3, 0.7, 0.6], roll: 2.2 },
];
// lumps that lean on the big ones at the foot of the bed: (angle from +Z towards +X, how far beyond the rim of
// the bed their middle starts, size, seed). They come no closer to the middle of the heap than 0.23 m.
const FOOT = [
  [-64, 0.0, 0.15, 51], [-24, 0.02, 0.13, 52], [40, 0.02, 0.14, 53], [112, 0.0, 0.15, 54], [168, 0.0, 0.13, 55], [-128, 0.01, 0.14, 56],
];
// flats of fines on the ground against the rim of the bed: (angle, gap between the rim and the flat, width,
// height, seed)
const FINES = [
  [-40, 0.01, 0.11, 0.028, 61], [8, 0.012, 0.1, 0.024, 62], [58, 0.006, 0.12, 0.03, 63], [96, 0.01, 0.09, 0.026, 64], [146, 0.008, 0.11, 0.03, 65],
  [-98, 0.01, 0.1, 0.026, 66], [-152, 0.008, 0.09, 0.024, 67], [-176, 0.012, 0.1, 0.028, 68], [200, 0.01, 0.09, 0.024, 70],
  [-112, 0.004, 0.12, 0.026, 71], [-138, 0.006, 0.1, 0.024, 72], // the last two: the shoulder of fines that runs out to the left
];
// spilled pieces on the ground round the foot: (angle, gap between the rim and the piece, size)
const SPILL = [
  [-58, 0.02, 0.085], [-22, 0.05, 0.07], [12, 0.07, 0.06], [34, 0.03, 0.08], [61, 0.02, 0.06],
  [122, 0.03, 0.07], [151, 0.02, 0.055], [178, 0.02, 0.06], [214, 0.02, 0.065], [247, 0.03, 0.055], [282, 0.04, 0.07], [318, 0.03, 0.055],
  [-100, 0.03, 0.06], [-125, 0.03, 0.055], [30, 0.12, 0.06], [140, 0.1, 0.06], [-80, 0.1, 0.06],
];
const FIELD = { w: 1.5, h: 1.2 }; // the coal texture covers this many metres, in three strips 0.5 wide
const BY_AXIS = [0.5, 0, 1]; // the faces looking along x go into the second strip, those along z into the third

const ring = (deg) => (deg * Math.PI) / 180;
// A point in a direction (angle from +Z towards +X) whose distance from the middle of the bed is the rim of the
// bed that way plus `beyond`.
function around(deg, beyond) {
  const a = BED.size[0] / 2, b = BED.size[2] / 2, c = Math.sin(ring(deg)), s = Math.cos(ring(deg)), r = (a * b) / Math.hypot(b * c, a * s) + beyond;
  return [BED.at[0] + r * c, BED.at[1] + r * s];
}
// Whether a piece set down lies inside the footprint the heap is to have.
const inside = (p) => p.min[0] >= -REACH.x && p.max[0] <= REACH.x && p.min[2] >= -REACH.z && p.max[2] <= REACH.z;
// The points of a mound with a flat foot: rings of points that come in and up to a crown, each point jogged a
// little. Its hull is the mound; the foot ring lies in one plane, so the mound stands on the ground all round.
function moundPoints({ size, seed, crown = [0, 0], rings = [[18, 1, 0], [13, 0.84, 0.2], [10, 0.6, 0.55], [6, 0.3, 0.86]] }) {
  const pts = [];
  rings.forEach(([n, r, h], k) => {
    for (let i = 0; i < n; i++) {
      const a = (TAU * (i + 0.5 * hash(k, 0, seed))) / n, w = 1 - (k ? 0.16 : 0.1) * hash(i, k + 1, seed), lift = h ? 1 + 0.26 * (hash(i, k + 4, seed) - 0.5) : 1;
      pts.push([Math.cos(a) * r * w * (size[0] / 2) + crown[0] * (1 - r), h * lift * size[1], Math.sin(a) * r * w * (size[2] / 2) + crown[1] * (1 - r)]);
    }
  });
  pts.push([crown[0], size[1], crown[1]]);
  return Float64Array.from(pts.flat());
}

export function buildCoalPile() {
  const shells = [], pieces = [];
  let index = 0;
  const addShell = (name, mesh, piece) => {
    const shell = new Shell(name);
    addFacets(shell, { ...mesh, points: piece.points }, { patch: 'coal', offset: [0.02 + 0.05 * hash(index, 5, 77), 0.02 + ((index * 0.29) % 0.74)], flip: hash(index, 3, 77) < 0.5, byAxis: BY_AXIS });
    (shells.push(shell), pieces.push(piece), index++);
    return piece;
  };
  const setDown = (mesh, name, where, supports, yaw) => settleTouch(placed(mesh.points, { yaw, move: [where[0], 0, where[1]] }), mesh.tris, name, supports, { start: 0.7 });

  // ---- the bed of fines
  const bedMesh = facetMesh(moundPoints(BED), { divide: 3, rough: 0.06, seed: BED.seed, scale: 8 });
  const bed = setDown(bedMesh, 'bed', BED.at, [], 0);
  if (!bed) throw new Error('the bed of fines has nowhere to go');
  addShell('bed', bedMesh, bed);
  // the top of the bed at a point, for judging how far up a lump has been pushed
  const bedTop = (x, z) => {
    const hit = rayHits(bed.points, bed.tris, [x, 2, z], [0, -1, 0], { both: false })[0];
    return hit ? 2 - hit.t : 0;
  };

  // ---- lumps. One is brought up to `to` until it leans on what stands there: it starts at `at`, is drawn back if
  // it sits higher than its allowance, then closed in by steps until it would sit higher still. It is not added
  // to the heap: the caller says whether it stays.
  const lump = ({ size, seed, facets, face = null, roll = 0, divide = 4, cup = 0.014, stop = 0.012 }, name, at, to, supports, allow) => {
    let base = lumpPoints({ size, seed, count: size[0] > 0.17 ? 30 : 16, facets, flatness: 0.92, roundness: facets ? 0.24 : 0.42 });
    if (face) base = faceTowards(base, face, roll);
    const mesh = facetMesh(base, { divide, rough: 0.035, cup, cupShare: 0.6, seed, scale: 13 });
    const yaw = (hash(index, 9, 77) - 0.5) * 0.5;
    const dir = [at[0] - to[0], at[1] - to[1]], far0 = Math.hypot(...dir) || 1, unit = [dir[0] / far0, dir[1] / far0];
    let where = [...at], piece = setDown(mesh, name, where, supports, yaw);
    if (!piece) throw new Error(name + ' has nowhere to go');
    for (let back = 0; !allow(piece) && back < 40; back++) ((where = [at[0] + unit[0] * back * 0.02, at[1] + unit[1] * back * 0.02]), (piece = setDown(mesh, name, where, supports, yaw)));
    for (let step = 0; step < 400; step++) {
      const along = Math.hypot(where[0] - to[0], where[1] - to[1]);
      if (along < stop) break;
      const next = [where[0] - unit[0] * Math.min(0.006, along), where[1] - unit[1] * Math.min(0.006, along)], trial = setDown(mesh, name, next, supports, yaw);
      if (!trial || !allow(trial)) break;
      (where = next), (piece = trial);
    }
    return { mesh, piece };
  };
  const keep = (name, { mesh, piece }) => addShell(name, mesh, piece);

  // ---- the big lumps, each leaning on the ones before it
  const big = [];
  for (const [k, b] of BIG.entries()) {
    const allow = (p) => p.min[1] <= bedTop(p.centre[0], p.centre[2]) + b.ride + 1e-4;
    big.push(keep('lump' + k, lump(b, 'lump' + k, b.at, k ? HEAP : b.at, [bed, ...big], allow)));
  }
  // ---- lumps in the valleys, held by the bed and the big ones
  const top = [];
  for (const [k, t] of TOP.entries()) top.push(keep('top' + k, lump(t, 'top' + k, t.at, t.at, [bed, ...big], () => true)));
  // ---- lumps leaning on the big ones at the foot of the bed; one that would stand outside the footprint is left out
  const foot = [];
  for (const [deg, gap, s, seed] of FOOT) {
    const spec = { size: [s, s * 0.62, s * 0.86], seed, facets: 2, face: [Math.sin(ring(deg)) * 0.7, 0.45, Math.cos(ring(deg)) * 0.7], roll: seed % 3 };
    const made = lump({ ...spec, stop: 0.23 }, 'foot' + seed, around(deg, gap), HEAP, [bed, ...big], (p) => p.min[1] <= bedTop(p.centre[0], p.centre[2]) + 0.014 + 1e-4);
    if (inside(made.piece)) foot.push(keep('foot' + seed, made));
  }
  // ---- small pieces on the ground round the foot. One that would lie on the bed's rim or on anything else is
  // drawn out from the middle of the bed, a little at a time, until it lies on the ground; one that then would
  // stand outside the footprint is left out.
  const onTheGround = (mesh, name, where, supports, yaw) => {
    let piece = null;
    for (let out = 0; out < 40; out++, (where = [BED.at[0] + (where[0] - BED.at[0]) * 1.02, BED.at[1] + (where[1] - BED.at[1]) * 1.02])) {
      piece = setDown(mesh, name, where, supports, yaw);
      if (piece && piece.min[1] <= 0.0004 && inside(piece)) return piece;
    }
    return null;
  };
  const fines = [];
  for (const [deg, gap, w, h, seed] of FINES) {
    const mesh = facetMesh(moundPoints({ size: [w, h, w * 0.78], seed, rings: [[10, 1, 0], [6, 0.5, 0.8]] }), { divide: 2, rough: 0.05, seed, scale: 30 });
    const piece = onTheGround(mesh, 'fines' + seed, around(deg, gap + w / 2), [bed, ...big, ...foot, ...fines], hash(seed, 1, 77) * TAU);
    if (piece) fines.push(keep('fines' + seed, { mesh, piece }));
  }
  const spills = [];
  for (const [deg, gap, s] of SPILL) {
    const size = [s * (0.8 + 0.6 * hash(index, 4, 77)), s * (0.6 + 0.5 * hash(index, 5, 77)), s * (0.8 + 0.6 * hash(index, 6, 77))];
    const mesh = facetMesh(lumpPoints({ size, seed: 40 + index, count: 14, facets: hash(index, 7, 77) < 0.4 ? 1 : 0, flatness: 0.9, roundness: 0.5 }), { divide: 1, rough: 0.035, scale: 40 });
    const piece = onTheGround(mesh, 'spill' + index, around(deg, gap + s / 2), [bed, ...big, ...foot, ...fines, ...spills], hash(index, 8, 77) * TAU);
    if (piece) spills.push(keep('spill' + index, { mesh, piece }));
  }
  return { shells, patches: coalPatches(), crease: 34, extra: { lumps: { big: big.length, onTop: top.length, atTheFoot: foot.length, fines: fines.length, spilled: spills.length }, heapCentre: HEAP, reach: REACH } };
}
// ---- texture
// Coal over a field `FIELD` metres across, in three strips by the way a face looks (see BY_AXIS): jet black with a
// slow drift in tone; the bright bands of vitrain a few millimetres thick, lying a little aslant and dying out in
// patches; the cleats that part the coal into blocks, as fine lines that cross them; a dull grey film of dust where
// it has settled, most of all on what faces up; and now and then a fleck of pyrites. Warm, where the forged iron of
// the cart is blue-black. The lumps stand on a bed of fines with flats of the same round its foot.
const COAL = ['#26211f', '#2b2523', '#312a27'].map(hex), VITRAIN = hex('#463a35'), CLEAT = hex('#5a4d44'), FILM = hex('#565250');
function coalPaint(u, v, out) {
  // one strip of the patch per direction a face looks along: the same coal, but dust settles on what faces up, and
  // the faces that face the front keep more of their lustre
  const region = Math.min(2, Math.floor(u / 0.5)), dustScale = [1.35, 1, 0.85][region], tone = [1.04, 0.9, 1.08][region];
  u = u - region * 0.5;
  const drift = fbm(u * 6, v * 6, 201, 3);
  let c = shade(COAL[Math.min(2, Math.floor(clamp01(drift) * 3))], 0.88 + 0.24 * fbm(u * 24, v * 24, 202, 2));
  // vitrain: bright bands about 6 mm thick, running along u, wandering, and only where the coal is banded
  const aslant = 0.03 * (noise(u * 3.5, v * 3.5, 210) - 0.5) + 0.006 * (noise(u * 12, v * 12, 211) - 0.5);
  const across = (v + aslant) / 0.0062, f = across - Math.floor(across), banded = smooth(0.42, 0.62, fbm(u * 5, v * 5, 212, 2));
  const bright = smooth(0.08, 0.3, f) * (1 - smooth(0.5, 0.8, f)) * banded * [0, 1, 1][region]; // not banded on what faces up: there lies the fines
  c = mix(c, VITRAIN, 0.38 * bright);
  // cleats: a fine line every few centimetres, across the bands and (fainter) along them, each one wavering
  const line = (along, across_, pitch, width, seed) => {
    const pos = along + 0.012 * (noise(across_ * 9, along * 2, seed) - 0.5), cell = Math.floor(pos / pitch), t = pos / pitch - cell;
    return hash(cell, 7, seed) < 0.7 ? 1 - smooth(0.0, width, Math.abs(t - 0.1 - 0.5 * hash(cell, 8, seed))) : 0;
  };
  const cleat = Math.max(line(u, v, 0.075, 0.03, 220), 0.6 * line(v, u, 0.12, 0.02, 221));
  c = mix(c, CLEAT, 0.3 * cleat * (1 - 0.6 * bright) * [0.5, 1, 1][region]);
  // dust: the dull grey film that settles on coal that has stood a while
  const dust = smooth(0.4, 0.78, fbm(u * 9, v * 9, 206, 3)), film = Math.min(1, dust * dustScale);
  c = mix(c, FILM, 0.6 * film);
  if (dust > 0.3 && hash(Math.floor(u / 0.0025), Math.floor(v / 0.0025), 207) < 0.05) c = shade(c, 1.2); // grains of ash in the dust
  // pyrites: a few dull brass flecks, on coal the dust has not reached
  const pyrites = hash(Math.floor(u / 0.0032), Math.floor(v / 0.0032), 208) < 0.0001 && dust < 0.3;
  if (pyrites) c = hex('#6e6240');
  out.rough = 0.56 + 0.08 * (fbm(u * 13, v * 13, 209, 2) - 0.5) - 0.08 * bright + 0.08 * cleat + 0.3 * film;
  out.metal = pyrites ? 0.5 : 0;
  return shade(c, tone);
}
const clamp01 = (x) => Math.min(1, Math.max(0, x));
export function coalPatches() {
  return [{ name: 'coal', w: FIELD.w, h: FIELD.h, density: 256, roughness: 0.5, metallic: 0, paint: put(coalPaint) }];
}
