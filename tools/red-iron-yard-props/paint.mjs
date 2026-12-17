// The painters shared by the yard props, in the palette of the third batch's anvil: old oak, wrought iron gone
// rusty in patches, and the small pieces that go with them. Colours are sRGB; every painter writes r, g, b in
// 0–255, `rough` and `metal` in 0–1 into `out`, at a point (u, v) in metres inside its patch.
import { bowl, clamp, fbm, hash, hex, mix, noise, segmentDistance, shade, smooth } from '../red-iron-forge-props/atlas.mjs';

// Painters return their colour; the atlas wants it written into `out`.
export const put = (paint) => (u, v, out) => {
  const c = paint(u, v, out);
  out.r = c[0];
  out.g = c[1];
  out.b = c[2];
};

// ---- oak
export const OAK = {
  tones: ['#5a4836', '#65513d', '#6d5843', '#57483a', '#705c46'].map(hex),
  grey: hex('#7b7568'), // weathered silvering
  pale: hex('#94805f'), // rubbed fibres along an edge
  grain: hex('#2c2116'),
  dirt: hex('#2a231b'),
  wet: hex('#1f1a15'),
  rust: hex('#5c3a22'),
};
const OAK_DARK = { ...OAK, tones: ['#443527', '#4c3b2c', '#523f2e', '#40332a'].map(hex) };

// A plank: u along the grain, v across it. `width` and `length` are the patch's; everything else says how worn,
// dirty, greyed or dusty this board is and where the nails went.
export function plank({ seed = 1, width, length, palette = OAK, grey = 0.25, worn = 0, dirt = 0, dust = null, soot = 0, stains = [], rings = 74, roughness = 0.88, scrubbed = 0, grime = {}, dark = 1, checks = 0, late = 0.42 }) {
  // which way dirt rises from and soot thickens: across the board (v) or along it (u), for posts and beams
  const dirtAlong = grime.dirt ?? 'v', sootAlong = grime.soot ?? 'v';
  const tone = palette.tones[Math.floor(hash(seed, 0, 11) * palette.tones.length)];
  const ku = length * (0.15 + 0.7 * hash(seed, 1, 11)), kv = width * (0.2 + 0.6 * hash(seed, 2, 11));
  const hasKnot = hash(seed, 3, 11) < 0.4;
  const ringFreq = rings * (0.8 + 0.5 * hash(seed, 4, 11));
  return (u, v, out) => {
    // the grain wanders across the board and runs out of the end a little unevenly
    const wander = 0.011 * (noise(u * 2.6 + seed * 3.7, v * 7, seed * 17 + 1) - 0.5) * 2 + 0.0035 * (noise(u * 9, v * 34, seed * 17 + 2) - 0.5) * 2;
    const g = (v + wander) * ringFreq + 1.4 * (noise(u * 1.3, seed * 2.1, seed * 17 + 3) - 0.5);
    const f = g - Math.floor(g);
    let c = tone;
    c = shade(c, 0.95 + 0.1 * (noise(u * 3, v * 5, seed * 17 + 4) - 0.5) * 2);
    const late = smooth(0.7, 0.86, f) * (1 - smooth(0.94, 1, f));
    c = mix(c, palette.grain, late * (0.7 + 0.3 * (noise(u * 6, v * 3, seed * 17 + 13) - 0.5) * 2)); // uneven: some rings fainter
    c = shade(c, 0.93 + 0.15 * noise(u * 34, v * 520, seed * 17 + 5)); // fibres
    // silvering: the weather gets in irregularly
    const w = fbm(u * 3.6, v * 5.5, seed * 17 + 6, 3);
    c = mix(c, palette.grey, grey * smooth(0.3, 0.75, w) * (1 - scrubbed));
    c = shade(c, dark);
    if (hasKnot) {
      const r = Math.hypot(u - ku, (v - kv) * 1.9);
      if (r < 0.024) c = shade(c, (0.8 + 0.2 * Math.cos(r * 1100)) * (0.7 + 0.3 * smooth(0.004, 0.012, r)));
      if (r < 0.0045) c = palette.grain;
    }
    // rub: pale crushed fibres within a finger's width of a long edge, the boundary never straight
    const edge = Math.min(v, width - v), reach = 0.005 + 0.012 * noise(u * 7 + seed, 0, seed * 17 + 7);
    const rub = worn * (1 - smooth(reach, reach + 0.009, edge));
    c = mix(c, palette.pale, 0.75 * rub);
    // dirt rising from the lower edge (v near 0), or from the foot of a post (u near 0)
    const low = dirtAlong === 'u' ? u : v, reachD = dirtAlong === 'u' ? 0.3 : 0.075;
    const muck = dirt * (1 - smooth(0.012, reachD + 0.03 * noise(u * 5 + v * 5, seed, seed * 17 + 8), low));
    c = mix(c, palette.dirt, 0.7 * muck);
    if (dust) c = mix(c, hex(dust.colour), (dust.amount ?? 0.5) * smooth(0.42, 0.8, fbm(u * 8.5, v * 9.5, seed * 17 + 9, 3)) * (dust.high ? smooth(width * 0.35, width * 0.95, v) : 1));
    if (soot) {
      // smoke blackens the upper part: the top of a board (v), or the top of a post (u)
      const high = sootAlong === 'u' ? smooth(length * 0.55, length * 0.98, u) : smooth(width * 0.3, width, v);
      c = mix(c, hex('#15140f'), soot * smooth(0.4, 0.8, fbm(u * 5, v * 6, seed * 17 + 10, 3)) * (0.35 + 0.65 * high));
    }
    for (const [su, sv, radius, colour] of stains) {
      const d = Math.hypot(u - su, v - sv);
      if (d < radius) c = mix(c, hex(colour), 0.7 * (1 - smooth(radius * 0.35, radius, d)));
      else if (d < radius + 0.004) c = shade(c, 0.82);
    }
    // a drying split starting from one end, along the grain
    if (hash(seed, 5, 11) < 0.55) {
      const sv = kv * 0.7, run = 0.05 + 0.1 * hash(seed, 6, 11), fromStart = hash(seed, 7, 11) < 0.5;
      const along = fromStart ? u : length - u, line = sv + 0.002 * (noise(along * 60, seed, seed * 17 + 12) - 0.5);
      if (along < run && Math.abs(v - line) < 0.0007 * (1 - along / run)) c = palette.grain;
    }
    // long drying checks down the grain, here and there
    for (let k = 0; k < checks; k++) {
      const line = width * (0.15 + 0.7 * hash(seed, 8 + k, 11)) + 0.003 * (noise(u * 9, seed + k, seed * 17 + 14) - 0.5) * 2, gate = noise(u * 2.2 + k * 7, seed, seed * 17 + 15);
      if (gate > 0.5 && Math.abs(v - line) < 0.0007 + 0.0009 * smooth(0.5, 0.8, gate)) c = palette.grain;
    }
    out.rough = roughness - 0.28 * rub - 0.15 * scrubbed + 0.05 * muck;
    out.metal = 0;
    return c;
  };
}

// The sawn end of a board: rings seen as arcs about a pith some way off, darker and dirtier than the side.
export function endGrain({ seed = 1, width, thick, palette = OAK, rings = 74, dirt = 0, dust = null, stains = [] }) {
  const tone = palette.tones[Math.floor(hash(seed, 0, 13) * palette.tones.length)];
  const cu = width * (0.1 + 0.8 * hash(seed, 1, 13)), away = 0.25 + 0.5 * hash(seed, 2, 13), up = hash(seed, 3, 13) < 0.5 ? 1 : -1;
  const cut = 0.5 + 1.2 * hash(seed, 4, 13);
  return (u, v, out) => {
    const r = Math.hypot(u - cu, v + away * up);
    const f = (r * rings * cut + 0.8 * (noise(u * 40, v * 40, seed * 13 + 1) - 0.5)) % 1;
    let c = shade(tone, 0.8 + 0.12 * (noise(u * 30, v * 30, seed * 13 + 2) - 0.5) * 2);
    c = mix(c, palette.grain, 0.55 * smooth(0.7, 0.88, f) * (1 - smooth(0.93, 1, f)));
    // the saw left fine lines across the end
    c = shade(c, 0.95 + 0.07 * Math.sin((v / thick) * 260 + 2 * noise(u * 30, 0, seed * 13 + 3)));
    c = mix(c, palette.dirt, 0.6 * dirt);
    if (dust) c = mix(c, hex(dust.colour), (dust.amount ?? 0.5) * smooth(0.5, 0.85, fbm(u * 14, v * 14, seed * 13 + 4, 2)));
    for (const [su, sv, radius, colour] of stains) if (Math.hypot(u - su, v - sv) < radius) c = mix(c, hex(colour), 0.6);
    out.rough = 0.93;
    out.metal = 0;
    return c;
  };
}

// ---- iron, in the anvil's blue-black with rust in patches. Frequencies are per metre; with `period` (metres
// along u) the markings wrap after that length, as a band or a tyre must.
export const IRON = { tones: ['#282c35', '#2a2e38', '#2c303b', '#2f3440'].map(hex), rust1: hex('#4e301d'), rust2: hex('#65401f'), steel: hex('#8d949c'), soot: hex('#171a20') };
export function iron({ seed = 1, rust = 0.35, soot = 0, worn = 0, period = 0, streak = 'u', blotch = 9, rustFreq = 0, roughness = 0.62, metallic = 0.35 }) {
  return (u, v, out) => {
    // value noise at (freqU per metre, freqV per metre); when it wraps, a whole number of cells per period
    const n = (freqU, freqV, s, octaves = 3) => {
      const cells = period > 0 ? Math.max(1, Math.round(freqU * period)) : 0;
      return fbm(period > 0 ? (u / period) * cells : u * freqU, v * freqV, s, octaves, cells);
    };
    const blot = Math.min(3, Math.floor(clamp(n(blotch, blotch, seed), 0, 0.999) * 4));
    let c = shade(IRON.tones[blot], 1 + 0.07 * (n(46, 170, seed + 1, 1) - 0.5));
    // forging streaks along the length of the bar
    c = shade(c, 0.93 + 0.14 * (streak === 'u' ? n(22, 420, seed + 2, 1) : n(420, 22, seed + 2, 1)));
    // rust: soft patches with a darker, tighter core
    const rf = rustFreq || blotch; // small parts want small patches
    const q = n(rf, rf, seed + 3);
    const t1 = 0.7 - 0.2 * rust, t2 = 0.8 - 0.2 * rust;
    let rusted = 0;
    if (q > t1) (c = mix(c, IRON.rust1, smooth(t1, t1 + 0.05, q))), (rusted = 0.7);
    if (q > t2) (c = IRON.rust2), (rusted = 1);
    const speck = Math.max(0.004, 0.3 / rf);
    if (hash(Math.floor(u / speck), Math.floor(v / speck), seed + 5) < 0.004 * (0.5 + rust)) (c = IRON.rust2), (rusted = 1);
    if (soot) c = mix(c, IRON.soot, soot * smooth(0.3, 0.8, n(6, 6, seed + 6, 2)));
    if (worn) {
      const wmask = smooth(0.35, 0.8, n(5, 5, seed + 7, 2));
      c = mix(c, IRON.steel, worn * (0.35 + 0.65 * wmask) * (1 - rusted));
    }
    out.rough = roughness - 0.2 * worn + 0.24 * rusted;
    out.metal = metallic + 0.3 * worn - (metallic + 0.3 * worn) * 0.85 * rusted;
    return c;
  };
}

// The head of a nail or rivet: a dull dome, bright where it has been knocked, in a ring of rust.
export const rivet = (u, v, out) => {
  const r = Math.hypot(u - 0.5, v - 0.5) * 2;
  out.rough = 0.5 + 0.3 * smooth(0.6, 1, r);
  out.metal = 0.55 - 0.4 * smooth(0.6, 1, r);
  return r > 0.95 ? hex('#4a2f1c') : r > 0.7 ? hex('#5e6268') : shade(hex('#9aa0a6'), 0.9 + 0.2 * smooth(0.3, 0, r));
};

// A plain colour with a little variation, for ends of rods and other small faces.
export const flat = (colour, { roughness = 0.7, metallic = 0.3, vary = 0.06, seed = 0 } = {}) => (u, v, out) => {
  out.rough = roughness;
  out.metal = metallic;
  return shade(hex(colour), 1 + vary * (noise(u * 400, v * 400, seed) - 0.5) * 2);
};

// A helper for painters that add a highlight along one band of a strip: 1 inside the band, fading out over `feather`.
export const band = (v, from, to, feather = 0.002) => smooth(from, from + feather, v) * (1 - smooth(to - feather, to, v));
export { bowl, clamp, fbm, hash, hex, mix, noise, segmentDistance, shade, smooth };
