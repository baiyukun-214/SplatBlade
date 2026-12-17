// Puts the two hearth layers onto the cropped screenshot, the way the engine will have to: the original orange
// panel is dimmed, the fire shows only where that panel is seen between the bars, the coal and the bricks, and
// the embers drift in front of everything above the opening. A little of the fire's light spills onto the iron
// and the ore next to the opening. Used for the preview video and by the checks; nothing here touches the game.
import { createRequire } from 'node:module';
import { EMBERS, FIRE } from './hearth-fx.mjs';
import { ANCHOR, CROP, OPENING, PANEL } from './placement.mjs';

const require = createRequire(import.meta.url);
const sharp = require('sharp');

// The screenshot's dialogue frame, as RGBA.
export async function loadShot(file) {
  const { data, info } = await sharp(file).extract(CROP).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  return { data, width: info.width, height: info.height };
}

const luminance = (r, g, b) => 0.299 * r + 0.587 * g + 0.114 * b;

// Where the opening is seen: the panel's own hue inside the opening's box, plus the panel in shadow, found by
// flooding from the bright panel into the warm pixels beside it (the ore and the iron are not warm in that
// way, so the flood stops at them). Also how much firelight reaches the pixels in front of the opening: full
// next to it, gone 11 px away, and only on surfaces that are dark.
export function hearthMask(shot) {
  const { width: W, height: H, data } = shot;
  const at = (x, y) => (y * W + x) * 4;
  const bright = (x, y) => {
    const k = at(x, y), r = data[k], g = data[k + 1], b = data[k + 2];
    if (r < 60 || luminance(r, g, b) < PANEL.luminance) return false;
    const gr = g / r, br = b / r;
    return gr >= PANEL.hue[0][0] && gr <= PANEL.hue[0][1] && br >= PANEL.hue[1][0] && br <= PANEL.hue[1][1];
  };
  const warm = (x, y) => {
    const k = at(x, y), r = data[k], g = data[k + 1], b = data[k + 2];
    if (r < 45 || luminance(r, g, b) < PANEL.shadow) return false;
    const gr = g / r, br = b / r;
    return gr >= PANEL.shadowHue[0][0] && gr <= PANEL.shadowHue[0][1] && br >= PANEL.shadowHue[1][0] && br <= PANEL.shadowHue[1][1];
  };
  const left = OPENING.left, top = OPENING.top, right = left + OPENING.width - 1, bottom = top + OPENING.height - 1;
  const panel = new Uint8Array(W * H), queue = [];
  for (let y = top; y <= bottom; y++)
    for (let x = left; x <= right; x++) if (bright(x, y)) (panel[y * W + x] = 1), queue.push(x, y);
  for (let head = 0; head < queue.length; head += 2) {
    const x = queue[head], y = queue[head + 1];
    for (const [nx, ny] of [[x - 1, y], [x + 1, y], [x, y - 1], [x, y + 1]]) {
      if (nx < left || nx > right || ny < top || ny > bottom || panel[ny * W + nx] || !warm(nx, ny)) continue;
      panel[ny * W + nx] = 1;
      queue.push(nx, ny);
    }
  }
  // Specks of the panel's hue on brick or ore, and pinholes in the panel, would flicker: keep only what its
  // neighbours agree with.
  const count = (x, y) => {
    let n = 0;
    for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) if (dx || dy) n += panel[(y + dy) * W + x + dx];
    return n;
  };
  const cleaned = Uint8Array.from(panel);
  for (let y = top + 1; y < bottom; y++)
    for (let x = left + 1; x < right; x++) {
      const n = count(x, y);
      if (panel[y * W + x] && n < 3) cleaned[y * W + x] = 0;
      else if (!panel[y * W + x] && n >= 7) cleaned[y * W + x] = 1;
    }
  // Distance to the opening, by dilation rings, for the light that spills onto what is in front of it.
  const R = 11;
  const reach = new Uint8Array(W * H); // 0: out of reach or opening itself; 1 … R: ring number
  let ring = Uint8Array.from(cleaned);
  for (let k = 1; k <= R; k++) {
    const next = new Uint8Array(W * H);
    for (let y = top - R; y < bottom + R; y++)
      for (let x = left - R; x < right + R; x++) {
        const i = y * W + x;
        if (ring[i] || ring[i - 1] || ring[i + 1] || ring[i - W] || ring[i + W]) next[i] = 1;
      }
    ring = next;
    for (let i = 0; i < next.length; i++) if (next[i] && !reach[i]) reach[i] = k;
  }
  const spill = new Float32Array(W * H), edge = new Float32Array(W * H);
  for (let y = top - R; y < bottom + R; y++)
    for (let x = left - R; x < right + R; x++) {
      const i = y * W + x;
      if (cleaned[i] || !reach[i]) continue;
      const k = i * 4, r = data[k], g = data[k + 1], b = data[k + 2], lum = luminance(r, g, b);
      const f = 1 - reach[i] / (R + 1);
      spill[i] = Math.max(0, 1 - lum / 200) * f * f;
      // The warm pixels right at the opening's edge are the panel's light on the iron. They are dimmed with it,
      // fully in the first pixel out and by half in the second, and the spill brings the glow back.
      if (reach[i] <= 2 && r >= 100 && r - b >= 80 && g >= 0.35 * r && g <= 0.85 * r) edge[i] = reach[i] === 1 ? 1 : 0.55;
    }
  return { panel: cleaned, spill, edge, panelPixels: cleaned.reduce((s, v) => s + v, 0) };
}

// The frames of one layer, cut out of its atlas.
export async function readAtlas(file, [fw, fh], frames) {
  const { data, info } = await sharp(file).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  const out = [];
  for (let i = 0; i < frames; i++) {
    const ox = (i % 6) * fw, oy = Math.floor(i / 6) * fh, cell = Buffer.alloc(fw * fh * 4);
    for (let y = 0; y < fh; y++) data.copy(cell, y * fw * 4, ((oy + y) * info.width + ox) * 4, ((oy + y) * info.width + ox + fw) * 4);
    out.push(cell);
  }
  return out;
}

// One composited frame, in three steps that can each be left out (the checks compare the steps with each
// other): the panel is dimmed and the fire drawn over it; the light of the fire falls on the iron and the ore
// next to the opening; the embers go in front of everything. The panel keeps its own shading (the cross bar's
// shadow across the lower window) as a multiplier on the fire, so the fire sits in the scene rather than on it.
export function compositeFrame(shot, mask, fire, embers, heat, steps = {}) {
  const { fire: withFire = true, light: withLight = true, embers: withEmbers = true } = steps;
  const { width: W, height: H, data: orig } = shot;
  const out = Buffer.from(orig);
  const fw = FIRE.w, fh = fire.length / (fw * 4), ew = EMBERS.w, eh = embers.length / (ew * 4);
  const over = (o, r, g, b, a) => {
    out[o] = r * a + out[o] * (1 - a);
    out[o + 1] = g * a + out[o + 1] * (1 - a);
    out[o + 2] = b * a + out[o + 2] * (1 - a);
  };
  if (withFire)
    for (let y = 0; y < fh; y++)
      for (let x = 0; x < fw; x++) {
        const sx = ANCHOR.x - fw / 2 + x, sy = ANCHOR.y - fh + y, i = sy * W + sx;
        if (!mask.panel[i]) continue;
        const o = i * 4, f = (y * fw + x) * 4;
        const lum = luminance(orig[o], orig[o + 1], orig[o + 2]);
        const shade = Math.min(1, Math.max(0.55, lum / 190));
        // the original orange surface, pressed down to a dark ember
        out[o] = orig[o] * 0.2;
        out[o + 1] = orig[o + 1] * 0.13;
        out[o + 2] = orig[o + 2] * 0.12;
        const a = fire[f + 3] / 255;
        if (a) over(o, fire[f] * shade, fire[f + 1] * shade, fire[f + 2] * shade, a);
      }
  if (withLight)
    for (let i = 0; i < W * H; i++) {
      const o = i * 4, e = mask.edge[i];
      if (e) {
        out[o] *= 1 - 0.6 * e;
        out[o + 1] *= 1 - 0.6 * e;
        out[o + 2] *= 1 - 0.6 * e;
      }
      const w = mask.spill[i];
      if (w) over(o, 255, 150, 60, Math.min(0.2, w * (0.03 + 0.11 * heat)));
    }
  if (withEmbers)
    for (let y = 0; y < eh; y++)
      for (let x = 0; x < ew; x++) {
        const f = (y * ew + x) * 4;
        if (embers[f + 3]) over(((ANCHOR.y - eh + y) * W + ANCHOR.x - ew / 2 + x) * 4, embers[f], embers[f + 1], embers[f + 2], embers[f + 3] / 255);
      }
  return out;
}
