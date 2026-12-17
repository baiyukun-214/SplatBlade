// The two animations, drawn from time alone with a fixed seed: a chimney smoke that loops seamlessly and a
// grate steam that plays once. Both are "vapour fields". Every puff adds a soft, lumpy blob of density to a
// grid and, where it is the front-most blob, its own sphere shading; the grid is then painted once per pixel —
// banded light and shadow for volume, a front/back tint for depth, and straight alpha in four steps for the
// thinning edges. Nothing goes into PixelFX's light buffer: smoke and steam are ordinary alpha, never glow.
//
// PixelFX supplies the frame, the painter's translucent pixel write, the composite, the seeded random, the
// looping noise and the tiling noise that scrolls without a seam. Coordinates are frame pixels, (0, 0) top-left;
// each animation's anchor is at (anchorX, anchorY).
import { GRATE } from './placement.mjs';

export const FPS = 12;
export const SEED = 731;
// 36 frames, 12 fps, a 3-second loop, 6 × 6. Fitted to the plume with a few pixels to spare: it leans right, so
// the anchor sits left of centre, and fresh smoke reaches a couple of rows below the rim of the stack.
export const SMOKE = { name: 'forge_smoke', w: 80, h: 136, anchorX: 20, anchorY: 130, frames: 36, cols: 6, rows: 6, loop: true, seconds: 3 };
// 10 frames, 12 fps, 0.833 s, played once, 5 × 2. The anchor is the middle of the grate; the 16 rows below it
// hold the near half of the slits, the 48 above the steam.
export const STEAM = { name: 'grate_steam', w: 64, h: 64, anchorX: 32, anchorY: 48, frames: 10, cols: 5, rows: 2, loop: false, seconds: 10 / 12 };

const ALPHA = [0.25, 0.5, 0.75, 1];

// Density plus what carries it: each pixel remembers how much of its density came from the front and from
// puffs that are still warm (smoke) or fresh (steam). The density is shaded as one body when painted, so no
// puff has a light of its own: where puffs overlap they merge instead of reading as a row of balls.
class Field {
  constructor(w, h) {
    this.w = w;
    this.h = h;
    const n = w * h;
    this.rho = new Float32Array(n);
    this.front = new Float32Array(n);
    this.warm = new Float32Array(n);
    this.den = new Float32Array(n); // the density as painted, once roughened by the turbulence
    this.rel = new Float32Array(n); // and the share of that roughness the light sees
  }
  clear() {
    this.rho.fill(0);
    this.front.fill(0);
    this.warm.fill(0);
  }
  // A puff at (cx, cy): radius r, weight wt (its peak density), depth z (0 back … 1 front), warmth, and lumps
  // [[lobes, amplitude, phase]] that bulge the rim and, as the phases turn, roll it.
  puff(cx, cy, r, wt, z, warm, lumps) {
    const { w, h, rho, front, warm: hot } = this;
    let bulge = 0;
    for (const [, amp] of lumps) bulge += amp;
    const reach = r * (1 + bulge) + 0.75;
    const x0 = Math.max(0, Math.floor(cx - reach)), x1 = Math.min(w - 1, Math.ceil(cx + reach));
    const y0 = Math.max(0, Math.floor(cy - reach)), y1 = Math.min(h - 1, Math.ceil(cy + reach));
    for (let y = y0; y <= y1; y++)
      for (let x = x0; x <= x1; x++) {
        const dx = x + 0.5 - cx, dy = y + 0.5 - cy;
        let rr = r;
        if (lumps.length) {
          const ang = Math.atan2(dy, dx);
          for (const [k, amp, phase] of lumps) rr += r * amp * Math.cos(k * ang + phase);
        }
        const q = 1 - (dx * dx + dy * dy) / (rr * rr);
        if (q <= 0) continue;
        const v = wt * q * q, i = y * w + x;
        rho[i] += v;
        front[i] += v * z;
        hot[i] += v * warm;
      }
  }
}

// The colour table of one animation: five tones by three depths, plus the warm (or fresh) variants of its
// darker tones. Numbers, as the painter needs. `all` and `soft` list them as hex for the record and the
// checks: every colour the layer can paint, and those it may paint a translucent pixel with (tone 1 up: the
// deep tone goes on opaque pixels only, so the thin edge is never a dark fringe).
function palette(core, o) {
  const tone = core.ramp(o.tones), back = core.hex(o.back), warm = core.hex(o.warm);
  const table = [];
  for (let d = 0; d < 3; d++) for (let t = 0; t < 5; t++) table.push(core.mix(tone[t], back, o.backMix[d]));
  const hot = [];
  for (let k = 1; k <= 2; k++) for (let t = 0; t < 3; t++) hot.push(core.mix(tone[t], warm, o.warmMix * k));
  const soft = [...table.filter((_, i) => i % 5 > 0), ...hot.filter((_, i) => i % 3 > 0)];
  const hex = (list) => [...new Set(list.map(core.toHex))].sort();
  return { table, hot, all: hex([...table, ...hot]), soft: hex(soft) };
}

// Paint the field into the frame. The density, roughened by the turbulence, is shaded as one body: the slope
// of the density at a pixel is taken for the slant of the smoke's surface there, and the band its light falls
// in is the tone. So a lump is a bump of the whole mass — lit on its upper-left side, in shadow below — and
// the hollow between two puffs is a dark crease, not the outline of a ball. The full turbulence breaks the
// outline; only a share of it (o.relief) crumples the light, or the lit faces would turn to speckle.
// Alpha in four steps; the depth tint from where the density came. o.turb(x, y) is −1 … 1, o.slope how
// steeply density turns into relief.
function paint(p, f, o, pal) {
  const { w, h, rho, front, warm, den, rel } = f, ox = p.ox, oy = p.oy, [lx, ly, lz] = o.light, g = o.slope * 0.5;
  const tr = o.turbulence, trr = tr * o.relief, turb = o.turb;
  for (let i = 0; i < den.length; i++) {
    const t = turb(i % w, (i / w) | 0);
    den[i] = rho[i] * (1 + tr * t);
    rel[i] = rho[i] * (1 + trr * t);
  }
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      const i = y * w + x, r = den[i];
      if (r < 0.012) continue;
      const a = (r - o.alphaFrom) / (o.alphaFull - o.alphaFrom);
      if (a <= 0) continue;
      const step = ALPHA[Math.min(3, Math.floor(a * 4))];
      const nx = ((x ? rel[i - 1] : 0) - (x < w - 1 ? rel[i + 1] : 0)) * g, ny = ((y ? rel[i - w] : 0) - (y < h - 1 ? rel[i + w] : 0)) * g;
      const lam = (nx * lx + ny * ly + lz) / Math.sqrt(nx * nx + ny * ny + 1);
      let t = lam > o.bands[3] ? 4 : lam > o.bands[2] ? 3 : lam > o.bands[1] ? 2 : lam > o.bands[0] ? 1 : 0;
      if (step < 1 && t < (step > 0.5 ? 1 : 3)) t = step > 0.5 ? 1 : 3; // thin edges are never dark: no black fringe
      const z = Math.min(2, Math.floor((front[i] / r) * 3)), heat = warm[i] / r;
      // smoke just out of the flue is dense and dark; it lightens as it swells
      if (o.fresh === 'dark' && heat > 0.45) t = Math.min(t, 1);
      // and the underside of what has just come out catches what is below: the forge for smoke, the grate
      // for steam
      const colour = o.fresh && heat > 0.34 && t < 3 && lam < 0.3 ? pal.hot[(heat > 0.67 ? 3 : 0) + t] : pal.table[z * 5 + t];
      p.blendPx(x + ox, y + oy, colour, step);
    }
  return p;
}

export function createPlumes({ core, fire }) {
  const { rng, wrap, clamp, smooth } = core;
  const { noiseFor } = fire;
  const D = SMOKE.seconds;
  const NL = noiseFor(D); // the smoke's noise: the same at t and t + 3

  // ---------------------------------------------------------------- smoke
  // Every puff is born once a loop and lives a whole number of frames, so at t + 3 the picture is the same.
  // Lives are mixed on purpose: the long climbers carry the column to the top, the shorter ones thicken its
  // lower half. About 35 of the 50 puffs are alive at any moment: enough for the column to be continuous at
  // the root, few enough for it to part into lumps, with creases and see-through notches between them.
  // The births of each kind are spread evenly over the loop (jittered inside their slot), so the mass of each
  // kind alive at a moment hardly changes: the column does not swell and shrink once a loop.
  const KINDS = [[16, 3], [14, 2.25], [12, 1.5], [8, 1]];
  const smokePuffs = [];
  {
    let n = 0;
    for (const [count, life] of KINDS)
      for (let q = 0; q < count; q++, n++) {
        const r = rng(SEED, n), u = () => r.next(), share = life / D;
        smokePuffs.push({
          born: ((q + 0.1 + 0.8 * u()) / count) * D,
          life,
          // the climb: a little faster out of the flue, slowing to a drift, scaled to how high it gets
          rise: 108 * Math.pow(share, 0.9) * (0.9 + 0.2 * u()),
          v0: 50 + 18 * u(), drag: 1.1 + 0.4 * u(), drift: 20 + 14 * u(), // and at uneven paces, so the lumps do not queue at even distances
          // the lean: the wind takes the old smoke further to the right than the young
          wind: (18 + 16 * u()) * Math.pow(share, 0.7),
          lane: (u() - 0.5) * 16, // px/s sideways: the column widens as it rises
          x0: (u() - 0.5) * 6,
          r0: 3.2 + 1.4 * u(), r1: (9 + 9 * u()) * (0.42 + 0.7 * share),
          depth: u(), weight: 0.8 + 0.2 * u(),
          lumps: [[2, 0.12 + 0.1 * u(), 0, r.sign() * (0.7 + 0.6 * u())], [3, 0.06 + 0.08 * u(), 0, r.sign() * (0.9 + 0.8 * u())]],
          // a smaller lobe held off-centre, circling the puff as it ages: the cauliflower look, and the roll
          sub: [u() * 6.283, r.sign() * (0.35 + 0.45 * u()), 0.5 + 0.2 * u(), 0.5 + 0.15 * u()],
          seed: SEED + 400 + n, wob: 1.1 + 0.1 * (n % 5),
        });
      }
  }
  // where a puff is, age seconds after it left the flue
  function smokeAt(q, age, t) {
    const u = age / q.life;
    const drag = q.v0 * q.drag * (1 - Math.exp(-age / q.drag)) + q.drift * age;
    const full = q.v0 * q.drag * (1 - Math.exp(-q.life / q.drag)) + q.drift * q.life;
    // the column's sway is read at the moment the puff was born, so the wiggle climbs with the smoke
    const sway = NL(t - age, 0.67, SEED + 9) * 6 * u + NL(t, q.wob, q.seed) * 1.4 * u;
    const fade = Math.min(1, age / 0.12) * (1 - Math.pow(u, 2.6));
    return {
      x: q.x0 + q.lane * age * (0.5 + 0.5 * u) + q.wind * Math.pow(u, 1.8) + sway,
      y: (-q.rise * drag) / full,
      r: (q.r0 + (q.r1 - q.r0) * Math.sqrt(u)) * (0.88 + 0.24 * q.depth),
      wt: q.weight * fade * (1 - 0.35 * u), // and it thins as it ages
      warm: Math.max(0, 1 - age / 0.5),
      lumps: q.lumps.map(([k, amp, , w]) => [k, amp, w * age]),
      // the off-centre lobe: [x, y, radius, weight]
      sub: [q.sub[0] + q.sub[1] * age, q.sub[2] * Math.min(1, u * 3), q.sub[3], 0.75],
    };
  }
  const smokeField = new Field(SMOKE.w, SMOKE.h);
  const smokePalette = palette(core, {
    tones: ['#3a332f', '#5a4d43', '#7c6c5d', '#9c8c79', '#bfab92'], // grey-brown, dark to light
    back: '#1d2233', backMix: [0.5, 0.22, 0], // further back: darker and bluer, into the night
    warm: '#6e4a30', warmMix: 0.28, // the forge's light on the underside of the youngest smoke
  });
  const smokeStyle = {
    turbulence: 0.44, relief: 0.3, alphaFrom: 0.12, alphaFull: 0.62, light: [-0.5, -0.62, 0.6], slope: 9, bands: [-0.05, 0.3, 0.66, 0.86], fresh: 'dark',
  };
  // A tiling noise scrolled up exactly 14 cells a loop, 7.5 px a cell: 35 px a second, about the smoke's own
  // pace, so the raggedness travels with the column instead of crawling over it — and no seam.
  const smokeTurb = (phase) => (x, y) => core.tileFbm(x / 7.5, y / 7.5 + phase * 14, 0, 14, SEED + 77, 3);
  function drawSmoke(p, t) {
    const f = smokeField;
    f.clear();
    const ax = SMOKE.anchorX, ay = SMOKE.anchorY, phase = wrap(t / D, 1);
    for (const q of smokePuffs) {
      const age = wrap(t - q.born, D);
      if (age >= q.life) continue;
      const s = smokeAt(q, age, t);
      if (s.wt <= 0.001) continue;
      f.puff(ax + s.x, ay + s.y, s.r, s.wt, q.depth, s.warm, s.lumps);
      const [ang, reach, size, share] = s.sub, sr = s.r * size;
      f.puff(ax + s.x + Math.cos(ang) * s.r * reach, ay + s.y + Math.sin(ang) * s.r * reach, sr, s.wt * share, q.depth, s.warm, s.lumps.map(([k, amp, ph]) => [k, amp * 0.7, ph * 0.8 + 1.3]));
    }
    return paint(p, f, { ...smokeStyle, turb: smokeTurb(phase) }, smokePalette);
  }

  // ---------------------------------------------------------------- steam
  // One burst: the six slits flash, then three streams rise fast from alternate slits, spread and thin, and
  // everything is gone before the last frame: the envelope holds to 0.52 s, then closes at 0.735 s, so frame 8
  // (0.667 s) keeps a last wisp and frame 9 (0.75 s) is empty.
  // The middle stream climbs highest, the outer two lean away from it; three small wisps follow each.
  const JETS = GRATE.jets.map((slit, j) => ({ slit, j, out: j - 1, x: GRATE.slitX[slit], lift: [0.82, 1, 0.9][j] }));
  const steamPuffs = [];
  const PER_JET = 15, WISPS = 3;
  JETS.forEach((jet, j) => {
    for (let q = 0; q < PER_JET + WISPS; q++) {
      const r = rng(SEED + 900, j * (PER_JET + WISPS) + q), u = () => r.next(), wisp = q >= PER_JET;
      steamPuffs.push({
        jet,
        along: 0.08 + 0.84 * u(), // where on the slit it starts
        born: wisp ? 0.1 + 0.14 * u() : 0.2 * Math.pow(u(), 1.6), // most of the burst at once, the rest in the first fifth of a second
        life: wisp ? 0.52 + 0.1 * u() : 0.42 + 0.2 * u(),
        v0: (wisp ? 122 : 104) + 14 * u(), drag: 0.33 + 0.05 * u(), drift: 8 + 4 * u(),
        side: (u() - 0.5) * 3.4 + jet.out * (5 + 9 * u()) * (wisp ? 0.5 : 1),
        r0: wisp ? 1.5 + 0.6 * u() : 2.1 + 0.9 * u(), r1: (wisp ? 3.4 + 1.3 * u() : 6 + 3 * u()) * (j === 1 ? 1.15 : 0.95),
        depth: u(), weight: (wisp ? 1.1 : 0.5) + 0.22 * u(), wisp,
        lumps: [[2, 0.14 + 0.12 * u(), 0, r.sign() * (1.6 + 1.6 * u())], [3, 0.08 + 0.08 * u(), 0, r.sign() * (2 + 2 * u())]],
      });
    }
  });
  const steamField = new Field(STEAM.w, STEAM.h);
  const steamPalette = palette(core, {
    tones: ['#9cc5d3', '#bfe0e9', '#daf1f5', '#eefbfc', '#ffffff'], // cold white with the engine's cyan
    back: '#7aa6ba', backMix: [0.5, 0.22, 0], // streams behind the front one: a little cooler, never dark
    warm: '#ffffff', warmMix: 0.7, // fresh steam over the slit, lit from the grate below
  });
  const steamStyle = { turbulence: 0.4, relief: 0.3, alphaFrom: 0.08, alphaFull: 0.85, light: [-0.35, -0.45, 0.82], slope: 7, bands: [-0.05, 0.3, 0.66, 0.86], fresh: 'lift' };
  const steamTurb = (t) => (x, y) => core.fbm(x / 5 + 31, y / 5 - t * 9, SEED + 131, 2);
  function drawSteam(p, t) {
    const f = steamField;
    f.clear();
    const ax = STEAM.anchorX, ay = STEAM.anchorY;
    const env = clamp((0.735 - t) / 0.215);
    // the flash: each slit lights along its whole length for the first frame or two
    const flash = 1 - smooth(0.0, 0.14, t);
    if (flash > 0.01) {
      const lit = core.mix(steamPalette.table[14], steamPalette.table[12], Math.min(1, t * 8));
      GRATE.slitX.forEach((sx, s) => {
        const main = GRATE.jets.includes(s);
        for (let row = 0; row <= GRATE.slitLength; row++) {
          const u = row / GRATE.slitLength, x = Math.round(ax + sx + GRATE.slitLean * u), y = ay + GRATE.slitTop + row;
          p.blendPx(x + p.ox, y + p.oy, lit, flash * (main ? 1 : 0.75));
          p.blendPx(x + 1 + p.ox, y + p.oy, lit, flash * (main ? 0.75 : 0.5));
        }
      });
    }
    for (const q of steamPuffs) {
      const age = t - q.born;
      if (age <= 0 || age >= q.life) continue;
      const u = age / q.life;
      const drag = q.v0 * q.drag * (1 - Math.exp(-age / q.drag)) + q.drift * age;
      const full = q.v0 * q.drag * (1 - Math.exp(-q.life / q.drag)) + q.drift * q.life;
      const y = GRATE.slitTop + 2 + GRATE.slitLength * q.along - 34 * q.jet.lift * (drag / full);
      const x = q.jet.x + GRATE.slitLean * q.along + q.side * Math.pow(u, 1.3);
      const fade = Math.min(1, age / 0.07) * (1 - Math.pow(u, q.wisp ? 1.3 : 2.2));
      const r = (q.r0 + (q.r1 - q.r0) * Math.sqrt(u)) * (0.88 + 0.24 * q.depth);
      f.puff(ax + x, ay + y, r, q.weight * fade * env, q.depth, Math.max(0, 1 - age / 0.3), q.lumps.map(([k, amp, , w]) => [k, amp, w * age]));
    }
    return paint(p, f, { ...steamStyle, turb: steamTurb(t) }, steamPalette);
  }

  // What the checks and the record want to know.
  const smoke = {
    puffs: smokePuffs.length,
    palette: smokePalette.all,
    soft: smokePalette.soft,
    // the live puffs of a frame, in anchor coordinates: { x, y, r, wt }
    state(t) {
      const out = [];
      for (const q of smokePuffs) {
        const age = wrap(t - q.born, D);
        if (age >= q.life) continue;
        const s = smokeAt(q, age, t);
        if (s.wt > 0.001) out.push(s);
      }
      return out;
    },
  };
  const steam = { puffs: steamPuffs.length, palette: steamPalette.all, soft: steamPalette.soft };
  return { drawSmoke, drawSteam, smoke, steam };
}
