// What the game hangs on the cart, as stand-ins. TownHoist.gd builds the court seal (its _brake), the shift tag
// (its _tag) with the post and lantern beside it, and mounts them on the front of the cart; they stay the game's
// and are not in any GLB. The sheet draws them as plain-coloured stand-ins after the same numbers, so that both
// states of the cart can be shown, and the verifier keeps the props clear of the boxes that enclose them.
// Everything here is in metres relative to ORE_CART, the way the script places it; verify-props.mjs checks the
// numbers below against the script.
import { box, cylinder } from '../red-iron-forge-props/render.mjs';

export const HANGING = {
  // TownHoist.gd install(): _mount(_brake, "CourtSeal", cart + …) and _mount(_tag, "ShiftTag", cart + …)
  seal: [0, 0.59, 0.526],
  tag: [0, 0.74, 0.47],
  // _build_cart(): the tag's lantern and the post it stands on, in the tag's own coordinates
  post: [0.606, 0.333, -0.104],
  postSize: [0.056, 0.568, 0.056],
  lantern: [0.606, 0.575, -0.104],
  lanternScale: 0.73,
};
// The colours the script gives them, as sRGB values in 0–1: the renderer takes a stand-in's colour as sRGB.
const srgb = (hex) => [0, 2, 4].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255);
const COLOURS = { iron: srgb('283242'), ruby: srgb('9d3329'), patina: srgb('327978'), gold: srgb('c9a24a'), bronze: srgb('b17b49'), metal: srgb('6a6f78'), hot: srgb('ffac53'), cold: srgb('56dedc') };
const TAU = Math.PI * 2;
const add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
const scale = (a, k) => [a[0] * k, a[1] * k, a[2] * k];
const rotZ = (v, phi) => [v[0] * Math.cos(phi) - v[1] * Math.sin(phi), v[0] * Math.sin(phi) + v[1] * Math.cos(phi), v[2]];

// _beam(): a box of section w × w from a to b. _arc(): the same round a circle. _block(): a box about p. _disc():
// a cylinder about p. _add() with a turned basis: a box turned about Z by phi.
const beam = (a, b, w, colour) => ({ kind: 'beam', a, b, w, colour });
const ring = (p, r, w, colour, segments = 48) => ({ kind: 'ring', p, r, w, colour, segments });
const turned = (p, size, phi, colour) => ({ kind: 'box', p, size, phi, colour });
const disc = (p, r, h, colour, taper = 1) => ({ kind: 'disc', p, r, h, colour, taper });

// The seal: two chains of links that meet at a ruby disc with a bronze ring round it, as _build_cart() has it.
function sealShapes() {
  const shapes = [];
  for (const side of [-1, 1])
    for (let i = 0; i < 9; i++) {
      const t = i / 8, p = [side * (0.47 - 0.43 * t), -0.343 + 0.45 * t * t, 0.016], phi = -side * Math.atan(2 * t), r = i % 2 === 0 ? 0.027 : 0.052;
      for (let j = 0; j < 8; j++) (shapes.push(beam(add(p, rotZ([0.078 * Math.cos((TAU * j) / 8), r * Math.sin((TAU * j) / 8), 0], phi)), add(p, rotZ([0.078 * Math.cos((TAU * (j + 1)) / 8), r * Math.sin((TAU * (j + 1)) / 8), 0], phi)), 0.022, 'metal')));
    }
  for (const side of [-1, 1]) shapes.push(beam([0, 0.086, 0.06], [side * 0.139, -0.265, 0.061], 0.076, 'ruby'));
  shapes.push(ring([0, 0.084, 0.113], 0.195, 0.043, 'bronze'));
  shapes.push(ring([0, 0.084, 0.124], 0.144, 0.066, 'ruby'));
  shapes.push(turned([0, 0.084, 0.114], [0.21, 0.21, 0.058], Math.PI * 0.25, 'ruby'));
  for (let i = 0; i < 4; i++) {
    const dir = [Math.cos((i * Math.PI) / 2), Math.sin((i * Math.PI) / 2), 0], p = [0, 0.084, 0.157];
    shapes.push(beam(add(p, scale(dir, 0.032)), add(p, scale(dir, 0.129)), 0.038, 'gold'));
  }
  return shapes.map((s) => ({ ...s, at: HANGING.seal }));
}
// The tag: one face is shown at a time (the hot one here), both are built in the same place; a lantern on a post
// stands at its right. _lantern() from LandscapeDetail.gd.
function tagShapes() {
  const shapes = [];
  for (let i = 0; i < 18; i++) {
    const a = (Math.PI * i) / 18, c = [0.239 * Math.cos(a), 0.239 * Math.sin(a), 0.009];
    shapes.push(beam([-c[0], -c[1], c[2]], c, 0.051, 'ruby'));
  }
  shapes.push(ring([0, 0, -0.041], 0.216, 0.016, 'gold'), ring([0, 0, -0.034], 0.191, 0.019, 'iron'), ring([0, 0, 0], 0.25, 0.06, 'bronze'));
  for (let i = 0; i < 12; i++) {
    const d = [Math.cos((i * Math.PI) / 6), Math.sin((i * Math.PI) / 6), 0];
    shapes.push(beam(scale(d, 0.207), scale(d, 0.295), 0.021, 'hot'));
  }
  for (const y of [0.128, 0, -0.128]) {
    const centre = [0, y, 0.077];
    for (const side of [-1, 1]) shapes.push(beam(add(centre, [0, 0.082, 0]), add(centre, [side * (0.163 - Math.abs(y) * 0.49), -0.009, 0]), 0.034, 'hot'));
  }
  return shapes.map((s) => ({ ...s, at: HANGING.tag }));
}
function postShapes() {
  const k = HANGING.lanternScale, p = HANGING.lantern, shapes = [turned(HANGING.post, HANGING.postSize, 0, 'bronze')];
  shapes.push(disc(p, 0.145 * k, 0.37 * k, 'hot'));
  for (const side of [-1, 1]) {
    shapes.push(disc(add(p, [0, side * 0.2 * k, 0]), 0.174 * k, 0.069 * k, 'metal'));
    for (const z of [-1, 1]) shapes.push(turned(add(p, [side * 0.103 * k, 0, z * 0.103 * k]), scale([0.022, 0.39, 0.022], k), 0, 'bronze'));
  }
  shapes.push(disc(add(p, [0, 0.31 * k, 0]), 0.246 * k, 0.17 * k, 'metal', 0.19));
  shapes.push(disc(add(p, [0, 0.42 * k, 0]), 0.043 * k, 0.084 * k, 'gold'));
  return shapes.map((s) => ({ ...s, at: HANGING.tag }));
}

// Every piece of one stand-in as an oriented box (centre, half sizes, and its turn phi about Z) that encloses it;
// rings and discs are enclosed by a square box.
function solid(shape) {
  const o = shape.at;
  if (shape.kind === 'beam') {
    const a = add(o, shape.a), b = add(o, shape.b), d = [b[0] - a[0], b[1] - a[1], b[2] - a[2]];
    // every beam of these hangings lies in a plane facing +Z: its length is the box's local x, turned by phi
    return { centre: [(a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2], half: [Math.hypot(...d) / 2, shape.w / 2, shape.w / 2], phi: Math.atan2(d[1], d[0]) };
  }
  if (shape.kind === 'box') return { centre: add(o, shape.p), half: scale(shape.size, 0.5), phi: shape.phi };
  if (shape.kind === 'ring') return { centre: add(o, shape.p), half: [shape.r + shape.w / 2, shape.r + shape.w / 2, shape.w / 2], phi: 0 };
  return { centre: add(o, shape.p), half: [shape.r, shape.h / 2, shape.r], phi: 0 };
}
// The box that encloses a piece: [x0, y0, z0, x1, y1, z1] relative to ORE_CART.
export function boundsOf(piece) {
  const min = [Infinity, Infinity, Infinity], max = [-Infinity, -Infinity, -Infinity];
  for (const sx of [-1, 1])
    for (const sy of [-1, 1])
      for (const sz of [-1, 1]) {
        const v = rotZ([sx * piece.half[0], sy * piece.half[1], sz * piece.half[2]], piece.phi);
        for (let c = 0; c < 3; c++) (min[c] = Math.min(min[c], piece.centre[c] + v[c]), max[c] = Math.max(max[c], piece.centre[c] + v[c]));
      }
  return [...min, ...max];
}

export const HANGINGS = { seal: sealShapes(), tag: tagShapes(), post: postShapes() };
// The enclosing boxes of each hanging, with its colour: what the verifier keeps the props clear of.
export function hangingBoxes() {
  return Object.entries(HANGINGS).flatMap(([name, shapes]) => shapes.map((shape) => ({ hanging: name, box: boundsOf(solid(shape)), colour: shape.colour })));
}

// ---- stand-ins for the sheet
// An oriented box as the renderer draws them: its local x runs along the beam, turned about Z by phi.
function orientedBox(piece, colour, extra = {}) {
  const c = Math.cos(piece.phi), s = Math.sin(piece.phi), [hx, hy, hz] = piece.half, o = piece.centre;
  const local = [
    [[1, 0, 0], [hx, -hy, -hz], [hx, hy, -hz], [hx, hy, hz], [hx, -hy, hz]],
    [[-1, 0, 0], [-hx, -hy, hz], [-hx, hy, hz], [-hx, hy, -hz], [-hx, -hy, -hz]],
    [[0, 1, 0], [-hx, hy, -hz], [-hx, hy, hz], [hx, hy, hz], [hx, hy, -hz]],
    [[0, -1, 0], [-hx, -hy, hz], [-hx, -hy, -hz], [hx, -hy, -hz], [hx, -hy, hz]],
    [[0, 0, 1], [-hx, -hy, hz], [hx, -hy, hz], [hx, hy, hz], [-hx, hy, hz]],
    [[0, 0, -1], [hx, -hy, -hz], [-hx, -hy, -hz], [-hx, hy, -hz], [hx, hy, -hz]],
  ];
  const turn = (v) => [v[0] * c - v[1] * s, v[0] * s + v[1] * c, v[2]];
  const pos = [], nor = [], idx = [];
  for (const [n, ...quad] of local) {
    const base = pos.length / 3;
    for (const q of quad) (pos.push(...add(o, turn(q))), nor.push(...turn(n)));
    idx.push(base, base + 1, base + 2, base, base + 2, base + 3);
  }
  return { name: 'hanging', pos: new Float32Array(pos), nor: new Float32Array(nor), uv: null, idx: new Uint16Array(idx), base: null, mr: null, factor: colour, metallic: 0.35, roughness: 0.6, specular: 0.3, doubleSided: false, ...extra };
}
// A short cylinder facing +Z (the rings and discs of the faces).
function facingDisc(centre, radius, height, colour, segments = 24, extra = {}) {
  const pos = [], nor = [], idx = [];
  for (let i = 0; i <= segments; i++) {
    const a = (i / segments) * TAU, x = Math.cos(a), y = Math.sin(a);
    pos.push(centre[0] + x * radius, centre[1] + y * radius, centre[2] - height / 2, centre[0] + x * radius, centre[1] + y * radius, centre[2] + height / 2);
    nor.push(x, y, 0, x, y, 0);
  }
  for (let i = 0; i < segments; i++) idx.push(i * 2, i * 2 + 2, i * 2 + 3, i * 2, i * 2 + 3, i * 2 + 1);
  for (const [sign, k] of [[1, 1], [-1, 0]]) {
    const base = pos.length / 3;
    pos.push(centre[0], centre[1], centre[2] + (sign * height) / 2);
    nor.push(0, 0, sign);
    for (let i = 0; i <= segments; i++) (pos.push(pos[(i * 2 + k) * 3], pos[(i * 2 + k) * 3 + 1], pos[(i * 2 + k) * 3 + 2]), nor.push(0, 0, sign));
    for (let i = 0; i < segments; i++) idx.push(base, base + 1 + i + 1, base + 1 + i);
  }
  return { name: 'hanging', pos: new Float32Array(pos), nor: new Float32Array(nor), uv: null, idx: new Uint16Array(idx), base: null, mr: null, factor: colour, metallic: 0.35, roughness: 0.6, specular: 0.3, doubleSided: false, ...extra };
}
// The stand-ins of one hanging as renderer primitives: `seal`, `tag` (the sign only), `post` (post and lantern).
export function hangingStandIns(name, { glow = true } = {}) {
  return HANGINGS[name].flatMap((shape) => {
    const o = shape.at, colour = COLOURS[shape.colour], lit = glow && (shape.colour === 'hot' || shape.colour === 'cold');
    const extra = lit ? { emissive: scale(COLOURS[shape.colour], 1.8), noShadow: true } : {};
    if (shape.kind === 'beam' || shape.kind === 'box') return orientedBox(solid(shape), colour, extra);
    if (shape.kind === 'ring') {
      // the ring as the script draws it: beams round the circle
      const pieces = [];
      for (let i = 0; i < shape.segments; i++) {
        const a = (TAU * i) / shape.segments, b = (TAU * (i + 1)) / shape.segments;
        const on = (angle) => add(shape.p, [shape.r * Math.cos(angle), shape.r * Math.sin(angle), 0]);
        pieces.push(orientedBox(solid({ kind: 'beam', a: on(a), b: on(b), w: shape.w, at: o }), colour, extra));
      }
      return pieces;
    }
    if (name === 'post') {
      const c = add(o, shape.p), rTop = shape.r * shape.taper;
      return cylinder(c[0], c[1] - shape.h / 2, c[2], shape.r, shape.h, colour, 12, { ...extra, ...(shape.taper < 1 ? { taper: [rTop / shape.r] } : {}) });
    }
    return [facingDisc(add(o, shape.p), shape.r, shape.h, colour, 24, extra)];
  });
}
