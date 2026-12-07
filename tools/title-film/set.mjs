import * as THREE from 'three';

const TAU = Math.PI * 2;

function lancetGeometry() {
  const outline = new THREE.Shape();
  outline.moveTo(-.5, 0);
  outline.lineTo(.5, 0);
  outline.lineTo(.5, .67);
  outline.quadraticCurveTo(.48, .83, 0, 1);
  outline.quadraticCurveTo(-.48, .83, -.5, .67);
  outline.closePath();
  return new THREE.ShapeGeometry(outline, 5);
}

function beveledBlock() {
  const outline = new THREE.Shape();
  outline.moveTo(-.48, -.48);
  outline.lineTo(.48, -.48);
  outline.lineTo(.48, .48);
  outline.lineTo(-.48, .48);
  outline.closePath();
  const geo = new THREE.ExtrudeGeometry(outline, {
    depth: .96, bevelEnabled: true, bevelSize: .02, bevelThickness: .02, bevelSegments: 1
  });
  return geo.translate(0, 0, -.48);
}

// Soft light reflected in longitudinal streaks on the wet flagstones.
function reflectionTexture() {
  const n = 128;
  const pixels = new Uint8Array(n * n * 4);
  for (let y = 0; y < n; y++) {
    for (let x = 0; x < n; x++) {
      const u = 2 * (x + .5) / n - 1;
      const v = 2 * (y + .5) / n - 1;
      const drift = Math.sin(y * .55) * .045 + Math.cos(y * .91) * .035;
      const line = Math.pow(.52 + .48 * Math.cos(y * 1.53 + Math.sin(12 * u)), 3);
      const glow = Math.exp(-7 * Math.abs(u + drift)) * (1 - v * v) ** 3;
      const k = 4 * (y * n + x);
      pixels[k] = pixels[k + 1] = pixels[k + 2] = 255;
      pixels[k + 3] = Math.round(255 * glow * (.21 + .79 * line));
    }
  }
  const tex = new THREE.DataTexture(pixels, n, n);
  tex.magFilter = tex.minFilter = THREE.LinearFilter;
  tex.needsUpdate = true;
  return tex;
}

// The same weathered limestone spans walls of different sizes. Bake the grain
// once, then project it in world units so it keeps its scale across instances.
function quarryTexture() {
  const size = 384, data = new Uint8Array(size * size * 4);
  const hash = (x, y) => {
    let n = Math.imul(x + 53, 1597334677) ^ Math.imul(y + 831, 3812015801);
    n = Math.imul(n ^ n >>> 16, 2246822507);
    return ((n ^ n >>> 13) >>> 0) / 4294967296;
  };
  const lerp = (a, b, t) => a + (b - a) * t;
  function noise(u, v, w, h = w) {
    const x = Math.floor(u * w), y = Math.floor(v * h);
    let fx = u * w - x, fy = v * h - y;
    fx = fx * fx * (3 - 2 * fx);
    fy = fy * fy * (3 - 2 * fy);
    const sample = (i, j) => hash(((i % w) + w) % w, ((j % h) + h) % h);
    return lerp(lerp(sample(x, y), sample(x + 1, y), fx), lerp(sample(x, y + 1), sample(x + 1, y + 1), fx), fy);
  }
  for (let j = 0; j < size; j++) for (let i = 0; i < size; i++) {
    const u = (i + .5) / size, v = (j + .5) / size;
    const large = noise(u, v, 5), mid = noise(u, v, 16), flake = noise(u, v, 61), grit = hash(i, j);
    const grain = large * .31 + mid * .31 + flake * .21 + grit * .17;
    const streak = .58 * noise(u, v, 24, 4) + .42 * noise(u, v, 63, 7);
    const vein = 1 - Math.min(1, 33 * Math.abs(noise(u + .18 * large, v, 6) - .49));
    const k = (j * size + i) * 4;
    data[k] = 255 * grain;
    data[k + 1] = 255 * streak;
    data[k + 2] = 255 * vein * (.5 + .5 * mid);
    data[k + 3] = 255 * (grain * .8 + .2 * grit);
  }
  const texture = new THREE.DataTexture(data, size, size);
  texture.wrapS = texture.wrapT = THREE.RepeatWrapping;
  texture.generateMipmaps = true;
  texture.minFilter = THREE.LinearMipmapLinearFilter;
  texture.magFilter = THREE.LinearFilter;
  texture.needsUpdate = true;
  return texture;
}

function dressSurface(material, texture, walls) {
  material.customProgramCacheKey = () => walls ? 'Dawnstar masonry' : 'Dawnstar flags';
  material.onBeforeCompile = (shader) => {
    shader.uniforms.quarry = { value: texture };
    shader.vertexShader = 'varying vec3 stonePosition;\n' + shader.vertexShader.replace('#include <project_vertex>', `
      #include <project_vertex>
      vec4 quarryLocal = vec4(transformed, 1.);
      #ifdef USE_INSTANCING
        quarryLocal = instanceMatrix * quarryLocal;
      #endif
      stonePosition = (modelMatrix * quarryLocal).xyz;
    `);
    shader.fragmentShader = 'varying vec3 stonePosition; uniform sampler2D quarry;\n' + shader.fragmentShader.replace('#include <color_fragment>', `
      #include <color_fragment>
      vec3 wp = stonePosition;
      vec3 axis = abs(normalize(cross(dFdx(wp), dFdy(wp))));
      vec2 masonryUV = abs(axis.x - axis.z) < .02 ? vec2(wp.x + wp.z,wp.y)
        : (axis.x > axis.z ? wp.zy : wp.xy);
      vec2 surfaceUV = axis.y > .7 ? wp.xz : masonryUV;
      vec4 limestone = texture2D(quarry, surfaceUV * .35);
      float dh = limestone.a;
      float stoneTone = .66 + .53 * limestone.r - .15 * limestone.b;
      float rain = smoothstep(.42,.71,limestone.g);
      ${walls ? `
      if (axis.y < .7) {
        float cy = wp.y * 2.85 + .035 * limestone.r;
        float row = floor(cy);
        float cx = masonryUV.x * 1.22 + fract(row*.38197)*1.65 + .065*limestone.r;
        vec2 edge = .5 - abs(fract(vec2(cx,cy)) - .5);
        // Filter distant masonry with the same pixel footprint as the stone.
        vec2 aa = max(fwidth(vec2(cx,cy)), vec2(.003));
        vec2 coverage = smoothstep(vec2(.008) - aa*.55, vec2(.019) + aa*.55, edge);
        float joint = 1. - coverage.x * coverage.y;
        float blockTint = fract(sin(dot(vec2(floor(cx),row),vec2(39.345,23.841))) * 876.45);
        stoneTone *= (.84 + .22 * blockTint) * (1. - .45 * joint);
        dh += .55 * (1. - joint);
      }
      diffuseColor.rgb *= stoneTone * (1. - .19 * rain);
      float moss = (1. - smoothstep(.3,3.4,wp.y)) * rain;
      diffuseColor.rgb = mix(diffuseColor.rgb, diffuseColor.rgb * vec3(.61,.86,.60), moss*.63);
      ` : `
      diffuseColor.rgb *= stoneTone * mix(.93,.64,rain);
      `}
    `).replace('#include <roughnessmap_fragment>', `
      #include <roughnessmap_fragment>
      roughnessFactor = clamp(roughnessFactor + ${walls ? '.09-.27*rain' : '.19-.33*rain'}, .12, .99);
    `).replace('#include <normal_fragment_maps>', `
      #include <normal_fragment_maps>
      vec3 bx = dFdx(-vViewPosition), by = dFdy(-vViewPosition);
      vec3 r1 = cross(by, normal), r2 = cross(normal, bx);
      float faceArea = dot(bx, r1);
      normal = normalize(max(abs(faceArea), 1e-8) * normal -
        sign(faceArea) * .013 * (dFdx(dh)*r1 + dFdy(dh)*r2));
    `);
  };
}

export function buildSet(scene) {
  const group = new THREE.Group();
  group.name = 'Dawnstar causeway';
  scene.add(group);
  const box = new THREE.BoxGeometry();
  const bevel = beveledBlock();
  const octagon = new THREE.CylinderGeometry(1, 1, 1, 8);
  const spire = new THREE.ConeGeometry(1, 1, 8);
  const bowl = new THREE.CylinderGeometry(1, .48, 1, 8);
  const lancet = lancetGeometry();
  const wet = new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: .32, metalness: .16 });
  const masonry = new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: .82, metalness: .04 });
  const quarry = quarryTexture();
  dressSurface(masonry, quarry, true);
  dressSurface(wet, quarry, false);
  const metal = new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: .43, metalness: .46 });
  const lit = new THREE.MeshBasicMaterial({ color: 0xffffff, side: THREE.DoubleSide });
  const groups = new Map();
  const transform = new THREE.Object3D();
  const white = new THREE.Color();
  // Each batch shares geometry and material. Instance colours vary by quarry
  // and by exposure, without multiplying draw calls for windows or paving.
  function stamp(geo, mat, x, y, z, sx, sy, sz, color, ry = 0, rz = 0, rx = 0) {
    const key = geo.id + ':' + mat.id;
    let batch = groups.get(key);
    if (!batch) {
      batch = { geo, mat, entries: [] };
      groups.set(key, batch);
    }
    transform.position.set(x, y, z);
    transform.scale.set(sx, sy, sz);
    transform.rotation.set(rx, ry, rz, 'YXZ');
    transform.updateMatrix();
    batch.entries.push([transform.matrix.clone(), color]);
  }
  function stone(x, y, z, w, h, d, c, ry = 0) {
    stamp(bevel, masonry, x, y, z, w, h, d, c, ry);
  }
  function shaft(x, top, z, radius, height, color) {
    stamp(octagon, masonry, x, top - height / 2, z, radius, height, radius, color, Math.PI / 8);
  }
  function peak(x, base, z, radius, height, color) {
    stamp(spire, metal, x, base + height / 2, z, radius, height, radius, color, Math.PI / 8);
  }
  function window(x, sill, z, w, height, ry, glow) {
    // Pointed stone surround, aperture, coloured glass and a central mullion.
    const sin = Math.sin(ry), cos = Math.cos(ry);
    const pane = (offset, lift, width, h, c, m) =>
      stamp(lancet, m, x + offset * sin, sill + lift, z + offset * cos, width, h, 1, c, ry);
    pane(0, -.03, w * 1.36, height * 1.08, '#536273', masonry);
    pane(.017, 0, w * 1.13, height, '#101b2a', masonry);
    pane(.035, .06, w * .78, height * .87, glow, lit);
    stamp(box, masonry, x + .047 * sin, sill + height * .4, z + .047 * cos,
      w * .095, height * .74, .035, '#1b2a3a', ry);
  }

  const paving = ['#506275', '#55697a', '#607382', '#526779', '#657888', '#5d6f81'];
  const darkStone = '#44546a', midStone = '#687a8b', edge = '#8795a1', slate = '#39495e';
  // Long tapered perspective lines frame Ash even when seen at ground level.
  stone(0, -.66, -17, 12.5, 1.08, 90, '#334355');
  for (let row = 0; row < 67; row++) {
    const z = 27 - row * 1.33;
    const offset = row % 2 ? .95 : 0;
    for (let col = -4; col <= 3; col++) {
      const left = Math.max(-6.12, col * 1.94 + offset);
      const right = Math.min(6.12, (col + 1) * 1.94 + offset);
      if (right - left < .14) continue;
      const choice = (row * 7 + col * 17 + row * col * col + 84) % paving.length;
      stamp(bevel, wet, (left + right) / 2, -.075, z, right - left - .014, .14, 1.311, paving[choice]);
    }
  }
  for (const sign of [-1, 1]) {
    const x = sign * 5.88;
    stone(x, .32, -15.5, .74, .78, 78, darkStone);
    stone(x, .75, -15.5, .91, .18, 78, edge);
    stamp(box, metal, sign * 4.71, .001, -13, .032, .012, 76, '#ae9672');
    for (let i = 0; i < 46; i++) {
      // Recessed pierced panels and bronze tie rods repeat along the bridge lip.
      const z = 22 - 1.62 * i;
      stamp(lancet, masonry, x - sign * .379, .15, z, .66,.50,1, '#243442', -sign*Math.PI/2);
      stamp(lancet, masonry, x - sign * .385, .19, z, .47,.36,1, '#65717a', -sign*Math.PI/2);
    }
    for (let i = 0; i < 18; i++) {
      const z = 22 - 4.4 * i;
      stone(x, .82, z, 1.02, .93, 1.03, midStone);
      stone(x, 1.31, z, 1.1, .13, 1.12, edge);
      shaft(x, 1.68, z, .33, .26, slate);
      peak(x, 1.68, z, .34, .57, '#616d75');
    }
  }

  // Jointed pointed arch with continuous nested ribs and a longer keystone.
  const spring = 4.78;
  function archPoint(radius, angle, sign) {
    return [sign * radius * (2 * Math.cos(angle) - 1), spring + 2 * radius * Math.sin(angle)];
  }
  function archBand(r, thickness, z, depth, blocks, colours, gap) {
    const step = Math.PI / (3 * blocks);
    for (let i = 0; i < blocks; i++) {
      const shape = new THREE.Shape();
      const a = i * step + (i > 0 ? gap * step : 0);
      const b = (i + 1) * step - (i < blocks - 1 ? gap * step : 0);
      const points = [archPoint(r, a, 1), archPoint(r + thickness, a, 1),
        archPoint(r + thickness, (a + b) / 2, 1), archPoint(r + thickness, b, 1),
        archPoint(r, b, 1), archPoint(r, (a + b) / 2, 1)];
      shape.moveTo(...points[0]);
      for (const point of points.slice(1)) shape.lineTo(...point);
      shape.closePath();
      const geo = new THREE.ExtrudeGeometry(shape, { depth, bevelEnabled: false });
      for (const sign of [-1, 1]) {
        // Use a proper rotation for the other half so winding stays front-facing.
        stamp(geo, masonry, 0, 0, sign > 0 ? z : z + depth, 1, 1, 1,
          colours[i % colours.length], sign > 0 ? 0 : Math.PI);
      }
    }
  }
  archBand(3.28, .95, 2.73, 2.52, 10, [midStone, '#73818c', '#667787', edge], .006);
  archBand(3.21, .135, 2.66, 2.66, 9, [edge], 0);
  archBand(4.23, .20, 2.66, 2.66, 10, [edge], 0);
  // A crest built into the masonry above the portal, echoed on the standards.
  stamp(octagon, metal, 0, 11.59, 5.39, .44, .13, .44, '#c2a468', 0, 0, Math.PI / 2);
  stamp(box, metal, 0, 11.59, 5.48, .115, .47, .07, '#ffe3a5', 0, Math.PI / 4);
  for (const sign of [-1, 1]) {
    const x = 5.4 * sign;
    stone(x, 5.7, 4, 3.99, 11.4, 2.48, darkStone);
    for (let i = 0; i < 9; i++) {
      stone(sign * 3.72, (.5 + i) * .53, 4, .90, .52, 2.70,
        [midStone, '#748393', '#68798a'][i % 3]);
    }
    stone(sign * 3.89, spring, 4, 1.25, .26, 2.83, edge);
    for (const lip of [-1, 1]) {
      const px = x + lip * 1.28;
      shaft(px, 9.8, 4.95, .46, 9.75, midStone);
      shaft(px, 1.02, 4.95, .68, 1.02, darkStone);
      shaft(px, 9.98, 4.95, .57, .38, edge);
      peak(px, 9.98, 4.95, .52, 2.6, slate);
    }
    for (const y of [.36, 2.1, 6.2, 8.9, 11.4])
      stone(x, y, 4, 4.12, .17, 2.62, midStone);
    for (let i = 0; i < 5; i++) stone(x + (i - 2) * .79, 11.77, 4, .48, .66, 2.3, midStone);
    for (const k of [-1,1]) {
      // Recessed side lancets, iron studs and ribbed blind tracery flank each standard.
      window(x + k*.86, 6.9, 5.27, .37, 1.53, 0, '#ca9a67');
      for (const y of [1.28,3.28,6.38,9.12]) {
        stamp(octagon, metal, x + k*1.31, y, 5.36, .13,.075,.13,'#79664e',0,0,Math.PI/2);
      }
    }
    stone(sign * 10.7, 3.0, 4, 6.9, 6.1, 1.92, darkStone);
    stone(sign * 10.7, 6.08, 4, 7.1, .25, 2.15, edge);
    for (let i = 0; i < 6; i++) stone(sign * (7.62 + i * 1.18), 6.48, 4, .75, .72, 1.8, midStone);
  }

  // Octagonal belfries, tiers of gothic windows, slate roofs and brass finials.
  function tower(x, z, radius, wallHeight, needle, detailed) {
    shaft(x, wallHeight, z, radius, wallHeight + 2.2, darkStone);
    shaft(x, wallHeight, z, radius * 1.12, .29, edge);
    shaft(x, wallHeight * .67, z, radius * 1.055, .18, midStone);
    shaft(x, wallHeight + .52, z, radius * .90, .60, midStone);
    const base = wallHeight + .53;
    // Square pepperpots and stratified belltowers break up the conical skyline.
    const crenellated = !detailed && Math.round(Math.abs(x + z)) % 3 === 0;
    if (crenellated) {
      shaft(x, base + .36, z, radius * 1.1, .22, edge);
      for (let k = 0; k < 8; k++) {
        const a = k * TAU / 8;
        stone(x + Math.sin(a) * radius, base + .60, z + Math.cos(a) * radius, radius * .35, .61, .49, midStone,a);
      }
      shaft(x, base + 1.2, z, radius * .48, 1.1, midStone);
      peak(x, base + 1.2, z, radius * .61, needle * .35, slate);
    } else {
      peak(x, base, z, radius * 1.19, needle, slate);
      // Narrow collars follow the hips as the roof tapers: patinated lead seams.
      for (const fraction of [.26,.53,.77]) {
        const r = radius * 1.19 * (1 - fraction);
        stamp(octagon, metal,x,base + needle * fraction, z, r * 1.035,.045,r * 1.035,'#6f7680', Math.PI / 8);
      }
      shaft(x, base + needle + .1, z, radius * .055, .55, '#d4af71');
      peak(x, base + needle, z, radius * .09, .86, '#c6a776');
    }
    for (let j = 0; j < (detailed ? 8 : 4); j++) {
      const a = j * TAU / (detailed ? 8 : 4);
      const w = radius * .38, h = Math.min(3.1, wallHeight * .25);
      const distance = radius * Math.cos(Math.PI / 8) + .025;
      window(x + Math.sin(a) * distance, wallHeight - h - .49, z + Math.cos(a) * distance,
        w, h, a, j % 3 === 0 ? '#d6a16a' : '#8895a8');
      if (detailed) {
        const px = x + Math.sin(a + Math.PI / 8) * radius;
        const pz = z + Math.cos(a + Math.PI / 8) * radius;
        shaft(px, base, pz, radius * .102, wallHeight, midStone);
        peak(px, base, pz, radius * .14, needle * .29, '#4c5d71');
      }
    }
  }
  for (const side of [-1, 1]) {
    tower(side * 7.55, 3.8, 1.34, 11.85, 5.0, true);
    tower(side * 9.2, -14.2, 1.65, 7.8 + (side + 1) * .7, 4.3, true);
    for (let i = 0; i < 9; i++) {
      const x = side * (11.4 + ((i * 7) % 6) * 1.9);
      const z = -22 - i * 4.4 + side;
      const h = 6.8 + (i * 5 + (side + 1)) % 9;
      tower(x, z, 1.18 + (i % 4) * .23, h, 2.5 + (i * 3) % 6, false);
      stone(side * (Math.abs(x) + 2.9), 2.1, z, 6.3, 4.3, 4.7, darkStone);
    }
  }
  // The highest keep sits off-axis so the star halo rises into open sky.
  stone(-12, 4.8, -61, 18, 9.6, 11, darkStone);
  for (let i = 0; i < 5; i++) {
    tower(-20 + i * 4.2, -59 - i % 2 * 5.3, 1.88 + (i === 2 ? .76 : 0),
      [11, 14.8, 20.7, 13, 10][i], [4, 5.5, 8.2, 6, 4.3][i], true);
  }

  const glowTexture = reflectionTexture();
  const reflections = new THREE.MeshBasicMaterial({
    map: glowTexture, color: '#ec9a4c', transparent: true, opacity: .39, depthWrite: false,
    blending: THREE.AdditiveBlending, toneMapped: false
  });
  const lightPixels = new Uint8Array(48*48*4);
  for (let y=0; y<48; y++) for (let x=0; x<48; x++) {
    const k = (y*48+x)*4, d = Math.hypot((x-23.5)/23.5, (y-23.5)/23.5);
    lightPixels[k] = lightPixels[k+1] = lightPixels[k+2] = 255;
    lightPixels[k+3] = 255 * Math.max(0, Math.exp(-d*5.6)*(1-d));
  }
  const haloMap = new THREE.DataTexture(lightPixels,48,48);
  haloMap.magFilter = haloMap.minFilter = THREE.LinearFilter;
  haloMap.needsUpdate = true;
  const haloMat = new THREE.SpriteMaterial({ map: haloMap, color: '#ffae5b', opacity: .69,
    blending: THREE.AdditiveBlending, depthWrite:false, toneMapped:false });
  const flames = [];
  const ember = new THREE.MeshBasicMaterial({ color: '#ffe0a2' });
  const emberAmber = new THREE.MeshBasicMaterial({ color: '#ff9327' });
  const flameGeo = new THREE.IcosahedronGeometry(1, 0);
  for (const side of [-1, 1]) {
    for (const z of [-30, -19, -9, 4.9, 15.8]) {
      const x = side * 4.99;
      shaft(x, .48, z, .42, .48, midStone);
      shaft(x, 1.43, z, .19, 1.10, darkStone);
      stamp(bowl, metal, x, 1.51, z, .39, .31, .39, '#9b7653');
      const f = new THREE.Group();
      f.position.set(x, 1.75, z);
      const outer = new THREE.Mesh(flameGeo, emberAmber);
      outer.scale.set(.17, .47, .17);
      outer.rotation.z = -.17 * side;
      outer.position.y = .24;
      const inner = new THREE.Mesh(flameGeo, ember);
      inner.scale.set(.12, .24, .13);
      inner.position.set(.015, .11, .092);
      const halo = new THREE.Sprite(haloMat);
      halo.position.set(0,.20,0); halo.scale.set(2.65,2.8,1);
      f.add(outer, inner, halo);
      // Six forged ribs cradle the fire above a weathered copper bowl.
      for (let i=0; i<6; i++) {
        const a = i * TAU/6;
        stamp(box, metal, x + Math.sin(a)*.30, 1.62, z + Math.cos(a)*.30,
          .048,.51,.048, '#8d7055',a,0,.35);
      }
      flames.push(f);
      group.add(f);
      const glint = new THREE.Mesh(new THREE.PlaneGeometry(1.9, 6.2), reflections);
      glint.rotation.x = -Math.PI / 2;
      glint.position.set(x * .975, .013, z + 1.2);
      group.add(glint);
    }
  }
  // Suspended, swallow-tailed standards use one strip of cloth with sewn gold
  // borders and a woven eight-pointed star worked directly into its fabric.
  const banners = [];
  function standard(side) {
    const width = 1.1, height = 3.9, cols = 24, rows = 52;
    const positions = [], colors = [], indices = [];
    for (let j = 0; j <= rows; j++) {
      for (let i = 0; i <= cols; i++) {
        const u = i / cols, v = j / rows;
        const hem = Math.max(0, 1 - Math.abs(u - .5) * 2) * .38;
        positions.push((u - .5) * width, -v * (height - hem), 0);
        const dx = (u - .5) * width, dy = (v - .37) * height;
        const angle = Math.atan2(dy, dx);
        const ray = Math.abs(Math.cos(4 * angle)) ** 8;
        const star = Math.hypot(dx, dy) < .115 + .275 * ray;
        const trim = i === 2 || i === cols - 2 || j === rows - 2;
        white.set(star || trim ? '#dab780' : '#913c4e');
        colors.push(white.r, white.g, white.b);
      }
    }
    for (let j = 0; j < rows; j++) for (let i = 0; i < cols; i++) {
      const a = j * (cols + 1) + i;
      indices.push(a, a + cols + 1, a + 1, a + 1, a + cols + 1, a + cols + 2);
    }
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
    geo.setAttribute('color', new THREE.Float32BufferAttribute(colors, 3));
    geo.setIndex(indices);
    geo.computeVertexNormals();
    const cloth = new THREE.Mesh(geo, new THREE.MeshStandardMaterial({
      vertexColors: true, color: 0xffffff, side: THREE.DoubleSide, roughness: .89
    }));
    cloth.position.set(side * 5.42, 8.74, 5.48);
    group.add(cloth);
    stamp(box, metal, cloth.position.x, 8.77, 5.52, 1.6, .085, .085, '#d5b47c');
    banners.push({ cloth, rest: Float32Array.from(positions), phase: side * .73 });
  }
  standard(-1);
  standard(1);

  for (const { geo, mat, entries } of groups.values()) {
    const mesh = new THREE.InstancedMesh(geo, mat, entries.length);
    entries.forEach(([matrix, color], i) => {
      mesh.setMatrixAt(i, matrix);
      mesh.setColorAt(i, white.set(color));
    });
    mesh.receiveShadow = true;
    mesh.castShadow = mat === masonry;
    group.add(mesh);
  }

  return (seconds, charge = 0) => {
    for (let i = 0; i < flames.length; i++) {
      const p = seconds * 6.2 + i * 1.48;
      flames[i].scale.set(1 + .08 * Math.sin(p), .9 + .14 * Math.sin(p * 1.9), 1);
      flames[i].rotation.z = .10 * Math.sin(p * .73);
    }
    for (const { cloth, rest, phase } of banners) {
      const attribute = cloth.geometry.attributes.position;
      for (let i = 0; i < attribute.count; i++) {
        const off = i * 3, x = rest[off], y = rest[off + 1];
        const v = -y / 3.9;
        const wave = Math.sin(y * 3.12 - 2.8 * seconds + phase + x * 1.45);
        attribute.setXYZ(i, x + v * (.11 + .16 * wave), y + v * .05 * wave,
          v * (.16 + (.19 + charge * .09) * Math.cos(y * 2.95 - seconds * 2.8 + phase)));
      }
      attribute.needsUpdate = true;
      cloth.geometry.computeVertexNormals();
    }
  };
}
