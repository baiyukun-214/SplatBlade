import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import { BRIDGE_X, FORD_X, RIVER_HALF_WIDTH, RIVER_Z, riverCenterZ } from './BorderCrossing';
import { EnvironmentAssets, type EnvPlacement } from './EnvAssetKit';

/** Soften photo ground maps into a painted HD-2.5D look (desaturate + posterize + warm wash). */
function stylizeGroundMap(source: THREE.Texture, strength = 0.55): THREE.CanvasTexture {
  const image = source.image as HTMLImageElement | ImageBitmap | HTMLCanvasElement | undefined;
  const width = Math.min(1024, (image as { width?: number })?.width || 512);
  const height = Math.min(1024, (image as { height?: number })?.height || 512);
  const canvas = document.createElement('canvas');
  canvas.width = width;
  canvas.height = height;
  const ctx = canvas.getContext('2d')!;
  if (image) ctx.drawImage(image as CanvasImageSource, 0, 0, width, height);
  else {
    ctx.fillStyle = '#8a7a58';
    ctx.fillRect(0, 0, width, height);
  }
  const data = ctx.getImageData(0, 0, width, height);
  const px = data.data;
  for (let i = 0; i < px.length; i += 4) {
    const r = px[i], g = px[i + 1], b = px[i + 2];
    const luma = 0.299 * r + 0.587 * g + 0.114 * b;
    // Desaturate toward warm earth tones, then mild posterization for painted feel.
    let nr = luma * 0.42 + r * (1 - strength) + 18 * strength;
    let ng = luma * 0.38 + g * (1 - strength) + 14 * strength;
    let nb = luma * 0.28 + b * (1 - strength) + 8 * strength;
    const steps = 18;
    nr = Math.round(nr / 255 * steps) / steps * 255;
    ng = Math.round(ng / 255 * steps) / steps * 255;
    nb = Math.round(nb / 255 * steps) / steps * 255;
    px[i] = Math.min(255, nr);
    px[i + 1] = Math.min(255, ng);
    px[i + 2] = Math.min(255, nb);
  }
  ctx.putImageData(data, 0, 0);
  // Soft paint overlay so tile seams read less photographic.
  ctx.globalCompositeOperation = 'soft-light';
  ctx.fillStyle = 'rgba(214, 188, 142, 0.28)';
  ctx.fillRect(0, 0, width, height);
  ctx.globalCompositeOperation = 'source-over';
  const map = new THREE.CanvasTexture(canvas);
  map.colorSpace = THREE.SRGBColorSpace;
  map.wrapS = map.wrapT = THREE.RepeatWrapping;
  map.anisotropy = 8;
  map.needsUpdate = true;
  return map;
}

function makeCanvasTentMaterials(): { canvas: THREE.MeshStandardMaterial; pole: THREE.MeshStandardMaterial } {
  const canvasTex = (() => {
    const c = document.createElement('canvas');
    c.width = c.height = 256;
    const ctx = c.getContext('2d')!;
    const grad = ctx.createLinearGradient(0, 0, 0, 256);
    grad.addColorStop(0, '#e8d2b0');
    grad.addColorStop(0.55, '#c9a57a');
    grad.addColorStop(1, '#8f6a45');
    ctx.fillStyle = grad;
    ctx.fillRect(0, 0, 256, 256);
    ctx.strokeStyle = 'rgba(70, 42, 22, 0.35)';
    ctx.lineWidth = 6;
    for (let x = 18; x < 256; x += 36) {
      ctx.beginPath();
      ctx.moveTo(x, 0);
      ctx.lineTo(x - 10, 256);
      ctx.stroke();
    }
    const tex = new THREE.CanvasTexture(c);
    tex.colorSpace = THREE.SRGBColorSpace;
    tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
    return tex;
  })();
  return {
    canvas: new THREE.MeshStandardMaterial({
      map: canvasTex,
      color: 0xd8c09a,
      roughness: 0.88,
      metalness: 0.04,
      side: THREE.DoubleSide,
    }),
    pole: new THREE.MeshStandardMaterial({ color: 0x5a3a24, roughness: 0.82, metalness: 0.08 }),
  };
}

/** Build a stylized canvas tent (MeshStandard), not a stretched Wesnoth sprite. */
function buildCanvasTent(width: number, depth: number, height: number, mats: ReturnType<typeof makeCanvasTentMaterials>): THREE.Group {
  const tent = new THREE.Group();
  tent.name = 'Camp tent';
  // Four-sided pyramidal canopy reads cleanly in HD-2.5D isometric views.
  const canopy = new THREE.Mesh(new THREE.ConeGeometry(width * 0.58, height, 4), mats.canvas);
  canopy.rotation.y = Math.PI / 4;
  canopy.position.y = height * 0.5;
  canopy.castShadow = true;
  canopy.receiveShadow = true;
  tent.add(canopy);
  // Short skirt walls so the tent has mass near the ground.
  const skirt = new THREE.Mesh(
    new THREE.CylinderGeometry(width * 0.5, width * 0.56, height * 0.28, 4, 1, true),
    mats.canvas,
  );
  skirt.rotation.y = Math.PI / 4;
  skirt.position.y = height * 0.12;
  skirt.castShadow = true;
  tent.add(skirt);
  const pole = new THREE.Mesh(new THREE.CylinderGeometry(0.045, 0.055, height * 1.05, 6), mats.pole);
  pole.position.y = height * 0.52;
  tent.add(pole);
  // Open doorway flap + groundsheet so the silhouette feels authored.
  const flap = new THREE.Mesh(new THREE.PlaneGeometry(width * 0.42, height * 0.55), mats.canvas);
  flap.position.set(0, height * 0.28, width * 0.42);
  flap.castShadow = true;
  tent.add(flap);
  const sheet = new THREE.Mesh(new THREE.CircleGeometry(width * 0.48, 10), mats.canvas);
  sheet.rotation.x = -Math.PI / 2;
  sheet.position.y = 0.02;
  sheet.receiveShadow = true;
  tent.add(sheet);
  for (const [x, z] of [[-width * 0.45, -depth * 0.2], [width * 0.45, -depth * 0.2], [-width * 0.4, depth * 0.25], [width * 0.4, depth * 0.25]]) {
    const peg = new THREE.Mesh(new THREE.CylinderGeometry(0.03, 0.04, 0.28, 5), mats.pole);
    peg.position.set(x, 0.12, z);
    tent.add(peg);
  }
  return tent;
}

/**
 * Border woodland crossing used by the prologue interlude and its tactical board.
 * HD-2.5D art pass: Quaternius EnvAssetKit props + lit MeshStandard ground (no stretched Wesnoth sprites).
 */
export class BorderBridgeSet {
  readonly group = new THREE.Group();
  private readonly assets = new EnvironmentAssets();
  private readonly textures: THREE.Texture[] = [];
  private readonly surfaces: THREE.Material[] = [];
  private readonly geometry: THREE.BufferGeometry[] = [];
  private readonly flow = { value: 0 };
  private disposed = false;

  constructor() {
    this.group.name = 'Border woodland crossing';
    this.group.visible = false;

    const loader = new THREE.TextureLoader();
    let groundPainted = false;
    const meadowUniform: { value: THREE.Texture } = { value: null as unknown as THREE.Texture };
    const soilHolder: { soil?: THREE.MeshStandardMaterial } = {};

    const finishGroundPaint = () => {
      if (this.disposed || groundPainted) return;
      const earthSrc = soilHolder.soil?.map;
      const meadowSrc = meadowUniform.value;
      if (!earthSrc?.image || !meadowSrc?.image || !soilHolder.soil) return;
      groundPainted = true;
      const paintedEarth = stylizeGroundMap(earthSrc, 0.7);
      paintedEarth.repeat.set(1, 1); // world-xz sampling in shader; UV repeat unused
      const paintedMeadow = stylizeGroundMap(meadowSrc, 0.62);
      paintedMeadow.repeat.set(1, 1);
      this.textures.push(paintedEarth, paintedMeadow);
      soilHolder.soil.map = paintedEarth;
      meadowUniform.value = paintedMeadow;
      soilHolder.soil.needsUpdate = true;
    };

    const loadBridge = (name: string, onReady?: (map: THREE.Texture) => void) => {
      const map = loader.load('/art/bridge/' + name + '.webp', (ready) => onReady?.(ready));
      map.colorSpace = THREE.SRGBColorSpace;
      this.textures.push(map);
      return map;
    };

    // ---- Lit, stylized banks (photo maps softened for HD-2.5D) ----
    const earthRaw = loadBridge('woodland', () => finishGroundPaint());
    earthRaw.wrapS = earthRaw.wrapT = THREE.RepeatWrapping;
    earthRaw.anisotropy = 8;
    const meadowRaw = loadBridge('meadow', (map) => {
      meadowUniform.value = map;
      finishGroundPaint();
    });
    meadowRaw.wrapS = meadowRaw.wrapT = THREE.RepeatWrapping;
    meadowRaw.anisotropy = 8;
    meadowUniform.value = meadowRaw;

    const banks = new THREE.PlaneGeometry(70, 70, 220, 220).rotateX(-Math.PI / 2);
    const positions = banks.getAttribute('position');
    const colors: number[] = [];
    const grassCover: number[] = [];
    const pathMask: number[] = [];
    const wetMask: number[] = [];
    const nearWater = new THREE.Color(0x667876);
    const dry = new THREE.Color(0xd8ccb0);
    const morningShade = new THREE.Color(0x8296a6);
    const shade = new THREE.Color();
    for (let i = 0; i < positions.count; i++) {
      const x = positions.getX(i);
      const z = positions.getZ(i);
      const fromRiver = z - riverCenterZ(x);
      const distWater = Math.abs(fromRiver);
      // Small gravel spits scallop the shoreline between the two established crossings.
      const shoreNoise = .25 * Math.sin(x * .87) + .12 * Math.sin(x * 2.12 + Math.sign(fromRiver));
      const awayFromCrossing = THREE.MathUtils.smoothstep(Math.min(Math.abs(x - BRIDGE_X), Math.abs(x - FORD_X)), .9, 2.2);
      const shoreDist = distWater + shoreNoise * awayFromCrossing;
      const shore = THREE.MathUtils.smoothstep(shoreDist, RIVER_HALF_WIDTH - .38, RIVER_HALF_WIDTH + .29);
      const wet = 1 - THREE.MathUtils.smoothstep(distWater, 0.55, 1.45);
      // Worn tracks leading to the wooden bridge and stepping-stone ford.
      const bridgeTrack = Math.abs(x - BRIDGE_X - Math.max(fromRiver - 1.4, 0) * .39 - .19 * Math.sin(z));
      const fordTrack = Math.abs(x - FORD_X - Math.sin(fromRiver * .55) * .34);
      const track = Math.min(bridgeTrack, fordTrack * 1.65 + Math.max(0, distWater - 4.6) * .65);
      const path = (1 - THREE.MathUtils.smoothstep(track, 0.55, 1.55)) * THREE.MathUtils.smoothstep(distWater, 1.05, 1.7);
      const cover = THREE.MathUtils.smoothstep(track + .28 * Math.sin(x * 2.1 + z * 1.3), .60, 1.85);
      grassCover.push(shore * cover * (1 - path * 0.85));
      pathMask.push(path);
      wetMask.push(wet * shore);
      const micro = 0.018 * Math.sin(x * 3.1 + z * 2.4) + 0.012 * Math.cos(x * 1.3 - z * 2.7);
      positions.setY(i, -.61 + shore * .56 + micro - wet * 0.04 - path * 0.03);
      shade.copy(nearWater).lerp(dry, shore);
      const sun = x * .76 + z * .48 + Math.sin(z * .7) * .45;
      const shadow = THREE.MathUtils.smoothstep(Math.sin(sun * .55) + .42 * Math.sin(sun * 1.1 + z * .13), -.3, 1);
      shade.lerp(morningShade, .08 + .35 * shadow + .12 * THREE.MathUtils.smoothstep(-z, 3, 9));
      shade.offsetHSL(0, -0.04 * path, -0.05 * wet + 0.03 * path);
      colors.push(shade.r, shade.g, shade.b);
    }
    banks.setAttribute('color', new THREE.Float32BufferAttribute(colors, 3));
    banks.setAttribute('grassCover', new THREE.Float32BufferAttribute(grassCover, 1));
    banks.setAttribute('pathMask', new THREE.Float32BufferAttribute(pathMask, 1));
    banks.setAttribute('wetMask', new THREE.Float32BufferAttribute(wetMask, 1));
    banks.computeVertexNormals();
    const soil = new THREE.MeshStandardMaterial({
      map: earthRaw,
      vertexColors: true,
      roughness: 0.94,
      metalness: 0.02,
      fog: true,
    });
    soilHolder.soil = soil;
    soil.onBeforeCompile = (shader) => {
      shader.uniforms.meadowMap = meadowUniform;
      shader.vertexShader =
        'attribute float grassCover; attribute float pathMask; attribute float wetMask;\n' +
        'varying float meadowWeight; varying float pathWeight; varying float wetWeight; varying vec2 vWorldXZ;\n' +
        shader.vertexShader.replace(
          '#include <begin_vertex>',
          '#include <begin_vertex>\n meadowWeight = grassCover; pathWeight = pathMask; wetWeight = wetMask; vWorldXZ = (modelMatrix * vec4(position, 1.0)).xz;',
        );
      shader.fragmentShader =
        'uniform sampler2D meadowMap; varying float meadowWeight; varying float pathWeight; varying float wetWeight; varying vec2 vWorldXZ;\n' +
        shader.fragmentShader.replace(
          '#include <map_fragment>',
          `float n = fract(sin(dot(vWorldXZ, vec2(12.9898, 78.233))) * 43758.5453);
           float n2 = fract(sin(dot(vWorldXZ.yx, vec2(39.346, 11.135))) * 24634.6345);
           // Multi-scale world sampling kills stamped UV tiling.
           vec3 dirtA = texture2D(map, vWorldXZ * 0.038).rgb;
           vec3 dirtB = texture2D(map, vWorldXZ.yx * 0.021 + 0.41).rgb;
           vec3 dirtC = texture2D(map, vWorldXZ * 0.011 + vec2(n2 * 0.02)).rgb;
           vec3 grass = texture2D(meadowMap, vWorldXZ * 0.033 + 0.17).rgb;
           vec3 grassB = texture2D(meadowMap, vWorldXZ.yx * 0.019).rgb;
           vec3 soilCol = mix(dirtA, dirtB, 0.35 + 0.3 * n);
           soilCol = mix(soilCol, dirtC, 0.22);
           vec3 meadowCol = mix(grass, grassB, 0.4 + 0.25 * n2);
           soilCol = mix(soilCol, meadowCol, clamp(meadowWeight * (0.62 + 0.2 * n), 0.0, 1.0));
           // Wet river margin
           soilCol = mix(soilCol, soilCol * vec3(0.42, 0.5, 0.48) + vec3(0.02, 0.03, 0.035), clamp(wetWeight, 0.0, 1.0));
           // Worn path
           soilCol = mix(soilCol, soilCol * vec3(1.12, 1.05, 0.9) + vec3(0.05, 0.035, 0.015), clamp(pathWeight, 0.0, 1.0));
           // Large-scale value break so the plane doesn't read as one stamp
           soilCol *= 0.9 + 0.14 * n + 0.08 * sin(vWorldXZ.x * 0.17 + vWorldXZ.y * 0.11);
           diffuseColor.rgb *= soilCol;`,
        );
    };

    // Textures may resolve from cache before soil exists; retry once materials are ready.
    finishGroundPaint();

    const ground = new THREE.Mesh(banks, soil);
    ground.receiveShadow = true;
    ground.name = 'Border banks';
    this.group.add(ground);
    // ---- River aligned with BorderCrossing.ts ----
    const waterWidth = 2 * (RIVER_HALF_WIDTH + .55);
    const waterGeo = new THREE.PlaneGeometry(70, waterWidth, 150, 1).rotateX(-Math.PI / 2);
    const waterPositions = waterGeo.getAttribute('position');
    for (let i = 0; i < waterPositions.count; i++) {
      waterPositions.setZ(i, waterPositions.getZ(i) + riverCenterZ(waterPositions.getX(i)));
    }
    const valleyMap = loadBridge('valley');
    const water = new THREE.ShaderMaterial({
      uniforms: {
        t: this.flow, bed: { value: earthRaw }, bank: { value: valleyMap },
        fordX: { value: FORD_X }, bridgeX: { value: BRIDGE_X },
      },
      vertexShader: `
        varying vec2 p;
        varying float across;
        void main(){
          p = position.xz;
          across = uv.y * 2. - 1.;
          gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.);
        }`,
      fragmentShader: `
        varying vec2 p;
        varying float across;
        uniform float t, fordX, bridgeX;
        uniform sampler2D bed, bank;
        void main(){
          vec2 drift = vec2(sin(p.x*.93+p.y*1.7-t*.55), cos(p.x*1.37-p.y*1.8-t*.8));
          float ford = 1. - smoothstep(.55, 1.28, abs(p.x-fordX + drift.y*.11));
          float edge = smoothstep(.38, .78, abs(across));
          vec3 gravel = texture2D(bed,p*.36+drift*.012).rgb;
          vec3 reflection = texture2D(bank,vec2(fract(p.x*.023+.38+drift.x*.009),.46+drift.y*.065)).rgb;
          vec3 deep = vec3(.022,.094,.105) + reflection*.13;
          vec3 shallows = vec3(.087,.165,.145) + gravel*vec3(.38,.37,.30);
          vec3 c = mix(deep, shallows, max(ford*.92, edge*.72));
          float ripple = sin(p.y*21. + p.x*2.2 + drift.x*2.6 + t*1.65);
          float broken = smoothstep(.13,.34,gravel.g);
          c += vec3(.100,.145,.125) * smoothstep(.84,1.,ripple) * (.16 + broken*.7) * (.40 + ford*.55 + edge*.20);
          // Broken crests travel around the two submerged timber piers.
          vec2 wake = vec2((abs(p.x - bridgeX) - .76) * .82, p.y - 1.9);
          float wakeRadius = length(wake);
          float crest = smoothstep(.74,.97,cos(wakeRadius * 27. - t * 2.6));
          c += vec3(.13,.18,.16) * crest * (1. - smoothstep(.22,.94,wakeRadius)) * smoothstep(.40,.67,abs(p.x - bridgeX));
          gl_FragColor = vec4(c,1.);
        }`,
    });
    const river = new THREE.Mesh(waterGeo, water);
    river.position.y = -0.23;
    river.name = 'Border stream';
    this.group.add(river);
    this.makeFord(earthRaw);
    this.makeGateRuins(earthRaw);
    this.makeShingle();

    // Sky cylinder stays unlit (backdrop); desaturated tint matches HD look.
    const panorama = valleyMap;
    panorama.wrapS = THREE.MirroredRepeatWrapping;
    panorama.repeat.x = 6;
    const backdrop = new THREE.CylinderGeometry(37, 37, 29, 96, 1, true);
    const paint = new THREE.MeshBasicMaterial({
      map: panorama,
      side: THREE.BackSide,
      color: 0xb8b4c4,
      fog: false,
    });
    const hills = new THREE.Mesh(backdrop, paint);
    hills.position.y = 9.5;
    hills.name = 'Valley panorama';
    this.group.add(hills);

    // Morning-mist cinematic key: cool fill, low warm sun, soft rim.
    const hemi = new THREE.HemisphereLight(0xb9cbe0, 0x3a3348, 0.72);
    const key = new THREE.DirectionalLight(0xffd2a8, 1.35);
    key.position.set(10, 14, 16);
    key.castShadow = false;
    const rim = new THREE.DirectionalLight(0x9eb6ff, 0.45);
    rim.position.set(-14, 10, -8);
    this.group.add(hemi, key, rim);
    // Soft ground mist cards toward camera approaches.
    const mistMat = new THREE.MeshBasicMaterial({
      color: 0xc9d6e8, transparent: true, opacity: 0.14, depthWrite: false, fog: true,
    });
    this.surfaces.push(mistMat);
    for (const [x, z, w, d] of [[-2, 8, 18, 6], [4, 5, 12, 5], [-6, -7, 14, 5]] as const) {
      const mistGeo = new THREE.PlaneGeometry(w, d);
      this.geometry.push(mistGeo);
      const mist = new THREE.Mesh(mistGeo, mistMat);
      mist.rotation.x = -Math.PI / 2;
      mist.position.set(x, 0.35, z);
      this.group.add(mist);
    }

    // ---- Stylized camp tents (no Wesnoth sprites) ----
    const tentMats = makeCanvasTentMaterials();
    this.textures.push(tentMats.canvas.map as THREE.Texture);
    this.surfaces.push(tentMats.canvas, tentMats.pole);
    const tentA = buildCanvasTent(3.1, 2.6, 2.05, tentMats);
    tentA.position.set(4.7, -0.05, -5.0);
    tentA.rotation.y = 0.35;
    const tentB = buildCanvasTent(2.4, 2.1, 1.7, tentMats);
    tentB.position.set(7.3, -0.05, -6.5);
    tentB.rotation.y = -0.55;
    this.group.add(tentA, tentB);

    this.geometry.push(banks, waterGeo, backdrop);
    this.surfaces.push(soil, water, paint);

    // ---- Quaternius EnvAssetKit dressing (trees, rocks, shrubs, campfire) ----
    void this.dressWoodland();
  }

  private async dressWoodland(): Promise<void> {
    if (this.disposed) return;
    const placements: EnvPlacement[] = [];

    // Landmark oaks framing the ford
    placements.push(
      { asset: 'oak-canopy', x: -9.2, z: -3.7, targetHeight: 5.6, yaw: 0.4, tint: 0xc5d4b8 },
      { asset: 'oak-spread', x: 9.8, z: -0.8, targetHeight: 5.9, yaw: -0.55, tint: 0xd0dbc0 },
      { asset: 'twisted-oak', x: -11.5, z: 4.2, targetHeight: 5.1, yaw: 1.1, tint: 0xb9c8a8 },
      { asset: 'pine-highland', x: 12.4, z: 5.6, targetHeight: 6.2, yaw: -0.3, tint: 0xb8cbb0 },
    );

    // Ring of woodland around the playable ford (skip stream & near bridge)
    const treeAssets = ['oak-canopy', 'oak-spread', 'pine-slender', 'pine-highland', 'twisted-oak', 'tree-crooked'] as const;
    for (let i = 0; i < 36; i++) {
      const angle = i * 2.399963;
      const radius = 13.5 + (i * 7 % 14);
      const x = Math.cos(angle) * radius;
      const z = Math.sin(angle) * radius;
      if (Math.abs(z - riverCenterZ(x)) < 2.15) continue;
      if (z > 10 && Math.abs(x) < 12) continue;
      const height = 4.6 + (i * 11 % 7) * 0.42;
      placements.push({
        asset: treeAssets[i % treeAssets.length],
        x,
        z,
        yaw: (i * 1.7) % (Math.PI * 2),
        targetHeight: height,
        tint: i % 3 === 0 ? 0xd5e0c4 : i % 3 === 1 ? 0xc2d0b4 : 0xb8c8a6,
        castShadow: radius < 18,
      });
    }

    // Campfire + crates beside the tents
    placements.push(
      { asset: 'village-bonfire', x: 3.0, z: -4.45, targetHeight: 1.05 },
      { asset: 'village-bonfire', x: -4.65, z: 3.7, targetHeight: 0.95 },
      { asset: 'village-crate', x: 5.6, z: -4.2, yaw: 0.4, targetHeight: 0.55 },
      { asset: 'village-crate', x: 6.1, z: -4.55, yaw: -0.7, targetHeight: 0.48 },
      { asset: 'village-barrel', x: 4.1, z: -5.8, yaw: 0.2, targetHeight: 0.72 },
      { asset: 'village-bench', x: 2.2, z: -5.3, yaw: 1.1, targetHeight: 0.55 },
      { asset: 'village-stall-cloth', x: 8.4, z: -7.2, yaw: -0.4, targetHeight: 2.35 },
    );

    // Waterline shrubs, ferns and stones (replaces stretched flower/stone sprites)
    for (let i = 0; i < 48; i++) {
      const x = ((i * 17) % 89) * 0.42 - 18;
      if (Math.abs(x - BRIDGE_X) < 1.2 || Math.abs(x - FORD_X) < 1.0) continue;
      const distance = 1.22 + ((i * 7) % 13) * 0.11;
      const z = riverCenterZ(x) + (i % 2 ? distance : -distance);
      const y = distance > 1.6 ? -0.02 : -0.1;
      if (i % 3 === 0) {
        placements.push({
          asset: i % 6 === 0 ? 'boulder-moss' : 'boulder-slab',
          x,
          y,
          z,
          yaw: Math.sin(i) * 1.7,
          targetHeight: 0.55 + (i % 5) * 0.12,
          castShadow: false,
        });
      } else {
        placements.push({
          asset: i % 2 === 0 ? 'shrub-flowers' : 'fern-verge',
          x,
          y,
          z,
          yaw: (i * 0.9) % (Math.PI * 2),
          targetHeight: 0.55 + (i % 4) * 0.12,
          tint: i % 4 === 0 ? 0xe8f0d4 : undefined,
          castShadow: false,
        });
      }
    }

    // A few larger boulders near the road approaches
    placements.push(
      { asset: 'rock-large', x: -6.8, z: 6.4, yaw: 0.6, targetHeight: 1.65, castShadow: true },
      { asset: 'boulder-moss', x: 6.2, z: 5.8, yaw: -0.9, targetHeight: 1.35, castShadow: true },
      { asset: 'shrub-verge', x: -3.2, z: -6.8, yaw: 0.3, targetHeight: 0.85, castShadow: false },
      { asset: 'shrub-verge', x: 2.8, z: 7.2, yaw: -0.5, targetHeight: 0.9, castShadow: false },
    );

    // Foreground dressing for establishing camera (south / +Z approaches) — kills empty dirt.
    const nearDress: EnvPlacement[] = [
      { asset: 'fern-verge', x: -1.8, z: 5.4, targetHeight: 0.7, yaw: 0.4, castShadow: false },
      { asset: 'shrub-flowers', x: 1.6, z: 5.1, targetHeight: 0.75, yaw: -0.6, castShadow: false },
      { asset: 'boulder-slab', x: -3.4, z: 4.6, y: -0.05, targetHeight: 0.85, yaw: 1.1, castShadow: true },
      { asset: 'boulder-moss', x: 3.1, z: 4.2, y: -0.05, targetHeight: 0.7, yaw: -0.8, castShadow: true },
      { asset: 'shrub-verge', x: -5.2, z: 3.6, targetHeight: 0.95, yaw: 0.2, castShadow: false },
      { asset: 'fern-verge', x: 4.8, z: 3.3, targetHeight: 0.8, yaw: -1.2, castShadow: false },
      { asset: 'oak-spread', x: -7.5, z: 7.8, targetHeight: 4.8, yaw: 0.7, tint: 0xc8d6b8, castShadow: true },
      { asset: 'pine-slender', x: 7.2, z: 8.1, targetHeight: 5.4, yaw: -0.4, tint: 0xb5c8b0, castShadow: true },
      { asset: 'shrub-flowers', x: -0.6, z: 6.6, targetHeight: 0.65, yaw: 0.9, castShadow: false },
      { asset: 'fern-verge', x: 0.9, z: 6.3, targetHeight: 0.7, yaw: -0.3, castShadow: false },
      { asset: 'rock-large', x: -4.6, z: 8.4, targetHeight: 1.4, yaw: 0.5, castShadow: true },
      { asset: 'boulder-slab', x: 5.0, z: 7.6, targetHeight: 1.15, yaw: -1.0, castShadow: true },
    ];
    placements.push(...nearDress);

    await this.assets.populate(this.group, placements);
    if (this.disposed) return;

    // Soft contact patches so props feel planted into the dirt.
    const patchGeo = new THREE.CircleGeometry(1, 14);
    patchGeo.rotateX(-Math.PI / 2);
    this.geometry.push(patchGeo);
    const patchMat = new THREE.MeshBasicMaterial({
      color: 0x1a1814, transparent: true, opacity: 0.22, depthWrite: false,
    });
    this.surfaces.push(patchMat);
    for (const place of [...nearDress, ...placements.filter((p) => p.asset.startsWith('village') || p.asset.includes('boulder') || p.asset.includes('rock'))].slice(0, 28)) {
      const patch = new THREE.Mesh(patchGeo, patchMat);
      const s = (place.targetHeight ?? 1) * 0.38;
      patch.scale.setScalar(Math.min(1.8, Math.max(0.45, s)));
      patch.position.set(place.x, 0.04, place.z);
      this.group.add(patch);
    }
  }

  private makeGateRuins(rockMap: THREE.Texture): void {
    const masonry = new RoundedBoxGeometry(1, 1, 1, 1, .065);
    const normals = masonry.getAttribute('normal');
    const tones: number[] = [];
    for (let i = 0; i < normals.count; i++) {
      const light = .56 + .30 * normals.getY(i) - .17 * normals.getX(i) + .06 * normals.getZ(i);
      tones.push(light, light, light);
    }
    masonry.setAttribute('color', new THREE.Float32BufferAttribute(tones, 3));
    const material = new THREE.MeshBasicMaterial({ vertexColors: true });
    material.onBeforeCompile = shader => {
      shader.uniforms.rockMap = { value: rockMap };
      shader.vertexShader = 'varying vec3 blockPos;\n' + shader.vertexShader.replace('#include <begin_vertex>', '#include <begin_vertex>\nblockPos = (instanceMatrix * vec4(position, 1.)).xyz;');
      shader.fragmentShader = 'uniform sampler2D rockMap; varying vec3 blockPos;\n' + shader.fragmentShader.replace('#include <color_fragment>', `#include <color_fragment>
        float grain = texture2D(rockMap, blockPos.xy * .037 + blockPos.zy * .068).g;
        diffuseColor.rgb *= .74 + min(.60, grain * 1.7);
        float moss = (1. - smoothstep(.08, .88, blockPos.y)) * smoothstep(.12, .26, grain);
        diffuseColor.rgb *= mix(vec3(1.), vec3(.65,.89,.59), moss);`);
    };
    const blocks = new THREE.InstancedMesh(masonry, material, 64);
    const pose = new THREE.Object3D(), tint = new THREE.Color();
    let count = 0;
    const stone = (x: number, y: number, z: number, w: number, h: number, d: number, yaw = 0, tilt = 0) => {
      pose.position.set(x, y + h / 2, z);
      pose.scale.set(w, h, d);
      pose.rotation.set(0, yaw, tilt);
      pose.updateMatrix();
      blocks.setMatrixAt(count, pose.matrix);
      const value = .72 + (count % 5) * .055;
      blocks.setColorAt(count++, tint.setRGB(value * .24, value * .28, value * .26));
    };
    // Fragments of the old border gate stand beyond the playable north bank.
    for (const side of [-1, 1]) {
      const x = side * 3.85, z = -11.3 + (side === -1 ? .2 : -.35);
      stone(x, -.07, z, 1.58, .30, 1.33);
      stone(x, .23, z, 1.24, .19, 1.09);
      const courses = side < 0 ? 5 : 3;
      for (let i = 0; i < courses; i++) {
        const seam = i % 2 ? .16 : -.09;
        stone(x - .31 + seam / 2, .42 + i * .36, z, .57 + seam, .33, .97, .012 * Math.sin(i));
        stone(x + .30 + seam / 2, .42 + i * .36, z, .55 - seam, .335, 1.0, -.018 * Math.cos(i));
      }
      stone(x - side * .12, .42 + courses * .36, z, 1.12, .20, 1.17, side * .08);
      if (side === -1) {
        stone(x + .39, 2.42, z, .66, .42, .88, .06, -.21);
        stone(x + .63, 2.78, z, .62, .43, .82, -.08, -.49);
      }
      stone(x + side * .91, 0, z - .2, .83, .48, .89, side * .10);
      stone(x + side * 1.73, 0, z - .35, .86, .39, .80, side * .13);
      stone(x + side * .96, .47, z - .19, .79, .32, .80, side * .18);
    }
    blocks.name = 'Broken border gate';
    blocks.count = count;
    this.group.add(blocks);
    this.geometry.push(masonry);
    this.surfaces.push(material);
  }

  private makeShingle(): void {
    const geometry = new THREE.DodecahedronGeometry(1);
    const material = new THREE.MeshLambertMaterial({ color: 0x68716c, flatShading: true });
    const stones = new THREE.InstancedMesh(geometry, material, 160);
    const pose = new THREE.Object3D(), tint = new THREE.Color();
    let count = 0;
    for (let i = 0; i < 160; i++) {
      // Leave openings where the feet actually reach the bridge and ford.
      const x = ((i * 43) % 163 - 81) * .19;
      if (Math.min(Math.abs(x - BRIDGE_X), Math.abs(x - FORD_X)) < 1.05) continue;
      const side = i % 2 ? 1 : -1;
      const z = riverCenterZ(x) + side * (.83 + ((i * 7) % 11) * .044);
      const size = .09 + (i % 9) * .027;
      pose.position.set(x, -.25 + (size - .1) * .14, z);
      pose.rotation.set(.13 * i, i * 2.24, .27);
      pose.scale.set(size * 1.55, size * .61, size);
      pose.updateMatrix();
      stones.setMatrixAt(count, pose.matrix);
      const shade = .56 + (i % 7) * .065;
      stones.setColorAt(count++, tint.setRGB(shade * .91, shade, shade * .98));
    }
    stones.count = count;
    stones.name = 'Shingle along the waterline';
    this.group.add(stones);
    this.geometry.push(geometry);
    this.surfaces.push(material);
  }

  private makeFord(riverbed: THREE.Texture): void {
    // Three courses of stone: a dry, broad top, a chipped lip and a submerged foot.
    const outline = [[-.88,-.34],[-.40,-.91],[.47,-.83],[1,-.25],[.76,.64],[.09,.92],[-.70,.67]];
    const positions: number[] = [], colors: number[] = [];
    const vertex = (index: number, radius: number, y: number, color: THREE.Color) => {
      positions.push(outline[index][0] * radius, y, outline[index][1] * radius);
      colors.push(color.r, color.g, color.b);
    };
    // PixelPass applies the display transfer. These vertex colours are linear.
    const top = new THREE.Color(.160, .204, .213);
    const sunwardLip = new THREE.Color(.094, .130, .124);
    const shadedLip = new THREE.Color(.048, .071, .074);
    const foot = new THREE.Color(.017, .031, .035);
    for (let i = 0; i < outline.length; i++) {
      const next = (i + 1) % outline.length;
      positions.push(0, 0, 0);
      colors.push(top.r, top.g, top.b);
      vertex(next, .81, 0, top);
      vertex(i, .81, 0, top);
      const lip = outline[i][1] < 0 ? shadedLip : sunwardLip;
      vertex(i, .81, 0, top);       vertex(next, .81, 0, top);     vertex(next, 1, -.22, lip);
      vertex(i, .81, 0, top);       vertex(next, 1, -.22, lip);   vertex(i, 1, -.22, lip);
      vertex(i, 1, -.22, lip);     vertex(next, 1, -.22, lip);   vertex(next, .94, -1, foot);
      vertex(i, 1, -.22, lip);     vertex(next, .94, -1, foot);  vertex(i, .94, -1, foot);
    }
    const geometry = new THREE.BufferGeometry();
    geometry.setAttribute('position',new THREE.Float32BufferAttribute(positions,3));
    geometry.setAttribute('color',new THREE.Float32BufferAttribute(colors,3));
    const material = new THREE.MeshBasicMaterial({ vertexColors: true });
    material.onBeforeCompile = shader => {
      shader.uniforms.riverbed = { value: riverbed };
      shader.vertexShader = 'varying vec2 stoneXZ; varying float stoneDepth;\n' +
        shader.vertexShader.replace('#include <begin_vertex>', `#include <begin_vertex>
          stoneXZ = (instanceMatrix * vec4(position, 1.)).xz;
          stoneDepth = -position.y;`);
      shader.fragmentShader = 'uniform sampler2D riverbed; varying vec2 stoneXZ; varying float stoneDepth;\n' +
        shader.fragmentShader.replace('#include <color_fragment>', `#include <color_fragment>
          vec2 p = stoneXZ;
          float grain = texture2D(riverbed, p * .19).g;
          // Slanted beds break into broad planes, with a dark seam and occasional mineral chips.
          float bed = fract(dot(p, vec2(1.25, 2.2)) + sin(p.x * 6. + p.y) * .14 + clamp(grain, 0., .4) * .9);
          float fleck = smoothstep(.18, .30, grain);
          float seam = 1. - smoothstep(.05, .17, bed);
          diffuseColor.rgb *= .62 + .40 * smoothstep(.19, .64, bed) + .22 * fleck - .23 * seam;
          float moss = smoothstep(.04, .23, stoneDepth) * (1. - smoothstep(.30, .60, stoneDepth))
                     * smoothstep(.13, .23, grain + .038 * sin(p.y * 11. + p.x * 4.));
          diffuseColor.rgb = mix(diffuseColor.rgb, vec3(.082, .112, .054), moss * .88);`);
    };
    // Coordinates are relative to the middle landing, where a full unit can stand.
    const stones = [
      [ .08,-1.45,.50,.39,.020, .55], [-.12,-.78,.61,.41,.045,-.13],
      [   0,    0,.77,.50,.080, .17], [ .12, .86,.61,.42,.045, .56],
      [-.07, 1.53,.48,.38,.015,-.60], [-.61,-.47,.19,.13,-.16,-.15],
      [ .70, .50,.22,.17,-.13, .32],  [ .48,-1.05,.17,.12,-.17, .85],
    ];
    const slabs = new THREE.InstancedMesh(geometry, material, stones.length);
    const transform = new THREE.Object3D(), tint = new THREE.Color();
    for (const [i, [x, z, rx, rz, topY, yaw]] of stones.entries()) {
      transform.position.set(FORD_X + x, topY, RIVER_Z + z);
      transform.rotation.y = yaw;
      transform.scale.set(rx, .42, rz);
      transform.updateMatrix();
      slabs.setMatrixAt(i, transform.matrix);
      const value = .81 + (i * 7 % 5) * .045;
      slabs.setColorAt(i,tint.setRGB(value,value,value*.97));
    }
    slabs.name = 'Ford stepping stones';
    this.group.add(slabs);
    this.geometry.push(geometry);
    this.surfaces.push(material);
  }

  update(dt: number): void {
    if (this.group.visible) this.flow.value += dt;
  }

  dispose(): void {
    this.disposed = true;
    this.group.removeFromParent();
    for (const part of this.group.children) {
      if (part instanceof THREE.InstancedMesh) part.dispose();
    }
    this.assets.dispose();
    this.group.clear();
    for (const geometry of this.geometry) geometry.dispose();
    for (const material of this.surfaces) material.dispose();
    for (const texture of this.textures) texture.dispose();
  }
}
