// Cuts the preview sheet from the exported GLBs: each prop from the front, from above at an angle seen from
// behind (so that both sides of it are on the sheet), a close-up
// of what the task asks to look at (the anvil's head, the trough's rim and cavity, with the suggested water level
// drawn in as an overlay), and both at the size they have on the phone next to stand-ins for the forge. Every
// picture is rendered by render.mjs from the GLB files themselves, under a neutral studio light or, for the phone
// panels, under a night rig with a stand-in fire; the sheet says so on every panel.
// Usage: node tools/red-iron-forge-props/compose-sheet.mjs [--props <dir>] [--out <file>]
// Reads artifacts/red-iron-forge-props/ by default and writes docs/visuals/red-iron-forge-props.png.
// verify-props.mjs imports composeSheet to cut the sheet again and compare.
import { createHash } from 'node:crypto';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';
import { fail, isFile, previewSheet, propsOut, repoRoot, requireNode22, resolvePropsDir, resolvePropsFile, visualsDir, writeFileSafe } from './props-lib.mjs';
import { loadProp, Renderer, toSrgb, box, cylinder } from './render.mjs';
import { TROUGH } from './trough.mjs';

const require = createRequire(import.meta.url);
const sharp = require('sharp');

const USAGE = `usage: node tools/red-iron-forge-props/compose-sheet.mjs [--props <dir>] [--out <file>]
  --props <dir>   where build-props.mjs wrote the GLBs; default artifacts/red-iron-forge-props/
  --out <file>    the sheet to write; default docs/visuals/red-iron-forge-props.png`;

export const LABEL = '离线模型预览 · 非游戏截图';
// The explore camera of splatblade_godot/scripts/Hd2dCameraRig.gd, for the footnote that relates the reference
// tile to the game's own scale (verify-props.mjs checks these numbers against the file): its distance, the
// multiplier it gets on a phone and the range the player's zoom may take.
export const EXPLORE = { distance: 12.2, mobileMult: 0.8, zoomMin: 0.6, zoomMax: 1.45 };
const BG = '#0f1216', INK = '#ece4d4', DIM = '#a89c88', GOLD = '#ffd257', ALERT = '#ff9a62';
const FONT = path.join(repoRoot, 'splatblade_godot', 'assets', 'fonts', 'fusion_pixel_12px_mono.ttf');
const STUDIO = {
  // a neutral three-light rig for judging shape and material; the shadows are the renderer's own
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
// A night around the forge: the fire is the one warm light, at the position and in the colour of the scene's own
// forge light and with about its energy (2.85 in RedIronTownBuilder.gd), with a little cold moonlight so the
// shadow sides are not black.
// Where the forge stands in the town and where its light and its two props sit relative to it, as
// RedIronTownBuilder.gd has them; verify-props.mjs checks these against the script.
export const FORGE = { at: [-6.8, 0, -4.4], anvil: [2.2, 0, 0.9], trough: [-2.3, 0, 0.9], light: [0, 1.15, 2.05] };
const NIGHT = {
  lights: [
    { point: true, dir: [FORGE.at[0] + FORGE.light[0], FORGE.light[1], FORGE.at[2] + FORGE.light[2]], target: [FORGE.at[0], 0.2, FORGE.at[2] + 1.4], fov: 150, colour: [1.0, 0.48, 0.16], energy: 3.0, attenuation: 0.12, shadow: true, shadowSize: 1024, radius: 0.02 },
    { dir: unit([-0.3, 0.85, 0.4]), colour: [0.3, 0.36, 0.52], energy: 0.5 },
    { dir: unit([0.5, 0.2, 0.8]), colour: [0.26, 0.3, 0.42], energy: 0.25 },
  ],
  sky: [0.1, 0.13, 0.22],
  ground: [0.05, 0.06, 0.09],
  background: [0.012, 0.016, 0.03],
  floor: [0.2, 0.2, 0.23],
};
// The phone panel repeats the framing of the reference screenshot, a 904 × 420 tile of the arrival contact sheet:
// the forge on the left, at about 38 pixels to the metre in front of its hearth.
const TILE = { width: 904, height: 420, pxPerMetre: 38, fov: 40, pitch: 30, forgeAxisX: 182 };
// The enlargement next to it: four times the tile around both props. The tile and the enlargement fill the
// sheet's width between them.
const CROP = { width: 236, height: 120 };
const W = 1920, PANEL_W = 600, PANEL_H = 400, GAP = 30, MARGIN = 20;

function unit(v) {
  const l = Math.hypot(...v);
  return v.map((x) => x / l);
}

// ---- text, in the game's own pixel font at whole multiples of its 12 px
const esc = (s) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
async function text(str, size, colour) {
  return sharp({ text: { text: `<span foreground="${colour}">${esc(str)}</span>`, fontfile: FONT, font: 'Fusion Pixel 12px Monospaced zh_hans', dpi: (size * 72) / 12, rgba: true } })
    .png()
    .toBuffer({ resolveWithObject: true })
    .then(({ data, info }) => ({ input: data, width: info.width, height: info.height }));
}
// One line at (x, y). A leading '!' makes it a callout, in the alert colour; the '!' itself is not printed.
async function caption(line, x, y, size = 24, colour = null) {
  const alert = line.startsWith('!');
  const t = await text(alert ? line.slice(1) : line, size, colour ?? (alert ? ALERT : INK));
  if (Math.round(x) + t.width > W) fail('Caption does not fit on the sheet:\n  ' + line);
  return { ...t, left: Math.round(x), top: Math.round(y) };
}
const frame = (x, y, w, h, colour = '#3a4048') => ({ input: Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}"><rect x="0.5" y="0.5" width="${w - 1}" height="${h - 1}" fill="none" stroke="${colour}" stroke-width="1"/></svg>`), left: x, top: y });

// ---- rendering helpers
async function view(primitives, { width, height, camera, fov = 30, ss = 3, rig = STUDIO, overlays = [], shadowSize = 1024 }) {
  const r = new Renderer({ width, height, ss, fov }).camera(camera);
  r.add(box(0, -0.5, 0, 60, 1, 60, rig.floor, { noShadow: true }));
  r.add(...primitives);
  r.overlay(...overlays);
  const image = r.render({ lights: rig.lights, sky: rig.sky, ground: rig.ground, background: rig.background, shadowSize });
  return { data: toSrgb(image), width, height, cover: image.cover };
}
const png = (img) => sharp(img.data, { raw: { width: img.width, height: img.height, channels: 3 } }).png().toBuffer();
// the suggested water plane: an overlay of the preview only, not part of the model
const waterPlane = () => ({ name: 'water (overlay)', ...quad(TROUGH.waterSize[0], TROUGH.waterSize[1], TROUGH.waterY), factor: [0.16, 0.42, 0.5], metallic: 0, roughness: 0.15, specular: 0.5, doubleSided: true, noShadow: true, alpha: 0.55 });
function quad(sx, sz, y) {
  const hx = sx / 2, hz = sz / 2;
  const pos = new Float32Array([-hx, y, -hz, hx, y, -hz, hx, y, hz, -hx, y, hz]);
  return { pos, nor: new Float32Array([0, 1, 0, 0, 1, 0, 0, 1, 0, 0, 1, 0]), uv: null, idx: new Uint16Array([0, 2, 1, 0, 3, 2]) };
}

// ---- the forge as plain stand-ins: plinth, body, stack, hearth frame and the glowing opening
function forgeStandIns() {
  const [fx, , fz] = FORGE.at;
  const L = (x, y, z) => [fx + x, y, fz + z];
  const iron = [0.09, 0.095, 0.11], stone = [0.2, 0.2, 0.22], soot = [0.03, 0.03, 0.03];
  const p = (x, y, z) => L(x, y, z);
  // The pilasters are drawn but do not cast: in this stand-in scene they would keep the one warm light off both
  // props entirely, which says more about the stand-ins than about the props. The engine decides that.
  const drawn = { noShadow: true };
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
function moved(primitives, origin, offset, tag = 0) {
  return primitives.map((prim) => {
    const pos = new Float32Array(prim.pos);
    for (let i = 0; i < pos.length; i += 3) (pos[i] += origin[0] + offset[0]), (pos[i + 1] += origin[1] + offset[1]), (pos[i + 2] += origin[2] + offset[2]);
    return { ...prim, pos, tag };
  });
}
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
// Luma (0-255, Rec. 709 weights on the sRGB bytes) inside a screen rectangle: its brightest pixel and its mean.
function lumaIn(img, rect, inset = 0) {
  const x0 = Math.max(0, Math.ceil(rect.left + inset)), x1 = Math.min(img.width - 1, Math.floor(rect.right - inset));
  const y0 = Math.max(0, Math.ceil(rect.top + inset)), y1 = Math.min(img.height - 1, Math.floor(rect.bottom - inset));
  let max = 0, sum = 0, n = 0;
  for (let y = y0; y <= y1; y++)
    for (let x = x0; x <= x1; x++) {
      const p = (y * img.width + x) * 3, l = 0.2126 * img.data[p] + 0.7152 * img.data[p + 1] + 0.0722 * img.data[p + 2];
      if (l > max) max = l;
      (sum += l), (n++);
    }
  return { max: Math.round(max), mean: Math.round(sum / Math.max(1, n)), pixels: n };
}
// The same over the pixels a prop covers, by the cover map the renderer returns.
function lumaOn(img, tag) {
  let max = 0, sum = 0, n = 0;
  for (let i = 0; i < img.cover.length; i++) {
    if (img.cover[i] !== tag) continue;
    const p = i * 3, l = 0.2126 * img.data[p] + 0.7152 * img.data[p + 1] + 0.0722 * img.data[p + 2];
    if (l > max) max = l;
    (sum += l), (n++);
  }
  return { max: Math.round(max), mean: Math.round(sum / Math.max(1, n)), pixels: n };
}
const sizeOf = (b) => ({ left: Math.round(b.left), top: Math.round(b.top), width: Math.round(b.right - b.left), height: Math.round(b.bottom - b.top) });
const r1 = (v) => Math.round(v * 10) / 10;
const r2 = (v) => Math.round(v * 100) / 100;

// Cuts the sheet from the GLBs in `propsDir` into `target`, and returns what the sheet is and what was measured
// on it.
export async function composeSheet(propsDir, target) {
  const anvil = await loadProp(path.join(propsDir, 'anvil.glb'));
  const trough = await loadProp(path.join(propsDir, 'quench_trough.glb'));
  if (!(await isFile(FONT))) fail('The pixel font the game uses was not found: ' + FONT);
  // sharp's text rendering goes through fontconfig, which has no default configuration file on this Mac and says so
  // on stderr. The captions do not depend on it: the font is loaded from its own file.
  console.error('note: a "Fontconfig error: Cannot load default config file" line from libvips is harmless here; the captions use ' + path.relative(repoRoot, FONT));

  const placed = []; // { input, left, top }
  const layers = []; // text and frames
  let y = MARGIN;
  // Puts a rendered picture on the sheet, optionally a crop of it scaled by whole factors with nearest neighbours.
  const place = async (img, left, top, { crop = null, scale = 1 } = {}) => {
    let data = img.data, width = img.width, height = img.height;
    if (crop) {
      const out = Buffer.alloc(crop.width * crop.height * 3);
      for (let yy = 0; yy < crop.height; yy++) data.copy(out, yy * crop.width * 3, ((crop.top + yy) * img.width + crop.left) * 3, ((crop.top + yy) * img.width + crop.left + crop.width) * 3);
      (data = out), (width = crop.width), (height = crop.height);
    }
    const input = scale === 1 ? await png({ data, width, height }) : await sharp(data, { raw: { width, height, channels: 3 } }).resize(width * scale, height * scale, { kernel: 'nearest' }).png().toBuffer();
    placed.push({ input, left, top });
    return { left, top, width: width * scale, height: height * scale };
  };
  async function row(title, panels) {
    layers.push(await caption(title, MARGIN, y));
    y += 34;
    let x = MARGIN;
    const bottoms = [];
    for (const panel of panels) {
      const pos = await place(await panel.render(), x, y);
      layers.push(frame(x, y, pos.width, pos.height));
      let ty = y + pos.height + 6;
      for (const line of panel.notes) {
        layers.push(await caption(line, x, ty));
        ty += 30;
      }
      bottoms.push(ty);
      x += pos.width + GAP;
    }
    y = Math.max(...bottoms) + 26;
  }

  layers.push(await caption('红铁镇大锻炉两侧道具 · ' + LABEL, MARGIN, y, 36, GOLD));
  y += 50;
  layers.push(await caption('anvil.glb 铁砧与木墩　·　quench_trough.glb 石砌淬火槽　·　两件都是导出的 GLB 经离线软件渲染，灯光为示意，不代表引擎画面', MARGIN, y, 24, DIM));
  y += 40;

  await row('铁砧与木墩 anvil.glb', [
    {
      render: () => view(anvil.primitives, { width: PANEL_W, height: PANEL_H, camera: { target: [0.04, 0.34, 0], yaw: 0, pitch: 14, distance: 1.72 } }),
      notes: ['!正面（+Z 方向，俯角 14°）', '尖角朝 +X，砧面离地 0.68 m，木墩高 0.44 m'],
    },
    {
      render: () => view(anvil.primitives, { width: PANEL_W, height: PANEL_H, camera: { target: [0.02, 0.34, 0], yaw: -128, pitch: 40, distance: 1.72 } }),
      notes: ['!斜俯视（从左后方看）', '收腰、底脚外扩，分瓣端纹与两道旧铁箍'],
    },
    {
      render: () => view(anvil.primitives, { width: PANEL_W, height: PANEL_H, camera: { target: [0.05, 0.6, 0], yaw: -18, pitch: 30, distance: 1.0 } }),
      notes: ['!砧头轮廓 1.7 倍', '窄亮磨痕、方孔与圆孔、砧边缺口的起伏'],
    },
  ]);

  await row('石砌淬火槽 quench_trough.glb', [
    {
      render: () => view(trough.primitives, { width: PANEL_W, height: PANEL_H, camera: { target: [0, 0.24, 0], yaw: 0, pitch: 14, distance: 1.95 } }),
      notes: ['!正面（+Z 方向，俯角 14°）', '外廓 1.02 × 0.68 × 0.54 m，两层砌块，口沿磕损'],
    },
    {
      render: () => view(trough.primitives, { width: PANEL_W, height: PANEL_H, camera: { target: [0, 0.2, 0], yaw: 144, pitch: 46, distance: 1.9 }, overlays: [waterPlane()] }),
      notes: ['!斜俯视（从右后方看），叠加建议水位 0.44 m', '水面 0.88 × 0.54 m，低于槽沿 0.10 m（蓝色为预览叠加）'],
    },
    {
      render: () => view(trough.primitives, { width: PANEL_W, height: PANEL_H, camera: { target: [0.22, 0.46, 0.14], yaw: -32, pitch: 38, distance: 0.82 }, overlays: [waterPlane()] }),
      notes: ['!槽口厚度与内腔 1.9 倍', '壁厚 0.055 m 起，向下渐厚，内壁带斜度，槽底圆角'],
    },
  ]);

  // ---- the phone panels: both props where they stand around the forge, at the scale of the reference screenshot
  const [fx, , fz] = FORGE.at;
  // a camera at the tile's scale, moved sideways until the forge's stack stands where it does in the reference:
  // moving the camera (and with it its target) to the right by a metre moves the forge about 38 pixels to the left
  const distance = TILE.height / 2 / (TILE.pxPerMetre * Math.tan((TILE.fov * Math.PI) / 360));
  const probe = new Renderer({ width: TILE.width, height: TILE.height, fov: TILE.fov });
  const camera = { target: [fx + 7, 0.5, fz + 0.6], yaw: 0, pitch: TILE.pitch, distance };
  for (let i = 0; i < 12; i++) {
    probe.camera(camera);
    camera.target[0] += (probe.screen([fx, 0.6, fz + 0.05])[0] - TILE.forgeAxisX) / TILE.pxPerMetre;
  }
  probe.camera(camera);
  const standIns = forgeStandIns();
  const opening = standIns[standIns.length - 1];
  const anvilPlaced = moved(anvil.primitives, FORGE.at, FORGE.anvil, 1), troughPlaced = moved(trough.primitives, FORGE.at, FORGE.trough, 2);
  const tile = await view([...standIns, ...anvilPlaced, ...troughPlaced], { width: TILE.width, height: TILE.height, camera, fov: TILE.fov, ss: 4, rig: NIGHT });
  const hearthBox = screenBox(probe, [opening]);
  const anvilBox = screenBox(probe, anvilPlaced), troughBox = screenBox(probe, troughPlaced);
  // the enlargement: as wide as the sheet leaves, centred on both props, from above the lintel to the ground
  const span = Math.min(anvilBox.left, troughBox.left) + Math.max(anvilBox.right, troughBox.right);
  const crop = { left: Math.round(span / 2 - CROP.width / 2), top: Math.floor(Math.min(anvilBox.top, troughBox.top) - 50), width: CROP.width, height: CROP.height };
  const hearthFront = probe.screen([fx - 0.5, 0.3, fz + 1.58])[0] - probe.screen([fx + 0.5, 0.3, fz + 1.58])[0];
  const luma = { hearth: lumaIn(tile, hearthBox, 4), anvil: lumaOn(tile, 1), trough: lumaOn(tile, 2) };

  layers.push(await caption('手机小尺寸　按参考截图的比例：炉体在画面左侧约五分之一处，炉前约 38 像素/米（904 × 420 的参考格）', MARGIN, y));
  y += 34;
  if (MARGIN + TILE.width + GAP + crop.width * 4 + MARGIN > W) fail('The tile and its enlargement no longer fit in a sheet of width ' + W + '.');
  const tilePos = await place(tile, MARGIN, y);
  layers.push(frame(MARGIN, y, tilePos.width, tilePos.height));
  layers.push(frame(MARGIN + crop.left, y + crop.top, crop.width, crop.height, GOLD));
  const cropPos = await place(tile, MARGIN + tilePos.width + GAP, y, { crop, scale: 4 });
  layers.push(await caption('左：参考格 1:1（904 × 420），夜景示意灯光，炉体为占位方块', MARGIN, y + tilePos.height + 6));
  layers.push(await caption('右：金框内放大 4 倍（最近邻），淬火槽在左、铁砧在右', MARGIN + tilePos.width + GAP, y + cropPos.height + 6));
  y = Math.max(y + tilePos.height + 36, y + cropPos.height + 36) + 34;
  const phone = [EXPLORE.distance * EXPLORE.mobileMult * EXPLORE.zoomMax, EXPLORE.distance * EXPLORE.mobileMult * EXPLORE.zoomMin];
  const scale = [distance / phone[1], distance / phone[0]].map(r1);
  const a = sizeOf(anvilBox), t = sizeOf(troughBox);
  layers.push(
    await caption(`按模型顶点投影量得：铁砧在参考格里约 ${a.width} × ${a.height} 像素，淬火槽约 ${t.width} × ${t.height} 像素。`, MARGIN, y, 24, DIM),
  );
  y += 30;
  layers.push(
    await caption(
      `探索镜头在手机上离目标 ${EXPLORE.distance} × ${EXPLORE.mobileMult} × 缩放 ≈ ${r1(phone[0])}–${r1(phone[1])} 米，物体约比参考格大 ${scale[0]}–${scale[1]} 倍；对白另有取景距离，以引擎实测为准。`,
      MARGIN,
      y,
      24,
      DIM,
    ),
  );
  y += 34;

  const height = y + MARGIN;
  const sheet = sharp({ create: { width: W, height, channels: 3, background: BG } });
  const bytes = await sheet.composite([...placed, ...layers]).png({ compressionLevel: 9 }).toBuffer();
  await writeFileSafe(target, bytes);
  return {
    file: target,
    width: W,
    height,
    bytes: bytes.length,
    sha256: createHash('sha256').update(bytes).digest('hex'),
    tile: {
      ...TILE,
      camera: { target: camera.target.map(r2), yaw: camera.yaw, pitch: camera.pitch, distance: r2(distance) },
      pxPerMetreAtHearth: r1(-hearthFront),
      projected: { anvil: a, trough: t },
      crop,
      luma,
    },
  };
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
    const { anvil, trough } = summary.tile.projected;
    console.log(`sheet ${path.relative(repoRoot, out)} ${summary.width}×${summary.height} written`);
    console.log(`  phone tile: anvil ${anvil.width}×${anvil.height} px, trough ${trough.width}×${trough.height} px at ${summary.tile.pxPerMetreAtHearth} px/m; luma 0-255: hearth ${summary.tile.luma.hearth.mean} mean / ${summary.tile.luma.hearth.max} max, props ${Math.max(summary.tile.luma.anvil.max, summary.tile.luma.trough.max)} max`);
  } catch (e) {
    process.exitCode = 1;
    console.error(e.message || e);
  }
}
