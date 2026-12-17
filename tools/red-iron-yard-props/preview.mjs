// Loading the exported GLBs for the previews and the verifier. The renderer is the third batch's, used read-only;
// this adds two things of this batch's own: primitives keep the name of the node they belong to (so that the
// cart's switchable parts can be shown and hidden), and the metallic-roughness atlas is read as the linear data
// it is. The third batch's loader runs it through the sRGB curve like a colour texture, which shows the models
// glossier than the files say; the engine reads the channel as it is stored.
import path from 'node:path';
import { readGlb } from './glb.mjs';
import { loadProp, Renderer, toSrgb, box, cylinder, tonemap } from '../red-iron-forge-props/render.mjs';

export { Renderer, toSrgb, box, cylinder, tonemap };

// A texture with box-filtered mips held as plain 0–1 values (no colour curve), with the sampler of the renderer.
export function linearTexture(pixels, width, height, channels) {
  const levels = [];
  let w = width, h = height, data = new Float32Array(w * h * 3);
  for (let i = 0; i < w * h; i++) for (let c = 0; c < 3; c++) data[i * 3 + c] = pixels[i * channels + c] / 255;
  for (;;) {
    levels.push({ w, h, data });
    if (w === 1 && h === 1) break;
    const nw = Math.max(1, w >> 1), nh = Math.max(1, h >> 1), next = new Float32Array(nw * nh * 3);
    for (let y = 0; y < nh; y++)
      for (let x = 0; x < nw; x++) {
        const x0 = x * 2, y0 = y * 2, x1 = Math.min(w - 1, x0 + 1), y1 = Math.min(h - 1, y0 + 1);
        for (let c = 0; c < 3; c++) next[(y * nw + x) * 3 + c] = 0.25 * (data[(y0 * w + x0) * 3 + c] + data[(y0 * w + x1) * 3 + c] + data[(y1 * w + x0) * 3 + c] + data[(y1 * w + x1) * 3 + c]);
      }
    (w = nw), (h = nh), (data = next);
  }
  return {
    levels,
    sample(u, v, lod, out) {
      const level = levels[Math.min(levels.length - 1, lod | 0)];
      const { w, h, data } = level;
      const x = (u - Math.floor(u)) * w - 0.5, y = (v - Math.floor(v)) * h - 0.5;
      const x0 = Math.floor(x), y0 = Math.floor(y), fx = x - x0, fy = y - y0;
      const xa = ((x0 % w) + w) % w, xb = (x0 + 1) % w, ya = ((y0 % h) + h) % h, yb = (y0 + 1) % h;
      const i00 = (ya * w + xa) * 3, i10 = (ya * w + xb) * 3, i01 = (yb * w + xa) * 3, i11 = (yb * w + xb) * 3;
      for (let c = 0; c < 3; c++) out[c] = (data[i00 + c] * (1 - fx) + data[i10 + c] * fx) * (1 - fy) + (data[i01 + c] * (1 - fx) + data[i11 + c] * fx) * fy;
      return out;
    },
  };
}

// The GLB as drawable primitives. Every primitive carries `part`: the name of the node it came from, and the
// same name in `name` (the renderer's own loader would give them all one name).
export async function loadPropLinear(file) {
  const prop = await loadProp(file);
  const glb = await readGlb(file);
  const nodes = glb.json.nodes ?? [];
  // primitives come in the order the nodes are walked: one per mesh with one primitive each
  const order = [];
  const walk = (n) => {
    if (nodes[n].mesh !== undefined) order.push(n);
    for (const c of nodes[n].children ?? []) walk(c);
  };
  for (const root of glb.json.scenes[glb.json.scene ?? 0].nodes) walk(root);
  if (order.length !== prop.primitives.length) throw new Error(path.basename(file) + ': expected one primitive per mesh node, found ' + prop.primitives.length + ' primitives for ' + order.length + ' nodes');
  const images = glb.images;
  const textures = glb.json.textures ?? [];
  prop.primitives.forEach((prim, i) => {
    const node = nodes[order[i]], mesh = glb.meshes[node.mesh], primitive = mesh.primitives[0];
    prim.part = node.name;
    prim.name = node.name;
    const material = glb.json.materials[primitive.material], pbr = material.pbrMetallicRoughness;
    const mrIndex = pbr.metallicRoughnessTexture?.index;
    if (mrIndex !== undefined) {
      const image = images[textures[mrIndex].source];
      prim.mr = linearTexture(image.pixels, image.width, image.height, image.channels);
    }
  });
  prop.file = path.basename(file);
  prop.glb = glb;
  // the primitives of one switchable part
  prop.part = (name) => prop.primitives.filter((prim) => prim.part === name);
  return prop;
}

// A copy of primitives moved by a vector (to stand a prop somewhere in a scene for the small previews).
export function moved(primitives, origin, offset, tag = 0) {
  return primitives.map((prim) => {
    const pos = new Float32Array(prim.pos);
    for (let i = 0; i < pos.length; i += 3) (pos[i] += origin[0] + offset[0]), (pos[i + 1] += origin[1] + offset[1]), (pos[i + 2] += origin[2] + offset[2]);
    return { ...prim, pos, tag };
  });
}
