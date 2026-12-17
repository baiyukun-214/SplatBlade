// Iron ingots: eighteen narrow-bottomed bars in three courses, the joints of one course away from the joints of
// the course under it. Each bar is cast with a slight draft (narrower at the bottom, a little narrower again at
// the ends), its top dished by the shrinkage of the cooling metal and raised again at the pouring end. The skin
// is the blue-grey scale the metal grows in the mould; the cut ends are bright. Every bar is set down on the
// course below it, so that it rests where it touches. Origin: the centre of the footprint on the ground.
import { Shell, finish } from '../red-iron-forge-props/mesh.mjs';
import { clamp, fbm, hash, hex, mix, noise, shade, smooth } from '../red-iron-forge-props/atlas.mjs';
import { roundedOutline, placed } from './shapes.mjs';
import { settle } from './solid.mjs';
import { put } from './paint.mjs';

export const INGOT = { length: 0.36, height: 0.115, topWidth: 0.115, bottomWidth: 0.098, endTaper: 0.014, dish: 0.0045, arris: 0.0065 };
// rows across (z) course by course, and where the joint between the two bars of a row falls (x)
const COURSES = [
  { rows: [-0.189, -0.063, 0.063, 0.189], joints: [0.05, -0.05, 0.05, -0.05] },
  { rows: [-0.126, 0, 0.126], joints: [0, 0, 0] },
  { rows: [-0.063, 0.063], joints: [0.05, -0.05] },
];
const JOINT_GAP = 0.012;

// The section in the (across, up) plane, with what the painter needs to know about it: the distance along the
// outline of every point and its height.
const { length: L, height: H, topWidth, bottomWidth, arris: AR } = INGOT;
const outline = roundedOutline([[bottomWidth / 2, 0], [topWidth / 2, H], [-topWidth / 2, H], [-bottomWidth / 2, 0]], [0.003, AR, AR, 0.003], [1, 3, 3, 1], [3, 8, 3, 1]);
const N = outline.points.length;
const S = [0];
for (let i = 1; i <= N; i++) S.push(S[i - 1] + Math.hypot(outline.points[i % N][0] - outline.points[i - 1][0], outline.points[i % N][1] - outline.points[i - 1][1]));
const PERIMETER = S[N];
const arcMid = (k) => (S[outline.marks[k].first] + S[outline.marks[k].last]) / 2;
const ARRIS = [arcMid(1), arcMid(2)]; // along the outline, the middle of each rounded top corner
const heightAt = (t) => {
  const w = ((t % PERIMETER) + PERIMETER) % PERIMETER;
  let i = 0;
  while (i < N - 1 && S[i + 1] < w) i++;
  const f = (w - S[i]) / Math.max(1e-9, S[i + 1] - S[i]);
  return outline.points[i][1] + (outline.points[(i + 1) % N][1] - outline.points[i][1]) * f;
};
const TOPNESS = outline.points.map(([z, y]) => clamp((y - (H - AR)) / AR) * (1 - Math.pow(Math.abs(z) / (topWidth / 2), 6)));
const SECTIONS = [-L / 2, -0.168, -0.15, -0.11, -0.055, 0, 0.055, 0.11, 0.15, 0.168, L / 2];

// One bar in its own coordinates: centred on x and z, standing on y = 0. Returns points, triangles and, per
// vertex, the patch and texture coordinate.
function bar(variant) {
  const pts = [], tex = [];
  const endScale = (x) => 1 - INGOT.endTaper * smooth(0.15, L / 2, Math.abs(x));
  for (const x0 of SECTIONS) {
    const k = endScale(x0);
    // the shrinkage dish, deepest in the middle of the bar and gone before the ends; the pouring end (+x) swells
    const dish = INGOT.dish * Math.max(0, 1 - (x0 / 0.15) ** 2), lip = 0; // both ends stay level, so a bar rests on the ends of the bars under it
    outline.points.forEach(([z, y], i) => {
      pts.push(x0, y * k - TOPNESS[i] * dish + TOPNESS[i] * lip, z * k);
      tex.push(['skin', x0 + L / 2 + variant.u, S[i] + variant.v]);
    });
  }
  const tris = [];
  for (let s = 0; s + 1 < SECTIONS.length; s++)
    for (let i = 0; i < N; i++) {
      const a = s * N + i, b = s * N + ((i + 1) % N), c = (s + 1) * N + ((i + 1) % N), d = (s + 1) * N + i;
      tris.push(a, b, c, a, c, d);
    }
  // the ends: a ring of their own over the outline (the skin keeps its texture coordinates), fanned from the centre
  for (const [end, x0] of [[0, -L / 2], [1, L / 2]]) {
    const k = endScale(x0), cy = (H * k) / 2, base = pts.length / 3;
    for (let i = 0; i < N; i++) {
      pts.push(pts[(end * (SECTIONS.length - 1) * N + i) * 3], pts[(end * (SECTIONS.length - 1) * N + i) * 3 + 1], pts[(end * (SECTIONS.length - 1) * N + i) * 3 + 2]);
      tex.push(['end', outline.points[i][0] * k + topWidth / 2 + variant.e, outline.points[i][1] * k + variant.f]);
    }
    const centre = pts.length / 3;
    pts.push(x0, cy, 0);
    tex.push(['end', topWidth / 2 + variant.e, cy + variant.f]);
    for (let i = 0; i < N; i++) tris.push(centre, base + i, base + ((i + 1) % N));
  }
  return { points: Float64Array.from(pts), tris: Uint32Array.from(tris), tex };
}

export function buildIngots() {
  const shell = new Shell('ingots');
  const placed_ = [];
  let index = 0;
  for (const course of COURSES) {
    const under = placed_.filter((p) => p.course === COURSES.indexOf(course) - 1);
    course.rows.forEach((z, r) => {
      const joint = course.joints[r];
      for (const side of [-1, 1]) {
        const x = joint + side * (JOINT_GAP / 2 + L / 2);
        const yaw = (hash(index, 1, 71) - 0.5) * 0.024, dz = (hash(index, 2, 71) - 0.5) * 0.005;
        const variant = { u: Math.floor(hash(index, 3, 71) * 2) * 0.36, v: Math.floor(hash(index, 4, 71) * 2) * 0.45, e: Math.floor(hash(index, 5, 71) * 2) * 0.115, f: Math.floor(hash(index, 6, 71) * 2) * 0.115 };
        const b = bar(variant);
        const points = placed(b.points, { yaw, move: [x, 0, z + dz] });
        const piece = settle(points, b.tris, 'ingot' + index, under, { start: 1.0 });
        if (!piece) throw new Error('ingot ' + index + ' has nowhere to go');
        piece.course = COURSES.indexOf(course);
        placed_.push(piece);
        for (let t = 0; t < b.tris.length; t += 3) {
          const corner = (c) => {
            const i = b.tris[t + c], [patch, u, v] = b.tex[i];
            return shell.corner(piece.points[i * 3], piece.points[i * 3 + 1], piece.points[i * 3 + 2], patch, u, v);
          };
          shell.tri(corner(0), corner(1), corner(2));
        }
        index++;
      }
    });
  }
  return { shells: [shell], patches: ingotPatches(), pieces: placed_ };
}

// ---- texture
const SCALE = ['#3b3e45', '#3e4148', '#42454c', '#373a41'].map(hex);
const RUST1 = hex('#55341f'), RUST2 = hex('#6d4226'), STEEL = hex('#8f969e'), STRAW = hex('#65573a'), BLUE = hex('#384763'), DISH = hex('#1f2125');

function skinPaint(u, v, out) {
  const V = 0.45, U = 0.36, kx = Math.floor(u / U), ky = Math.floor(v / V), x = u - kx * U, t = v - ky * V;
  const seed = 3 + kx * 7 + ky * 13;
  const to = (a) => Math.min(Math.abs(t - a), PERIMETER - Math.abs(t - a));
  const da = Math.min(to(ARRIS[0]), to(ARRIS[1])); // distance along the outline from the nearest top corner
  const down = 1 - heightAt(t) / H; // 0 at the top of the section, 1 at the bottom
  const dEnd = Math.min(x, L - x);
  // the skin: even blue-black with a faint drift in tone and the fine grain of a sand mould
  let c = shade(SCALE[Math.min(3, Math.floor(clamp(fbm(x * 9, t * 16, seed, 3), 0, 0.999) * 4))], 0.95 + 0.1 * fbm(x * 30, t * 30, seed + 1, 2));
  c = shade(c, 0.93 + 0.14 * hash(Math.floor((x + kx * U) / 0.0014), Math.floor((t + ky * V) / 0.0014), seed + 2));
  // the network of fine cracks the scale grows as it cools
  const wrinkle = Math.abs(noise(x * 150, t * 150, seed + 3) - 0.5), coarse = Math.abs(noise(x * 62, t * 62, seed + 4) - 0.5);
  if (coarse < 0.022) c = shade(c, 0.72 + 5 * coarse);
  if (wrinkle < 0.05) c = shade(c, 0.86 + 2 * wrinkle);
  else if (wrinkle < 0.075) c = shade(c, 1.06);
  // heat tints running out towards the cut ends: straw, then blue, broken up along the bar
  const wobble = 0.014 * (noise(t * 40, 0, seed + 5) - 0.5) * 2, broken = 0.5 + 0.5 * noise(x * 50, t * 25, seed + 6);
  c = mix(c, STRAW, 0.3 * smooth(0.012 + wobble, 0.028 + wobble, dEnd) * (1 - smooth(0.038 + wobble, 0.052 + wobble, dEnd)) * broken);
  c = mix(c, BLUE, 0.3 * smooth(0.038 + wobble, 0.052 + wobble, dEnd) * (1 - smooth(0.07 + wobble, 0.09 + wobble, dEnd)) * broken);
  // the scale itself is not one colour: drifts of brownish and greyish oxide
  c = mix(c, hex('#4a4038'), 0.3 * smooth(0.5, 0.82, fbm(x * 7, t * 9, seed + 12, 2)));
  // rust along the bottom edges and at the ends, where the skin has flaked: ragged patches with soft edges, their
  // noise bent out of shape so that they do not come out as round spots
  const bendU = (noise(x * 5, t * 7, seed + 20) - 0.5) * 0.03, bendV = (noise(x * 5 + 9, t * 7 + 3, seed + 21) - 0.5) * 0.05;
  const q = fbm(x * 14 + bendU, t * 20 + bendV, seed + 7, 3), thr = 0.79 - 0.17 * down - 0.06 * (1 - smooth(0, 0.05, dEnd)) + 0.05 * (noise(x * 6, t * 9, seed + 22) - 0.5);
  let rusted = 0;
  if (q > thr) (c = mix(c, RUST1, 0.9 * smooth(thr, thr + 0.09, q))), (rusted = 0.6 * smooth(thr, thr + 0.09, q));
  if (q > thr + 0.07) (c = mix(c, RUST2, 0.8 * smooth(thr + 0.07, thr + 0.15, q))), (rusted = Math.max(rusted, 0.6 + 0.4 * smooth(thr + 0.07, thr + 0.15, q)));
  if (hash(Math.floor(x / 0.007), Math.floor(t / 0.007), seed + 8) < 0.003 + 0.02 * down * down) (c = RUST1), (rusted = 0.8);
  // the top corners rubbed bright by slings and hands
  const rub = (1 - smooth(0.0018, 0.0058 + 0.0025 * noise(x * 30, 0, seed + 9), da)) * (1 - 0.85 * rusted);
  c = mix(c, STEEL, 0.62 * rub);
  // and a duller, patchy rub over the top face itself
  const face = (1 - smooth(0.016, 0.03, da)) * smooth(0.5, 0.78, fbm(x * 9, t * 14, seed + 10, 2));
  c = mix(c, shade(STEEL, 0.72), 0.4 * face * (1 - rusted));
  // mould wash lying in the dish
  c = mix(c, DISH, 0.4 * (1 - smooth(0.012, 0.03, da)) * smooth(0.4, 0.8, fbm(x * 7, t * 9, seed + 11, 2)) * (1 - rusted));
  out.rough = 0.66 + 0.22 * rusted - 0.17 * rub - 0.12 * face;
  out.metal = 0.5 + 0.35 * rub + 0.15 * face - 0.45 * rusted;
  return c;
}
function endPaint(u, v, out) {
  const E = 0.115, ex = Math.floor(u / E), ey = Math.floor(v / E), a = u - ex * E, b = v - ey * E; // across, up
  const seed = 51 + ex * 3 + ey * 5;
  const k = 1 - INGOT.endTaper, top = topWidth * k, bottom = bottomWidth * k, h = H * k;
  const side = (b / h) * (top - bottom) / 2 + bottom / 2; // half the width of the section at this height
  const edge = Math.min(side - Math.abs(a - top / 2), b, h - b);
  // the saw's marks run across the end
  let c = shade(hex('#767b82'), 0.94 + 0.1 * noise(a * 50, b * 900, seed) + 0.05 * (noise(a * 300, b * 300, seed + 1) - 0.5));
  if (hash(Math.floor(a / 0.006), Math.floor(b / 0.006), seed + 2) < 0.05) c = shade(c, 0.8); // flakes of graphite
  c = mix(c, SCALE[1], 0.85 * (1 - smooth(0.0015, 0.005, edge))); // the skin folds round the corner
  c = mix(c, RUST1, 0.5 * (1 - smooth(0.0, 0.02, h - b)) * smooth(0.4, 0.8, fbm(a * 40, b * 40, seed + 3, 2)));
  out.rough = 0.62 + 0.22 * (1 - smooth(0.0015, 0.005, edge));
  out.metal = 0.78 - 0.33 * (1 - smooth(0.0015, 0.005, edge));
  return c;
}
export function ingotPatches() {
  return [
    { name: 'skin', w: 0.72, h: 0.9, density: 384, roughness: 0.6, metallic: 0.55, paint: put(skinPaint) },
    { name: 'end', w: 0.23, h: 0.23, density: 384, roughness: 0.8, metallic: 0.7, paint: put(endPaint) },
  ];
}
export const measure = { length: L, height: H, topWidth, bottomWidth, perimeter: PERIMETER, courses: COURSES.length, count: COURSES.reduce((s, c) => s + c.rows.length * 2, 0) };
