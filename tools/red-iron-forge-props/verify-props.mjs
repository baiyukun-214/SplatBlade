// Checks the two forge props, all of it outside the game: that the delivered GLBs are what the generator writes
// today, byte for byte, in a temporary directory as in artifacts/; that each file is a GLB to the specification,
// read twice (by the tool's own reader and by glTF-Transform), with one node at the origin, one mesh, one
// material, embedded textures and nothing baked in (no transform, light, camera, animation, emission, water); what
// it measures: bounding box, triangles, materials, file size; that normals are unit length and point the way the
// faces do, that every edge is shared by two opposite faces and every shell has a positive volume; the trough's
// cavity, leak, opening at the water level, rim height and wall thickness, and the anvil's flat face, holes, horn,
// waist and stump, all by casting rays at the exported triangles; that the textures keep to mid tones and high
// roughness; that the numbers quoted for the scene agree with the game's scripts, read only; that the sheet is cut
// again, byte for byte, from the delivered files and keeps the hearth the brightest thing in the phone panel; that
// the tools refuse to write where they must not, even through a link, and on Node 18. Last, it breaks copies of
// the files in known ways and requires the checks that should notice to fail: a check that cannot fail proves
// nothing.
// Usage: node tools/red-iron-forge-props/verify-props.mjs [--props <dir>] [--sheet <file>] [--keep]
// Builds, renders and mutates in a temporary directory and deletes it again (kept with --keep). Needs Node 22+,
// the project's dev dependencies (sharp, @gltf-transform/core) and a `node` on the PATH.
import { spawnSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { lstat, mkdir, mkdtemp, readFile, readdir, rm, symlink, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { createRequire } from 'node:module';
import { artifactsRoot, gameProject, isFile, previewSheet, propsOut, repoRoot, requireNode22 } from './props-lib.mjs';
import { packGlb, readGlb } from './glb.mjs';
import { composeSheet, EXPLORE, FORGE, LABEL } from './compose-sheet.mjs';
import { TROUGH } from './trough.mjs';
import { ANVIL, SPLITS } from './anvil.mjs';

const require = createRequire(import.meta.url);
const sharp = require('sharp');

const USAGE = `usage: node tools/red-iron-forge-props/verify-props.mjs [--props <dir>] [--sheet <file>] [--keep]
  --props <dir>    the built props to check; default artifacts/red-iron-forge-props/
  --sheet <file>   the preview sheet to check; default docs/visuals/red-iron-forge-props.png
  --keep           keep the temporary directory the checks build, render and mutate in`;
requireNode22();
const argv = process.argv.slice(2);
if (argv.includes('--help') || argv.includes('-h')) {
  console.log(USAGE);
  process.exit(0);
}
const args = {};
for (let i = 0; i < argv.length; i++) {
  const a = argv[i];
  if (a === '--keep') args.keep = true;
  else if ((a === '--props' || a === '--sheet') && argv[i + 1] && !argv[i + 1].startsWith('--')) args[a.slice(2)] = argv[++i];
  else {
    console.error('unexpected argument ' + a + '\n' + USAGE);
    process.exit(1);
  }
}
const propsDir = path.resolve(args.props ?? propsOut), sheetFile = path.resolve(args.sheet ?? previewSheet);
const here = path.join(repoRoot, 'tools', 'red-iron-forge-props');
const build = path.join(here, 'build-props.mjs'), compose = path.join(here, 'compose-sheet.mjs');
const record = path.join(repoRoot, 'docs', 'verification', 'red-iron-forge-props.md');
const townBuilder = path.join(gameProject, 'scripts', 'RedIronTownBuilder.gd'), cameraRig = path.join(gameProject, 'scripts', 'Hd2dCameraRig.gd');

// What the two files should be.
const SPECS = {
  anvil: { file: 'anvil.glb', material: 'anvil_iron_and_oak', atlas: [512, 512] },
  trough: { file: 'quench_trough.glb', material: 'quench_trough_stone', atlas: [1024, 512] },
};
const GENERATOR = 'SplatBlade red-iron-forge-props';
const SPECULAR = 0.4;
const SOURCE_FILES = ['anvil.mjs', 'atlas.mjs', 'build-props.mjs', 'compose-sheet.mjs', 'glb.mjs', 'mesh.mjs', 'props-lib.mjs', 'render.mjs', 'trough.mjs', 'verify-props.mjs'];
// How far the checks let the files deviate: what the delivered files measure, each with room to spare.
const TOLERANCE = { faceFlat: 0.003, texelLuma: 0.6, minRoughness: 0.3, meanRoughness: 0.6, rimFreeboard: 0.04, wallGap: [-0.012, 0.02], rimWall: [0.04, 0.07] };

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

// ---- what one GLB measures, as checks; used for the delivered files and for the broken copies
const boundsOf = (pos) => {
  const min = [Infinity, Infinity, Infinity], max = [-Infinity, -Infinity, -Infinity];
  for (let i = 0; i < pos.length; i += 3) for (let k = 0; k < 3; k++) (min[k] = Math.min(min[k], pos[i + k])), (max[k] = Math.max(max[k], pos[i + k]));
  return { min, max, size: max.map((v, k) => v - min[k]) };
};
const f3 = (v) => v.toFixed(3);
const f4 = (v) => v.toFixed(4);
const mm = (v) => Math.round(v * 1000) + ' mm';

// All intersections of a ray with the triangles, distances sorted; empty when there are none. Both sides of a
// triangle count, so it also finds what a ray meets from inside the solid.
function intersections(pos, idx, origin, dir) {
  const [ox, oy, oz] = origin, [dx, dy, dz] = dir, out = [];
  for (let t = 0; t < idx.length; t += 3) {
    const a = idx[t] * 3, b = idx[t + 1] * 3, c = idx[t + 2] * 3;
    const e1x = pos[b] - pos[a], e1y = pos[b + 1] - pos[a + 1], e1z = pos[b + 2] - pos[a + 2];
    const e2x = pos[c] - pos[a], e2y = pos[c + 1] - pos[a + 1], e2z = pos[c + 2] - pos[a + 2];
    const px = dy * e2z - dz * e2y, py = dz * e2x - dx * e2z, pz = dx * e2y - dy * e2x;
    const det = e1x * px + e1y * py + e1z * pz;
    if (Math.abs(det) < 1e-16) continue;
    const inv = 1 / det, tx = ox - pos[a], ty = oy - pos[a + 1], tz = oz - pos[a + 2];
    const u = (tx * px + ty * py + tz * pz) * inv;
    if (u < -1e-7 || u > 1 + 1e-7) continue;
    const qx = ty * e1z - tz * e1y, qy = tz * e1x - tx * e1z, qz = tx * e1y - ty * e1x;
    const v = (dx * qx + dy * qy + dz * qz) * inv;
    if (v < -1e-7 || u + v > 1 + 1e-7) continue;
    const d = (e2x * qx + e2y * qy + e2z * qz) * inv;
    if (d > 1e-6) out.push(d);
  }
  return out.sort((x, y) => x - y);
}
const DOWN = [0, -1, 0], UP = [0, 1, 0];
// sample offsets off the meshes' vertex columns, so that no ray runs along a shared edge
const JITTER = [0.00137, 0.00091];

function structure(name, glb, add, m) {
  const { json, chunks, bytes } = glb, spec = SPECS[name];
  const types = chunks.map((c) => parseInt(c.type, 16));
  add('a JSON chunk and a binary chunk, each padded to four bytes', chunks.length === 2 && types[0] === 0x4e4f534a && types[1] === 0x4e4942 && chunks.every((c) => c.length % 4 === 0), chunks.map((c) => '0x' + c.type.padStart(8, '0') + ' ' + c.length + ' B').join(' + '));
  add('glTF 2.0 written by this generator', json.asset?.version === '2.0' && json.asset?.generator === GENERATOR, (json.asset?.generator ?? 'no generator') + ', ' + bytes + ' bytes');
  const nodes = json.nodes ?? [], scenes = json.scenes ?? [], scene = scenes[json.scene ?? 0] ?? {};
  const bare = nodes.length === 1 && Object.keys(nodes[0]).every((k) => k === 'name' || k === 'mesh') && nodes[0].mesh === 0 && scenes.length === 1 && json.scene === 0 && scene.nodes?.length === 1 && scene.nodes[0] === 0;
  add('one scene with one node that carries only the mesh: no transform, light or camera is baked in', bare, nodes.length + ' node(s)' + (nodes[0] && ['translation', 'rotation', 'scale', 'matrix', 'extensions', 'camera', 'children'].some((k) => k in nodes[0]) ? ', and the first has more than a mesh' : ''));
  const prims = json.meshes?.[0]?.primitives ?? [], p = prims[0] ?? {};
  add('one mesh with one triangle primitive and one material', (json.meshes ?? []).length === 1 && prims.length === 1 && (p.mode ?? 4) === 4 && p.material === 0 && (json.materials ?? []).length === 1, `${(json.meshes ?? []).length} mesh(es), ${prims.length} primitive(s), ${(json.materials ?? []).length} material(s)`);
  add('attributes are position, normal and one set of texture coordinates', JSON.stringify(Object.keys(p.attributes ?? {}).sort()) === JSON.stringify(['NORMAL', 'POSITION', 'TEXCOORD_0']) && p.indices !== undefined && Object.keys(p).every((k) => ['attributes', 'indices', 'material', 'mode'].includes(k)), JSON.stringify(Object.keys(p.attributes ?? {})));
  const extras = ['cameras', 'animations', 'skins', 'extensions', 'extensionsRequired'].filter((k) => json[k] && (Array.isArray(json[k]) ? json[k].length : Object.keys(json[k]).length));
  add('no camera, animation, skin, light or required extension', extras.length === 0, extras.join(', ') || 'none');
  add('the only extension used is KHR_materials_specular', JSON.stringify(json.extensionsUsed) === JSON.stringify(['KHR_materials_specular']), JSON.stringify(json.extensionsUsed ?? []));
  const mat = json.materials?.[0] ?? {}, pbr = mat.pbrMetallicRoughness ?? {};
  const specular = mat.extensions?.KHR_materials_specular?.specularFactor;
  const matKeys = Object.keys(mat).sort();
  add('material: named, one base colour and one metallic-roughness texture, factors at 1', mat.name === spec.material && pbr.baseColorTexture?.index === 0 && pbr.baseColorTexture?.texCoord === 0 && pbr.metallicRoughnessTexture?.index === 1 && JSON.stringify(pbr.baseColorFactor ?? [1, 1, 1, 1]) === '[1,1,1,1]' && (pbr.metallicFactor ?? 1) === 1 && (pbr.roughnessFactor ?? 1) === 1 && JSON.stringify(matKeys) === JSON.stringify(['doubleSided', 'extensions', 'name', 'pbrMetallicRoughness']), 'keys: ' + matKeys.join(', '));
  add('material: opaque, single sided, no emission, no normal or occlusion map', (mat.alphaMode ?? 'OPAQUE') === 'OPAQUE' && mat.doubleSided === false && !(mat.emissiveFactor ?? [0, 0, 0]).some((v) => v !== 0) && !mat.normalTexture && !mat.occlusionTexture && !pbr.emissiveTexture, mat.emissiveFactor ? 'emissiveFactor ' + mat.emissiveFactor : mat.doubleSided ? 'double sided' : 'as specified');
  add('material: low specular through KHR_materials_specular', specular === SPECULAR, 'specularFactor ' + specular);
  const samplers = json.samplers ?? [], images = json.images ?? [], textures = json.textures ?? [];
  add('two textures from one clamped, trilinear sampler', textures.length === 2 && textures.every((t, i) => t.sampler === 0 && t.source === i && !t.extensions) && samplers.length === 1 && samplers[0].wrapS === 33071 && samplers[0].wrapT === 33071 && samplers[0].minFilter === 9987 && samplers[0].magFilter === 9729, samplers.map((s) => `${s.minFilter}/${s.magFilter} ${s.wrapS}/${s.wrapT}`).join(' ') || 'no sampler');
  add('both images are PNGs embedded in the binary chunk', images.length === 2 && images.every((image) => image.bufferView !== undefined && image.uri === undefined && image.mimeType === 'image/png'), images.map((image) => image.uri ? 'uri ' + image.uri : image.mimeType).join(', '));
  add(`both images are ${spec.atlas.join(' × ')}`, glb.images.length === 2 && glb.images.every((image) => image.width === spec.atlas[0] && image.height === spec.atlas[1]), glb.images.map((image) => `${image.width}×${image.height}`).join(', '));
  const buffers = json.buffers ?? [], views = json.bufferViews ?? [], accs = json.accessors ?? [];
  const binLength = chunks[1]?.length ?? 0;
  add('one buffer without a uri, its length the binary chunk without the padding', buffers.length === 1 && buffers[0].uri === undefined && binLength - buffers[0].byteLength >= 0 && binLength - buffers[0].byteLength < 4, `buffer ${buffers[0]?.byteLength} B, chunk ${binLength} B`);
  const [aPos, aNor, aUv, aIdx] = [p.attributes?.POSITION, p.attributes?.NORMAL, p.attributes?.TEXCOORD_0, p.indices].map((i) => accs[i] ?? {});
  const n = aPos.count ?? 0;
  const indicesAsWideAsNeeded = n < 65536 ? aIdx.componentType === 5123 : aIdx.componentType === 5125;
  add('accessors: float positions, normals and texture coordinates, indices no wider than needed', aPos.componentType === 5126 && aPos.type === 'VEC3' && aNor.componentType === 5126 && aNor.type === 'VEC3' && aNor.count === n && aUv.componentType === 5126 && aUv.type === 'VEC2' && aUv.count === n && indicesAsWideAsNeeded && aIdx.type === 'SCALAR' && aIdx.count % 3 === 0, `${n} vertices, ${aIdx.count / 3} triangles, indices ${aIdx.componentType === 5123 ? 'uint16' : aIdx.componentType === 5125 ? 'uint32' : aIdx.componentType}`);
  const viewsOk = views.length === 6 && views.every((v, i) => v.buffer === 0 && (v.byteOffset ?? 0) % 4 === 0 && (v.byteOffset ?? 0) + v.byteLength <= (buffers[0]?.byteLength ?? 0) && (i < 4 ? v.target === (i === 3 ? 34963 : 34962) && v.byteStride === undefined : v.target === undefined));
  add('buffer views: four for the mesh, two for the images, all inside the binary chunk', viewsOk, views.length + ' views');
  m.bytes = bytes;
  m.vertices = n;
  m.triangles = aIdx.count / 3;
  m.materials = (json.materials ?? []).length;
  m.textures = textures.length;
}

function geometry(name, prim, add, m) {
  const pos = prim.pos?.data, nor = prim.nor?.data, uv = prim.uv?.data, idx = prim.idx?.data;
  add('has position, normal, texture coordinates and indices', Boolean(pos && nor && uv && idx));
  if (!(pos && nor && uv && idx)) return;
  let finite = true;
  for (const a of [pos, nor, uv]) for (let i = 0; i < a.length; i++) if (!Number.isFinite(a[i])) finite = false;
  add('every coordinate is a finite number', finite);
  if (!finite) return;
  add('indices all point at vertices', idx.every((i) => i < pos.length / 3));
  let uvOut = 0;
  for (let i = 0; i < uv.length; i++) if (uv[i] < -1e-6 || uv[i] > 1 + 1e-6) uvOut++;
  add('texture coordinates lie between 0 and 1', uvOut === 0, uvOut + ' outside');
  const b = boundsOf(pos);
  m.bbox = b;
  let worst = 0;
  for (let i = 0; i < pos.length; i += 3) worst = Math.max(worst, Math.abs(Math.hypot(nor[i], nor[i + 1], nor[i + 2]) - 1));
  add('normals are unit length', worst < 1e-3, 'largest deviation ' + worst.toExponential(1));
  // The exported mesh splits its vertices along creases and texture seams, so faces that meet there do not share
  // an index. For the topology a corner is one whatever its normals and texture coordinates: join by position.
  const cornerOf = new Map(), corner = new Int32Array(pos.length / 3);
  for (let i = 0; i < pos.length; i += 3) {
    const key = pos[i] + ',' + pos[i + 1] + ',' + pos[i + 2];
    if (!cornerOf.has(key)) cornerOf.set(key, cornerOf.size);
    corner[i / 3] = cornerOf.get(key);
  }
  m.corners = cornerOf.size;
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
    for (const [p, q] of [
      [corner[a], corner[bb]],
      [corner[bb], corner[c]],
      [corner[c], corner[a]],
    ]) {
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
  m.openEdges = open;
  m.nonManifoldEdges = nonManifold;
  add('no missing faces: every edge is shared by exactly two faces', open === 0 && nonManifold === 0, `${edges.size} edges, ${open} open, ${nonManifold} shared by more than two`);
  add('no flipped faces: the two faces of an edge run opposite ways', sameWay === 0, sameWay + ' edge(s) with both faces the same way round');
  add('no degenerate triangles', degenerate === 0, degenerate + ' degenerate');
  const volume = new Map();
  for (let t = 0; t < idx.length / 3; t++) {
    const r = find(corner[idx[t * 3]]);
    volume.set(r, (volume.get(r) ?? 0) + triVolume[t]);
  }
  const volumes = [...volume.values()];
  const smallest = Math.min(...volumes), largest = Math.max(...volumes);
  const inward = volumes.filter((v) => v <= 1e-9).length;
  m.shells = volumes.length;
  m.smallestShell = smallest;
  m.largestShell = largest;
  add('every closed shell has its faces pointing outwards (positive volume)', volumes.length > 0 && inward === 0, `${volumes.length} shells, ${inward} inward; volumes ${smallest.toExponential(2)} to ${largest.toExponential(2)} m³`);
  m.normalAgreement = agree;
  add('vertex normals point the way their faces do', disagree === 0, `${disagree} disagree; smallest dot product ${agree.toFixed(3)}`);
}

function troughChecks(prim, add, m, waterY = TROUGH.waterY) {
  const pos = prim.pos.data, idx = prim.idx.data;
  const [wl, wd] = TROUGH.waterSize, hx = wl / 2, hz = wd / 2, H = TROUGH.height, floor = TROUGH.floorY;
  const fromAbove = (x, z) => {
    const hits = intersections(pos, idx, [x, 2, z], DOWN);
    return hits.length ? 2 - hits[0] : null;
  };
  // over the water rectangle, a centimetre inside its edge (nearer the edge the sloped wall rises to just under
  // the water; that the wall is there at all is the next check but one): nothing may stand near the water level
  let highest = -Infinity, rays = 0, missing = 0;
  for (let i = 0; i <= 24; i++)
    for (let k = 0; k <= 14; k++) {
      const y = fromAbove(-hx + 0.01 + ((wl - 0.02) * i) / 24 + JITTER[0], -hz + 0.01 + ((wd - 0.02) * k) / 14 + JITTER[1]);
      rays++;
      if (y === null) missing++;
      else highest = Math.max(highest, y);
    }
  m.cavityHighest = highest;
  add(`over the water rectangle (${wl} × ${wd} m) nothing stands above the water level`, missing === 0 && highest < waterY - 0.05, `${rays} rays, highest first hit at ${f3(highest)} m; water at ${f3(waterY)} m`);
  // 5 cm inside the water's edge, clear of the sloped wall: the floor with its fillet, and nothing above it
  let onFloor = 0, between = 0, middleRays = 0;
  for (let i = 0; i <= 20; i++)
    for (let k = 0; k <= 10; k++) {
      const y = fromAbove(-hx + 0.05 + ((wl - 0.1) * i) / 20 + JITTER[0], -hz + 0.05 + ((wd - 0.1) * k) / 10 + JITTER[1]);
      middleRays++;
      if (y === null || y > floor + 0.045) between++;
      else if (Math.abs(y - floor) <= 0.0015) onFloor++;
    }
  add(`the floor lies open under the water`, onFloor >= middleRays * 0.6, `${middleRays} rays 5 cm inside the water's edge, ${onFloor} on the floor at ${floor} m, the rest on its fillet`);
  add('nothing stands between the floor and the rim inside the cavity: no water is baked in', between === 0, between + ' surface(s) in between');
  let floorOff = 0, floorRays = 0;
  for (let i = 0; i <= 12; i++)
    for (let k = 0; k <= 6; k++) {
      const y = fromAbove(-0.38 + (0.76 * i) / 12 + JITTER[0], -0.21 + (0.42 * k) / 6 + JITTER[1]);
      floorRays++;
      floorOff = Math.max(floorOff, y === null ? Infinity : Math.abs(y - floor));
    }
  m.floorDeviation = floorOff;
  add(`the floor is flat at ${floor} m`, floorOff <= 0.0015, `${floorRays} rays, largest deviation ${mm(floorOff)}`);
  let leaks = 0, bottomOff = 0;
  for (let i = 0; i <= 24; i++)
    for (let k = 0; k <= 14; k++) {
      const hits = intersections(pos, idx, [-hx + 0.002 + ((wl - 0.004) * i) / 24 + JITTER[0], -1, -hz + 0.002 + ((wd - 0.004) * k) / 14 + JITTER[1]], UP);
      if (!hits.length) leaks++;
      else bottomOff = Math.max(bottomOff, Math.abs(-1 + hits[0]));
    }
  add('no leak: from below, every point of the water rectangle meets the bottom face at 0 m', leaks === 0 && bottomOff <= 0.0005, `${leaks} rays through, largest offset ${mm(bottomOff)}`);
  // at the water level: from the axis of the cavity outwards, the first thing met is the inner wall; how far it is
  // beyond the edge of the water rectangle is the gap (negative: the water's edge runs into the wall)
  let gapMax = -Infinity, gapMin = Infinity, gapRays = 0, noWall = 0, cornersOut = 0;
  const wall = (origin, dir, edge) => {
    const hits = intersections(pos, idx, origin, dir);
    gapRays++;
    if (!hits.length) noWall++;
    else if (edge === null) {
      const x = origin[0] + dir[0] * hits[0], z = origin[2] + dir[2] * hits[0];
      if (Math.abs(x) > hx + TOLERANCE.wallGap[1] || Math.abs(z) > hz + TOLERANCE.wallGap[1]) cornersOut++;
    } else (gapMin = Math.min(gapMin, hits[0] - edge)), (gapMax = Math.max(gapMax, hits[0] - edge));
  };
  for (let i = 0; i <= 24; i++) {
    const s = (i / 24 - 0.5) * (wl - 0.006) + JITTER[0];
    wall([s, waterY, 0], [0, 0, 1], hz);
    wall([s, waterY, 0], [0, 0, -1], hz);
  }
  for (let k = 0; k <= 12; k++) {
    const s = (k / 12 - 0.5) * (wd - 0.006) + JITTER[1];
    wall([0, waterY, s], [1, 0, 0], hx);
    wall([0, waterY, s], [-1, 0, 0], hx);
  }
  for (const [sx, sz] of [
    [1, 1],
    [1, -1],
    [-1, 1],
    [-1, -1],
  ])
    for (const d of [-0.02, -0.01, 0, 0.01, 0.02]) wall([0, waterY, d], [sx * Math.SQRT1_2, 0, sz * Math.SQRT1_2], null);
  m.waterGap = [gapMin, gapMax];
  add('at the water level the walls stand right against the water rectangle', noWall === 0 && cornersOut === 0 && gapMax <= TOLERANCE.wallGap[1] && gapMin >= TOLERANCE.wallGap[0], `${gapRays} rays, ${noWall} without a wall, ${cornersOut} corners open; wall from ${mm(gapMin)} (into the water) to ${mm(gapMax)} outside the water's edge`);
  // the rim: the top of the walls, the band from 20 mm to 62 mm inside the outer outline (inside the chamfer,
  // out to the lip, which is at 65 mm), sampled from above; its lowest point is the deepest chip
  const insetOf = (x, z) => {
    const r = 0.036, qx = Math.abs(x) - (L / 2 - r), qz = Math.abs(z) - (D / 2 - r);
    return -(Math.hypot(Math.max(qx, 0), Math.max(qz, 0)) + Math.min(Math.max(qx, qz), 0) - r);
  };
  let rimLow = Infinity, rimHigh = -Infinity, rimRays = 0, rimLowAt = null;
  const [L, D] = [TROUGH.length, TROUGH.depth];
  for (let i = 0; i <= 203; i++)
    for (let k = 0; k <= 135; k++) {
      const x = -L / 2 + (L * i) / 203 + JITTER[0], z = -D / 2 + (D * k) / 135 + JITTER[1];
      if (insetOf(x, z) > 0.062 || insetOf(x, z) < 0.02) continue;
      const y = fromAbove(x, z);
      if (y === null) continue;
      rimRays++;
      if (y < rimLow) (rimLow = y), (rimLowAt = [+x.toFixed(3), +z.toFixed(3)]);
      rimHigh = Math.max(rimHigh, y);
    }
  m.rimLowest = +rimLow.toFixed(4);
  m.rimLowestAt = rimLowAt;
  m.rimHighest = +rimHigh.toFixed(4);
  m.freeboard = +(rimLow - waterY).toFixed(4);
  add('the rim stays above the water, even where it is chipped', rimRays > 100 && rimLow - waterY >= TOLERANCE.rimFreeboard, `${rimRays} rays on the rim, from ${f3(rimLow)} (at ${rimLowAt?.join(', ')}) to ${f3(rimHigh)} m; lowest point ${f3(rimLow - waterY)} m above the water`);
  // the thickness of the wall just under the rim: in from outside at the middle of each side
  const thickness = [];
  for (const [origin, dir] of [
    [[1.5, H - 0.008, JITTER[1]], [-1, 0, 0]],
    [[-1.5, H - 0.008, -JITTER[1]], [1, 0, 0]],
    [[JITTER[0], H - 0.008, 1.5], [0, 0, -1]],
    [[-JITTER[0], H - 0.008, -1.5], [0, 0, 1]],
  ]) {
    const hits = intersections(pos, idx, origin, dir);
    if (hits.length >= 2) thickness.push(hits[1] - hits[0]);
  }
  m.rimWall = thickness;
  add('the wall under the rim is thick enough to read', thickness.length === 4 && thickness.every((t) => t >= TOLERANCE.rimWall[0] && t <= TOLERANCE.rimWall[1]), thickness.map(mm).join(', ') + ' on the four sides');
  const b = m.bbox, want = { min: [-L / 2, 0, -D / 2], max: [L / 2, H, D / 2] };
  const off = Math.max(...b.min.map((v, k) => Math.max(Math.abs(v - want.min[k]), Math.abs(b.max[k] - want.max[k]))));
  add(`the bounding box is ${L} × ${H} × ${D} m with the centre of the outer bottom at the origin`, off <= 0.001, `${b.size.map(f4).join(' × ')} m from ${b.min.map(f4).join(', ')}; largest deviation ${mm(off)}`);
}

function anvilChecks(prim, add, m) {
  const pos = prim.pos.data, idx = prim.idx.data;
  const faceY = ANVIL.faceY, top = ANVIL.stumpTop;
  // vertices on the flat of the face, away from its nibbled long edges
  let low = Infinity, high = -Infinity, nFace = 0;
  for (let i = 0; i < pos.length; i += 3)
    if (pos[i + 1] > faceY - 0.004 && Math.abs(pos[i + 2]) < 0.112 && pos[i] > -0.3 && pos[i] < 0.135) {
      nFace++;
      low = Math.min(low, pos[i + 1]);
      high = Math.max(high, pos[i + 1]);
    }
  m.faceLow = low;
  m.faceHigh = high;
  add(`the face is flat at ${faceY} m`, nFace > 200 && high <= faceY + 0.0005 && high - low <= TOLERANCE.faceFlat, `${nFace} vertices on the flat, from ${f4(low)} to ${f4(high)} m`);
  let topMost = -Infinity, lowMost = Infinity;
  for (let i = 0; i < pos.length; i += 3) (topMost = Math.max(topMost, pos[i + 1])), (lowMost = Math.min(lowMost, pos[i + 1]));
  add(`the face is the highest part, at ${faceY} m`, Math.abs(topMost - faceY) <= 0.0005, 'highest vertex at ' + f4(topMost) + ' m');
  // in one of the drying cracks: the open slits between the sectors, a few millimetres wide
  const inCrack = (x, z) => SPLITS.some(({ phi }) => Math.abs(Math.hypot(x, z) * Math.sin(Math.atan2(x, z) - phi)) < 0.007);
  // the sawn top around the iron: from above, every point of it outside the iron's footprint is the top
  let topLow = Infinity, topHigh = -Infinity, topRays = 0, topBad = 0;
  for (let i = -12; i <= 12; i++)
    for (let k = -12; k <= 12; k++) {
      const x = i * 0.025 + 0.0037, z = k * 0.025 - 0.0021;
      if (Math.hypot(x, z) > 0.3 || Math.abs(z) < 0.16 || inCrack(x, z)) continue; // under the iron's body, horn or foot
      const hits = intersections(pos, idx, [x, 2, z], DOWN);
      topRays++;
      if (!hits.length) topBad++;
      else (topLow = Math.min(topLow, 2 - hits[0])), (topHigh = Math.max(topHigh, 2 - hits[0]));
    }
  m.stumpTop = [topLow, topHigh];
  add(`the sawn top is whole at ${top} m all round the iron`, topRays > 100 && topBad === 0 && topLow >= top - 0.007 && topHigh <= top + 0.0015, `${topRays} rays, top from ${f4(topLow)} to ${f4(topHigh)} m (it has cupped)`);
  // the stump is round: at the height of the bark between the hoops, a ray in from every side meets the bark once
  // before it reaches the axis, neither less (a gap) nor more (a surface laid over another)
  let barkMin = Infinity, barkMax = -Infinity, barkBad = 0;
  const barkRays = 72;
  for (let k = 0; k < barkRays; k++) {
    const a = ((k + 0.37) / barkRays) * Math.PI * 2, sn = Math.sin(a), cs = Math.cos(a);
    const hits = intersections(pos, idx, [sn, 0.2, cs], [-sn, 0, -cs]).filter((d) => d < 0.94);
    if (hits.length !== 1) barkBad++;
    else (barkMin = Math.min(barkMin, 1 - hits[0])), (barkMax = Math.max(barkMax, 1 - hits[0]));
  }
  m.bark = [barkMin, barkMax];
  add('the stump is round: from every side the bark is met once between the hoops', barkBad === 0 && barkMin >= 0.29 && barkMax <= 0.38, `${barkRays} rays, bark ${f3(barkMin)}–${f3(barkMax)} m from the axis; ${barkBad} rays not met exactly once`);
  let bottomBad = 0, bottomRays = 0;
  for (let i = -13; i <= 13; i++)
    for (let k = -13; k <= 13; k++) {
      const x = i * 0.025 + 0.0021, z = k * 0.025 - 0.0037;
      if (Math.hypot(x, z) > 0.33 || inCrack(x, z)) continue;
      bottomRays++;
      const hits = intersections(pos, idx, [x, -1, z], UP);
      if (!hits.length || Math.abs(-1 + hits[0]) > 0.0005) bottomBad++;
    }
  add('the bottom is whole: from below, every point under the stump meets the bottom face at 0 m', bottomBad === 0 && bottomRays > 100, `${bottomRays} rays, ${bottomBad} off the bottom face`);
  // the ground ring: the vertices on the ground out at the bark, which run round the foot of the stump
  const outer = [];
  for (let i = 0; i < pos.length; i += 3) if (pos[i + 1] < 0.0005 && Math.hypot(pos[i], pos[i + 2]) > 0.3) outer.push([pos[i], pos[i + 2]]);
  const ring = outer.map(([x, z]) => Math.hypot(x, z));
  const rMean = ring.reduce((s, v) => s + v, 0) / Math.max(1, ring.length);
  const extent = outer.reduce((b, [x, z]) => [Math.min(b[0], x), Math.min(b[1], z), Math.max(b[2], x), Math.max(b[3], z)], [Infinity, Infinity, -Infinity, -Infinity]);
  const centre = [(extent[0] + extent[2]) / 2, (extent[1] + extent[3]) / 2]; // the middle of the ring's extent: its vertices cluster where the sectors have columns
  m.footDiameter = [2 * Math.min(...ring), 2 * rMean, 2 * Math.max(...ring)];
  m.footCentre = centre;
  add(`the stump is about ${ANVIL.stumpFoot} m across at the ground`, ring.length > 50 && Math.abs(2 * rMean - ANVIL.stumpFoot) <= 0.01 && 2 * Math.max(...ring) <= ANVIL.stumpFoot + 0.02, `${ring.length} vertices on the rim of the ground ring, ${f3(2 * Math.min(...ring))}–${f3(2 * Math.max(...ring))} m across, mean ${f3(2 * rMean)} m`);
  add('the origin is the centre of the stump bottom: the ground is at 0 m and nothing lies below it', Math.hypot(...centre) <= 0.008 && Math.abs(lowMost) <= 0.0005, `centre of the ground ring at ${centre.map(f4).join(', ')}, lowest vertex at ${f4(lowMost)} m`);
  // the horn: of the iron, the farthest point along +X is the tip of the horn; the farthest along −X the heel
  // (the iron's foot sits a few millimetres into the wood, so the iron starts just above the stump's top edge)
  let tip = -1, heel = -1;
  for (let i = 0; i < pos.length; i += 3) {
    if (pos[i + 1] <= top + 0.006) continue;
    if (tip < 0 || pos[i] > pos[tip]) tip = i;
    if (heel < 0 || pos[i] < pos[heel]) heel = i;
  }
  m.tip = [pos[tip], pos[tip + 1], pos[tip + 2]];
  m.heel = [pos[heel], pos[heel + 1], pos[heel + 2]];
  m.length = pos[tip] - pos[heel];
  add('the horn points along +X, its tip on the centre plane', pos[tip] >= 0.425 && Math.abs(pos[tip + 2]) <= 0.003 && pos[tip + 1] > 0.55 && pos[tip + 1] < 0.63, `tip at ${m.tip.map(f3).join(', ')} m`);
  add(`the iron is ${ANVIL.overallLength} m from heel to horn tip`, Math.abs(m.length - ANVIL.overallLength) <= 0.002 && pos[heel + 1] > 0.6 && pos[heel] < -0.3, `heel at ${m.heel.map(f3).join(', ')} m, tip at ${f3(pos[tip])} m: ${f3(m.length)} m`);
  // the holes: a ray from above drops into each and stops on its floor; elsewhere it stops on the face
  const drop = (x, z) => {
    const hits = intersections(pos, idx, [x + JITTER[0] * 0.3, 2, z + JITTER[1] * 0.3], DOWN);
    return hits.length ? 2 - hits[0] : null;
  };
  const hardy = drop(-0.262, 0), pritchel = drop(-0.223, 0), solid = [drop(0.0, 0.05), drop(-0.1, -0.05), drop(0.1, 0.0)];
  m.holes = { hardy, pritchel };
  add('the square hole and the round hole are cut into the face and have floors', hardy !== null && hardy < faceY - 0.045 && hardy > faceY - 0.065 && pritchel !== null && pritchel < faceY - 0.03 && pritchel > faceY - 0.05, `square hole floor at ${f3(hardy)} m, round hole floor at ${f3(pritchel)} m`);
  add('the face between the holes is solid', solid.every((y) => y !== null && Math.abs(y - faceY) <= 0.001), solid.map((y) => f3(y)).join(', ') + ' m');
  // the waist: the iron's half depth through the middle of its pedestal, from the foot up to where the body begins
  const halfDepth = (y) => {
    const hits = intersections(pos, idx, [-0.0825 + JITTER[0], y, -1], [0, 0, 1]);
    return hits.length ? 1 - hits[0] : null;
  };
  const profile = [];
  for (let y = 0.446; y <= 0.531; y += 0.003) {
    const h = halfDepth(y);
    if (h !== null) profile.push([+y.toFixed(3), h]);
  }
  const depths = profile.map(([, h]) => h);
  const body = halfDepth(0.56);
  const waist = profile.length ? Math.min(...depths) : null;
  m.waist = { foot: depths[0] ?? null, waist, at: waist === null ? null : profile[depths.indexOf(waist)][0], body };
  add('the iron is waisted: its foot and its body are both wider than the waist between them', profile.length >= 20 && body !== null && depths[0] >= waist * 1.2 && body >= waist * 1.15, `half depth ${depths[0] === undefined ? 'none' : mm(depths[0])} at the foot, ${waist === null ? 'none' : mm(waist)} at ${m.waist.at ?? '-'} m, ${body === null ? 'none' : mm(body)} under the body`);
  const b = m.bbox;
  add(`the whole is ${faceY} m tall and stands on the ground`, Math.abs(b.max[1] - faceY) <= 0.0005 && Math.abs(b.min[1]) <= 0.0005, `${b.size.map(f4).join(' × ')} m from ${b.min.map(f4).join(', ')}`);
}

// The texels the mesh can sample: every triangle's footprint in the atlas, a little widened for the bilinear
// reach of the sampler, then grown by two texels for the mip chain.
function usedTexels(prim, width, height) {
  const uv = prim.uv.data, idx = prim.idx.data, used = new Uint8Array(width * height);
  for (let t = 0; t < idx.length; t += 3) {
    const [ax, ay, bx, by, cx, cy] = [0, 1, 2].flatMap((k) => [uv[idx[t + k] * 2] * width, uv[idx[t + k] * 2 + 1] * height]);
    const x0 = Math.max(0, Math.floor(Math.min(ax, bx, cx)) - 1), x1 = Math.min(width - 1, Math.ceil(Math.max(ax, bx, cx)) + 1);
    const y0 = Math.max(0, Math.floor(Math.min(ay, by, cy)) - 1), y1 = Math.min(height - 1, Math.ceil(Math.max(ay, by, cy)) + 1);
    const sides = [
      [ax, ay, bx, by],
      [bx, by, cx, cy],
      [cx, cy, ax, ay],
    ].map(([x0, y0, x1, y1]) => {
      const ex = x1 - x0, ey = y1 - y0, len = Math.hypot(ex, ey) || 1;
      return [ey / len, -ex / len, -(ey * x0 - ex * y0) / len]; // signed distance of a point to the edge line
    });
    for (let y = y0; y <= y1; y++)
      for (let x = x0; x <= x1; x++) {
        const px = x + 0.5, py = y + 0.5;
        if (sides.every(([a, b, c]) => a * px + b * py + c >= -0.6)) used[y * width + x] = 1;
      }
  }
  let current = used;
  for (let pass = 0; pass < 2; pass++) {
    const next = Uint8Array.from(current);
    for (let y = 0; y < height; y++)
      for (let x = 0; x < width; x++) {
        if (current[y * width + x]) continue;
        if ((x > 0 && current[y * width + x - 1]) || (x < width - 1 && current[y * width + x + 1]) || (y > 0 && current[(y - 1) * width + x]) || (y < height - 1 && current[(y + 1) * width + x])) next[y * width + x] = 1;
      }
    current = next;
  }
  return current;
}

// The atlases are judged whole, because mipmaps reach every texel; the means are over what the mesh samples.
async function textureChecks(name, glb, prim, add, m) {
  const [base, mr] = glb.images;
  if (!(base && mr)) return;
  const used = usedTexels(prim, base.width, base.height);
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
  add(`the base colour atlas keeps to mid tones: no texel, sampled or not, is near white`, maxL <= TOLERANCE.texelLuma, `brightest texel ${maxL.toFixed(3)} linear luminance over the whole atlas; mean ${(sumL / Math.max(1, n)).toFixed(3)} over the ${n} texels the mesh samples, ${(100 * usedCount / used.length).toFixed(0)}% of it`);
  let minR = 1, maxR = 0, sumR = 0, metal = 0;
  const mch = mr.channels;
  for (let i = 0; i < count; i++) {
    const r = mr.pixels[i * mch + 1] / 255, t = mr.pixels[i * mch + 2] / 255;
    (minR = Math.min(minR, r)), (maxR = Math.max(maxR, r));
    if (!used[i]) continue;
    (sumR += r), (metal += t > 0.05 ? 1 : 0);
  }
  m.roughness = { min: +minR.toFixed(3), max: +maxR.toFixed(3), meanSampled: +(sumR / Math.max(1, n)).toFixed(3), metalSampled: +(metal / Math.max(1, n)).toFixed(3) };
  add('nothing is mirror-bright: roughness is high in every texel, so no mip level can turn glossy', minR >= TOLERANCE.minRoughness && sumR / Math.max(1, n) >= TOLERANCE.meanRoughness, `roughness ${minR.toFixed(2)}–${maxR.toFixed(2)} over the whole atlas, mean ${(sumR / Math.max(1, n)).toFixed(2)} where sampled; ${((100 * metal) / Math.max(1, n)).toFixed(0)}% of the sampled texels carry metal`);
}

// Everything the checks say about one GLB file.
async function inspect(name, file, { waterY = TROUGH.waterY } = {}) {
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
  const prim = glb.meshes[0]?.primitives[0];
  if (prim) {
    geometry(name, prim, add, m);
    if (!m.bbox) add('shape, cavity and textures could be checked', false, 'not with coordinates that are not all finite');
    else {
      if (name === 'trough') troughChecks(prim, add, m, waterY);
      else anvilChecks(prim, add, m);
      await textureChecks(name, glb, prim, add, m);
    }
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
  const root = doc.getRoot(), node = root.listNodes()[0], prim = node?.getMesh()?.listPrimitives()[0], mat = root.listMaterials()[0];
  const attribute = prim?.getAttribute('POSITION');
  return {
    nodes: root.listNodes().length,
    scenes: root.listScenes().length,
    meshes: root.listMeshes().length,
    materials: root.listMaterials().length,
    textures: root.listTextures().length,
    animations: root.listAnimations().length,
    cameras: root.listCameras().length,
    skins: root.listSkins().length,
    translation: node?.getTranslation().map((v) => +v.toFixed(6)),
    scale: node?.getScale().map((v) => +v.toFixed(6)),
    rotation: node?.getRotation().map((v) => +v.toFixed(6)),
    children: node?.listChildren().length,
    mode: prim?.getMode(),
    vertices: attribute?.getCount(),
    triangles: prim?.getIndices().getCount() / 3,
    min: Array.from(attribute?.getMin([]) ?? []).map((v) => +v.toFixed(4)),
    max: Array.from(attribute?.getMax([]) ?? []).map((v) => +v.toFixed(4)),
    emissive: mat?.getEmissiveFactor(),
    doubleSided: mat?.getDoubleSided(),
    alphaMode: mat?.getAlphaMode(),
    specular: mat?.getExtension('KHR_materials_specular')?.getSpecularFactor() ?? null,
    extensionsUsed: root.listExtensionsUsed().map((e) => e.extensionName),
    images: root.listTextures().map((t) => [t.getMimeType(), t.getSize(), t.getImage()?.length ?? 0]),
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
// An accessor's place in the binary chunk: its accessor and buffer view, where its data starts, and its element size.
function where(parts, index) {
  const acc = parts.json.accessors[index], view = parts.json.bufferViews[acc.bufferView];
  return { acc, view, start: (view.byteOffset ?? 0) + (acc.byteOffset ?? 0), n: COMPONENTS[acc.type], size: acc.componentType === 5126 ? 4 : 2 };
}
const dataView = (parts) => new DataView(parts.bin.buffer, parts.bin.byteOffset, parts.bin.byteLength);
// The four accessors of the mesh as typed arrays.
function arrays(parts) {
  const p = parts.json.meshes[0].primitives[0];
  const read = (index, Type) => {
    const { acc, start, n, size } = where(parts, index);
    const bytes = parts.bin.subarray(start, start + acc.count * n * size);
    return new Type(bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength));
  };
  return { pos: read(p.attributes.POSITION, Float32Array), nor: read(p.attributes.NORMAL, Float32Array), uv: read(p.attributes.TEXCOORD_0, Float32Array), idx: read(p.indices, Uint16Array) };
}
// Writes the buffer views again with some replaced, in their order, each starting on a four-byte boundary.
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
// Puts the mesh's arrays back into the file.
function putArrays(parts, data) {
  const p = parts.json.meshes[0].primitives[0];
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
// Adds a closed box to the mesh as a shell of its own, its faces wound outwards.
function addBox(parts, [x0, y0, z0], [x1, y1, z1]) {
  const a = arrays(parts), corners = [
    [x0, y0, z0], [x1, y0, z0], [x1, y0, z1], [x0, y0, z1], [x0, y1, z0], [x1, y1, z0], [x1, y1, z1], [x0, y1, z1],
  ];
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
  putArrays(parts, { pos: Float32Array.from(pos), nor: Float32Array.from(nor), uv: Float32Array.from(uv), idx: Uint16Array.from(idx) });
}
const secondMaterial = (p) => {
  p.json.materials.push({ name: 'other' });
  const q = p.json.meshes[0].primitives[0];
  p.json.meshes[0].primitives.push({ ...q, material: 1 });
};

const tmp = await mkdtemp(path.join(tmpdir(), 'props-verify-'));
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
  check('the props directory holds the two GLBs and props.json, nothing else', JSON.stringify(entries) === JSON.stringify(['anvil.glb', 'props.json', 'quench_trough.glb']), entries.join(', '));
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
    check(`build-props.mjs --out <临时目录>/${path.basename(dir)} succeeds`, r.status === 0, r.status === 0 ? firstLine(r) : both(r).trim());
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
  const only = run(build, ['--out', c, '--only', 'anvil']);
  const onlyFiles = (await readdir(c).catch(() => [])).sort();
  check('--only anvil writes anvil.glb alone, the same bytes', only.status === 0 && JSON.stringify(onlyFiles) === JSON.stringify(['anvil.glb']) && (await readFile(path.join(c, 'anvil.glb'))).equals(built[a].anvil), onlyFiles.join(', ') || firstLine(only));

  // ---- the files themselves
  section('GLB 结构、法线与缺面（自有读取器）');
  for (const name of Object.keys(SPECS)) {
    const { results, measures: m } = await inspect(name, delivered[name].data ? delivered[name].file : path.join(a, SPECS[name].file));
    report(results);
    measures[name] = m;
  }
  section('独立解析（glTF-Transform）');
  const coreVersion = JSON.parse(await readFile(path.join(repoRoot, 'node_modules', '@gltf-transform', 'core', 'package.json'), 'utf8')).version;
  for (const name of Object.keys(SPECS)) {
    const other = await independent(delivered[name].data ? delivered[name].file : path.join(a, SPECS[name].file)).catch((e) => ({ error: e.message }));
    const mine = measures[name];
    const flat = other.error ? other : Object.fromEntries(Object.entries(other).map(([k, v]) => [k, JSON.stringify(v)]));
    report([
      { name: `${name}: read by glTF-Transform ${coreVersion}`, pass: !other.error, detail: other.error ?? '' },
      {
        name: `${name}: one scene, one node without a transform or children, one mesh, one material, two textures, no animation, camera or skin`,
        pass: !other.error && other.nodes === 1 && other.scenes === 1 && other.meshes === 1 && other.materials === 1 && other.textures === 2 && other.animations === 0 && other.cameras === 0 && other.skins === 0 && other.children === 0 && flat.translation === '[0,0,0]' && flat.rotation === '[0,0,0,1]' && flat.scale === '[1,1,1]',
        detail: other.error ? '' : `node at ${flat.translation}, rotated ${flat.rotation}, scaled ${flat.scale}`,
      },
      { name: `${name}: ${mine.triangles} triangles, ${mine.vertices} vertices, triangles mode`, pass: !other.error && other.mode === 4 && other.triangles === mine.triangles && other.vertices === mine.vertices, detail: other.error ? '' : `${other.triangles} triangles, ${other.vertices} vertices, mode ${other.mode}` },
      {
        name: `${name}: the same bounding box from the accessor's min and max`,
        pass: !other.error && other.min.every((v, k) => Math.abs(v - mine.bbox.min[k]) <= 5e-5) && other.max.every((v, k) => Math.abs(v - mine.bbox.max[k]) <= 5e-5),
        detail: other.error ? '' : `${other.min.join(', ')} to ${other.max.join(', ')}`,
      },
      {
        name: `${name}: opaque, single sided, no emission, specular ${SPECULAR}, two embedded PNGs`,
        pass: !other.error && other.alphaMode === 'OPAQUE' && other.doubleSided === false && flat.emissive === '[0,0,0]' && other.specular === SPECULAR && other.images.length === 2 && other.images.every(([type, , bytes]) => type === 'image/png' && bytes > 0),
        detail: other.error ? '' : `emissive ${flat.emissive}, specular ${other.specular}, images ${other.images.map(([t, [w, h], bytes]) => `${t} ${w}×${h} ${bytes} B`).join(' + ')}`,
      },
      { name: `${name}: glTF-Transform lists KHR_materials_specular as the only extension`, pass: !other.error && JSON.stringify(other.extensionsUsed) === JSON.stringify(['KHR_materials_specular']), detail: other.error ? '' : JSON.stringify(other.extensionsUsed) },
    ]);
  }

  // ---- quoted against the game, read only
  section('与场景代码的一致（只读）');
  const town = await readFile(townBuilder, 'utf8').catch(() => '');
  const forgeBody = town.includes('func _build_central_great_forge') ? town.slice(town.indexOf('func _build_central_great_forge')).split(/\nfunc /)[0] : '';
  const numbers = (text, re, label) => {
    const m = text.match(re);
    if (!m) {
      check(`${label}: found in the script`, false, 'not found: ' + re);
      return null;
    }
    return m.slice(1).map(Number);
  };
  const forgeRoot = numbers(forgeBody, /root\.position = Vector3\((-?[\d.]+), (-?[\d.]+), (-?[\d.]+)\)/, 'the forge root');
  const forgeLight = numbers(forgeBody, /forge_light\.position = Vector3\((-?[\d.]+), (-?[\d.]+), (-?[\d.]+)\)/, 'the forge light');
  const anvilAt = numbers(forgeBody, /anvil\.position = Vector3\((-?[\d.]+), (-?[\d.]+), (-?[\d.]+)\)/, 'the anvil origin');
  const basinAt = numbers(forgeBody, /stone_basin\.position = Vector3\((-?[\d.]+), (-?[\d.]+), (-?[\d.]+)\)/, 'the basin origin');
  const installed = path.join(gameProject, 'assets', 'props', 'red_iron');
  for (const [key, {file}] of Object.entries(SPECS)) {
    const actual = await readFile(path.join(installed, file)).catch(() => null);
    check(file + ' installed and referenced by the forge', !!actual && actual.equals(delivered[key].data) && forgeBody.includes('res://assets/props/red_iron/' + file));
  }
  const waterSize = numbers(forgeBody, /basin_surface\.size = Vector2\((-?[\d.]+), (-?[\d.]+)\)/, 'the water plane');
  const waterAt = numbers(forgeBody, /basin_water\.position = Vector3\((-?[\d.]+), (-?[\d.]+), (-?[\d.]+)\)/, 'the water plane');
  const same = (x, y) => Boolean(x && y) && x.every((v, k) => Math.abs(v - y[k]) <= 1e-9);
  check('the stand-in scene of the phone panel has the forge, its light and its two props where the script has them', same(forgeRoot, FORGE.at) && same(forgeLight, FORGE.light) && same(anvilAt, FORGE.anvil) && same(basinAt, FORGE.trough), `forge (${forgeRoot}), light (${forgeLight}), anvil (${anvilAt}), basin (${basinAt})`);
  if (meta) {
    check('props.json quotes the anvil at the scene origin', same(anvilAt && [anvilAt[0], 0, anvilAt[2]], meta.anvil.forgeOffset), `scene (${anvilAt}), props.json (${meta.anvil.forgeOffset})`);
    check('props.json quotes the trough where the scene has its basin', same(basinAt && [basinAt[0], 0, basinAt[2]], meta.trough.forgeOffset), `scene (${basinAt}), props.json (${meta.trough.forgeOffset})`);
    check('the trough dimensions match the scene asset', same(meta.trough.outer, [TROUGH.length, TROUGH.height, TROUGH.depth]));
    check('the suggested water plane is the size the scene already uses', same(waterSize, TROUGH.waterSize) && same(waterSize, meta.trough.waterSize), `scene (${waterSize}), model ${TROUGH.waterSize}`);
    check('the installed water is centred inside the basin and below the rim', meta.trough.waterLevel === TROUGH.waterY && waterAt !== null && TROUGH.waterY < TROUGH.height && same(waterAt, [FORGE.trough[0], TROUGH.waterY, FORGE.trough[2]]), `scene plane at ${waterAt?.[1]} m, rim ${TROUGH.height} m, suggested ${TROUGH.waterY} m`);
    check('props.json records the delivered files', Object.keys(SPECS).every((name) => meta.files[name].bytes === delivered[name].data?.length && meta.files[name].sha256 === sha256(delivered[name].data)), Object.keys(SPECS).map((name) => hex(delivered[name].data)).join(', '));
    check('props.json quotes the anvil as the task specifies it', meta.anvil.faceHeight === ANVIL.faceY && meta.anvil.stumpHeight === ANVIL.stumpTop && meta.anvil.stumpFootDiameter === ANVIL.stumpFoot && meta.anvil.horn === '+X', `face ${meta.anvil.faceHeight} m, stump ${meta.anvil.stumpHeight} m tall and ${meta.anvil.stumpFootDiameter} m across, horn ${meta.anvil.horn}`);
  }
  const rig = await readFile(cameraRig, 'utf8').catch(() => '');
  const rigNumbers = {
    distance: numbers(rig, /@export var explore_distance := ([\d.]+)/, 'explore_distance'),
    mobileMult: numbers(rig, /const MOBILE_EXPLORE_DIST_MULT := ([\d.]+)/, 'MOBILE_EXPLORE_DIST_MULT'),
    zoom: numbers(rig, /_target_zoom_scale = clampf\(_target_zoom_scale \+ delta_scale, ([\d.]+), ([\d.]+)\)/, 'the zoom range'),
  };
  check("the explore camera numbers the sheet quotes are the rig's", rigNumbers.distance?.[0] === EXPLORE.distance && rigNumbers.mobileMult?.[0] === EXPLORE.mobileMult && rigNumbers.zoom?.[0] === EXPLORE.zoomMin && rigNumbers.zoom?.[1] === EXPLORE.zoomMax, `rig: ${rigNumbers.distance} × ${rigNumbers.mobileMult}, zoom ${rigNumbers.zoom}; compose-sheet.mjs: ${JSON.stringify(EXPLORE)}`);
  if (recordText) {
    const names = ['anvil.glb', 'quench_trough.glb', 'tools/red-iron-forge-props/', 'docs/visuals/red-iron-forge-props.png', '离线模型预览'];
    check('the verification record names both files, the tools, the sheet and its label', names.every((s) => recordText.includes(s)), names.filter((s) => !recordText.includes(s)).join(', ') || 'all named');
    check('the verification record quotes the delivered files by digest', recordText.includes(hex(delivered.anvil.data)) && recordText.includes(hex(delivered.trough.data)), `${hex(delivered.anvil.data)}, ${hex(delivered.trough.data)}`);
  }

  // ---- the sheet
  section('预览图');
  const sheetAgain = path.join(tmp, 'sheet.png');
  const summary = await composeSheet(propsDir, sheetAgain);
  const again = await readFile(sheetAgain);
  check('the sheet is cut again from the delivered GLBs, the same bytes', sheetBytes && again.equals(sheetBytes), sheetBytes ? `${summary.width}×${summary.height}, ${hex(again)} (${again.length} bytes)` : 'missing');
  const composeSource = await readFile(compose, 'utf8');
  check('every sheet is titled with "离线模型预览 · 非游戏截图"', LABEL === '离线模型预览 · 非游戏截图' && composeSource.includes("'红铁镇大锻炉两侧道具 · ' + LABEL"));
  if (sheetBytes) {
    const raw = await sharp(sheetBytes).raw().toBuffer({ resolveWithObject: true });
    let gold = 0;
    for (let y = 0; y < 70; y++) for (let x = 0; x < raw.info.width; x++) {
      const p = (y * raw.info.width + x) * raw.info.channels;
      if (raw.data[p] === 0xff && raw.data[p + 1] === 0xd2 && raw.data[p + 2] === 0x57) gold++;
    }
    check('the delivered sheet carries the gold title at its top', gold > 200, gold + ' title pixels');
    check('the delivered sheet is 1920 pixels wide and holds three rows', raw.info.width === 1920 && raw.info.height > 1700, `${raw.info.width}×${raw.info.height}`);
    measures.sheet = { width: raw.info.width, height: raw.info.height, bytes: sheetBytes.length, sha256: hex(sheetBytes, 16) };
  }
  const t = summary.tile;
  measures.tile = { projected: t.projected, pxPerMetreAtHearth: t.pxPerMetreAtHearth, luma: t.luma, crop: t.crop };
  const smallestProp = Math.max(t.luma.anvil.max, t.luma.trough.max);
  check('in the phone panel the hearth is the brightest thing: both props stay darker than its opening', t.luma.hearth.mean - smallestProp >= 20 && t.luma.anvil.pixels > 100 && t.luma.trough.pixels > 100, `luma 0–255: hearth ${t.luma.hearth.mean} mean / ${t.luma.hearth.max} max over ${t.luma.hearth.pixels} px; anvil ${t.luma.anvil.max} max over ${t.luma.anvil.pixels} px, trough ${t.luma.trough.max} max over ${t.luma.trough.pixels} px`);
  check('in the phone panel both props cover enough pixels to be told apart', Object.values(t.projected).every((b) => b.width >= 20 && b.height >= 16), `anvil ${t.projected.anvil.width}×${t.projected.anvil.height} px, trough ${t.projected.trough.width}×${t.projected.trough.height} px at ${t.pxPerMetreAtHearth} px/m`);
  const inside = (b) => b.left > t.crop.left + 3 && b.left + b.width < t.crop.left + t.crop.width - 3 && b.top > t.crop.top + 3 && b.top + b.height < t.crop.top + t.crop.height - 3;
  check('the enlargement takes both props in whole', inside(t.projected.anvil) && inside(t.projected.trough), `crop ${JSON.stringify(t.crop)}; anvil at ${t.projected.anvil.left},${t.projected.anvil.top}; trough at ${t.projected.trough.left},${t.projected.trough.top}`);

  // ---- refusals
  section('拒绝写入的位置');
  const refusals = [
    [build, ['--out', path.join(gameProject, 'assets', 'props-check')], 'game project', path.join(gameProject, 'assets', 'props-check')],
    [build, ['--out', path.join(artifactsRoot, 'red-iron-hearth', 'x')], 'Refusing to write into'],
    [build, ['--out', path.join(artifactsRoot, 'red-iron-plumes', 'x')], 'Refusing to write into'],
    [build, ['--out', artifactsRoot], 'Refusing to write into'],
    [build, ['--out', path.join(here, 'out')], 'Refusing to write into', path.join(here, 'out')],
    [build, ['--out', path.join(repoRoot, 'docs', 'visuals', 'props')], 'Refusing to write into'],
    [compose, ['--props', propsDir, '--out', path.join(gameProject, 'assets', 'props-sheet.png')], 'Refusing to write', path.join(gameProject, 'assets', 'props-sheet.png')],
    [compose, ['--props', propsDir, '--out', path.join(repoRoot, 'docs', 'verification', 'props-sheet.png')], 'Refusing to write', path.join(repoRoot, 'docs', 'verification', 'props-sheet.png')],
    [compose, ['--props', propsDir, '--out', path.join(repoRoot, 'docs', 'red-iron-forge-props.png')], 'Refusing to write', path.join(repoRoot, 'docs', 'red-iron-forge-props.png')],
  ];
  for (const [script, scriptArgs, expected, mustBeAbsent] of refusals) {
    const r = run(script, scriptArgs);
    const out = both(r);
    check(`${path.basename(script)} refuses --out ${rel(scriptArgs[scriptArgs.indexOf('--out') + 1])}`, r.status !== 0 && out.includes(expected) && (!mustBeAbsent || !(await exists(mustBeAbsent))), (out.split('\n').find((l) => l.includes('Refusing')) ?? firstLine(r)).slice(0, 120));
  }
  // a symbolic link as the output file, and a link to the game project as the output directory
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
  const cases = [
    ['trough', 'flipped triangle', async (p) => { const a = arrays(p); [a.idx[22], a.idx[23]] = [a.idx[23], a.idx[22]]; putArrays(p, a); }, ['no flipped faces', 'vertex normals point']],
    ['trough', 'hole', async (p) => { const a = arrays(p); putArrays(p, { ...a, idx: Uint16Array.from([...a.idx.slice(0, 21), ...a.idx.slice(27)]) }); }, ['no missing faces']],
    ['trough', 'inverted shell', async (p) => { const a = arrays(p); for (let t = 0; t < a.idx.length; t += 3) [a.idx[t + 1], a.idx[t + 2]] = [a.idx[t + 2], a.idx[t + 1]]; putArrays(p, a); }, ['faces pointing outwards']],
    ['trough', 'root moved', async (p) => { p.json.nodes[0].translation = [2.2, 0, 0.9]; }, ['one scene with one node']],
    ['trough', 'root scaled', async (p) => { p.json.nodes[0].scale = [2, 2, 2]; }, ['one scene with one node']],
    ['trough', 'root rotated', async (p) => { p.json.nodes[0].rotation = [0, 0.7071068, 0, 0.7071068]; }, ['one scene with one node']],
    ['trough', 'emissive material', async (p) => { p.json.materials[0].emissiveFactor = [1, 0.5, 0.1]; }, ['no emission']],
    ['trough', 'NaN normal', async (p) => { dataView(p).setFloat32(where(p, 1).start + 36, NaN, true); }, ['finite number']],
    ['trough', 'zero normal', async (p) => { const s = where(p, 1).start + 36; for (let k = 0; k < 3; k++) dataView(p).setFloat32(s + k * 4, 0, true); }, ['unit length']],
    ['trough', 'light', async (p) => { p.json.extensions = { KHR_lights_punctual: { lights: [{ type: 'point' }] } }; p.json.extensionsUsed.push('KHR_lights_punctual'); p.json.nodes.push({ name: 'lamp', extensions: { KHR_lights_punctual: { light: 0 } } }); p.json.scenes[0].nodes.push(1); }, ['no camera, animation', 'the only extension', 'one scene with one node']],
    ['trough', 'external image', async (p) => { p.json.images[0] = { uri: 'basecolor.png' }; }, ['readable as a GLB']],
    ['trough', 'double sided', async (p) => { p.json.materials[0].doubleSided = true; }, ['single sided']],
    ['trough', 'second material', secondMaterial, ['one mesh with one triangle primitive and one material']],
    ['trough', 'full specular', async (p) => { p.json.materials[0].extensions.KHR_materials_specular.specularFactor = 1; }, ['low specular']],
    ['trough', 'oversized', async (p) => { const a = arrays(p); for (let i = 0; i < a.pos.length; i++) a.pos[i] *= 1.05; putArrays(p, a); }, ['bounding box']],
    ['trough', 'scene offset baked into the vertices', async (p) => { const a = arrays(p); for (let i = 0; i < a.pos.length; i += 3) a.pos[i] += 2.2; putArrays(p, a); }, ['bounding box']],
    ['trough', 'index out of range', async (p) => { const a = arrays(p); a.idx[0] = a.pos.length / 3; putArrays(p, a); }, ['indices all point']],
    ['trough', 'texture coordinate outside the atlas', async (p) => { const a = arrays(p); a.uv[0] = 1.5; putArrays(p, a); }, ['texture coordinates lie between']],
    ['trough', 'baked water', async (p) => { const [wl, wd] = TROUGH.waterSize; addBox(p, [-wl / 2, TROUGH.waterY - 0.001, -wd / 2], [wl / 2, TROUGH.waterY, wd / 2]); }, ['no water is baked in', 'the water rectangle']],
    ['trough', 'baked ground slab', async (p) => { addBox(p, [-0.8, -0.01, -0.6], [0.8, 0, 0.6]); }, ['bounding box', 'meets the bottom face']],
    [
      'trough',
      'brightened atlas',
      async (p) => {
        const view = p.json.bufferViews[p.json.images[0].bufferView];
        const { data, info } = await sharp(p.bin.subarray(view.byteOffset, view.byteOffset + view.byteLength)).raw().toBuffer({ resolveWithObject: true });
        for (let i = 0; i < data.length; i++) data[i] = Math.min(255, Math.round(data[i] * 1.6));
        repack(p, new Map([[p.json.images[0].bufferView, await sharp(data, { raw: { width: info.width, height: info.height, channels: info.channels } }).png().toBuffer()]]));
      },
      ['near white'],
    ],
    ['anvil', 'horn turned to −X', async (p) => { const a = arrays(p); for (let i = 0; i < a.pos.length; i += 3) (a.pos[i] = -a.pos[i]), (a.nor[i] = -a.nor[i]); for (let t = 0; t < a.idx.length; t += 3) [a.idx[t + 1], a.idx[t + 2]] = [a.idx[t + 2], a.idx[t + 1]]; putArrays(p, a); }, ['the horn points along +X']],
    ['anvil', 'face raised at one end', async (p) => { const a = arrays(p); for (let i = 0; i < a.pos.length; i += 3) if (a.pos[i + 1] > 0.6) a.pos[i + 1] += 0.006 * (a.pos[i] + 0.36); putArrays(p, a); }, ['the face is flat', 'the face is the highest']],
    ['anvil', 'stump off the origin', async (p) => { const a = arrays(p); for (let i = 0; i < a.pos.length; i += 3) a.pos[i] += 0.02; putArrays(p, a); }, ['the origin is the centre of the stump bottom']],
    ['anvil', 'holes filled', async (p) => { addBox(p, [-0.272, 0.62, -0.009], [-0.252, 0.68, 0.009]); addBox(p, [-0.23, 0.63, -0.007], [-0.216, 0.68, 0.007]); }, ['cut into the face and have floors']],
    ['anvil', 'waist filled', async (p) => { addBox(p, [-0.26, 0.445, -0.14], [0.095, 0.6, 0.14]); }, ['waisted']],
    [
      'anvil',
      'a third of the stump taken away',
      async (p) => {
        // what a sector swept over its neighbours leaves behind: nothing of the stump between 160° and 290°
        const a = arrays(p), keep = [];
        for (let t = 0; t < a.idx.length; t += 3) {
          const gone = [0, 1, 2].every((k) => {
            const i = a.idx[t + k] * 3, th = Math.atan2(a.pos[i], a.pos[i + 2]);
            return a.pos[i + 1] < 0.442 && Math.hypot(a.pos[i], a.pos[i + 2]) > 0.2 && th > 2.8 && th < 5.06;
          });
          if (!gone) keep.push(a.idx[t], a.idx[t + 1], a.idx[t + 2]);
        }
        putArrays(p, { ...a, idx: Uint16Array.from(keep) });
      },
      ['the stump is round', 'the sawn top is whole', 'the bottom is whole', 'no missing faces'],
    ],
    ['anvil', 'second material', secondMaterial, ['one mesh with one triangle primitive and one material']],
  ];
  for (const [name, label, change, expected] of cases) {
    let file;
    try {
      file = await broken(name, label, change);
    } catch (e) {
      check(`${name} broken as "${label}": the copy can be made`, false, e.message);
      continue;
    }
    const { results } = await inspect(name, file);
    const failed = results.filter((r) => !r.pass);
    const missed = expected.filter((e) => !failed.some((r) => r.name.includes(e)));
    check(`${name} broken as "${label}" is caught`, missed.length === 0, missed.length ? 'not noticed: ' + missed.join('; ') : 'fails: ' + failed.map((r) => r.name.split(': ')[1]).join('; '));
  }
  {
    const { results } = await inspect('trough', delivered.trough.data ? delivered.trough.file : path.join(a, 'quench_trough.glb'), { waterY: TROUGH.height + 0.02 });
    const failed = results.filter((r) => !r.pass);
    check('a water level above the rim is caught', ['the walls stand right against', 'the rim stays above the water'].every((e) => failed.some((r) => r.name.includes(e))), 'fails: ' + failed.map((r) => r.name.split(': ')[1]).join('; '));
  }
  for (const [label, noticed] of [
    ['root moved', (o) => JSON.stringify(o.translation) !== '[0,0,0]'],
    ['root scaled', (o) => JSON.stringify(o.scale) !== '[1,1,1]'],
  ]) {
    const other = await independent(path.join(mutants, `trough-${label}.glb`)).catch((e) => ({ error: e.message }));
    check(`glTF-Transform also sees the copy broken as "${label}"`, !other.error && noticed(other), other.error ?? `node at ${JSON.stringify(other.translation)}, scaled ${JSON.stringify(other.scale)}`);
  }
  const external = await independent(path.join(mutants, 'trough-external image.glb')).catch((e) => ({ error: e.message }));
  check('glTF-Transform also refuses the copy with an external image', Boolean(external.error) || external.images.some(([, , bytes]) => !bytes), external.error ?? JSON.stringify(external.images));
  const brightDir = path.join(tmp, 'bright'), bright = path.join(tmp, 'sheet-bright.png');
  await mkdir(brightDir);
  await writeFile(path.join(brightDir, 'anvil.glb'), built[a].anvil);
  await writeFile(path.join(brightDir, 'quench_trough.glb'), await readFile(path.join(mutants, 'trough-brightened atlas.glb')));
  await composeSheet(brightDir, bright);
  const other = await readFile(bright);
  check('a sheet cut from the brightened atlas is not the delivered sheet', sheetBytes && !other.equals(sheetBytes), hex(other) + ' against ' + hex(sheetBytes ?? Buffer.alloc(0)));
} catch (e) {
  failures++;
  total++;
  console.log('FAIL the checks ran to the end\n' + (e.stack || e.message));
} finally {
  if (args.keep) console.log('kept ' + tmp);
  else await rm(tmp, { recursive: true, force: true });
}
console.log(`\nPROPS_VERIFY checks=${total} failures=${failures}`);
console.log('PROPS_MEASURES ' + JSON.stringify(measures));
process.exitCode = failures ? 1 : 0;
