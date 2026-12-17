// The forge tool rack: an old oak frame on its own feet, two A-frame trestles under a top beam with a lower shelf
// on their braces. From pegs on the front of the beam hang two pairs of tongs of different lengths (set with
// their reins straddling a peg, jaws up), a cross-peen hammer by a ring at the top of its handle, a poker and a
// fire rake; one peg is left empty. A ball-peen hammer and three bars of stock lie on the shelf. Every tool
// touches what holds it, and nothing passes through anything else. Origin: the centre of the footprint on the
// ground, +Z the side the tools hang on.
import { Shell } from '../red-iron-forge-props/mesh.mjs';
import { hash, hex, mix, noise, shade, smooth } from '../red-iron-forge-props/atlas.mjs';
import { frame, loft, moveShell, post, revolve, shellMesh, slab, tube } from './shapes.mjs';
import { liftedPiece, makePiece, meshesIntersect, settle } from './solid.mjs';
import { endGrain, iron, plank, put, OAK } from './paint.mjs';

const DEG = Math.PI / 180;
export const RACK = {
  beam: { length: 1.1, y: [0.94, 1.02], depth: 0.136 }, // deep enough for the feet to die into it without showing on its faces
  leg: { x: 0.46, footZ: 0.205, topZ: 0.0285, topY: 0.98, width: 0.08, thick: 0.07 }, // the pair meets just under the beam; inside it they share the mortise, and their outer faces stay 4 mm short of the beam's
  brace: { y: 0.42, height: 0.05, thick: 0.07, halfLength: 0.19 },
  shelf: { halfX: 0.42, halfZ: 0.165, y: 0.445, thick: 0.028 },
  // pegs on the front of the beam: [x, kind]; the short ones turn up a little, so that what hangs on them
  // settles against the collar; the long ones turn down, so that a ring runs out to the lip at the tip
  pegs: [
    { x: -0.36, kind: 'long' },
    { x: -0.216, kind: 'short' },
    { x: -0.072, kind: 'short' },
    { x: 0.072, kind: 'short' },
    { x: 0.216, kind: 'short' },
    { x: 0.36, kind: 'long' },
  ],
  pegY: 0.96,
  pegZ: 0.061,
};
const PEG = {
  short: { tilt: 6 * DEG, profile: [[0, -0.012], [0.008, -0.012], [0.008, 0], [0.013, 0], [0.013, 0.009], [0.009, 0.013], [0.008, 0.016], [0.008, 0.078], [0.0115, 0.081], [0.0115, 0.087], [0.007, 0.09], [0, 0.0905]] },
  long: { tilt: -3 * DEG, profile: [[0, -0.012], [0.008, -0.012], [0.008, 0], [0.013, 0], [0.013, 0.009], [0.009, 0.013], [0.008, 0.016], [0.008, 0.15], [0.0115, 0.153], [0.0115, 0.159], [0.007, 0.162], [0, 0.1625]] },
};
const TONGS = [
  { x: -0.216, reins: 0.34, jaws: 0.27, bits: 'flat', splay: 12 * DEG, seed: 3 },
  { x: 0.216, reins: 0.29, jaws: 0.21, bits: 'bow', splay: 12 * DEG, seed: 4 },
];
const HAMMER_X = 0.072;
const RING = { inner: 0.018, rod: 0.005 }; // the rings on the poker, the rake and the hammer
const Z = [0, 0, 1];

// ---- the frame
function buildFrame() {
  const { beam, leg, brace, shelf } = RACK;
  const shells = [];
  shells.push(slab(new Shell('beam'), { length: beam.length, width: beam.y[1] - beam.y[0], thick: beam.depth, at: frame([(0), (beam.y[0] + beam.y[1]) / 2, 0], [1, 0, 0], [0, 1, 0]), chamfer: 0.005, along: 5, patches: { outer: 'beam', inner: 'beam', edgeA: 'beam', edgeB: 'beam', end: 'end0' } }));
  for (const sx of [-1, 1])
    for (const sz of [-1, 1]) {
      const i = (sx > 0 ? 1 : 0) + (sz > 0 ? 2 : 0);
      shells.push(post(new Shell('leg'), { foot: [sx * leg.x, 0, sz * leg.footZ], top: [sx * leg.x, leg.topY, sz * leg.topZ], along: [-1, 0, 0], width: leg.width, thick: leg.thick, chamfer: 0.005, rows: 6, patches: { outer: 'leg' + i, inner: 'leg' + i, edgeA: 'leg' + i, edgeB: 'leg' + i, end: 'end1' } }));
    }
  for (const sx of [-1, 1])
    shells.push(slab(new Shell('brace'), { length: brace.halfLength * 2, width: brace.height, thick: brace.thick, at: frame([sx * leg.x, brace.y, 0], [0, 0, 1], [0, 1, 0]), chamfer: 0.004, along: 2, patches: { outer: 'brace', inner: 'brace', edgeA: 'brace', edgeB: 'brace', end: 'end2' } }));
  shells.push(slab(new Shell('shelf'), { length: shelf.halfX * 2, width: shelf.halfZ * 2, thick: shelf.thick, at: frame([0, shelf.y + shelf.thick / 2, 0], [1, 0, 0], [0, 0, -1]), chamfer: 0.003, along: 4, across: 4, patches: { outer: 'shelf', inner: 'shelf', edgeA: 'shelf', edgeB: 'shelf', end: 'end3' } }));
  return shells;
}

// A peg at x: its axis rises (short) or falls (long) from the face of the beam. Returns the shell and the piece.
function buildPeg(x, kind) {
  const { tilt, profile } = PEG[kind];
  const shell = new Shell('peg');
  revolve(shell, { profile, at: frame([x, RACK.pegY, RACK.pegZ], [1, 0, 0], [0, Math.cos(tilt), -Math.sin(tilt)]), segments: 14, patch: 'iron' });
  const mesh = shellMesh(shell);
  return { shell, piece: makePiece(mesh.points, mesh.tris, 'peg'), axis: (a) => [x, RACK.pegY + a * Math.sin(tilt), RACK.pegZ + a * Math.cos(tilt)], tilt };
}
// A ring in the plane at right angles to z (it hangs on a peg that runs along z), hanging with the top of its
// hole on the top of the peg at the given point of the peg's axis.
function ringOn(axis) {
  const [x, y, z] = axis;
  const shell = new Shell('ring');
  const profile = Array.from({ length: 12 }, (_, k) => [RING.inner + RING.rod + RING.rod * Math.cos((k * Math.PI) / 6), RING.rod * Math.sin((k * Math.PI) / 6)]);
  revolve(shell, { profile, at: frame([x, y - (RING.inner - 0.008), z], [1, 0, 0], [0, 1, 0]), segments: 20, patch: 'iron' });
  return { shell, centre: [x, y - (RING.inner - 0.008), z] };
}

// ---- tongs: two arms crossing at a rivet, closed. Jaws up, reins down and apart.
function buildTongs({ reins: Lr, jaws: Lj, bits, splay, seed }) {
  const parts = [];
  const s = Math.sin(splay), c = Math.cos(splay);
  for (const side of [1, -1]) {
    const zLayer = side * 0.0055, half = 0.0048;
    const arm = new Shell('arm');
    // the rein hangs down on one side of the rivet, the jaw rises on the other
    // a straight bar that leaves the rivet a little to one side and opens out at the splay angle
    const at = (h) => side * (0.003 + h * Math.tan(splay));
    const rein = [[at(-0.003), 0.003], [at(0.05), -0.05], [at(0.17), -0.17], [at(Lr * c * 0.92), -Lr * c * 0.92], [at(Lr * c), -Lr * c]];
    tube(arm, { path: rein.map(([x, y]) => [x, y, zLayer]), section: (t) => (t > 0.9 ? [0.0092 + 0.005 * smooth(0.9, 0.97, t) * (1 - 0.35 * smooth(0.98, 1, t)), half + 0.0008] : [0.0076 + 0.0016 * t, half]), up: Z, sides: 8, patch: 'iron', caps: [{ patch: 'iron', u: 0.5, v: 0.05 }, { patch: 'iron', u: 0.5, v: 0.05 }] });
    parts.push({ shell: arm, role: side > 0 ? 'reinA' : 'reinB' });
    const jaw = new Shell('jaw');
    const jx = -side * 0.0046;
    if (bits === 'flat') {
      // the bar runs on into the bit it was forged out into and stops inside it
      tube(jaw, { path: [[0, -0.004, zLayer], [jx * 0.6, Lj * 0.12, zLayer], [jx, Lj * 0.6, zLayer], [jx * 0.5, Lj - 0.015, zLayer]], section: (t) => [0.0068 - 0.0008 * t, half + 0.0003 * t], up: Z, sides: 8, patch: 'iron', caps: [{ patch: 'iron', u: 0.5, v: 0.05 }, { patch: 'iron', u: 0.5, v: 0.05 }] });
      // the bit: half of a flat plate, the gripping face towards the centre plane (the bar stays on its own side of
      // that plane, so that it ends inside its bit and does not reach into the other one)
      // the face towards the centre plane (the gripping face) is polished, the outside is black iron
      const grip = side > 0 ? 'inner' : 'outer', face = { outer: 'iron', inner: 'iron', edgeA: 'steel', edgeB: 'iron', end: 'steel' };
      face[grip] = 'steel';
      const bit = new Shell('bit');
      slab(bit, { length: 0.03, width: 0.04, thick: 0.0115, at: frame([0, Lj - 0.019, side * 0.0059], [1, 0, 0], [0, 1, 0]), chamfer: 0.0022, along: 1, across: 2, patches: face });
      parts.push({ shell: bit, role: side > 0 ? 'bitA' : 'bitB' });
    } else {
      // bolt tongs: the jaws bow out and come together again at the tip
      tube(jaw, { path: [[0, -0.004, zLayer], [jx * 0.6, Lj * 0.12, zLayer], [jx * 1.4, Lj * 0.5, zLayer], [jx * 2.4, Lj * 0.78, zLayer], [jx * 1.3, Lj * 0.96, zLayer], [0.0004, Lj + 0.004, zLayer]], section: (t) => [0.0072 + 0.0022 * Math.sin(Math.PI * t) - 0.0022 * smooth(0.85, 1, t), half], up: Z, sides: 8, patch: 'iron', caps: [{ patch: 'iron', u: 0.5, v: 0.05 }, { patch: 'steel', u: 0.5, v: 0.05 }] });
    }
    parts.push({ shell: jaw, role: side > 0 ? 'jawA' : 'jawB' });
  }
  const boss = new Shell('boss');
  const r = 0.0165;
  // the rivet: two heads with a collar between them as long as the two layers of iron it holds, wide enough to
  // cover where the bars cross inside it, so that each bar goes into the collar and stops short of the heads
  revolve(boss, { profile: [[0, 0.0165], [0.012, 0.0165], [r, 0.0145], [r, 0.0118], [0.0115, 0.0108], [0.0115, -0.0108], [r, -0.0118], [r, -0.0145], [0.012, -0.0165], [0, -0.0165]], at: frame([0, 0, 0], [1, 0, 0], [0, 1, 0]), segments: 18, patch: 'iron', vShift: 0.075 });
  parts.push({ shell: boss, role: 'boss' });
  return parts;
}

// ---- long tools hanging by a ring at their top: a poker with a flattened point, a rake with three teeth
function buildLongTool(kind) {
  const parts = [];
  const shaft = new Shell('shaft');
  const L = kind === 'poker' ? 0.855 : 0.8;
  const path = Array.from({ length: 7 }, (_, i) => [0.0015 * Math.sin(i * 1.9 + (kind === 'poker' ? 0 : 2)), -0.022 - ((L - 0.022) * i) / 6, 0]);
  tube(shaft, { path, section: (t) => (kind === 'poker' ? (t > 0.93 ? [0.006 + 0.009 * smooth(0.93, 0.985, t) * (1 - smooth(0.985, 1, t)), 0.0045 - 0.0025 * smooth(0.93, 1, t)] : [0.009 - 0.001 * t, 0.009 - 0.001 * t]) : [0.0085 - 0.001 * t, 0.0085 - 0.001 * t]), up: [1, 0, 0], sides: 10, patch: 'iron', caps: [{ patch: 'iron', u: 0.5, v: 0.05 }, { patch: kind === 'poker' ? 'steel' : 'iron', u: 0.5, v: 0.05 }] });
  parts.push(shaft);
  if (kind === 'rake') {
    const head = new Shell('rakeHead');
    slab(head, { length: 0.1, width: 0.024, thick: 0.009, at: frame([0, -L - 0.004, 0], [1, 0, 0], [0, 1, 0]), chamfer: 0.002, along: 3, patches: { outer: 'iron', inner: 'iron', edgeA: 'iron', edgeB: 'iron', end: 'iron' } });
    for (const tx of [-0.04, 0, 0.04]) {
      const tooth = new Shell('tooth');
      tube(tooth, { path: [[tx, -L - 0.012, 0], [tx, -L - 0.03, 0], [tx, -L - 0.044, 0]], section: (t) => [0.0055 - 0.003 * t, 0.0045 - 0.002 * t], up: [1, 0, 0], sides: 6, patch: 'iron', caps: [{ patch: 'iron', u: 0.5, v: 0.05 }, { patch: 'steel', u: 0.5, v: 0.05 }] });
      parts.push(tooth);
    }
    parts.push(head);
  }
  return parts;
}

// ---- a hammer: a head lofted along x (face at −x, peen at +x) and its handle rising from the eye along +y
function hammerHead(kind) {
  const shell = new Shell(kind === 'cross' ? 'crossHead' : 'ballHead');
  // sections: [x, half size across (z), half size up (y), squareness]
  const keys = kind === 'cross' ? [[-0.072, 0.0125, 0.0125, 2.2], [-0.068, 0.0155, 0.0155, 2.2], [-0.045, 0.0165, 0.0165, 2.4], [-0.022, 0.0155, 0.017, 3.5], [0, 0.015, 0.017, 5], [0.022, 0.0145, 0.015, 4.5], [0.045, 0.0125, 0.0105, 3.2], [0.06, 0.011, 0.006, 2.6], [0.068, 0.01, 0.0045, 2.2], [0.0715, 0.0085, 0.0035, 2]] : [[-0.062, 0.013, 0.013, 2.2], [-0.058, 0.0158, 0.0158, 2.2], [-0.038, 0.0165, 0.0165, 2.4], [-0.018, 0.0152, 0.0172, 4], [0.002, 0.0148, 0.017, 5], [0.02, 0.0125, 0.0125, 3], [0.036, 0.0098, 0.0098, 2.2]];
  const rings = keys.map(([x, hz, hy, n]) => {
    const ring = Array.from({ length: 16 }, (_, k) => {
      const a = (k * Math.PI) / 8, ca = Math.cos(a), sa = Math.sin(a), rr = 1 / Math.pow(Math.pow(Math.abs(ca) / hz, n) + Math.pow(Math.abs(sa) / hy, n), 1 / n);
      return [x, rr * sa, rr * ca];
    });
    return ring;
  });
  if (kind === 'ball') {
    // the peen is a ball: rings that shrink like a sphere towards its far side
    const R = 0.0115;
    for (const d of [0.0045, 0.0085, 0.0108, 0.0115]) rings.push(Array.from({ length: 16 }, (_, k) => [0.036 + d, Math.sqrt(Math.max(0, R * R - d * d)) * Math.sin((k * Math.PI) / 8), Math.sqrt(Math.max(0, R * R - d * d)) * Math.cos((k * Math.PI) / 8)]));
  }
  const x0 = rings[0][0][0];
  loft(shell, { rings, patch: (r) => (r <= 1 || r >= rings.length - 2 ? 'steel' : 'iron'), caps: ['steel', 'steel'], along: rings.map((ring) => ring[0][0] - x0) });
  return shell;
}
function hammerHandle(length, r0 = 0.0125) {
  const shell = new Shell('handle');
  const path = Array.from({ length: 6 }, (_, i) => {
    const t = i / 5;
    return [0.004 * Math.sin(Math.PI * t), -0.02 + (length + 0.02) * t, 0];
  });
  tube(shell, { path, section: (t) => [r0 - 0.002 * smooth(0.05, 0.6, t) + 0.002 * smooth(0.75, 0.97, t), r0 - 0.002 * smooth(0.05, 0.6, t) + 0.002 * smooth(0.75, 0.97, t)], up: Z, sides: 10, patch: 'handle', caps: [{ patch: 'handleEnd' }, { patch: 'handleEnd' }] });
  return shell;
}

export function buildToolRack() {
  const shells = [...buildFrame()];
  const pieces = [];
  const add = (shell, piece = null) => (shells.push(shell), piece && pieces.push(piece), shell);
  const pegs = RACK.pegs.map((p) => buildPeg(p.x, p.kind));
  pegs.forEach((peg) => add(peg.shell, peg.piece));

  // the tongs: set down with their reins over the peg, then raised until the reins only touch it
  for (const t of TONGS) {
    const peg = pegs.find((p) => Math.abs(p.axis(0)[0] - t.x) < 1e-6);
    const parts = buildTongs(t);
    const zPlane = RACK.pegZ + 0.0092 / Math.cos(peg.tilt) + 0.0165 + 0.0003; // the back of the rivet against the collar
    const trial = RACK.pegY + 0.02; // set too low on the peg: the reins are still too narrow around it here
    for (const p of parts) moveShell(p.shell, [t.x, trial, zPlane]);
    // both reins are asked: they are not quite mirror images (the splay starts off centre), so each must clear the peg.
    // The lift is found from the reins' own surfaces, not their hulls (the hull of a bent rein is far fatter than
    // the rein): the least lift after which neither rein meets the peg, so that the reins lie on it instead of
    // hanging a hair below it
    const reins = ['reinA', 'reinB'].map((role) => {
      const mesh = shellMesh(parts.find((p) => p.role === role).shell);
      return makePiece(mesh.points, mesh.tris, 'probe');
    });
    const meets = (lift) => reins.some((rein) => meshesIntersect(liftedPiece(rein, lift), peg.piece) > 0);
    if (!meets(0) || meets(0.2)) throw new Error('tongs at ' + t.x + ' did not find the peg');
    let low = 0, high = 0.2;
    for (let i = 0; i < 40; i++) {
      const mid = (low + high) / 2;
      if (meets(mid)) low = mid;
      else high = mid;
    }
    const lift = high;
    if (!(lift > 0.02 && lift < 0.2)) throw new Error('tongs at ' + t.x + ' did not find the peg (lift ' + lift + ')');
    for (const p of parts) (moveShell(p.shell, [0, lift, 0]), add(p.shell));
    t.pivot = [t.x, trial + lift, zPlane];
  }

  // the hammer: a ring at the top of its handle, on the short peg against the collar
  {
    const peg = pegs.find((p) => Math.abs(p.axis(0)[0] - HAMMER_X) < 1e-6);
    const ring = ringOn(peg.axis(0.0155));
    const [x, ry, rz] = ring.centre;
    const handleTop = RACK.pegY + 0.0016 - 0.008 - 0.016, hz = rz + RING.rod + 0.0025 + 0.0125;
    const length = handleTop - 0.612;
    const handle = moveShell(hammerHandle(length), [x, 0.612, hz]);
    const head = moveShell(hammerHead('cross'), [x, 0.612, hz]);
    const band = new Shell('band');
    revolve(band, { profile: [[0.0118, -0.005], [0.0146, -0.005], [0.0146, 0.005], [0.0118, 0.005]], at: frame([x, handleTop - 0.011, hz], [1, 0, 0], [0, 0, 1]), segments: 14, patch: 'iron' });
    const link = new Shell('link');
    tube(link, { path: [[x, ry - RING.inner - RING.rod, hz - 0.0125], [x, ry - RING.inner - RING.rod, rz]], section: () => [0.0035, 0.0035], up: [1, 0, 0], sides: 6, patch: 'iron', caps: [{ patch: 'iron' }, { patch: 'iron' }] });
    for (const s of [ring.shell, handle, head, band, link]) add(s);
  }

  // the poker and the rake: their rings have run out to the lip of the long pegs
  for (const [kind, x] of [['poker', -0.36], ['rake', 0.36]]) {
    const peg = pegs.find((p) => Math.abs(p.axis(0)[0] - x) < 1e-6);
    const ring = ringOn(peg.axis(0.15 - 0.004));
    const [rx, ry, rz] = ring.centre;
    const parts = buildLongTool(kind);
    for (const p of parts) (moveShell(p, [rx, ry, rz]), add(p));
    add(ring.shell);
  }

  // on the shelf: a ball-peen hammer lying on its side with its ball over the front edge (its head and the end
  // of its handle both on the board), and three bars of stock
  {
    const { shelf } = RACK, top = shelf.y + shelf.thick;
    const head = hammerHead('ball'), handle = hammerHandle(0.3);
    const cx = 0.08, cz = 0.125;
    // local (x along the head, y up the handle, z across the head) → world (y, z, x). The head and the end of the
    // handle are to lie on the board: the tilt and the height come from the shapes themselves (the handle is a
    // ten-sided rod, so what touches the board is a flat, not the radius it was drawn with)
    const locals = new Map([head, handle].map((shell) => [shell, Float64Array.from(shell.xyz)]));
    const place = (tilt, lift) => {
      for (const [shell, local] of locals)
        for (let i = 0; i < local.length; i += 3) {
          const [lx, ly, lz] = [local[i], local[i + 1], local[i + 2]];
          (shell.xyz[i] = cx + ly * Math.cos(tilt)), (shell.xyz[i + 1] = lift + lz - ly * Math.sin(tilt)), (shell.xyz[i + 2] = cz + lx);
        }
    };
    const lowest = (shell) => {
      let m = Infinity;
      for (let i = 1; i < shell.xyz.length; i += 3) m = Math.min(m, shell.xyz[i]);
      return m;
    };
    let tilt = Math.asin((0.0165 - 0.0125) / 0.33), headLow = 0;
    for (let pass = 0; pass < 6; pass++) {
      place(tilt, 0);
      const [underHead, underHandle] = [lowest(head), lowest(handle)];
      (headLow = underHead), (tilt += (underHandle - underHead) / 0.3);
    }
    place(tilt, top - headLow);
    if (Math.abs(lowest(handle) - top) > 0.0002) throw new Error('the lying hammer does not rest on its handle end: ' + (lowest(handle) - top));
    (add(head), add(handle));
    const r = 0.011, under = [];
    for (const [i, z, y] of [[0, -0.1, top + r], [1, -0.068, top + r], [2, -0.084, null]]) {
      const bar = new Shell('stock' + i);
      const x = -0.2 + 0.03 * i;
      // two bars side by side on the board; the third is set down in the valley between them
      const rest = y ?? (() => {
        const probe = new Shell('probe');
        tube(probe, { path: [[x - 0.18, 0, z], [x + 0.18, 0, z]], section: () => [r, r], up: [0, 1, 0], sides: 8, patch: 'iron' });
        const mesh = shellMesh(probe), lifted = settle(mesh.points, mesh.tris, 'stockProbe', under, { start: 0.7, floor: top });
        return lifted.min[1] + r;
      })();
      tube(bar, { path: [[x - 0.18, rest, z], [x + 0.18, rest, z]], section: () => [r, r], up: [0, 1, 0], sides: 8, patch: 'iron', caps: [{ patch: 'steel' }, { patch: 'steel' }] });
      const mesh = shellMesh(bar);
      under.push(makePiece(mesh.points, mesh.tris, 'stock' + i));
      add(bar);
    }
  }
  return { shells, patches: rackPatches(), crease: 38, extra: { pegs: RACK.pegs.length, emptyPegs: 1, tongs: TONGS.map((t) => ({ x: t.x, reins: t.reins, jaws: t.jaws, pivot: t.pivot.map((v) => +v.toFixed(4)) })) } };
}

// ---- texture
function rackPatches() {
  const patches = [];
  const woodPatch = (name, w, h, options) => patches.push({ name, w, h, density: 256, roughness: 0.9, metallic: 0, paint: put(plank({ width: h, length: w, dark: 0.8, checks: 1, ...options })) });
  woodPatch('beam', 1.1, 0.095, { seed: 1, grey: 0.5, worn: 0.45, dirt: 0.15, soot: 0.7, stains: RACK.pegs.map((p) => [p.x + 0.55, 0.027, 0.022, '#2d1c12']) });
  for (let i = 0; i < 4; i++) woodPatch('leg' + i, 1.2, 0.085, { seed: 11 + i, grey: 0.42, worn: 0.4, dirt: 0.85, soot: 0.55, grime: { dirt: 'u', soot: 'u' } });
  woodPatch('brace', 0.4, 0.075, { seed: 21, grey: 0.35, worn: 0.4, dirt: 0.35 });
  woodPatch('shelf', 0.86, 0.34, { seed: 22, grey: 0.4, worn: 0.7, dirt: 0.3, stains: [[0.5, 0.2, 0.05, '#4a2c1a'], [0.62, 0.24, 0.03, '#231a14'], [0.2, 0.1, 0.04, '#5a3a22']] });
  for (const [i, w] of [[0, 0.095], [1, 0.085], [2, 0.075], [3, 0.3]])
    patches.push({ name: 'end' + i, w: w, h: w, density: 256, roughness: 0.93, metallic: 0, paint: put(endGrain({ seed: 31 + i, width: w, thick: w, dirt: i === 1 ? 0.5 : 0.15 })) });
  patches.push({ name: 'iron', w: 1.02, h: 0.13, density: 320, roughness: 0.6, metallic: 0.35, paint: put(iron({ seed: 41, rust: 0.14, worn: 0.4, blotch: 40, rustFreq: 30, roughness: 0.5, metallic: 0.5 })) });
  patches.push({ name: 'steel', w: 0.2, h: 0.2, density: 400, roughness: 0.4, metallic: 0.8, paint: put(steelPaint) });
    const hickory = { ...OAK, tones: ['#86663f', '#8f6d45', '#7b5e3b'].map(hex), grey: hex('#8f8574'), pale: hex('#b39a6c'), grain: hex('#4f3a22'), dirt: hex('#3a2d20') };
  woodPatch('handle', 0.42, 0.09, { seed: 51, width: 0.09, palette: hickory, grey: 0.1, worn: 0.5, scrubbed: 0.35, rings: 110, roughness: 0.7 });
  patches.push({ name: 'handleEnd', w: 0.05, h: 0.05, density: 600, roughness: 0.85, metallic: 0, paint: put(endGrain({ seed: 52, width: 0.05, thick: 0.05, palette: hickory })) });
  return patches;
}
// Polished working faces: bright steel with fine grinding lines and the odd stain.
function steelPaint(u, v, out) {
  let c = shade(hex('#8e959d'), 0.94 + 0.1 * noise(u * 30, v * 900, 61) + 0.05 * (noise(u * 400, v * 400, 62) - 0.5));
  c = mix(c, hex('#5c5f64'), 0.5 * smooth(0.6, 0.85, noise(u * 60, v * 60, 63)));
  out.rough = 0.38 + 0.2 * smooth(0.6, 0.85, noise(u * 60, v * 60, 64));
  out.metal = 0.85;
  return c;
}
