// The two binary files the game loads, laid out so they stay byte-compatible
// with the files the pixelart-gaussiansplat tools write.
//
// world (.dio)   "PSD1", json length, json (meta), padded to 4 bytes
//                count × 3 float32   surfel position
//                count × 4 int8      surfel normal xyz (×127), flags
//                count × 4 uint8     surfel colour rgb, spacing (×512 m; 0 = meta.h)
//                free × 10 float32   free splat: position, scale, quaternion
//                free × 4 uint8      free splat: rgb, kind (2 bits) | opacity (6 bits)
//
// model (.psf)   "PSF1", count, spacing, bounding box (6 floats), flags (40 bytes)
//                count × 3 float32   position
//                count × 4 int8      normal xyz (×127), flags
//                count × 4 uint8     colour rgb, 255
//                if flags & 1:       count × 4 uint8 joint indices, count × 4 uint8 joint weights
//
// A surfel's flag byte: bit 0 emissive, bit 1 two-sided.
//
// Free splats are emitted one at a time by the scene's code instead of being
// sampled from a surface: a grass blade is a single stretched splat.

import type { Obstacle } from '../authoring/arena';

export const SURFEL_FLAGS = { emissive: 1, twoSided: 2 } as const;

/** A world may mix surfel spacings (a fine court on a coarse island underside); each stores its own. */
export const SPACING_UNIT = 1 / 512;

export const FREE_KIND = { lit: 0, emissive: 1, sway: 2, glow: 3 } as const;

/** Surfel arrays shared by worlds and models: the body of a .dio or .psf. */
export interface SurfelData {
  count: number;
  /** Spacing the surfels were sampled at; sets the splat size. */
  spacing: number;
  position: Float32Array;
  normal: Int8Array;
  color: Uint8Array;
}

export interface Lamp { pos: [number, number, number]; color: [number, number, number]; power: number }

export interface WorldMeta {
  count: number;
  free: number;
  h: number;
  R: number;
  top: number;
  bottom: number;
  /** Colours are final: light was baked into them. */
  baked: boolean;
  palette: string[];
  background: string;
  playRadius: number;
  obstacles: Obstacle[];
  lamps: Lamp[];
}

export interface WorldData {
  meta: WorldMeta;
  surfels: SurfelData;
  /** Per free splat: position (3), scale (3), quaternion (4), then 0. */
  free: Float32Array;
  /** Per free splat: rgb, then kind (2 bits) | opacity (6 bits). */
  freeRgba: Uint8Array;
}

export interface ModelData {
  surfels: SurfelData;
  /** min x, y, z, max x, y, z. */
  box: [number, number, number, number, number, number];
  skinned: boolean;
  /** Per splat: 4 joint indices, then 4 weights (×255); null when not skinned. */
  skin: Uint8Array | null;
}

const WORLD_MAGIC = 0x31445350; // "PSD1"
const MODEL_MAGIC = 0x31465350; // "PSF1"

const textEncoder = new TextEncoder();
const textDecoder = new TextDecoder();

const view = (buffer: ArrayBuffer, offset: number) => {
  if (offset % 4 !== 0) throw new Error('surfel arrays must be 4-byte aligned');
  return new DataView(buffer);
};

/** Copies typed arrays into one aligned buffer. */
function concat(parts: ArrayBufferView[]): Uint8Array {
  let length = 0;
  for (const p of parts) length += p.byteLength;
  const out = new Uint8Array(length);
  let offset = 0;
  for (const p of parts) {
    out.set(new Uint8Array(p.buffer, p.byteOffset, p.byteLength), offset);
    offset += p.byteLength;
  }
  return out;
}

const head = (magic: number, bytes: number): DataView => {
  const buffer = new ArrayBuffer(bytes);
  const dv = new DataView(buffer);
  dv.setUint32(0, magic, true);
  return dv;
};

/** JSON as bytes padded with spaces to a multiple of 4, so the arrays after it stay aligned. */
function jsonBytes(meta: WorldMeta): Uint8Array {
  const json = textEncoder.encode(JSON.stringify(meta));
  const padded = new Uint8Array(json.length + ((4 - (json.length % 4)) % 4));
  padded.fill(0x20);
  padded.set(json);
  return padded;
}

export function encodeWorld(surfels: SurfelData, free: Float32Array, freeRgba: Uint8Array, meta: Omit<WorldMeta, 'count' | 'free' | 'h'>): Uint8Array {
  const json = jsonBytes({ ...meta, count: surfels.count, free: free.length / 10, h: surfels.spacing });
  const header = head(WORLD_MAGIC, 8);
  new DataView(header.buffer).setUint32(4, json.length, true);
  return concat([header, json, surfels.position, surfels.normal, surfels.color, free, freeRgba]);
}

export function parseWorld(buffer: ArrayBuffer): WorldData {
  const dv = view(buffer, 0);
  if (dv.byteLength < 8 || dv.getUint32(0, true) !== WORLD_MAGIC) throw new Error('not a world file (.dio)');
  const jsonLen = dv.getUint32(4, true);
  const meta = JSON.parse(textDecoder.decode(new Uint8Array(buffer, 8, jsonLen))) as WorldMeta;
  const off = 8 + jsonLen, n = meta.count, nFree = meta.free;
  const need = off + n * 20 + nFree * 14;
  if (dv.byteLength < need) throw new Error(`world file is truncated: ${dv.byteLength} < ${need}`);
  const position = new Float32Array(buffer, off, n * 3);
  const normal = new Int8Array(buffer, off + n * 12, n * 4);
  const color = new Uint8Array(buffer, off + n * 16, n * 4);
  return {
    meta,
    surfels: { count: n, spacing: meta.h, position, normal, color },
    free: new Float32Array(buffer, off + n * 20, nFree * 10),
    freeRgba: new Uint8Array(buffer, off + n * 20 + nFree * 40, nFree * 4),
  };
}

export function encodeModel(surfels: SurfelData, box: ModelData['box'], skin: Uint8Array | null): Uint8Array {
  const header = head(MODEL_MAGIC, 40);
  const dv = new DataView(header.buffer);
  dv.setUint32(4, surfels.count, true);
  dv.setFloat32(8, surfels.spacing, true);
  box.forEach((v, i) => dv.setFloat32(12 + i * 4, v, true));
  dv.setUint32(36, skin ? 1 : 0, true);
  return concat([header, surfels.position, surfels.normal, surfels.color, ...(skin ? [skin] : [])]);
}

export function parseModel(buffer: ArrayBuffer): ModelData {
  const dv = view(buffer, 0);
  if (dv.byteLength < 40 || dv.getUint32(0, true) !== MODEL_MAGIC) throw new Error('not a model file (.psf)');
  const count = dv.getUint32(4, true), spacing = dv.getFloat32(8, true);
  const box = Array.from({ length: 6 }, (_, i) => dv.getFloat32(12 + i * 4, true)) as ModelData['box'];
  const skinned = (dv.getUint32(36, true) & 1) === 1;
  const need = 40 + count * 20 + (skinned ? count * 8 : 0);
  if (dv.byteLength < need) throw new Error(`model file is truncated: ${dv.byteLength} < ${need}`);
  const position = new Float32Array(buffer, 40, count * 3);
  const normal = new Int8Array(buffer, 40 + count * 12, count * 4);
  const color = new Uint8Array(buffer, 40 + count * 16, count * 4);
  return {
    surfels: { count, spacing, position, normal, color },
    box,
    skinned,
    skin: skinned ? new Uint8Array(buffer, 40 + count * 20, count * 8) : null,
  };
}
