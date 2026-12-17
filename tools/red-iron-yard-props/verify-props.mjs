// Checks the four yard props: what the delivered GLBs are (structure, normals, missing faces, textures), what
// they measure (the cart on its rails, its cavity, both of its states and the room the game's seal and tag need;
// the coal, the ingots and the rack against what the task asks), how their parts fit together (nothing passes
// through anything else where it shows, nothing floats, what is stacked is supported), that the numbers the tools
// use are the scene scripts' own, that the sheet is cut from the delivered files, that the tools refuse to write
// where they must not, that two builds are the same bytes as delivered, that a parser that shares nothing with
// the tools reads the same files, and that every one of these checks fails when a copy is broken in the way it
// should notice. Read-only towards the game project: it starts nothing and writes only under a fresh temp dir.
// Usage: node tools/red-iron-yard-props/verify-props.mjs [--props <dir>] [--sheet <file>] [--keep]
// Needs the project's dev dependencies (sharp, @gltf-transform/core) and a `node` on the PATH.
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { lstat, mkdir, mkdtemp, readFile, readdir, rm, symlink, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { createRequire } from 'node:module';
import { artifactsRoot, gameProject, isFile, previewSheet, propsOut, repoRoot } from './lib.mjs';
import { packGlb, readGlb } from './glb.mjs';
import { composeSheet, EXPLORE, LABEL, SCENE, TILE, TOWN } from './compose-sheet.mjs';
import { BATTEN, BATTENS, CART } from './ore-cart.mjs';
import { RACK } from './tool-rack.mjs';
import { HANGING, hangingBoxes } from './hangings.mjs';
import { components, distanceToSurface, edgesOf, makePiece, overlap, pointInside, rayHits, surfaceGap } from './solid.mjs';
import { shellMesh } from './shapes.mjs';

const require = createRequire(import.meta.url);
const sharp = require('sharp');

const DEBUG = new RegExp(process.env.YARD_DEBUG ?? '(?!)'); // names of pieces whose pairs are traced
const USAGE = `usage: node tools/red-iron-yard-props/verify-props.mjs [--props <dir>] [--sheet <file>] [--keep]
  --props <dir>   where build-props.mjs wrote the GLBs; default artifacts/red-iron-yard-props/
  --sheet <file>  the preview sheet to compare with; default docs/visuals/red-iron-yard-props.png
  --keep          keep the temporary directory`;
const argv = process.argv.slice(2);
if (argv.includes('--help') || argv.includes('-h')) {
  console.log(USAGE);
  process.exit(0);
}
const args = {};
for (let i = 0; i < argv.length; i++) {
  if (!['--props', '--sheet', '--keep'].includes(argv[i])) {
    console.log('unknown option ' + argv[i] + '\n' + USAGE);
    process.exit(2);
  }
  if (argv[i] === '--keep') args.keep = true;
  else {
    if (!argv[i + 1] || argv[i + 1].startsWith('--')) {
      console.log('option ' + argv[i] + ' needs a value\n' + USAGE);
      process.exit(2);
    }
    args[argv[i].slice(2)] = argv[++i];
  }
}
const propsDir = path.resolve(args.props ?? propsOut), sheetFile = path.resolve(args.sheet ?? previewSheet);
const here = path.join(repoRoot, 'tools', 'red-iron-yard-props');
const build = path.join(here, 'build-props.mjs'), compose = path.join(here, 'compose-sheet.mjs');
const record = path.join(repoRoot, 'docs', 'verification', 'red-iron-yard-props.md');
const townBuilder = path.join(gameProject, 'scripts', 'RedIronTownBuilder.gd'), hoist = path.join(gameProject, 'scripts', 'TownHoist.gd'), cameraRig = path.join(gameProject, 'scripts', 'Hd2dCameraRig.gd');

const SPECS = {
  ore_cart: { file: 'ore_cart.glb', material: 'ore_cart_oak_iron_ore', atlas: [1024, 1024], parts: ['CartBody', 'OreLoad', 'DeckCover'], size: [1.54, 0.9, 0.9], range: 0.08 },
  coal_pile: { file: 'coal_pile.glb', material: 'coal_pile_coal', atlas: [512, 512], size: [1.0, 0.45, 0.75], range: 0.2 },
  iron_ingots: { file: 'iron_ingots.glb', material: 'iron_ingots_cast_iron', atlas: [512, 512], size: [0.8, 0.38, 0.55], range: 0.2 },
  forge_tool_rack: { file: 'forge_tool_rack.glb', material: 'forge_tool_rack_oak_and_steel', atlas: [1024, 256], size: [1.1, 1.25, 0.48], range: 0.12 },
};
const GENERATOR = 'SplatBlade red-iron-yard-props';
const SPECULAR = 0.4;
const SOURCE_FILES = ['build-props.mjs', 'coal-pile.mjs', 'compose-sheet.mjs', 'glb.mjs', 'hangings.mjs', 'iron-ingots.mjs', 'lib.mjs', 'ore-cart.mjs', 'paint.mjs', 'preview.mjs', 'shapes.mjs', 'solid.mjs', 'tool-rack.mjs', 'verify-props.mjs'];
// How far the checks let the files deviate from what is delivered.
const TOLERANCE = { touch: 0.0008, overlap: 0.0006, texelLuma: 0.6, minRoughness: 0.3, meanRoughness: 0.6, railTop: 2e-5, hangingGap: 0.004 };
// Where one piece of a model is let into another on purpose, and what kind of join it is:
//   rooted: the first goes into the second and stays there (a rivet, a tenon); its crossing with the second must
//           lie on one side of the second, and none of it may come out the far side
//   through: the first passes right through the second (an axle through a box); it must go in at one face and
//           out at the opposite one and nowhere else
//   under:   the two cross each other, but only inside a third piece (the rivet boss of the tongs, the beam)
const JOINS = {
  ore_cart: [
    { a: /^spoke/, b: /^hub/, kind: 'rooted' },
    { a: /^axle/, b: /^hub/, kind: 'rooted' }, // the axle ends inside each hub's boss
    { a: /^axle/, b: /^journal/, kind: 'through' },
    { a: /^drawbar/, b: /^buffer/, kind: 'through' },
    { a: /^pin/, b: /^drawbar/, kind: 'through' },
    { a: /^rivets/, b: /.*/, kind: 'rooted' },
    { a: /^nails/, b: /.*/, kind: 'rooted' },
    { a: /^hinge/, b: /.*/, kind: 'rooted' },
  ],
  forge_tool_rack: [
    { a: /^leg/, b: /^beam/, kind: 'rooted' },
    { a: /^leg/, b: /^leg/, kind: 'under', under: /^beam/ },
    { a: /^peg/, b: /^beam/, kind: 'rooted' },
    { a: /^brace/, b: /^leg/, kind: 'rooted' },
    { a: /^(arm|jaw)/, b: /^(arm|jaw)/, kind: 'under', under: /^boss/ },
    { a: /^(arm|jaw)/, b: /^boss/, kind: 'rooted' },
    { a: /^jaw/, b: /^bit/, kind: 'rooted' },
    { a: /^link/, b: /^(ring|band)/, kind: 'rooted' },
    { a: /^handle$/, b: /^(crossHead|ballHead)$/, kind: 'through' },
    { a: /^handle$/, b: /^band/, kind: 'through' },
    { a: /^shaft/, b: /^ring/, kind: 'rooted' },
    { a: /^shaft/, b: /^rakeHead/, kind: 'rooted' },
    { a: /^tooth/, b: /^rakeHead/, kind: 'rooted' },
  ],
  coal_pile: [],
  iron_ingots: [],
};
// ---- reporting
let failures = 0, total = 0;
function check(name, pass, detail = '') {
  total++;
  if (!pass) failures++;
  console.log(`${pass ? 'ok  ' : 'FAIL'} ${name}${detail ? '   ' + detail : ''}`);
  return pass;
}
const section = (title) => console.log('\n— ' + title);
const report = (results) => {
  for (const r of results) check(r.name, r.pass, r.detail);
};
const sha256 = (data) => createHash('sha256').update(data).digest('hex');
const hex = (buf, n = 12) => sha256(buf).slice(0, n);
const run = (script, scriptArgs, command = process.execPath) => spawnSync(command, [script, ...scriptArgs], { encoding: 'utf8', cwd: repoRoot });
const both = (r) => (r.stdout || '') + (r.stderr || '');
const firstLine = (r) => both(r).trim().split('\n')[0];
const exists = (p) => lstat(p).then(() => true, () => false);
const rel = (p) => path.relative(repoRoot, p);
const kindOf = (name) => name.replace(/[#].*$/, '').replace(/[-+\d]+$/, '');
const countOf = (names) => Object.entries(names.reduce((m, n) => ((m[kindOf(n)] = (m[kindOf(n)] ?? 0) + 1), m), {})).map(([k, v]) => k + '×' + v).join(', ');

// ---- what the GLBs measure, as checks; used for the delivered files and for the broken copies
const boundsOf = (pos) => {
  const min = [Infinity, Infinity, Infinity], max = [-Infinity, -Infinity, -Infinity];
  for (let i = 0; i < pos.length; i += 3) for (let k = 0; k < 3; k++) (min[k] = Math.min(min[k], pos[i + k])), (max[k] = Math.max(max[k], pos[i + k]));
  return { min, max, size: max.map((v, k) => v - min[k]) };
};
const f3 = (v) => v.toFixed(3);
const f4 = (v) => v.toFixed(4);
const mm = (v) => Math.round(v * 1000) + ' mm';
const DOWN = [0, -1, 0], UP = [0, 1, 0];
const P3 = (pos, i) => [pos[i * 3], pos[i * 3 + 1], pos[i * 3 + 2]];
// The first surface a ray meets: { t, at } or null.
function firstHit(pos, idx, origin, dir) {
  const hits = rayHits(pos, idx, origin, dir);
  return hits.length ? { t: hits[0].t, at: [origin[0] + dir[0] * hits[0].t, origin[1] + dir[1] * hits[0].t, origin[2] + dir[2] * hits[0].t] } : null;
}
// Whether a closed box and a triangle mesh share any point: the triangle–box test (three box axes, the triangle's
// normal, nine edge crosses) or a corner of the box inside the mesh. Returns the triangles that do.
function boxHits(box, mesh) {
  const c = [(box[0] + box[3]) / 2, (box[1] + box[4]) / 2, (box[2] + box[5]) / 2], h = [(box[3] - box[0]) / 2, (box[4] - box[1]) / 2, (box[5] - box[2]) / 2];
  const hits = [];
  for (let i = 0; i < 8; i++) if (pointInside(mesh, [box[i & 1 ? 3 : 0], box[i & 2 ? 4 : 1], box[i & 4 ? 5 : 2]])) return ['corner'];
  for (let t = 0; t < mesh.tris.length / 3; t++) {
    const v = [P3(mesh.points, mesh.tris[t * 3]), P3(mesh.points, mesh.tris[t * 3 + 1]), P3(mesh.points, mesh.tris[t * 3 + 2])];
    if (v.some((p) => p.some((x, k) => Math.abs(x - c[k]) > h[k] + Math.max(...v.map((q) => Math.abs(q[k] - p[k])))))) continue;
    const w = v.map((p) => [p[0] - c[0], p[1] - c[1], p[2] - c[2]]);
    const e = [[w[1][0] - w[0][0], w[1][1] - w[0][1], w[1][2] - w[0][2]], [w[2][0] - w[1][0], w[2][1] - w[1][1], w[2][2] - w[1][2]], [w[0][0] - w[2][0], w[0][1] - w[2][1], w[0][2] - w[2][2]]];
    let separated = false;
    for (let k = 0; k < 3 && !separated; k++) if (Math.min(w[0][k], w[1][k], w[2][k]) > h[k] + 1e-9 || Math.max(w[0][k], w[1][k], w[2][k]) < -h[k] - 1e-9) separated = true;
    for (let i = 0; i < 3 && !separated; i++)
      for (let k = 0; k < 3 && !separated; k++) {
        const u = [0, 0, 0];
        u[k] = 1;
        const a = [e[i][1] * u[2] - e[i][2] * u[1], e[i][2] * u[0] - e[i][0] * u[2], e[i][0] * u[1] - e[i][1] * u[0]], l = Math.hypot(...a);
        if (l < 1e-12) continue;
        const n = a.map((x) => x / l), p = w.map((q) => q[0] * n[0] + q[1] * n[1] + q[2] * n[2]), r = h[0] * Math.abs(n[0]) + h[1] * Math.abs(n[1]) + h[2] * Math.abs(n[2]);
        if (Math.min(...p) > r + 1e-9 || Math.max(...p) < -r - 1e-9) separated = true;
      }
    if (!separated) {
      const n = [e[0][1] * e[1][2] - e[0][2] * e[1][1], e[0][2] * e[1][0] - e[0][0] * e[1][2], e[0][0] * e[1][1] - e[0][1] * e[1][0]];
      const d = -(n[0] * w[0][0] + n[1] * w[0][1] + n[2] * w[0][2]), r = h[0] * Math.abs(n[0]) + h[1] * Math.abs(n[1]) + h[2] * Math.abs(n[2]);
      if (Math.abs(d) > r + 1e-12) separated = true;
    }
    if (!separated) hits.push(t);
  }
  return hits;
}

function structure(name, glb, add, m) {
  const { json, chunks, bytes } = glb, spec = SPECS[name];
  const types = chunks.map((c) => parseInt(c.type, 16));
  add('a JSON chunk and a binary chunk, each padded to four bytes', chunks.length === 2 && types[0] === 0x4e4f534a && types[1] === 0x004e4942 && chunks.every((c) => c.length % 4 === 0), chunks.map((c) => '0x' + c.type.padStart(8, '0') + ' ' + c.length + ' B').join(' + '));
  add('glTF 2.0 written by this generator', json.asset?.version === '2.0' && json.asset?.generator === GENERATOR, (json.asset?.generator ?? 'no generator') + ', ' + bytes + ' bytes');
  const nodes = json.nodes ?? [], scenes = json.scenes ?? [], scene = scenes[json.scene ?? 0] ?? {}, meshes = json.meshes ?? [], prims = meshes.map((mesh) => mesh.primitives ?? []);
  const bare = (node) => ['translation', 'rotation', 'scale', 'matrix', 'extensions', 'camera'].every((k) => !(k in node));
  const root = nodes[0] ?? {};
  const parts = spec.parts ?? [null];
  const oneMaterial = meshes.length === parts.length && prims.every((p) => p.length === 1) && (json.materials ?? []).length === 1 && prims.every((p) => p[0].material === 0 && (p[0].mode ?? 4) === 4);
  // how the nodes are laid out: one bare node with the mesh, or a bare root over one bare node per part
  const keysOnly = (node, keys) => Object.keys(node).every((k) => keys.includes(k));
  const layout =
    scenes.length === 1 && json.scene === 0 && scene.nodes?.length === 1 && scene.nodes[0] === 0 && root.name === name && bare(root) &&
    (spec.parts
      ? keysOnly(root, ['name', 'children']) && JSON.stringify(root.children) === JSON.stringify(spec.parts.map((_, i) => i + 1)) && nodes.length === spec.parts.length + 1 && spec.parts.every((part, i) => keysOnly(nodes[i + 1], ['name', 'mesh']) && nodes[i + 1].mesh === i && meshes[i].name === part && bare(nodes[i + 1]))
      : keysOnly(root, ['name', 'mesh']) && root.mesh === 0 && nodes.length === 1 && meshes[0].name === name);
  add(
    spec.parts ? `one scene with a root "${name}" that carries only three child nodes ${spec.parts.join(', ')}, each with one mesh and no transform` : `one scene with one node that carries only the mesh: no transform, light or camera is baked in`,
    layout,
    nodes.map((n) => n.name + (n.children ? '[' + n.children.join(',') + ']' : '')).join(' '),
  );
  add('every mesh has one triangle primitive, and all share the one material', oneMaterial, `${meshes.length} mesh(es), ${(json.materials ?? []).length} material(s)`);
  const shapeOk = prims.every((p) => {
    const q = p[0] ?? {};
    return JSON.stringify(Object.keys(q.attributes ?? {}).sort()) === JSON.stringify(['NORMAL', 'POSITION', 'TEXCOORD_0']) && q.indices !== undefined && Object.keys(q).every((k) => ['attributes', 'indices', 'material', 'mode'].includes(k));
  });
  add('attributes are position, normal and one set of texture coordinates', shapeOk);
  const extras = ['cameras', 'animations', 'skins', 'extensions', 'extensionsRequired'].filter((k) => json[k] && (Array.isArray(json[k]) ? json[k].length : Object.keys(json[k]).length));
  add('no camera, animation, skin, light or required extension', extras.length === 0, extras.join(', ') || 'none');
  add('the only extension used is KHR_materials_specular', JSON.stringify(json.extensionsUsed) === JSON.stringify(['KHR_materials_specular']), JSON.stringify(json.extensionsUsed ?? []));
  const mat = json.materials?.[0] ?? {}, pbr = mat.pbrMetallicRoughness ?? {};
  const specular = mat.extensions?.KHR_materials_specular?.specularFactor;
  add('material: named, one base colour and one metallic-roughness texture, factors at 1', mat.name === spec.material && pbr.baseColorTexture?.index === 0 && pbr.baseColorTexture?.texCoord === 0 && pbr.metallicRoughnessTexture?.index === 1 && JSON.stringify(pbr) === JSON.stringify({ baseColorTexture: { index: 0, texCoord: 0 }, metallicRoughnessTexture: { index: 1, texCoord: 0 }, metallicFactor: 1, roughnessFactor: 1 }), 'pbrMetallicRoughness ' + JSON.stringify(pbr));
  add('material: opaque, single sided, no emission, no normal or occlusion map', (mat.alphaMode ?? 'OPAQUE') === 'OPAQUE' && mat.doubleSided === false && !(mat.emissiveFactor ?? [0, 0, 0]).some((v) => v !== 0) && !mat.normalTexture && !mat.occlusionTexture && !mat.emissiveTexture, Object.keys(mat).join(','));
  add('material: low specular through KHR_materials_specular', specular === SPECULAR, 'specularFactor ' + specular);
  const samplers = json.samplers ?? [], images = json.images ?? [], textures = json.textures ?? [];
  add('two textures from one clamped, trilinear sampler', textures.length === 2 && textures.every((t, i) => t.sampler === 0 && t.source === i && !t.extensions) && samplers.length === 1 && samplers[0].wrapS === 33071 && samplers[0].wrapT === 33071 && samplers[0].magFilter === 9729 && samplers[0].minFilter === 9987, JSON.stringify(samplers));
  add('both images are PNGs embedded in the binary chunk', images.length === 2 && images.every((image) => image.bufferView !== undefined && image.uri === undefined && image.mimeType === 'image/png'), images.map((image) => image.uri ? 'uri ' + image.uri : image.mimeType).join(', '));
  add(`both images are ${spec.atlas.join(' × ')}`, glb.images.length === 2 && glb.images.every((image) => image.width === spec.atlas[0] && image.height === spec.atlas[1]), glb.images.map((image) => `${image.width}×${image.height}`).join(', '));
  const buffers = json.buffers ?? [], views = json.bufferViews ?? [], accs = json.accessors ?? [];
  const binLength = chunks[1]?.length ?? 0;
  add('one buffer without a uri, its length the binary chunk without the padding', buffers.length === 1 && buffers[0].uri === undefined && binLength - buffers[0].byteLength >= 0 && binLength - buffers[0].byteLength < 4, `buffer ${buffers[0]?.byteLength} B, chunk ${binLength} B`);
  const accOk = prims.every((p) => {
    const [aPos, aNor, aUv, aIdx] = [p[0].attributes?.POSITION, p[0].attributes?.NORMAL, p[0].attributes?.TEXCOORD_0, p[0].indices].map((i) => accs[i] ?? {});
    const n = aPos.count ?? 0;
    return aPos.componentType === 5126 && aPos.type === 'VEC3' && aNor.componentType === 5126 && aNor.type === 'VEC3' && aNor.count === n && aUv.componentType === 5126 && aUv.type === 'VEC2' && aUv.count === n && aIdx.count % 3 === 0 && (n < 65536 ? aIdx.componentType === 5123 : aIdx.componentType === 5125);
  });
  add('accessors: float positions, normals and texture coordinates, indices no wider than needed', accOk);
  const viewsOk = views.length === 4 * prims.length + 2 && views.every((v, i) => v.buffer === 0 && (v.byteOffset ?? 0) % 4 === 0 && (v.byteOffset ?? 0) + v.byteLength <= (buffers[0]?.byteLength ?? 0) && (i < 4 * prims.length ? v.target === (i % 4 === 3 ? 34963 : 34962) && v.byteStride === undefined : v.target === undefined));
  add('buffer views: four per mesh and two for the images, all inside the binary chunk', viewsOk, views.length + ' views');
  m.bytes = bytes;
  m.vertices = prims.reduce((s, p) => s + (accs[p[0]?.attributes?.POSITION]?.count ?? 0), 0);
  m.triangles = prims.reduce((s, p) => s + (accs[p[0]?.indices]?.count ?? 0) / 3, 0);
  m.materials = (json.materials ?? []).length;
  m.textures = textures.length;
}

function geometry(label, prim, add, m) {
  const pos = prim?.pos?.data, nor = prim?.nor?.data, uv = prim?.uv?.data, idx = prim?.idx?.data;
  add(`${label}: has position, normal, texture coordinates and indices`, Boolean(pos && nor && uv && idx));
  if (!(pos && nor && uv && idx)) return;
  let finite = true;
  for (const a of [pos, nor, uv]) for (let i = 0; i < a.length; i++) if (!Number.isFinite(a[i])) finite = false;
  add(`${label}: every coordinate is a finite number`, finite);
  if (!finite) return;
  add(`${label}: indices all point at vertices`, idx.every((i) => i < pos.length / 3));
  let uvOut = 0;
  for (let i = 0; i < uv.length; i++) if (uv[i] < -1e-6 || uv[i] > 1 + 1e-6) uvOut++;
  add(`${label}: texture coordinates lie between 0 and 1`, uvOut === 0, uvOut + ' outside');
  const b = boundsOf(pos);
  m.bbox ??= { min: [...b.min], max: [...b.max] };
  for (let k = 0; k < 3; k++) (m.bbox.min[k] = Math.min(m.bbox.min[k], b.min[k])), (m.bbox.max[k] = Math.max(m.bbox.max[k], b.max[k]));
  m.partBbox ??= [];
  m.partBbox.push(b);
  let worst = 0;
  for (let i = 0; i < pos.length; i += 3) worst = Math.max(worst, Math.abs(Math.hypot(nor[i], nor[i + 1], nor[i + 2]) - 1));
  add(`${label}: normals are unit length`, worst < 1e-3, 'largest deviation ' + worst.toExponential(1));
  // The exported mesh splits its vertices along creases and texture seams; for the topology a corner is one
  // whatever its normals and texture coordinates: join by position.
  const cornerOf = new Map(), corner = new Int32Array(pos.length / 3);
  for (let i = 0; i < pos.length; i += 3) {
    const key = pos[i] + ',' + pos[i + 1] + ',' + pos[i + 2];
    if (!cornerOf.has(key)) cornerOf.set(key, cornerOf.size);
    corner[i / 3] = cornerOf.get(key);
  }
  const edges = new Map(), parent = Array.from({ length: cornerOf.size }, (_, i) => i);
  const find = (i) => {
    while (parent[i] !== i) (parent[i] = parent[parent[i]]), (i = parent[i]);
    return i;
  };
  const triVolume = new Float64Array(idx.length / 3);
  let degenerate = 0, disagree = 0, agree = 1;
  for (let t = 0; t < idx.length; t += 3) {
    const a = idx[t], bb = idx[t + 1], c = idx[t + 2], A = a * 3, B = bb * 3, C = c * 3;
    const e1 = [pos[B] - pos[A], pos[B + 1] - pos[A + 1], pos[B + 2] - pos[A + 2]], e2 = [pos[C] - pos[A], pos[C + 1] - pos[A + 1], pos[C + 2] - pos[A + 2]];
    const nx = e1[1] * e2[2] - e1[2] * e2[1], ny = e1[2] * e2[0] - e1[0] * e2[2], nz = e1[0] * e2[1] - e1[1] * e2[0];
    const area2 = Math.hypot(nx, ny, nz);
    if (a === bb || bb === c || c === a || area2 < 1e-13) {
      degenerate++;
      continue;
    }
    for (const v of [A, B, C]) {
      const d = (nx * nor[v] + ny * nor[v + 1] + nz * nor[v + 2]) / area2;
      if (!(d > 0)) disagree++;
      agree = Math.min(agree, d);
    }
    for (const [p, q] of [[corner[a], corner[bb]], [corner[bb], corner[c]], [corner[c], corner[a]]]) {
      const key = p < q ? p + '_' + q : q + '_' + p, e = edges.get(key) ?? { faces: 0, balance: 0 };
      (e.faces++, (e.balance += p < q ? 1 : -1), edges.set(key, e));
      parent[find(p)] = find(q);
    }
    triVolume[t / 3] = (pos[A] * (pos[B + 1] * pos[C + 2] - pos[B + 2] * pos[C + 1]) - pos[A + 1] * (pos[B] * pos[C + 2] - pos[B + 2] * pos[C]) + pos[A + 2] * (pos[B] * pos[C + 1] - pos[B + 1] * pos[C])) / 6;
  }
  let open = 0, nonManifold = 0, sameWay = 0;
  for (const e of edges.values()) {
    if (e.faces < 2) open++;
    else if (e.faces > 2) nonManifold++;
    else if (e.balance !== 0) sameWay++;
  }
  m.openEdges = (m.openEdges ?? 0) + open;
  add(`${label}: no missing faces: every edge is shared by exactly two faces`, open === 0 && nonManifold === 0, `${edges.size} edges, ${open} open, ${nonManifold} shared by more than two`);
  add(`${label}: no flipped faces: the two faces of an edge run opposite ways`, sameWay === 0, sameWay + ' edge(s) with both faces the same way round');
  add(`${label}: no degenerate triangles`, degenerate === 0, degenerate + ' degenerate');
  const volume = new Map();
  for (let t = 0; t < idx.length / 3; t++) {
    const r = find(corner[idx[t * 3]]);
    volume.set(r, (volume.get(r) ?? 0) + triVolume[t]);
  }
  const volumes = [...volume.values()], inward = volumes.filter((v) => v <= 1e-9).length;
  m.shells = (m.shells ?? 0) + volumes.length;
  m.smallestShell = Math.min(m.smallestShell ?? Infinity, ...volumes);
  m.largestShell = Math.max(m.largestShell ?? 0, ...volumes);
  add(`${label}: every closed shell has its faces pointing outwards (positive volume)`, volumes.length > 0 && inward === 0, `${volumes.length} shells, ${inward} inward`);
  m.normalAgreement = Math.min(m.normalAgreement ?? 1, agree);
  add(`${label}: vertex normals point the way their faces do`, disagree === 0, `${disagree} disagree; smallest dot product ${agree.toFixed(3)}`);
}

function usedTexels(prims, width, height) {
  const used = new Uint8Array(width * height);
  for (const prim of prims) {
    const uv = prim.uv.data, idx = prim.idx.data;
    for (let t = 0; t < idx.length; t += 3) {
      const [ax, ay, bx, by, cx, cy] = [0, 1, 2].flatMap((k) => [uv[idx[t + k] * 2] * width, uv[idx[t + k] * 2 + 1] * height]);
      const x0 = Math.max(0, Math.floor(Math.min(ax, bx, cx)) - 1), x1 = Math.min(width - 1, Math.ceil(Math.max(ax, bx, cx)) + 1);
      const y0 = Math.max(0, Math.floor(Math.min(ay, by, cy)) - 1), y1 = Math.min(height - 1, Math.ceil(Math.max(ay, by, cy)) + 1);
      const sides = [[ax, ay, bx, by], [bx, by, cx, cy], [cx, cy, ax, ay]].map(([x0, y0, x1, y1]) => {
        const ex = x1 - x0, ey = y1 - y0, len = Math.hypot(ex, ey) || 1;
        return [ey / len, -ex / len, -(ey * x0 - ex * y0) / len];
      });
      for (let y = y0; y <= y1; y++)
        for (let x = x0; x <= x1; x++) {
          const px = x + 0.5, py = y + 0.5;
          if (sides.every(([a, b, c]) => a * px + b * py + c >= -0.6)) used[y * width + x] = 1;
        }
    }
  }
  let current = used;
  for (let pass = 0; pass < 2; pass++) {
    const next = Uint8Array.from(current);
    for (let y = 0; y < height; y++) for (let x = 0; x < width; x++) {
      if (current[y * width + x]) continue;
      if ((x > 0 && current[y * width + x - 1]) || (x < width - 1 && current[y * width + x + 1]) || (y > 0 && current[(y - 1) * width + x]) || (y < height - 1 && current[(y + 1) * width + x])) next[y * width + x] = 1;
    }
    current = next;
  }
  return current;
}
// The atlases are judged whole, because mipmaps reach every texel; the means are over what the meshes sample.
function textureChecks(name, glb, prims, add, m) {
  const [base, mr] = glb.images ?? [];
  if (!(base && mr)) return;
  const used = usedTexels(prims, base.width, base.height);
  let usedCount = 0;
  for (let i = 0; i < used.length; i++) usedCount += used[i];
  m.atlasUsed = +(usedCount / used.length).toFixed(3);
  const linear = (v) => ((v / 255 + 0.055) / 1.055) ** 2.4;
  const count = base.width * base.height, ch = base.channels;
  let maxL = 0, sumL = 0, n = 0, opaque = true;
  for (let i = 0; i < count; i++) {
    const p = i * ch;
    if (ch === 4 && base.pixels[p + 3] !== 255) opaque = false;
    const l = 0.2126 * linear(base.pixels[p]) + 0.7152 * linear(base.pixels[p + 1]) + 0.0722 * linear(base.pixels[p + 2]);
    maxL = Math.max(maxL, l);
    if (!used[i]) continue;
    (sumL += l), (n++);
  }
  m.baseLuma = { max: +maxL.toFixed(4), meanSampled: +(sumL / Math.max(1, n)).toFixed(4), channels: ch };
  add('the base colour atlas is opaque', opaque, ch === 4 ? 'RGBA' : 'RGB');
  add('the base colour atlas keeps to mid tones: no texel is near white', maxL <= TOLERANCE.texelLuma, `brightest texel ${maxL.toFixed(3)} linear luminance; mean ${(sumL / Math.max(1, n)).toFixed(3)} over the ${n} texels the meshes sample`);
  let minR = 1, maxR = 0, sumR = 0, metal = 0;
  const mch = mr.channels;
  for (let i = 0; i < count; i++) {
    const r = mr.pixels[i * mch + 1] / 255, t = mr.pixels[i * mch + 2] / 255;
    (minR = Math.min(minR, r)), (maxR = Math.max(maxR, r));
    if (!used[i]) continue;
    (sumR += r), (metal += t > 0.05 ? 1 : 0);
  }
  m.roughness = { min: +minR.toFixed(3), max: +maxR.toFixed(3), meanSampled: +(sumR / Math.max(1, n)).toFixed(3), metalSampled: +(metal / Math.max(1, n)).toFixed(3) };
  add('nothing is mirror-bright: roughness is high in every texel', minR >= TOLERANCE.minRoughness && sumR / Math.max(1, n) >= TOLERANCE.meanRoughness, `roughness ${minR.toFixed(2)}–${maxR.toFixed(2)} over the whole atlas, mean ${(sumR / Math.max(1, n)).toFixed(2)} over the texels sampled; ${(100 * metal / Math.max(1, n)).toFixed(0)}% of them metal`);
}

// ---- the cart against the tramway, its cavity, its two states and what the game hangs on it
function cartChecks(glb, add, m) {
  const T = CART.tub, H = T.wallTop - T.floorTop, ctS = Math.cos(Math.atan((T.sideOut[1] - T.sideOut[0]) / H)), ctE = Math.cos(Math.atan((T.endOut[1] - T.endOut[0]) / H));
  // the walls lean out: their outer faces, and 3 cm further in along the lean, their inner faces
  const zOut = (y) => T.sideOut[0] + ((T.sideOut[1] - T.sideOut[0]) / H) * (y - T.floorTop), xOut = (y) => T.endOut[0] + ((T.endOut[1] - T.endOut[0]) / H) * (y - T.floorTop);
  const zIn = (y) => zOut(y) - T.thick / ctS, xIn = (y) => xOut(y) - T.thick / ctE;
  const body = glb.meshes[0].primitives[0], ore = glb.meshes[1].primitives[0], cover = glb.meshes[2].primitives[0];
  const size = m.bbox.max.map((v, k) => v - m.bbox.min[k]), spec = SPECS.ore_cart;
  const bodyBox = m.partBbox[0];
  add(`the cart with its wheels is about ${spec.size.join(' × ')} m (X × Y × Z)`, Math.abs(size[0] - spec.size[0]) <= spec.range && Math.abs(bodyBox.max[1] - spec.size[1]) <= 0.006 && Math.abs(size[2] - spec.size[2]) <= spec.range, `all nodes ${size.map(f3).join(' × ')}, body ${bodyBox.size.map(f3).join(' × ')}, ore to y ${m.partBbox[1].max[1].toFixed(3)}`);
  add('the body stands on its wheels: nothing but the flanges is below the treads, and the flanges stay well above the sleepers (tops at 0.033)', Math.abs(bodyBox.min[1] - (CART.axle.y - CART.wheel.flange)) < 1e-5 && bodyBox.min[1] > CART.rails.sleeperTopY + 0.015, `lowest point ${f4(bodyBox.min[1])}`);
  m.wheels = [];
  for (const sx of [-1, 1])
    for (const sz of [-1, 1]) {
      const cx = sx * CART.axle.x, cy = CART.axle.y, cz = sz * CART.rails.z, tread = [], flange = [];
      for (let i = 0; i < body.pos.data.length / 3; i++) {
        const [x, y, z] = P3(body.pos.data, i);
        if (Math.abs(z - cz) > 0.06) continue;
        const r = Math.hypot(x - cx, y - cy);
        if (Math.abs(r - CART.wheel.tread) < 5e-4) tread.push([x, y, z]);
        else if (r > CART.wheel.tread + 0.008 && r < CART.wheel.flange + 5e-4) flange.push([x, y, z]);
      }
      const lowY = tread.length ? Math.min(...tread.map((q) => q[1])) : NaN, low = tread.filter((q) => q[1] <= lowY + 2e-5), dz = tread.map((q) => q[2] - cz), fz = flange.map((q) => q[2] - cz);
      const inner = sz > 0 ? 1 : -1; // the sign of z - cz on the far side of the rail from the middle of the cart
      const flangeClear = Math.min(...fz.map((d) => (inner * d < 0 ? -(CART.rails.headHalfWidth + d * inner) : 9)));
      const flangeLow = flange.length ? Math.min(...flange.map((q) => q[1])) : null, flangeSide = flange.length ? Math.sign(fz.reduce((a, d) => a + d, 0)) : 0;
      m.wheels.push({ at: [cx, cz], treadLow: lowY, treadFrom: Math.min(...dz), treadTo: Math.max(...dz), flangeLow, flangeSide, flangeClear });
      add(`wheel at x ${cx}, z ${cz}: the tread's lowest vertices lie on the rail top (y = ${CART.rails.topY}), on both sides of the rail`, tread.length > 20 && low.length >= 2 && Math.abs(lowY - CART.rails.topY) <= TOLERANCE.railTop && low.some((q) => q[2] < cz) && low.some((q) => q[2] > cz), `${tread.length} tread vertices, ${low.length} at y ${f4(lowY)}, from ${mm(Math.min(...low.map((q) => q[2] - cz)))} to ${mm(Math.max(...low.map((q) => q[2] - cz)))} from the rail's centre`);
      add(`wheel at x ${cx}, z ${cz}: the flange hangs ${mm(CART.wheel.flange - CART.wheel.tread)} below the tread, on the inside of the rail, and clears the rail head`, flange.length > 20 && Math.abs(flangeLow - (cy - CART.wheel.flange)) <= 2e-4 && flangeSide === -inner && flangeClear >= 0.0015, flange.length ? `flange bottom y ${f4(flangeLow)}, ${flangeSide === -inner ? 'inside' : 'OUTSIDE'} the rail, ${mm(flangeClear)} from the rail head` : 'no flange found');
      add(`wheel at x ${cx}, z ${cz}: the tread is wider than the rail's cap on both sides`, Math.min(...dz) <= -(CART.rails.capHalfWidth + 0.005) && Math.max(...dz) >= CART.rails.capHalfWidth + 0.005, `tread from ${mm(Math.min(...dz))} to ${mm(Math.max(...dz))} from the rail's centre; the cap is ±${mm(CART.rails.capHalfWidth)}`);
    }
  // the cavity
  const floorHits = [0, 0.25, -0.25].map((x) => firstHit(body.pos.data, body.idx.data, [x, 3, 0], DOWN));
  add('the tub has a real cavity: a ray straight down inside it meets the floor at 0.462 m', floorHits.every((h) => h && Math.abs(h.at[1] - T.floorTop) < 1e-4), floorHits.map((h) => (h ? f4(h.at[1]) : 'nothing')).join(', '));
  const outside = firstHit(body.pos.data, body.idx.data, [1.1, 3, 0], DOWN);
  add('the frame does not reach past the buffer beams', outside === null, outside ? 'hit at y ' + f4(outside.at[1]) : 'clear at x 1.1');
  // the ore
  let inside = 0, above = 0, lowest = Infinity, highest = -Infinity, inBatten = 0;
  for (let i = 0; i < ore.pos.data.length / 3; i++) {
    const [x, y, z] = P3(ore.pos.data, i);
    (lowest = Math.min(lowest, y)), (highest = Math.max(highest, y));
    if (Math.abs(x) > xIn(y) - 0.002 || Math.abs(z) > zIn(y) - 0.002) above++;
    for (const b of BATTENS) {
      const along = b.along ? x : z, across = b.along ? z : x, limit = (b.along ? zIn : xIn)(y) - BATTEN.thick - 0.002;
      if (Math.abs(along - b.at) < BATTEN.width / 2 + 0.002 && Math.abs(across) > limit) inBatten++;
    }
  }
  m.ore = { lumps: m.shellCounts?.[1], lowest, highest, outside: above, inBatten };
  add('the ore lies inside the tub: no vertex is in a wall or in a batten behind a joint', above === 0 && inBatten === 0 && lowest >= T.floorTop - 1e-5, `${above} outside the walls, ${inBatten} in battens, lowest y ${f4(lowest)}`);
  add('the ore is heaped above the rim', highest > T.rimTop + 0.05 && highest < T.rimTop + 0.4, `top y ${f4(highest)}, rim ${T.rimTop}`);
  const fromAbove = [0, 0.25, -0.25].map((x) => [firstHit(ore.pos.data, ore.idx.data, [x, 3, 0], DOWN), firstHit(body.pos.data, body.idx.data, [x, 3, 0], DOWN)]);
  add('seen from above, the ore is what the middle of the tub shows', fromAbove.every(([o, w]) => o && o.at[1] > T.rimTop && (!w || o.t < w.t)), fromAbove.map(([o]) => (o ? 'ore at y ' + f4(o.at[1]) : 'nothing')).join(', '));
  // the cover
  let onRim = 0;
  for (let i = 0; i < cover.pos.data.length; i += 3) if (Math.abs(cover.pos.data[i + 1] - T.rimTop) < 1e-5) onRim++;
  // over both cap rails (front and back): the board's underside just above the rail's top, and the rail's top just
  // under the board
  const capZ = zOut(T.rimTop) - 0.012, capX = xOut(T.rimTop) - 0.012;
  const over = [[-0.63, capZ], [-0.1, capZ], [0.43, capZ], [-0.63, -capZ], [-0.1, -capZ], [0.43, -capZ], [capX, 0], [-capX, 0], [capX, 0.25], [-capX, -0.25]];
  const rest = over.map(([x, z]) => [firstHit(cover.pos.data, cover.idx.data, [x, T.rimTop - 0.0015, z], UP), firstHit(body.pos.data, body.idx.data, [x, T.rimTop + 0.0015, z], DOWN)]);
  m.cover = { onRim, rest: rest.map(([a, b]) => [a ? +a.t.toFixed(5) : null, b ? +b.t.toFixed(5) : null]) };
  add('the cover lies on the rim: boards rest on both cap rails, front and back', onRim >= 24 && rest.every(([a, b]) => a && Math.abs(a.t - 0.0015) <= 0.0015 && b && Math.abs(b.t - 0.0015) <= 1e-4), `${onRim} vertices on the rim; over the rails the board is ${rest.map(([a]) => (a ? mm(a.t - 0.0015) : 'absent')).join(', ')} above the rail's top`);
  // the cover keeps clear of the tag's post: the cover's vertices within the post's box
  const post = CART.hang.post, postBox = [post.x[0] - 0.002, post.yBottom - 0.002, post.z[0] - 0.002, post.x[1] + 0.002, 2, post.z[1] + 0.002];
  const inPost = Array.from({ length: cover.pos.data.length / 3 }, (_, i) => P3(cover.pos.data, i)).filter(([x, y, z]) => x > postBox[0] && x < postBox[3] && y > postBox[1] && z > postBox[2] && z < postBox[5]).length;
  add('the cover leaves the tag post its place', inPost === 0, inPost + ' cover vertices in the post');
  // what the game hangs on the front: the seal, the tag, the post and lantern
  const meshes = [body, ore, cover].map((p) => makePiece(Float64Array.from(p.pos.data), Uint32Array.from(p.idx.data), 'mesh'));
  const boxes = hangingBoxes(), hits = { seal: [0, 0, 0], tag: [0, 0, 0], post: [0, 0, 0], corner: [0, 0, 0] };
  let postOnWood = 0, postOnIron = 0, woodOut = 0;
  for (const { hanging, box } of boxes)
    meshes.forEach((mesh, k) => {
      const h = boxHits(box, mesh);
      if (!h.length) return;
      if (h[0] === 'corner') hits.corner[k]++;
      else hits[hanging][k]++;
      // the post comes down through the top course of the front wall and its cap rail: every triangle of the body
      // it meets must be that wood (within the lean of the wall and the lip of the cap), never an iron plate
      if (hanging === 'post' && k === 0)
        for (const t of h) {
          if (t === 'corner') continue;
          for (const v of [0, 1, 2]) {
            const [x, y, z] = P3(mesh.points, mesh.tris[t * 3 + v]);
            (woodOut = Math.max(woodOut, z - zOut(y)));
          }
          woodOut <= 0.009 ? postOnWood++ : postOnIron++;
        }
    });
  m.hangings = { boxes: boxes.length, hits, postOnWood, postOnIron };
  add('the court seal the game hangs in front of the cart touches none of the three parts', hits.seal.every((v) => v === 0), `${boxes.filter((b) => b.hanging === 'seal').length} boxes around the seal, ${hits.seal.join(' / ')} triangles met in body, ore, cover`);
  add('the shift tag and its lantern touch none of the three parts', hits.tag.every((v) => v === 0) && hits.corner.every((v) => v === 0), `${boxes.filter((b) => b.hanging === 'tag').length} boxes around the tag, ${hits.tag.join(' / ')} triangles met`);
  add("the tag's post passes only through the top course of the front wall and its cap rail, and touches neither the ore nor the cover nor the socket", postOnWood > 0 && postOnIron === 0 && hits.post[1] === 0 && hits.post[2] === 0, `${postOnWood} triangles of wood met, at most ${mm(woodOut)} outside the wall's plane; ${postOnIron} triangles of iron, ${hits.post[1]} of the ore, ${hits.post[2]} of the cover`);
  let front = -Infinity;
  const tag = boundsOf(new Float32Array(boxes.filter((b) => b.hanging === 'tag').flatMap((b) => [b.box[0], b.box[1], b.box[2], b.box[3], b.box[4], b.box[5]])));
  for (let i = 0; i < body.pos.data.length / 3; i++) {
    const [x, y, z] = P3(body.pos.data, i);
    if (Math.abs(x) <= tag.max[0] && y >= tag.min[1] && y <= tag.max[1]) front = Math.max(front, z);
  }
  m.frontGap = +(tag.min[2] - front).toFixed(4);
  add('the front is kept clear under the tag: the cart stays at least 4 mm behind it', tag.min[2] - front >= TOLERANCE.hangingGap, `cart at most z ${f4(front)} within the tag's outline, tag from z ${f4(tag.min[2])}: ${mm(tag.min[2] - front)}`);
  // the socket: iron plates standing proud of the front wall round the foot of the post
  const proud = [];
  for (let i = 0; i < body.pos.data.length / 3; i++) {
    const [x, y, z] = P3(body.pos.data, i);
    if (x >= 0.56 && x <= 0.652 && y >= 0.75 && y <= 0.86 && z > zOut(y) + 0.004) proud.push([x, y, z]);
  }
  const socketBox = boundsOf(new Float32Array(proud.flat())), socketFloor = Math.max(0, ...proud.filter((q) => q[1] < post.yBottom && q[2] < zOut(q[1]) + 0.0095).map((q) => q[1]));
  m.socket = { corners: proud.length, box: socketBox.min.map(f4).concat(socketBox.max.map(f4)), floor: +socketFloor.toFixed(4), under: +(post.yBottom - socketFloor).toFixed(4) };
  add('an iron socket stands proud of the front wall round the foot of the post: wider than it on both sides, up to the top course, its front beyond the post, and its floor 15–30 mm under the post', proud.length >= 40 && socketBox.min[0] <= post.x[0] - 0.004 && socketBox.max[0] >= post.x[1] + 0.004 && socketBox.max[1] >= T.wallTop - 0.003 && socketBox.max[2] >= post.z[1] + 0.003 && socketFloor >= 0.75 && post.yBottom - socketFloor >= 0.015 && post.yBottom - socketFloor <= 0.03, `${proud.length} corners from ${socketBox.min.map(f3).join(', ')} to ${socketBox.max.map(f3).join(', ')}; floor at y ${f4(socketFloor)}, ${mm(post.yBottom - socketFloor)} under the post`);
}

// ---- the other three against what the task asks
function groundProps(name, glb, add, m) {
  const prim = glb.meshes[0].primitives[0], spec = SPECS[name], size = m.bbox.max.map((v, k) => v - m.bbox.min[k]);
  const low = spec.size.map((v) => v * (1 - spec.range)), high = spec.size.map((v) => v * (1 + spec.range));
  add(`about ${spec.size.join(' × ')} m (X × Y × Z), within ${(spec.range * 100).toFixed(0)}% of it`, size.every((v, k) => v >= low[k] && v <= high[k]), `${size.map(f3).join(' × ')} from ${m.bbox.min.map(f3).join(', ')}`);
  add('stands on the ground: nothing below y = 0, and the lowest vertices are at 0', Math.abs(m.bbox.min[1]) < 1e-6, `lowest y ${f4(m.bbox.min[1])}`);
  const pieces = components(Float64Array.from(prim.pos.data), Uint32Array.from(prim.idx.data));
  m.pieces = pieces.length;
  m.grounded = pieces.filter((p) => Math.abs(p.min[1]) < 1e-5).length;
  return pieces;
}
function coalChecks(pieces, add, m) {
  const big = pieces.filter((p) => Math.max(p.size[0], p.size[2]) >= 0.2), small = pieces.filter((p) => Math.max(p.size[0], p.size[1], p.size[2]) <= 0.12);
  const prim = SPECS.coal_pile;
  let cx = 0, cz = 0, n = 0;
  for (const p of pieces) for (let i = 0; i < p.points.length; i += 3) (cx += p.points[i]), (cz += p.points[i + 2]), (n++);
  const off = [cx / n - (m.bbox.min[0] + m.bbox.max[0]) / 2, cz / n - (m.bbox.min[2] + m.bbox.max[2]) / 2];
  m.coal = { lumps: big.length, small: small.length, eccentric: off.map((v) => +v.toFixed(3)) };
  add('low: half as high as it is long', m.bbox.max[1] <= (m.bbox.max[0] - m.bbox.min[0]) * 0.5, `height ${f3(m.bbox.max[1])}, length ${f3(m.bbox.max[0] - m.bbox.min[0])}`);
  add('off-centre: the mass lies to one side of the footprint', Math.hypot(...off) >= 0.03, `centre of mass ${off.map(f3).join(', ')} from the middle`);
  add('a few big lumps make the outline, small pieces lie round the foot', big.length >= 5 && small.length >= 8 && pieces.length >= 20, `${big.length} big lumps, ${small.length} small pieces, ${pieces.length} closed shells`);
  add('more than half of the shells reach the ground', m.grounded >= Math.ceil(pieces.length * 0.5), `${m.grounded} of ${pieces.length} on the ground`);
}
function ingotChecks(pieces, add, m) {
  const L = 0.36, W = 0.115, Hh = 0.115;
  const bars = pieces.map((p) => {
    const top = [], bottom = [];
    for (let i = 0; i < p.points.length; i += 3) {
      const [x, y, z] = [p.points[i], p.points[i + 1], p.points[i + 2]];
      if (y > p.max[1] - 0.004) top.push(z);
      if (y < p.min[1] + 0.004) bottom.push(z);
    }
    return { p, top: Math.max(...top) - Math.min(...top), bottom: Math.max(...bottom) - Math.min(...bottom) };
  });
  add('eighteen bars, each a closed shell 0.36 m long and about 0.115 m across and high, lying along X', bars.length === 18 && bars.every(({ p }) => Math.abs(p.size[0] - L) < 0.004 && Math.abs(p.size[2] - W) < 0.004 && Math.abs(p.size[1] - Hh) < 0.004), bars.map(({ p }) => p.size.map(f3).join('×')).slice(0, 3).join(' '));
  add('narrow at the bottom: every bar is 12–22 mm wider across the top than across the bottom', bars.every(({ top, bottom }) => top - bottom >= 0.012 && top - bottom <= 0.022), bars.map(({ top, bottom }) => mm(top - bottom)).filter((v, i, a) => a.indexOf(v) === i).join(' '));
  const layer = (lo, hi) => bars.filter(({ p }) => p.min[1] >= lo - 1e-5 && p.min[1] <= hi + 1e-5);
  const layers = [layer(0, 0), layer(0.1, 0.13), layer(0.205, 0.25)];
  // the rows of a course (bars side by side across z, found by clustering) and their joints: where one bar
  // ends and the next begins
  const rowsOf = (list) => {
    const rows = [];
    for (const { p } of [...list].sort((x, y) => (x.p.min[2] + x.p.max[2]) / 2 - (y.p.min[2] + y.p.max[2]) / 2)) {
      const row = rows[rows.length - 1];
      if (row && Math.abs((p.min[2] + p.max[2]) / 2 - row.c) < 0.03) (row.bars.push(p), (row.c = row.bars.reduce((t, q) => t + (q.min[2] + q.max[2]) / 2, 0) / row.bars.length));
      else rows.push({ c: (p.min[2] + p.max[2]) / 2, bars: [p] });
    }
    return rows.map((row) => row.bars.sort((x, y) => x.min[0] - y.min[0]));
  };
  const joints = (list) => rowsOf(list).flatMap((row) => row.slice(1).map((b, i) => (row[i].max[0] + b.min[0]) / 2));
  const j = layers.map(joints), staggered = (a, b) => a.length > 0 && b.length > 0 && a.every((v) => b.every((w) => Math.abs(v - w) >= 0.03));
  // an upper bar lies across at least two bars of the course below, and neither of its ends hangs over a joint
  const bridges = (k) =>
    layers[k].every(({ p }) => {
      const under = layers[k - 1].filter(({ p: q }) => Math.min(p.max[0], q.max[0]) - Math.max(p.min[0], q.min[0]) >= 0.03 && Math.min(p.max[2], q.max[2]) - Math.max(p.min[2], q.min[2]) >= 0.02);
      return under.length >= 2 && j[k - 1].every((x) => Math.abs(x - p.min[0]) >= 0.02 && Math.abs(x - p.max[0]) >= 0.02);
    });
  m.ingots = { layers: layers.map((l) => l.length), rows: layers.map((l) => rowsOf(l).length), joints: j.map((l) => l.map((v) => +v.toFixed(3))) };
  add('three courses of eight, six and four bars, the upper ones resting on those below', layers.map((l) => l.length).join('/') === '8/6/4' && m.grounded === 8, `${layers.map((l) => l.length).join(' / ')} in the courses from the ground up, ${m.grounded} bars on the ground`);
  add('the joints of one course do not line up with those of the course above or below', staggered(j[0], j[1]) && staggered(j[1], j[2]), 'joints at ' + j.map((l) => l.map((v) => v.toFixed(2)).join(', ')).join(' | '));
  add('every bar of an upper course lies across at least two bars below it, with neither end over a joint', bridges(1) && bridges(2), `${layers[1].length + layers[2].length} bars over joints at ${j.map((l) => l.map((v) => v.toFixed(2)).join(', ')).join(' | ')}`);
}
function rackChecks(pieces, add, m) {
  const prim = glbPrim(m);
  add('stands on its four feet', m.grounded === 4, `${m.grounded} shells on the ground`);
  // the triangles of the mesh that lie wholly inside a box
  const trisIn = (x0, x1, y0, y1, z0, z1) => { let n = 0; for (let t = 0; t < prim.idx.data.length; t += 3) if ([0, 1, 2].every((k) => { const [x, y, z] = P3(prim.pos.data, prim.idx.data[t + k]); return x >= x0 && x <= x1 && y >= y0 && y <= y1 && z >= z0 && z <= z1; })) n++; return n; };
  const pegs = [-0.36, -0.216, -0.072, 0.072, 0.216, 0.36].map((x) => trisIn(x - 0.014, x + 0.014, 0.945, 0.975, RACK.beam.depth / 2 - 0.005, RACK.beam.depth / 2 + 0.03));
  add('six pegs under the beam', pegs.every((n) => n >= 8), pegs.map((n) => n + ' triangles').join(', '));
  const mesh = makePiece(Float64Array.from(prim.pos.data), Uint32Array.from(prim.idx.data), 'mesh');
  const empty = boxHits([-0.072 - 0.03, 0.8, RACK.beam.depth / 2 + 0.003, -0.072 + 0.03, 0.945, RACK.beam.depth / 2 + 0.11], mesh);
  add('the peg next to the middle on the left is left empty', empty.length === 0, empty.length + ' triangles in front of it');
}
function glbPrim(m) {
  return m._prim;
}

// ---- how the parts fit together, from the source (the GLBs are shown below to be what the source writes)
// Joins corners the helpers wrote twice within a couple of micrometres of each other, as the build's own welding
// does, so that a shell comes out as the closed pieces it really is.
function welded(points, eps = 2e-6) {
  const out = Float64Array.from(points), n = out.length / 3, cell = 2 * eps, grid = new Map(), parent = Int32Array.from({ length: n }, (_, i) => i);
  const find = (i) => {
    while (parent[i] !== i) (parent[i] = parent[parent[i]]), (i = parent[i]);
    return i;
  };
  for (let i = 0; i < n; i++) {
    const c = [Math.floor(out[i * 3] / cell), Math.floor(out[i * 3 + 1] / cell), Math.floor(out[i * 3 + 2] / cell)];
    for (let dx = -1; dx <= 1; dx++)
      for (let dy = -1; dy <= 1; dy++)
        for (let dz = -1; dz <= 1; dz++)
          for (const j of grid.get(c[0] + dx + ',' + (c[1] + dy) + ',' + (c[2] + dz)) ?? [])
            if (Math.hypot(out[i * 3] - out[j * 3], out[i * 3 + 1] - out[j * 3 + 1], out[i * 3 + 2] - out[j * 3 + 2]) <= eps) parent[find(i)] = find(j);
    const k = c.join(',');
    if (!grid.has(k)) grid.set(k, []);
    grid.get(k).push(i);
  }
  const mean = new Map();
  for (let i = 0; i < n; i++) {
    const r = find(i), m = mean.get(r) ?? { p: [0, 0, 0], k: 0 };
    (m.p[0] += out[i * 3]), (m.p[1] += out[i * 3 + 1]), (m.p[2] += out[i * 3 + 2]), m.k++;
    mean.set(r, m);
  }
  for (let i = 0; i < n; i++) {
    const m = mean.get(find(i));
    for (let k = 0; k < 3; k++) out[i * 3 + k] = m.p[k] / m.k;
  }
  return out;
}
function piecesOf(shells) {
  const out = [];
  for (const shell of shells) {
    const { points, tris } = shellMesh(shell);
    const parts = components(welded(points), tris);
    parts.forEach((piece, k) => out.push({ ...piece, name: shell.name + (parts.length > 1 ? '#' + k : '') }));
  }
  return out;
}
const hullPoints = (piece) => Array.from(piece.hull.verts).map((i) => P3(piece.points, i));
const dot3 = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
// The corners of a that lie inside b, and how far in.
function sunk(a, b) {
  const out = [];
  for (let i = 0; i < a.points.length / 3; i++) {
    const p = P3(a.points, i);
    if (p[0] < b.min[0] || p[0] > b.max[0] || p[1] < b.min[1] || p[1] > b.max[1] || p[2] < b.min[2] || p[2] > b.max[2]) continue;
    if (pointInside(b, p)) out.push({ p, depth: distanceToSurface(b, p) });
  }
  return out;
}
// Where the surface of one piece passes through that of the other: every edge of each against the triangles of
// the other (Möller–Trumbore). `t` is how far along its edge a crossing lies: one within a thousandth of either
// end is a corner lying on the other's surface, not a crossing.
function crossings(a, b) {
  const out = [];
  const one = (from, to, side) => {
    for (const [u, v] of edgesOf(from)) {
      const p0 = P3(from.points, u), p1 = P3(from.points, v), d = [p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2]];
      for (let t = 0; t < to.tris.length / 3; t++) {
        const A = P3(to.points, to.tris[t * 3]), B = P3(to.points, to.tris[t * 3 + 1]), C = P3(to.points, to.tris[t * 3 + 2]);
        const e1 = [B[0] - A[0], B[1] - A[1], B[2] - A[2]], e2 = [C[0] - A[0], C[1] - A[1], C[2] - A[2]];
        const h = [d[1] * e2[2] - d[2] * e2[1], d[2] * e2[0] - d[0] * e2[2], d[0] * e2[1] - d[1] * e2[0]];
        const det = e1[0] * h[0] + e1[1] * h[1] + e1[2] * h[2];
        if (Math.abs(det) < 1e-14) continue;
        const f = 1 / det, s = [p0[0] - A[0], p0[1] - A[1], p0[2] - A[2]], u1 = f * (s[0] * h[0] + s[1] * h[1] + s[2] * h[2]);
        if (u1 < -1e-9 || u1 > 1 + 1e-9) continue;
        const q = [s[1] * e1[2] - s[2] * e1[1], s[2] * e1[0] - s[0] * e1[2], s[0] * e1[1] - s[1] * e1[0]], v1 = f * (d[0] * q[0] + d[1] * q[1] + d[2] * q[2]);
        if (v1 < -1e-9 || u1 + v1 > 1 + 1e-9) continue;
        const dist = f * (e2[0] * q[0] + e2[1] * q[1] + e2[2] * q[2]);
        // only an edge whose ends lie on opposite sides of the face's plane crosses it: one lying in that plane
        // (two surfaces resting on each other) does not
        const nn = [e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0]], l = Math.hypot(...nn);
        const before = (nn[0] * s[0] + nn[1] * s[1] + nn[2] * s[2]) / l, after = before + (nn[0] * d[0] + nn[1] * d[1] + nn[2] * d[2]) / l;
        if (dist > 1e-9 && dist < 1 - 1e-9 && before * after < 0 && Math.min(Math.abs(before), Math.abs(after)) > 1e-7) out.push({ p: p0.map((x, k) => x + d[k] * dist), t: dist, side, edge: side + ':' + u + '-' + v });
      }
    }
  };
  (one(a, b, 'a'), one(b, a, 'b'));
  return out;
}
const strict = (list) => list.filter((c) => c.t > 1e-3 && c.t < 1 - 1e-3);
// Whether a declared join is the kind it says it is. `a` is the piece that goes into `b`.
//   rooted: corners of a are inside b, none of them deeper than 6 cm, and none of a comes out of the far side
//   through: a is long where b is short; it reaches beyond b at both ends along that direction, and while it is
//            within b's reach it stays inside b or on its surface
//   under:   where their surfaces cross lies inside a third piece (the beam over the feet, the collar over the bars)
function joinIsKind(a, b, join, all) {
  const vertsOf = (p) => Array.from({ length: p.points.length / 3 }, (_, i) => P3(p.points, i));
  const inside = sunk(a, b), deepest = Math.max(0, ...inside.map((q) => q.depth)), pts = strict(crossings(a, b)).map((c) => c.p);
  if (join.kind === 'under') {
    if (!pts.length) return { ok: false, why: 'their surfaces do not cross' };
    const covers = all.filter((p) => p !== a && p !== b && join.under.test(p.name)), out = pts.filter((q) => !covers.some((p) => pointInside(p, q))).length;
    return out === 0 ? { ok: true, why: `inside ${covers.map((p) => p.name).join('+')}` } : { ok: false, why: `${out} of ${pts.length} crossing points outside the ${join.under.source}` };
  }
  if (!inside.length && !pts.length) return { ok: false, why: 'it neither has a corner inside the other nor crosses its surface' };
  const A = vertsOf(a), outside = A.filter((q) => !pointInside(b, q)), B = hullPoints(b);
  const mean = (l) => [0, 1, 2].map((k) => l.reduce((t, p) => t + p[k], 0) / l.length);
  const extent = (l, n) => {
    const p = l.map((q) => dot3(n, q));
    return Math.max(...p) - Math.min(...p);
  };
  if (join.kind === 'through') {
    let best = null;
    for (const n of [...b.planes.map((q) => q.n), ...b.dirs, [1, 0, 0], [0, 1, 0], [0, 0, 1]]) {
      const eb = extent(B, n), ea = extent(A, n), ratio = ea / Math.max(eb, 1e-4);
      if (!best || ratio > best.ratio) best = { n, eb, ea, ratio };
    }
    const pa = A.map((q) => dot3(best.n, q)), pb = B.map((q) => dot3(best.n, q)), lo = Math.min(...pb), hi = Math.max(...pb);
    const before = pa.filter((v) => v < lo - 0.001).length, after = pa.filter((v) => v > hi + 0.001).length;
    let bulge = 0;
    for (const q of A) {
      const v = dot3(best.n, q);
      if (v < lo + 0.0005 || v > hi - 0.0005 || pointInside(b, q)) continue;
      bulge = Math.max(bulge, distanceToSurface(b, q));
    }
    return before > 0 && after > 0 && bulge <= 0.001 ? { ok: true, why: `through ${mm(best.eb)}, ${before} corners before and ${after} after` } : { ok: false, why: `${before} corners before and ${after} after; stands ${mm(bulge)} out of its side` };
  }
  const c = mean(inside.length ? inside.map((q) => q.p) : pts), o = mean(outside.length ? outside : A);
  let n = [o[0] - c[0], o[1] - c[1], o[2] - c[2]];
  const l = Math.hypot(...n);
  n = l > 1e-9 ? n.map((v) => v / l) : [0, 1, 0];
  const far = Math.min(...B.map((q) => dot3(n, q))), beyond = outside.filter((q) => dot3(n, q) < far - 1e-4).length;
  return beyond === 0 && deepest <= 0.06 ? { ok: true, why: `goes in ${mm(deepest)} and stays` } : { ok: false, why: `${beyond} corners out of the far side, deepest ${mm(deepest)}` };
}
// What a piece rests on: its corners and the middles of its edges with the floor or the top of another piece
// right beneath them (a face that looks up, within `reach`).
function contacts(piece, others, floorY, reach = 0.0008) {
  const pts = [];
  for (let i = 0; i < piece.points.length / 3; i++) pts.push(P3(piece.points, i));
  for (const [u, v] of edgesOf(piece)) pts.push([0, 1, 2].map((k) => (piece.points[u * 3 + k] + piece.points[v * 3 + k]) / 2));
  const out = [];
  for (const p of pts) {
    if (floorY !== null && Math.abs(p[1] - floorY) <= reach) {
      out.push({ p, on: 'floor' });
      continue;
    }
    for (const s of others) {
      if (s === piece || p[0] < s.min[0] || p[0] > s.max[0] || p[2] < s.min[2] || p[2] > s.max[2] || p[1] < s.min[1] - reach || p[1] > s.max[1] + reach) continue;
      const h = rayHits(s.points, s.tris, [p[0], p[1] + 1e-4, p[2]], DOWN);
      if (h.length && h[0].side === 1 && h[0].t - 1e-4 <= reach) {
        out.push({ p, on: s.name });
        break;
      }
    }
  }
  return out;
}
// The largest triangle any three of the points span: how spread the support is.
function spread(pts) {
  let best = 0;
  for (let i = 0; i < pts.length; i++)
    for (let j = i + 1; j < pts.length; j++)
      for (let k = j + 1; k < pts.length; k++) {
        const u = [pts[j][0] - pts[i][0], pts[j][1] - pts[i][1], pts[j][2] - pts[i][2]], v = [pts[k][0] - pts[i][0], pts[k][1] - pts[i][1], pts[k][2] - pts[i][2]];
        best = Math.max(best, Math.hypot(u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]) / 2);
      }
  return best;
}
// Everything about how one set of pieces holds together: what passes through what, whether that is where a
// join is declared, and whether every piece is held up by the floor, directly or through the others.
function assembly(label, pieces, { floorOf = () => 0, restOf = (p) => p.min[1], joins = [], add }) {
  const parent = pieces.map((_, i) => i);
  const find = (i) => {
    while (parent[i] !== i) (parent[i] = parent[parent[i]]), (i = parent[i]);
    return i;
  };
  const undeclared = [], bad = [], joined = [], touching = [], links = [];
  for (let i = 0; i < pieces.length; i++)
    for (let j = i + 1; j < pieces.length; j++) {
      const a = pieces[i], b = pieces[j];
      if (a.max[0] < b.min[0] - 0.001 || b.max[0] < a.min[0] - 0.001 || a.max[1] < b.min[1] - 0.001 || b.max[1] < a.min[1] - 0.001 || a.max[2] < b.min[2] - 0.001 || b.max[2] < a.min[2] - 0.001) continue;
      const d = overlap(a, b);
      if (d <= -TOLERANCE.touch) continue;
      const link = () => (parent[find(i)] = find(j));
      const cross = strict(crossings(a, b)), depth = Math.max(0, ...sunk(a, b).map((q) => q.depth), ...sunk(b, a).map((q) => q.depth));
      // an edge that goes in one side of the other piece and comes out again passes through it whatever its
      // corners say; a corner of one buried more than a hair in the other does too
      // ... but only through more than a hair: an edge of a bar lying on another can dip into it and out again
      // where that one's face is not quite flat
      const byEdge = new Map();
      for (const c of cross) byEdge.set(c.edge, [...(byEdge.get(c.edge) ?? []), c]);
      const passing = [...byEdge.values()].some((list) => {
        if (list.length < 2) return false;
        const mid = [0, 1, 2].map((k) => list.reduce((t, c) => t + c.p[k], 0) / list.length), other = list[0].side === 'a' ? b : a;
        return pointInside(other, mid) && distanceToSurface(other, mid) > TOLERANCE.overlap;
      });
      if (!passing && depth <= TOLERANCE.overlap) {
        // the surfaces only meet, or the hulls overlap and the surfaces do not (a ring's hull holds what passes
        // through its hole): they touch when the surfaces are within a hair of each other
        const gap = depth > 0 || cross.length || d <= TOLERANCE.overlap ? 0 : surfaceGap(a, b);
        if (DEBUG.test(a.name) || DEBUG.test(b.name)) console.log(`  touching? ${a.name} × ${b.name}: hulls ${d.toFixed(5)}, ${cross.length} crossings, ${mm(depth)} deep, gap ${gap.toFixed(5)} -> ${gap <= TOLERANCE.touch ? 'touching' : 'apart'}`);
        if (gap <= TOLERANCE.touch) (touching.push([a, b]), link(), links.push([a, b]));
        continue;
      }
      if (DEBUG.test(a.name) || DEBUG.test(b.name)) console.log(`  pair ${a.name} × ${b.name}: hulls ${d.toFixed(5)}, ${cross.length} crossings, ${mm(depth)} deep, ${passing ? 'passing' : 'not passing'}, surfaces ${surfaceGap(a, b).toFixed(5)} apart`);
      const rule = joins.find((r) => (r.kind === 'under' ? r.a.test(a.name) && r.b.test(b.name) : (r.a.test(a.name) && r.b.test(b.name)) || (r.a.test(b.name) && r.b.test(a.name))));
      if (!rule) {
        undeclared.push(`${a.name} × ${b.name}, ${cross.length} crossings, ${mm(depth)} deep`);
        continue;
      }
      const [x, y] = rule.a.test(a.name) && rule.b.test(b.name) ? [a, b] : [b, a];
      const verdict = joinIsKind(x, y, rule, pieces);
      (verdict.ok ? joined : bad).push(`${x.name} into ${y.name} (${rule.kind}): ${verdict.why}`);
      (link(), links.push([a, b]));
    }
  const roots = new Set();
  pieces.forEach((p, i) => {
    const f = floorOf(p);
    if (f !== null && Math.abs(restOf(p) - f) <= 0.0005) roots.add(find(i));
  });
  const floating = pieces.filter((_, i) => !roots.has(find(i)));
  const count = (list) => Object.entries(list.reduce((m, s) => ((m[kindOf(s)] = (m[kindOf(s)] ?? 0) + 1), m), {})).map(([k, v]) => k + '×' + v).join(', ');
  const nearest = (p) => {
    let best = null;
    for (const q of pieces) {
      if (q === p) continue;
      const d = overlap(p, q);
      if (!best || d > best.d) best = { q, d };
    }
    return `${mm(-best.d)} from ${best.q.name}`;
  };
  add(`${label}: no piece passes through another except where a join is declared`, undeclared.length === 0, undeclared.length ? undeclared.slice(0, 12).join('; ') + (undeclared.length > 12 ? ' …' : '') : `${pieces.length} pieces, ${touching.length} pairs touching, ${joined.length} declared joins`);
  add(`${label}: every declared join is of its kind (rooted, through, or hidden under a third piece)`, bad.length === 0 && (joined.length > 0 || joins.length === 0), bad.length ? bad.slice(0, 10).join('; ') : count(joined) || 'no joins declared');
  add(`${label}: nothing floats: every piece is held by the floor or by what stands on it`, floating.length === 0, floating.length ? floating.slice(0, 8).map((p) => p.name + ' (' + nearest(p) + ')').join('; ') + (floating.length > 8 ? ' …' : '') : `${pieces.length} pieces joined to the floor`);
  return { touching, joined, floating, links };
}
// What is stacked does not hang in the air: every piece off the floor touches something beneath it (a piece it
// rests on, their nearest point at least 5 mm under the piece's middle), and how many rest on two.
function stability(label, pieces, floorOf, links, add) {
  const weak = [], centre = (p) => [0, 1, 2].map((k) => Array.from({ length: p.points.length / 3 }, (_, i) => p.points[k + i * 3]).reduce((t, v) => t + v, 0) / (p.points.length / 3));
  let onOne = 0, onTwo = 0;
  for (const piece of pieces) {
    if (Math.abs(piece.min[1] - floorOf(piece)) <= 0.0005) continue;
    const c = centre(piece);
    // of the pieces that touch it, those whose surface comes closest to one of its corners under its middle
    const samples = [];
    for (let i = 0; i < piece.points.length / 3; i++) samples.push(P3(piece.points, i));
    for (let t = 0; t < piece.tris.length / 3; t++)
      for (let k = 0; k < 3; k++) {
        const p = P3(piece.points, piece.tris[t * 3 + k]), r = P3(piece.points, piece.tris[t * 3 + ((k + 1) % 3)]);
        samples.push([(p[0] + r[0]) / 2, (p[1] + r[1]) / 2, (p[2] + r[2]) / 2]);
      }
    const under = links
      .filter(([a, b]) => a === piece || b === piece)
      .map(([a, b]) => (a === piece ? b : a))
      .filter((q) => {
        let best = Infinity, low = Infinity;
        for (const p of samples) {
          const d = distanceToSurface(q, p);
          if (d < best) (best = d), (low = p[1] - c[1]);
        }
        if (DEBUG.test(piece.name) || DEBUG.test(q.name)) console.log(`  holder ${piece.name} on ${q.name}: nearest point ${best.toFixed(6)} away, ${low >= 0 ? 'above' : 'below'} its middle by ${mm(Math.abs(low))}`);
        // the pair is known to touch; the nearest of these samples says where, well enough to tell a seat from a
        // lean: the contact lies in the lower half of the piece, at least 5 mm under its middle
        return best <= 0.004 && low <= -0.005;
      });
    if (DEBUG.test(piece.name)) console.log(`  rest ${piece.name}: neighbours ${links.filter(([a, b]) => a === piece || b === piece).map(([a, b]) => (a === piece ? b.name : a.name)).join(',')} -> under ${under.map((q) => q.name).join(',')}`);
    if (!under.length) weak.push(piece.name);
    else if (under.length === 1) onOne++;
    else onTwo++;
  }
  add(`${label}: nothing hangs in the air: every piece off the floor rests on something beneath it`, weak.length === 0, weak.length ? weak.slice(0, 10).join(', ') + (weak.length > 10 ? ' …' : '') : `${onTwo} rest on two or more pieces, ${onOne} on one`);
}
// Everything the checks say about one GLB file.
async function inspect(name, file) {
  const results = [], m = {};
  const add = (label, pass, detail = '') => results.push({ name: `${name}: ${label}`, pass, detail });
  let glb;
  try {
    glb = await readGlb(file);
  } catch (e) {
    add('readable as a GLB with embedded textures', false, e.message);
    return { results, measures: m };
  }
  add('readable as a GLB with embedded textures', true);
  structure(name, glb, add, m);
  const prims = glb.meshes.map((mesh) => mesh.primitives[0]);
  if (!prims.every(Boolean)) {
    add('every mesh has a primitive', false);
    return { results, measures: m };
  }
  prims.forEach((prim, i) => geometry(glb.meshes[i].name, prim, add, m));
  if (!m.bbox) {
    add('shape and textures could be checked', false, 'not with coordinates that are not all finite');
    return { results, measures: m };
  }
  m.shellCounts = prims.map((prim) => components(Float64Array.from(prim.pos.data), Uint32Array.from(prim.idx.data)).length);
  await textureChecks(name, glb, prims, add, m);
  if (name === 'ore_cart' && prims.length === 3) cartChecks(glb, add, m);
  else if (name === 'coal_pile') coalChecks(groundProps(name, glb, add, m), add, m);
  else if (name === 'iron_ingots') ingotChecks(groundProps(name, glb, add, m), add, m);
  else if (name === 'forge_tool_rack') {
    m._prim = prims[0];
    rackChecks(groundProps(name, glb, add, m), add, m);
  }
  return { results, measures: m };
}

// The same file through glTF-Transform, a parser that shares nothing with the tools.
async function independent(file) {
  const { NodeIO } = require('@gltf-transform/core');
  const io = new NodeIO();
  try {
    io.registerExtensions(require('@gltf-transform/extensions').ALL_EXTENSIONS);
  } catch {
    // without the extensions package the specular extension is left unread; the rest is the same
  }
  const doc = await io.read(file);
  const root = doc.getRoot(), nodes = root.listNodes(), scene = root.listScenes()[0], top = scene?.listChildren() ?? [], node = top[0], prims = root.listMeshes().map((mesh) => mesh.listPrimitives()[0]), mat = root.listMaterials()[0];
  const min = [Infinity, Infinity, Infinity], max = [-Infinity, -Infinity, -Infinity];
  let vertices = 0, triangles = 0;
  for (const prim of prims) {
    const attribute = prim.getAttribute('POSITION');
    vertices += attribute.getCount();
    triangles += prim.getIndices().getCount() / 3;
    attribute.getMin([]).forEach((v, k) => (min[k] = Math.min(min[k], v)));
    attribute.getMax([]).forEach((v, k) => (max[k] = Math.max(max[k], v)));
  }
  const clean = (n) => n.getTranslation().every((v) => v === 0) && n.getScale().every((v) => v === 1) && n.getRotation().every((v, k) => v === [0, 0, 0, 1][k]) && n.getExtension('KHR_lights_punctual') === null && n.getCamera() === null && n.getSkin() === null;
  return {
    nodes: nodes.length, scenes: root.listScenes().length, meshes: root.listMeshes().length, materials: root.listMaterials().length, textures: root.listTextures().length, animations: root.listAnimations().length, cameras: root.listCameras().length, skins: root.listSkins().length,
    names: nodes.map((n) => n.getName() + (n.listChildren().length ? '[' + n.listChildren().map((c) => c.getName()).join(',') + ']' : '')).join(' '),
    transforms: nodes.every(clean) && top.length === 1, mode: prims.every((p) => p.getMode() === 4), vertices, triangles,
    min: min.map((v) => +v.toFixed(4)), max: max.map((v) => +v.toFixed(4)),
    emissive: mat?.getEmissiveFactor(), doubleSided: mat?.getDoubleSided(), alphaMode: mat?.getAlphaMode(), specular: mat?.getExtension('KHR_materials_specular')?.getSpecularFactor() ?? null,
    extensionsUsed: root.listExtensionsUsed().map((e) => e.extensionName), images: root.listTextures().map((t) => [t.getMimeType(), t.getSize(), t.getImage()?.length ?? 0]),
  };
}

// ---- broken copies of the delivered files
function partsOf(bytes) {
  let offset = 12, json = null, bin = null;
  while (offset < bytes.length) {
    const length = bytes.readUInt32LE(offset), type = bytes.readUInt32LE(offset + 4);
    const data = Buffer.from(bytes.subarray(offset + 8, offset + 8 + length));
    if (type === 0x4e4f534a) json = JSON.parse(data.toString('utf8'));
    else if (type === 0x004e4942) bin = data;
    offset += 8 + length;
  }
  if (!json || !bin) throw new Error('not a GLB with two chunks');
  return { json, bin };
}
const COMPONENTS = { SCALAR: 1, VEC2: 2, VEC3: 3 };
function where(parts, index) {
  const acc = parts.json.accessors[index], view = parts.json.bufferViews[acc.bufferView];
  return { acc, view, start: (view.byteOffset ?? 0) + (acc.byteOffset ?? 0), n: COMPONENTS[acc.type], size: acc.componentType === 5126 ? 4 : 2 };
}
const dataView = (parts) => new DataView(parts.bin.buffer, parts.bin.byteOffset, parts.bin.byteLength);
function arrays(parts, mesh = 0) {
  const p = parts.json.meshes[mesh].primitives[0];
  const read = (index, Type) => {
    const { acc, start, n, size } = where(parts, index);
    const bytes = parts.bin.subarray(start, start + acc.count * n * size);
    return new Type(bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength));
  };
  const idxType = parts.json.accessors[p.indices].componentType === 5125 ? Uint32Array : Uint16Array;
  return { pos: read(p.attributes.POSITION, Float32Array), nor: read(p.attributes.NORMAL, Float32Array), uv: read(p.attributes.TEXCOORD_0, Float32Array), idx: read(p.indices, idxType) };
}
function repack(parts, replaced) {
  const order = parts.json.bufferViews.map((view, i) => ({ view, i })).sort((a, b) => (a.view.byteOffset ?? 0) - (b.view.byteOffset ?? 0));
  const chunks = [];
  let offset = 0;
  for (const { view, i } of order) {
    const data = replaced.get(i) ?? parts.bin.subarray(view.byteOffset ?? 0, (view.byteOffset ?? 0) + view.byteLength);
    const pad = (4 - offset % 4) % 4;
    if (pad) chunks.push(Buffer.alloc(pad));
    (offset += pad), (view.byteOffset = offset), (view.byteLength = data.length);
    chunks.push(data);
    offset += data.length;
  }
  parts.bin = Buffer.concat(chunks);
  parts.json.buffers[0].byteLength = offset;
}
function putArrays(parts, data, mesh = 0) {
  const p = parts.json.meshes[mesh].primitives[0];
  const accs = [p.attributes.POSITION, p.attributes.NORMAL, p.attributes.TEXCOORD_0, p.indices];
  const lists = [data.pos, data.nor, data.uv, data.idx];
  const replaced = new Map();
  accs.forEach((a, k) => {
    const { acc, view, n } = where(parts, a);
    acc.count = lists[k].length / n;
    replaced.set(parts.json.bufferViews.indexOf(view), Buffer.from(lists[k].buffer, lists[k].byteOffset, lists[k].byteLength));
  });
  const min = [Infinity, Infinity, Infinity], max = [-Infinity, -Infinity, -Infinity];
  for (let i = 0; i < data.pos.length; i++) (min[i % 3] = Math.min(min[i % 3], data.pos[i])), (max[i % 3] = Math.max(max[i % 3], data.pos[i]));
  Object.assign(parts.json.accessors[accs[0]], { min, max });
  Object.assign(parts.json.accessors[accs[3]], { min: [0], max: [data.pos.length / 3 - 1] });
  repack(parts, replaced);
}
// Adds a closed box to a mesh as a shell of its own, its faces wound outwards.
function addBox(parts, [x0, y0, z0], [x1, y1, z1], mesh = 0) {
  const a = arrays(parts, mesh), corners = [[x0, y0, z0], [x1, y0, z0], [x1, y0, z1], [x0, y0, z1], [x0, y1, z0], [x1, y1, z0], [x1, y1, z1], [x0, y1, z1]];
  const pos = [...a.pos], nor = [...a.nor], uv = [...a.uv], idx = [...a.idx];
  const face = (ids, normal) => {
    const first = pos.length / 3;
    for (const id of ids) (pos.push(...corners[id]), nor.push(...normal), uv.push(0.01, 0.01));
    idx.push(first, first + 1, first + 2, first, first + 2, first + 3);
  };
  face([7, 6, 5, 4], [0, 1, 0]);
  face([0, 1, 2, 3], [0, -1, 0]);
  face([3, 2, 6, 7], [0, 0, 1]);
  face([0, 4, 5, 1], [0, 0, -1]);
  face([6, 2, 1, 5], [1, 0, 0]);
  face([3, 7, 4, 0], [-1, 0, 0]);
  putArrays(parts, { pos: Float32Array.from(pos), nor: Float32Array.from(nor), uv: Float32Array.from(uv), idx: (a.idx instanceof Uint32Array ? Uint32Array : Uint16Array).from(idx) }, mesh);
}
const secondMaterial = (p) => {
  p.json.materials.push({ name: 'other' });
  const q = p.json.meshes[0].primitives[0];
  p.json.meshes[0].primitives.push({ ...q, material: 1 });
};

const tmp = await mkdtemp(path.join(tmpdir(), 'yard-props-verify-'));
const measures = {};
try {
  // ---- what is delivered
  section('交付文件');
  const delivered = {};
  for (const name of Object.keys(SPECS)) {
    const file = path.join(propsDir, SPECS[name].file), data = await readFile(file).catch(() => null);
    check(`${rel(file)} exists`, data !== null);
    delivered[name] = { file, data };
  }
  const metaText = await readFile(path.join(propsDir, 'props.json'), 'utf8').catch(() => null);
  let meta = null;
  try {
    meta = metaText ? JSON.parse(metaText) : null;
  } catch {
    meta = null;
  }
  check(`${rel(path.join(propsDir, 'props.json'))} exists and parses`, meta !== null);
  const entries = (await readdir(propsDir).catch(() => [])).sort();
  check('the props directory holds the four GLBs and props.json, nothing else (not even a temporary file a failed build left)', JSON.stringify(entries) === JSON.stringify(['coal_pile.glb', 'forge_tool_rack.glb', 'iron_ingots.glb', 'ore_cart.glb', 'props.json']), entries.join(', '));
  const sheetBytes = await readFile(sheetFile).catch(() => null);
  check(`${rel(sheetFile)} exists`, sheetBytes !== null);
  const recordText = await readFile(record, 'utf8').catch(() => null);
  check(`${rel(record)} exists`, recordText !== null);
  const sources = (await readdir(here)).filter((f) => f.endsWith('.mjs')).sort();
  check('the tools are the expected source files and nothing else', JSON.stringify(sources) === JSON.stringify(SOURCE_FILES), sources.join(', '));
  const bad = sources.filter((f) => spawnSync(process.execPath, ['--check', path.join(here, f)]).status !== 0);
  check('every source file parses', bad.length === 0, bad.join(', ') || sources.length + ' files');

  // ---- reproducible
  section('复现：从源文件重新生成');
  const a = path.join(tmp, 'a'), b = path.join(tmp, 'b'), c = path.join(tmp, 'c');
  const built = {};
  for (const dir of [a, b]) {
    const r = run(build, ['--out', dir]);
    check(`build-props.mjs --out <临时目录>/${path.basename(dir)} succeeds`, r.status === 0, r.status === 0 ? both(r).trim().split('\n')[0] : both(r).trim());
    built[dir] = {};
    for (const name of Object.keys(SPECS)) built[dir][name] = await readFile(path.join(dir, SPECS[name].file)).catch(() => null);
  }
  for (const name of Object.keys(SPECS)) {
    const mine = built[a][name], theirs = built[b][name];
    check(`${SPECS[name].file}: two builds are the same bytes`, mine && theirs && mine.equals(theirs), theirs ? hex(theirs) + ', ' + theirs.length + ' bytes' : 'missing');
    check(`${SPECS[name].file}: the delivered file is what the generator writes today`, delivered[name].data && mine && mine.equals(delivered[name].data), delivered[name].data ? hex(delivered[name].data) : 'missing');
  }
  const metaA = await readFile(path.join(a, 'props.json'), 'utf8').catch(() => null), metaB = await readFile(path.join(b, 'props.json'), 'utf8').catch(() => null);
  check('props.json: two builds are the same, and the same as delivered', metaA && metaA === metaB && metaA === metaText, metaA ? hex(metaA) : 'missing');
  const only = run(build, ['--out', c, '--only', 'ore_cart,iron_ingots']);
  const onlyFiles = (await readdir(c).catch(() => [])).sort();
  check('--only writes just those GLBs, the same bytes, and no props.json', only.status === 0 && JSON.stringify(onlyFiles) === JSON.stringify(['iron_ingots.glb', 'ore_cart.glb']) && (await readFile(path.join(c, 'ore_cart.glb'))).equals(built[a].ore_cart) && (await readFile(path.join(c, 'iron_ingots.glb'))).equals(built[a].iron_ingots), onlyFiles.join(', ') || both(only).trim().split('\n')[0]);

  // ---- the files themselves
  section('GLB 结构、法线、缺面与贴图（自有读取器）');
  for (const name of Object.keys(SPECS)) {
    let found = { results: [{ name: `${name}: its checks ran to the end`, pass: false, detail: 'not run' }], measures: {} };
    try {
      found = await inspect(name, delivered[name].data ? delivered[name].file : path.join(a, SPECS[name].file));
    } catch (e) {
      found.results.push({ name: `${name}: its checks ran to the end`, pass: false, detail: e.stack || e.message });
    }
    report(found.results);
    measures[name] = Object.fromEntries(Object.entries(found.measures).filter(([k]) => !k.startsWith('_')));
  }
  section('独立解析（glTF-Transform）');
  const coreVersion = JSON.parse(await readFile(path.join(repoRoot, 'node_modules', '@gltf-transform', 'core', 'package.json'), 'utf8')).version;
  for (const name of Object.keys(SPECS)) {
    const other = await independent(delivered[name].data ? delivered[name].file : path.join(a, SPECS[name].file)).catch((e) => ({ error: e.message }));
    const mine = measures[name], spec = SPECS[name];
    const flat = other.error ? other : Object.fromEntries(Object.entries(other).map(([k, v]) => [k, JSON.stringify(v)]));
    report([
      { name: `${name}: read by glTF-Transform ${coreVersion}`, pass: !other.error, detail: other.error ?? '' },
      {
        name: `${name}: one scene, ${spec.parts ? 'a root with three named children' : 'one node without a transform'}, ${spec.parts?.length ?? 1} mesh(es), one material, two textures, no animation, camera or skin`,
        pass: !other.error && other.nodes === (spec.parts?.length ?? 1) + (spec.parts ? 1 : 0) && other.scenes === 1 && other.meshes === (spec.parts?.length ?? 1) && other.materials === 1 && other.textures === 2 && other.animations === 0 && other.cameras === 0 && other.skins === 0 && other.transforms && other.names === (spec.parts ? name + '[' + spec.parts.join(',') + '] ' + spec.parts.join(' ') : name),
        detail: other.error ? '' : `${other.nodes} node(s): ${other.names}`,
      },
      { name: `${name}: ${mine.triangles} triangles, ${mine.vertices} vertices, triangles mode`, pass: !other.error && other.mode && mine.triangles > 0 && other.triangles === mine.triangles && other.vertices === mine.vertices, detail: other.error ? '' : `${other.triangles} triangles, ${other.vertices} vertices` },
      {
        name: `${name}: the same bounding box as the vertices give`,
        pass: !other.error && Boolean(mine.bbox) && other.min.every((v, k) => Math.abs(v - mine.bbox.min[k]) <= 5e-5) && other.max.every((v, k) => Math.abs(v - mine.bbox.max[k]) <= 5e-5),
        detail: other.error ? '' : `${other.min.join(', ')} to ${other.max.join(', ')}`,
      },
      {
        name: `${name}: opaque, single sided, no emission, specular ${SPECULAR}, two embedded PNGs of ${spec.atlas.join(' × ')}`,
        pass: !other.error && other.alphaMode === 'OPAQUE' && other.doubleSided === false && flat.emissive === '[0,0,0]' && other.specular === SPECULAR && other.images.length === 2 && other.images.every(([type, [w, h], bytes]) => type === 'image/png' && bytes > 1000 && w === spec.atlas[0] && h === spec.atlas[1]),
        detail: other.error ? '' : `images ${other.images.map(([t, [w, h], bytes]) => `${w}×${h} ${bytes} B`).join(' + ')}`,
      },
      { name: `${name}: glTF-Transform lists KHR_materials_specular as the only extension`, pass: !other.error && JSON.stringify(other.extensionsUsed) === JSON.stringify(['KHR_materials_specular']), detail: other.error ? '' : JSON.stringify(other.extensionsUsed) },
    ]);
  }

  // ---- how the parts fit together, from the source
  section('装配：穿模、悬空与支撑（按源文件逐件检查）');
  const source = {};
  source.coal_pile = piecesOf((await import('./coal-pile.mjs')).buildCoalPile().shells);
  source.iron_ingots = piecesOf((await import('./iron-ingots.mjs')).buildIngots().shells);
  source.forge_tool_rack = piecesOf((await import('./tool-rack.mjs')).buildToolRack().shells);
  const cartParts = (await import('./ore-cart.mjs')).buildCart().parts;
  source.ore_cart = Object.fromEntries(cartParts.map((part) => [part.name, piecesOf(part.shells)]));
  const add = (label, pass, detail) => check(label, pass, detail);
  // the cart stands on the treads of its tyres; the flanges hang lower, down the inside of the rails
  const railFloor = (p) => (/^tyre/.test(p.name) ? CART.rails.topY : null);
  const treadRest = (p) => {
    let low = p.min[1];
    if (/^tyre/.test(p.name)) {
      low = Infinity;
      for (let i = 0; i < p.points.length / 3; i++) {
        const [x, y] = P3(p.points, i);
        if (Math.abs(Math.hypot(x - Math.sign(x) * CART.axle.x, y - CART.axle.y) - CART.wheel.tread) < 5e-4) low = Math.min(low, y);
      }
    }
    return low;
  };
  const assemblyResults = {};
  for (const [name, pieces] of [['coal_pile', source.coal_pile], ['iron_ingots', source.iron_ingots], ['forge_tool_rack', source.forge_tool_rack]]) assemblyResults[name] = assembly(name, pieces, { joins: JOINS[name], add });
  const body = source.ore_cart.CartBody, ore = source.ore_cart.OreLoad, cover = source.ore_cart.DeckCover;
  const cartOptions = { floorOf: railFloor, restOf: treadRest, joins: JOINS.ore_cart, add };
  assemblyResults.sealed = assembly('ore_cart, mine_cleared=false (CartBody + OreLoad)', [...body, ...ore], cartOptions);
  assemblyResults.cleared = assembly('ore_cart, mine_cleared=true (CartBody + DeckCover)', [...body, ...cover], cartOptions);
  measures.assembly = Object.fromEntries(Object.entries(assemblyResults).map(([k, r]) => [k, { touching: r.touching.length, joins: r.joined.length, floating: r.floating.length }]));
  // what is stacked has at least three points under it, spread so that its weight stays inside them
  stability('coal_pile', source.coal_pile, () => 0, assemblyResults.coal_pile.links, add);
  stability('iron_ingots', source.iron_ingots, () => 0, assemblyResults.iron_ingots.links, add);
  stability('OreLoad', ore, () => CART.tub.floorTop, assemblyResults.sealed.links, add);
  // the rack's tools: each hangs on a peg or lies on the shelf, and no two tools are stuck together
  {
    const rack = source.forge_tool_rack, { links } = assemblyResults.forge_tool_rack;
    const isFrame = (p) => /^(beam|leg|brace|shelf)/.test(p.name), isPeg = (p) => /^peg/.test(p.name), tools = rack.filter((p) => !isFrame(p) && !isPeg(p));
    const group = new Map(tools.map((p) => [p, p]));
    const root = (p) => {
      while (group.get(p) !== p) (group.set(p, group.get(group.get(p))), (p = group.get(p)));
      return p;
    };
    for (const [a, b] of links) if (group.has(a) && group.has(b)) group.set(root(a), root(b));
    const groups = new Map();
    for (const p of tools) groups.set(root(p), [...(groups.get(root(p)) ?? []), p]);
    const describe = (g) => countOf(g.map((p) => p.name));
    const unheld = [...groups.values()].filter((g) => !links.some(([a, b]) => (g.includes(a) && (isPeg(b) || /^shelf/.test(b.name))) || (g.includes(b) && (isPeg(a) || /^shelf/.test(a.name)))));
    const pegsUsed = new Set(links.flatMap(([a, b]) => (isPeg(a) && tools.includes(b) ? [a] : isPeg(b) && tools.includes(a) ? [b] : [])));
    measures.rack = { tools: [...groups.values()].map(describe), pegs: rack.filter(isPeg).length, pegsUsed: pegsUsed.size, emptyPegs: rack.filter(isPeg).length - pegsUsed.size };
    check('the rack carries its tools apart from each other: two pairs of tongs, a hanging hammer, a poker, a fire rake, a hammer and a pile of bars on the shelf', groups.size === 7, [...groups.values()].map(describe).join(' | '));
    check('every tool of the rack is held by a peg or lies on the shelf', unheld.length === 0, unheld.length ? unheld.map(describe).join(' | ') : `${tools.length} pieces of tools held`);
    check('five of the six pegs carry a tool and one is left empty', rack.filter(isPeg).length === 6 && pegsUsed.size === 5, `${pegsUsed.size} pegs carry something, ${rack.filter(isPeg).length - pegsUsed.size} free`);
  }

  // ---- quoted against the game, read only
  section('与场景代码的一致（只读）');
  const town = await readFile(townBuilder, 'utf8').catch(() => ''), hoistText = await readFile(hoist, 'utf8').catch(() => '');
  const forgeBody = town.includes('func _build_central_great_forge') ? town.slice(town.indexOf('func _build_central_great_forge')).split(/\nfunc /)[0] : '';
  const liftBody = town.includes('func _build_mine_lift') ? town.slice(town.indexOf('func _build_mine_lift')).split(/\nfunc /)[0] : '';
  const numbers = (text, re, label) => {
    const m = text.match(re);
    if (!m) {
      check(`${label}: found in the script`, false, 'not found: ' + re);
      return null;
    }
    return m.slice(1).map(Number);
  };
  const same = (x, y) => Boolean(x && y) && x.every((v, k) => Math.abs(v - y[k]) <= 1e-9);
  const oreCart = numbers(town, /const ORE_CART := Vector3\((-?[\d.]+), (-?[\d.]+), (-?[\d.]+)\)/, 'ORE_CART');
  const liftPos = numbers(town, /const LIFT_POS := Vector3\((-?[\d.]+), (-?[\d.]+), (-?[\d.]+)\)/, 'LIFT_POS');
  const forgeRoot = numbers(forgeBody, /root\.position = Vector3\((-?[\d.]+), (-?[\d.]+), (-?[\d.]+)\)/, 'the forge root');
  check('the sheet puts the cart, the lift and the forge where the builder has them', same(oreCart, TOWN.cart) && same(liftPos, TOWN.lift) && same(forgeRoot, TOWN.forge), `ORE_CART (${oreCart}), LIFT_POS (${liftPos}), forge (${forgeRoot}); sheet ${JSON.stringify([TOWN.cart, TOWN.lift, TOWN.forge])}`);
  const railSide = numbers(liftBody, /Vector3\(sin\(yaw\), 0, cos\(yaw\)\) \* side \* ([\d.]+)/, 'the rail gauge');
  const railCap = numbers(liftBody, /rail \+ Vector3\.UP \* ([\d.]+), Vector3\([\d.]+, ([\d.]+), ([\d.]+)\), bronze/, 'the rail cap');
  const railHead = numbers(liftBody, /rail \+ Vector3\.UP \* ([\d.]+), Vector3\([\d.]+, ([\d.]+), ([\d.]+)\), _mat_iron_dark/, 'the rail head');
  const sleeper = numbers(liftBody, /center \+ Vector3\.UP \* ([\d.]+), Vector3\(([\d.]+), ([\d.]+), ([\d.]+)\), _mat_wood_dark/, 'the sleeper');
  check(
    'the tramway the model was set on is the one the builder lays: gauge, rail top, cap and head widths, sleeper top',
    railSide?.[0] === CART.rails.z && railCap && Math.abs(railCap[0] + railCap[1] / 2 - CART.rails.topY) < 1e-9 && railCap[2] / 2 === CART.rails.capHalfWidth && railHead?.[2] / 2 === CART.rails.headHalfWidth && sleeper && Math.abs(sleeper[0] + sleeper[2] / 2 - CART.rails.sleeperTopY) < 1e-9 && sleeper[3] / 2 === CART.rails.sleeperHalfWidth && sleeper[1] / 2 === CART.rails.sleeperHalfLength,
    `gauge ${railSide}, cap ${railCap}, head ${railHead}, sleeper ${sleeper}; model ${JSON.stringify(CART.rails)}`,
  );
  const sealAt = numbers(hoistText, /_mount\(_brake, "CourtSeal", cart \+ Vector3\((-?[\d.]+), (-?[\d.]+), (-?[\d.]+)\)\)/, 'the seal');
  const tagAt = numbers(hoistText, /_mount\(_tag, "ShiftTag", cart \+ Vector3\((-?[\d.]+), (-?[\d.]+), (-?[\d.]+)\)\)/, 'the tag');
  const postAt = numbers(hoistText, /_block\(Vector3\((\.?[\d]+),\s*(\.?[\d]+),\s*(-?\.?[\d]+)\),\s*Vector3\((\.?[\d]+),\s*(\.?[\d]+),\s*(\.?[\d]+)\),\s*bronze\)/, "the tag's post");
  const lanternAt = numbers(hoistText, /_lantern\(Vector3\((\.?[\d]+),\s*(\.?[\d]+),\s*(-?\.?[\d]+)\),\s*(\.?[\d]+),\s*_hot\)/, "the tag's lantern");
  check('the stand-ins of the seal, the tag, its post and its lantern sit where TownHoist.gd mounts them', same(sealAt, HANGING.seal) && same(tagAt, HANGING.tag) && same(postAt, [...HANGING.post, ...HANGING.postSize]) && same(lanternAt, [...HANGING.lantern, HANGING.lanternScale]), `seal (${sealAt}), tag (${tagAt}), post (${postAt}), lantern (${lanternAt})`);
  check('the game shows the seal until the mine is cleared and the tag after, which is what the two states of the cart are', /_brake\.visible = not GameState\.flags\.get\("mine_cleared", false\)/.test(hoistText) && /_tag\.visible = not _brake\.visible/.test(hoistText));
  {
    const nodes = meta?.files?.ore_cart?.nodes;
    check('props.json names the root and its three parts as the GLB has them', nodes?.root === 'ore_cart' && JSON.stringify(nodes?.parts) === JSON.stringify(SPECS.ore_cart.parts), JSON.stringify(nodes));
    const states = nodes?.states;
    check('props.json gives the two states: ore shown and cover hidden before the mine is cleared, the other way round after', JSON.stringify(states) === JSON.stringify([{ flag: 'mine_cleared=false', show: ['CartBody', 'OreLoad'], hide: ['DeckCover'], gameKeeps: 'CourtSeal shown, ShiftTag hidden' }, { flag: 'mine_cleared=true', show: ['CartBody', 'DeckCover'], hide: ['OreLoad'], gameKeeps: 'CourtSeal hidden, ShiftTag shown' }]), JSON.stringify(states));
  }
  check('props.json records the delivered files by size and digest', Object.keys(SPECS).every((name) => meta?.files?.[name]?.bytes === delivered[name].data?.length && meta?.files?.[name]?.sha256 === sha256(delivered[name].data)), Object.keys(SPECS).map((name) => hex(delivered[name].data)).join(', '));
  check('props.json quotes the sizes the files measure', Object.keys(SPECS).every((name) => JSON.stringify(meta?.files?.[name]?.bbox?.size) === JSON.stringify(measures[name].bbox.max.map((v, k) => +(v - measures[name].bbox.min[k]).toFixed(4)))), Object.keys(SPECS).map((name) => meta?.files?.[name]?.bbox?.size?.join('×')).join(', '));
  const rig = await readFile(cameraRig, 'utf8').catch(() => '');
  const rigNumbers = {
    distance: numbers(rig, /@export var explore_distance := ([\d.]+)/, 'explore_distance'),
    mobileMult: numbers(rig, /const MOBILE_EXPLORE_DIST_MULT := ([\d.]+)/, 'MOBILE_EXPLORE_DIST_MULT'),
    zoom: numbers(rig, /_target_zoom_scale = clampf\(_target_zoom_scale \+ delta_scale, ([\d.]+), ([\d.]+)\)/, 'the zoom range'),
  };
  check("the explore camera numbers the sheet quotes are the rig's", rigNumbers.distance?.[0] === EXPLORE.distance && rigNumbers.mobileMult?.[0] === EXPLORE.mobileMult && rigNumbers.zoom?.[0] === EXPLORE.zoomMin && rigNumbers.zoom?.[1] === EXPLORE.zoomMax, JSON.stringify(rigNumbers));
  if (recordText) {
    const names = ['ore_cart.glb', 'coal_pile.glb', 'iron_ingots.glb', 'forge_tool_rack.glb', 'tools/red-iron-yard-props/', 'docs/visuals/red-iron-yard-props.png', '离线模型预览', 'OreLoad', 'DeckCover', 'CartBody'];
    check('the verification record names the four files, the tools, the sheet, its label and the nodes of the cart', names.every((s) => recordText.includes(s)), names.filter((s) => !recordText.includes(s)).join(', ') || 'all named');
    check('the verification record quotes the delivered files by digest', Object.keys(SPECS).every((name) => delivered[name].data && recordText.includes(hex(delivered[name].data))), Object.keys(SPECS).map((name) => hex(delivered[name].data)).join(', '));
  }

  // ---- the sheet
  section('预览图');
  const sheetAgain = path.join(tmp, 'sheet.png');
  const summary = await composeSheet(propsDir, sheetAgain);
  const again = await readFile(sheetAgain);
  check('the sheet is cut again from the delivered GLBs, the same bytes', sheetBytes && again.equals(sheetBytes), sheetBytes ? `${summary.width}×${summary.height}, ${hex(again)} (${again.length} bytes)` : 'missing');
  const composeSource = await readFile(compose, 'utf8');
  check('every sheet is titled with "离线模型预览 · 非游戏截图"', LABEL === '离线模型预览 · 非游戏截图' && composeSource.includes("' + LABEL"));
  if (sheetBytes) {
    const raw = await sharp(sheetBytes).raw().toBuffer({ resolveWithObject: true });
    let gold = 0;
    for (let y = 0; y < 70; y++) for (let x = 0; x < raw.info.width; x++) {
      const p = (y * raw.info.width + x) * raw.info.channels;
      if (raw.data[p] === 0xff && raw.data[p + 1] === 0xd2 && raw.data[p + 2] === 0x57) gold++;
    }
    check('the delivered sheet carries the gold title at its top', gold > 200, gold + ' title pixels');
    check('the delivered sheet is 1920 pixels wide and as tall as the composed sheet', raw.info.width === 1920 && raw.info.height === summary.height, `${raw.info.width}×${raw.info.height}`);
    measures.sheet = { width: raw.info.width, height: raw.info.height, bytes: sheetBytes.length, sha256: hex(sheetBytes, 16) };
  }
  const t = summary.tile, s = summary.side;
  measures.tile = { projected: t.projected, luma: t.luma };
  measures.side = s;
  const lumaLine = (k) => `${k}: cold mean ${s[k + 'Cold'].mean}, high ${s[k + 'Cold'].high}, max ${s[k + 'Cold'].max}; warm mean ${s[k + 'Warm'].mean}, high ${s[k + 'Warm'].high}, max ${s[k + 'Warm'].max}`;
  check('in the dark the coal keeps its layers: under the cold sky its mean luma is at least 16 and a tenth of it is above 34', s.coalCold.mean >= 16 && s.coalCold.high >= 34, lumaLine('coal'));
  check('the ingots do not glare: under the forge light nine tenths of them stay under 75, and no pixel is blown out', s.ingotsWarm.high <= 75 && s.ingotsWarm.max <= 235 && s.ingotsCold.high <= 60, lumaLine('ingots'));
  check('the rack reads in the dark too', s.rackCold.mean >= 14 && s.rackCold.high >= 26, lumaLine('rack'));
  check('in the phone panels every prop covers enough pixels to be told apart', Object.values(t.projected).every((b) => b.width >= 20 && b.height >= 12), Object.entries(t.projected).map(([k, b]) => `${k} ${b.width}×${b.height}`).join(', '));
  check('in the phone panels the forge light warms every prop', Object.entries(t.luma).every(([, l]) => l.warm.mean > l.cold.mean), Object.entries(t.luma).map(([k, l]) => `${k} ${l.cold.mean}→${l.warm.mean}`).join(', '));
  check('the phone tile is 904 × 420 at about 40 pixels to the metre', TILE.width === 904 && TILE.height === 420 && TILE.pxPerMetre === 40, JSON.stringify(TILE));

  // ---- refusals
  section('拒绝写入的位置');
  const refusals = [
    [build, ['--out', path.join(gameProject, 'assets', 'props-check')], 'game project', path.join(gameProject, 'assets', 'props-check')],
    [build, ['--out', path.join(artifactsRoot, 'red-iron-hearth', 'x')], 'Refusing to write into'],
    [build, ['--out', path.join(artifactsRoot, 'red-iron-plumes', 'x')], 'Refusing to write into'],
    [build, ['--out', path.join(artifactsRoot, 'red-iron-forge-props', 'x')], 'Refusing to write into'],
    [build, ['--out', artifactsRoot], 'Refusing to write into'],
    [build, ['--out', path.join(here, 'out')], 'Refusing to write into', path.join(here, 'out')],
    [build, ['--out', path.join(repoRoot, 'docs', 'visuals', 'props')], 'Refusing to write into'],
    [compose, ['--props', propsDir, '--out', path.join(gameProject, 'assets', 'props-sheet.png')], 'Refusing to write', path.join(gameProject, 'assets', 'props-sheet.png')],
    [compose, ['--props', propsDir, '--out', path.join(repoRoot, 'docs', 'verification', 'props-sheet.png')], 'Refusing to write', path.join(repoRoot, 'docs', 'verification', 'props-sheet.png')],
    [compose, ['--props', propsDir, '--out', path.join(repoRoot, 'docs', 'red-iron-yard-props.png')], 'Refusing to write', path.join(repoRoot, 'docs', 'red-iron-yard-props.png')],
  ];
  for (const [script, scriptArgs, expected, mustBeAbsent] of refusals) {
    const r = run(script, scriptArgs);
    const out = both(r);
    check(`${path.basename(script)} refuses --out ${rel(scriptArgs[scriptArgs.indexOf('--out') + 1])}`, r.status !== 0 && out.includes(expected) && (!mustBeAbsent || !(await exists(mustBeAbsent))), (out.split('\n').find((l) => l.includes('Refusing')) ?? firstLine(r)).slice(0, 150));
  }
  const sentinel = path.join(tmp, 'sentinel.png'), linkFile = path.join(tmp, 'linked-sheet.png'), gameLink = path.join(tmp, 'game-link');
  await writeFile(sentinel, 'sentinel');
  await symlink(sentinel, linkFile);
  await symlink(path.join(gameProject, 'assets'), gameLink);
  const throughLink = run(compose, ['--props', propsDir, '--out', linkFile]);
  check('compose-sheet.mjs refuses a symbolic link as the output file and leaves its target alone', throughLink.status !== 0 && both(throughLink).includes('symbolic link') && (await readFile(sentinel, 'utf8')) === 'sentinel', firstLine(throughLink));
  const intoGame = run(build, ['--out', path.join(gameLink, 'props-check')]);
  check('build-props.mjs refuses an output directory that is a link into the game project', intoGame.status !== 0 && both(intoGame).includes('game project') && !(await exists(path.join(gameProject, 'assets', 'props-check'))), firstLine(intoGame));
  const bogus = run(build, ['--only', 'bogus']);
  check('build-props.mjs refuses a prop it does not know', bogus.status !== 0 && both(bogus).includes('Unknown prop'), firstLine(bogus));
  const stray = run(compose, ['--props', tmp, '--out', path.join(tmp, 'nowhere.png')]);
  check('compose-sheet.mjs fails when the GLBs are not where they should be, without writing a sheet', stray.status !== 0 && !(await exists(path.join(tmp, 'nowhere.png'))), firstLine(stray));
  const shellNode = spawnSync('node', ['--version'], { encoding: 'utf8' });
  const old = spawnSync('node', [build, '--out', path.join(tmp, 'node18')], { encoding: 'utf8', cwd: repoRoot });
  if (shellNode.status === 0 && Number(shellNode.stdout.trim().slice(1).split('.')[0]) < 22) check(`the default node on the PATH (${shellNode.stdout.trim()}) is turned away`, old.status !== 0 && both(old).includes('Node 22') && !(await exists(path.join(tmp, 'node18'))), firstLine(old));
  else console.log(`skip the default node is ${shellNode.stdout.trim() || 'not found'}; the Node 18 refusal is not exercised`);

  // ---- the checks can fail
  section('变异测试：弄坏副本，相应的检查必须报错');
  const mutants = path.join(tmp, 'mutants');
  await mkdir(mutants);
  const broken = async (name, label, change) => {
    const parts = partsOf(delivered[name].data);
    await change(parts);
    const file = path.join(mutants, `${name}-${label}.glb`);
    await writeFile(file, packGlb(parts.json, parts.bin));
    return file;
  };
  const flip = (mesh) => async (p) => { const a = arrays(p, mesh); [a.idx[22], a.idx[23]] = [a.idx[23], a.idx[22]]; putArrays(p, a, mesh); };
  const hole = (mesh) => async (p) => { const a = arrays(p, mesh); putArrays(p, { ...a, idx: a.idx.slice(0, a.idx.length - 6) }, mesh); };
  const move = (mesh, dx, dy, dz, test = () => true) => async (p) => {
    const a = arrays(p, mesh);
    for (let i = 0; i < a.pos.length; i += 3) if (test(a.pos[i], a.pos[i + 1], a.pos[i + 2])) (a.pos[i] += dx), (a.pos[i + 1] += dy), (a.pos[i + 2] += dz);
    putArrays(p, a, mesh);
  };
  // moves the vertices of every closed piece of a mesh that passes `pick` (found as the checks find them)
  const movePieces = (mesh, dx, dy, dz, pick) => async (p) => {
    const a = arrays(p, mesh), key = new Map();
    for (let i = 0; i < a.pos.length / 3; i++) {
      const k = a.pos[i * 3] + ',' + a.pos[i * 3 + 1] + ',' + a.pos[i * 3 + 2];
      key.set(k, [...(key.get(k) ?? []), i]);
    }
    const chosen = new Set();
    for (const piece of components(Float64Array.from(a.pos), Uint32Array.from(a.idx))) if (pick(piece)) for (let i = 0; i < piece.points.length / 3; i++) for (const v of key.get(piece.points[i * 3] + ',' + piece.points[i * 3 + 1] + ',' + piece.points[i * 3 + 2]) ?? []) chosen.add(v);
    for (const v of chosen) (a.pos[v * 3] += dx), (a.pos[v * 3 + 1] += dy), (a.pos[v * 3 + 2] += dz);
    putArrays(p, a, mesh);
  };
  const brighten = async (p) => {
    const view = p.json.bufferViews[p.json.images[0].bufferView];
    const { data, info } = await sharp(p.bin.subarray(view.byteOffset, view.byteOffset + view.byteLength)).raw().toBuffer({ resolveWithObject: true });
    // brightened until its brightest texel is all but white, whatever the palette: a heap of coal is near black to
    // begin with, and a fixed factor would not bring it near white
    let top = 1;
    for (let i = 0; i < data.length; i++) top = Math.max(top, data[i]);
    const k = 248 / top;
    for (let i = 0; i < data.length; i++) data[i] = Math.min(255, Math.round(data[i] * k));
    repack(p, new Map([[p.json.images[0].bufferView, await sharp(data, { raw: { width: info.width, height: info.height, channels: info.channels } }).png().toBuffer()]]));
  };
  const polish = async (p) => {
    const view = p.json.bufferViews[p.json.images[1].bufferView];
    const { data, info } = await sharp(p.bin.subarray(view.byteOffset, view.byteOffset + view.byteLength)).raw().toBuffer({ resolveWithObject: true });
    for (let i = 0; i < data.length; i += info.channels) data[i + 1] = Math.min(255, Math.round(data[i + 1] * 0.4));
    repack(p, new Map([[p.json.images[1].bufferView, await sharp(data, { raw: { width: info.width, height: info.height, channels: info.channels } }).png().toBuffer()]]));
  };
  const dropNode = (index) => async (p) => { p.json.nodes[0].children.splice(index - 1, 1); p.json.nodes.splice(index, 1); p.json.meshes.splice(index - 1, 1); p.json.meshes.forEach((m, i) => (p.json.nodes[i + 1].mesh = i)); };
  const cases = [
    ['coal_pile', 'flipped triangle', flip(0), ['no flipped faces', 'vertex normals point']],
    ['coal_pile', 'hole', hole(0), ['no missing faces']],
    ['coal_pile', 'inverted shell', async (p) => { const a = arrays(p); for (let t = 0; t < a.idx.length; t += 3) [a.idx[t + 1], a.idx[t + 2]] = [a.idx[t + 2], a.idx[t + 1]]; putArrays(p, a); }, ['faces pointing outwards']],
    ['coal_pile', 'root moved', async (p) => { p.json.nodes[0].translation = [2.2, 0, 0.9]; }, ['one scene with one node']],
    ['coal_pile', 'root scaled', async (p) => { p.json.nodes[0].scale = [2, 2, 2]; }, ['one scene with one node']],
    ['coal_pile', 'emissive material', async (p) => { p.json.materials[0].emissiveFactor = [1, 0.5, 0.1]; }, ['no emission']],
    ['coal_pile', 'NaN normal', async (p) => { dataView(p).setFloat32(where(p, 1).start + 36, NaN, true); }, ['finite number']],
    ['coal_pile', 'zero normal', async (p) => { const s = where(p, 1).start + 36; for (let k = 0; k < 3; k++) dataView(p).setFloat32(s + k * 4, 0, true); }, ['unit length']],
    ['coal_pile', 'external image', async (p) => { p.json.images[0] = { uri: 'basecolor.png' }; }, ['readable as a GLB']],
    ['coal_pile', 'double sided', async (p) => { p.json.materials[0].doubleSided = true; }, ['single sided']],
    ['coal_pile', 'second material', secondMaterial, ['one triangle primitive']],
    ['coal_pile', 'full specular', async (p) => { p.json.materials[0].extensions.KHR_materials_specular.specularFactor = 1; }, ['low specular']],
    ['coal_pile', 'index out of range', async (p) => { const a = arrays(p); a.idx[0] = a.pos.length / 3; putArrays(p, a); }, ['indices all point']],
    ['coal_pile', 'texture coordinate outside the atlas', async (p) => { const a = arrays(p); a.uv[0] = 1.5; putArrays(p, a); }, ['texture coordinates lie between']],
    ['coal_pile', 'lifted off the ground', move(0, 0, 0.004, 0), ['stands on the ground', 'reach the ground']],
    ['coal_pile', 'grown a quarter', async (p) => { const a = arrays(p); for (let i = 0; i < a.pos.length; i++) a.pos[i] *= 1.25; putArrays(p, a); }, ['about 1 × 0.45 × 0.75']],
    ['coal_pile', 'brightened atlas', brighten, ['near white']],
    ['coal_pile', 'polished atlas', polish, ['mirror-bright']],
    ['coal_pile', 'a slab buried in the heap', async (p) => { addBox(p, [-0.1, -0.01, -0.1], [0.1, 0.02, 0.1]); }, ['stands on the ground']],
    ['iron_ingots', 'flipped triangle', flip(0), ['no flipped faces', 'vertex normals point']],
    ['iron_ingots', 'hole', hole(0), ['no missing faces']],
    ['iron_ingots', 'top course lifted', movePieces(0, 0, 0.03, 0, (piece) => piece.min[1] > 0.2), ['three courses of eight']],
    ['iron_ingots', 'a bar slid out of line', movePieces(0, 0, 0, 0.06, (piece) => piece.min[1] > 0.22 && piece.min[0] > 0.05), ['every bar of an upper course lies across']],
    ['iron_ingots', 'off the origin', move(0, 0, 0.02, 0), ['stands on the ground', 'three courses of eight']],
    ['iron_ingots', 'root rotated', async (p) => { p.json.nodes[0].rotation = [0, 0.7071068, 0, 0.7071068]; }, ['one scene with one node']],
    ['iron_ingots', 'brightened atlas', brighten, ['near white']],
    ['forge_tool_rack', 'flipped triangle', flip(0), ['no flipped faces', 'vertex normals point']],
    ['forge_tool_rack', 'hole', hole(0), ['no missing faces']],
    ['forge_tool_rack', 'floating', move(0, 0, 0.005, 0), ['stands on its four feet', 'stands on the ground']],
    ['forge_tool_rack', 'the empty peg filled', async (p) => { addBox(p, [-0.1, 0.8, 0.052], [-0.044, 0.952, 0.16]); }, ['left empty']],
    ['forge_tool_rack', 'a peg taken away', async (p) => { const a = arrays(p), keep = []; for (let t = 0; t < a.idx.length; t += 3) { if ([0, 1, 2].every((k) => a.pos[a.idx[t + k] * 3] > -0.087 && a.pos[a.idx[t + k] * 3] < -0.057 && a.pos[a.idx[t + k] * 3 + 1] > 0.93)) continue; keep.push(a.idx[t], a.idx[t + 1], a.idx[t + 2]); } putArrays(p, { ...a, idx: a.idx.slice(0, keep.length) }, 0); a.idx.set(keep); putArrays(p, a); }, ['six pegs', 'no missing faces']],
    ['forge_tool_rack', 'second material', secondMaterial, ['one triangle primitive']],
    ['forge_tool_rack', 'polished atlas', polish, ['mirror-bright']],
    ['ore_cart', 'flipped triangle in the ore', flip(1), ['OreLoad: no flipped faces', 'OreLoad: vertex normals point']],
    ['ore_cart', 'hole in the body', hole(0), ['CartBody: no missing faces']],
    ['ore_cart', 'DeckCover node removed', dropNode(3), ['three child nodes']],
    ['ore_cart', 'OreLoad node removed', dropNode(2), ['three child nodes']],
    ['ore_cart', 'CartBody moved', async (p) => { p.json.nodes[1].translation = [0.1, 0, 0]; }, ['three child nodes']],
    ['ore_cart', 'root scaled', async (p) => { p.json.nodes[0].scale = [1.1, 1.1, 1.1]; }, ['three child nodes']],
    ['ore_cart', 'raised off the rails', move(0, 0, 0.004, 0), ['lie on the rail top', 'stands on its wheels']],
    ['ore_cart', 'sunk into the rails', move(0, 0, -0.002, 0), ['lie on the rail top']],
    ['ore_cart', 'wheels shifted along the rail', move(0, 0, 0, 0.012, (x, y, z) => Math.abs(Math.abs(z) - 0.36) < 0.06 && Math.abs(y - 0.26) < 0.25), ['the flange hangs', 'clears the rail head']],
    ['ore_cart', 'ore spilled through the front wall', move(1, 0, 0, 0.2, (x, y, z) => z > 0.15), ['the ore lies inside the tub', 'the shift tag and its lantern touch none']],
    ['ore_cart', 'ore flattened below the rim', move(1, 0, -0.2, 0, (x, y) => y > 0.7), ['the ore is heaped above the rim', 'seen from above']],
    ['ore_cart', 'cover lifted off the rim', move(2, 0, 0.005, 0), ['the cover lies on the rim']],
    ['ore_cart', 'cover extended over the post', async (p) => { addBox(p, [0.58, 0.905, 0.34], [0.632, 0.93, 0.392], 2); }, ['the cover leaves the tag post', "the tag's post passes only"]],
    ['ore_cart', 'a lump of ore glued to the front', async (p) => { addBox(p, [-0.05, 0.5, 0.42], [0.05, 0.6, 0.47], 1); }, ['the ore lies inside the tub', 'the shift tag and its lantern touch none']],
    ['ore_cart', 'a plank nailed across the seal', async (p) => { addBox(p, [-0.05, 0.5, 0.45], [0.05, 0.6, 0.56], 0); }, ['the court seal the game hangs', 'the front is kept clear']],
    ['ore_cart', 'cavity floored over', async (p) => { addBox(p, [-0.2, 0.7, -0.1], [0.2, 0.72, 0.1], 0); }, ['real cavity']],
    ['ore_cart', 'a lid over the cavity', async (p) => { addBox(p, [-0.2, 1.03, -0.1], [0.2, 1.05, 0.1], 0); }, ['seen from above', 'about 1.54 × 0.9 × 0.9']],
    ['ore_cart', 'brightened atlas', brighten, ['near white']],
    ['ore_cart', 'polished atlas', polish, ['mirror-bright']],
    ['ore_cart', 'external image', async (p) => { p.json.images[1] = { uri: 'mr.png' }; }, ['readable as a GLB']],
  ];
  for (const [name, label, change, expected] of cases) {
    let file;
    try {
      file = await broken(name, label, change);
    } catch (e) {
      check(`${name} broken as "${label}": the copy can be made`, false, e.message);
      continue;
    }
    let results;
    try {
      ({ results } = await inspect(name, file));
    } catch (e) {
      results = [{ name: `${name}: its checks ran to the end`, pass: false, detail: (e.stack || e.message).split('\n').slice(0, 3).join(' ') }];
    }
    const failed = results.filter((r) => !r.pass);
    const missed = expected.filter((e) => !failed.some((r) => r.name.includes(e)));
    const fails = () => failed.slice(0, 4).map((r) => r.name.split(': ').slice(1).join(': ') + (failed.length > 4 ? ' …' : ''));
    check(`${name} broken as "${label}" is caught`, missed.length === 0, missed.length ? 'not noticed: ' + missed.join('; ') + (failed.length ? '; did fail: ' + fails().join('; ') : '') : 'fails: ' + fails().join('; '));
  }
  for (const [label, noticed] of [['root moved', (o) => !o.transforms], ['root scaled', (o) => !o.transforms], ['root rotated', (o) => !o.transforms]]) {
    const file = path.join(mutants, `coal_pile-${label}.glb`), alt = path.join(mutants, `iron_ingots-${label}.glb`);
    const other = await independent((await exists(file)) ? file : alt).catch((e) => ({ error: e.message }));
    if (other.error && !(await exists(file)) && !(await exists(alt))) continue;
    check(`glTF-Transform also sees the copy broken as "${label}"`, !other.error && noticed(other), other.error ?? JSON.stringify(other.names));
  }
  const external = await independent(path.join(mutants, 'coal_pile-external image.glb')).catch((e) => ({ error: e.message }));
  check('glTF-Transform also refuses the copy with an external image', Boolean(external.error) || external.images.some(([, , bytes]) => !bytes), external.error ?? JSON.stringify(external.images));
  const nodeless = await independent(path.join(mutants, 'ore_cart-DeckCover node removed.glb')).catch((e) => ({ error: e.message }));
  check('glTF-Transform also sees the cart with a node removed', !nodeless.error && nodeless.nodes === 3 && !nodeless.names.includes('DeckCover'), nodeless.error ?? nodeless.names);
  const brightDir = path.join(tmp, 'bright'), bright = path.join(tmp, 'sheet-bright.png');
  await mkdir(brightDir);
  for (const name of Object.keys(SPECS)) await writeFile(path.join(brightDir, SPECS[name].file), name === 'coal_pile' ? await readFile(path.join(mutants, 'coal_pile-brightened atlas.glb')) : built[a][name]);
  await composeSheet(brightDir, bright);
  const other = await readFile(bright);
  check('a sheet cut from a brightened atlas is not the delivered sheet', sheetBytes && !other.equals(sheetBytes), hex(other) + ' against ' + hex(sheetBytes ?? Buffer.alloc(0)));
} catch (e) {
  failures++;
  total++;
  console.log('FAIL the checks ran to the end\n' + (e.stack || e.message));
} finally {
  if (args.keep) console.log('kept ' + tmp);
  else await rm(tmp, { recursive: true, force: true });
}
for (const [name, m] of Object.entries(measures)) console.log('YARD_MEASURE ' + name + ' ' + JSON.stringify(m, (k, v) => (typeof v === 'number' && !Number.isFinite(v) ? String(v) : v)));
console.log(`\nYARD_PROPS_VERIFY checks=${total} failures=${failures}`);
process.exitCode = failures ? 1 : 0;
