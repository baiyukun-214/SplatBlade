// The anvil on its stump. The iron is three closed shells that interpenetrate by design (the horn's root and the
// pedestal's top sit inside the body, the foot sits 5 mm into the wood): the body with a flat face, a square
// hardy hole and a round pritchel hole cut into it; the horn tapering to a blunt point towards +X; the waisted
// pedestal with four splayed feet. The stump is three sectors split by drying cracks, the lower parts of two
// cracks filled by thin wedges so they taper to an end, and two riveted iron hoops. Origin: the centre of the
// stump's bottom face. Everything is in metres; the iron's own coordinates start at its foot.
import { Shell, join, roundedRectSegments } from './mesh.mjs';
import { bowl, clamp, fbm, hash, hex, mix, noise, segmentDistance, shade, smooth } from './atlas.mjs';

export const ANVIL = { faceY: 0.68, stumpTop: 0.44, stumpFoot: 0.72, stumpCrown: 0.64, horn: '+X', overallLength: 0.742 }; // the iron alone, heel to horn tip; the stump is wider than the heel

const TOP = ANVIL.stumpTop, IRON_Y = ANVIL.faceY - 0.245; // the iron is 0.245 tall and sits 5 mm into the wood
const X_HEEL = -0.31, X_STEP = 0.145, X_TIP = 0.432;
const Y_BOT = 0.1, Y_TOP = 0.245, HW = 0.125;
const HARDY = { x: [-0.269, -0.255], z: [-0.007, 0.007], depth: 0.055 }; // square, for the hardy tools
const PRITCHEL = { x: [-0.228, -0.218], z: [-0.005, 0.005], depth: 0.04 }; // round in appearance, punched
const COLUMNS = [-0.119, -0.08, -0.045, -0.018, -0.007, -0.005, 0.005, 0.007, 0.018, 0.045, 0.08, 0.119];
const NICKS = [[-0.2, 1], [-0.07, -1], [0.03, 1], [0.1, -1]]; // [x, side]: small bites out of the face's long edges
export const MARKS = [ // hammer marks on the face: x, z, radius
  [-0.24, 0.052, 0.006], [-0.19, -0.058, 0.005], [-0.15, 0.062, 0.007], [-0.12, -0.05, 0.005], [-0.09, 0.07, 0.006], [-0.05, -0.066, 0.005], [-0.02, 0.055, 0.006], [0.01, -0.06, 0.007], [0.04, 0.066, 0.005], [0.065, -0.052, 0.006], [0.09, 0.058, 0.006], [0.115, -0.064, 0.005], [0.13, 0.03, 0.005], [0.125, -0.028, 0.005],
];

// ---- the iron body
function halfWidth(x) {
  let hw = HW;
  const heelR = 0.03, stepR = 0.012;
  if (x < X_HEEL + heelR) hw -= heelR - Math.sqrt(Math.max(0, heelR * heelR - (X_HEEL + heelR - x) ** 2));
  if (x > X_STEP - stepR) hw -= stepR - Math.sqrt(Math.max(0, stepR * stepR - (x - (X_STEP - stepR)) ** 2));
  return hw;
}
// The underside of the body is deepest over the waist and rises towards the heel and towards the horn.
const bottomAt = (x) =>
  Y_BOT + 0.05 * Math.pow(clamp((-0.21 - x) / 0.1), 1.2) + 0.04 * Math.pow(clamp((x - 0.02) / 0.125), 1.6);
// A section of the body in the (z, y) plane: flat top between two rounded long edges, sides that lean in a
// little towards the bottom, a chamfered bottom. Returned as the segments that make up its closed outline.
function bodySection(x) {
  const hw = halfWidth(x), rt = Math.min(0.006, hw * 0.4), rb = 0.005, taper = 0.006, Y_BOT = bottomAt(x);
  const arc = (cz, cy, r, a0, a1, n) => Array.from({ length: n + 1 }, (_, k) => [cz + r * Math.cos(a0 + ((a1 - a0) * k) / n), cy + r * Math.sin(a0 + ((a1 - a0) * k) / n)]);
  const line = (p0, p1, n) => Array.from({ length: n + 1 }, (_, k) => [p0[0] + ((p1[0] - p0[0]) * k) / n, p0[1] + ((p1[1] - p0[1]) * k) / n]);
  const TL = arc(-(hw - rt), Y_TOP - rt, rt, Math.PI, Math.PI / 2, 3);
  const top = COLUMNS.map((z) => [(z * (hw - rt)) / 0.119, Y_TOP]);
  const TR = arc(hw - rt, Y_TOP - rt, rt, Math.PI / 2, 0, 3);
  const right = line([hw, Y_TOP - rt], [hw - taper, Y_BOT + rb], 3);
  const BR = arc(hw - taper - rb, Y_BOT + rb, rb, 0, -Math.PI / 2, 1);
  const bottom = line([hw - taper - rb, Y_BOT], [-(hw - taper - rb), Y_BOT], 3);
  const BL = arc(-(hw - taper - rb), Y_BOT + rb, rb, -Math.PI / 2, -Math.PI, 1);
  const left = line([-(hw - taper), Y_BOT + rb], [-hw, Y_TOP - rt], 3);
  return { TL, top, TR, right, BR, bottom, BL, left };
}
const LOOP = join(...Object.values(bodySection(0))); // the outline in order: 31 points, closed
LOOP.pop();
const N_LOOP = LOOP.length; // 31
const TOP_FIRST = bodySection(0).TL.length - 1; // loop index of the face's left top edge; the face's columns follow
const TOP_LAST = TOP_FIRST + COLUMNS.length - 1; // and its right top edge closes the face
const U = []; // the part under the face: right top edge, down, along the bottom, up, to the left top edge
for (let i = TOP_LAST; i < N_LOOP; i++) U.push(i);
for (let i = 0; i <= TOP_FIRST; i++) U.push(i);
// arc length along that part, from the right top edge
const U_V = [0];
for (let j = 1; j < U.length; j++) U_V.push(U_V[j - 1] + Math.hypot(LOOP[U[j]][0] - LOOP[U[j - 1]][0], LOOP[U[j]][1] - LOOP[U[j - 1]][1]));
const U_LENGTH = U_V[U_V.length - 1];
const TOP_V = LOOP[TOP_FIRST][1] - Y_BOT; // texture v of the face on the side strip
// Where the body is cut: every 18 mm, closer through the heel's rounded corners, and exactly at the edges of the
// holes, which no other section may come near.
const HOLE_EDGES = [HARDY, PRITCHEL].flatMap((h) => h.x);
const SECTION_XS = (() => {
  const xs = [];
  for (let x = X_HEEL; x < X_STEP - 1e-6; x += 0.018) xs.push(+x.toFixed(4));
  xs.push(X_STEP, -0.305, -0.298, -0.29, -0.281, 0.138);
  const keep = xs.filter((x) => !HOLE_EDGES.some((e) => Math.abs(e - x) < 0.005));
  return [...keep, ...HOLE_EDGES].sort((a, b) => a - b);
})();
const indexOfX = (x) => SECTION_XS.findIndex((o) => Math.abs(o - x) < 1e-6);
// The long edges of the face are nibbled by the hammer at a few places.
const nick = (x, side) => NICKS.reduce((d, [nx, nside]) => d + (nside === side ? 0.0024 * bowl(Math.abs(x - nx), 0.011) : 0), 0);

function buildBody() {
  const shell = new Shell('body');
  const loopOf = SECTION_XS.map((x) => {
    const s = bodySection(x);
    const segs = join(...Object.values(s));
    segs.pop();
    return segs.map(([z, y], i) => {
      let yy = y;
      // the top edge and the first facet of its rounding dip at the nicks
      if (i === TOP_FIRST || i === TOP_LAST) yy -= nick(x, i === TOP_FIRST ? -1 : 1);
      else if (i === TOP_FIRST - 1 || i === TOP_LAST + 1) yy -= 0.55 * nick(x, i === TOP_FIRST - 1 ? -1 : 1);
      return shell.corner(x, yy, z, 'side', x - X_HEEL, i >= TOP_LAST ? U_V[i - TOP_LAST] : i <= TOP_FIRST ? U_V[i + (N_LOOP - TOP_LAST)] : 0);
    });
  });
  const topOf = SECTION_XS.map((x, r) =>
    COLUMNS.map((z, c) => shell.at(loopOf[r][TOP_FIRST + c][0], 'face', x - X_HEEL, z * (halfWidth(x) - 0.006) / 0.119 + HW)),
  );
  // sides and bottom
  for (let r = 0; r + 1 < SECTION_XS.length; r++)
    for (let j = 0; j + 1 < U.length; j++) shell.quad(loopOf[r][U[j]], loopOf[r][U[j + 1]], loopOf[r + 1][U[j + 1]], loopOf[r + 1][U[j]]);
  // the face, minus the holes
  const inHole = (r, c) => [HARDY, PRITCHEL].some((h) => SECTION_XS[r] >= h.x[0] - 1e-6 && SECTION_XS[r + 1] <= h.x[1] + 1e-6 && COLUMNS[c] >= h.z[0] - 1e-6 && COLUMNS[c + 1] <= h.z[1] + 1e-6);
  for (let r = 0; r + 1 < SECTION_XS.length; r++)
    for (let c = 0; c + 1 < COLUMNS.length; c++) if (!inHole(r, c)) shell.quad(topOf[r][c], topOf[r][c + 1], topOf[r + 1][c + 1], topOf[r + 1][c]);
  // heel and step end faces
  const capUv = (mirror) => (x, y, z) => [mirror ? HW - z : z + HW, y - Y_BOT];
  shell.fan(loopOf[0].map((corner, i) => shell.at(corner[0], 'heel', LOOP[i][0] + HW, LOOP[i][1] - Y_BOT)), 'heel', [X_HEEL, (Y_TOP + Y_BOT) / 2, 0], capUv(false));
  const last = SECTION_XS.length - 1;
  shell.fan(loopOf[last].map((corner, i) => shell.at(corner[0], 'heel', 2 * HW - (LOOP[i][0] + HW), LOOP[i][1] - Y_BOT)), 'heel', [X_STEP, (Y_TOP + Y_BOT) / 2, 0], capUv(true));
  // the holes: four walls and a floor each
  for (const h of [HARDY, PRITCHEL]) {
    const r0 = indexOfX(h.x[0]), r1 = indexOfX(h.x[1]), c0 = COLUMNS.findIndex((z) => z === h.z[0]), c1 = COLUMNS.findIndex((z) => z === h.z[1]);
    const yb = Y_TOP - h.depth;
    const bottom = (r, c) => shell.corner(SECTION_XS[r], yb, COLUMNS[c], 'hole', SECTION_XS[r] - X_HEEL, COLUMNS[c] + HW);
    for (let c = c0; c < c1; c++) {
      shell.quad(topOf[r0][c], topOf[r0][c + 1], bottom(r0, c + 1), bottom(r0, c));
      shell.quad(topOf[r1][c + 1], topOf[r1][c], bottom(r1, c), bottom(r1, c + 1));
    }
    for (let r = r0; r < r1; r++) {
      shell.quad(topOf[r + 1][c0], topOf[r][c0], bottom(r, c0), bottom(r + 1, c0));
      shell.quad(topOf[r][c1], topOf[r + 1][c1], bottom(r + 1, c1), bottom(r, c1));
    }
    for (let r = r0; r < r1; r++) for (let c = c0; c < c1; c++) shell.quad(bottom(r, c), bottom(r, c + 1), bottom(r + 1, c + 1), bottom(r + 1, c));
  }
  return shell;
}

// ---- the horn
const HORN_S = [-0.06, 0, 0.08, 0.17, 0.27, 0.38, 0.5, 0.62, 0.73, 0.83, 0.91, 0.965, 0.99, 1];
function hornShape(s) {
  const t = clamp(s, 0, 1), k = s < 0 ? 1.03 : 1;
  return {
    yc: 0.156 + 0.02 * Math.pow(t, 1.7),
    hh: (0.004 + 0.052 * Math.pow(1 - t, 0.75)) * k,
    hw: (0.004 + 0.1 * Math.pow(1 - t, 0.7)) * k,
  };
}
function hornLoop(s) {
  if (s >= 1) return Array.from({ length: 28 }, () => [0, hornShape(1).yc]); // the blunt tip is one point
  const { yc, hh, hw } = hornShape(s);
  const segs = roundedRectSegments(hw, hh, Math.min(hw, hh) * 0.92, 5, 2, 2, 2);
  const loop = join(...Object.values(segs));
  loop.pop();
  return loop.map(([z, y]) => [z, y + yc]);
}
const HORN_LOOP = hornLoop(0);
const HORN_V = [0];
for (let j = 1; j <= HORN_LOOP.length; j++) HORN_V.push(HORN_V[j - 1] + Math.hypot(HORN_LOOP[j % HORN_LOOP.length][0] - HORN_LOOP[j - 1][0], HORN_LOOP[j % HORN_LOOP.length][1] - HORN_LOOP[j - 1][1]));
function buildHorn() {
  const shell = new Shell('horn');
  const x = (s) => X_STEP + s * (X_TIP - X_STEP);
  const rows = HORN_S.map((s) => hornLoop(s).map(([z, y], i) => shell.corner(x(s), y, z, 'horn', x(s) - 0.128, HORN_V[i])));
  shell.strip(rows, true);
  shell.fan(rows[0], 'iron', [x(HORN_S[0]), hornShape(HORN_S[0]).yc, 0], () => [0.01, 0.01]);
  return shell;
}

// ---- the pedestal: waist and four feet, one smooth profile from the foot to under the body
// ---- the pedestal: a waisted column on four splayed feet, one smooth profile from the foot to under the body
const PED_CX = (X_HEEL + X_STEP) / 2; // the waist sits under the middle of the body
// key levels of the profile: [height, half length, half width, corner radius, pinch of the sides between the feet]
const PED_KEYS = [
  [0.0, 0.194, 0.136, 0.04, 0.1],
  [0.006, 0.204, 0.146, 0.044, 0.1],
  [0.022, 0.203, 0.145, 0.048, 0.085],
  [0.04, 0.186, 0.122, 0.062, 0.05],
  [0.06, 0.16, 0.09, 0.072, 0.02],
  [0.08, 0.142, 0.066, 0.074, 0],
  [0.098, 0.14, 0.078, 0.072, 0],
  [0.118, 0.15, 0.098, 0.072, 0],
];
// Catmull-Rom through the key levels, t counting levels
function pedLevel(t) {
  const n = PED_KEYS.length, i = Math.min(n - 2, Math.max(0, Math.floor(t))), f = t - i;
  const at = (k) => PED_KEYS[Math.min(n - 1, Math.max(0, k))];
  const p0 = at(i - 1), p1 = at(i), p2 = at(i + 1), p3 = at(i + 2);
  return p1.map((_, c) => 0.5 * (2 * p1[c] + (p2[c] - p0[c]) * f + (2 * p0[c] - 5 * p1[c] + 4 * p2[c] - p3[c]) * f * f + (3 * p1[c] - p0[c] - 3 * p2[c] + p3[c]) * f * f * f));
}
function pedRing(t) {
  const [y, a, b, r, c] = pedLevel(t);
  const segs = roundedRectSegments(a, b, r, 4, 5, 9, 9);
  const loop = join(...Object.values(segs));
  loop.pop();
  return {
    y,
    points: loop.map(([px, pz]) => {
      const pinch = 1 - c * Math.sin(2 * Math.atan2(pz, px)) ** 2; // the sides give way between the four feet
      return [PED_CX + px * pinch, pz * pinch];
    }),
  };
}
const PED_RINGS = 16;
const pedPerimeter = (points) => {
  const u = [0];
  for (let i = 1; i <= points.length; i++) u.push(u[i - 1] + Math.hypot(points[i % points.length][0] - points[i - 1][0], points[i % points.length][1] - points[i - 1][1]));
  return u;
};
const PED_U = pedPerimeter(pedRing(1).points);
function buildPedestal() {
  const shell = new Shell('pedestal');
  let v = 0, prev = null;
  const rows = [];
  for (let k = 0; k <= PED_RINGS; k++) {
    const ring = pedRing((k * (PED_KEYS.length - 1)) / PED_RINGS);
    if (prev) v += Math.hypot(ring.y - prev.y, ring.points[0][0] - prev.points[0][0]);
    prev = ring;
    rows.push(ring.points.map(([x, z], i) => shell.corner(x, ring.y, z, 'pedestal', PED_U[i], v)));
  }
  shell.strip(rows, true);
  shell.fan(rows[0], 'iron', [PED_CX, 0, 0], () => [0.02, 0.02]);
  shell.fan(rows[rows.length - 1], 'iron', [PED_CX, PED_KEYS[PED_KEYS.length - 1][0], 0], () => [0.02, 0.02]);
  shell.vLength = v;
  return shell;
}

// ---- the stump
const STUMP_R = (y) => 0.348 - (0.028 / TOP) * y + 0.012 * Math.max(0, 1 - y / 0.04) ** 2; // 0.72 across at the ground, 0.64 under the anvil
const TAU = Math.PI * 2;
const ridge = (theta, y) => 0.6 * Math.sin(theta * 11 + 1.3 * (noise((theta / TAU) * 3, y * 4, 81, 3) - 0.5) * 2) + 0.4 * (noise((theta / TAU) * 26, y * 7, 82, 26) - 0.5) * 2;
const barkR = (theta, y) => STUMP_R(y) * (1 + 0.016 * ridge(theta, y));
// the drying cracks: angle from +Z towards +X, and the height up to which the crack has closed again
export const SPLITS = [
  { phi: (-62 * Math.PI) / 180, closed: 0.2 },
  { phi: (38 * Math.PI) / 180, closed: 0 },
  { phi: (152 * Math.PI) / 180, closed: 0.3 },
];
const GAP = 0.009; // half-angle of an open crack: 6 mm wide at the bark
const wobble = (k, r, y) => 0.01 * (noise(r * 24 + k * 7.3, y * 14, 83) - 0.5); // the split faces are not quite flat
const dish = (r) => 0.004 * Math.max(0, 1 - (r / 0.33) ** 2); // the sawn top has cupped a little
// The edge a sector's radial face makes with the bark at height y, on side `sign` of split k: an angle and
// the radius that goes with it, so that the bark's edge column and the face's outer column are the same points.
function edge(k, sign, y) {
  let r = STUMP_R(y), th = 0;
  for (let it = 0; it < 6; it++) {
    th = splitTheta(k, sign, r, y);
    r = barkR(th, y);
  }
  return { th, r };
}
const splitTheta = (k, sign, r, y) => SPLITS[k].phi + sign * GAP + wobble(k, r, y);
const at = (theta, r, y) => [r * Math.sin(theta), y, r * Math.cos(theta)];
// Texture coordinate along the bark, in metres: zero at the back of the stump so that the seam is out of sight.
const barkU = (theta) => ((((theta - Math.PI) % TAU) + TAU) % TAU) * 0.34;

// One third of the stump between two cracks: bark, two split faces, the sawn top and the bottom. Every row of the
// bark lists the (angle, radius) of its columns; the faces and the top and bottom grids are built from the same
// pairs, so the shell closes without a seam.
function buildSector(k) {
  const shell = new Shell('sector' + k);
  const kA = k, kB = (k + 1) % 3;
  const topY = TOP + (k - 1) * 0.001;
  const nTheta = Math.max(6, Math.round(((SPLITS[kB].phi - SPLITS[kA].phi + TAU) % TAU) * 7.2)), nr = 4, ny = 8;
  const ys = Array.from({ length: ny + 1 }, (_, i) => (topY * i) / ny);
  const topOf = (i, r) => (i === ny ? topY - dish(r) : ys[i]);
  // The bark row at height y: columns from one crack round to the other, each on the bark at its own angle. The
  // sweep always goes onwards from this sector's first crack to the next one, the second angle unwrapped past the
  // first: for one sector in three it is numerically the smaller, and sweeping straight back to it would lay that
  // sector over its neighbours and leave its own third of the stump empty.
  const barkRow = (y) => {
    const a = edge(kA, 1, y), b = edge(kB, -1, y);
    return Array.from({ length: nTheta + 1 }, (_, j) => {
      if (j === 0) return a;
      if (j === nTheta) return b;
      let th = a.th + (((b.th - a.th + TAU) % TAU) * j) / nTheta, r = barkR(th, y);
      for (let it = 0; it < 3; it++) {
        const ta = splitTheta(kA, 1, r, y), tb = ta + ((splitTheta(kB, -1, r, y) - ta + TAU) % TAU);
        th = ta + ((tb - ta) * j) / nTheta;
        r = barkR(th, y);
      }
      return { th, r };
    });
  };
  const rows = ys.map((y) => barkRow(y));
  shell.strip(rows.map((row, i) => row.map(({ th, r }) => shell.corner(...at(th, r, topOf(i, r)), 'bark', barkU(th), ys[i]))));
  // the two split faces; their outer column is the bark's edge column and their top row follows the dished top
  for (const [side, kk, sign] of [
    [0, kA, 1],
    [nTheta, kB, -1],
  ])
    shell.strip(
      rows.map((row, i) =>
        Array.from({ length: nr + 1 }, (_, j) => {
          const { r: re } = row[side], r = (re * j) / nr;
          return shell.corner(...at(splitTheta(kk, sign, r, ys[i]), r, topOf(i, r)), 'split', r, ys[i]);
        }),
      ),
    );
  // the sawn top and the bottom, as grids from the axis out to the bark
  for (const [i, patch] of [
    [ny, 'endgrain'],
    [0, 'wood'],
  ]) {
    const row = rows[i], y = ys[i];
    shell.strip(
      Array.from({ length: nr + 1 }, (_, jr) =>
        row.map(({ th: thEdge, r: rOut }, j) => {
          const r = (rOut * jr) / nr;
          const ta = splitTheta(kA, 1, r, y), tb = ta + ((splitTheta(kB, -1, r, y) - ta + TAU) % TAU);
          const [x, , z] = at(ta + ((tb - ta) * j) / nTheta, r, y);
          const yy = topOf(i, r);
          return shell.corner(x, yy, z, patch, patch === 'endgrain' ? x + 0.365 : 0.01, patch === 'endgrain' ? z + 0.365 : 0.01);
        }),
      ),
    );
  }
  return shell;
}
// A thin wedge that fills the lower part of a crack between heights y0 and y1, so that the crack narrows to an
// end instead of stopping square. Its sides are the two split faces brought to `share` of their distance.
function buildFill(k, y0, y1, share) {
  const shell = new Shell('fill');
  const half = GAP * share, phi = SPLITS[k].phi;
  const side = (sign, r, y) => phi + sign * half + wobble(k, r, y);
  // the bark over the wedge: four columns, each with the radius its own angle gives
  const columns = [y0, y1].map((y) =>
    Array.from({ length: 4 }, (_, j) => {
      let r = STUMP_R(y), th = phi;
      for (let it = 0; it < 2; it++) {
        th = side(-1, r, y) + ((side(1, r, y) - side(-1, r, y)) * j) / 3;
        r = barkR(th, y);
      }
      th = side(-1, r, y) + ((side(1, r, y) - side(-1, r, y)) * j) / 3;
      return { th, r, y };
    }),
  );
  shell.strip(columns.map((col) => col.map((p) => shell.corner(...at(p.th, p.r, p.y), 'bark', barkU(p.th), p.y))));
  for (const [j, sign] of [
    [0, -1],
    [3, 1],
  ])
    shell.strip(
      columns.map((col) =>
        Array.from({ length: 3 }, (_, jr) => {
          const { r: re, y } = col[j], r = (re * jr) / 2;
          return shell.corner(...at(side(sign, r, y), r, y), 'split', r, y);
        }),
      ),
    );
  for (const col of columns) {
    const { y } = col[0];
    shell.strip(
      Array.from({ length: 3 }, (_, jr) =>
        col.map((p, j) => {
          const r = (p.r * jr) / 2, a = side(-1, r, y);
          return shell.corner(...at(a + ((side(1, r, y) - a) * j) / 3, r, y), 'split', r, y);
        }),
      ),
    );
  }
  return shell;
}

// ---- the hoops and their rivets
const HOOP_Y = [0.095, 0.372];
function hoopProfile(y) {
  const R = STUMP_R(y), ri = R - 0.004, ro = R + 0.0095, h = 0.013, ch = 0.003;
  return { ro, points: [[ri, -h], [ro - ch, -h], [ro, -h + ch], [ro, h - ch], [ro - ch, h], [ri, h]] };
}
function buildHoop(y, index) {
  const shell = new Shell('hoop' + index);
  const { points } = hoopProfile(y);
  const v = [0];
  for (let i = 1; i <= points.length; i++) v.push(v[i - 1] + Math.hypot(points[i % points.length][0] - points[i - 1][0], points[i % points.length][1] - points[i - 1][1]));
  // the band follows the bark it was hammered onto: at each angle it sits at the bark's radius there
  const n = 44, R = STUMP_R(y), base = STUMP_R(y);
  const rows = points.concat([points[0]]).map(([r, dy], p) =>
    Array.from({ length: n }, (_, i) => {
      const th = (TAU * i) / n;
      const patch = `hoop${index}_${i < n / 2 ? 'a' : 'b'}`;
      return shell.corner(...at(th, r - base + barkR(th, y), y + dy), patch, th * R - (i < n / 2 ? 0 : Math.PI * R), v[p]);
    }),
  );
  shell.strip(rows, true);
  return shell;
}
function buildRivet(phi, y) {
  const shell = new Shell('rivet');
  const { ro } = hoopProfile(y), on = ro + (barkR(phi, y) - STUMP_R(y)); // the band's outer face at this angle
  const n = [Math.sin(phi), 0, Math.cos(phi)], t = [Math.cos(phi), 0, -Math.sin(phi)];
  const point = (off, rho, a) => [n[0] * off + t[0] * rho * Math.cos(a), y + rho * Math.sin(a), n[2] * off + t[2] * rho * Math.cos(a)];
  const ring = (off, rho, v) => Array.from({ length: 8 }, (_, i) => shell.corner(...point(ro + off, rho, (TAU * i) / 8), 'rivet', 0.5 + 0.5 * Math.cos((TAU * i) / 8), v));
  const base = ring(-0.0006, 0.0046, 0), mid = ring(0.0019, 0.0033, 0.55);
  const tip = shell.corner(...point(on + 0.0027, 0, 0), 'rivet', 0.5, 0.95);
  shell.strip([base, mid], true);
  for (let i = 0; i < 8; i++) shell.tri(mid[i], mid[(i + 1) % 8], tip);
  const centre = shell.corner(...point(on - 0.0006, 0, 0), 'rivet', 0.5, 0.5);
  for (let i = 0; i < 8; i++) shell.tri(centre, base[(i + 1) % 8], base[i]);
  return shell;
}
const RIVETS = [
  [-0.13, 0],
  [0.13, 0],
  [-0.13, 1],
  [0.13, 1],
];

export function buildAnvil() {
  const lift = (shell) => {
    for (let i = 1; i < shell.xyz.length; i += 3) shell.xyz[i] += IRON_Y;
    return shell;
  };
  const iron = [buildBody(), buildHorn(), buildPedestal()].map(lift);
  const stump = [0, 1, 2].map((k) => buildSector(k));
  for (const [k, split] of SPLITS.entries()) {
    if (!split.closed) continue;
    const c = split.closed;
    stump.push(buildFill(k, 0, c * 0.55, 0.98), buildFill(k, c * 0.55, c * 0.82, 0.7), buildFill(k, c * 0.82, c, 0.38));
  }
  const hoops = HOOP_Y.map((y, i) => buildHoop(y, i));
  const rivets = RIVETS.map(([phi, i]) => buildRivet(phi, HOOP_Y[i]));
  return { shells: [...iron, ...stump, ...hoops, ...rivets], patches: anvilPatches(iron[2].vLength) };
}

// ---- texture
// Blue-black wrought iron: large soft blotches of tone, forging streaks along u, hammer marks, a few rust flecks.
const IRON = ['#282c35', '#2a2e38', '#2c303b', '#2f3440'].map(hex);
const RUST = hex('#6b4527'), STEEL_EDGE = hex('#767c86'), SOOT = hex('#1b1e25');
function ironBase(u, v, seed, out, marks = []) {
  const blot = Math.min(3, Math.floor(clamp(fbm(u * 9 + seed * 3.1, v * 9, seed, 3), 0, 0.999) * 4));
  let c = shade(IRON[blot], 1 + 0.07 * (noise(u * 46 + seed, v * 170, seed + 1) - 0.5));
  for (const [mu, mv, ru, rv] of marks) {
    const e = Math.hypot((u - mu) / ru, (v - mv) / rv);
    if (e < 1) c = shade(c, (0.86 + 0.26 * e) * (v - mv < 0 ? 1.06 : 1)); // a dent, its upper part catching light
  }
  if (hash(Math.floor(u / 0.009), Math.floor(v / 0.009), seed + 5) < 0.0025) c = RUST;
  out.rough = 0.6;
  out.metal = 0.35;
  return c;
}
const SIDE_MARKS = [[0.06, 0.06, 0.012, 0.008], [0.17, 0.1, 0.01, 0.007], [0.3, 0.07, 0.013, 0.008], [0.11, 0.49, 0.011, 0.007], [0.26, 0.46, 0.012, 0.008], [0.39, 0.5, 0.009, 0.006]];
function sidePaint(u, v, out) {
  let c = ironBase(u, v, 21, out, SIDE_MARKS);
  const worn = 1 - smooth(0, 0.0094, Math.min(v, U_LENGTH - v)); // the long edges of the face, worn to bright steel
  c = mix(c, STEEL_EDGE, 0.7 * worn);
  out.rough -= 0.15 * worn;
  out.metal += 0.2 * worn;
  const up = v < 0.27 ? clamp((0.1434 - v) / 0.134) : clamp((v - 0.4092) / 0.134); // height above the bottom, on either side
  c = mix(c, SOOT, 0.5 * (1 - smooth(0, 0.55, up)));
  if (v > 0.1513 && v < 0.4013) c = mix(c, hex('#171a20'), 0.6); // the underside
  return c;
}
const FACE = ['#5d636c', '#656b74', '#6d737c'].map(hex);
function facePaint(u, v, out) {
  const x = u + X_HEEL, z = v - HW;
  let c = shade(FACE[Math.min(2, Math.floor(fbm(u * 12, v * 12, 31, 3) * 3))], 1 + 0.05 * (noise(u * 70, v * 260, 32) - 0.5));
  out.rough = 0.56;
  out.metal = 0.4;
  // the narrow bright wear where the work has been hammered
  const zc = 0.004 * Math.sin((x + 0.1) * 11) + 0.006 * (noise(x * 9, 0, 33) - 0.5);
  const w = 0.013 + 0.006 * noise(x * 14, 1, 34);
  const fade = smooth(X_HEEL + 0.05, X_HEEL + 0.1, x) * (1 - smooth(X_STEP - 0.05, X_STEP - 0.012, x));
  const d = Math.abs(z - zc) / w;
  if (d < 1.35) {
    const core = (1 - smooth(0.5, 1, d)) * fade;
    c = mix(mix(c, hex('#a9aeb4'), 0.35 * fade * (1 - smooth(1, 1.35, d))), hex('#c9cdd0'), 0.8 * core);
    out.rough -= 0.16 * core;
    out.metal += 0.2 * core;
  }
  for (const [mx, mz, r] of MARKS) {
    const e = Math.hypot((x - mx) / r, (z - mz) / r);
    if (e >= 1) continue;
    c = shade(c, 0.78 + 0.22 * e);
    if (e > 0.8 && x + z < mx + mz) c = shade(c, 1.1);
  }
  for (const [nx, side] of NICKS) if (Math.abs(x - nx) < 0.009 && side * z > 0.11) c = mix(c, hex('#3a3f47'), 0.8);
  for (const h of [HARDY, PRITCHEL]) {
    const cx = (h.x[0] + h.x[1]) / 2;
    const ring = Math.max(Math.abs(x - cx) - (h.x[1] - h.x[0]) / 2, Math.abs(z) - (h.z[1] - h.z[0]) / 2);
    if (ring > 0 && ring < 0.006) c = shade(c, 0.78); // soot around the holes
  }
  c = mix(c, hex('#6f6b67'), 0.22 * smooth(0.08, X_STEP, x)); // the straw tint of heat near the horn
  // ash and hammer scale blown across the heel end
  const speck = hash(Math.floor((x + 0.4) / 0.006), Math.floor((z + 0.2) / 0.006), 35), toward = 1 - smooth(-0.24, -0.06, x);
  if (speck < 0.012 * toward) c = hex('#aeb1b3');
  else if (speck < 0.02 * toward) c = hex('#1b1c1f');
  return c;
}
function heelPaint(u, v, out) {
  let c = ironBase(u, v, 41, out);
  c = mix(c, STEEL_EDGE, 0.6 * smooth(0.138, 0.1445, v));
  c = mix(c, SOOT, 0.45 * (1 - smooth(0, 0.06, v)));
  return c;
}
const HORN_MARKS = [[0.03, 0.1, 0.012, 0.01], [0.055, 0.15, 0.01, 0.008], [0.08, 0.08, 0.012, 0.009], [0.1, 0.17, 0.009, 0.007], [0.13, 0.12, 0.009, 0.007], [0.045, 0.2, 0.01, 0.008]];
function hornPaint(u, v, out) {
  let c = ironBase(u, v, 51, out, HORN_MARKS);
  const t = smooth(0.12, 0.29, u); // the tip is polished by use
  c = mix(c, hex('#5a6069'), 0.6 * t);
  out.rough -= 0.18 * t;
  out.metal += 0.2 * t;
  c = mix(c, SOOT, 0.4 * smooth(0.4, 0.5, v) * (1 - smooth(0.6, 0.7, v)));
  return c;
}
const PED_MARKS = [[0.1, 0.02, 0.012, 0.008], [0.4, 0.03, 0.01, 0.007], [0.75, 0.02, 0.012, 0.008], [1.05, 0.035, 0.009, 0.006], [0.6, 0.09, 0.01, 0.006]];
function pedestalPaint(u, v, out) {
  let c = shade(ironBase(u, v, 61, out, PED_MARKS), 0.9);
  c = mix(c, SOOT, 0.5 * (1 - smooth(0.004, 0.035, v))); // the foot is dark with damp and soot
  c = mix(c, hex('#4a505c'), 0.35 * smooth(0.04, 0.055, v) * (1 - smooth(0.068, 0.08, v))); // the flare catches light
  if (v < 0.035 && hash(Math.floor(u / 0.007), Math.floor(v / 0.007), 65) < 0.008) c = RUST;
  return c;
}
const holePaint = (u, v, out) => {
  out.rough = 0.85;
  out.metal = 0.15;
  return shade(hex('#131519'), 0.85 + 0.3 * noise(u * 200, v * 200, 66));
};
const ironPlain = (u, v, out) => {
  out.rough = 0.7;
  out.metal = 0.3;
  return hex('#1d2026');
};
// ---- oak
const BARK_U = TAU * 0.34, BARK_CELLS = 46;
const BARK = ['#4a392b', '#553f2f', '#5f4735', '#67503b'].map(hex);
const BARK_CRACKS = [[0.42, 0.3, 0.0035], [1.12, 0.2, 0.003], [1.71, 0.26, 0.004], [0.95, 0.14, 0.0025]]; // u, length from the top, half width
const wrapDist = (a, b, period) => {
  const d = Math.abs(a - b) % period;
  return Math.min(d, period - d);
};
function barkPaint(u, v, out) {
  // ridges of varying width: the ridge coordinate is warped smoothly along and up the stump
  const cu = (u / BARK_U) * BARK_CELLS;
  const cw = cu + 1.1 * (noise((u / BARK_U) * 9, v * 2.2, 90, 9) - 0.5) + 0.25 * (noise(cu * 0.5, v * 9, 92, BARK_CELLS / 2) - 0.5);
  const raw = Math.floor(cw), cell = ((raw % BARK_CELLS) + BARK_CELLS) % BARK_CELLS, across = cw - raw;
  let c = shade(BARK[Math.floor(hash(cell, 0, 93) * BARK.length)], 0.88 + 0.24 * noise(cu * 0.35, v * 3, 93, 16));
  const crown = Math.sin(Math.PI * across); // rounded: dark in the fissures, light along the crown
  c = shade(c, 0.7 + 0.45 * Math.pow(crown, 0.8));
  const toEdge = Math.min(across, 1 - across) * (BARK_U / BARK_CELLS), fw = 0.002 + 0.003 * hash(cell, 1, 94);
  if (toEdge < fw && hash(cell, 2, 89) >= 0.14) c = hex('#1c130c'); // the fissure; every seventh ridge has fused
  const seg = Math.floor(v / 0.07);
  if (hash(cell, seg, 95) < 0.16 && Math.abs(v - (seg + hash(cell, seg, 96)) * 0.07) < 0.0018 && across > 0.15 && across < 0.85) c = hex('#221810'); // a cross-break
  for (const [uc, len, hw] of BARK_CRACKS) {
    // cracks that run down from the top and taper out
    const d = Math.abs(u - uc - 0.006 * (noise(v * 9, uc * 3, 98) - 0.5)), reach = hw * (0.25 + 0.75 * clamp((TOP - v) / len));
    if (TOP - v < len && d < reach) c = hex('#17100a');
    else if (TOP - v < len && d < reach + 0.0025) c = shade(c, 0.8);
  }
  for (const { phi } of SPLITS) {
    // pale splintered wood along the open splits
    const d = wrapDist(u, barkU(phi), BARK_U);
    if (d < 0.0045) c = hex('#8b7050');
    else if (d < 0.008) c = shade(c, 1.15);
  }
  c = mix(c, hex('#2a241d'), 0.6 * smooth(0.06, 0.015, v + (noise(cu * 3, 0, 99, BARK_CELLS * 3) - 0.5) * 0.03)); // dirt at the foot
  if (v > 0.4 && hash(Math.floor(cu * 14), Math.floor(v / 0.006), 100) < 0.012 * smooth(0.4, 0.44, v)) c = hex('#b9b6ae'); // ash near the top
  out.rough = 0.9;
  out.metal = 0;
  return c;
}
const RING_W = ['#9c7c54', '#a6865c', '#92734b'].map(hex);
const angleTo = (th, phi) => {
  // angular distance between a texture angle (from +X) and a plan angle (from +Z towards +X)
  const d = Math.abs(th - (Math.PI / 2 - phi)) % TAU;
  return Math.min(d, TAU - d);
};
function endgrainPaint(u, v, out) {
  const x = u - 0.365, z = v - 0.365, dx = x - 0.025, dz = z + 0.02;
  const r = Math.hypot(dx, dz), th = Math.atan2(dz, dx);
  const rw = r * (1 + 0.12 * (noise(Math.cos(th) * 1.5 + 3, Math.sin(th) * 1.5 + 3, 101) - 0.5)) + 0.0015 * (noise(x * 30, z * 30, 102) - 0.5);
  const ring = rw / 0.018, k = Math.floor(ring), f = ring - k; // wide enough for three texels and a whole latewood band
  let c = shade(RING_W[Math.floor(hash(k, 0, 103) * 3)], 1 + 0.01 * Math.sin(th * 14 + 2 * noise(Math.cos(th) * 2 + 5, Math.sin(th) * 2 + 5, 104)));
  c = mix(c, hex('#8c5e3a'), 0.3 * smooth(0.16, 0.05, r)); // heartwood
  c = mix(c, hex('#5a4028'), 0.8 * smooth(0.62, 0.82, f)); // the latewood of each ring
  for (const psi of [-15, 85, 205, 300]) {
    // fine cracks from the pith outwards
    const d = r * angleTo(th, (psi * Math.PI) / 180), w = 0.0015 + 0.004 * (r / 0.32);
    if (r > 0.035 && d < w) c = hex('#2a1b10');
    else if (r > 0.035 && d < w + 0.002) c = shade(c, 0.8);
  }
  for (const { phi } of SPLITS) {
    // an open split: the dark of the gap, then pale lips
    const d = r * angleTo(th, phi);
    if (d < 0.004) c = hex('#1b120b');
    else if (d < 0.012) c = mix(c, hex('#b89a6a'), 0.6);
  }
  // grime where the anvil's foot has stood
  const fx = Math.abs(x + PED_CX) - 0.204, fz = Math.abs(z) - 0.146;
  const dFoot = Math.hypot(Math.max(fx, 0), Math.max(fz, 0)) + Math.min(Math.max(fx, fz), 0);
  if (dFoot < 0.022) c = mix(c, hex('#3f3122'), 0.55 * (1 - smooth(0.012, 0.022, dFoot)));
  const speck = hash(Math.floor((x + 0.4) / 0.0065), Math.floor((z + 0.4) / 0.0065), 110);
  if (speck < 0.0025) c = hex('#a9aaa6'); // ash
  else if (speck < 0.005) c = hex('#161514'); // char
  out.rough = 0.88;
  out.metal = 0;
  return c;
}
function splitPaint(u, v, out) {
  let c = shade(hex('#2f2115'), 0.8 + 0.4 * Math.round(noise(u * 230, v * 6, 121) * 4) / 4); // torn fibres along the grain
  c = shade(c, 0.8 + 0.2 * smooth(0.05, 0.12, u));
  c = mix(c, hex('#7d6646'), 0.6 * smooth(TOP - 0.012, TOP - 0.002, v)); // bleached at the top
  if (u > 0.31) c = mix(c, BARK[1], smooth(0.31, 0.36, u));
  out.rough = 0.95;
  out.metal = 0;
  return c;
}
const woodPlain = (u, v, out) => {
  out.rough = 0.95;
  out.metal = 0;
  return hex('#231a12');
};
// Old iron hoops: dull iron gone to rust in patches, the top edge rubbed bright. Periodic around the band.
function hoopPaint(u, v, out, w) {
  const cells = 12;
  const q = fbm((u / w) * cells, v * 60, 131, 3, cells);
  let c = hex('#3b3734');
  if (q > 0.55) c = hex('#5a3a22');
  if (q > 0.66) c = hex('#7c4b2a');
  const topFace = smooth(0.0385, 0.0395, v) * (1 - smooth(0.049, 0.05, v)), outer = smooth(0.013, 0.015, v) * (1 - smooth(0.033, 0.035, v));
  c = mix(c, hex('#6d6862'), 0.5 * topFace * (1 - smooth(0.5, 0.7, q)));
  if (outer > 0.5 && hash(Math.floor((u / w) * cells * 40), Math.floor(v * 500), 132) < 0.05) c = hex('#241f1c');
  out.rough = 0.72 + 0.12 * smooth(0.5, 0.7, q);
  out.metal = 0.25 * (1 - smooth(0.5, 0.7, q));
  return c;
}
const rivetPaint = (u, v, out) => {
  out.rough = 0.5;
  out.metal = 0.5;
  return u + v > 1.1 ? hex('#807a73') : hex('#4f4a45');
};
const wood = { roughness: 0.9, metallic: 0 }, iron = { roughness: 0.6, metallic: 0.35 };

// Painters return their colour; the atlas wants it written into `out`.
const put = (paint) => (u, v, out) => {
  const c = paint(u, v, out);
  out.r = c[0];
  out.g = c[1];
  out.b = c[2];
};

export function anvilPatches(pedestalLength = 0.14) {
  const patches = [
    { name: 'face', w: X_STEP - X_HEEL, h: 2 * HW, ...iron, paint: put(facePaint) },
    { name: 'side', w: X_STEP - X_HEEL, h: U_LENGTH, ...iron, paint: put(sidePaint) },
    { name: 'heel', w: 2 * HW, h: Y_TOP - Y_BOT, ...iron, paint: put(heelPaint) },
    { name: 'horn', w: X_TIP - 0.128, h: HORN_V[HORN_V.length - 1], ...iron, paint: put(hornPaint) },
    { name: 'pedestal', w: PED_U[PED_U.length - 1], h: pedestalLength, ...iron, paint: put(pedestalPaint) },
    { name: 'hole', w: 0.12, h: 0.12, roughness: 0.85, metallic: 0.15, paint: put(holePaint) },
    { name: 'iron', w: 0.04, h: 0.04, roughness: 0.7, metallic: 0.3, paint: put(ironPlain) },
    { name: 'bark', w: BARK_U, h: TOP + 0.002, density: 192, ...wood, paint: put(barkPaint) },
    { name: 'endgrain', w: 0.73, h: 0.73, ...wood, paint: put(endgrainPaint) },
    { name: 'split', w: 0.37, h: TOP + 0.002, density: 192, ...wood, paint: put(splitPaint) },
    { name: 'wood', w: 0.02, h: 0.02, ...wood, paint: put(woodPlain) },
    { name: 'rivet', w: 0.012, h: 0.012, roughness: 0.5, metallic: 0.5, paint: put(rivetPaint) },
  ];
  const v = pedPerimeter(hoopProfile(HOOP_Y[0]).points);
  for (const [i, y] of HOOP_Y.entries()) {
    const w = Math.PI * STUMP_R(y);
    patches.push({ name: `hoop${i}_a`, w, h: v[v.length - 1], roughness: 0.72, metallic: 0.25, paint: put((u, vv, out) => hoopPaint(u, vv, out, w)) });
    patches.push({ name: `hoop${i}_b`, w, h: v[v.length - 1], roughness: 0.72, metallic: 0.25, paint: put((u, vv, out) => hoopPaint(u + w, vv, out, w)) });
  }
  return patches;
}
