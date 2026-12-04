// Authentic HD-2D Paper-Sprite Actor (Octopath Traveler / Sword of Convallaria style):
// - Renders crisp full-color 2D pixel-art character sprites inside the 3D Splat world
//   with true 3D depth-buffer occlusion (writes depth & alpha=2.0 marker for PixelPass).
// - Automatically loads `/sprites/<id>.png` or `/sprites/<id>.jpg` with runtime
//   checkerboard/edge-connected background stripping & feet-aligned auto-crop!
// - Ships with a high-craft procedural 64x64 HD-2D pixel-art fallback for Ash & Lyra
//   so the HD-2D look works immediately out of the box.

import * as THREE from 'three';

export type Hd2dSpriteId = 'ash' | 'lyra' | string;

interface LoadedSpriteMeta {
  texture: THREE.CanvasTexture;
  aspect: number;
}

const textureCache = new Map<string, Promise<LoadedSpriteMeta | null>>();

/**
 * Strips solid/checkerboard backgrounds from edge-connected neutral light pixels
 * (so AI-generated JPGs with gray/white checkerboards become razor-sharp transparent PNGs),
 * then tightly crops to the character silhouette with feet anchored at the bottom edge.
 */
function processImageToCrispSprite(img: HTMLImageElement): LoadedSpriteMeta {
  const w = img.naturalWidth || img.width;
  const h = img.naturalHeight || img.height;
  // Cap working resolution to 256px for crisp HD-2D pixel look & fast edge flood-fill
  const maxDim = 256;
  const scale = Math.min(1, maxDim / Math.max(w, h));
  const cw = Math.max(1, Math.round(w * scale));
  const ch = Math.max(1, Math.round(h * scale));

  const work = document.createElement('canvas');
  work.width = cw;
  work.height = ch;
  const ctx = work.getContext('2d', { willReadFrequently: true })!;
  ctx.imageSmoothingEnabled = false;
  ctx.drawImage(img, 0, 0, cw, ch);

  const imgData = ctx.getImageData(0, 0, cw, ch);
  const data = imgData.data;

  // Check if corners are opaque (e.g., JPG with white/gray checkerboard background)
  const cornerAlpha = data[3];
  if (cornerAlpha > 240) {
    const visited = new Uint8Array(cw * ch);
    const queue = new Int32Array(cw * ch);
    let head = 0;
    let tail = 0;

    const isBgPixel = (idx: number): boolean => {
      const o = idx * 4;
      const r = data[o];
      const g = data[o + 1];
      const b = data[o + 2];
      const mx = Math.max(r, g, b);
      const mn = Math.min(r, g, b);
      // Neutral light gray/white checkerboard or solid light backdrop
      return mn >= 165 && mx - mn <= 26;
    };

    const pushIfBg = (x: number, y: number) => {
      const idx = y * cw + x;
      if (visited[idx]) return;
      if (isBgPixel(idx)) {
        visited[idx] = 1;
        queue[tail++] = idx;
      }
    };

    for (let x = 0; x < cw; x++) {
      pushIfBg(x, 0);
      pushIfBg(x, ch - 1);
    }
    for (let y = 0; y < ch; y++) {
      pushIfBg(0, y);
      pushIfBg(cw - 1, y);
    }

    while (head < tail) {
      const idx = queue[head++];
      data[idx * 4 + 3] = 0;
      const x = idx % cw;
      const y = (idx - x) / cw;
      if (x > 0) pushIfBg(x - 1, y);
      if (x < cw - 1) pushIfBg(x + 1, y);
      if (y > 0) pushIfBg(x, y - 1);
      if (y < ch - 1) pushIfBg(x, y + 1);
    }

    // 1px fringe cleanup for JPEG compression halos touching transparent bg
    const toClear: number[] = [];
    for (let y = 1; y < ch - 1; y++) {
      for (let x = 1; x < cw - 1; x++) {
        const idx = y * cw + x;
        const o = idx * 4;
        if (data[o + 3] === 0) continue;
        const touchesBg =
          data[(idx - 1) * 4 + 3] === 0 ||
          data[(idx + 1) * 4 + 3] === 0 ||
          data[(idx - cw) * 4 + 3] === 0 ||
          data[(idx + cw) * 4 + 3] === 0;
        if (touchesBg) {
          const r = data[o], g = data[o + 1], b = data[o + 2];
          if (Math.min(r, g, b) > 135 && Math.max(r, g, b) - Math.min(r, g, b) < 30) {
            toClear.push(o);
          }
        }
      }
    }
    for (const o of toClear) data[o + 3] = 0;
    ctx.putImageData(imgData, 0, 0);
  }

  // Tightly crop to non-transparent bounds so feet sit dead-on y=0
  let minX = cw, minY = ch, maxX = 0, maxY = 0;
  for (let y = 0; y < ch; y++) {
    for (let x = 0; x < cw; x++) {
      if (data[(y * cw + x) * 4 + 3] > 60) {
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }
  if (maxX <= minX || maxY <= minY) {
    minX = 0; minY = 0; maxX = cw - 1; maxY = ch - 1;
  }

  const pad = 2;
  const sx = Math.max(0, minX - pad);
  const sy = Math.max(0, minY - pad);
  const sw = Math.min(cw - sx, maxX - minX + 1 + pad * 2);
  const sh = Math.min(ch - sy, maxY - minY + 1 + pad);

  const out = document.createElement('canvas');
  out.width = sw;
  out.height = sh;
  const octx = out.getContext('2d')!;
  octx.imageSmoothingEnabled = false;
  octx.drawImage(work, sx, sy, sw, sh, 0, 0, sw, sh);

  const texture = new THREE.CanvasTexture(out);
  texture.minFilter = THREE.NearestFilter;
  texture.magFilter = THREE.NearestFilter;
  texture.generateMipmaps = false;
  texture.needsUpdate = true;

  return { texture, aspect: sw / Math.max(1, sh) };
}

function tryLoadImage(url: string): Promise<HTMLImageElement | null> {
  return new Promise((resolve) => {
    const img = new Image();
    img.crossOrigin = 'anonymous';
    img.onload = () => resolve(img);
    img.onerror = () => resolve(null);
    img.src = url;
  });
}

function loadCustomSprite(id: string): Promise<LoadedSpriteMeta | null> {
  let cached = textureCache.get(id);
  if (cached) return cached;
  cached = (async () => {
    for (const ext of ['png', 'jpg', 'webp']) {
      const img = await tryLoadImage(`/sprites/${id}.${ext}`);
      if (img) return processImageToCrispSprite(img);
    }
    return null;
  })();
  textureCache.set(id, cached);
  return cached;
}

/**
 * High-craft procedural 64x64 HD-2D JRPG pixel-art sprite fallback
 * (Ash: silver spiky hair, crimson cape, black/gold armor, glowing rune greatsword;
 *  Lyra: midnight-indigo flowing hair, golden crescent hairpin, starry navy robe, golden astrolabe staff).
 */
function buildProceduralHd2dSprite(id: Hd2dSpriteId): LoadedSpriteMeta {
  const size = 64;
  const c = document.createElement('canvas');
  c.width = size;
  c.height = size;
  const g = c.getContext('2d')!;
  g.imageSmoothingEnabled = false;

  const px = (x: number, y: number, w: number, h: number, col: string) => {
    g.fillStyle = col;
    g.fillRect(Math.round(x), Math.round(y), Math.round(w), Math.round(h));
  };

  if (id === 'lyra') {
    // Flowing midnight-indigo back hair & starry cloak
    px(14, 24, 14, 26, '#141a33');
    px(11, 32, 10, 18, '#1d274d');
    px(16, 28, 30, 26, '#171d36');
    px(19, 30, 24, 24, '#222c54');
    px(15, 48, 32, 3, '#d9aa43');
    px(18, 42, 2, 2, '#7ce4ff');
    px(23, 46, 2, 2, '#ffe680');
    px(39, 44, 2, 2, '#7ce4ff');
    px(12, 36, 5, 11, '#b5243b');
    px(44, 38, 4, 13, '#b5243b');
    px(30, 29, 3, 9, '#d6334c');
    px(26, 54, 5, 8, '#1e2130');
    px(34, 55, 6, 7, '#1e2130');
    px(26, 60, 6, 2, '#3a415e');
    px(34, 60, 7, 2, '#3a415e');
    px(28, 28, 8, 26, '#1a213d');
    px(28, 28, 1, 24, '#e6b84c');
    px(35, 28, 1, 24, '#e6b84c');
    px(31, 35, 2, 14, '#e6b84c');
    px(25, 13, 14, 14, '#1b2447');
    px(28, 17, 9, 9, '#f5cfb4');
    px(33, 20, 2, 2, '#2d7a9e');
    px(34, 21, 1, 1, '#a8f2ff');
    px(29, 20, 2, 2, '#2d7a9e');
    px(22, 12, 18, 6, '#243263');
    px(24, 10, 14, 4, '#364a8a');
    px(20, 16, 8, 12, '#1d274d');
    px(36, 16, 4, 11, '#243263');
    px(26, 12, 4, 4, '#ffd659');
    px(28, 13, 2, 2, '#243263');
    px(24, 44, 2, 2, '#62d4ff');
    for (let i = 0; i < 24; i++) {
      px(26 + i * 0.9, 43 - i * 0.9, 2, 2, '#5a4a35');
      if (i % 6 === 0) px(26 + i * 0.9, 43 - i * 0.9, 2, 2, '#e6b84c');
    }
    px(44, 14, 12, 12, '#ffd659');
    px(46, 16, 8, 8, '#171d36');
    px(48, 18, 4, 4, '#8ce8ff');
    px(49, 19, 2, 2, '#ffffff');
    px(42, 12, 2, 2, '#a8f2ff');
    px(56, 18, 2, 2, '#ffe98a');
    px(52, 27, 2, 2, '#a8f2ff');
  } else if (id === 'bram') {
    // BRAM: Broad-shouldered knight, burnt-orange cape, dark iron & gold armor, molten warhammer
    px(8, 25, 18, 26, '#9c3e14');
    px(11, 23, 14, 18, '#c9581c');
    px(20, 44, 8, 17, '#2d2f3b');
    px(34, 44, 8, 17, '#2d2f3b');
    px(20, 48, 8, 5, '#c4963b');
    px(34, 48, 8, 5, '#c4963b');
    px(19, 58, 9, 4, '#5a5d6e');
    px(34, 58, 9, 4, '#5a5d6e');
    px(19, 22, 24, 23, '#2d2f3b');
    px(22, 25, 18, 16, '#404352');
    px(20, 22, 22, 3, '#d9a43d');
    px(27, 26, 8, 8, '#c9581c');
    px(28, 24, 4, 4, '#ffae33'); // amber clasp
    px(17, 21, 9, 9, '#4c4f61'); // heavy pauldrons
    px(36, 21, 9, 9, '#4c4f61');
    px(17, 21, 9, 2, '#e8b648');
    px(36, 21, 9, 2, '#e8b648');
    // Head & spiky chestnut brown hair
    px(26, 12, 11, 10, '#f0be96');
    px(31, 16, 2, 2, '#d98a1c');
    px(34, 16, 2, 2, '#d98a1c');
    px(23, 7, 17, 7, '#6e3619');
    px(25, 5, 13, 5, '#8c4823');
    // Massive molten-rune warhammer held low-right
    for (let i = 0; i < 28; i++) px(16 + i * 1.1, 37 + i * 0.2, 2, 2, '#5c3c24');
    px(44, 34, 14, 18, '#262833');
    px(44, 34, 14, 3, '#e8b648');
    px(44, 49, 14, 3, '#e8b648');
    px(48, 39, 6, 8, '#ff731c'); // glowing molten rune core
    px(50, 41, 2, 4, '#ffe169');
  } else if (id === 'silas') {
    // SILAS: Sleek midnight-navy filigree coat, flowing scarf, ice-silver hair, frostblade
    px(7, 20, 20, 7, '#1d2b4d');
    px(10, 22, 16, 4, '#2d4375');
    px(15, 36, 16, 14, '#181e30');
    px(16, 47, 12, 2, '#cfa44c');
    px(19, 44, 6, 17, '#1a2033');
    px(37, 44, 6, 17, '#1a2033');
    px(18, 57, 7, 5, '#2b334d');
    px(37, 57, 8, 5, '#2b334d');
    px(23, 23, 16, 22, '#1c2338');
    px(28, 25, 6, 16, '#cfa44c'); // gold coat filigree
    px(24, 21, 15, 5, '#263863'); // scarf
    // Head & swept ice-silver hair covering left eye
    px(27, 12, 10, 10, '#f0c7ac');
    px(34, 16, 2, 2, '#5ce6ff'); // piercing cyan eye
    px(24, 8, 16, 7, '#b5cfe0');
    px(26, 6, 12, 5, '#d9eefc');
    px(27, 13, 6, 6, '#9cb9cf');
    // Glowing ice-blue rune curved blade
    for (let i = 0; i < 20; i++) {
      px(23 + i * 1.0, 34 + i * 0.72, 3, 3, '#7ce8ff');
      if (i % 3 === 0) px(24 + i * 1.0, 35 + i * 0.72, 2, 2, '#e3fbff');
    }
  } else if (id === 'kael') {
    // KAEL: Emerald-teal hair, forest ranger cloak, glowing emerald astral longbow
    px(10, 26, 16, 24, '#1b4d2e');
    px(38, 28, 12, 22, '#1b4d2e');
    px(21, 44, 6, 17, '#1d3b29');
    px(35, 44, 6, 17, '#1d3b29');
    px(20, 57, 7, 5, '#403425');
    px(35, 57, 7, 5, '#403425');
    px(23, 23, 16, 21, '#265c3a');
    px(24, 26, 14, 14, '#3d2f22');
    px(24, 34, 14, 3, '#d9b04c');
    px(27, 12, 10, 10, '#f0c19e');
    px(32, 16, 2, 2, '#28d49c');
    px(24, 7, 16, 7, '#1fa67a');
    px(26, 5, 12, 5, '#4ae0ad');
    // Glowing astral longbow on right
    px(46, 10, 4, 36, '#1fd4a6');
    px(48, 14, 4, 28, '#7dffe0');
    px(28, 26, 28, 2, '#9effee'); // glowing starlight arrow
    px(54, 24, 4, 6, '#ffffff');
  } else if (id === 'sera') {
    // SERA: Blonde ponytail, gleaming white & gold plate armor, royal blue cape, golden sun shield
    px(18, 24, 28, 30, '#183f8c');
    px(21, 26, 22, 26, '#2357bd');
    px(23, 44, 6, 17, '#d9e0f0');
    px(34, 44, 6, 17, '#d9e0f0');
    px(22, 57, 7, 5, '#9ea8bd');
    px(34, 57, 7, 5, '#9ea8bd');
    px(24, 23, 15, 21, '#eef2fa');
    px(24, 23, 15, 3, '#f2c144');
    px(28, 35, 7, 17, '#2357bd');
    px(26, 12, 10, 10, '#f5ccb0');
    px(31, 16, 2, 2, '#4a6bb5');
    px(21, 10, 6, 10, '#e8b338'); // ponytail
    px(25, 8, 13, 6, '#ffd257');
    // Ornate golden sun kite shield
    px(16, 25, 15, 20, '#e8b338');
    px(18, 27, 11, 16, '#ffd859');
    px(21, 31, 5, 7, '#fff9d6');
    // Radiant spear
    for (let i = 0; i < 24; i++) px(36 + i * 0.7, 34 + i * 0.85, 2, 2, '#d9e6ff');
  } else if (id === 'boss') {
    // BOSS: Towering Obsidian Warden Colossus with molten runes & giant blade
    px(10, 18, 44, 28, '#211c26');
    px(14, 20, 36, 24, '#332b3b');
    px(24, 24, 16, 14, '#ff6a1a'); // molten core chest
    px(28, 27, 8, 8, '#ffe066');
    px(16, 44, 11, 18, '#26202c');
    px(37, 44, 11, 18, '#26202c');
    px(16, 54, 11, 4, '#ff7b24');
    px(37, 54, 11, 4, '#ff7b24');
    // Horned obsidian helm
    px(22, 8, 20, 13, '#282230');
    px(17, 4, 6, 9, '#42384f');
    px(41, 4, 6, 9, '#42384f');
    px(26, 13, 12, 3, '#ffb833'); // glowing visor
    // Colossal obsidian greatsword on right
    px(50, 10, 8, 46, '#2b2433');
    px(53, 14, 2, 38, '#ff8524');
  } else if (id === 'caster') {
    // ENEMY CASTER: Hooded void-purple cultist mage with floating orb
    px(18, 20, 26, 38, '#2a1842');
    px(22, 22, 18, 34, '#3e2363');
    px(20, 10, 22, 14, '#221336');
    px(25, 16, 3, 2, '#c87dff');
    px(33, 16, 3, 2, '#c87dff');
    px(46, 18, 8, 8, '#a85cf0');
    px(48, 20, 4, 4, '#f0d6ff');
  } else if (id === 'brute') {
    // ENEMY BRUTE: Hulking molten-iron juggernaut
    px(12, 18, 40, 28, '#451d1a');
    px(16, 22, 32, 20, '#692a22');
    px(26, 26, 12, 10, '#ff7b24');
    px(16, 46, 11, 15, '#2b1b1e');
    px(37, 46, 11, 15, '#2b1b1e');
    px(24, 10, 16, 10, '#36191a');
    px(27, 14, 10, 3, '#ff4d4d');
    px(50, 22, 10, 28, '#59423d');
  } else if (id === 'grunt') {
    // ENEMY GRUNT: Obsidian vanguard soldier with crimson visor
    px(20, 22, 22, 22, '#2d2430');
    px(22, 24, 18, 16, '#423547');
    px(22, 44, 7, 16, '#241c26');
    px(33, 44, 7, 16, '#241c26');
    px(24, 11, 14, 11, '#362b3b');
    px(27, 15, 8, 3, '#ff4757');
    px(43, 26, 4, 24, '#9ea8bd');
  } else {
    // ASH: Flowing crimson shoulder cape
    px(8, 26, 18, 16, '#8f1927');
    px(11, 24, 15, 12, '#b82536');
    px(40, 27, 13, 10, '#8f1927');
    px(42, 29, 11, 6, '#b82536');
    // Armored legs & greaves
    px(21, 44, 6, 16, '#252936');
    px(36, 44, 6, 16, '#252936');
    px(21, 48, 6, 5, '#b8c0d4'); // knee plate
    px(36, 48, 6, 5, '#b8c0d4');
    px(20, 58, 7, 4, '#6d758c'); // boots
    px(36, 58, 9, 4, '#6d758c');
    // Ornate black & white knight chestplate with gold trim
    px(23, 24, 18, 21, '#20232e');
    px(26, 26, 12, 14, '#dfe5f2');
    px(25, 25, 14, 2, '#e6b84c');
    px(29, 28, 6, 6, '#2b3040');
    px(31, 27, 2, 9, '#e6b84c');
    // Crimson shoulder mantle + pauldrons
    px(22, 22, 14, 6, '#c42738');
    px(35, 23, 8, 7, '#cfd6e6');
    px(35, 23, 8, 2, '#ffd45e');
    // Head & spiky silver hair
    px(27, 13, 10, 10, '#f0c3a0');
    px(32, 17, 2, 2, '#f5b82e'); // golden eye
    px(35, 17, 2, 2, '#f5b82e');
    px(23, 8, 17, 8, '#c5ccd9');
    px(25, 6, 13, 5, '#e8edf7');
    px(21, 11, 6, 6, '#aeb6c7');
    px(37, 10, 5, 6, '#aeb6c7');
    // Gauntleted hands & Rune Greatsword diagonal
    px(24, 34, 6, 5, '#cfd6e6');
    px(33, 35, 6, 5, '#cfd6e6');
    // Crossguard
    px(31, 36, 8, 3, '#ffd45e');
    // Greatsword blade extending down-right with glowing gold runes
    for (let i = 0; i < 24; i++) {
      const bx = 35 + i * 1.05;
      const by = 38 + i * 0.72;
      px(bx, by, 4, 4, '#252936');
      px(bx + 1, by + 1, 2, 2, i % 4 === 0 ? '#ffd84d' : '#737d94');
    }
  }

  // Add crisp 1px dark HD-2D outline around all opaque pixels!
  const imgData = g.getImageData(0, 0, size, size);
  const src = new Uint8ClampedArray(imgData.data);
  const dst = imgData.data;
  for (let y = 1; y < size - 1; y++) {
    for (let x = 1; x < size - 1; x++) {
      const o = (y * size + x) * 4;
      if (src[o + 3] > 0) continue;
      const adj =
        src[((y - 1) * size + x) * 4 + 3] > 0 ||
        src[((y + 1) * size + x) * 4 + 3] > 0 ||
        src[(y * size + x - 1) * 4 + 3] > 0 ||
        src[(y * size + x + 1) * 4 + 3] > 0;
      if (adj) {
        dst[o] = 16;
        dst[o + 1] = 14;
        dst[o + 2] = 24;
        dst[o + 3] = 255;
      }
    }
  }
  g.putImageData(imgData, 0, 0);

  const texture = new THREE.CanvasTexture(c);
  texture.minFilter = THREE.NearestFilter;
  texture.magFilter = THREE.NearestFilter;
  texture.generateMipmaps = false;
  texture.needsUpdate = true;
  return { texture, aspect: 1 };
}

export class Hd2dSpriteActor {
  /** Shared active camera reference updated each frame by Game.render(). */
  static activeCamera: THREE.PerspectiveCamera | null = null;
  static activeTime = 0;

  readonly root = new THREE.Group();
  private readonly quad: THREE.Mesh;
  private readonly shadowDisc: THREE.Mesh;
  private readonly mat: THREE.ShaderMaterial;
  private readonly baseHeight: number;
  private aspect = 1;
  private flipX = 1;

  private readonly tmpWorldPos = new THREE.Vector3();
  private readonly tmpCamRight = new THREE.Vector3();
  private readonly tmpFaceWorld = new THREE.Vector3();
  private readonly tmpQuat = new THREE.Quaternion();

  constructor(readonly spriteId: Hd2dSpriteId, height = 2.15) {
    this.baseHeight = height;

    const fallback = buildProceduralHd2dSprite(spriteId);
    this.aspect = fallback.aspect;

    this.mat = new THREE.ShaderMaterial({
      glslVersion: THREE.GLSL3,
      depthTest: true,
      depthWrite: true,
      transparent: false,
      blending: THREE.NoBlending,
      side: THREE.DoubleSide,
      uniforms: {
        uMap: { value: fallback.texture },
        uFlipX: { value: 1 },
        uFlash: { value: 0 },
        uTint: { value: new THREE.Color(1, 1, 1) },
      },
      vertexShader: /* glsl */ `
        out vec2 vUv;
        void main() {
          vUv = uv;
          gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
        }
      `,
      fragmentShader: /* glsl */ `
        precision highp float;
        uniform sampler2D uMap;
        uniform float uFlipX;
        uniform float uFlash;
        uniform vec3 uTint;
        in vec2 vUv;
        out vec4 fragColor;

        void main() {
          vec2 uv = vec2(uFlipX < 0.0 ? 1.0 - vUv.x : vUv.x, vUv.y);
          vec4 tex = texture(uMap, uv);
          if (tex.a < 0.5) discard;
          // Convert sRGB sprite texture to linear so PixelPass's gamma decode restores exact pixel colors
          vec3 col = pow(max(tex.rgb, vec3(0.0)), vec3(2.2)) * uTint;
          if (uFlash > 0.01) {
            col = mix(col, vec3(1.0, 0.94, 0.72), clamp(uFlash, 0.0, 1.0));
          }
          // Alpha = 2.0 signals PixelPass (HalfFloat target) to preserve full-color HD-2D sprite art!
          fragColor = vec4(col, 2.0);
        }
      `,
    });

    // Bottom-anchored quad so y=0 sits directly on the ground!
    const geo = new THREE.PlaneGeometry(1, 1);
    geo.translate(0, 0.5, 0);
    this.quad = new THREE.Mesh(geo, this.mat);
    this.quad.scale.set(this.baseHeight * this.aspect, this.baseHeight, 1);
    this.root.add(this.quad);

    // Subtle ground contact shadow disc right under the sprite's feet
    const shGeo = new THREE.CircleGeometry(0.55, 16);
    shGeo.rotateX(-Math.PI / 2);
    const shMat = new THREE.MeshBasicMaterial({
      color: 0x05060b,
      transparent: true,
      opacity: 0.42,
      depthWrite: false,
    });
    this.shadowDisc = new THREE.Mesh(shGeo, shMat);
    this.shadowDisc.position.y = 0.03;
    this.root.add(this.shadowDisc);

    // Asynchronously upgrade to high-res `/sprites/<id>.png|.jpg` if present!
    void loadCustomSprite(spriteId).then((loaded) => {
      if (!loaded) return;
      this.mat.uniforms.uMap.value = loaded.texture;
      this.aspect = loaded.aspect;
      this.quad.scale.set(this.baseHeight * this.aspect, this.baseHeight, 1);
    });
  }

  /**
   * Aligns the paper sprite to face the active 3D camera cleanly, flips left/right
   * according to movement/facing, and plays expressive HD-2D idle/walk/attack squash & bounce.
   */
  syncBillboard(opts: {
    facingLocal?: THREE.Vector3;
    moving?: boolean;
    attacking?: boolean;
    flash?: number;
  } = {}): void {
    const cam = Hd2dSpriteActor.activeCamera;
    const t = Hd2dSpriteActor.activeTime;
    if (!cam) return;

    // 1. Cylindrical billboard facing camera + slight backward tilt (-0.22 rad) for crisp 46° HD-2D framing
    this.root.getWorldPosition(this.tmpWorldPos);
    const dx = cam.position.x - this.tmpWorldPos.x;
    const dz = cam.position.z - this.tmpWorldPos.z;
    const worldYaw = Math.atan2(dx, dz);

    // Compensate for any parent rotation so the sprite quad always faces camera cleanly!
    const parent = this.root.parent;
    if (parent) {
      parent.getWorldQuaternion(this.tmpQuat);
      this.tmpQuat.invert();
      const targetQuat = new THREE.Quaternion().setFromEuler(new THREE.Euler(-0.22, worldYaw, 0, 'YXZ'));
      this.quad.quaternion.copy(this.tmpQuat).multiply(targetQuat);
    } else {
      this.quad.rotation.set(-0.22, worldYaw, 0, 'YXZ');
    }

    // 2. Determine left/right flip relative to camera right vector
    if (opts.facingLocal && opts.facingLocal.lengthSq() > 0.01) {
      this.tmpCamRight.set(1, 0, 0).applyQuaternion(cam.quaternion).setY(0).normalize();
      this.tmpFaceWorld.copy(opts.facingLocal).setY(0);
      if (parent) {
        parent.getWorldQuaternion(this.tmpQuat);
        this.tmpFaceWorld.applyQuaternion(this.tmpQuat);
      }
      const dotR = this.tmpFaceWorld.dot(this.tmpCamRight);
      if (Math.abs(dotR) > 0.14) {
        this.flipX = dotR >= 0 ? 1 : -1;
      }
    }
    this.mat.uniforms.uFlipX.value = this.flipX;
    this.mat.uniforms.uFlash.value = opts.flash ?? 0;

    // 3. Expressive HD-2D idle breathing / walk bounce / attack lunge
    let sx = 1;
    let sy = 1;
    let bounceY = 0;
    if (opts.attacking) {
      const pulse = Math.sin(t * 28);
      sx = 1.14 + 0.06 * pulse;
      sy = 0.92 - 0.04 * pulse;
      bounceY = 0.12;
    } else if (opts.moving) {
      const step = Math.abs(Math.sin(t * 11.5));
      bounceY = step * 0.16;
      sx = 1.04 - step * 0.06;
      sy = 0.96 + step * 0.07;
    } else {
      const breath = Math.sin(t * 3.1);
      sx = 1.0 + breath * 0.016;
      sy = 1.0 - breath * 0.018;
    }
    this.quad.position.y = bounceY;
    this.quad.scale.set(this.baseHeight * this.aspect * sx, this.baseHeight * sy, 1);
  }

  dispose(): void {
    this.quad.geometry.dispose();
    this.mat.dispose();
    this.shadowDisc.geometry.dispose();
    (this.shadowDisc.material as THREE.Material).dispose();
  }
}
