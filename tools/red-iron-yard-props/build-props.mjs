// Builds the four yard props from source and writes ore_cart.glb, coal_pile.glb, iron_ingots.glb,
// forge_tool_rack.glb (textures embedded) and props.json with what the files measure. Nothing here touches the
// game project: wiring the props in is the reviewer's step.
// Usage: node tools/red-iron-yard-props/build-props.mjs [--out <dir>] [--only <name>[,<name>...]]
// Run from any directory with Node 22+ and the project's dev dependencies installed (sharp).
import { mkdir } from 'node:fs/promises';
import { createHash } from 'node:crypto';
import path from 'node:path';
import { makeAtlas } from '../red-iron-forge-props/atlas.mjs';
import { bounds, finish } from '../red-iron-forge-props/mesh.mjs';
import { buildGlbJson, readGlb } from './glb.mjs';
import { fail, parseArgs, propsOut, requireNode22, resolvePropsDir, writeFileSafe, writeJson } from './lib.mjs';

const GENERATOR = 'SplatBlade red-iron-yard-props';
const SPECULAR = 0.4; // through KHR_materials_specular: fewer highlights than the default dielectric
const SPEC = 'metres, +Y up, +Z front, one root node without translation, rotation or scale, origin at the centre of the footprint on the ground';
const USAGE = `usage: node tools/red-iron-yard-props/build-props.mjs [--out <dir>] [--only <name>]
  --out <dir>     where to write the GLBs; default artifacts/red-iron-yard-props/ under the repository root
  --only <name>   build just these props, comma separated: ore_cart, coal_pile, iron_ingots, forge_tool_rack`;
requireNode22();
const args = parseArgs(process.argv.slice(2), USAGE, ['out', 'only']);

const PROPS = {
  ore_cart: {
    file: 'ore_cart.glb',
    material: 'ore_cart_oak_iron_ore',
    atlas: 1024,
    build: async () => (await import('./ore-cart.mjs')).buildCart(),
  },
  coal_pile: {
    file: 'coal_pile.glb',
    material: 'coal_pile_coal',
    atlas: 512,
    build: async () => (await import('./coal-pile.mjs')).buildCoalPile(),
  },
  iron_ingots: {
    file: 'iron_ingots.glb',
    material: 'iron_ingots_cast_iron',
    atlas: 512,
    build: async () => (await import('./iron-ingots.mjs')).buildIngots(),
  },
  forge_tool_rack: {
    file: 'forge_tool_rack.glb',
    material: 'forge_tool_rack_oak_and_steel',
    atlas: 1024,
    build: async () => (await import('./tool-rack.mjs')).buildToolRack(),
  },
};

const sha256 = (data) => createHash('sha256').update(data).digest('hex');
// every position of every mesh of a file, in one array
const allPositions = (glb) => {
  const out = new Float32Array(glb.meshes.reduce((s, m) => s + m.primitives[0].pos.data.length, 0));
  let at = 0;
  for (const mesh of glb.meshes) (out.set(mesh.primitives[0].pos.data, at), (at += mesh.primitives[0].pos.data.length));
  return out;
};

// Builds one prop into `dir` and returns what the written file measures when read back.
async function build(name, dir) {
  const def = PROPS[name];
  if (!def) fail('Unknown prop "' + name + '". Known: ' + Object.keys(PROPS).join(', '));
  const built = await def.build();
  // a prop of one mesh may hand over its shells directly; the cart has one part per switchable node
  const parts = built.parts ?? [{ name: name, shells: built.shells }];
  const { patches, extra = {} } = built;
  const atlas = makeAtlas({ width: def.atlas, patches });
  const models = [];
  for (const part of parts) {
    const model = finish(part.shells, { creaseDeg: part.crease ?? built.crease ?? 40 });
    if (model.open || model.nonManifold || model.torn) fail(def.file + ' / ' + part.name + ': ' + model.open + ' open edge(s), ' + model.nonManifold + ' non-manifold edge(s), ' + model.torn + ' inconsistently wound edge(s) in ' + JSON.stringify(model.shells));
    const uv = new Float32Array(model.vertices * 2);
    for (let i = 0; i < model.vertices; i++) {
      const [U, V] = atlas.uv(model.uv[i * 3], model.uv[i * 3 + 1], model.uv[i * 3 + 2]);
      uv[i * 2] = U;
      uv[i * 2 + 1] = V;
    }
    models.push({ name: part.name, model, uv });
  }
  const png = await atlas.png();
  const { glb } = buildGlbJson({
    scene: name,
    parts: models.map(({ name: partName, model, uv }) => ({ name: partName, pos: model.pos, nor: model.nor, uv, vertices: model.vertices, idx: model.idx })),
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
  const box = bounds(allPositions(back));
  const summary = {
    file: def.file,
    bytes: back.bytes,
    sha256: sha256(glb),
    bbox: { min: box.min.map((v) => +v.toFixed(4)), max: box.max.map((v) => +v.toFixed(4)), size: box.size.map((v) => +v.toFixed(4)) },
    triangles: back.meshes.reduce((s, m) => s + m.primitives.reduce((t, p) => t + p.idx.count / 3, 0), 0),
    vertices: back.meshes.reduce((s, m) => s + m.primitives[0].pos.count, 0),
    nodes: (back.json.nodes ?? []).map((node) => ({ name: node.name, mesh: node.mesh === undefined ? null : back.meshes[node.mesh].name, children: (node.children ?? []).map((c) => back.json.nodes[c].name) })),
    parts: back.meshes.map((mesh) => {
      const p = mesh.primitives[0], b = bounds(Float32Array.from(p.pos.data));
      return { name: mesh.name, triangles: p.idx.count / 3, vertices: p.pos.count, bbox: { min: b.min.map((v) => +v.toFixed(4)), max: b.max.map((v) => +v.toFixed(4)) } };
    }),
    materials: back.json.materials.length,
    textures: back.images.map((image) => image.width + '×' + image.height + ' ' + image.mimeType + ' ' + image.bytes + ' bytes'),
    shells: models.flatMap(({ name: partName, model }) => model.shells.map((shell) => ({ part: parts.length > 1 ? partName : null, name: shell.name, triangles: shell.triangles, pieces: shell.components }))),
    atlas: { width: atlas.width, height: atlas.height, fill: +atlas.fill.toFixed(3), patches: Object.fromEntries(Object.entries(atlas.rects).map(([key, rect]) => [key, [rect.w, rect.h]])) },
    ...extra,
  };
  console.log(`${def.file}  ${summary.bytes} bytes, ${summary.triangles} triangles, ${summary.vertices} vertices, ${summary.materials} material, ${summary.textures.join(' + ')}`);
  console.log(`  bbox ${summary.bbox.size.join(' × ')} from ${summary.bbox.min.join(', ')}; ${parts.length} part(s); atlas ${atlas.width}×${atlas.height} ${(atlas.fill * 100).toFixed(0)}% filled`);
  return summary;
}

try {
  const names = args.only ? args.only.split(',').map((s) => s.trim()) : Object.keys(PROPS);
  for (const name of names) if (!PROPS[name]) fail('Unknown prop "' + name + '". Known: ' + Object.keys(PROPS).join(', '));
  const dir = await resolvePropsDir(args.out);
  await mkdir(dir, { recursive: true });
  const files = {};
  for (const name of names) files[name] = await build(name, dir);
  if (!args.only) {
    await writeJson(path.join(dir, 'props.json'), {
      generator: 'tools/red-iron-yard-props/build-props.mjs',
      spec: SPEC,
      blending: 'opaque, single sided, no emission; base colour and metallic-roughness atlases painted by the generator; every mesh of a file shares the one material',
      specular: { extension: 'KHR_materials_specular', factor: SPECULAR, note: 'if the engine ignores the extension the default dielectric specular applies' },
      files,
    });
  }
  console.log('written to', dir);
} catch (e) {
  process.exitCode = 1;
  console.error(e.stack || e.message || e);
}
