// Procedural hand-painted medieval PBR texture kit for Dawnstar Citadel (晨星王都):
// Generates crisp, tileable CanvasTextures (albedo + emissive) with zero external network
// dependency so half-timber plaster walls, stone masonry, fish-scale roof tiles, oak doors,
// and warm leaded-glass windows blend seamlessly with the CC0 Kenney Fantasy Town GLB kit.

import * as THREE from 'three';

export interface ArchMaterialSet {
  stone: THREE.MeshStandardMaterial;
  plaster: THREE.MeshStandardMaterial;
  timber: THREE.MeshStandardMaterial;
  roofCrimson: THREE.MeshStandardMaterial;
  roofSlate: THREE.MeshStandardMaterial;
  roofGold: THREE.MeshStandardMaterial;
  door: THREE.MeshStandardMaterial;
  windowGlow: THREE.MeshStandardMaterial;
  awningStripe: THREE.MeshStandardMaterial;
  iron: THREE.MeshStandardMaterial;
  goldMetal: THREE.MeshStandardMaterial;
  foliage: THREE.MeshStandardMaterial;
  flowerRed: THREE.MeshStandardMaterial;
  flowerGold: THREE.MeshStandardMaterial;
  water: THREE.MeshStandardMaterial;
  bannerCrimson: THREE.MeshStandardMaterial;
}

function makeCanvas(w: number, h: number, draw: (ctx: CanvasRenderingContext2D, w: number, h: number) => void): THREE.CanvasTexture {
  const canvas = document.createElement('canvas');
  canvas.width = w;
  canvas.height = h;
  const ctx = canvas.getContext('2d');
  if (ctx) draw(ctx, w, h);
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  tex.anisotropy = 8;
  tex.needsUpdate = true;
  return tex;
}

function createStoneTexture(): THREE.CanvasTexture {
  return makeCanvas(512, 512, (ctx, w, h) => {
    ctx.fillStyle = '#4e5466';
    ctx.fillRect(0, 0, w, h);
    const rows = 8;
    const rowH = h / rows;
    const tones = ['#6c7387', '#7b8296', '#61687a', '#868da1', '#5a6073'];
    for (let r = 0; r < rows; r++) {
      const y = r * rowH;
      const cols = 4;
      const colW = w / cols;
      const offset = (r % 2) * (colW * 0.5);
      for (let c = -1; c <= cols; c++) {
        const x = c * colW + offset;
        const tone = tones[(r * 7 + (c + 3) * 3) % tones.length];
        ctx.fillStyle = tone;
        ctx.fillRect(x + 2, y + 2, colW - 4, rowH - 4);
        // Subtle top highlight & bottom bevel
        ctx.fillStyle = 'rgba(255,255,255,0.12)';
        ctx.fillRect(x + 2, y + 2, colW - 4, 3);
        ctx.fillStyle = 'rgba(18,22,34,0.22)';
        ctx.fillRect(x + 2, y + rowH - 5, colW - 4, 3);
      }
    }
    // Subtle weathering speckles
    for (let i = 0; i < 240; i++) {
      const sx = (i * 53) % w;
      const sy = (i * 97) % h;
      ctx.fillStyle = i % 2 === 0 ? 'rgba(255,255,255,0.05)' : 'rgba(15,18,28,0.08)';
      ctx.fillRect(sx, sy, 3, 2);
    }
  });
}

function createPlasterTexture(): THREE.CanvasTexture {
  return makeCanvas(512, 512, (ctx, w, h) => {
    const grad = ctx.createLinearGradient(0, 0, 0, h);
    grad.addColorStop(0, '#eee2cd');
    grad.addColorStop(0.6, '#dfd0b8');
    grad.addColorStop(1, '#c8b69c');
    ctx.fillStyle = grad;
    ctx.fillRect(0, 0, w, h);

    // Subtle hand-troweled plaster variation
    for (let i = 0; i < 360; i++) {
      const px = (i * 71) % w;
      const py = (i * 43) % h;
      ctx.fillStyle = i % 3 === 0 ? 'rgba(255,250,240,0.14)' : 'rgba(120,96,72,0.06)';
      ctx.fillRect(px, py, 10 + (i % 8), 4 + (i % 4));
    }

    // Half-timber dark oak framing lines (vertical + horizontal + subtle diagonal brace)
    ctx.fillStyle = '#4a3123';
    ctx.fillRect(0, 0, w, 14);
    ctx.fillRect(0, h - 14, w, 14);
    ctx.fillRect(0, 0, 14, h);
    ctx.fillRect(w - 14, 0, 14, h);
    ctx.fillRect(w * 0.5 - 6, 0, 12, h);

    ctx.strokeStyle = '#573a29';
    ctx.lineWidth = 10;
    ctx.beginPath();
    ctx.moveTo(12, h - 12);
    ctx.lineTo(w * 0.5 - 4, 12);
    ctx.moveTo(w - 12, h - 12);
    ctx.lineTo(w * 0.5 + 4, 12);
    ctx.stroke();

    // Soft bevel highlight on timber edges
    ctx.fillStyle = 'rgba(255,220,180,0.09)';
    ctx.fillRect(14, 14, w - 28, 2);
  });
}

function createTimberTexture(): THREE.CanvasTexture {
  return makeCanvas(512, 512, (ctx, w, h) => {
    ctx.fillStyle = '#523626';
    ctx.fillRect(0, 0, w, h);
    for (let y = 0; y < h; y += 6) {
      ctx.fillStyle = y % 12 === 0 ? '#62422f' : '#432b1e';
      ctx.fillRect(0, y, w, 4);
    }
    for (let i = 0; i < 90; i++) {
      ctx.fillStyle = i % 2 === 0 ? 'rgba(255,225,190,0.06)' : 'rgba(20,10,6,0.14)';
      ctx.fillRect((i * 29) % w, (i * 19) % h, 26, 2);
    }
  });
}

function createRoofTileTexture(base: string, light: string, dark: string): THREE.CanvasTexture {
  return makeCanvas(512, 512, (ctx, w, h) => {
    ctx.fillStyle = dark;
    ctx.fillRect(0, 0, w, h);
    const rows = 8;
    const cols = 6;
    const rw = w / cols;
    const rh = h / rows;

    for (let r = 0; r < rows; r++) {
      const y = r * rh;
      const offset = (r % 2) * (rw * 0.5);
      for (let c = -1; c <= cols; c++) {
        const x = c * rw + offset;
        ctx.fillStyle = (r + c) % 3 === 0 ? light : base;
        ctx.beginPath();
        ctx.moveTo(x + 2, y);
        ctx.lineTo(x + rw - 2, y);
        ctx.lineTo(x + rw - 2, y + rh * 0.68);
        ctx.quadraticCurveTo(x + rw * 0.5, y + rh * 1.06, x + 2, y + rh * 0.68);
        ctx.closePath();
        ctx.fill();

        // Tile rim shadow
        ctx.strokeStyle = 'rgba(10,12,20,0.34)';
        ctx.lineWidth = 2;
        ctx.stroke();

        // Subtle sunlit ridge highlight
        ctx.fillStyle = 'rgba(255,255,255,0.12)';
        ctx.fillRect(x + 5, y + 3, rw - 10, 3);
      }
    }
  });
}

function createOakDoorTexture(): THREE.CanvasTexture {
  return makeCanvas(256, 384, (ctx, w, h) => {
    ctx.fillStyle = '#3d2518';
    ctx.fillRect(0, 0, w, h);
    // Vertical oak planks
    const planks = 4;
    const pw = w / planks;
    for (let i = 0; i < planks; i++) {
      ctx.fillStyle = i % 2 === 0 ? '#5c3a25' : '#4f311f';
      ctx.fillRect(i * pw + 2, 4, pw - 4, h - 8);
    }
    // Wrought-iron straps & bolts
    ctx.fillStyle = '#252934';
    ctx.fillRect(6, 36, w - 12, 12);
    ctx.fillRect(6, h - 52, w - 12, 12);
    // Brass ring handle
    ctx.strokeStyle = '#e5b94c';
    ctx.lineWidth = 4;
    ctx.beginPath();
    ctx.arc(w * 0.76, h * 0.54, 9, 0, Math.PI * 2);
    ctx.stroke();
    // Outer frame
    ctx.strokeStyle = '#2b180f';
    ctx.lineWidth = 8;
    ctx.strokeRect(4, 4, w - 8, h - 8);
  });
}

function createWindowGlowTexture(): THREE.CanvasTexture {
  return makeCanvas(256, 256, (ctx, w, h) => {
    const grad = ctx.createRadialGradient(w * 0.5, h * 0.45, 8, w * 0.5, h * 0.5, w * 0.65);
    grad.addColorStop(0, '#fff7cc');
    grad.addColorStop(0.55, '#ffcf66');
    grad.addColorStop(1, '#d9842b');
    ctx.fillStyle = grad;
    ctx.fillRect(0, 0, w, h);

    // Warm leaded diamond lattice mullions
    ctx.strokeStyle = '#3b261b';
    ctx.lineWidth = 5;
    ctx.beginPath();
    ctx.moveTo(w * 0.5, 0);
    ctx.lineTo(w * 0.5, h);
    ctx.moveTo(0, h * 0.5);
    ctx.lineTo(w, h * 0.5);
    ctx.stroke();

    ctx.lineWidth = 2.5;
    ctx.beginPath();
    ctx.moveTo(0, h * 0.5);
    ctx.lineTo(w * 0.5, 0);
    ctx.lineTo(w, h * 0.5);
    ctx.lineTo(w * 0.5, h);
    ctx.closePath();
    ctx.stroke();

    ctx.strokeStyle = '#2c1c13';
    ctx.lineWidth = 10;
    ctx.strokeRect(5, 5, w - 10, h - 10);
  });
}

function createAwningStripeTexture(): THREE.CanvasTexture {
  return makeCanvas(256, 256, (ctx, w, h) => {
    const stripes = 6;
    const sw = w / stripes;
    for (let i = 0; i < stripes; i++) {
      ctx.fillStyle = i % 2 === 0 ? '#a82c38' : '#efe3cc';
      ctx.fillRect(i * sw, 0, sw, h);
    }
    ctx.fillStyle = 'rgba(0,0,0,0.16)';
    ctx.fillRect(0, h - 16, w, 16);
  });
}

let cachedMaterials: ArchMaterialSet | null = null;

export function getArchitecturalMaterials(): ArchMaterialSet {
  if (cachedMaterials) return cachedMaterials;

  const stoneTex = createStoneTexture();
  stoneTex.repeat.set(2, 1.5);
  const plasterTex = createPlasterTexture();
  const timberTex = createTimberTexture();
  const crimsonTex = createRoofTileTexture('#9e2c38', '#bf3c47', '#631823');
  crimsonTex.repeat.set(2, 2);
  const slateTex = createRoofTileTexture('#3f5578', '#567099', '#25334a');
  slateTex.repeat.set(2, 2);
  const goldTex = createRoofTileTexture('#c9942c', '#e6b74c', '#7d5616');
  goldTex.repeat.set(2, 2);
  const doorTex = createOakDoorTexture();
  const winTex = createWindowGlowTexture();
  const awningTex = createAwningStripeTexture();

  cachedMaterials = {
    stone: new THREE.MeshStandardMaterial({ map: stoneTex, roughness: 0.86, metalness: 0.06 }),
    plaster: new THREE.MeshStandardMaterial({ map: plasterTex, roughness: 0.82, metalness: 0.04 }),
    timber: new THREE.MeshStandardMaterial({ map: timberTex, roughness: 0.84, metalness: 0.06 }),
    roofCrimson: new THREE.MeshStandardMaterial({ map: crimsonTex, roughness: 0.74, metalness: 0.08 }),
    roofSlate: new THREE.MeshStandardMaterial({ map: slateTex, roughness: 0.72, metalness: 0.14 }),
    roofGold: new THREE.MeshStandardMaterial({ map: goldTex, roughness: 0.45, metalness: 0.48 }),
    door: new THREE.MeshStandardMaterial({ map: doorTex, roughness: 0.78, metalness: 0.12 }),
    windowGlow: new THREE.MeshStandardMaterial({
      map: winTex,
      emissive: new THREE.Color('#ffbe55'),
      emissiveMap: winTex,
      emissiveIntensity: 0.85,
      roughness: 0.35,
      metalness: 0.1,
    }),
    awningStripe: new THREE.MeshStandardMaterial({ map: awningTex, roughness: 0.85, metalness: 0.02 }),
    iron: new THREE.MeshStandardMaterial({ color: 0x2a2f3c, roughness: 0.48, metalness: 0.72 }),
    goldMetal: new THREE.MeshStandardMaterial({ color: 0xe6b84c, roughness: 0.34, metalness: 0.75 }),
    foliage: new THREE.MeshStandardMaterial({ color: 0x3a6e36, roughness: 0.88, metalness: 0.02 }),
    flowerRed: new THREE.MeshStandardMaterial({ color: 0xd94b54, roughness: 0.75 }),
    flowerGold: new THREE.MeshStandardMaterial({ color: 0xf4c84c, roughness: 0.75 }),
    water: new THREE.MeshStandardMaterial({ color: 0x3b7aa8, roughness: 0.2, metalness: 0.35 }),
    bannerCrimson: new THREE.MeshStandardMaterial({ color: 0x9e2334, roughness: 0.76, side: THREE.DoubleSide }),
  };

  return cachedMaterials;
}
