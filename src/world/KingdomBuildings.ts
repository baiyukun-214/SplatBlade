// Modular Medieval Capital Architecture & Streetscape for Dawnstar Citadel (晨星王都):
// Strictly quantized to the 28-color SURFACE palette in linear color space with
// directional sun face-shading matching baking lighting (SUN = [0.45, 0.8, 0.4]).
// Merged into minimal draw calls for smooth 60+ FPS at 1px art resolution.

import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import {
  KINGDOM_BANNERS,
  KINGDOM_BARRELS,
  KINGDOM_BUILDINGS,
  KINGDOM_LAMPS,
  KINGDOM_LANDMARKS,
  KINGDOM_TREES,
  getTrainingFencePosts,
  type BuildingSpec,
} from '../authoring/kingdomLayout';
import { kingdomTerrainY } from '../authoring/kingdom';

type ColorRamp = readonly [string, string, string]; // [shadow, mid, lit]

const RAMPS = {
  stone: ['#444a5c', '#6c7387', '#aeb6c9'] as ColorRamp,
  plaster: ['#9c8f7d', '#cfc1ab', '#ede2ce'] as ColorRamp,
  timber: ['#30201a', '#52372a', '#75503d'] as ColorRamp,
  crimson: ['#571822', '#9c2c38', '#d44d4e'] as ColorRamp,
  slate: ['#273145', '#4c5f80', '#7e94b8'] as ColorRamp,
  gold: ['#6e4c1a', '#c4912e', '#ffd460'] as ColorRamp,
  foliage: ['#1d3822', '#396934', '#6ba349'] as ColorRamp,
  sand: ['#5c4636', '#8a6b4e', '#c99f68'] as ColorRamp,
  glow: ['#ffdf78', '#ffdf78', '#fff0b3'] as ColorRamp,
};

const SUN = new THREE.Vector3(0.45, 0.8, 0.4).normalize();

function toLinearColor(hex: string): THREE.Color {
  const c = new THREE.Color(hex);
  c.r = Math.pow(c.r, 2.2);
  c.g = Math.pow(c.g, 2.2);
  c.b = Math.pow(c.b, 2.2);
  return c;
}

const LINEAR_CACHE = new Map<string, THREE.Color>();
function cachedLinear(hex: string): THREE.Color {
  let c = LINEAR_CACHE.get(hex);
  if (!c) {
    c = toLinearColor(hex);
    LINEAR_CACHE.set(hex, c);
  }
  return c;
}

/** Creates an exact triangular gable-roof prism along the local Z axis (width w, peak h, depth d). */
function createGableRoofGeo(w: number, h: number, d: number): THREE.BufferGeometry {
  const hw = w * 0.5;
  const hd = d * 0.5;
  // Two sloped roof faces + front/back triangular gables + bottom
  const verts = new Float32Array([
    // Left slope (x <= 0)
    -hw, 0, hd,   0, h, hd,   0, h, -hd,
    -hw, 0, hd,   0, h, -hd, -hw, 0, -hd,
    // Right slope (x >= 0)
     hw, 0, -hd,  0, h, -hd,  0, h, hd,
     hw, 0, -hd,  0, h, hd,   hw, 0, hd,
    // Front gable (+z)
    -hw, 0, hd,   hw, 0, hd,  0, h, hd,
    // Back gable (-z)
     hw, 0, -hd, -hw, 0, -hd, 0, h, -hd,
    // Underside eave closure
    -hw, 0, -hd,  hw, 0, -hd, hw, 0, hd,
    -hw, 0, -hd,  hw, 0, hd, -hw, 0, hd,
  ]);
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(verts, 3));
  geo.computeVertexNormals();
  return geo;
}

/** Bakes directional palette vertex colors onto a geometry transformed into world space. */
function bakePart(
  geo: THREE.BufferGeometry,
  ramp: ColorRamp,
  pos: [number, number, number],
  rotY = 0,
  rotX = 0,
  rotZ = 0,
  emissive = false,
): THREE.BufferGeometry {
  const g = geo.index ? geo.toNonIndexed() : geo.clone();
  const mat = new THREE.Matrix4().compose(
    new THREE.Vector3(pos[0], pos[1], pos[2]),
    new THREE.Quaternion().setFromEuler(new THREE.Euler(rotX, rotY, rotZ)),
    new THREE.Vector3(1, 1, 1),
  );
  g.applyMatrix4(mat);
  g.computeVertexNormals();
  // Remove UV / tangent attributes so mergeGeometries works cleanly across primitives
  if (g.hasAttribute('uv')) g.deleteAttribute('uv');

  const normalAttr = g.getAttribute('normal');
  const count = normalAttr.count;
  const colors = new Float32Array(count * 3);
  const n = new THREE.Vector3();

  const c0 = cachedLinear(ramp[0]);
  const c1 = cachedLinear(ramp[1]);
  const c2 = cachedLinear(ramp[2]);

  for (let i = 0; i < count; i += 3) {
    // Average face normal for crisp flat-shaded pixel look
    n.set(
      (normalAttr.getX(i) + normalAttr.getX(i + 1) + normalAttr.getX(i + 2)) / 3,
      (normalAttr.getY(i) + normalAttr.getY(i + 1) + normalAttr.getY(i + 2)) / 3,
      (normalAttr.getZ(i) + normalAttr.getZ(i + 1) + normalAttr.getZ(i + 2)) / 3,
    ).normalize();

    let col = c1;
    if (emissive) {
      col = c2;
    } else {
      const ndl = n.dot(SUN);
      if (ndl < -0.14) col = c0;
      else if (ndl >= 0.52 || n.y > 0.85) col = c2;
      else col = c1;
    }
    for (let k = 0; k < 3; k++) {
      colors[(i + k) * 3] = col.r;
      colors[(i + k) * 3 + 1] = col.g;
      colors[(i + k) * 3 + 2] = col.b;
    }
  }
  g.setAttribute('color', new THREE.BufferAttribute(colors, 3));
  return g;
}

export class KingdomBuildings {
  readonly group = new THREE.Group();
  private readonly animatedBanners: Array<{ mesh: THREE.Mesh; phase: number; baseRotX: number }> = [];

  constructor() {
    const parts: THREE.BufferGeometry[] = [];
    const push = (
      geo: THREE.BufferGeometry,
      ramp: ColorRamp,
      pos: [number, number, number],
      rotY = 0,
      rotX = 0,
      rotZ = 0,
      emissive = false,
    ) => {
      parts.push(bakePart(geo, ramp, pos, rotY, rotX, rotZ, emissive));
      geo.dispose();
    };

    // Transform helper for local building coordinates -> world space
    const addBuilding = (b: BuildingSpec) => {
      const cos = Math.cos(b.yaw);
      const sin = Math.sin(b.yaw);
      const toWorld = (lx: number, ly: number, lz: number): [number, number, number] => [
        b.x + lx * cos + lz * sin,
        ly,
        b.z - lx * sin + lz * cos,
      ];

      const roofRamp = b.roof === 'crimson' ? RAMPS.crimson : b.roof === 'gold' ? RAMPS.gold : RAMPS.slate;

      if (b.kind === 'smithy_shed') {
        // Open-sided Royal Smithy timber shed tucked over the forge hearth
        const postH = 2.9;
        for (const sx of [-1.85, 1.85]) {
          for (const sz of [-1.25, 1.25]) {
            push(new THREE.BoxGeometry(0.26, postH, 0.26), RAMPS.timber, toWorld(sx, postH * 0.5, sz), b.yaw);
          }
        }
        // Timber rafters & beams
        push(new THREE.BoxGeometry(4.1, 0.22, 0.24), RAMPS.timber, toWorld(0, postH + 0.1, -1.25), b.yaw);
        push(new THREE.BoxGeometry(4.1, 0.22, 0.24), RAMPS.timber, toWorld(0, postH + 0.1, 1.25), b.yaw);
        push(new THREE.BoxGeometry(0.22, 0.2, 2.9), RAMPS.timber, toWorld(-1.85, postH + 0.1, 0), b.yaw);
        push(new THREE.BoxGeometry(0.22, 0.2, 2.9), RAMPS.timber, toWorld(1.85, postH + 0.1, 0), b.yaw);
        // Pitched slate-tile shed roof
        push(createGableRoofGeo(b.w + 0.35, 1.15, b.d + 0.25), roofRamp, toWorld(0, postH + 0.2, 0), b.yaw);
        // Ridge beam
        push(new THREE.BoxGeometry(0.22, 0.18, b.d + 0.38), RAMPS.timber, toWorld(0, postH + 1.36, 0), b.yaw);
        // Quenching water trough alongside the smithy
        push(new THREE.BoxGeometry(1.1, 0.52, 0.68), RAMPS.timber, toWorld(-2.4, 0.26, 1.9), b.yaw);
        push(new THREE.BoxGeometry(0.92, 0.1, 0.5), RAMPS.slate, toWorld(-2.4, 0.5, 1.9), b.yaw);
        return;
      }

      // Stone foundation plinth
      const plinthH = 0.55;
      push(new THREE.BoxGeometry(b.w + 0.24, plinthH, b.d + 0.24), RAMPS.stone, toWorld(0, plinthH * 0.5, 0), b.yaw);

      // Main ground floor body (half-timber plaster wall)
      const firstH = b.h * 0.56;
      const bodyY = plinthH + firstH * 0.5;
      push(new THREE.BoxGeometry(b.w, firstH, b.d), RAMPS.plaster, toWorld(0, bodyY, 0), b.yaw);

      // Corner & mid timber framing posts
      for (const sx of [-1, 1]) {
        for (const sz of [-1, 1]) {
          push(
            new THREE.BoxGeometry(0.24, firstH + 0.06, 0.24),
            RAMPS.timber,
            toWorld(sx * (b.w * 0.5 - 0.04), bodyY, sz * (b.d * 0.5 - 0.04)),
            b.yaw,
          );
        }
      }
      // Mid timber belt beam
      const upperBaseY = plinthH + firstH;
      push(new THREE.BoxGeometry(b.w + 0.28, 0.22, b.d + 0.28), RAMPS.timber, toWorld(0, upperBaseY, 0), b.yaw);

      // Overhanging second story (medieval jetty)
      const secondH = b.h * 0.44;
      const w2 = b.w + 0.26;
      const d2 = b.d + 0.26;
      const secondY = upperBaseY + 0.11 + secondH * 0.5;
      push(new THREE.BoxGeometry(w2, secondH, d2), RAMPS.plaster, toWorld(0, secondY, 0), b.yaw);
      for (const sx of [-1, 1]) {
        for (const sz of [-1, 1]) {
          push(
            new THREE.BoxGeometry(0.22, secondH, 0.22),
            RAMPS.timber,
            toWorld(sx * (w2 * 0.5 - 0.04), secondY, sz * (d2 * 0.5 - 0.04)),
            b.yaw,
          );
        }
      }

      // Steep pitched roof + ridge beam + stone chimney
      const roofBaseY = upperBaseY + 0.11 + secondH;
      const roofH = Math.max(1.7, b.w * 0.42);
      push(createGableRoofGeo(w2 + 0.48, roofH, d2 + 0.42), roofRamp, toWorld(0, roofBaseY, 0), b.yaw);
      push(new THREE.BoxGeometry(0.22, 0.22, d2 + 0.52), RAMPS.timber, toWorld(0, roofBaseY + roofH + 0.04, 0), b.yaw);

      // Stone chimney on the side slope
      push(
        new THREE.BoxGeometry(0.62, roofH + 0.85, 0.62),
        RAMPS.stone,
        toWorld(w2 * 0.28, roofBaseY + (roofH + 0.85) * 0.5 - 0.1, -d2 * 0.22),
        b.yaw,
      );
      push(
        new THREE.BoxGeometry(0.76, 0.16, 0.76),
        RAMPS.stone,
        toWorld(w2 * 0.28, roofBaseY + roofH + 0.82, -d2 * 0.22),
        b.yaw,
      );

      // Heavy timber front door on +z local face + warm glowing windows
      push(new THREE.BoxGeometry(0.95, 1.48, 0.16), RAMPS.timber, toWorld(0, plinthH + 0.74, b.d * 0.5 + 0.04), b.yaw);
      push(new THREE.BoxGeometry(1.15, 0.16, 0.22), RAMPS.timber, toWorld(0, plinthH + 1.54, b.d * 0.5 + 0.06), b.yaw);

      // Warm lit windows (2nd floor front & side)
      for (const wx of [-w2 * 0.25, w2 * 0.25]) {
        push(new THREE.BoxGeometry(0.56, 0.64, 0.12), RAMPS.timber, toWorld(wx, secondY + 0.04, d2 * 0.5 + 0.03), b.yaw);
        push(new THREE.BoxGeometry(0.4, 0.48, 0.14), RAMPS.glow, toWorld(wx, secondY + 0.04, d2 * 0.5 + 0.05), b.yaw, 0, 0, true);
      }
      push(new THREE.BoxGeometry(0.12, 0.64, 0.56), RAMPS.timber, toWorld(-w2 * 0.5 - 0.03, secondY + 0.04, 0), b.yaw);
      push(new THREE.BoxGeometry(0.14, 0.48, 0.4), RAMPS.glow, toWorld(-w2 * 0.5 - 0.05, secondY + 0.04, 0), b.yaw, 0, 0, true);
      push(new THREE.BoxGeometry(0.12, 0.64, 0.56), RAMPS.timber, toWorld(w2 * 0.5 + 0.03, secondY + 0.04, 0), b.yaw);
      push(new THREE.BoxGeometry(0.14, 0.48, 0.4), RAMPS.glow, toWorld(w2 * 0.5 + 0.05, secondY + 0.04, 0), b.yaw, 0, 0, true);

      // Variant accents: shop awning / tavern hanging sign / barracks battlements
      if (b.kind === 'shop') {
        push(new THREE.BoxGeometry(b.w * 0.72, 0.14, 1.05), RAMPS.crimson, toWorld(0, plinthH + 1.72, b.d * 0.5 + 0.52), b.yaw, 0.26);
        push(new THREE.BoxGeometry(b.w * 0.55, 0.5, 0.65), RAMPS.timber, toWorld(-b.w * 0.18, plinthH + 0.25, b.d * 0.5 + 0.45), b.yaw);
      } else if (b.kind === 'tavern') {
        push(new THREE.BoxGeometry(0.12, 0.12, 0.9), RAMPS.timber, toWorld(b.w * 0.34, plinthH + 1.85, b.d * 0.5 + 0.45), b.yaw);
        push(new THREE.BoxGeometry(0.45, 0.45, 0.12), RAMPS.gold, toWorld(b.w * 0.34, plinthH + 1.52, b.d * 0.5 + 0.72), b.yaw);
      } else if (b.kind === 'barracks') {
        push(new THREE.BoxGeometry(0.55, 0.75, 0.14), RAMPS.crimson, toWorld(-b.w * 0.3, plinthH + 1.2, b.d * 0.5 + 0.08), b.yaw);
        push(new THREE.BoxGeometry(0.55, 0.75, 0.14), RAMPS.crimson, toWorld(b.w * 0.3, plinthH + 1.2, b.d * 0.5 + 0.08), b.yaw);
      }
    };

    for (const b of KINGDOM_BUILDINGS) {
      addBuilding(b);
    }

    // ---- Citadel Tower Roof Spires (on top of baked stone bases) -----------------------
    // 4 Corner Watchtower roofs (+-24.1, 6.45, +-24.1)
    for (const sx of [-1, 1]) {
      for (const sz of [-1, 1]) {
        const cx = sx * 24.1;
        const cz = sz * 24.1;
        push(new THREE.ConeGeometry(3.4, 3.6, 4), RAMPS.slate, [cx, 6.45 + 1.8, cz], Math.PI / 4);
        push(new THREE.OctahedronGeometry(0.32, 0), RAMPS.gold, [cx, 6.45 + 3.75, cz]);
      }
    }
    // Twin South Gate Tower roofs (+-4.5, 6.02, 23.6)
    for (const sx of [-4.5, 4.5]) {
      push(new THREE.ConeGeometry(2.4, 2.8, 4), RAMPS.crimson, [sx, 6.02 + 1.4, 23.6], Math.PI / 4);
      push(new THREE.OctahedronGeometry(0.26, 0), RAMPS.gold, [sx, 6.02 + 2.95, 23.6]);
    }
    // East & West Flank Guard Turret roofs (+-24.8, 5.2, -1.5)
    for (const sx of [-24.8, 24.8]) {
      push(new THREE.ConeGeometry(2.25, 2.5, 4), RAMPS.slate, [sx, 5.2 + 1.25, -1.5], Math.PI / 4);
      push(new THREE.OctahedronGeometry(0.24, 0), RAMPS.gold, [sx, 5.2 + 2.65, -1.5]);
    }
    // Twin decorative gold braziers atop North Triumphal Arch piers
    for (const sx of [-4.3, 4.3]) {
      push(new THREE.CylinderGeometry(0.45, 0.65, 0.45, 6), RAMPS.gold, [sx, KINGDOM_LANDMARKS.portalPos.y + 6.75, -18.8]);
      push(new THREE.OctahedronGeometry(0.36, 0), RAMPS.glow, [sx, KINGDOM_LANDMARKS.portalPos.y + 7.25, -18.8], 0, 0, 0, true);
    }

    // ---- Street Lamps along Avenues ------------------------------------------------------
    for (const l of KINGDOM_LAMPS) {
      push(new THREE.BoxGeometry(0.34, 0.24, 0.34), RAMPS.stone, [l.x, l.y + 0.12, l.z]);
      push(new THREE.CylinderGeometry(0.07, 0.09, 2.45, 6), RAMPS.timber, [l.x, l.y + 1.32, l.z]);
      push(new THREE.BoxGeometry(0.44, 0.1, 0.1), RAMPS.timber, [l.x + 0.14, l.y + 2.52, l.z]);
      push(new THREE.BoxGeometry(0.26, 0.34, 0.26), RAMPS.glow, [l.x + 0.26, l.y + 2.3, l.z], 0, 0, 0, true);
      push(new THREE.ConeGeometry(0.24, 0.2, 4), RAMPS.stone, [l.x + 0.26, l.y + 2.56, l.z], Math.PI / 4);
    }

    // ---- Trees (Inside Avenue Gardens + Outside Continental Hills) -----------------------
    for (let idx = 0; idx < KINGDOM_TREES.length; idx++) {
      const t = KINGDOM_TREES[idx];
      const baseY = t.inside ? 0 : kingdomTerrainY(t.x, t.z) - 0.18;
      const sc = t.scale;
      if (t.inside) {
        // Neat stone planter ring around avenue trees
        push(new THREE.CylinderGeometry(0.75 * sc, 0.82 * sc, 0.28, 8), RAMPS.stone, [t.x, baseY + 0.14, t.z]);
      }
      // Trunk
      push(new THREE.CylinderGeometry(0.15 * sc, 0.24 * sc, 1.85 * sc, 6), RAMPS.timber, [t.x, baseY + 0.92 * sc, t.z]);
      // Layered pixel-cluster foliage
      const yaw = idx * 1.1;
      push(new THREE.DodecahedronGeometry(1.12 * sc, 0), RAMPS.foliage, [t.x, baseY + 2.35 * sc, t.z], yaw);
      push(
        new THREE.DodecahedronGeometry(0.86 * sc, 0),
        RAMPS.foliage,
        [t.x + 0.42 * sc, baseY + 2.85 * sc, t.z - 0.25 * sc],
        yaw + 0.7,
      );
      push(
        new THREE.DodecahedronGeometry(0.78 * sc, 0),
        RAMPS.foliage,
        [t.x - 0.38 * sc, baseY + 2.75 * sc, t.z + 0.32 * sc],
        yaw + 1.4,
      );
    }

    // ---- East Training Yard Wooden Fence Rails & Weapon Racks -----------------------------
    const fencePosts = getTrainingFencePosts();
    for (let i = 0; i < fencePosts.length; i++) {
      const a = fencePosts[i];
      push(new THREE.CylinderGeometry(0.13, 0.15, 1.12, 6), RAMPS.timber, [a.x, 0.56, a.z]);
      const b = fencePosts[(i + 1) % fencePosts.length];
      const dist = Math.hypot(b.x - a.x, b.z - a.z);
      if (dist < 2.6) {
        const mx = (a.x + b.x) * 0.5;
        const mz = (a.z + b.z) * 0.5;
        const yaw = Math.atan2(b.x - a.x, b.z - a.z);
        push(new THREE.BoxGeometry(0.1, 0.11, dist), RAMPS.timber, [mx, 0.85, mz], yaw);
        push(new THREE.BoxGeometry(0.1, 0.11, dist), RAMPS.timber, [mx, 0.45, mz], yaw);
      }
    }

    // Weapon racks (East Training Yard & West Smithy)
    const addWeaponRack = (rx: number, rz: number, yaw: number) => {
      const cos = Math.cos(yaw);
      const sin = Math.sin(yaw);
      const wpos = (lx: number, ly: number, lz: number): [number, number, number] => [
        rx + lx * cos + lz * sin,
        ly,
        rz - lx * sin + lz * cos,
      ];
      push(new THREE.BoxGeometry(1.5, 0.14, 0.45), RAMPS.timber, wpos(0, 0.07, 0), yaw);
      push(new THREE.BoxGeometry(0.12, 1.3, 0.12), RAMPS.timber, wpos(-0.62, 0.68, 0), yaw);
      push(new THREE.BoxGeometry(0.12, 1.3, 0.12), RAMPS.timber, wpos(0.62, 0.68, 0), yaw);
      push(new THREE.BoxGeometry(1.42, 0.12, 0.12), RAMPS.timber, wpos(0, 1.24, 0), yaw);
      // Leaning spears & broadswords + round shield
      push(new THREE.BoxGeometry(0.08, 1.65, 0.04), RAMPS.slate, wpos(-0.32, 0.9, 0.08), yaw, 0.18);
      push(new THREE.BoxGeometry(0.08, 1.75, 0.04), RAMPS.slate, wpos(0.05, 0.95, 0.08), yaw, 0.15);
      push(new THREE.CylinderGeometry(0.36, 0.36, 0.08, 8), RAMPS.crimson, wpos(0.38, 0.72, 0.12), yaw, Math.PI / 2);
    };
    addWeaponRack(19.6, -1.5, -Math.PI / 2);
    addWeaponRack(-15.6, -5.1, 0.35);

    // ---- Wooden Barrels & Supply Crates --------------------------------------------------
    for (const br of KINGDOM_BARRELS) {
      push(new THREE.CylinderGeometry(0.3, 0.27, 0.58, 8), RAMPS.timber, [br.x, 0.29, br.z]);
      push(new THREE.CylinderGeometry(0.31, 0.31, 0.07, 8), RAMPS.stone, [br.x, 0.42, br.z]);
      push(new THREE.CylinderGeometry(0.31, 0.31, 0.07, 8), RAMPS.stone, [br.x, 0.14, br.z]);
      if (br.count >= 2) {
        const ox = Math.cos(br.yaw) * 0.62;
        const oz = Math.sin(br.yaw) * 0.62;
        push(new THREE.BoxGeometry(0.56, 0.48, 0.56), RAMPS.timber, [br.x + ox, 0.24, br.z + oz], br.yaw);
        push(new THREE.BoxGeometry(0.46, 0.08, 0.46), RAMPS.sand, [br.x + ox, 0.5, br.z + oz], br.yaw);
      }
      if (br.count >= 3) {
        const ox = -Math.sin(br.yaw) * 0.58;
        const oz = Math.cos(br.yaw) * 0.58;
        push(new THREE.CylinderGeometry(0.28, 0.25, 0.54, 8), RAMPS.timber, [br.x + ox, 0.27, br.z + oz]);
        push(new THREE.CylinderGeometry(0.29, 0.29, 0.07, 8), RAMPS.stone, [br.x + ox, 0.38, br.z + oz]);
      }
    }

    // ---- Static Banner Poles (animated cloth added separately below) ---------------------
    for (const bn of KINGDOM_BANNERS) {
      const h = bn.tall ? 4.8 : 3.6;
      const ox = Math.sin(bn.yaw) * 0.14;
      const oz = Math.cos(bn.yaw) * 0.14;
      push(new THREE.CylinderGeometry(0.06, 0.08, h, 6), RAMPS.stone, [bn.x, bn.y + h * 0.5, bn.z]);
      push(new THREE.BoxGeometry(0.95, 0.12, 0.1), RAMPS.gold, [bn.x + ox, bn.y + h - 0.18, bn.z + oz], bn.yaw);
    }

    const merged = mergeGeometries(parts, false);
    for (const p of parts) p.dispose();
    if (merged) {
      const mat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.78, metalness: 0.08 });
      const staticMesh = new THREE.Mesh(merged, mat);
      this.group.add(staticMesh);
    }

    // Warm golden ground light pools beneath every street lamp & soft contact shadows beneath trees
    const lampPoolGeo = new THREE.CircleGeometry(2.35, 18);
    lampPoolGeo.rotateX(-Math.PI / 2);
    const lampPoolMat = new THREE.MeshBasicMaterial({
      color: cachedLinear('#ffb94d'),
      transparent: true,
      opacity: 0.16,
      blending: THREE.AdditiveBlending,
      depthWrite: false,
    });
    for (const l of KINGDOM_LAMPS) {
      const pool = new THREE.Mesh(lampPoolGeo, lampPoolMat);
      pool.position.set(l.x + 0.25, l.y + 0.05, l.z);
      this.group.add(pool);
    }
    const treeShadowGeo = new THREE.CircleGeometry(1.45, 16);
    treeShadowGeo.rotateX(-Math.PI / 2);
    const treeShadowMat = new THREE.MeshBasicMaterial({
      color: 0x0b0e18,
      transparent: true,
      opacity: 0.34,
      depthWrite: false,
    });
    for (const t of KINGDOM_TREES) {
      if (!t.inside) continue;
      const sh = new THREE.Mesh(treeShadowGeo, treeShadowMat);
      sh.scale.setScalar(t.scale);
      sh.position.set(t.x, 0.04, t.z);
      this.group.add(sh);
    }

    // Animated royal crimson banners
    const clothGeo = new THREE.BoxGeometry(0.84, 2.0, 0.06);
    const clothMat = new THREE.MeshStandardMaterial({ color: cachedLinear('#a82638'), roughness: 0.75 });
    for (let i = 0; i < KINGDOM_BANNERS.length; i++) {
      const bn = KINGDOM_BANNERS[i];
      const h = bn.tall ? 4.8 : 3.6;
      const ox = Math.sin(bn.yaw) * 0.14;
      const oz = Math.cos(bn.yaw) * 0.14;
      const cloth = new THREE.Mesh(clothGeo, clothMat);
      cloth.rotation.order = 'YXZ';
      cloth.position.set(bn.x + ox, bn.y + h - 1.24, bn.z + oz);
      cloth.rotation.y = bn.yaw;
      this.group.add(cloth);
      this.animatedBanners.push({ mesh: cloth, phase: i * 1.15, baseRotX: 0 });
    }
  }

  update(t: number): void {
    for (const b of this.animatedBanners) {
      b.mesh.rotation.x = b.baseRotX + Math.sin(t * 2.5 + b.phase) * 0.09;
    }
  }

  dispose(): void {
    this.group.traverse((o) => {
      const m = o as THREE.Mesh;
      if (m.geometry) m.geometry.dispose();
      if (m.material) {
        if (Array.isArray(m.material)) m.material.forEach((mm) => mm.dispose());
        else m.material.dispose();
      }
    });
  }
}
