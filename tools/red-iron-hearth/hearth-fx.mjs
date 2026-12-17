// The hearth itself: two layers, each a seamless 2-second loop drawn with PixelFX's fire recipes.
// Both are drawn in local space around the bottom-centre anchor: x runs -w/2 … w/2 and y runs -h … 0 with up
// negative, the way PixelFX effects sit on their origin. The fire is what burns behind the grate of the great
// forge (RedIronTownBuilder._build_central_great_forge): a coal bed, tongues that rise between the bars, the
// glow above them, licks and sparks. The embers are what drifts up out of the top of the grate, in front of the
// lintel. Nothing of the scene is drawn here (no bars, bricks or ore): composite.mjs puts the layers onto the
// screenshot for the preview, and in the engine what stands in front of the opening hides them.
export const FPS = 12;
export const FRAMES = 24;
export const COLS = 6;
export const ROWS = 4;
export const SEED = 1908;
export const FIRE = { name: 'hearth_fire', w: 96, h: 80 };
export const EMBERS = { name: 'hearth_embers', w: 96, h: 160 };
const D = FRAMES / FPS;

// Dark to bright: coal red at the bottom of the ramp, orange and gold for the tongues, yellow kept for the
// hottest roots, and two near-white steps at the top that are used sparingly.
const PALETTE = ['#1a0504', '#3a0c08', '#661410', '#9c2214', '#d8461a', '#f5781f', '#ffab33', '#ffd257', '#fff0a0', '#fffbe6'];

// The glow above the fire, near black to ember red in ten steps (see glow()).
const GLOW = ['#140403', '#1d0503', '#270805', '#320a06', '#3f0d07', '#4e1109', '#60150b', '#751a0e', '#8c1f12', '#a52616'];

// Where the grate stands in front of the fire, in the fire layer's pixels, read off the screenshot the preview
// is composited onto: five bars, the cross bar the flames rise from behind, and the top of the cells the embers
// leave from. The bars themselves are not drawn.
const BARS = [-39.5, -18, 1, 22, 40.5];
export const ROOT = -38; // the top of the coal bed, where the tongues are rooted
export const MOUTH = -76; // the top of the grate's cells, where the embers leave the hearth

// The front tongues: unevenly spaced, some centred in a cell and some half behind a bar so that only their edges
// show beside it, with base heights that differ on purpose. No two share a noise channel, so they rise and draw
// back separately instead of the whole fire breathing as one. [x, half-width, base height]
const TONGUES = [
  [-28, 3.8, 20],
  [-11, 3, 13],
  [-5.5, 3.4, 22],
  [9, 3.2, 15],
  [14.5, 3.6, 25],
  [29, 3.4, 18],
  [36, 3, 13],
  [-18.5, 4.6, 24],
  [1.5, 4.8, 28],
  [21.5, 4.6, 21],
];

// flameTongue layers as [width share, height share, ramp step]. The body is orange and gold with a yellow heart
// that stays low; the horns at the tip and the row behind the bars carry no yellow at all.
const FRONT = [
  [1, 1, 6],
  [0.82, 0.88, 4],
  [0.58, 0.6, 3],
  [0.3, 0.3, 2],
];
const TIP = [
  [1, 1, 6],
  [0.8, 0.86, 4],
  [0.5, 0.55, 3],
];
const BACK = [
  [1, 1, 7],
  [0.7, 0.8, 6],
  [0.4, 0.5, 5],
];

export function createHearth({ core, fire }) {
  const { Rng, rand, rng, clamp, wrap } = core;
  const { noiseFor, flameTongue, firePuff, lick, ember, spark, drift } = fire;
  const NL = noiseFor(D);
  const H = [...core.ramp(PALETTE)].reverse(); // hot-first, as the fire recipes index it
  const G = core.ramp(GLOW);
  const R = new Rng(SEED);
  const SPARKS = [H[1], H[2], H[3], H[4]];
  const EMB = [H[0], H[2], H[4], H[6]]; // near-white when it leaves the fire, then yellow, orange, dark red

  const front = TONGUES.map(([x, w, h], i) => ({ i, x: x + R.range(-0.3, 0.3), w, h: h * R.range(0.95, 1.05), n: (SEED * 7 + i) * 13 }));
  // The row behind the bars stands behind the three inner ones only: behind the outer bars it would run past the
  // sides of the frame, and nothing of it shows there anyway.
  const back = BARS.slice(1, 4).map((x, i) => ({ i, x: x + R.range(-0.5, 0.5), w: R.range(6.5, 8), h: R.range(14, 20), n: (SEED * 11 + i) * 17 }));

  // A weak breath shared by everything, so the fire never flickers as one surface; each tongue then rises and
  // draws back on its own noise, with an occasional leap when its slow channel runs high. The rates are all
  // different, and none of the height channels is slow enough to fit a single hump into the loop, so the
  // tongues do not peak together as a rule.
  const flick = (t) => 1 + 0.05 * NL(t, 2.7, SEED + 5) + 0.04 * NL(t, 4.3, SEED + 6);
  const height = (m, t) =>
    Math.min(34, m.h * (0.82 + 0.3 * NL(t, 2.1 + m.i * 0.37, m.n) + 0.55 * Math.max(0, NL(t, 1.3 + m.i * 0.41, SEED + 70 + m.i * 7) - 0.35)) * flick(t));
  const sweep = (m, t, h) => NL(t, 1.4 + m.i * 0.23, m.n + 40) * (1 + h * 0.06) + NL(t, 0.5, SEED + 90) * 0.03 * h - clamp(m.x * 0.05, -1.5, 1.5);
  const tipOf = (m, t) => {
    const h = height(m, t);
    return [m.x + sweep(m, t, h) * 0.85, ROOT + 4 - h * 0.88, h];
  };

  // Coals below the cross bar: dark lumps packed in a jittered grid, the cracks between them dark red, and
  // only where the fire underneath runs hottest an orange glow that crawls along the cracks. The cross bar and
  // the ore cart hide most of this in the scene; a dim red glow shows through the lower right of the grate.
  function coalBed(p, t) {
    p.shade(-46, ROOT + 1, 46, -1, (x, y, out) => {
      // the nearest and the second nearest lumps around this pixel: a crack is where the two are equally near
      const x0 = Math.floor((x + 46) / 11), y0 = Math.floor((-y - 1) / 7);
      let d1 = 1e9, d2 = 1e9, lump = 0, upper = 0;
      for (let j = -1; j <= 1; j++)
        for (let i = -1; i <= 1; i++) {
          const a = x0 + i, b = y0 + j;
          const lx = (a + 0.5 + (rand(a, b, SEED + 31) - 0.5) * 0.8) * 11 - 46, ly = -1 - (b + 0.5 + (rand(a, b, SEED + 32) - 0.5) * 0.7) * 7;
          const d = Math.hypot(x - lx, (y - ly) * 1.3);
          if (d < d1) (d2 = d1), (d1 = d), (lump = a * 131 + b), (upper = y - ly);
          else if (d < d2) d2 = d;
        }
      const crack = clamp(1 - (d2 - d1) / 1.5, 0, 1);
      if (!crack) return upper < 0 ? H[8] : H[9]; // lumps: the face towards the fire a shade warmer
      // most of the network is dark red and only now and then does a stretch run orange
      const heat = clamp(0.05 + 0.5 * NL(t, 1.7, SEED + 34, (x - y) * 0.09 + lump * 0.11) + 0.3 * NL(t, 3.3, SEED + 35, x * 0.2 + lump * 0.37), 0, 1);
      const g = crack * heat;
      out.c = g > 0.55 ? H[4] : g > 0.38 ? H[5] : g > 0.2 ? H[6] : g > 0.08 ? H[7] : g > 0.02 ? H[8] : H[9];
      out.k = 0.08 * Math.max(0, g - 0.45);
    });
  }

  // The glow that fills the top of the cells, as bands of colour from near black to ember red: brightest just
  // over the fire, gone at the top of the grate. The bands are where a field crosses its steps, so their edges
  // are uneven and wander as the field rolls slowly along the fire and boils a little; the whole of it stands
  // higher when the fire stands higher (level). Opaque bands, not a translucent haze: a haze is dithered, and
  // the ordered dots crawl when it moves.
  function glow(p, t, level) {
    p.shade(-46, ROOT - 38, 46, ROOT - 4, (x, y, out) => {
      const u = clamp((ROOT - 4 - y) / 34, 0, 1);
      const roll = 0.5 + 0.5 * NL(t, 1.1, SEED + 310, x * 0.08);
      const boil = NL(t, 4.7, SEED + 311, x * 0.6 - y * 0.5);
      const s = (1 - u) ** 1.2 * (0.78 + 0.3 * roll) * level + 0.1 * boil;
      out.c = G[clamp(Math.round(s * (G.length - 1)), 0, G.length - 1)];
    });
  }

  // The top of the fire: one band of white-hot coal and flame from end to end, so the four cells read as one
  // fire behind the bars. Its edge boils, and its hottest spots travel along it, so it is never a level bar.
  function bedOfFlame(p, t) {
    p.shade(-46, ROOT - 11, 46, ROOT + 3, (x, y) => {
      const col = Math.floor(x);
      const top = ROOT - 1.5 - 3 * NL(t, 1.3, SEED + 300, col * 0.28) - 1.6 * NL(t, 3.9, SEED + 301, col * 0.9);
      if (y < top) return;
      const u = (ROOT + 3 - y) / (ROOT + 3 - top);
      const heat = 0.5 + 0.5 * NL(t, 2.3, SEED + 302, col * 0.35);
      if (u > 0.68) return H[3];
      if (u > 0.4) return heat > 0.5 ? H[2] : H[3];
      return heat > 0.3 ? H[1] : H[2];
    });
  }

  // One tongue: the tongue itself, and a forked tip whose two horns reach out and draw back on noise of their own.
  function tongue(p, m, t, N) {
    const h = height(m, t), sx = sweep(m, t, h), w = m.w * (0.85 + 0.3 * NL(t, 1.9 + m.i * 0.29, m.n + 5));
    flameTongue(p, m.x, ROOT - 3, h, w, sx, N, m.n, H, FRONT, 0.45, 1.5 + h * 0.04);
    for (const side of [-1, 1]) {
      const f = Math.max(0, NL(t, 1.6 + m.i * 0.33, m.n + 80 + side));
      const fh = h * (0.2 + 0.5 * f);
      if (fh < 3.5) continue;
      flameTongue(p, m.x + side * (w * 0.7 + 0.5) + sx * 0.6, ROOT - 3 + h * 0.3, fh, w * 0.48, side * (1.5 + 2.5 * f) + sx * 0.25, N, m.n + 7 + side, H, TIP, 0.5, 1.2);
    }
  }

  // Licks torn off the tips, rising a little and shrinking out.
  function licks(p, t) {
    for (const m of front)
      for (let j = 0; j < 2; j++) {
        const r = rng(SEED + 220, m.i * 2 + j), born = r.next() * D, life = r.range(0.22, 0.34);
        const age = wrap(t - born, D);
        if (age >= life) continue;
        const [tx, ty] = tipOf(m, t - age);
        lick(p, tx + r.range(-10, 10) * age, ty - 2 - r.range(10, 18) * age, 1 - age / life, r.range(0.7, 1.1), H);
      }
  }

  // Flame puffs shed from the tips, burning out as they rise.
  function puffs(p, t) {
    for (let j = 0; j < 8; j++) {
      const m = front[j % front.length], r = rng(SEED + 210, j), born = r.next() * D, life = r.range(0.16, 0.28);
      const age = wrap(t - born, D);
      if (age >= life) continue;
      const [tx, ty] = tipOf(m, t - age);
      const [x, y] = drift(tx + r.range(-1.5, 1.5), ty - 1, r.range(-4, 4), -r.range(14, 26), age, 0, -30, 2.4, 2.4);
      firePuff(p, x, y, 1 - age / life, r.range(0.8, 1.3), r.next(), H, 0.1);
    }
  }

  // A few sparks climbing the draft inside the hearth, between the bars.
  function sparks(p, t) {
    for (let j = 0; j < 6; j++) {
      const r = rng(SEED + 400, j), born = r.next() * D, life = r.range(0.24, 0.44);
      const age = wrap(t - born, D);
      if (age >= life) continue;
      const [x, y, vx, vy] = drift(r.range(-34, 36), ROOT - r.range(1, 8), r.range(-9, 9), -r.range(46, 90), age, 0, -40, 2.6, 2.2);
      spark(p, x, y, vx, vy, 1 - age / life, SPARKS);
    }
  }

  // How high the fire stands at each frame of the loop, as the mean height of its tongues. The glow and the light
  // follow it, slowly: they stand higher when the fire does, and lower when it sinks.
  const mean = Array.from({ length: FRAMES }, (_, i) => front.reduce((s, m) => s + height(m, i / FPS), 0) / front.length);
  const low = Math.min(...mean), high = Math.max(...mean);
  const calm = mean.map((v, i) => [v, i]).sort((a, b) => a[0] - b[0] || a[1] - b[1]).map(([, i]) => i);

  // Light from the fire: a faint bed of it over the coals, and a warm pool that climbs and sinks with each
  // tongue, so the glow above the fire moves with it.
  function light(p, t, level) {
    p.glow(0, ROOT - 3, 42, H[4], 0.05 * level);
    for (const m of front) {
      const h = height(m, t);
      p.glow(m.x + sweep(m, t, h) * 0.6, ROOT - 4 - h * 0.5, 7 + h * 0.3, H[4], 0.16 * level);
    }
  }

  function drawFire(p, t) {
    const N = (rate, seed = 0, off = 0) => NL(t, rate, seed, off);
    // the fire's level this frame, 0.7 … 1.3: never a flicker of the whole surface, only the fire's slow breath
    const frame = ((Math.round(t * FPS) % FRAMES) + FRAMES) % FRAMES; // wraps, so a loop later is the same picture
    const level = 0.7 + 0.6 * ((mean[frame] - low) / (high - low || 1));
    coalBed(p, t);
    glow(p, t, level);
    for (const m of back) flameTongue(p, m.x, ROOT + 2, m.h * (0.85 + 0.3 * NL(t, 1.9 + m.i * 0.43, m.n)), m.w, NL(t, 1.3 + m.i * 0.29, m.n + 40) * 1.6, N, m.n, H, BACK, 0.4, 1.2);
    bedOfFlame(p, t);
    sparks(p, t);
    for (const m of front) tongue(p, m, t, N);
    licks(p, t);
    puffs(p, t);
    light(p, t, level);
  }

  // Embers: a few bright points that leave the top of the grate, ride the draught with a slight wind to the
  // right, cool from near white through yellow and orange to red and go out. They are born through the two
  // thirds of the loop where the fire stands lowest, never in the frames where it flares, so the two rhythms
  // do not peak together; the births are taken in order of calmness but every third one is skipped, so they are
  // spread over those frames rather than bunched in the calmest few.
  const MOTES = 16;
  const motes = Array.from({ length: MOTES }, (_, j) => {
    const r = rng(SEED + 500, j);
    return {
      born: (calm[Math.floor((j * FRAMES) / MOTES)] + r.range(0.05, 0.95)) / FPS,
      life: r.range(0.9, 1.6),
      x: r.range(-34, 32),
      y: MOUTH - r.range(0, 2.5), // at the top of the grate or just above it, never in front of the cells
      vx: r.range(-5, 6),
      vy: -r.range(44, 60),
      wind: r.range(6, 12),
      s: r.chance(0.2) ? 2 : r.range(1.2, 1.8),
      a: r.range(0, 6.3), // the sway each one keeps: its phase, its frequency and how far it wanders
      w: r.range(2, 3.2),
      m: r.range(2, 3),
    };
  });

  function drawEmbers(p, t) {
    for (const q of motes) {
      const age = wrap(t - q.born, D);
      if (age >= q.life) continue;
      const [x, y] = drift(q.x, q.y, q.vx, q.vy, age, q.wind, -10, 1.5, 0.8);
      ember(p, x + q.m * (Math.sin(age * q.w + q.a) - Math.sin(q.a)), y + 1.5 * (Math.sin(age * q.w * 1.3 + q.a) - Math.sin(q.a)), 1 - age / q.life, q.s, EMB, age * 40 + q.a);
    }
  }

  return {
    drawFire,
    drawEmbers,
    // How high the fire stands at each frame of the loop, 0 … 1: the preview uses it for the light that spills
    // onto the iron and coal.
    surge: mean.map((v) => (v - low) / (high - low || 1)),
    // Each tongue's height at each frame, for the check that they do not move as one.
    tongues: front.map((m) => Array.from({ length: FRAMES }, (_, i) => height(m, i / FPS))),
  };
}
