import * as THREE from 'three';
import { EnvironmentAssets, type EnvPlacement } from './EnvAssetKit';

function streamCentre(x: number): number {
  return 1.25 + .42 * Math.sin((x + 3.5) * .38) + .006 * (x + 3.5) ** 2;
}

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
    const nearWater = new THREE.Color(0x4a5852);
    const dry = new THREE.Color(0xd8c49a);
    const shade = new THREE.Color();
    for (let i = 0; i < positions.count; i++) {
      const x = positions.getX(i);
      const z = positions.getZ(i);
      const distWater = Math.abs(z - streamCentre(x));
      const shore = THREE.MathUtils.smoothstep(distWater, 0.86, 1.85);
      const wet = 1 - THREE.MathUtils.smoothstep(distWater, 0.55, 1.45);
      // Worn path toward the ford / bridge approach (Ash's approach from +Z).
      const pathLine = Math.abs(x + 0.15 + 0.18 * Math.sin(z * 0.55) - Math.max(z - 1.2, 0) * 0.08);
      const path = (1 - THREE.MathUtils.smoothstep(pathLine, 0.55, 1.55)) * THREE.MathUtils.smoothstep(distWater, 1.05, 1.7);
      const track = Math.abs(x + 3.5 - Math.max(z - 2, 0) * 0.39 - 0.34 * Math.sin(z));
      const cover = THREE.MathUtils.smoothstep(track + 0.38 * Math.sin(x * 2.1 + z * 1.3), 0.65, 2.25);
      grassCover.push(shore * cover * (1 - path * 0.85));
      pathMask.push(path);
      wetMask.push(wet * shore);
      const micro = 0.018 * Math.sin(x * 3.1 + z * 2.4) + 0.012 * Math.cos(x * 1.3 - z * 2.7);
      positions.setY(i, -0.61 + shore * 0.56 + micro - wet * 0.04 - path * 0.03);
      shade.copy(nearWater).lerp(dry, shore);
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

    // ---- River (custom shader, already lit-looking) ----
    const waterGeo = new THREE.PlaneGeometry(70, 70).rotateX(-Math.PI / 2);
    const valleyMap = loadBridge('valley');
    const water = new THREE.ShaderMaterial({
      uniforms: { t: this.flow, bed: { value: earthRaw }, bank: { value: valleyMap } },
      vertexShader:
        'varying vec2 p; void main(){p=position.xz; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
      fragmentShader: `varying vec2 p; uniform float t; uniform sampler2D bed, bank; void main(){
        vec2 drift = vec2(sin(p.x*.9+p.y*1.6-t*.55),cos(p.x*1.4-p.y*1.7-t*.8));
        float wave=sin(p.y*24.+p.x*1.9+drift.x*2.8+t*1.9);
        float grain=texture2D(bed,p*.29+drift*.019).g;
        float shine=smoothstep(.91,1.,wave)*smoothstep(.12,.37,grain);
        float centre=1.25+.42*sin((p.x+3.5)*.38)+.006*(p.x+3.5)*(p.x+3.5);
        float shore=smoothstep(.67,1.45,abs(p.y-centre));
        vec3 reflection=texture2D(bank,vec2(fract(p.x*.023+.38+drift.x*.009),.46+drift.y*.065)).rgb;
        vec3 c=mix(vec3(.037,.09,.107)+reflection*.22, texture2D(bed,p*.26+drift*.012).rgb*.62,shore*.82);
        c+=vec3(.25,.34,.32)*shine*.44;
        gl_FragColor=vec4(c,1.);
      }`,
    });
    const river = new THREE.Mesh(waterGeo, water);
    river.position.y = -0.23;
    river.name = 'Border stream';
    this.group.add(river);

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
      const mist = new THREE.Mesh(new THREE.PlaneGeometry(w, d), mistMat);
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
      if (Math.abs(z - streamCentre(x)) < 2.15) continue;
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
      if (Math.abs(x + 3.5) < 1.15) continue;
      const distance = 1.22 + ((i * 7) % 13) * 0.11;
      const z = streamCentre(x) + (i % 2 ? distance : -distance);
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
