import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import { BRIDGE_X, FORD_X, RIVER_HALF_WIDTH, RIVER_Z, riverCenterZ } from './BorderCrossing';

/** The same riverbanks carry the interactive scene and its subsequent tactical board. */
export class BorderBridgeSet {
  readonly group = new THREE.Group();
  private readonly textures: THREE.Texture[] = [];
  private readonly surfaces: THREE.Material[] = [];
  private readonly geometry: THREE.BufferGeometry[] = [];
  private readonly flow = { value: 0 };

  constructor() {
    this.group.name = 'Border woodland crossing';
    this.group.visible = false;
    const loader = new THREE.TextureLoader();
    const texture = (name: string) => {
      const map = loader.load('/art/bridge/' + name + '.webp');
      map.colorSpace = THREE.SRGBColorSpace;
      this.textures.push(map);
      return map;
    };
    const earth = texture('woodland');
    earth.wrapS = earth.wrapT = THREE.RepeatWrapping;
    earth.repeat.set(15,15);
    earth.anisotropy = 4;
    const meadow = texture('meadow');
    meadow.wrapS = meadow.wrapT = THREE.RepeatWrapping;
    meadow.anisotropy = 4;
    const banks = new THREE.PlaneGeometry(70,70,180,180).rotateX(-Math.PI/2);
    const positions = banks.getAttribute('position');
    const colors: number[] = [];
    const grassCover: number[] = [];
    const nearWater = new THREE.Color(0x889da2), dry = new THREE.Color(0xd6d0bd);
    const morningShade = new THREE.Color(0x8296a6);
    const shade = new THREE.Color();
    for (let i=0; i<positions.count; i++) {
      const x = positions.getX(i), z = positions.getZ(i);
      const fromRiver = z - riverCenterZ(x);
      // Small gravel spits scallop the shoreline between the two established crossings.
      const shoreNoise = .25 * Math.sin(x * .87) + .12 * Math.sin(x * 2.12 + Math.sign(fromRiver));
      const awayFromCrossing = THREE.MathUtils.smoothstep(Math.min(Math.abs(x - BRIDGE_X), Math.abs(x - FORD_X)), .9, 2.2);
      const shoreDist = Math.abs(fromRiver) + shoreNoise * awayFromCrossing;
      const shore = THREE.MathUtils.smoothstep(shoreDist, RIVER_HALF_WIDTH - .38, RIVER_HALF_WIDTH + .29);
      const bridgeTrack = Math.abs(x - BRIDGE_X - Math.max(fromRiver - 1.4, 0) * .39 - .19 * Math.sin(z));
      const fordTrack = Math.abs(x - FORD_X - Math.sin(fromRiver * .55) * .34);
      const track = Math.min(bridgeTrack, fordTrack * 1.65 + Math.max(0, Math.abs(fromRiver) - 4.6) * .65);
      const cover = THREE.MathUtils.smoothstep(track + .28 * Math.sin(x*2.1+z*1.3), .60, 1.85);
      grassCover.push(shore * cover);
      positions.setY(i, -.61 + shore*.56 + Math.cos(x*1.7+z)*.025);
      shade.copy(nearWater).lerp(dry, shore);
      const sun = x * .76 + z * .48 + Math.sin(z * .7) * .45;
      const shadow = THREE.MathUtils.smoothstep(Math.sin(sun * .55) + .42 * Math.sin(sun * 1.1 + z * .13), -.3, 1);
      shade.lerp(morningShade, .10 + .47 * shadow + .14 * THREE.MathUtils.smoothstep(-z, 3, 9));
      colors.push(shade.r,shade.g,shade.b);
    }
    banks.setAttribute('color',new THREE.Float32BufferAttribute(colors,3));
    banks.setAttribute('grassCover', new THREE.Float32BufferAttribute(grassCover, 1));
    banks.computeVertexNormals();
    const soil = new THREE.MeshBasicMaterial({ map: earth, vertexColors: true });
    soil.onBeforeCompile = shader => {
      shader.uniforms.meadowMap = { value: meadow };
      shader.vertexShader = 'attribute float grassCover; varying float meadowWeight;\n' +
        shader.vertexShader.replace('#include <begin_vertex>', '#include <begin_vertex>\n meadowWeight = grassCover;');
      shader.fragmentShader = 'uniform sampler2D meadowMap; varying float meadowWeight;\n' +
        shader.fragmentShader.replace('#include <map_fragment>',
          `vec3 turf = mix(texture2D(map, vMapUv).rgb, texture2D(meadowMap, vMapUv * .71).rgb, meadowWeight);
           float value = dot(turf, vec3(.25,.58,.17));
           diffuseColor.rgb *= mix(vec3(value * .61, value * .90, value * .89), turf, .68) + vec3(.028,.047,.044);`);
    };
    const ground = new THREE.Mesh(banks,soil);
    ground.receiveShadow = true;
    this.group.add(ground);
    const waterWidth = 2 * (RIVER_HALF_WIDTH + .55);
    const waterGeo = new THREE.PlaneGeometry(70, waterWidth, 150, 1).rotateX(-Math.PI/2);
    const waterPositions = waterGeo.getAttribute('position');
    for (let i = 0; i < waterPositions.count; i++) {
      waterPositions.setZ(i, waterPositions.getZ(i) + riverCenterZ(waterPositions.getX(i)));
    }
    const water = new THREE.ShaderMaterial({
      uniforms: {
        t: this.flow, bed: { value: earth }, bank: { value: texture('valley') },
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
    const river = new THREE.Mesh(waterGeo,water);
    river.position.y = -.23;
    this.group.add(river);
    this.makeFord(earth);
    this.makeGateRuins(earth);
    this.makeShingle();
    const panorama = texture('valley');
    panorama.wrapS = THREE.MirroredRepeatWrapping;
    panorama.repeat.x = 6;
    const backdrop = new THREE.CylinderGeometry(37,37,29,96,1,true);
    const paint = new THREE.MeshBasicMaterial({ map: panorama, side: THREE.BackSide, color: 0xbebad0, fog: false });
    const hills = new THREE.Mesh(backdrop,paint);
    hills.position.y = 9.5;
    this.group.add(hills);
    const woods = ['oak','rowan','snag'].map(name => new THREE.SpriteMaterial({ map: texture(name), color: 0x95a3b7, alphaTest: .44, transparent: false }));
    const landmark = (material: THREE.SpriteMaterial, x: number, z: number, width: number, height: number) => {
      const sprite = new THREE.Sprite(material);
      sprite.center.set(.5, .04);
      sprite.scale.set(width, height, 1);
      sprite.position.set(x, -.03, z);
      this.group.add(sprite);
    };
    const canvasTent = new THREE.SpriteMaterial({ map: texture('tent'), alphaTest: .45, transparent: false, color: 0xdac7ac });
    const brazier = new THREE.SpriteMaterial({ map: texture('brazier'), alphaTest: .48, transparent: false });
    landmark(canvasTent, 4.7, -5.0, 3.3, 2.2);
    landmark(canvasTent, 7.3, -6.5, 2.5, 1.75);
    landmark(brazier, 3.0, -4.45, .50, .87);
    landmark(brazier, -4.65, 3.70, .44, .72);
    landmark(woods[1], -9.2, -3.7, 3.3, 4.35);
    landmark(woods[0], 9.8, -.8, 3.35, 4.7);
    this.surfaces.push(canvasTent, brazier);
    for (let i=0; i<44; i++) {
      const angle = i * 2.399963, radius = 14 + (i*7 % 15);
      const x = Math.cos(angle)*radius, z = Math.sin(angle)*radius;
      if (Math.abs(z-riverCenterZ(x)) < 2 || z > 11 && Math.abs(x) < 12) continue;
      const tree = new THREE.Sprite(woods[i%woods.length]);
      tree.center.set(.5,.05);
      const height = 4.5 + (i*11 % 7)*.58;
      tree.scale.set(height*.78,height,1);
      tree.position.set(x,-.05,z);
      this.group.add(tree);
    }
    // Low clusters at the waterline give the close-up a foreground while leaving the ford and tiles readable.
    const clusterGeometry = new THREE.PlaneGeometry(1, 1).translate(0, .44, 0);
    this.geometry.push(clusterGeometry);
    for (const name of ['flowers-mixed-small', 'stones-small']) {
      const material = new THREE.MeshBasicMaterial({ map: texture(name), alphaTest: .4, side: THREE.DoubleSide, color: 0xb4b9a4 });
      const clumps = new THREE.InstancedMesh(clusterGeometry, material, 90);
      const pose = new THREE.Object3D();
      let count = 0;
      for (let i = 0; i < 90; i++) {
        const x = ((i * 17) % 89) * .42 - 18;
        if (Math.abs(x - BRIDGE_X) < 1.2 || Math.abs(x - FORD_X) < 1.0) continue;
        const distance = 1.18 + ((i * 7) % 13) * .11;
        const z = riverCenterZ(x) + (i % 2 ? distance : -distance);
        const size = .44 + (i % 5) * .11;
        pose.position.set(x, distance > 1.6 ? -.035 : -.13, z);
        pose.scale.set(size, size * (name === 'stones-small' ? .44 : .74), 1);
        pose.rotation.set(-.35, Math.sin(i) * .42, 0);
        pose.updateMatrix();
        clumps.setMatrixAt(count++, pose.matrix);
      }
      clumps.count = count;
      this.group.add(clumps);
      this.surfaces.push(material);
    }
    this.geometry.push(banks, waterGeo, backdrop);
    this.surfaces.push(soil, water, paint, ...woods);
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
    this.group.removeFromParent();
    for (const part of this.group.children) if (part instanceof THREE.InstancedMesh) part.dispose();
    this.group.clear();
    for (const geometry of this.geometry) geometry.dispose();
    for (const material of this.surfaces) material.dispose();
    for (const texture of this.textures) texture.dispose();
  }
}
