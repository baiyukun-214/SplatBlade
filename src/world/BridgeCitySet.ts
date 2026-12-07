import * as THREE from 'three';
import type { BridgeQuestPoint, BridgeQuestState } from '../story/BridgeDistrictQuests';
import type { ChapterId } from './ChapterData';

type Site = { id: BridgeQuestPoint; district: ChapterId; x: number; z: number };

export const BRIDGE_CITY_SITES: readonly Site[] = [
  { id: 'bridge_lamplighter', district: 'hub', x: -2.3, z: 13.4 },
  { id: 'bridge_ferry_lamp', district: 'hub', x: -6.0, z: 16.7 },
  { id: 'bridge_gate_lamp', district: 'hub', x: 6.0, z: 16.7 },
  { id: 'bridge_registrar', district: 'hub_market', x: -2.5, z: 9.0 },
  { id: 'bridge_counterfoil', district: 'hub_market', x: 1.4, z: -8.0 },
];

export class BridgeCitySet {
  readonly group = new THREE.Group();
  private readonly plaza = new THREE.Group();
  private readonly market = new THREE.Group();
  private readonly papers = new THREE.Group();
  private readonly folio = new THREE.Group();
  private readonly unitBox = new THREE.BoxGeometry(1, 1, 1);
  private readonly materials = new Map<number, THREE.MeshBasicMaterial>();
  private readonly textures: THREE.Texture[] = [];
  private readonly figures: THREE.Sprite[] = [];
  private readonly lampGlass = new Map<BridgeQuestPoint, THREE.Mesh>();

  constructor() {
    this.group.name = '桥门来客与信灯';
    this.group.add(this.plaza, this.market);
    const wood = 0x62433c, iron = 0x343843, brass = 0xb68b52;
    for (const site of BRIDGE_CITY_SITES) {
      const root = new THREE.Group();
      root.position.set(site.x, 0, site.z);
      (site.district === 'hub' ? this.plaza : this.market).add(root);
      if (site.id === 'bridge_lamplighter') {
        this.person(root, 'lamplighter', 1.82);
      } else if (site.id === 'bridge_registrar') {
        this.person(root, 'registrar', 1.78);
        const desk = new THREE.Group();
        desk.position.set(.8, 0, .12);
        root.add(desk);
        this.box(desk, wood, 0,.63,0, 1.15,.12,.65);
        for (const x of [-.41,.41]) this.box(desk, iron, x,.29,0, .12,.58,.46);
        this.box(desk, 0xeee1b5, -.15,.71,0, .45,.03,.35);
        desk.add(this.papers, this.folio);
        this.box(this.papers, wood, .31,1.15,-.19, .55,.86,.08);
        this.box(this.papers, 0xf4e4b4, .31,1.18,-.135, .42,.60,.04);
        for (let i=0; i<3; i++) this.box(this.papers, iron, .30,1.33-i*.14,-.105, .24,.025,.03);
        this.box(this.folio, 0x733830, .19,.76,.04, .39,.13,.40);
        this.box(this.folio, brass, .19,.84,.07, .07,.04,.34);
      } else if (site.id === 'bridge_counterfoil') {
        this.box(root, wood, 0,.37,0, 1.22,.74,.85);
        for (const x of [-.45,.45]) this.box(root, iron, x,.38,0, .09,.78,.87);
        for (let i=0; i<3; i++) this.box(root, 0xd9c392, i*.09-.11,.77+i*.03,0, .55,.035,.36);
        this.box(root, brass, .03,.85,0, .07,.03,.40);
      } else {
        this.box(root, iron, 0,.13,0, .74,.26,.7);
        this.box(root, wood, 0,.93,0, .20,1.68,.20);
        this.box(root, brass, 0,1.72,0, .58,.10,.52);
        const pane = this.box(root, 0x675e50, 0,2.01,0, .40,.50,.40);
        this.lampGlass.set(site.id, pane);
        for (const x of [-.22,.22]) for (const z of [-.22,.22]) this.box(root, iron, x,2.01,z, .06,.54,.06);
        this.box(root, iron, 0,2.32,0, .65,.15,.60);
        this.box(root, brass, 0,2.44,0, .30,.12,.32);
      }
    }
  }

  private material(color: number): THREE.MeshBasicMaterial {
    let material = this.materials.get(color);
    if (!material) {
      material = new THREE.MeshBasicMaterial({ color });
      this.materials.set(color, material);
    }
    return material;
  }

  private box(root: THREE.Object3D, color: number, x: number, y: number, z: number, w: number, h: number, d: number): THREE.Mesh {
    const mesh = new THREE.Mesh(this.unitBox, this.material(color));
    mesh.position.set(x,y,z);
    mesh.scale.set(w,h,d);
    root.add(mesh);
    return mesh;
  }

  private person(root: THREE.Group, asset: string, height: number): void {
    const sprite = new THREE.Sprite();
    const map = new THREE.TextureLoader().load('/art/bridge/' + asset + '.png', texture => {
      sprite.scale.set(height * texture.image.width / texture.image.height, height, 1);
    });
    map.colorSpace = THREE.SRGBColorSpace;
    map.magFilter = map.minFilter = THREE.NearestFilter;
    map.generateMipmaps = false;
    sprite.material.map = map;
    sprite.material.alphaTest = .45;
    sprite.material.transparent = false;
    sprite.material.onBeforeCompile = shader => {
      shader.fragmentShader = shader.fragmentShader.replace('#include <fog_fragment>', '#include <fog_fragment>\ngl_FragColor.a = 2.;');
    };
    sprite.center.set(.5, 0);
    sprite.position.y = .04;
    sprite.scale.set(height, height, 1);
    root.add(sprite);
    this.textures.push(map);
    this.figures.push(sprite);
  }

  setDistrict(id: ChapterId): void {
    this.plaza.visible = id === 'hub';
    this.market.visible = id === 'hub_market';
    this.group.visible = this.plaza.visible || this.market.visible;
  }

  setChoices({ lamps, registry }: BridgeQuestState): void {
    for (const [id, pane] of this.lampGlass) {
      const lit = (id === 'bridge_ferry_lamp' && lamps === 'ferry') || (id === 'bridge_gate_lamp' && lamps === 'gate');
      pane.material = this.material(lit ? 0xffda79 : 0x675e50);
    }
    this.papers.visible = registry === 'posted';
    this.folio.visible = registry === 'sealed';
  }

  nearby(id: ChapterId, point: THREE.Vector3): BridgeQuestPoint | null {
    if (!this.group.visible) return null;
    const site = BRIDGE_CITY_SITES.find(s => s.district === id && Math.hypot(point.x-s.x, point.z-s.z) < 1.85);
    return site?.id ?? null;
  }

  dispose(): void {
    for (const sprite of this.figures) sprite.material.dispose();
    for (const tex of this.textures) tex.dispose();
    for (const mat of this.materials.values()) mat.dispose();
    this.unitBox.dispose();
    this.group.removeFromParent();
  }
}
