// The dial uses an orthographic projection. Each hoop is painted in two
// passes so its nearer half can pass in front of the suspended blade.
const TAU = Math.PI * 2;
type Brush = string | CanvasGradient;
type Point = readonly [number, number];
type Ctx = CanvasRenderingContext2D;

interface Orbit {
  radius: number;
  band: number;
  squash: number;
  roll: number;
  spin: number;
  divisions: number;
}

function polygon(ctx: Ctx, points: readonly Point[], fill: Brush, outline?: string): void {
  ctx.beginPath();
  ctx.moveTo(...points[0]);
  for (let i = 1; i < points.length; i++) ctx.lineTo(...points[i]);
  ctx.closePath();
  ctx.fillStyle = fill;
  ctx.fill();
  if (outline) {
    ctx.strokeStyle = outline;
    ctx.lineWidth = 0.9;
    ctx.stroke();
  }
}

function star(ctx: Ctx, x: number, y: number, size: number, opacity: number): void {
  ctx.save();
  ctx.translate(x, y);
  ctx.globalAlpha *= opacity;
  const flare = ctx.createRadialGradient(0, 0, 0, 0, 0, size * 1.65);
  flare.addColorStop(0, '#fff5cebb');
  flare.addColorStop(0.18, '#ffe6a373');
  flare.addColorStop(1, '#f5a24200');
  ctx.fillStyle = flare;
  ctx.fillRect(-size * 1.65, -size * 1.65, size * 3.3, size * 3.3);
  polygon(ctx, [[0, -size], [size * .13, -size * .13], [size * .64, 0],
    [size * .13, size * .13], [0, size], [-size * .13, size * .13],
    [-size * .64, 0], [-size * .13, -size * .13]], '#fff5d5');
  ctx.restore();
}

function brass(ctx: Ctx): CanvasGradient {
  const color = ctx.createLinearGradient(-130, -100, 124, 90);
  color.addColorStop(0, '#59402e');
  color.addColorStop(.18, '#e7c791');
  color.addColorStop(.27, '#fff0c2');
  color.addColorStop(.34, '#ae8752');
  color.addColorStop(.52, '#614635');
  color.addColorStop(.65, '#bd9457');
  color.addColorStop(.75, '#f5deae');
  color.addColorStop(1, '#74523b');
  return color;
}

function orbitHalf(ctx: Ctx, ring: Orbit, front: boolean, metal: Brush): void {
  ctx.save();
  ctx.rotate(ring.roll);
  ctx.scale(1, ring.squash);
  const start = front ? 0 : Math.PI;
  const end = start + Math.PI;
  const radius = ring.radius;
  const band = ring.band;
  ctx.globalAlpha = front ? 1 : .82;

  // Clip before rotating the engraved face so that the horizon stays put.
  const extent = radius + band + 12;
  ctx.beginPath();
  ctx.rect(-extent, front ? 0 : -extent, extent * 2, extent);
  ctx.clip();
  if (band > 5) {
    // Three staggered breaks let the separate sectors read as an old,
    // fractured dial. The cut mask moves with the engraved face.
    ctx.beginPath();
    ctx.rect(-extent, -extent, extent * 2, extent * 2);
    for (const offset of [.24, 2.7, 4.89]) {
      const angle = ring.spin + offset;
      const corners = [[-1, -.025], [1, -.005], [1, .022], [-1, .006]];
      corners.forEach(([edge, twist], index) => {
        const r = radius + edge * (band + 4);
        const x = r * Math.cos(angle + twist);
        const y = r * Math.sin(angle + twist);
        if (index === 0) ctx.moveTo(x, y);
        else ctx.lineTo(x, y);
      });
      ctx.closePath();
    }
    ctx.clip('evenodd');
  }
  const arc = (r: number, width: number, brush: Brush): void => {
    ctx.beginPath();
    ctx.arc(0, 0, r, start, end);
    ctx.strokeStyle = brush;
    ctx.lineWidth = width;
    ctx.stroke();
  };
  arc(radius, band + 2.8, '#221e20');
  arc(radius, band + 1.4, '#b49a70');
  arc(radius, band, metal);
  arc(radius - band * .39, 1.2, '#634d36');
  arc(radius + band * .35, .85, '#f9dfa9');

  ctx.rotate(ring.spin);
  for (let i = 0; i < ring.divisions; i++) {
    const angle = i * TAU / ring.divisions;
    if ((Math.sin(angle + ring.spin) >= 0) !== front) continue;
    const major = i % 6 === 0;
    ctx.save();
    ctx.rotate(angle);
    if (major && band > 5) {
      polygon(ctx, [[radius - band * .45, 0], [radius, -2], [radius + band * .45, 0], [radius, 2]], '#554436');
    } else {
      ctx.fillStyle = major ? '#554635' : '#6a5539';
      ctx.fillRect(radius - band * .25, 0, band * (major ? .6 : .35), major ? 1.25 : .75);
    }
    ctx.restore();
  }
  ctx.restore();
}

function drawSword(ctx: Ctx, metal: Brush, swing: number, flash: number): void {
  ctx.save();
  ctx.rotate(.245 + swing);
  ctx.lineJoin = 'round';

  const silver = ctx.createLinearGradient(-9, -110, 23, 96);
  silver.addColorStop(0, '#f1e4c8');
  silver.addColorStop(.19, '#d5e1e4');
  silver.addColorStop(.40, '#8fa8b6');
  silver.addColorStop(.59, '#eaf2ed');
  silver.addColorStop(.74, '#a7b8c0');
  silver.addColorStop(1, '#fbecce');
  const steel = ctx.createLinearGradient(8, -60, -16, 130);
  steel.addColorStop(0, '#74858e');
  steel.addColorStop(.31, '#526773');
  steel.addColorStop(.62, '#a9bac0');
  steel.addColorStop(.79, '#4a6376');
  steel.addColorStop(1, '#a2b8bf');

  // The sword's fuller, long ridge and two cutting edges keep separate values
  // even where the surrounding instrument passes over the blade.
  const silhouette: Point[] = [[-11,-66], [11,-66], [10,-44], [15,-34], [11,-20],
    [8,105], [0,154], [-7,108], [-10,-18], [-15,-34], [-10,-44]];
  polygon(ctx, silhouette, silver, '#292d30');
  polygon(ctx, [[0,-61], [9,-62], [8,-43], [13,-34], [8,-18], [6,105], [0,151]], steel);
  polygon(ctx, [[-14,-34], [-9,-18], [-6,104], [0,150], [-3,101], [-6,-20]], '#f1f2e4');
  polygon(ctx, [[0,-58], [2,-22], [1,95], [0,134], [-1,-20]], '#dbe4de');
  polygon(ctx, [[0,-47], [4,-33], [0,6], [-3,-33]], '#31444e');
  polygon(ctx, [[0,-40], [1,-32], [0,-15], [-1,-31]], '#f2d39b');

  // Obsidian-bound grip with a turned brass ferrule and pommel setting.
  polygon(ctx, [[-5,-119], [5,-119], [4,-108], [6,-70], [-6,-70], [-4,-108]], '#25272a', '#ccac72');
  ctx.strokeStyle = '#a5875b';
  ctx.lineWidth = 1.25;
  ctx.beginPath();
  for (let y = -111; y < -72; y += 5) {
    ctx.moveTo(-4.3, y + 3);
    ctx.lineTo(4.3, y - 1);
  }
  ctx.stroke();
  polygon(ctx, [[-7,-119], [0,-137], [7,-119], [4,-113], [-4,-113]], metal, '#49372b');
  polygon(ctx, [[0,-134], [3.8,-120], [0,-116], [-2,-121]], '#d4e6e6');
  polygon(ctx, [[-8,-75], [8,-75], [7,-69], [-7,-69]], metal, '#4e3a30');

  // Each quillon has a gold upper bevel and a shaded undercut.
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.scale(side, 1);
    polygon(ctx, [[1,-69], [15,-72], [29,-76], [46,-87], [39,-72], [23,-64],
      [12,-64], [4,-57]], metal, '#403127');
    polygon(ctx, [[8,-68], [26,-71], [44,-85], [38,-75], [24,-66], [9,-63]], '#725136');
    polygon(ctx, [[6,-70], [18,-72], [29,-77], [46,-87], [27,-72]], '#f4dfa9');
    ctx.restore();
  }
  polygon(ctx, [[0,-83], [7,-72], [16,-67], [8,-61], [0,-44], [-8,-61], [-16,-67], [-6,-72]], metal, '#54402e');
  polygon(ctx, [[0,-76], [6,-66], [0,-53], [-6,-65]], '#516978', '#f1d6a5');
  polygon(ctx, [[0,-75], [0,-63], [-5,-65]], '#e3fcf5');
  if (flash > 0) {
    ctx.save();
    ctx.beginPath();
    ctx.moveTo(...silhouette[0]);
    for (const pt of silhouette.slice(1)) ctx.lineTo(...pt);
    ctx.closePath();
    ctx.clip();
    const location = -75 + flash * 240;
    const sheen = ctx.createLinearGradient(0, location - 22, 0, location + 22);
    sheen.addColorStop(0, '#fff4d000');
    sheen.addColorStop(.5, '#fff9dfed');
    sheen.addColorStop(1, '#fff4d000');
    ctx.fillStyle = sheen;
    ctx.fillRect(-18, location - 22, 36, 44);
    ctx.restore();
  }
  star(ctx, -1, -66, 5 + flash * 9, .75);
  ctx.restore();
}

export class TitleAstrolabe {
  private readonly context: Ctx | null;

  constructor(private readonly canvas: HTMLCanvasElement) {
    this.context = canvas.getContext('2d');
  }

  draw(timeSeconds: number, rotationOffset: number, pulse: number, reducedMotion: boolean): void {
    const ctx = this.context;
    if (!ctx) return;
    const pixelRatio = Math.min(2, window.devicePixelRatio || 1);
    const w = Math.round(this.canvas.clientWidth * pixelRatio);
    const h = Math.round(this.canvas.clientHeight * pixelRatio);
    if (w < 1 || h < 1) return;
    if (this.canvas.width !== w) this.canvas.width = w;
    if (this.canvas.height !== h) this.canvas.height = h;
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.clearRect(0, 0, w, h);
    const scale = Math.min(w, h) / 360;
    ctx.setTransform(scale, 0, 0, scale, w / 2, h / 2);
    const time = reducedMotion ? 0 : timeSeconds;
    const explosion = Math.sin(pulse * Math.PI);
    const displacement = reducedMotion ? 0 : explosion;
    const turn = rotationOffset + displacement * .48;
    const metal = brass(ctx);

    const aura = ctx.createRadialGradient(-6, -10, 4, 0, 0, 158);
    aura.addColorStop(0, '#ffda8235');
    aura.addColorStop(.48, '#cca4641c');
    aura.addColorStop(1, '#d7b37300');
    ctx.fillStyle = aura;
    ctx.fillRect(-160, -160, 320, 320);

    const rings: Orbit[] = [
      { radius: 144 + displacement * 5, band: 7, squash: .88 + .06 * Math.sin(turn + time * .13),
        roll: -.32 + .18 * Math.sin(turn + time * .06), spin: turn + time * .08, divisions: 96 },
      { radius: 125 + displacement * 7, band: 5, squash: .32 + .12 * Math.sin(turn + time * .14),
        roll: -.56 + .32 * Math.sin(turn + time * .11), spin: time * -.09 - turn, divisions: 54 },
      { radius: 110 + displacement * 4, band: 3, squash: .50 + .15 * Math.sin(time * .10 + turn),
        roll: .9 + .34 * Math.sin(time * .07 + turn * .7), spin: turn * .8 + time * .12, divisions: 42 },
    ];
    for (const ring of rings) orbitHalf(ctx, ring, false, metal);
    drawSword(ctx, metal, Math.sin(time * .16 + turn) * .025, pulse);
    for (const ring of rings.slice().reverse()) orbitHalf(ctx, ring, true, metal);

    // Detached fragments follow fixed orbits so a second activation starts
    // from the same resting positions, with no particle simulation to reset.
    for (let i = 0; i < 8; i++) {
      const theta = i * TAU / 8 + .19 + turn * .25 + Math.sin(time * .23 + i) * .024;
      const reach = 147 + 7 * Math.sin(i * 1.8) + displacement * (13 + i % 3 * 5);
      ctx.save();
      ctx.translate(Math.cos(theta) * reach, Math.sin(theta) * reach * .91);
      ctx.rotate(theta + .28 + displacement * (i % 2 ? .7 : -.7));
      const length = i % 3 === 0 ? 10 : 6;
      polygon(ctx, [[-length,0], [1,-3.4], [length,0], [1,2.7]], metal, '#68523d');
      polygon(ctx, [[-length,0], [1,-3.4], [3,-.6]], '#fbe3ae');
      ctx.restore();
    }
    const glowAngle = 3.92 + .2 * Math.sin(time * .19 + turn);
    const glow = rings[0];
    const gx = Math.cos(glowAngle) * glow.radius;
    const gy = Math.sin(glowAngle) * glow.radius * glow.squash;
    ctx.save();
    ctx.rotate(glow.roll);
    star(ctx, gx, gy, 6 + 3 * Math.sin(time * .8) + 7 * explosion, .85);
    ctx.restore();
    if (displacement > .01) {
      star(ctx, 0, 2, 20 * displacement, displacement * .85);
      ctx.beginPath();
      ctx.arc(0, 0, 42 + pulse * 122, 0, TAU);
      ctx.lineWidth = .85;
      ctx.strokeStyle = `rgba(255,225,166,${displacement * .48})`;
      ctx.stroke();
    }
  }
}
