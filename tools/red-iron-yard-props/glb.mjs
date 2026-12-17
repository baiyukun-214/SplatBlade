// Minimal glTF 2.0 binary (GLB) writing for the yard props: one root node without a transform, one material and
// two embedded PNG atlases shared by every mesh, and either the root carries the one mesh itself (the coal pile,
// the ingots, the tool rack) or it has one child node per switchable part (the cart's body, ore and deck cover).
// Reading goes through the third batch's reader, which knows only the specification.
import { packGlb } from '../red-iron-forge-props/glb.mjs';

export { packGlb, readGlb, accessorView } from '../red-iron-forge-props/glb.mjs';

const FLOAT = 5126, UNSIGNED_INT = 5125, UNSIGNED_SHORT = 5123;
const ARRAY_BUFFER = 34962, ELEMENT_ARRAY_BUFFER = 34963;

// parts: [{ name, pos, nor, uv, vertices, idx }]; textures: { name, png, width, height }.
export function buildGlbJson({ scene, parts, baseColor, metallicRoughness, material, generator, specularFactor }) {
  const bin = [], views = [];
  let length = 0;
  const addData = (data, target) => {
    while (length % 4) (bin.push(Buffer.from([0])), length++);
    views.push({ buffer: 0, byteOffset: length, byteLength: data.byteLength, ...(target ? { target } : {}) });
    bin.push(Buffer.from(data.buffer, data.byteOffset, data.byteLength));
    length += data.byteLength;
    return views.length - 1;
  };
  const accessors = [], meshes = [];
  for (const part of parts) {
    const pos = Float32Array.from(part.pos), nor = Float32Array.from(part.nor), uv = Float32Array.from(part.uv);
    const wide = part.vertices > 65535, idx = wide ? Uint32Array.from(part.idx) : Uint16Array.from(part.idx);
    const min = [Infinity, Infinity, Infinity], max = [-Infinity, -Infinity, -Infinity];
    for (let i = 0; i < pos.length; i++) (min[i % 3] = Math.min(min[i % 3], pos[i])), (max[i % 3] = Math.max(max[i % 3], pos[i]));
    const base = accessors.length;
    accessors.push(
      { bufferView: addData(pos, ARRAY_BUFFER), componentType: FLOAT, count: pos.length / 3, type: 'VEC3', min, max },
      { bufferView: addData(nor, ARRAY_BUFFER), componentType: FLOAT, count: nor.length / 3, type: 'VEC3' },
      { bufferView: addData(uv, ARRAY_BUFFER), componentType: FLOAT, count: uv.length / 2, type: 'VEC2' },
      { bufferView: addData(idx, ELEMENT_ARRAY_BUFFER), componentType: wide ? UNSIGNED_INT : UNSIGNED_SHORT, count: idx.length, type: 'SCALAR', min: [0], max: [part.vertices - 1] },
    );
    meshes.push({ name: part.name, primitives: [{ attributes: { POSITION: base, NORMAL: base + 1, TEXCOORD_0: base + 2 }, indices: base + 3, material: 0, mode: 4 }] });
  }
  const imageView = (png) => addData(png);
  const baseView = imageView(baseColor.png), mrView = imageView(metallicRoughness.png);
  const single = parts.length === 1;
  return {
    glb: packGlb(
      {
        asset: { version: '2.0', generator },
        scene: 0,
        scenes: [{ name: scene, nodes: [0] }],
        nodes: single ? [{ name: scene, mesh: 0 }] : [{ name: scene, children: parts.map((_, i) => i + 1) }, ...parts.map((part, i) => ({ name: part.name, mesh: i }))],
        meshes,
        materials: [
          {
            name: material,
            pbrMetallicRoughness: { baseColorTexture: { index: 0, texCoord: 0 }, metallicRoughnessTexture: { index: 1, texCoord: 0 }, metallicFactor: 1, roughnessFactor: 1 },
            extensions: { KHR_materials_specular: { specularFactor } },
            doubleSided: false,
          },
        ],
        textures: [
          { name: baseColor.name, sampler: 0, source: 0 },
          { name: metallicRoughness.name, sampler: 0, source: 1 },
        ],
        samplers: [{ name: 'linear_mipmap_clamp', magFilter: 9729, minFilter: 9987, wrapS: 33071, wrapT: 33071 }],
        images: [
          { name: baseColor.name, mimeType: 'image/png', bufferView: baseView },
          { name: metallicRoughness.name, mimeType: 'image/png', bufferView: mrView },
        ],
        accessors,
        bufferViews: views,
        buffers: [{ byteLength: length }],
        extensionsUsed: ['KHR_materials_specular'],
      },
      Buffer.concat(bin),
    ),
    binLength: length,
  };
}
