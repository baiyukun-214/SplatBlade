// Puts the two layers onto their screenshots the way the engine will have to: straight alpha over the picture,
// the string lights in front of the smoke put back on top, and nothing else touched. Also draws the simple
// board the eight-grate check is played on and measures how much eight steams stack up. Used by the preview
// video and by the checks; nothing here touches the game.
import path from 'node:path';
import { createRequire } from 'node:module';
import { repoRoot } from './plumes-lib.mjs';
import { GRATE, LATTICE, LIGHTS } from './placement.mjs';

const require = createRequire(import.meta.url);
const sharp = require('sharp');

// A screenshot's crop, as RGB.
export async function loadShot(spec) {
  const { data, info } = await sharp(path.join(repoRoot, spec.source)).extract(spec.crop).removeAlpha().raw().toBuffer({ resolveWithObject: true });
  return { data, width: info.width, height: info.height };
}

// The frames of an atlas PNG, each w × h RGBA.
export async function readAtlas(file, [w, h], frames) {
  const { data, info } = await sharp(file).ensureAlpha().raw().toBuffer({ resolveWithObject: true });
  const cols = info.width / w;
  if (!Number.isInteger(cols) || info.height !== Math.ceil(frames / cols) * h) throw new Error(`${file} is ${info.width}×${info.height}, which does not hold ${frames} frames of ${w}×${h}`);
  return Array.from({ length: frames }, (_, i) => {
    const out = Buffer.alloc(w * h * 4), ox = (i % cols) * w, oy = Math.floor(i / cols) * h;
    for (let y = 0; y < h; y++) data.copy(out, y * w * 4, ((oy + y) * info.width + ox) * 4, ((oy + y) * info.width + ox + w) * 4);
    return out;
  });
}

// A frame over the picture at (left, top), nearest-neighbour at an integer scale: ordinary alpha.
export function blend(shot, frame, fw, fh, left, top, scale = 1) {
  const { width: W, height: H, data } = shot;
  for (let y = 0; y < fh * scale; y++) {
    const sy = top + y;
    if (sy < 0 || sy >= H) continue;
    for (let x = 0; x < fw * scale; x++) {
      const sx = left + x;
      if (sx < 0 || sx >= W) continue;
      const s = (Math.floor(y / scale) * fw + Math.floor(x / scale)) * 4, a = frame[s + 3] / 255;
      if (!a) continue;
      const o = (sy * W + sx) * 3;
      data[o] = Math.round(frame[s] * a + data[o] * (1 - a));
      data[o + 1] = Math.round(frame[s + 1] * a + data[o + 1] * (1 - a));
      data[o + 2] = Math.round(frame[s + 2] * a + data[o + 2] * (1 - a));
    }
  }
}

// Whether a pixel of the original is a light in front of the smoke: a string-light bulb or a forge spark.
export function isLight(data, i) {
  const r = data[i], g = data[i + 1], b = data[i + 2];
  return r >= LIGHTS.minRed && r - b >= LIGHTS.warm && 0.299 * r + 0.587 * g + 0.114 * b >= LIGHTS.minLuma;
}

// Put those lights back, pixel for pixel, inside a rectangle of the crop.
export function keepLights(shot, original, rect) {
  const { width: W } = shot;
  const x0 = Math.max(0, rect.left), y0 = Math.max(0, rect.top), x1 = Math.min(shot.width, rect.left + rect.width), y1 = Math.min(shot.height, rect.top + rect.height);
  let kept = 0;
  for (let y = y0; y < y1; y++)
    for (let x = x0; x < x1; x++) {
      const i = (y * W + x) * 3;
      if (isLight(original.data, i)) {
        original.data.copy(shot.data, i, i, i + 3);
        kept++;
      }
    }
  return kept;
}

// A point of the arena in grid units, as it falls on the crop: whole numbers are cell centres, as in
// grid_to_world(), so (6, 2) is the demo grate's own centre.
export function gridPoint(gx, gz) {
  const { x: ax, y: ay } = LATTICE.origin, [xx, xy] = LATTICE.xStep, [zx, zy] = LATTICE.zStep;
  return [ax + (gx - 6) * xx + (gz - 2) * zx, ay + (gx - 6) * xy + (gz - 2) * zy];
}

// The simple board: every cell of the arena as a flat parallelogram with an outline, the eight grates marked
// with their slits, on a plain background with room above and beside the cells for the steam. Returns the
// picture (RGB) and its origin in crop coordinates.
export function board(bg) {
  let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
  for (let gx = 0; gx <= LATTICE.cols; gx++)
    for (let gz = 0; gz <= LATTICE.rows; gz++) {
      const [cx, cy] = gridPoint(gx - 0.5, gz - 0.5); // the cells' corners: half a step out from the centres at whole numbers
      x0 = Math.min(x0, cx); x1 = Math.max(x1, cx); y0 = Math.min(y0, cy); y1 = Math.max(y1, cy);
    }
  const side = 36, head = 54, foot = 10, left = Math.floor(x0) - side, top = Math.floor(y0) - head;
  const width = Math.ceil(x1) + side - left, height = Math.ceil(y1) + foot - top;
  const data = Buffer.alloc(width * height * 3);
  for (let i = 0; i < data.length; i += 3) data.set(bg, i);
  const put = (x, y, c) => {
    if (x < 0 || y < 0 || x >= width || y >= height) return;
    data.set(c, (y * width + x) * 3);
  };
  // corner of the parallelogram a, edges a→b and a→d, point p: solve p − a = s·(b − a) + t·(d − a)
  const inside = (x, y, ax, ay, bx, by, dx, dy) => {
    const ex = bx - ax, ey = by - ay, fx = dx - ax, fy = dy - ay, den = ex * fy - ey * fx;
    const s = ((x - ax) * fy - (y - ay) * fx) / den, t = (ex * (y - ay) - ey * (x - ax)) / den;
    return [s, t];
  };
  const FLOOR = [34, 38, 50], LINE = [16, 18, 26], LAVA = [30, 68, 76], SLIT = [128, 216, 222], EDGE = [70, 78, 96];
  for (let gx = 0; gx < LATTICE.cols; gx++)
    for (let gz = 0; gz < LATTICE.rows; gz++) {
      const [ax, ay] = gridPoint(gx - 0.5, gz - 0.5), [bx, by] = gridPoint(gx + 0.5, gz - 0.5), [cx, cy] = gridPoint(gx + 0.5, gz + 0.5), [dx, dy] = gridPoint(gx - 0.5, gz + 0.5);
      const lava = LATTICE.lava.some(([x, z]) => x === gx && z === gz);
      const minX = Math.floor(Math.min(ax, bx, cx, dx)) - 1, maxX = Math.ceil(Math.max(ax, bx, cx, dx)) + 1;
      const minY = Math.floor(Math.min(ay, by, cy, dy)) - 1, maxY = Math.ceil(Math.max(ay, by, cy, dy)) + 1;
      for (let y = minY; y <= maxY; y++)
        for (let x = minX; x <= maxX; x++) {
          const [s, t] = inside(x + 0.5, y + 0.5, ax, ay, bx, by, dx, dy);
          if (s < 0 || s > 1 || t < 0 || t > 1) continue;
          let c = lava ? LAVA : FLOOR;
          if (s < 0.035 || s > 0.965 || t < 0.035 || t > 0.965) c = lava ? SLIT : LINE; // the cell's edge
          else if (lava && Math.abs(((t * 7) % 1) - 0.5) < 0.2) c = SLIT; // seven bars leave six bright slits along z
          else if (!lava && (s < 0.09 || t < 0.09)) c = EDGE; // the lit far edges of an ordinary cell
          put(x - left, y - top, c);
        }
    }
  return { data, width, height, left, top };
}

// Where each of the eight grates' steam goes on the board: [frame x, frame y] of the frame's top-left.
export function lavaFramesOn(picture, anchorInFrame) {
  return LATTICE.lava.map(([gx, gz]) => {
    const [cx, cy] = gridPoint(gx, gz);
    return [Math.round(cx) - anchorInFrame[0] - picture.left, Math.round(cy) - anchorInFrame[1] - picture.top];
  });
}

// How much several steams stack: for every pixel of the picture, 1 − Π(1 − αᵢ) over the copies drawn on it.
export function coverage(frames, fw, fh, at, picture) {
  const { width, height } = picture, alpha = new Float32Array(width * height);
  for (const [index, left, top] of at) {
    const f = frames[index];
    for (let y = 0; y < fh; y++)
      for (let x = 0; x < fw; x++) {
        const a = f[(y * fw + x) * 4 + 3] / 255;
        if (!a) continue;
        const sx = left + x, sy = top + y;
        if (sx < 0 || sy < 0 || sx >= width || sy >= height) continue;
        alpha[sy * width + sx] = 1 - (1 - alpha[sy * width + sx]) * (1 - a);
      }
  }
  let peak = 0, solid = 0, dense = 0, touched = 0;
  for (const a of alpha) {
    if (a > 0.02) touched++;
    if (a > 0.95) solid++;
    if (a > 0.75) dense++;
    peak = Math.max(peak, a);
  }
  return { peak, solid, dense, touched, pixels: width * height };
}
