#!/usr/bin/env node
/**
 * Generates crisp HD-2D transparent pixel-art sprites (idle + 6-frame _walk + 6-frame _attack)
 * for all 8 new Act I Red Iron Town enemies & monsters approved by the user:
 *   Royal / Star-Bureau (4):
 *     - enemy_spy_assassin  (星枢密探刺客)
 *     - enemy_spy_mage      (星枢术士)
 *     - enemy_crossbow      (高台星弩手)
 *     - enemy_shield_guard  (暗铁重盾卫)
 *   Volcanic Mine Monsters (4):
 *     - enemy_mine_beetle   (星蚀矿虫)
 *     - enemy_lava_slime    (赤铁熔岩史莱姆)
 *     - enemy_crystal_fiend (星晶岩魔)
 *     - boss_lava_colossus  (精英·星蚀熔岩巨像 — 160x160 elite scale)
 */

import path from 'node:path';
import sharp from 'sharp';

const SPRITE_DIR = path.resolve(process.cwd(), 'splatblade_godot/assets/sprites');

function hexToRgba(hex, a = 255) {
  const n = parseInt(hex.replace('#', ''), 16);
  return [(n >> 16) & 255, (n >> 8) & 255, n & 255, a];
}

class PixelCanvas {
  constructor(gridSize, scale = 4) {
    this.g = gridSize;
    this.scale = scale;
    this.px = Array.from({ length: gridSize }, () => Array(gridSize).fill(null));
  }

  set(x, y, col) {
    const ix = Math.round(x), iy = Math.round(y);
    if (ix < 0 || ix >= this.g || iy < 0 || iy >= this.g) return;
    this.px[iy][ix] = col;
  }

  rect(x, y, w, h, col) {
    for (let j = 0; j < h; j++) {
      for (let i = 0; i < w; i++) this.set(x + i, y + j, col);
    }
  }

  ellipse(cx, cy, rx, ry, col) {
    for (let y = Math.floor(cy - ry); y <= Math.ceil(cy + ry); y++) {
      for (let x = Math.floor(cx - rx); x <= Math.ceil(cx + rx); x++) {
        const dx = (x - cx) / rx;
        const dy = (y - cy) / ry;
        if (dx * dx + dy * dy <= 1.0) this.set(x, y, col);
      }
    }
  }

  line(x0, y0, x1, y1, col, thickness = 1) {
    const steps = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0), 1) * 2;
    for (let s = 0; s <= steps; s++) {
      const t = s / steps;
      const x = Math.round(x0 + (x1 - x0) * t);
      const y = Math.round(y0 + (y1 - y0) * t);
      for (let dy = 0; dy < thickness; dy++) {
        for (let dx = 0; dx < thickness; dx++) this.set(x + dx, y + dy, col);
      }
    }
  }

  addOutline(outlineCol = '#14111c') {
    const out = this.px.map(r => r.slice());
    const dirs = [[1, 0], [-1, 0], [0, 1], [0, -1]];
    for (let y = 0; y < this.g; y++) {
      for (let x = 0; x < this.g; x++) {
        if (this.px[y][x] !== null) continue;
        for (const [dx, dy] of dirs) {
          const nx = x + dx, ny = y + dy;
          if (nx >= 0 && nx < this.g && ny >= 0 && ny < this.g && this.px[ny][nx] !== null) {
            out[y][x] = outlineCol;
            break;
          }
        }
      }
    }
    this.px = out;
  }

  toBuffer() {
    const W = this.g * this.scale;
    const H = this.g * this.scale;
    const buf = Buffer.alloc(W * H * 4);
    for (let gy = 0; gy < this.g; gy++) {
      for (let gx = 0; gx < this.g; gx++) {
        const c = this.px[gy][gx];
        if (!c) continue;
        const [r, g, b, a] = Array.isArray(c) ? c : hexToRgba(c, 255);
        for (let sy = 0; sy < this.scale; sy++) {
          for (let sx = 0; sx < this.scale; sx++) {
            const p = ((gy * this.scale + sy) * W + (gx * this.scale + sx)) * 4;
            buf[p] = r; buf[p + 1] = g; buf[p + 2] = b; buf[p + 3] = a;
          }
        }
      }
    }
    return { buf, width: W, height: H };
  }
}

function drawSpyAssassin(pose = 'idle', frame = 0) {
  const c = new PixelCanvas(32, 4);
  const bob = pose === 'walk' ? (frame % 2 === 0 ? 0 : -1) : 0;
  const leg = pose === 'walk' ? [2, 1, 0, -2, -1, 0][frame % 6] : 0;
  const lunge = pose === 'attack' ? [0, -2, 2, 4, 2, 0][frame % 6] : 0;
  const ox = lunge;
  const oy = bob;

  // Flowing indigo assassin cloak
  c.rect(10 + ox, 12 + oy, 11, 13, '#222645');
  c.rect(9 + ox, 16 + oy, 3, 9, '#191b33');
  c.rect(12 + ox, 13 + oy, 7, 10, '#313761');
  // Violet sash & gold buckle
  c.rect(12 + ox, 19 + oy, 8, 2, '#7d38b8');
  c.rect(15 + ox, 19 + oy, 2, 2, '#e8c15a');
  // Legs & boots
  c.rect(12 + ox + leg, 24, 3, 5, '#1e2036');
  c.rect(17 + ox - leg, 24, 3, 5, '#1e2036');
  c.rect(12 + ox + leg, 28, 4, 2, '#131424');
  c.rect(17 + ox - leg, 28, 4, 2, '#131424');
  // Hooded head & glowing violet eyes
  c.ellipse(16 + ox, 9 + oy, 4.5, 4.2, '#282d52');
  c.rect(13 + ox, 8 + oy, 6, 4, '#1a1626');
  c.rect(14 + ox, 9 + oy, 2, 1, '#d878ff');
  c.rect(17 + ox, 9 + oy, 2, 1, '#d878ff');
  // Scarf mask
  c.rect(13 + ox, 11 + oy, 6, 2, '#5a2b82');
  // Twin glowing astral daggers
  const slashExtend = pose === 'attack' && (frame === 2 || frame === 3 || frame === 4) ? 5 : 0;
  c.line(19 + ox, 16 + oy, 24 + ox + slashExtend, 13 + oy, '#b964ff', 1);
  c.line(20 + ox, 17 + oy, 25 + ox + slashExtend, 14 + oy, '#f3d4ff', 1);
  c.line(11 + ox, 18 + oy, 7 + ox, 22 + oy, '#9a4ee6', 1);
  if (pose === 'attack' && (frame === 3 || frame === 4)) {
    // Violet twin slash arc VFX
    c.line(23 + ox, 9 + oy, 29, 15 + oy, '#e8a8ff', 1);
    c.line(24 + ox, 11 + oy, 29, 19 + oy, '#a84cff', 1);
  }
  c.addOutline();
  return c.toBuffer();
}

function drawSpyMage(pose = 'idle', frame = 0) {
  const c = new PixelCanvas(32, 4);
  const bob = pose === 'walk' ? (frame % 2 === 0 ? 0 : -1) : (pose === 'attack' && frame >= 2 && frame <= 4 ? -1 : 0);
  const leg = pose === 'walk' ? [1, 0, -1, -1, 0, 1][frame % 6] : 0;
  const oy = bob;

  // Long dark purple-black robe with gold trim
  c.rect(11, 12 + oy, 10, 16, '#261a3d');
  c.rect(10, 21 + oy, 12, 7, '#1d1330');
  c.rect(14, 13 + oy, 4, 15, '#46266e');
  c.rect(10, 27 + oy, 12, 1, '#e6bd53');
  c.rect(13, 13 + oy, 1, 14, '#d9ad45');
  c.rect(18, 13 + oy, 1, 14, '#d9ad45');
  // Boots peeking out
  c.rect(12 + leg, 28, 3, 2, '#141020');
  c.rect(17 - leg, 28, 3, 2, '#141020');
  // Pointed hood + shadowed face + glowing magenta eyes
  c.ellipse(16, 9 + oy, 4.5, 4.2, '#352254');
  c.rect(14, 4 + oy, 4, 3, '#352254');
  c.rect(13, 8 + oy, 6, 4, '#130e1c');
  c.rect(14, 9 + oy, 2, 1, '#ff70e8');
  c.rect(17, 9 + oy, 2, 1, '#ff70e8');
  // Arcane Star-Eclipse Staff
  const staffLift = pose === 'attack' ? [0, -1, -3, -3, -2, 0][frame % 6] : 0;
  c.line(23, 28, 23, 8 + oy + staffLift, '#7d5a3b', 1);
  c.rect(22, 6 + oy + staffLift, 3, 3, '#e8c054');
  // Floating purple crystal orb
  c.ellipse(23, 5 + oy + staffLift, 2.0, 2.0, '#c65cff');
  c.set(23, 4 + oy + staffLift, '#f7d6ff');
  if (pose === 'attack' && (frame === 2 || frame === 3 || frame === 4)) {
    // Arcane star burst
    c.ellipse(27, 8 + oy, 2.5, 2.5, '#d870ff');
    c.set(27, 8 + oy, '#ffffff');
    c.set(29, 6 + oy, '#ff98f0');
    c.set(29, 11 + oy, '#ff98f0');
  }
  c.addOutline();
  return c.toBuffer();
}

function drawCrossbow(pose = 'idle', frame = 0) {
  const c = new PixelCanvas(32, 4);
  const bob = pose === 'walk' ? (frame % 2 === 0 ? 0 : -1) : 0;
  const leg = pose === 'walk' ? [2, 1, 0, -2, -1, 0][frame % 6] : 0;
  const recoil = pose === 'attack' && (frame === 3 || frame === 4) ? -1 : 0;
  const ox = recoil;
  const oy = bob;

  // Crimson Royal Cape
  c.rect(8 + ox, 12 + oy, 5, 13, '#8f1f2b');
  c.rect(9 + ox, 13 + oy, 3, 11, '#b82a38');
  // Dark iron cuirass & shoulder pads
  c.rect(11 + ox, 12 + oy, 9, 10, '#3a3f4d');
  c.rect(12 + ox, 13 + oy, 7, 8, '#525a6e');
  c.rect(11 + ox, 19 + oy, 9, 2, '#d4a644');
  // Legs & greaves
  c.rect(12 + ox + leg, 22, 3, 7, '#2d313d');
  c.rect(17 + ox - leg, 22, 3, 7, '#2d313d');
  c.rect(12 + ox + leg, 28, 4, 2, '#1d1f26');
  c.rect(17 + ox - leg, 28, 4, 2, '#1d1f26');
  // Iron kettle helmet + visor + crimson plume
  c.ellipse(15 + ox, 8 + oy, 4.2, 3.8, '#4a5263');
  c.rect(11 + ox, 9 + oy, 9, 2, '#697387');
  c.rect(13 + ox, 10 + oy, 5, 2, '#d9ab82');
  c.rect(16 + ox, 10 + oy, 1, 1, '#1c1824');
  c.rect(13 + ox, 4 + oy, 3, 2, '#cc2b3b');
  // Heavy Star-Crossbow held horizontally
  c.rect(17 + ox, 15 + oy, 10, 2, '#6e4526');
  c.rect(22 + ox, 11 + oy, 2, 10, '#8d97ab');
  c.rect(23 + ox, 12 + oy, 1, 8, '#e3b549');
  if (pose === 'attack' && (frame === 3 || frame === 4)) {
    // Glowing red-gold bolt fired!
    c.line(25, 15 + oy, 30, 15 + oy, '#ff5938', 1);
    c.set(30, 15 + oy, '#fff2b0');
    c.set(26, 14 + oy, '#ffcf66');
    c.set(26, 16 + oy, '#ffcf66');
  }
  c.addOutline();
  return c.toBuffer();
}

function drawShieldGuard(pose = 'idle', frame = 0) {
  const c = new PixelCanvas(32, 4);
  const bob = pose === 'walk' ? (frame % 2 === 0 ? 0 : -1) : 0;
  const leg = pose === 'walk' ? [1, 1, 0, -1, -1, 0][frame % 6] : 0;
  const bash = pose === 'attack' ? [0, -1, 2, 4, 2, 0][frame % 6] : 0;
  const ox = bash;
  const oy = bob;

  // Heavy dark-iron armored torso & pauldrons
  c.rect(10 + ox, 11 + oy, 11, 12, '#343845');
  c.rect(11 + ox, 12 + oy, 9, 10, '#494f61');
  c.rect(9 + ox, 11 + oy, 4, 4, '#5e667d');
  c.rect(18 + ox, 11 + oy, 4, 4, '#5e667d');
  // Crimson tabard
  c.rect(13 + ox, 18 + oy, 5, 7, '#a82230');
  // Heavy greaves
  c.rect(11 + ox + leg, 23, 4, 6, '#2a2d38');
  c.rect(16 + ox - leg, 23, 4, 6, '#2a2d38');
  c.rect(11 + ox + leg, 28, 4, 2, '#191b22');
  c.rect(16 + ox - leg, 28, 4, 2, '#191b22');
  // Full closed helm + crimson plume
  c.rect(12 + ox, 5 + oy, 7, 7, '#4c5366');
  c.rect(13 + ox, 6 + oy, 5, 5, '#646d85');
  c.rect(13 + ox, 8 + oy, 5, 1, '#14151c');
  c.rect(14 + ox, 2 + oy, 4, 3, '#c92638');
  // Spear behind
  c.line(9 + ox, 27, 9 + ox, 4 + oy, '#78573a', 1);
  c.rect(8 + ox, 2 + oy, 3, 3, '#b8c4d9');
  // Massive Tower Shield with royal gold trim & crimson emblem
  c.rect(18 + ox, 11 + oy, 7, 15, '#2b2f3b');
  c.rect(19 + ox, 12 + oy, 5, 13, '#464d61');
  c.rect(18 + ox, 11 + oy, 7, 1, '#e0b34c');
  c.rect(18 + ox, 25 + oy, 7, 1, '#e0b34c');
  c.rect(20 + ox, 15 + oy, 3, 6, '#b82534');
  c.rect(21 + ox, 17 + oy, 1, 2, '#f5d26b');
  if (pose === 'attack' && (frame === 3 || frame === 4)) {
    // Impact shock lines in front of shield
    c.line(26 + ox, 13 + oy, 29, 13 + oy, '#ffe082', 1);
    c.line(26 + ox, 18 + oy, 30, 18 + oy, '#ffb347', 1);
    c.line(26 + ox, 23 + oy, 29, 23 + oy, '#ffe082', 1);
  }
  c.addOutline();
  return c.toBuffer();
}

function drawMineBeetle(pose = 'idle', frame = 0) {
  const c = new PixelCanvas(32, 4);
  const bob = pose === 'walk' ? (frame % 2 === 0 ? 0 : -1) : 0;
  const leg = pose === 'walk' ? [1, 0, -1, 1, 0, -1][frame % 6] : 0;
  const lunge = pose === 'attack' ? [0, -2, 2, 4, 2, 0][frame % 6] : 0;
  const ox = lunge;
  const oy = bob;

  // 6 chitinous legs
  c.line(9 + ox, 24 + oy, 6 + ox + leg, 29, '#231c2e', 1);
  c.line(14 + ox, 25 + oy, 13 + ox - leg, 29, '#231c2e', 1);
  c.line(20 + ox, 25 + oy, 22 + ox + leg, 29, '#231c2e', 1);
  c.line(23 + ox, 24 + oy, 26 + ox - leg, 29, '#231c2e', 1);
  // Obsidian armored carapace
  c.ellipse(15 + ox, 20 + oy, 9.0, 5.5, '#2b2238');
  c.ellipse(15 + ox, 19 + oy, 7.5, 4.2, '#3f3254');
  // Glowing Star-Eclipse amethyst crystal cluster erupting from shell!
  c.line(12 + ox, 16 + oy, 10 + ox, 9 + oy, '#9e42f5', 2);
  c.line(15 + ox, 15 + oy, 16 + ox, 7 + oy, '#c56bff', 2);
  c.line(18 + ox, 16 + oy, 20 + ox, 10 + oy, '#8d36e0', 2);
  c.set(16 + ox, 7 + oy, '#f7d4ff');
  c.set(10 + ox, 9 + oy, '#f0c4ff');
  // Head & glowing violet eyes + mandibles
  c.ellipse(23 + ox, 21 + oy, 3.5, 3.0, '#241c30');
  c.rect(23 + ox, 20 + oy, 2, 1, '#ff66e0');
  const jawOpen = pose === 'attack' && (frame === 2 || frame === 3) ? 2 : 0;
  c.line(25 + ox, 22 + oy, 29 + ox, 20 + oy - jawOpen, '#c7b8d9', 1);
  c.line(25 + ox, 23 + oy, 29 + ox, 25 + oy + jawOpen, '#c7b8d9', 1);
  c.addOutline();
  return c.toBuffer();
}

function drawLavaSlime(pose = 'idle', frame = 0) {
  const c = new PixelCanvas(32, 4);
  const squish = pose === 'walk' ? [0, 1, 2, 1, 0, -1][frame % 6] : (pose === 'attack' ? [0, 2, -2, -3, 1, 0][frame % 6] : 0);
  const rx = 8.5 + squish * 0.7;
  const ry = 7.2 - squish * 0.6;
  const cy = 22 + squish * 0.6;
  const ox = pose === 'attack' && (frame === 2 || frame === 3) ? 3 : 0;

  // Molten translucent-style orange-crimson body
  c.ellipse(16 + ox, cy, rx, ry, '#c93312');
  c.ellipse(16 + ox, cy - 0.5, rx - 1.5, ry - 1.3, '#f25c19');
  // Bright yellow molten core
  c.ellipse(16 + ox, cy + 0.5, rx - 4.0, ry - 3.2, '#ffb82e');
  c.ellipse(16 + ox, cy + 0.5, rx - 6.0, ry - 4.8, '#fff299');
  // Dark cooled volcanic rock chunks floating inside
  c.rect(10 + ox, Math.round(cy + 2), 3, 2, '#3d1c17');
  c.rect(19 + ox, Math.round(cy - 3), 3, 2, '#3d1c17');
  // Fierce glowing eyes
  c.rect(17 + ox, Math.round(cy - 1), 2, 2, '#1f0b08');
  c.rect(21 + ox, Math.round(cy - 1), 2, 2, '#1f0b08');
  c.set(18 + ox, Math.round(cy - 1), '#fff6a8');
  c.set(22 + ox, Math.round(cy - 1), '#fff6a8');
  // Floating ember sparks above
  c.set(12 + ox, Math.round(cy - ry - 3 + (frame % 2)), '#ffd24d');
  c.set(20 + ox, Math.round(cy - ry - 2 - (frame % 2)), '#ff7b29');
  if (pose === 'attack' && (frame === 3 || frame === 4)) {
    // Magma splash!
    c.ellipse(27, Math.round(cy - 1), 2.2, 2.2, '#ff731c');
    c.set(27, Math.round(cy - 1), '#fff299');
    c.set(29, Math.round(cy - 4), '#ffae2b');
  }
  c.addOutline('#240d0a');
  return c.toBuffer();
}

function drawCrystalFiend(pose = 'idle', frame = 0) {
  const c = new PixelCanvas(32, 4);
  const floatY = pose === 'walk' ? [0, -1, -2, -1, 0, 1][frame % 6] : (pose === 'attack' && frame === 3 ? -2 : 0);
  const ox = pose === 'attack' ? [0, -1, 2, 4, 2, 0][frame % 6] : 0;
  const oy = floatY;

  // Heavy floating/stomping obsidian rock legs
  c.rect(10 + ox, 23 + oy, 4, 6, '#2d2838');
  c.rect(18 + ox, 23 + oy, 4, 6, '#2d2838');
  // Broad craggy basalt torso
  c.ellipse(16 + ox, 17 + oy, 7.5, 6.8, '#363045');
  c.ellipse(16 + ox, 16 + oy, 6.0, 5.2, '#4a435e');
  // Glowing violet Star-Crystal spikes erupting from shoulders & chest
  c.line(9 + ox, 13 + oy, 6 + ox, 6 + oy, '#b854ff', 2);
  c.line(22 + ox, 13 + oy, 25 + ox, 6 + oy, '#b854ff', 2);
  c.line(16 + ox, 10 + oy, 16 + ox, 4 + oy, '#d682ff', 2);
  c.set(16 + ox, 4 + oy, '#ffffff');
  // Glowing violet core & cyclops fissure eye
  c.rect(14 + ox, 15 + oy, 4, 3, '#c864ff');
  c.rect(15 + ox, 16 + oy, 2, 1, '#ffffff');
  c.rect(14 + ox, 12 + oy, 5, 1, '#ff66f0');
  // Stone fists
  const punch = pose === 'attack' && (frame === 3 || frame === 4) ? 4 : 0;
  c.ellipse(8 + ox, 19 + oy, 3.0, 3.0, '#3e3750');
  c.ellipse(24 + ox + punch, 19 + oy, 3.2, 3.2, '#4a435e');
  c.set(25 + ox + punch, 19 + oy, '#e29eff');
  c.addOutline();
  return c.toBuffer();
}

function drawLavaColossus(pose = 'idle', frame = 0) {
  // 40x40 * 4 = 160x160 Elite Boss scale!
  const c = new PixelCanvas(40, 4);
  const bob = pose === 'walk' ? [0, -1, 0, 1, 0, -1][frame % 6] : 0;
  const leg = pose === 'walk' ? [2, 1, 0, -2, -1, 0][frame % 6] : 0;
  const slam = pose === 'attack' ? [0, -2, -3, 4, 3, 0][frame % 6] : 0;
  const ox = pose === 'attack' && frame >= 3 ? 2 : 0;
  const oy = bob;

  // Massive obsidian pillars for legs
  c.rect(11 + ox + leg, 28, 6, 9, '#292230');
  c.rect(23 + ox - leg, 28, 6, 9, '#292230');
  c.rect(12 + ox + leg, 30, 2, 5, '#ff5919');
  c.rect(25 + ox - leg, 30, 2, 5, '#ff5919');
  // Towering basalt chest & huge shoulders
  c.ellipse(20 + ox, 20 + oy, 11.5, 9.5, '#2f2738');
  c.ellipse(20 + ox, 19 + oy, 9.5, 7.8, '#453a52');
  // Twin Star-Eclipse amethyst crystal spires on back/shoulders
  c.line(10 + ox, 13 + oy, 6 + ox, 3 + oy, '#b94dff', 3);
  c.line(29 + ox, 13 + oy, 33 + ox, 3 + oy, '#b94dff', 3);
  c.line(11 + ox, 10 + oy, 8 + ox, 4 + oy, '#f0c4ff', 1);
  c.line(29 + ox, 10 + oy, 32 + ox, 4 + oy, '#f0c4ff', 1);
  // Roaring molten lava core cracked open in chest!
  c.ellipse(20 + ox, 20 + oy, 5.2, 4.5, '#e83d0e');
  c.ellipse(20 + ox, 20 + oy, 3.4, 2.8, '#ffb020');
  c.ellipse(20 + ox, 20 + oy, 1.8, 1.5, '#fff5a6');
  // Horned obsidian head + burning orange-white eyes
  c.ellipse(20 + ox, 10 + oy, 5.0, 4.2, '#352c40');
  c.rect(17 + ox, 9 + oy, 2, 2, '#ffcf40');
  c.rect(22 + ox, 9 + oy, 2, 2, '#ffcf40');
  // Huge flaming magma gauntlets
  c.ellipse(8 + ox, 23 + oy + slam, 4.5, 4.5, '#3b3147');
  c.ellipse(8 + ox, 24 + oy + slam, 2.5, 2.5, '#ff681c');
  c.ellipse(32 + ox, 23 + oy + slam, 4.8, 4.8, '#3b3147');
  c.ellipse(32 + ox, 24 + oy + slam, 2.8, 2.8, '#ff7724');
  c.set(32 + ox, 24 + oy + slam, '#fff299');
  if (pose === 'attack' && (frame === 3 || frame === 4)) {
    // Magma ground-slam shockwave!
    c.rect(26, 33, 12, 3, '#ff621a');
    c.rect(28, 32, 8, 2, '#ffe066');
  }
  c.addOutline('#140d18');
  return c.toBuffer();
}

async function generateEnemy(stem, drawFn) {
  // 1. Idle PNG
  const idle = drawFn('idle', 0);
  await sharp(idle.buf, { raw: { width: idle.width, height: idle.height, channels: 4 } })
    .png()
    .toFile(path.join(SPRITE_DIR, `${stem}.png`));

  // 2. 6-frame _walk.png & _attack.png horizontal strips
  for (const mode of ['walk', 'attack']) {
    const frames = [];
    for (let f = 0; f < 6; f++) frames.push(drawFn(mode, f));
    const fw = frames[0].width;
    const fh = frames[0].height;
    const stripW = fw * 6;
    const strip = Buffer.alloc(stripW * fh * 4);
    for (let f = 0; f < 6; f++) {
      const fb = frames[f].buf;
      for (let y = 0; y < fh; y++) {
        for (let x = 0; x < fw; x++) {
          const si = (y * fw + x) * 4;
          const di = (y * stripW + (f * fw + x)) * 4;
          strip[di] = fb[si];
          strip[di + 1] = fb[si + 1];
          strip[di + 2] = fb[si + 2];
          strip[di + 3] = fb[si + 3];
        }
      }
    }
    await sharp(strip, { raw: { width: stripW, height: fh, channels: 4 } })
      .png()
      .toFile(path.join(SPRITE_DIR, `${stem}_${mode}.png`));
  }
  console.log(`Generated ${stem} (+ _walk, _attack) [${idle.width}x${idle.height}]`);
}

const ALL = [
  ['enemy_spy_assassin', drawSpyAssassin],
  ['enemy_spy_mage', drawSpyMage],
  ['enemy_crossbow', drawCrossbow],
  ['enemy_shield_guard', drawShieldGuard],
  ['enemy_mine_beetle', drawMineBeetle],
  ['enemy_lava_slime', drawLavaSlime],
  ['enemy_crystal_fiend', drawCrystalFiend],
  ['boss_lava_colossus', drawLavaColossus],
];

for (const [stem, fn] of ALL) {
  await generateEnemy(stem, fn);
}
console.log('All 8 Act I enemy/monster sprite sets (24 PNGs) generated successfully!');
