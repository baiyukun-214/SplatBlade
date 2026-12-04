// High-Craft Stylized 3D Anime/Fantasy Character Builder bound directly to real 41-bone
// KayKit skeletal rigs (`*.rig.glb`). Provides bespoke sculpted heads with hand-painted
// anime face textures, layered hair, medieval fantasy armor, flowing capes, and glowing
// signature weapons (greatsword, astrolabe staff, waraxe, dual frostblades, longbow, lance)
// for all 6 heroes + Boss until optional external Tripo/Meshy/VRoid `.glb` overrides are dropped in.

import * as THREE from 'three';

export interface CharacterLook {
  rigFile: string;
  skinColor: number;
  hairColor: number;
  hairHighlight: number;
  eyeColor: string;
  eyeDark: string;
  armorPrimary: number;
  armorSecondary: number;
  accentGold: number;
  capeColor: number;
  pantsColor: number;
  bootColor: number;
  weaponGlow: number;
  hairStyle: 'spiky' | 'long_beret' | 'beard_heavy' | 'sleek_scarf' | 'hooded' | 'ponytail_tiara' | 'horned_helm';
  weaponStyle: 'greatsword' | 'staff' | 'waraxe' | 'dual_blades' | 'bow' | 'lance_shield' | 'boss_cleaver';
  bulky?: number;
  hasSkirt?: boolean;
  isBoss?: boolean;
}

export const CHARACTER_LOOKS: Record<string, CharacterLook> = {
  ash: {
    rigFile: 'hero',
    skinColor: 0xf7d7c4,
    hairColor: 0xdce4f2,
    hairHighlight: 0xffffff,
    eyeColor: '#e04252',
    eyeDark: '#6b1224',
    armorPrimary: 0x223868,
    armorSecondary: 0x3b588f,
    accentGold: 0xf0c24b,
    capeColor: 0xa62639,
    pantsColor: 0x1e2438,
    bootColor: 0x2e2324,
    weaponGlow: 0xffc65c,
    hairStyle: 'spiky',
    weaponStyle: 'greatsword',
  },
  lyra: {
    rigFile: 'lyra',
    skinColor: 0xfce0ce,
    hairColor: 0xf2c96b,
    hairHighlight: 0xfff3c4,
    eyeColor: '#3ca4e8',
    eyeDark: '#16427a',
    armorPrimary: 0x253e78,
    armorSecondary: 0xeae2d3,
    accentGold: 0xf5ca58,
    capeColor: 0x325ca8,
    pantsColor: 0x24345c,
    bootColor: 0x452d25,
    weaponGlow: 0x72e2ff,
    hairStyle: 'long_beret',
    weaponStyle: 'staff',
    hasSkirt: true,
  },
  bram: {
    rigFile: 'bram',
    skinColor: 0xe6b89c,
    hairColor: 0xc9d0dc,
    hairHighlight: 0xf0f4fa,
    eyeColor: '#e08b2c',
    eyeDark: '#66340c',
    armorPrimary: 0x4d3c3a,
    armorSecondary: 0x7a5c4e,
    accentGold: 0xe6a639,
    capeColor: 0x8f291c,
    pantsColor: 0x2b2426,
    bootColor: 0x261d1b,
    weaponGlow: 0xff7728,
    hairStyle: 'beard_heavy',
    weaponStyle: 'waraxe',
    bulky: 1.24,
  },
  silas: {
    rigFile: 'silas',
    skinColor: 0xf0d5c8,
    hairColor: 0x1d2438,
    hairHighlight: 0x486299,
    eyeColor: '#5ad0ff',
    eyeDark: '#164a78',
    armorPrimary: 0x1d2133,
    armorSecondary: 0x3b486e,
    accentGold: 0x9ec8f2,
    capeColor: 0x283863,
    pantsColor: 0x151824,
    bootColor: 0x1c202e,
    weaponGlow: 0x7ce6ff,
    hairStyle: 'sleek_scarf',
    weaponStyle: 'dual_blades',
  },
  kael: {
    rigFile: 'kael',
    skinColor: 0xf2ccb4,
    hairColor: 0x5c3c28,
    hairHighlight: 0x8c5f40,
    eyeColor: '#48c774',
    eyeDark: '#17542e',
    armorPrimary: 0x2b5c3e,
    armorSecondary: 0x6b4c32,
    accentGold: 0xe0b956,
    capeColor: 0x214a32,
    pantsColor: 0x2e2a24,
    bootColor: 0x3d281c,
    weaponGlow: 0x6cf59b,
    hairStyle: 'hooded',
    weaponStyle: 'bow',
  },
  sera: {
    rigFile: 'sera',
    skinColor: 0xfce0cf,
    hairColor: 0xf5d67a,
    hairHighlight: 0xfff8db,
    eyeColor: '#f0b63a',
    eyeDark: '#7a4d0e',
    armorPrimary: 0xebe8e0,
    armorSecondary: 0xc9d6eb,
    accentGold: 0xf2c249,
    capeColor: 0x2c56a8,
    pantsColor: 0xd8dce6,
    bootColor: 0xc2c8d6,
    weaponGlow: 0xffe478,
    hairStyle: 'ponytail_tiara',
    weaponStyle: 'lance_shield',
    hasSkirt: true,
  },
  boss: {
    rigFile: 'boss',
    skinColor: 0x241d2e,
    hairColor: 0x1b1524,
    hairHighlight: 0x45325c,
    eyeColor: '#ff5228',
    eyeDark: '#7a1208',
    armorPrimary: 0x242030,
    armorSecondary: 0x473a59,
    accentGold: 0xd98a2b,
    capeColor: 0x5c1824,
    pantsColor: 0x1b1824,
    bootColor: 0x1a1521,
    weaponGlow: 0xff6229,
    hairStyle: 'horned_helm',
    weaponStyle: 'boss_cleaver',
    bulky: 1.38,
    isBoss: true,
  },
};

const faceTexCache = new Map<string, THREE.CanvasTexture>();

function createAnimeFaceTexture(id: string, look: CharacterLook): THREE.CanvasTexture {
  const cached = faceTexCache.get(id);
  if (cached) return cached;

  const canvas = document.createElement('canvas');
  canvas.width = 256;
  canvas.height = 256;
  const ctx = canvas.getContext('2d');
  if (ctx) {
    const skinHex = '#' + look.skinColor.toString(16).padStart(6, '0');
    ctx.fillStyle = skinHex;
    ctx.fillRect(0, 0, 256, 256);

    if (look.isBoss) {
      // Dark obsidian faceplate with glowing magma visor eyes
      ctx.fillStyle = '#1b1726';
      ctx.fillRect(0, 0, 256, 256);
      ctx.fillStyle = '#332b45';
      ctx.fillRect(48, 88, 160, 120);
      // Glowing eye slits
      ctx.fillStyle = look.eyeColor;
      ctx.beginPath();
      ctx.moveTo(74, 124);
      ctx.lineTo(114, 134);
      ctx.lineTo(108, 146);
      ctx.lineTo(72, 136);
      ctx.closePath();
      ctx.fill();
      ctx.beginPath();
      ctx.moveTo(182, 124);
      ctx.lineTo(142, 134);
      ctx.lineTo(148, 146);
      ctx.lineTo(184, 136);
      ctx.closePath();
      ctx.fill();
      // White hot core
      ctx.fillStyle = '#fff0b3';
      ctx.fillRect(88, 131, 14, 6);
      ctx.fillRect(154, 131, 14, 6);
    } else {
      // Soft anime cheek blush
      ctx.fillStyle = 'rgba(235, 118, 125, 0.24)';
      ctx.beginPath();
      ctx.ellipse(84, 152, 16, 8, 0, 0, Math.PI * 2);
      ctx.ellipse(172, 152, 16, 8, 0, 0, Math.PI * 2);
      ctx.fill();

      // Draw expressive anime eyes centered on front (+Z -> u=0.5 on SphereGeometry rotated)
      const drawEye = (cx: number) => {
        // Sclera
        ctx.fillStyle = '#ffffff';
        ctx.beginPath();
        ctx.ellipse(cx, 132, 16, 18, 0, 0, Math.PI * 2);
        ctx.fill();
        // Iris gradient
        const grad = ctx.createLinearGradient(cx, 118, cx, 148);
        grad.addColorStop(0, look.eyeDark);
        grad.addColorStop(0.55, look.eyeColor);
        grad.addColorStop(1, '#ffffff');
        ctx.fillStyle = grad;
        ctx.beginPath();
        ctx.ellipse(cx, 133, 12, 15, 0, 0, Math.PI * 2);
        ctx.fill();
        // Pupil
        ctx.fillStyle = '#141624';
        ctx.beginPath();
        ctx.ellipse(cx, 134, 6, 8, 0, 0, Math.PI * 2);
        ctx.fill();
        // Catchlight sparkles
        ctx.fillStyle = '#ffffff';
        ctx.beginPath();
        ctx.arc(cx - 5, 126, 4.5, 0, Math.PI * 2);
        ctx.arc(cx + 5, 139, 2.4, 0, Math.PI * 2);
        ctx.fill();
        // Upper lash line
        ctx.strokeStyle = '#1a1520';
        ctx.lineWidth = 4.5;
        ctx.beginPath();
        ctx.arc(cx, 135, 18, Math.PI * 1.12, Math.PI * 1.88);
        ctx.stroke();
        // Eyebrow
        const hairHex = '#' + look.hairColor.toString(16).padStart(6, '0');
        ctx.strokeStyle = hairHex;
        ctx.lineWidth = 4;
        ctx.beginPath();
        ctx.moveTo(cx - 15, 108);
        ctx.quadraticCurveTo(cx, 103, cx + 15, 108);
        ctx.stroke();
      };
      drawEye(96);
      drawEye(160);

      // Subtle nose shadow & confident smile
      ctx.fillStyle = 'rgba(155, 95, 78, 0.35)';
      ctx.beginPath();
      ctx.arc(128, 154, 2.5, 0, Math.PI * 2);
      ctx.fill();
      ctx.strokeStyle = '#9c524b';
      ctx.lineWidth = 2.6;
      ctx.beginPath();
      ctx.arc(128, 166, 9, 0.15 * Math.PI, 0.85 * Math.PI);
      ctx.stroke();
    }
  }

  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.needsUpdate = true;
  faceTexCache.set(id, tex);
  return tex;
}

function makeStd(color: number, roughness = 0.68, metalness = 0.12, emissive = 0x000000, emissiveIntensity = 0): THREE.MeshStandardMaterial {
  return new THREE.MeshStandardMaterial({
    color,
    roughness,
    metalness,
    emissive,
    emissiveIntensity,
  });
}

function addPart(
  parent: THREE.Object3D,
  geo: THREE.BufferGeometry,
  mat: THREE.Material,
  x = 0,
  y = 0,
  z = 0,
  rx = 0,
  ry = 0,
  rz = 0,
): THREE.Mesh {
  const m = new THREE.Mesh(geo, mat);
  m.position.set(x, y, z);
  if (rx || ry || rz) m.rotation.set(rx, ry, rz);
  m.frustumCulled = false;
  parent.add(m);
  return m;
}

/**
 * Attaches sculpted high-craft anime/fantasy 3D character meshes & signature weapons
 * directly to a loaded KayKit 41-bone skeleton scene.
 */
export function attachStylizedCharacterMeshes(rigScene: THREE.Group, id: string): void {
  const look = CHARACTER_LOOKS[id] ?? CHARACTER_LOOKS.ash;
  const b = look.bulky ?? 1.0;

  const skinMat = makeStd(look.skinColor, 0.72, 0.02);
  const faceMat = new THREE.MeshStandardMaterial({
    map: createAnimeFaceTexture(id, look),
    roughness: 0.68,
    metalness: 0.02,
  });
  const hairMat = makeStd(look.hairColor, 0.6, 0.08);
  const hairHiMat = makeStd(look.hairHighlight, 0.52, 0.12);
  const armorMat = makeStd(look.armorPrimary, 0.56, 0.32);
  const armor2Mat = makeStd(look.armorSecondary, 0.58, 0.25);
  const goldMat = makeStd(look.accentGold, 0.35, 0.68);
  const capeMat = makeStd(look.capeColor, 0.82, 0.04);
  capeMat.side = THREE.DoubleSide;
  const pantsMat = makeStd(look.pantsColor, 0.78, 0.06);
  const bootMat = makeStd(look.bootColor, 0.65, 0.18);
  const steelMat = makeStd(0xcfd8e6, 0.3, 0.78);
  const glowMat = makeStd(look.weaponGlow, 0.25, 0.2, look.weaponGlow, 0.85);

  const find = (name: string) => rigScene.getObjectByName(name);
  const hips = find('hips');
  const spine = find('spine');
  const chest = find('chest');
  const head = find('head');
  const uArmL = find('upperarm.l');
  const lArmL = find('lowerarm.l');
  const handL = find('hand.l');
  const slotL = find('handslot.l');
  const uArmR = find('upperarm.r');
  const lArmR = find('lowerarm.r');
  const handR = find('hand.r');
  const slotR = find('handslot.r');
  const uLegL = find('upperleg.l');
  const lLegL = find('lowerleg.l');
  const footL = find('foot.l');
  const uLegR = find('upperleg.r');
  const lLegR = find('lowerleg.r');
  const footR = find('foot.r');

  // ---- 1. Hips / Belt / Skirt / Tassets ----
  if (hips) {
    addPart(hips, new THREE.CylinderGeometry(0.18 * b, 0.19 * b, 0.18, 12), armor2Mat, 0, 0.07, 0);
    // Belt + Gold Buckle
    addPart(hips, new THREE.CylinderGeometry(0.195 * b, 0.195 * b, 0.065, 12), bootMat, 0, 0.14, 0);
    addPart(hips, new THREE.BoxGeometry(0.1 * b, 0.085, 0.06), goldMat, 0, 0.14, 0.19 * b);
    if (look.hasSkirt) {
      addPart(hips, new THREE.CylinderGeometry(0.19, 0.32, 0.34, 14, 1, false), armorMat, 0, -0.05, 0);
      addPart(hips, new THREE.TorusGeometry(0.305, 0.02, 6, 18), goldMat, 0, -0.2, 0, Math.PI / 2);
    } else {
      // Front & side armor tassets
      addPart(hips, new THREE.BoxGeometry(0.14 * b, 0.24, 0.05), capeMat, 0, -0.04, 0.18 * b, -0.1);
      addPart(hips, new THREE.BoxGeometry(0.06, 0.22, 0.18 * b), armorMat, -0.2 * b, -0.02, 0, 0, 0, -0.14);
      addPart(hips, new THREE.BoxGeometry(0.06, 0.22, 0.18 * b), armorMat, 0.2 * b, -0.02, 0, 0, 0, 0.14);
    }
  }

  // ---- 2. Spine & Chest Armor + Cape ----
  if (spine) {
    addPart(spine, new THREE.CylinderGeometry(0.19 * b, 0.165 * b, 0.24, 12), armor2Mat, 0, 0.12, 0);
  }
  if (chest) {
    // Sculpted Breastplate
    addPart(chest, new THREE.CylinderGeometry(0.225 * b, 0.18 * b, 0.28, 12), armorMat, 0, 0.12, 0);
    addPart(chest, new THREE.BoxGeometry(0.26 * b, 0.22, 0.12 * b), armorMat, 0, 0.14, 0.14 * b);
    // Starlight Chest Crest / Boss Core
    if (look.isBoss) {
      addPart(chest, new THREE.OctahedronGeometry(0.12 * b, 0), glowMat, 0, 0.14, 0.21 * b);
      addPart(chest, new THREE.TorusGeometry(0.15 * b, 0.025, 6, 16), goldMat, 0, 0.14, 0.19 * b);
    } else {
      addPart(chest, new THREE.OctahedronGeometry(0.065, 0), goldMat, 0, 0.16, 0.21 * b);
      // Collar trim
      addPart(chest, new THREE.TorusGeometry(0.14 * b, 0.026, 6, 14), goldMat, 0, 0.26, 0, Math.PI / 2);
    }
    // Flowing Hero Cape mounted to back of chest
    const capeGeo = new THREE.BoxGeometry(0.46 * b, 0.72, 0.035);
    addPart(chest, capeGeo, capeMat, 0, -0.14, -0.21 * b, 0.16, 0, 0);
    addPart(chest, new THREE.BoxGeometry(0.48 * b, 0.06, 0.05), goldMat, 0, 0.2, -0.17 * b);
  }

  // ---- 3. Head + Anime Face + Signature Hair / Hat / Helm ----
  if (head) {
    // Neck
    addPart(head, new THREE.CylinderGeometry(0.065 * b, 0.078 * b, 0.1, 8), skinMat, 0, 0.02, 0);
    // Smooth Anime Head Sphere (rotated so texture U=0.5 faces +Z front!)
    const headR = look.isBoss ? 0.22 : 0.195;
    const headMesh = addPart(head, new THREE.SphereGeometry(headR, 18, 14), faceMat, 0, 0.21, 0, 0, -Math.PI / 2, 0);
    headMesh.scale.set(0.96, 1.04, 0.96);

    if (look.hairStyle === 'spiky') {
      // Ash: silver-white layered anime bangs + crown spikes
      addPart(head, new THREE.SphereGeometry(headR * 1.06, 14, 12, 0, Math.PI * 2, 0, Math.PI * 0.62), hairMat, 0, 0.23, -0.015);
      for (let i = -2; i <= 2; i++) {
        addPart(head, new THREE.ConeGeometry(0.055, 0.16, 5), i === 0 ? hairHiMat : hairMat, i * 0.052, 0.3, 0.155, 0.35, 0, i * 0.14);
      }
      // Back layered hair locks
      for (let i = -2; i <= 2; i++) {
        addPart(head, new THREE.ConeGeometry(0.07, 0.24, 5), hairMat, i * 0.06, 0.18, -0.17, -2.55, 0, -i * 0.1);
      }
    } else if (look.hairStyle === 'long_beret') {
      // Lyra: golden long locks + arcane scholar beret with gold star pin
      addPart(head, new THREE.SphereGeometry(headR * 1.06, 14, 12, 0, Math.PI * 2, 0, Math.PI * 0.6), hairMat, 0, 0.23, -0.02);
      addPart(head, new THREE.BoxGeometry(0.32, 0.38, 0.12), hairMat, 0, 0.06, -0.15, 0.14, 0, 0);
      addPart(head, new THREE.CylinderGeometry(0.04, 0.025, 0.26, 6), hairHiMat, -0.15, 0.1, 0.08, 0.08, 0, 0.12);
      addPart(head, new THREE.CylinderGeometry(0.04, 0.025, 0.26, 6), hairHiMat, 0.15, 0.1, 0.08, 0.08, 0, -0.12);
      // Tilted scholar beret
      addPart(head, new THREE.CylinderGeometry(0.24, 0.2, 0.09, 14), armorMat, 0.03, 0.38, -0.01, -0.12, 0, -0.18);
      addPart(head, new THREE.OctahedronGeometry(0.055, 0), goldMat, 0.16, 0.38, 0.14);
    } else if (look.hairStyle === 'beard_heavy') {
      // Bram: veteran silver hair, thick beard & iron brow circlet
      addPart(head, new THREE.SphereGeometry(headR * 1.07, 14, 10, 0, Math.PI * 2, 0, Math.PI * 0.56), hairMat, 0, 0.23, -0.01);
      addPart(head, new THREE.TorusGeometry(headR * 1.04, 0.025, 6, 14), goldMat, 0, 0.31, 0, Math.PI / 2);
      addPart(head, new THREE.ConeGeometry(0.14, 0.22, 7), hairHiMat, 0, 0.05, 0.15, Math.PI + 0.18, 0, 0);
      addPart(head, new THREE.BoxGeometry(0.22, 0.06, 0.08), hairMat, 0, 0.12, 0.18);
    } else if (look.hairStyle === 'sleek_scarf') {
      // Silas: sleek frost-dark hair + high tactical scarf collar
      addPart(head, new THREE.SphereGeometry(headR * 1.06, 14, 12, 0, Math.PI * 2, 0, Math.PI * 0.62), hairMat, 0, 0.23, -0.02);
      addPart(head, new THREE.ConeGeometry(0.06, 0.18, 5), hairHiMat, -0.07, 0.27, 0.16, 0.3, 0, 0.22);
      addPart(head, new THREE.ConeGeometry(0.06, 0.17, 5), hairMat, 0.06, 0.28, 0.16, 0.32, 0, -0.18);
      addPart(head, new THREE.TorusGeometry(0.17, 0.055, 8, 14), capeMat, 0, 0.05, 0, Math.PI / 2);
    } else if (look.hairStyle === 'hooded') {
      // Kael: ranger forest hood + hair bangs
      addPart(head, new THREE.SphereGeometry(headR * 1.14, 14, 12, 0, Math.PI * 2, 0, Math.PI * 0.72), armorMat, 0, 0.22, -0.03);
      addPart(head, new THREE.ConeGeometry(0.15, 0.24, 6), armorMat, 0, 0.26, -0.2, -1.25, 0, 0);
      addPart(head, new THREE.BoxGeometry(0.18, 0.06, 0.08), hairMat, 0, 0.31, 0.15);
    } else if (look.hairStyle === 'ponytail_tiara') {
      // Sera: radiant golden ponytail + winged paladin tiara
      addPart(head, new THREE.SphereGeometry(headR * 1.06, 14, 12, 0, Math.PI * 2, 0, Math.PI * 0.6), hairMat, 0, 0.23, -0.015);
      addPart(head, new THREE.ConeGeometry(0.085, 0.38, 7), hairHiMat, 0, 0.16, -0.25, -2.5, 0, 0);
      addPart(head, new THREE.TorusGeometry(headR * 1.04, 0.02, 6, 16), goldMat, 0, 0.31, 0, Math.PI / 2);
      // Small angelic side wings on tiara
      addPart(head, new THREE.BoxGeometry(0.12, 0.07, 0.03), goldMat, -0.21, 0.34, 0.02, 0, 0.3, 0.45);
      addPart(head, new THREE.BoxGeometry(0.12, 0.07, 0.03), goldMat, 0.21, 0.34, 0.02, 0, -0.3, -0.45);
    } else if (look.hairStyle === 'horned_helm') {
      // Boss: dread horned iron crown & obsidian helm
      addPart(head, new THREE.SphereGeometry(headR * 1.12, 12, 10, 0, Math.PI * 2, 0, Math.PI * 0.65), armorMat, 0, 0.23, -0.01);
      addPart(head, new THREE.ConeGeometry(0.065, 0.32, 6), goldMat, -0.19, 0.36, 0.02, 0.15, 0, 0.65);
      addPart(head, new THREE.ConeGeometry(0.065, 0.32, 6), goldMat, 0.19, 0.36, 0.02, 0.15, 0, -0.65);
      addPart(head, new THREE.BoxGeometry(0.07, 0.22, 0.36), armor2Mat, 0, 0.42, -0.02);
    }
  }

  // ---- 4. Arms, Pauldrons & Gauntlets ----
  const dressArm = (uArm: THREE.Object3D | undefined, lArm: THREE.Object3D | undefined, hand: THREE.Object3D | undefined, side: -1 | 1) => {
    if (uArm) {
      // Sculpted Pauldron at shoulder
      addPart(uArm, new THREE.SphereGeometry(0.115 * b, 10, 8), armorMat, 0, 0.02, 0);
      addPart(uArm, new THREE.TorusGeometry(0.11 * b, 0.018, 6, 12), goldMat, 0, 0.06, 0, Math.PI / 2);
      addPart(uArm, new THREE.CylinderGeometry(0.068 * b, 0.06 * b, 0.22, 8), armor2Mat, 0, 0.13, 0);
    }
    if (lArm) {
      addPart(lArm, new THREE.CylinderGeometry(0.062 * b, 0.055 * b, 0.22, 8), armorMat, 0, 0.12, 0);
      addPart(lArm, new THREE.TorusGeometry(0.062 * b, 0.014, 6, 10), goldMat, 0, 0.2, 0, Math.PI / 2);
    }
    if (hand) {
      addPart(hand, new THREE.SphereGeometry(0.055 * b, 8, 6), bootMat, 0, 0.04, 0);
    }
    void side;
  };
  dressArm(uArmL, lArmL, handL, 1);
  dressArm(uArmR, lArmR, handR, -1);

  // ---- 5. Legs, Greaves & Boots ----
  const dressLeg = (uLeg: THREE.Object3D | undefined, lLeg: THREE.Object3D | undefined, foot: THREE.Object3D | undefined) => {
    if (uLeg) {
      addPart(uLeg, new THREE.CylinderGeometry(0.088 * b, 0.074 * b, 0.22, 8), pantsMat, 0, 0.11, 0);
    }
    if (lLeg) {
      addPart(lLeg, new THREE.CylinderGeometry(0.076 * b, 0.065 * b, 0.18, 8), bootMat, 0, 0.09, 0);
      addPart(lLeg, new THREE.SphereGeometry(0.07 * b, 8, 6), goldMat, 0, 0.02, 0.045 * b);
    }
    if (foot) {
      addPart(foot, new THREE.BoxGeometry(0.11 * b, 0.09, 0.2 * b), bootMat, 0, 0.05, 0.05);
    }
  };
  dressLeg(uLegL, lLegL, footL);
  dressLeg(uLegR, lLegR, footR);

  // ---- 6. Signature 3D Weapons attached to handslot.r / handslot.l ----
  const buildSword = (parent: THREE.Object3D, length: number, width: number, glowBlade: boolean) => {
    const wg = new THREE.Group();
    // Align blade along weapon-forward axis in KayKit handslot space
    wg.rotation.set(Math.PI / 2, 0, 0);
    addPart(wg, new THREE.CylinderGeometry(0.024, 0.024, 0.24, 6), bootMat, 0, -0.06, 0);
    addPart(wg, new THREE.SphereGeometry(0.04, 8, 6), goldMat, 0, -0.19, 0);
    addPart(wg, new THREE.BoxGeometry(width * 2.4, 0.055, 0.06), goldMat, 0, 0.08, 0);
    addPart(wg, new THREE.BoxGeometry(width, length, 0.032), steelMat, 0, 0.1 + length * 0.5, 0);
    if (glowBlade) {
      addPart(wg, new THREE.BoxGeometry(width * 0.42, length * 0.9, 0.042), glowMat, 0, 0.12 + length * 0.48, 0);
    }
    addPart(wg, new THREE.ConeGeometry(width * 0.65, 0.2, 4), glowBlade ? glowMat : steelMat, 0, 0.1 + length + 0.1, 0, 0, Math.PI / 4, 0);
    parent.add(wg);
  };

  if (look.weaponStyle === 'greatsword' && slotR) {
    buildSword(slotR, 0.96, 0.11, true);
  } else if (look.weaponStyle === 'boss_cleaver' && slotR) {
    buildSword(slotR, 1.28, 0.17, true);
  } else if (look.weaponStyle === 'dual_blades') {
    if (slotR) buildSword(slotR, 0.78, 0.075, true);
    if (slotL) buildSword(slotL, 0.72, 0.07, true);
  } else if (look.weaponStyle === 'staff' && slotR) {
    const wg = new THREE.Group();
    wg.rotation.set(Math.PI / 2, 0, 0);
    addPart(wg, new THREE.CylinderGeometry(0.024, 0.028, 1.38, 8), bootMat, 0, 0.45, 0);
    addPart(wg, new THREE.TorusGeometry(0.16, 0.022, 8, 18), goldMat, 0, 1.24, 0);
    addPart(wg, new THREE.TorusGeometry(0.1, 0.015, 6, 14), goldMat, 0, 1.24, 0, Math.PI / 3, Math.PI / 4, 0);
    addPart(wg, new THREE.OctahedronGeometry(0.08, 0), glowMat, 0, 1.24, 0);
    slotR.add(wg);
  } else if (look.weaponStyle === 'waraxe' && slotR) {
    const wg = new THREE.Group();
    wg.rotation.set(Math.PI / 2, 0, 0);
    addPart(wg, new THREE.CylinderGeometry(0.032, 0.036, 1.18, 8), bootMat, 0, 0.36, 0);
    addPart(wg, new THREE.BoxGeometry(0.46, 0.32, 0.055), steelMat, 0, 0.88, 0);
    addPart(wg, new THREE.BoxGeometry(0.5, 0.07, 0.068), glowMat, 0, 0.88, 0);
    addPart(wg, new THREE.ConeGeometry(0.06, 0.18, 4), goldMat, 0, 1.1, 0);
    slotR.add(wg);
  } else if (look.weaponStyle === 'bow' && slotL) {
    const wg = new THREE.Group();
    wg.rotation.set(Math.PI / 2, 0, 0);
    addPart(wg, new THREE.TorusGeometry(0.48, 0.026, 8, 20, Math.PI * 1.15), bootMat, -0.25, 0, 0, 0, 0, -Math.PI * 0.575);
    addPart(wg, new THREE.CylinderGeometry(0.008, 0.008, 0.92, 4), glowMat, 0.08, 0, 0);
    slotL.add(wg);
  } else if (look.weaponStyle === 'lance_shield') {
    if (slotR) {
      const wg = new THREE.Group();
      wg.rotation.set(Math.PI / 2, 0, 0);
      addPart(wg, new THREE.CylinderGeometry(0.024, 0.028, 1.48, 8), goldMat, 0, 0.52, 0);
      addPart(wg, new THREE.ConeGeometry(0.075, 0.42, 6), glowMat, 0, 1.38, 0);
      addPart(wg, new THREE.CylinderGeometry(0.09, 0.04, 0.14, 8), armorMat, 0, 0.14, 0);
      slotR.add(wg);
    }
    if (slotL) {
      const sg = new THREE.Group();
      addPart(sg, new THREE.CylinderGeometry(0.28, 0.28, 0.05, 12), armorMat, 0, 0, 0.08, Math.PI / 2, 0, 0);
      addPart(sg, new THREE.TorusGeometry(0.27, 0.025, 6, 16), goldMat, 0, 0, 0.09);
      addPart(sg, new THREE.OctahedronGeometry(0.08, 0), glowMat, 0, 0, 0.12);
      slotL.add(sg);
    }
  }
}
