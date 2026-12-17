// Cuts the preview sheet from the exported GLBs: the cart from the front and from behind at an angle in both of
// its states, with the seal and the shift tag the game hangs on it drawn as stand-ins, and close-ups of what the
// task asks to look at (the wheels on the rails, the ore in the tub, the cover and its hinges, the socket the tag's
// post stands in); the other three props from the front, from behind at an angle and close up; each of them under a
// cold night sky and beside a warm fire; and all four together at the size they have on the phone, in the framing of
// the arrival screenshot, with enlargements. Every picture is rendered from the GLB files themselves by the third
// batch's renderer; the sheet says so on every panel.
// Usage: node tools/red-iron-yard-props/compose-sheet.mjs [--props <dir>] [--out <file>]
// Reads artifacts/red-iron-yard-props/ by default and writes docs/visuals/red-iron-yard-props.png.
// verify-props.mjs imports composeSheet to cut the sheet again and compare.
import { createHash } from 'node:crypto';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';
import { fail, isFile, previewSheet, propsOut, repoRoot, requireNode22, resolvePropsDir, resolvePropsFile, visualsDir, writeFileSafe } from './lib.mjs';
import { loadPropLinear, moved, Renderer, toSrgb, box, cylinder } from './preview.mjs';
import { hangingStandIns } from './hangings.mjs';

const require = createRequire(import.meta.url);
const sharp = require('sharp');

const USAGE = `usage: node tools/red-iron-yard-props/compose-sheet.mjs [--props <dir>] [--out <file>]
  --props <dir>   where build-props.mjs wrote the GLBs; default artifacts/red-iron-yard-props/
  --out <file>    the sheet to write; default docs/visuals/red-iron-yard-props.png`;

export const LABEL = '离线模型预览 · 非游戏截图';
// The explore camera of splatblade_godot/scripts/Hd2dCameraRig.gd (verify-props.mjs checks these against the file).
export const EXPLORE = { distance: 12.2, mobileMult: 0.8, zoomMin: 0.6, zoomMax: 1.45 };
const BG = '#0f1216', INK = '#ece4d4', DIM = '#a89c88', GOLD = '#ffd257', ALERT = '#ff9a62';
const FONT = path.join(repoRoot, 'splatblade_godot', 'assets', 'fonts', 'fusion_pixel_12px_mono.ttf');
function unit(v) {
  const l = Math.hypot(...v);
  return v.map((x) => x / l);
}
// A neutral three-light rig for judging shape and material.
const STUDIO = {
  lights: [
    { dir: unit([-0.55, 0.8, 0.55]), colour: [1.0, 0.96, 0.9], energy: 1.9, shadow: true },
    { dir: unit([0.7, 0.35, 0.6]), colour: [0.8, 0.88, 1.0], energy: 0.45 },
    { dir: unit([0.2, 0.45, -0.85]), colour: [0.9, 0.93, 1.0], energy: 0.6 },
  ],
  sky: [0.6, 0.64, 0.7],
  ground: [0.3, 0.26, 0.22],
  background: [0.035, 0.04, 0.05],
  floor: [0.27, 0.26, 0.245],
};
const NIGHT = { sky: [0.2, 0.25, 0.38], ground: [0.1, 0.11, 0.15], background: [0.02, 0.026, 0.05], floor: [0.26, 0.27, 0.31] };
// A cold night: moonlight from the front left and above, a second, dimmer light from the front right, nothing warm.
const MOON = { dir: unit([-0.35, 0.9, 0.45]), colour: [0.62, 0.72, 1.0], energy: 1.5, shadow: true }, LAMP = { dir: unit([0.6, 0.25, 0.75]), colour: [0.4, 0.47, 0.66], energy: 0.7 };
const COLD = { ...NIGHT, lights: [MOON, LAMP] };
// A fire to the left of the thing looked at: the forge's own colour and about its energy (2.85 in
// RedIronTownBuilder.gd; the third batch's sheet uses 3.0), with the moon still up.
const fire = (at, target) => ({ point: true, dir: at, target, fov: 150, colour: [1.0, 0.48, 0.16], energy: 3.0, attenuation: 0.12, shadow: true, shadowSize: 1024, radius: 0.02 });
export const SIDE = { fire: [-1.9, 1.15, 1.7], target: [0, 0.25, 0] };
const WARM = { ...NIGHT, lights: [fire(SIDE.fire, SIDE.target), { ...MOON, energy: 0.8, shadow: false }, { ...LAMP, energy: 0.5 }] };

// Where things stand in the town, as RedIronTownBuilder.gd has them; verify-props.mjs checks these against the
// script. The three new props have no place in the town yet: the sheet puts them round the forge, relative to it,
// only to show them at the phone's size.
export const TOWN = { forge: [-6.8, 0, -4.4], cart: [-6.05, 0, -1.36], lift: [4.38, 0, -3.98], anvil: [2.2, 0, 0.9], trough: [-2.3, 0, 0.9] };
export const SCENE = { coal: [3.6, 0, 1.2], ingots: [2.3, 0, 4.2], rack: [5.6, 0, -0.9], rackYaw: -30 }; // from the forge, off the tramway; suggested
// The phone panel repeats the framing of the arrival screenshot (a 904 × 420 tile of the contact sheet): the forge
// near the left edge, about 40 pixels to the metre.
export const TILE = { width: 904, height: 420, pxPerMetre: 40, fov: 40, pitch: 30, forgeAxisX: 168 };
export const CROP = { width: 148, height: 120, scale: 3 };
const W = 1920, GAP = 20, MARGIN = 20;

// ---- text, in the game's own pixel font at whole multiples of its 12 px
const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
async function text(str, size, colour) {
  return sharp({ text: { text: `<span foreground="${colour}">${esc(str)}</span>`, fontfile: FONT, font: 'Fusion Pixel 12px Monospaced zh_hans', dpi: (size * 72) / 12, rgba: true } })
    .png()
    .toBuffer({ resolveWithObject: true })
    .then(({ data, info }) => ({ input: data, width: info.width, height: info.height }));
}
// One line at (x, y). A leading '!' makes it a callout, in the alert colour; the '!' itself is not printed.
// `limit` is the right edge the line has to stay inside (the sheet's by default).
async function caption(line, x, y, size = 24, colour = null, limit = W) {
  const alert = line.startsWith('!');
  const t = await text(alert ? line.slice(1) : line, size, colour ?? (alert ? ALERT : INK));
  if (Math.round(x) + t.width > limit) fail('Caption does not fit before ' + limit + ':\n  ' + line);
  return { ...t, left: Math.round(x), top: Math.round(y) };
}
const frame = (x, y, w, h, colour = '#3a4048') => ({ input: Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}"><rect x="0.5" y="0.5" width="${w - 1}" height="${h - 1}" fill="none" stroke="${colour}" stroke-width="1"/></svg>`), left: x, top: y });

// ---- rendering helpers
async function view(primitives, { width, height, camera, fov = 30, ss = 3, rig = STUDIO, shadowSize = 1024 }) {
  const r = new Renderer({ width, height, ss, fov }).camera(camera);
  r.add(box(0, -0.5, 0, 60, 1, 60, rig.floor, { noShadow: true }), ...primitives);
  const image = r.render({ lights: rig.lights, sky: rig.sky, ground: rig.ground, background: rig.background, shadowSize });
  return { data: toSrgb(image), width, height, cover: image.cover };
}
const png = (img) => sharp(img.data, { raw: { width: img.width, height: img.height, channels: 3 } }).png().toBuffer();
// The rectangle a list of primitives covers in the frame of `probe` (a Renderer that only has the camera).
function screenBox(probe, primitives) {
  const b = { left: Infinity, top: Infinity, right: -Infinity, bottom: -Infinity };
  for (const prim of primitives)
    for (let i = 0; i < prim.pos.length; i += 3) {
      const s = probe.screen([prim.pos[i], prim.pos[i + 1], prim.pos[i + 2]]);
      if (!s) continue;
      (b.left = Math.min(b.left, s[0])), (b.top = Math.min(b.top, s[1])), (b.right = Math.max(b.right, s[0])), (b.bottom = Math.max(b.bottom, s[1]));
    }
  return b;
}
// Luma (0-255, Rec. 709 weights on the sRGB bytes) over the pixels a prop covers, by the cover map the renderer
// returns: its mean, its brightest pixel, and the levels a tenth and nine tenths of the pixels stay below.
function lumaOn(img, tag) {
  const values = [];
  for (let i = 0; i < img.cover.length; i++) {
    if (img.cover[i] !== tag) continue;
    const p = i * 3;
    values.push(0.2126 * img.data[p] + 0.7152 * img.data[p + 1] + 0.0722 * img.data[p + 2]);
  }
  if (!values.length) return { pixels: 0, mean: 0, max: 0, low: 0, high: 0 };
  values.sort((a, b) => a - b);
  const at = (q) => Math.round(values[Math.min(values.length - 1, Math.floor(q * values.length))]);
  return { pixels: values.length, mean: Math.round(values.reduce((s, v) => s + v, 0) / values.length), max: Math.round(values[values.length - 1]), low: at(0.1), high: at(0.9) };
}

// ---- stand-ins, all of them outside the GLBs
// A box turned about Y, for the pieces of the tramway that curve.
function turnedBox(centre, yaw, size, colour, extra = {}) {
  const c = Math.cos(yaw), s = Math.sin(yaw), b = box(0, 0, 0, ...size, colour, extra), pos = new Float32Array(b.pos), nor = new Float32Array(b.nor);
  for (let i = 0; i < pos.length; i += 3) {
    const x = b.pos[i], z = b.pos[i + 2], nx = b.nor[i], nz = b.nor[i + 2];
    (pos[i] = centre[0] + x * c + z * s), (pos[i + 1] = centre[1] + b.pos[i + 1]), (pos[i + 2] = centre[2] - x * s + z * c);
    (nor[i] = nx * c + nz * s), (nor[i + 2] = -nx * s + nz * c);
  }
  return { ...b, pos, nor };
}
// The tramway as RedIronTownBuilder.gd lays it: sleepers 0.15 × 0.032 × 1.07 with their tops at 0.033, a dark iron
// rail 0.064 wide from 0.0235 to 0.0725 on a bronze cap 0.046 wide up to 0.078, both 0.36 from the middle.
// Here as continuous bars along a polyline of points on the ground. A helper for the preview only.
function track(points, spacing = 0.411) {
  const iron = [0.075, 0.08, 0.095], bronze = [0.46, 0.29, 0.14], wood = [0.1, 0.085, 0.07], out = [], legs = [];
  for (let k = 0; k < points.length - 1; k++) {
    const a = points[k], d = [points[k + 1][0] - a[0], points[k + 1][2] - a[2]], length = Math.hypot(...d), start = legs.length ? legs[legs.length - 1].end : 0;
    const leg = { a, d, length, start, end: start + length, yaw: Math.atan2(d[1], d[0]), mid: [a[0] + d[0] / 2, a[2] + d[1] / 2] };
    legs.push(leg);
    for (const side of [-1, 1]) {
      const off = [-Math.sin(leg.yaw) * side * 0.36, Math.cos(leg.yaw) * side * 0.36];
      out.push(turnedBox([leg.mid[0] + off[0], 0.048, leg.mid[1] + off[1]], leg.yaw, [length + 0.02, 0.049, 0.064], iron), turnedBox([leg.mid[0] + off[0], 0.074, leg.mid[1] + off[1]], leg.yaw, [length + 0.02, 0.008, 0.046], bronze));
    }
  }
  for (let t = legs[0].length / 2; t < legs[legs.length - 1].end; t += spacing) {
    const leg = legs.find((l) => t <= l.end) ?? legs[legs.length - 1], u = (t - leg.start) / leg.length;
    out.push(turnedBox([leg.a[0] + leg.d[0] * u, 0.017, leg.a[2] + leg.d[1] * u], leg.yaw, [0.15, 0.032, 1.07], wood));
  }
  return out;
}
// Points along the cubic the tramway bends on in the script: away from `a` along the avenue, into the lift.
function bend(a, b, n) {
  return Array.from({ length: n + 1 }, (_, i) => {
    const t = i / n, c0 = (1 - t) ** 3, c1 = 3 * (1 - t) ** 2 * t, c2 = 3 * (1 - t) * t * t, c3 = t ** 3;
    return [c0 * a[0] + c1 * (a[0] + 0.88) + c2 * b[0] + c3 * b[0], 0, c0 * a[2] + c1 * a[2] + c2 * (b[2] + 0.88) + c3 * b[2]];
  });
}
const straightTrack = (x0, x1, z) => track([[x0, 0, z], [x1, 0, z]]);
// The forge as plain stand-ins after the third batch's sheet: plinth, body, stack, the hearth frame and its opening.
function forgeStandIns() {
  const [fx, , fz] = TOWN.forge, p = (x, y, z) => [fx + x, y, fz + z];
  const iron = [0.09, 0.095, 0.11], stone = [0.2, 0.2, 0.22], soot = [0.03, 0.03, 0.03], drawn = { noShadow: true };
  return [
    box(...p(0, 0.14, 0.4), 3.6, 0.28, 3.0, stone),
    cylinder(...p(0, 0.245, 0.05), 1.45, 1.75, iron),
    cylinder(...p(0, 1.9, 0.05), 1.38, 0.7, iron),
    cylinder(...p(0, 2.3, 0.05), 0.8, 2.35, stone),
    cylinder(...p(0, 4.3, 0.05), 0.6, 0.4, iron),
    box(...p(0, 1.5, 1.58), 2.04, 0.28, 0.56, stone, drawn),
    box(...p(-0.88, 0.78, 1.58), 0.32, 1.34, 0.56, stone, drawn),
    box(...p(0.88, 0.78, 1.58), 0.32, 1.34, 0.56, stone, drawn),
    box(...p(0, 0.8, 1.44), 1.52, 1.12, 0.24, soot, drawn),
    box(...p(0, 0.76, 1.48), 1.36, 0.92, 0.24, [1, 1, 1], { emissive: [2.6, 1.25, 0.32], noShadow: true }),
  ];
}
// The mine lift's frame at the end of the tramway: its two feet and posts and the beam over them.
function liftStandIns() {
  const [lx, , lz] = TOWN.lift, out = [], stone = [0.2, 0.2, 0.22], wood = [0.14, 0.11, 0.085], iron = [0.075, 0.08, 0.095];
  for (const side of [-1, 1]) {
    out.push(box(lx + side * 1.04, 0.25, lz + 0.28, 0.38, 0.5, 0.44, stone), box(lx + side * 1.04, 1.49, lz + 0.28, 0.25, 2.98, 0.32, wood));
  }
  out.push(box(lx, 2.67, lz + 0.12, 2.74, 0.25, 0.78, wood), box(lx, 1.34, lz - 0.86, 2.06, 2.68, 0.18, [0.06, 0.06, 0.07]));
  out.push(box(lx, 0.06, lz - 0.18, 2.44, 0.12, 1.72, iron));
  return out;
}
// A copy of primitives turned about Y, then moved: to stand a prop somewhere and facing some way.
function placed(primitives, origin, offset, yaw = 0, tag = 0) {
  const c = Math.cos(yaw), s = Math.sin(yaw);
  return primitives.map((prim) => {
    const pos = new Float32Array(prim.pos), nor = new Float32Array(prim.nor);
    for (let i = 0; i < pos.length; i += 3) {
      const x = prim.pos[i], z = prim.pos[i + 2], nx = prim.nor[i], nz = prim.nor[i + 2];
      (pos[i] = origin[0] + offset[0] + x * c + z * s), (pos[i + 1] = origin[1] + offset[1] + prim.pos[i + 1]), (pos[i + 2] = origin[2] + offset[2] - x * s + z * c);
      (nor[i] = nx * c + nz * s), (nor[i + 2] = -nx * s + nz * c);
    }
    return { ...prim, pos, nor, tag };
  });
}
const h = (deg) => (deg * Math.PI) / 180;
const sizeOf = (b) => ({ left: Math.round(b.left), top: Math.round(b.top), width: Math.round(b.right - b.left), height: Math.round(b.bottom - b.top) });
const r1 = (v) => Math.round(v * 10) / 10;
const r2 = (v) => Math.round(v * 100) / 100;

// Cuts the sheet from the GLBs in `propsDir` into `target`, and returns what the sheet is and what was measured
// on it.
export async function composeSheet(propsDir, target) {
  const load = async (file) => (await isFile(path.join(propsDir, file)) ? await loadPropLinear(path.join(propsDir, file)) : null);
  const cart = await load('ore_cart.glb'), coal = await load('coal_pile.glb'), ingots = await load('iron_ingots.glb'), rack = await load('forge_tool_rack.glb');
  for (const [name, prop] of [['ore_cart.glb', cart], ['coal_pile.glb', coal], ['iron_ingots.glb', ingots], ['forge_tool_rack.glb', rack]]) if (!prop) fail(name + ' was not found in ' + propsDir + ': build the props first.');
  if (!(await isFile(FONT))) fail('The pixel font the game uses was not found: ' + FONT);
  console.error('note: a "Fontconfig error: Cannot load default config file" line from libvips is harmless here; the captions use ' + path.relative(repoRoot, FONT));

  const body = cart.part('CartBody'), ore = cart.part('OreLoad'), cover = cart.part('DeckCover');
  const sealed = [...body, ...ore], cleared = [...body, ...cover];
  const seal = hangingStandIns('seal'), tag = hangingStandIns('tag'), post = hangingStandIns('post');
  const railsUnder = straightTrack(-2.2, 2.2, 0);

  const placedImages = []; // { input, left, top }
  const layers = []; // text and frames
  let y = MARGIN;
  const place = async (img, left, top, { crop = null, scale = 1 } = {}) => {
    let data = img.data, width = img.width, height = img.height;
    if (crop) {
      const out = Buffer.alloc(crop.width * crop.height * 3);
      for (let yy = 0; yy < crop.height; yy++) data.copy(out, yy * crop.width * 3, ((crop.top + yy) * img.width + crop.left) * 3, ((crop.top + yy) * img.width + crop.left + crop.width) * 3);
      (data = out), (width = crop.width), (height = crop.height);
    }
    const input = scale === 1 ? await png({ data, width, height }) : await sharp(data, { raw: { width, height, channels: 3 } }).resize(width * scale, height * scale, { kernel: 'nearest' }).png().toBuffer();
    placedImages.push({ input, left, top });
    return { left, top, width: width * scale, height: height * scale };
  };
  async function row(title, panels, { width: pw, height: ph, gap = GAP }) {
    if (title) {
      layers.push(await caption(title, MARGIN, y));
      y += 34;
    }
    let x = MARGIN;
    const bottoms = [];
    for (const panel of panels) {
      const w = panel.width ?? pw, image = await panel.render({ width: w, height: ph }), pos = await place(image, x, y);
      layers.push(frame(x, y, pos.width, pos.height));
      let ty = y + pos.height + 6;
      // a note is a line, or { line, size, colour } in the smaller size where the panel is narrow
      for (const note of typeof panel.notes === 'function' ? panel.notes(image) : panel.notes) {
        const spec = typeof note === 'string' ? { line: note } : note;
        layers.push(await caption(spec.line, x, ty, spec.size ?? 24, spec.colour, x + pos.width));
        ty += spec.size ? spec.size + 12 : 30;
      }
      bottoms.push(ty);
      x += pos.width + gap;
    }
    if (x - gap + MARGIN > W) fail('A row of panels no longer fits in a sheet of width ' + W + ' (ends at ' + (x - gap) + ').');
    y = Math.max(...bottoms) + 26;
  }

  layers.push(await caption('红铁镇广场与锻炉作业区道具 · ' + LABEL, MARGIN, y, 36, GOLD));
  y += 50;
  layers.push(await caption('ore_cart.glb 矿石运输车　·　coal_pile.glb 煤炭堆　·　iron_ingots.glb 铁锭堆　·　forge_tool_rack.glb 锻造工具架　·　全部为导出的 GLB 经离线软件渲染，灯光为示意', MARGIN, y, 24, DIM));
  y += 26;
  layers.push(await caption('封印、归班牌、灯笼柱、轨道、锻炉与矿井架是按游戏脚本尺寸画的替身方块，只为对照，不在任何 GLB 里；三件新道具在广场上的位置是示意，接入时另定。', MARGIN, y, 24, DIM));
  y += 44;

  const PW = 455, PH = 340, cartCam = { target: [0, 0.5, 0], yaw: 0, pitch: 12, distance: 3.5 };
  await row('矿石运输车 ore_cart.glb　两种车况：OreLoad 与 DeckCover 是各自独立的节点，同一时间只显示一个', [
    { render: (s) => view([...railsUnder, ...sealed, ...seal], { ...s, camera: cartCam }), notes: ['!清井前：正面，矿石 + 游戏封印（替身）', '斗口 1.50 × 0.83 m，三层错缝板'] },
    { render: (s) => view([...railsUnder, ...cleared, ...tag, ...post], { ...s, camera: cartCam }), notes: ['!清井后：正面，木盖板 + 归班牌（替身）', '盖板给牌子立柱留缺口，立柱落在铁托座'] },
    { render: (s) => view([...railsUnder, ...sealed], { ...s, camera: { target: [0, 0.5, 0], yaw: -132, pitch: 38, distance: 3.5 } }), notes: ['!清井前：斜后方（左后上方）', '矿石在斗内落位，不穿斗壁'] },
    { render: (s) => view([...railsUnder, ...cleared], { ...s, camera: { target: [0, 0.5, 0], yaw: 138, pitch: 38, distance: 3.5 } }), notes: ['!清井后：斜后方（右后上方）', '盖板搭在沿口木上，后侧两副铰链'] },
  ], { width: PW, height: PH });

  await row('近景', [
    { render: (s) => view([...straightTrack(-1.2, 1.2, 0), ...body], { ...s, camera: { target: [0.45, 0.19, 0.3], yaw: 28, pitch: 12, distance: 0.9 } }), notes: ['!轮对与轨面 3 倍（轨道为预览辅助）', '踏面落在轨顶 0.078，轮缘不碰钢轨枕木'] },
    { render: (s) => view(sealed, { ...s, camera: { target: [0, 0.8, 0], yaw: 18, pitch: 52, distance: 1.5 } }), notes: ['!斗内与矿石 2 倍（俯视）', '真实内腔：斗底、壁板内侧、接缝后的木条'] },
    { render: (s) => view(cleared, { ...s, camera: { target: [-0.38, 0.9, -0.36], yaw: -150, pitch: 44, distance: 0.8 } }), notes: ['!盖板与铰链 2.8 倍（左后上方）', '板缝、压条、钉头；铰链贴在后沿口木背面'] },
    { render: (s) => view([...cleared, ...post], { ...s, camera: { target: [0.5, 0.84, 0.34], yaw: 34, pitch: 24, distance: 0.95 } }), notes: ['!立柱托座与盖板缺口 2.5 倍', '立柱下端在托座里，盖板在立柱处留缺口'] },
  ], { width: PW, height: PH });

  const others = [
    ['煤炭堆 coal_pile.glb', coal, '低矮偏心，几块大断面带出轮廓，边缘有碎煤和落尘', { target: [0, 0.2, 0], yaw: 0, pitch: 16, distance: 2.0 }, { target: [0, 0.2, 0], yaw: -130, pitch: 44, distance: 2.0 }, { target: [0.1, 0.2, 0.1], yaw: 24, pitch: 30, distance: 0.85 }, '断面与碎煤 2.3 倍：断面内凹，亮边是断口'],
    ['铁锭堆 iron_ingots.glb', ingots, '三层错缝垒放，窄底铸锭带拔模斜度', { target: [0, 0.17, 0], yaw: 0, pitch: 18, distance: 1.5 }, { target: [0, 0.17, 0], yaw: -130, pitch: 46, distance: 1.5 }, { target: [0.05, 0.2, 0.1], yaw: 30, pitch: 32, distance: 0.62 }, '短边与锭身 2.4 倍：磨亮的短边对着发暗的氧化皮'],
    ['锻造工具架 forge_tool_rack.glb', rack, '旧木落地架，挂锻钳、手锤、拨火棍，留一个空挂位', { target: [0, 0.64, 0], yaw: 0, pitch: 6, distance: 3.4 }, { target: [0, 0.64, 0], yaw: -132, pitch: 40, distance: 3.3 }, { target: [0, 0.92, 0.1], yaw: 12, pitch: 12, distance: 1.15 }, '挂具一排 2.1 倍：钳口朝上，锤挂在环上，留空位'],
  ];
  for (const [name, prop, note, front, behind, close, closeNote] of others)
    await row(name, [
      { render: (s) => view(prop.primitives, { ...s, camera: front }), notes: ['!正面（+Z 方向）', note] },
      { render: (s) => view(prop.primitives, { ...s, camera: behind }), notes: ['!斜后方', '三面都看得到：背面、两侧与落地'] },
      { render: (s) => view(prop.primitives, { ...s, camera: close }), notes: ['!' + closeNote, measured(prop)] },
    ], { width: 600, height: 380, gap: 30 });

  // ---- under a cold sky and beside a fire: coal must not go black, the ingots must not glare, the tools must
  // not merge
  const sidePanels = [], side = {};
  const look = { coal: { target: [0, 0.2, 0], yaw: 22, pitch: 24, distance: 1.9 }, ingots: { target: [0, 0.17, 0], yaw: 24, pitch: 26, distance: 1.45 }, rack: { target: [0, 0.64, 0], yaw: 20, pitch: 10, distance: 3.2 } };
  for (const [key, name] of [['coal', '煤炭堆'], ['ingots', '铁锭堆'], ['rack', '工具架']])
    for (const [light, rig] of [['冷色环境光', COLD], ['锻炉侧暖光', WARM]]) {
      const id = key + (rig === COLD ? 'Cold' : 'Warm');
      sidePanels.push({
        key: id,
        render: (s) => view(moved({ coal, ingots, rack }[key].primitives, [0, 0, 0], [0, 0, 0], 1), { ...s, camera: look[key], rig }),
        notes: (image) => {
          (side[id] = lumaOn(image, 1));
          return ['!' + name + ' · ' + light, { line: `亮度 0–255：均值 ${side[id].mean}　一成低于 ${side[id].low}`, size: 12, colour: DIM }, { line: `一成高于 ${side[id].high}　最亮 ${side[id].max}`, size: 12, colour: DIM }];
        },
      });
    }
  await row('暗处可读性：同一件道具，冷色环境光（每件左）对炉侧暖光（每件右）', sidePanels, { width: 294, height: 340, gap: 18 });

  // ---- the phone panels: all four where they stand round the forge, at the scale of the arrival screenshot
  const [fx, , fz] = TOWN.forge;
  const distance = TILE.height / 2 / (TILE.pxPerMetre * Math.tan((TILE.fov * Math.PI) / 360));
  const probe = new Renderer({ width: TILE.width, height: TILE.height, fov: TILE.fov });
  const camera = { target: [fx + 7.2, 1.1, fz + 1.7], yaw: 0, pitch: TILE.pitch, distance };
  for (let i = 0; i < 14; i++) {
    probe.camera(camera);
    camera.target[0] += (probe.screen([fx, 0.6, fz + 0.05])[0] - TILE.forgeAxisX) / TILE.pxPerMetre;
  }
  probe.camera(camera);
  const tram = track([[TOWN.forge[0] + 0.85, 0, TOWN.cart[2]], [TOWN.lift[0] - 1.58, 0, TOWN.cart[2]], ...bend([TOWN.lift[0] - 1.58, 0, TOWN.cart[2]], TOWN.lift, 10).slice(1)]);
  const scene = [...forgeStandIns(), ...liftStandIns(), ...tram];
  const inScene = {
    cart: placed(cleared, [0, 0, 0], TOWN.cart, 0, 1),
    coal: placed(coal.primitives, TOWN.forge, SCENE.coal, 0, 2),
    ingots: placed(ingots.primitives, TOWN.forge, SCENE.ingots, 0, 3),
    rack: placed(rack.primitives, TOWN.forge, SCENE.rack, h(SCENE.rackYaw), 4),
  };
  const hang = [...moved(tag, TOWN.cart, [0, 0, 0], 0), ...moved(post, TOWN.cart, [0, 0, 0], 0)];
  const forgeLight = fire([fx, 1.15, fz + 2.05], [fx, 0.2, fz + 1.4]);
  const tiles = {};
  for (const [key, lights] of [['cold', COLD.lights], ['warm', [forgeLight, { ...MOON, energy: 0.8, shadow: false }, { ...LAMP, energy: 0.5 }]]]) {
    tiles[key] = await view([...scene, ...hang, ...Object.values(inScene).flat()], { width: TILE.width, height: TILE.height, camera, fov: TILE.fov, ss: 4, rig: { ...NIGHT, lights }, shadowSize: 1024 });
  }
  const boxes = Object.fromEntries(Object.entries(inScene).map(([key, prims]) => [key, screenBox(probe, prims)]));
  const luma = Object.fromEntries(Object.keys(inScene).map((key) => [key, { cold: lumaOn(tiles.cold, inScene[key][0].tag), warm: lumaOn(tiles.warm, inScene[key][0].tag) }]));

  layers.push(await caption('手机小尺寸　按《红铁镇抵达》参考格的比例：904 × 420，炉体在左侧约五分之一处，约 40 像素/米；左为冷色环境光，右为炉火暖光', MARGIN, y));
  y += 34;
  if (MARGIN + TILE.width * 2 + GAP + MARGIN > W) fail('The two tiles no longer fit in a sheet of width ' + W + '.');
  const tilePos = [];
  for (const [k, key] of ['cold', 'warm'].entries()) {
    tilePos[k] = await place(tiles[key], MARGIN + k * (TILE.width + GAP), y);
    layers.push(frame(MARGIN + k * (TILE.width + GAP), y, tilePos[k].width, tilePos[k].height));
  }
  y += TILE.height + 6;
  layers.push(await caption('左：冷色环境光 1:1　炉体、矿井架、轨道为替身方块', MARGIN, y, 24, DIM));
  layers.push(await caption('右：炉火暖光 1:1　炉口是画面里最亮处', MARGIN + TILE.width + GAP, y, 24, DIM));
  y += 40;
  const crops = {};
  for (const group of [['cart', 'coal'], ['ingots', 'rack']]) {
    let x = MARGIN;
    for (const key of group) {
      const b = boxes[key], crop = { left: Math.round((b.left + b.right) / 2 - CROP.width / 2), top: Math.round((b.top + b.bottom) / 2 - CROP.height / 2), width: CROP.width, height: CROP.height };
      crop.left = Math.max(0, Math.min(TILE.width - crop.width, crop.left));
      crop.top = Math.max(0, Math.min(TILE.height - crop.height, crop.top));
      crops[key] = crop;
      for (const [k, light] of ['cold', 'warm'].entries()) {
        const at = x + k * (CROP.width * CROP.scale + 8), pos = await place(tiles[light], at, y, { crop, scale: CROP.scale });
        layers.push(frame(at, y, pos.width, pos.height));
        if (k === 0) {
          layers.push(frame(MARGIN + crop.left, tilePos[0].top + crop.top, crop.width, crop.height, GOLD));
          layers.push(frame(MARGIN + TILE.width + GAP + crop.left, tilePos[1].top + crop.top, crop.width, crop.height, GOLD));
        }
      }
      const names = { cart: '矿车', coal: '煤炭堆', ingots: '铁锭堆', rack: '工具架' }, c = luma[key];
      layers.push(await caption(`${names[key]} ${sizeOf(b).width}×${sizeOf(b).height} 像素　亮度均值 冷 ${c.cold.mean} / 暖 ${c.warm.mean}（0–255）`, x, y + CROP.height * CROP.scale + 6, 24, DIM));
      x += 2 * (CROP.width * CROP.scale + 8) + 24;
    }
    y += CROP.height * CROP.scale + 44;
  }
  y += 10;
  const phone = [EXPLORE.distance * EXPLORE.mobileMult * EXPLORE.zoomMax, EXPLORE.distance * EXPLORE.mobileMult * EXPLORE.zoomMin];
  layers.push(await caption(`探索镜头在手机上离目标 ${EXPLORE.distance} × ${EXPLORE.mobileMult} × 缩放 ≈ ${r1(phone[0])}–${r1(phone[1])} 米，物体约比参考格大 ${r1(distance / phone[1])}–${r1(distance / phone[0])} 倍；对白另有取景距离，以引擎实测为准。金框内放大 ${CROP.scale} 倍（最近邻），每件左冷右暖。`, MARGIN, y, 24, DIM));
  y += 34;

  const height = y + MARGIN;
  const sheet = sharp({ create: { width: W, height, channels: 3, background: BG } });
  const bytes = await sheet.composite([...placedImages, ...layers]).png({ compressionLevel: 9 }).toBuffer();
  await writeFileSafe(target, bytes);
  return {
    file: target,
    width: W,
    height,
    bytes: bytes.length,
    sha256: createHash('sha256').update(bytes).digest('hex'),
    tile: { ...TILE, camera: { target: camera.target.map(r2), yaw: camera.yaw, pitch: camera.pitch, distance: r2(distance) }, projected: Object.fromEntries(Object.entries(boxes).map(([key, b]) => [key, sizeOf(b)])), crops, luma },
    side,
  };
}
// The extent of a prop in metres, as its GLB has it, for a caption.
function measured(prop) {
  const min = [Infinity, Infinity, Infinity], max = [-Infinity, -Infinity, -Infinity];
  for (const prim of prop.primitives) for (let i = 0; i < prim.pos.length; i += 3) for (let c = 0; c < 3; c++) (min[c] = Math.min(min[c], prim.pos[i + c]), max[c] = Math.max(max[c], prim.pos[i + c]));
  return `外廓 ${(max[0] - min[0]).toFixed(2)} × ${(max[1] - min[1]).toFixed(2)} × ${(max[2] - min[2]).toFixed(2)} m`;
}

// ---- the command
if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  requireNode22();
  const argv = process.argv.slice(2);
  if (argv.includes('--help') || argv.includes('-h')) {
    console.log(USAGE);
    process.exit(0);
  }
  const arg = (name, fallback) => {
    const i = argv.indexOf(name);
    if (i < 0) return fallback;
    if (!argv[i + 1] || argv[i + 1].startsWith('--')) fail('option ' + name + ' needs a value\n' + USAGE);
    return argv[i + 1];
  };
  for (let i = 0; i < argv.length; i++) if (!['--props', '--out'].includes(argv[i])) fail('unknown option ' + argv[i] + '\n' + USAGE);
  else i++;
  try {
    const dir = await resolvePropsDir(arg('--props', propsOut));
    const out = await resolvePropsFile(arg('--out', previewSheet), { defaultFile: previewSheet, allowedDir: visualsDir });
    const summary = await composeSheet(dir, out);
    console.log(`sheet ${path.relative(repoRoot, out)} ${summary.width}×${summary.height} written`);
    const line = Object.entries(summary.tile.luma).map(([key, l]) => `${key} ${l.cold.mean}|${l.warm.mean}`).join(', ');
    console.log(`  phone tiles, luma mean cold|warm 0-255: ${line}`);
  } catch (e) {
    process.exitCode = 1;
    console.error(e.message || e);
  }
}
