// Builds the two props from source and writes anvil.glb and quench_trough.glb, textures embedded, plus props.json
// with what the files measure. Nothing here touches the game project: wiring the props in is the reviewer's step.
// Usage: node tools/red-iron-forge-props/build-props.mjs [--out <dir>] [--only anvil|trough]
// Run from any directory with Node 22+ and the project's dev dependencies installed (sharp).
import { mkdir } from 'node:fs/promises';
import { createHash } from 'node:crypto';
import path from 'node:path';
import { makeAtlas } from './atlas.mjs';
import { bounds, finish } from './mesh.mjs';
import { readGlb, writeGlb } from './glb.mjs';
import { fail, parseArgs, propsOut, requireNode22, resolvePropsDir, writeFileSafe, writeJson } from './props-lib.mjs';
import { buildTrough, openingAt, troughPatches, TROUGH } from './trough.mjs';

const GENERATOR = 'SplatBlade red-iron-forge-props';
const SPECULAR = 0.4; // through KHR_materials_specular: fewer highlights than the default dielectric
const SPEC = 'metres, +Y up, +Z towards the plaza, long side along X, one root node at the origin without translation, rotation or scale';
const USAGE = `usage: node tools/red-iron-forge-props/build-props.mjs [--out <dir>] [--only <name>]
  --out <dir>     where to write the GLBs; default artifacts/red-iron-forge-props/ under the repository root
  --only <name>   build just anvil or trough`;
requireNode22();
const args = parseArgs(process.argv.slice(2), USAGE, ['out', 'only']);

const PROPS = {
  anvil: {
    file: 'anvil.glb',
    material: 'anvil_iron_and_oak',
    atlas: 512,
    build: async () => (await import('./anvil.mjs')).buildAnvil(),
  },
  trough: {
    file: 'quench_trough.glb',
    material: 'quench_trough_stone',
    atlas: 1024,
    build: async () => ({ shells: buildTrough(), patches: troughPatches() }),
  },
};

const sha256 = (data) => createHash('sha256').update(data).digest('hex');

// Builds one prop into `dir` and returns what the written file measures when read back.
async function build(name, dir) {
  const def = PROPS[name];
  if (!def) fail('Unknown prop "' + name + '". Known: ' + Object.keys(PROPS).join(', '));
  const { shells, patches } = await def.build();
  const model = finish(shells);
  if (model.open || model.nonManifold || model.torn) fail(def.file + ': ' + model.open + ' open edge(s), ' + model.nonManifold + ' non-manifold edge(s), ' + model.torn + ' inconsistently wound edge(s) in ' + JSON.stringify(model.shells));
  const atlas = makeAtlas({ width: def.atlas, patches });
  const uv = new Float32Array(model.vertices * 2);
  for (let i = 0; i < model.vertices; i++) {
    const [U, V] = atlas.uv(model.uv[i * 3], model.uv[i * 3 + 1], model.uv[i * 3 + 2]);
    uv[i * 2] = U;
    uv[i * 2 + 1] = V;
  }
  const png = await atlas.png();
  const glb = await writeGlb(null, {
    name,
    model: { ...model, uv },
    baseColor: { name: name + '_basecolor', png: png.baseColor, width: atlas.width, height: atlas.height },
    metallicRoughness: { name: name + '_metallic_roughness', png: png.metallicRoughness, width: atlas.width, height: atlas.height },
    material: def.material,
    generator: GENERATOR,
    specularFactor: SPECULAR,
  });
  const file = path.join(dir, def.file);
  await writeFileSafe(file, glb);
  // read it back and measure the file, not the mesh in memory
  const back = await readGlb(file);
  const box = bounds(back.meshes[0].primitives[0].pos.data);
  const summary = {
    file: def.file,
    bytes: back.bytes,
    sha256: sha256(glb),
    bbox: { min: box.min.map((v) => +v.toFixed(4)), max: box.max.map((v) => +v.toFixed(4)), size: box.size.map((v) => +v.toFixed(4)) },
    triangles: back.meshes.reduce((s, m) => s + m.primitives.reduce((t, p) => t + p.idx.count / 3, 0), 0),
    vertices: back.meshes[0].primitives[0].pos.count,
    meshes: back.meshes.length,
    materials: back.json.materials.length,
    textures: back.images.map((image) => image.width + '×' + image.height + ' ' + image.mimeType + ' ' + image.bytes + ' bytes'),
    shells: model.shells.map((shell) => ({ name: shell.name, triangles: shell.triangles, pieces: shell.components })),
    atlas: { width: atlas.width, height: atlas.height, fill: +atlas.fill.toFixed(3), patches: Object.fromEntries(Object.entries(atlas.rects).map(([key, rect]) => [key, [rect.w, rect.h]])) },
  };
  console.log(`${def.file}  ${summary.bytes} bytes, ${summary.triangles} triangles, ${summary.vertices} vertices, ${summary.materials} material, ${summary.textures.join(' + ')}`);
  console.log(`  bbox ${summary.bbox.size.join(' × ')} from ${summary.bbox.min.join(', ')}; atlas ${atlas.width}×${atlas.height} ${(atlas.fill * 100).toFixed(0)}% filled`);
  return summary;
}

try {
  const names = args.only ? [args.only] : Object.keys(PROPS);
  for (const name of names) if (!PROPS[name]) fail('Unknown prop "' + name + '". Known: ' + Object.keys(PROPS).join(', '));
  const dir = await resolvePropsDir(args.out);
  await mkdir(dir, { recursive: true });
  const files = {};
  for (const name of names) files[name] = await build(name, dir);
  if (!args.only) {
    await writeJson(path.join(dir, 'props.json'), {
      generator: 'tools/red-iron-forge-props/build-props.mjs',
      spec: SPEC,
      blending: 'opaque, single sided, no emission; base colour and metallic-roughness atlases painted by the generator',
      specular: { extension: 'KHR_materials_specular', factor: SPECULAR, note: 'if the engine ignores the extension the default dielectric specular applies' },
      files,
      anvil: { faceHeight: 0.68, stumpHeight: 0.44, stumpFootDiameter: 0.72, horn: '+X', origin: 'centre of the stump bottom', forgeOffset: [2.2, 0, 0.9], obstacle: [-4.6, -3.5, 0.8] },
      trough: {
        origin: 'centre of the bottom face',
        outer: [TROUGH.length, TROUGH.height, TROUGH.depth], // x, y, z
        openingAtRim: [TROUGH.length - 2 * TROUGH.wall, TROUGH.depth - 2 * TROUGH.wall], // x, z, under the lip
        openingAtWater: openingAt(TROUGH.waterY).map((v) => +v.toFixed(4)), // x, z: smaller than the water plane, whose edges run 3 mm into the stone
        wallThickness: { underLip: TROUGH.wall, atWater: +(TROUGH.length / 2 - openingAt(TROUGH.waterY)[0] / 2).toFixed(4), atFloor: TROUGH.wall + TROUGH.batter },
        floorY: TROUGH.floorY,
        waterLevel: TROUGH.waterY,
        waterSize: TROUGH.waterSize,
        forgeOffset: [-2.3, 0, 0.9],
        obstacle: [-9.1, -3.5, 0.85],
      },
    });
  }
  console.log('written to', dir);
} catch (e) {
  process.exitCode = 1;
  console.error(e.message || e);
}
