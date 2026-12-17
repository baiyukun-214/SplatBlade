// Minimal glTF 2.0 binary (GLB) writing and reading for the two props: one node at the origin, one mesh, one
// material, PNG textures embedded in the binary chunk. The reader goes only by the glTF specification and shares
// nothing with the writer, so that what the renderer and the verifier see is what was exported, not what was meant.
import path from 'node:path';
import { readFile } from 'node:fs/promises';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const sharp = require('sharp');

const GLB_MAGIC = 0x46546c67, JSON_CHUNK = 0x4e4f534a, BIN_CHUNK = 0x004e4942;
const FLOAT = 5126, UNSIGNED_INT = 5125, UNSIGNED_SHORT = 5123;
const ARRAY_BUFFER = 34962, ELEMENT_ARRAY_BUFFER = 34963;

const pad4 = (n) => (4 - (n % 4)) % 4;

// Writes a GLB. model: { name, pos, nor, uv (two per vertex), idx }; textures: { name, png, width, height }.
// The material is dielectric-plus-texture PBR: base colour and metallic-roughness atlases, factors at 1 so the
// atlases are used as painted, a low specular through KHR_materials_specular, single sided, no emission.
export async function writeGlb(file, { name, model, baseColor, metallicRoughness, material, generator, specularFactor }) {
  const bin = [];
  const views = [];
  let length = 0;
  const addData = (data, target) => {
    while (length % 4) {
      bin.push(Buffer.from([0]));
      length++;
    }
    views.push({ buffer: 0, byteOffset: length, byteLength: data.byteLength, ...(target ? { target } : {}) });
    bin.push(Buffer.from(data.buffer, data.byteOffset, data.byteLength));
    length += data.byteLength;
    return views.length - 1;
  };
  const pos = Float32Array.from(model.pos), nor = Float32Array.from(model.nor), uv = Float32Array.from(model.uv);
  const idx = model.vertices > 65535 ? Uint32Array.from(model.idx) : Uint16Array.from(model.idx);
  const min = [Infinity, Infinity, Infinity], max = [-Infinity, -Infinity, -Infinity];
  for (let i = 0; i < pos.length; i++) {
    min[i % 3] = Math.min(min[i % 3], pos[i]);
    max[i % 3] = Math.max(max[i % 3], pos[i]);
  }
  const accessors = [
    { bufferView: addData(pos, ARRAY_BUFFER), componentType: FLOAT, count: pos.length / 3, type: 'VEC3', min, max },
    { bufferView: addData(nor, ARRAY_BUFFER), componentType: FLOAT, count: nor.length / 3, type: 'VEC3' },
    { bufferView: addData(uv, ARRAY_BUFFER), componentType: FLOAT, count: uv.length / 2, type: 'VEC2' },
    { bufferView: addData(idx, ELEMENT_ARRAY_BUFFER), componentType: model.vertices > 65535 ? UNSIGNED_INT : UNSIGNED_SHORT, count: idx.length, type: 'SCALAR', min: [0], max: [model.vertices - 1] },
  ];
  const imageView = (png) => addData(png);
  const baseView = imageView(baseColor.png), mrView = imageView(metallicRoughness.png);
  const json = {
    asset: { version: '2.0', generator },
    scene: 0,
    scenes: [{ name, nodes: [0] }],
    nodes: [{ name, mesh: 0 }],
    meshes: [{ name, primitives: [{ attributes: { POSITION: 0, NORMAL: 1, TEXCOORD_0: 2 }, indices: 3, material: 0, mode: 4 }] }],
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
  };
  return packGlb(json, Buffer.concat(bin));
}

// A GLB from its two parts: the JSON and the binary chunk, each padded to four bytes (spaces after the JSON,
// zeros after the binary). Writing one from parts that were read back gives the same bytes.
export function packGlb(json, bin) {
  const jsonBytes = Buffer.from(JSON.stringify(json));
  const jsonLength = jsonBytes.length + pad4(jsonBytes.length), binLength = bin.length + pad4(bin.length);
  const total = 12 + 8 + jsonLength + 8 + binLength;
  const glb = Buffer.alloc(total);
  glb.writeUInt32LE(GLB_MAGIC, 0);
  glb.writeUInt32LE(2, 4);
  glb.writeUInt32LE(total, 8);
  glb.writeUInt32LE(jsonLength, 12);
  glb.writeUInt32LE(JSON_CHUNK, 16);
  jsonBytes.copy(glb, 20);
  glb.fill(0x20, 20 + jsonBytes.length, 20 + jsonLength);
  glb.writeUInt32LE(binLength, 20 + jsonLength);
  glb.writeUInt32LE(BIN_CHUNK, 24 + jsonLength);
  bin.copy(glb, 28 + jsonLength);
  return glb;
}

// ---- reading, by the specification only
const COMPONENTS = { SCALAR: 1, VEC2: 2, VEC3: 3, VEC4: 4, MAT4: 16 };
const SIZES = { 5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4 };

export function accessorView(json, bin, index) {
  const acc = json.accessors[index];
  const view = json.bufferViews[acc.bufferView];
  const n = COMPONENTS[acc.type], size = SIZES[acc.componentType];
  const count = acc.count;
  const stride = view.byteStride ?? n * size;
  const base = (view.byteOffset ?? 0) + (acc.byteOffset ?? 0);
  if ((acc.byteOffset ?? 0) + (count - 1) * stride + n * size > view.byteLength) throw new Error('accessor ' + index + ' runs past the end of its buffer view');
  const Type = acc.componentType === FLOAT ? Float32Array : acc.componentType === UNSIGNED_INT ? Uint32Array : acc.componentType === UNSIGNED_SHORT ? Uint16Array : Uint8Array;
  const out = new Type(count * n);
  const dv = new DataView(bin.buffer, bin.byteOffset, bin.byteLength);
  const get = {
    5120: (o) => dv.getInt8(o),
    5121: (o) => dv.getUint8(o),
    5122: (o) => dv.getInt16(o, true),
    5123: (o) => dv.getUint16(o, true),
    5125: (o) => dv.getUint32(o, true),
    5126: (o) => dv.getFloat32(o, true),
  }[acc.componentType];
  const maxInt = { 5120: 127, 5121: 255, 5122: 32767, 5123: 65535, 5125: 4294967295 }[acc.componentType];
  for (let i = 0; i < count; i++)
    for (let k = 0; k < n; k++) {
      const v = get(base + i * stride + k * size);
      out[i * n + k] = acc.normalized && acc.componentType !== FLOAT ? (acc.componentType === 5120 || acc.componentType === 5122 ? Math.max(v / maxInt, -1) : v / maxInt) : v;
    }
  return { data: out, count, n };
}

export async function readGlb(file) {
  const bytes = await readFile(file);
  if (bytes.readUInt32LE(0) !== GLB_MAGIC) throw new Error(file + ' is not a GLB file');
  if (bytes.readUInt32LE(4) !== 2) throw new Error(file + ': not GLB version 2');
  if (bytes.readUInt32LE(8) !== bytes.length) throw new Error(file + ': header length ' + bytes.readUInt32LE(8) + ' differs from the file size ' + bytes.length);
  let offset = 12;
  const chunks = [];
  while (offset < bytes.length) {
    const length = bytes.readUInt32LE(offset), type = bytes.readUInt32LE(offset + 4);
    chunks.push({ type, length, data: bytes.subarray(offset + 8, offset + 8 + length) });
    offset += 8 + length;
  }
  const jsonChunk = chunks.find((c) => c.type === JSON_CHUNK), binChunk = chunks.find((c) => c.type === BIN_CHUNK);
  if (!jsonChunk) throw new Error(file + ': no JSON chunk');
  const json = JSON.parse(jsonChunk.data.toString('utf8'));
  const bin = binChunk?.data ?? Buffer.alloc(0);
  // buffers by index: only buffer 0 with no uri can live in the binary chunk
  const buffers = await Promise.all(
    (json.buffers ?? []).map(async (buffer, i) => {
      if (buffer.uri === undefined) {
        if (i !== 0) throw new Error(file + ': buffer ' + i + ' has no uri and only buffer 0 can be the binary chunk');
        return bin;
      }
      if (!buffer.uri.startsWith('data:')) throw new Error(file + ': buffer ' + i + ' is not embedded (' + buffer.uri.slice(0, 40) + ')');
      return Buffer.from(buffer.uri.slice(buffer.uri.indexOf(',') + 1), 'base64');
    }),
  );
  const images = await Promise.all(
    (json.images ?? []).map(async (image, i) => {
      let data;
      if (image.bufferView !== undefined) {
        const view = json.bufferViews[image.bufferView];
        data = Buffer.from(buffers[view.buffer].subarray(view.byteOffset ?? 0, (view.byteOffset ?? 0) + view.byteLength));
      } else if (image.uri?.startsWith('data:')) data = Buffer.from(image.uri.slice(image.uri.indexOf(',') + 1), 'base64');
      else throw new Error(file + ': image ' + i + ' is not embedded');
      const decoded = await sharp(data).raw().toBuffer({ resolveWithObject: true });
      return { name: image.name ?? null, mimeType: image.mimeType ?? null, bytes: data.length, width: decoded.info.width, height: decoded.info.height, channels: decoded.info.channels, pixels: decoded.data };
    }),
  );
  const meshes = (json.meshes ?? []).map((mesh, i) => ({
    name: mesh.name ?? 'mesh' + i,
    primitives: mesh.primitives.map((prim) => ({
      attributes: Object.keys(prim.attributes),
      mode: prim.mode ?? 4,
      material: prim.material ?? null,
      pos: prim.attributes.POSITION !== undefined ? accessorView(json, buffers[0], prim.attributes.POSITION) : null,
      nor: prim.attributes.NORMAL !== undefined ? accessorView(json, buffers[0], prim.attributes.NORMAL) : null,
      uv: prim.attributes.TEXCOORD_0 !== undefined ? accessorView(json, buffers[0], prim.attributes.TEXCOORD_0) : null,
      idx: prim.indices !== undefined ? accessorView(json, buffers[0], prim.indices) : null,
    })),
  }));
  return { file: path.basename(file), bytes: bytes.length, json, chunks: chunks.map((c) => ({ type: c.type.toString(16), length: c.length })), meshes, images };
}
