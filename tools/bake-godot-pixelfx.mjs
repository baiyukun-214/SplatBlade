// Bake contact-first, one-shot animations from the same PixelFX painter used by the web game.
// Run from any directory with Node 22+ and the project's dev dependencies installed.
import { mkdir } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import sharp from 'sharp';
import { TAU, Rng, clearFrame, composite, createFrame, createFx, painterFor, ramp, sparkle } from '../src/vendor/pixelfx/core/index.js';
import * as swordSlash from '../src/vendor/pixelfx/fx/melee/sword-slash.js';
import { crackle, stroke, zigzag } from '../src/vendor/pixelfx/fx/lightning/_lib.js';
import { brokenRing, spikes, star } from '../src/vendor/pixelfx/fx/impacts/_lib.js';
import { ember } from '../src/vendor/pixelfx/fx/fire/_lib.js';

const directory = new URL('../splatblade_godot/assets/vfx/', import.meta.url);
const size = 128;
const silver = ['#435077', '#698aab', '#a3bfca', '#d5d6b5', '#fff1bb', '#fff8df', '#ffffff'];
const gold = ['#733148', '#b44936', '#eb6a24', '#ffae38', '#ffda57', '#fff4a6', '#fffdec'];
const amber = ramp(['#fffccb', '#ffda63', '#fb912e', '#ad4835']);
const hitColors = ramp(['#bf563c', '#ff9b39', '#ffe17a', '#ffffe5']);
const blue = ramp(['#122147', '#20428a', '#375ec8', '#4a9bff', '#64c9ff', '#a8ebff', '#e0faff', '#ffffff']);
const jade = ramp(['#217371', '#30b89b', '#6be6ad', '#c1ffce', '#fff39d']);
const ringSegments = Array.from({ length: 8 }, (_, i) => ({ a: i * TAU / 8, gap: 0.32, dr: 0.04 }));

function slashLayer(palette, x, y, radius, angle, flip, seed) {
  const sparks = [palette[6], palette[5], palette[3], palette[1]];
  return createFx(swordSlash, { palette, sparks, x, y, radius, angle, flip, seed, light: 0.18 });
}

// Draw deterministic, hot-centred fragments travelling away from a contact point.
function fragments(seed, count, reach) {
  const rng = new Rng(seed);
  return Array.from({ length: count }, (_, i) => {
    const angle = (i + rng.range(-0.35, 0.35)) * TAU / count;
    const distance = reach * rng.range(0.55, 1);
    return { dx: Math.cos(angle) * distance, dy: Math.sin(angle) * distance, size: rng.range(1.2, 2.6) };
  });
}

function drawFragments(p, x, y, shards, progress, colors) {
  const travel = 1 - (1 - progress) ** 2;
  for (const shard of shards) {
    const px = x + shard.dx * travel;
    const py = y + shard.dy * travel + 6 * progress ** 2;
    const trail = 0.16 * (1 - progress);
    p.line(px - shard.dx * trail, py - shard.dy * trail, px, py, colors[2], 1 - progress);
    ember(p, px, py, 1 - progress, shard.size, colors, shard.dx);
  }
}

function basicSlash() {
  const cut = slashLayer(silver, 80, 84, 52, -0.95, false, 11);
  return (frame, i) => {
    cut.update(i === 0 ? 0.051 : 0.054);
    cut.draw(frame);
  };
}

function shatterSlash() {
  const forehand = slashLayer(gold, 58, 91, 49, -0.28, false, 31);
  const backhand = slashLayer(gold, 98, 78, 50, -0.89, true, 47);
  const teeth = spikes(new Rng(17), 10, -0.73, { len: [10, 17], w: [1.5, 3.1], fwd: 0.9 });
  const debris = fragments(55, 19, 56);
  return (frame, i, t) => {
    forehand.update(i === 0 ? 0.055 : 0.054);
    forehand.draw(frame);
    if (i >= 2) {
      backhand.update(i === 2 ? 0.045 : 0.059);
      backhand.draw(frame);
    }
    const p = painterFor(frame);
    p.lightK = 0.25;
    const burst = Math.max(0, 1 - Math.abs(i - 2) / 3.1);
    if (burst > 0) star(p, 64, 64, teeth, 0.3 + burst * 0.9, burst, hitColors);
    drawFragments(p, 64, 64, debris, 0.1 + t * 0.89, amber);
  };
}

function azureThunder() {
  const rng = new Rng(602);
  const trunk = zigzag(rng, 77, 7, 64, 100, 0.24, 0.85);
  const groundArcs = [[10, 95], [119, 101], [34, 114], [94, 87]].map(([x, y]) =>
    zigzag(rng, 64, 100, x, y, 0.18, 0.45));
  const flash = [1, 0.68, 0.27, 0.94, 0.55, 0.34, 0.16, 0.06, 0];
  return (frame, i, t) => {
    const p = painterFor(frame);
    p.lightK = 0.24;
    brokenRing(p, 64, 100, 13 + 37 * t, 3.2 * (1 - t), ringSegments, 0.35 + t, blue[4], blue[6], 1 - t, 0.24);
    for (const arc of groundArcs) crackle(p, arc, Math.max(0.12, 1 - t), blue, 0.25, 1 - t * 0.85);
    stroke(p, trunk, flash[i], blue, i === 0 || i === 3 ? 1.8 : 1.2, { core: flash[i] > 0.8 ? 1.4 : 0, a: 1 - t * 0.68 });
    sparkle(p, 64, 98, 2 + 11 * (1 - t) * flash[i], blue[7], blue[4], 0.5);
  };
}

function starlightHeal() {
  const rng = new Rng(89);
  const motes = Array.from({ length: 21 }, () => ({
    phase: rng.next() * TAU, radius: rng.range(12, 44), lift: rng.range(18, 84), arm: rng.range(1.5, 4.6),
  }));
  return (frame, i, t) => {
    const p = painterFor(frame);
    p.lightK = 0.30;
    const radius = 39 + 13 * Math.sin(Math.PI * t * 0.7);
    const turn = t * 1.1;
    const segments = ringSegments.map(s => ({ ...s, a: s.a + turn }));
    const strength = 1 - Math.max(0, t - 0.55) * 1.95;
    brokenRing(p, 64, 100, radius, 3, segments, 0.22 + t, jade[1], jade[3], strength, 0.28);
    brokenRing(p, 64, 100, radius - 6, 1.6, segments, t, jade[0], jade[2], strength, 0.28);
    // Project a rotating six-point seal into the same ellipse as the ring.
    const sigil = Array.from({ length: 6 }, (_, j) => {
      const a = turn + j * TAU / 6;
      return [64 + Math.cos(a) * (radius - 8), 100 + Math.sin(a) * (radius - 8) * 0.28];
    });
    for (let j = 0; j < sigil.length; j++) {
      p.line(...sigil[j], ...sigil[(j + 2) % 6], jade[2], strength);
      sparkle(p, ...sigil[j], 2.6 * strength, jade[4], jade[2], 0.25);
    }
    for (const [j, mote] of motes.entries()) {
      const a = mote.phase + t * 1.5;
      const x = 64 + Math.cos(a) * mote.radius * (1 - t * 0.26);
      const y = 98 + Math.sin(a) * 8 - (0.18 + 0.82 * t) * mote.lift;
      const arm = mote.arm * (0.65 + 0.35 * Math.cos(a + i * 0.5)) * (1 - t * 0.45);
      sparkle(p, x, y, arm, j % 3 ? jade[3] : jade[4], jade[1], 0.25);
    }
    // The guiding star rises out of the seal while the smaller motes spiral up around it.
    const x = 64 + 8 * Math.sin(turn * 3);
    const y = 80 - t * 58;
    const arm = 9 - 6 * t;
    p.poly([[x, y - arm], [x + arm * 0.36, y], [x, y + arm], [x - arm * 0.36, y]], jade[1]);
    sparkle(p, x, y, arm, jade[4], jade[2], 0.6);
  };
}

function hitImpact() {
  const teeth = spikes(new Rng(36), 12, -0.80, { len: [13, 25], w: [2.5, 4], jag: 0.54, fwd: 0.95 });
  const debris = fragments(72, 13, 54);
  return (frame, i, t) => {
    const p = painterFor(frame);
    p.lightK = 0.26;
    if (i < 4) star(p, 64, 64, teeth, 1 + t * 0.4, 1 - t * 1.7, hitColors, 1, 4.6);
    brokenRing(p, 64, 64, 8 + t * 34, 2.6 * (1 - t), ringSegments, 0.35 + t, amber[2], amber[1], 1 - t, 0.87);
    drawFragments(p, 64, 64, debris, 0.11 + 0.88 * t, amber);
  };
}

async function bake(name, count, makeDraw) {
  const frame = createFrame(size, size);
  const draw = makeDraw();
  const width = size * count;
  const atlas = Buffer.alloc(width * size * 4);
  const rgba = Buffer.alloc(size * size * 4);
  for (let i = 0; i < count; i++) {
    clearFrame(frame);
    draw(frame, i, i / (count - 1));
    composite(frame, rgba);
    let visible = 0;
    const fade = [0.26, 0.58, 0.88][count - 1 - i] ?? 1;
    for (let y = 0; y < size; y++) {
      for (let x = 0; x < size; x++) {
        const k = (y * size + x) * 4;
        // Fade outgoing sparks before the cell edge and discard sub-visible glow.
        const edge = Math.min(1, x / 5, y / 5, (size - 1 - x) / 5, (size - 1 - y) / 5);
        const alpha = Math.round(rgba[k + 3] * edge * fade);
        if (alpha < 12) rgba.fill(0, k, k + 4);
        else { rgba[k + 3] = alpha; visible++; }
      }
      rgba.copy(atlas, (y * width + i * size) * 4, y * size * 4, (y + 1) * size * 4);
    }
    if (!visible) throw new Error(name + ' has an empty frame at ' + i);
  }
  const path = fileURLToPath(new URL('vfx_' + name + '.png', directory));
  const info = await sharp(atlas, {raw: {width, height: size, channels: 4}}).png().toFile(path);
  console.log(name, count + ' × 128×128,', info.size + ' bytes');
}

await mkdir(directory, { recursive: true });
await bake('basic_slash', 8, basicSlash);
await bake('shatter_slash', 10, shatterSlash);
await bake('azure_thunder', 9, azureThunder);
await bake('starlight_heal', 10, starlightHeal);
await bake('hit_impact', 7, hitImpact);
