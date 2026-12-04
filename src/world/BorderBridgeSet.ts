import * as THREE from 'three';

function streamCentre(x: number): number {
  return 1.25 + .42 * Math.sin((x + 3.5) * .38) + .006 * (x + 3.5) ** 2;
}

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
    const nearWater = new THREE.Color(0x5c655f), dry = new THREE.Color(0xe6d4ab);
    const shade = new THREE.Color();
    for (let i=0; i<positions.count; i++) {
      const x = positions.getX(i), z = positions.getZ(i);
      const shore = THREE.MathUtils.smoothstep(Math.abs(z-streamCentre(x)), .86, 1.6);
      const track = Math.abs(x + 3.5 - Math.max(z - 2, 0) * .39 - .34 * Math.sin(z));
      const cover = THREE.MathUtils.smoothstep(track + .38 * Math.sin(x*2.1+z*1.3), .65, 2.25);
      grassCover.push(shore * cover);
      positions.setY(i, -.61 + shore*.56 + Math.cos(x*1.7+z)*.025);
      shade.copy(nearWater).lerp(dry, shore);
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
          'diffuseColor *= mix(texture2D(map, vMapUv), texture2D(meadowMap, vMapUv * .71), meadowWeight);');
    };
    const ground = new THREE.Mesh(banks,soil);
    ground.receiveShadow = true;
    this.group.add(ground);
    const waterGeo = new THREE.PlaneGeometry(70,70).rotateX(-Math.PI/2);
    const water = new THREE.ShaderMaterial({
      uniforms: { t: this.flow, bed: { value: earth }, bank: { value: texture('valley') } },
      vertexShader: 'varying vec2 p; void main(){p=position.xz; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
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
    const river = new THREE.Mesh(waterGeo,water);
    river.position.y = -.23;
    this.group.add(river);
    const panorama = texture('valley');
    panorama.wrapS = THREE.MirroredRepeatWrapping;
    panorama.repeat.x = 6;
    const backdrop = new THREE.CylinderGeometry(37,37,29,96,1,true);
    const paint = new THREE.MeshBasicMaterial({ map: panorama, side: THREE.BackSide, color: 0xbebad0, fog: false });
    const hills = new THREE.Mesh(backdrop,paint);
    hills.position.y = 9.5;
    this.group.add(hills);
    const woods = ['oak','rowan','snag'].map(name => new THREE.SpriteMaterial({ map: texture(name), color: 0xa0afb2, alphaTest: .44, transparent: false }));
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
      if (Math.abs(z-streamCentre(x)) < 2 || z > 11 && Math.abs(x) < 12) continue;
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
        if (Math.abs(x + 3.5) < 1.05) continue;
        const distance = 1.18 + ((i * 7) % 13) * .11;
        const z = streamCentre(x) + (i % 2 ? distance : -distance);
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
