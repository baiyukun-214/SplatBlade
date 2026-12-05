import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import { tryLoadHdGlbActor, type HdGlbActor } from '../world/HdGlbActor';
import './prologue-interlude.css';

export type PrologueRoute = 'rescue' | 'orders';

const CHOICES = {
  rescue: { x: -3.5, title: '保持桥门开启', accent: 0x73d3e4 },
  orders: { x: 3.5, title: '取下封门令', accent: 0xefae68 },
} as const satisfies Readonly<Record<PrologueRoute, { x: number; title: string; accent: number }>>;
const CHOICE_Z = 3.2;
const INTERACT_RADIUS = 2.15;
const MIA_START = new THREE.Vector3(-2.83, 0.13, -0.46);
const MIA_LANDING_Z = 4.65;
const MIA_CROSSING_SECONDS = 1.75;

interface Site {
  route: PrologueRoute;
  root: THREE.Group;
  label: HTMLElement;
  halo: THREE.Mesh<THREE.RingGeometry, THREE.MeshBasicMaterial>;
}

export class PrologueInterlude {
  readonly group = new THREE.Group();
  private readonly hud = document.createElement('section');
  private readonly button = document.createElement('button');
  private readonly buttonText = document.createElement('span');
  private readonly reachHint = document.createElement('span');
  private readonly sites: Site[] = [];
  private readonly grainMap = new THREE.TextureLoader().load('/art/bridge/weathered-oak.webp');
  private readonly postMap = this.grainMap.clone();
  private readonly projected = new THREE.Vector3();
  private readonly reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)');
  private readonly mia = new THREE.Group();
  private miaActor: HdGlbActor | null = null;
  private miaLoadStarted = false;
  private miaCrossing: PrologueRoute | null = null;
  private miaProgress = 0;
  private active: PrologueRoute | null = null;
  private playable = false;
  private dressingVisible = false;
  private battleVisible = false;
  private chosen = false;
  private disposed = false;

  constructor(private readonly onChoose: (route: PrologueRoute) => void) {
    for (const map of [this.grainMap, this.postMap]) {
      map.colorSpace = THREE.SRGBColorSpace;
      map.anisotropy = 4;
    }
    this.postMap.center.set(.5, .5);
    this.postMap.rotation = Math.PI / 2;
    this.group.name = 'Prologue choices';
    this.hud.className = 'prologue-interlude';
    this.hud.setAttribute('aria-label', '序章抉择');

    const objective = document.createElement('p');
    objective.className = 'prologue-interlude__objective';
    objective.textContent = '走近桥门或封门令，作出抉择';
    this.hud.append(objective);

    this.reachHint.className = 'prologue-interlude__sr';
    this.reachHint.setAttribute('aria-live', 'polite');
    this.hud.append(this.reachHint);

    this.button.type = 'button';
    this.button.className = 'prologue-interlude__action hud-btn';
    const key = document.createElement('kbd');
    key.textContent = 'F';
    key.setAttribute('aria-hidden', 'true');
    this.button.append(key, this.buttonText);
    this.button.addEventListener('click', () => this.interact());
    this.button.addEventListener('keydown', (event) => {
      if (event.key === 'Enter' || event.key === ' ') event.stopPropagation();
    });
    this.hud.append(this.button);

    this.sites.push(this.createSite('rescue'), this.createSite('orders'));
    this.makeMia();
    document.body.append(this.hud);
    this.setVisible(false);
  }

  private createSite(route: PrologueRoute): Site {
    const choice = CHOICES[route];
    const root = new THREE.Group();
    root.name = choice.title;
    root.position.set(choice.x, 0, CHOICE_Z);
    this.group.add(root);

    const label = document.createElement('span');
    label.className = `prologue-interlude__label prologue-interlude__label--${route}`;
    label.textContent = choice.title;
    label.setAttribute('aria-hidden', 'true');
    this.hud.append(label);

    const halo = new THREE.Mesh(
      new THREE.RingGeometry(0.86, 0.93, 48).rotateX(-Math.PI / 2),
      new THREE.MeshBasicMaterial({
        color: choice.accent, transparent: true, opacity: 0.58, depthWrite: false, blending: THREE.AdditiveBlending,
      }),
    );
    halo.position.y = 0.16;
    root.add(halo);

    if (route === 'rescue') this.makeBridgeGate(root);
    else this.makeOrders(root);

    return { route, root, label, halo };
  }

  private makeBridgeGate(root: THREE.Group): void {
    const timber = new THREE.MeshStandardMaterial({ map: this.grainMap, color: 0xe4c8a4, roughness: 0.86, metalness: 0.04 });
    const upright = new THREE.MeshStandardMaterial({ map: this.postMap, color: 0xc8b79b, roughness: 0.84, metalness: 0.05 });
    const post = new RoundedBoxGeometry(.17,2.08,.19,2,.017);
    const lintel = new THREE.Mesh(new RoundedBoxGeometry(2.0,.18,.24,2,.022),timber);
    lintel.position.set(0,2,-.40);
    lintel.castShadow = lintel.receiveShadow = true;
    root.add(lintel);
    for (const side of [-1,1]) {
      const pillar = new THREE.Mesh(post,upright);
      pillar.castShadow = pillar.receiveShadow = true;
      pillar.position.set(side*.81,1,-.4);
      const brace = new THREE.Mesh(new RoundedBoxGeometry(.095,.61,.12,2,.012),upright);
      brace.rotation.z = side*.74;
      brace.position.set(side*.63,1.78,-.4);
      root.add(pillar,brace);
    }
    const plankCount = 12;
    const planks = new THREE.InstancedMesh(
      new RoundedBoxGeometry(1.26, 0.062, 0.245, 2, 0.014),
      timber,
      plankCount,
    );
    planks.name = 'Bridge deck';
    planks.castShadow = planks.receiveShadow = true;
    const transform = new THREE.Object3D();
    const grain = new THREE.Color();
    for (let i = 0; i < plankCount; i++) {
      transform.position.set(Math.sin(i * 2.7) * 0.014, 0.108, -0.20 - i * 0.257);
      transform.rotation.y = Math.sin(i * 2.1) * 0.019;
      transform.updateMatrix();
      planks.setMatrixAt(i, transform.matrix);
      const finish = 0.79 + ((i * 7) % 12) * 0.018;
      planks.setColorAt(i, grain.setRGB(finish, finish * 0.9, finish * 0.83));
    }
    root.add(planks);

    const nails = new THREE.InstancedMesh(new THREE.CylinderGeometry(.035,.041,.009,12),
      new THREE.MeshStandardMaterial({ color: 0xe7dcc6, roughness: 0.55, metalness: 0.35 }), plankCount);
    for (let i = 0; i < plankCount; i++) {
      transform.position.set(i % 2 ? -.17 : .17, .145, -.20 - i*.257);
      transform.rotation.set(0,0,0);
      transform.updateMatrix();
      nails.setMatrixAt(i, transform.matrix);
    }
    root.add(nails);

    const ropeMaterial = new THREE.MeshStandardMaterial({ map: this.grainMap, color: 0xe6c598, roughness: 0.9, metalness: 0.02 });
    const postGeometry = new RoundedBoxGeometry(.095, .63, .107, 2, .018);
    const postDepths = [-.37, -1.28, -2.19, -3.14];
    for (const x of [-0.68, 0.68]) {
      const knots: THREE.Vector3[] = [];
      for (const z of postDepths) {
        if (knots.length) {
          const previous = knots[knots.length - 1];
          knots.push(new THREE.Vector3(x, .48, (z + previous.z) / 2));
        }
        knots.push(new THREE.Vector3(x, .60, z));
        const post = new THREE.Mesh(postGeometry, upright);
        post.position.set(x, 0.33, z);
        root.add(post);
      }
      const line = new THREE.CatmullRomCurve3(knots);
      root.add(new THREE.Mesh(new THREE.TubeGeometry(line, 48, .023, 8, false), ropeMaterial));
    }
  }

  private makeOrders(root: THREE.Group): void {
    const plate = new THREE.Group();
    plate.position.set(0, 0.76, -0.11);
    plate.rotation.x = -0.94;
    const oak = new THREE.MeshStandardMaterial({ color: 0xb09b85, map: this.grainMap, roughness: 0.88, metalness: 0.04 });
    const board = new THREE.Mesh(new RoundedBoxGeometry(.79,.59,.06, 2,.016), oak);
    board.position.z = -.04;
    board.castShadow = true;
    plate.add(board);
    const strut = new RoundedBoxGeometry(.055,.85,.065, 2,.009);
    for (const side of [-1,1]) {
      for (const tilt of [-.45,.45]) {
        const leg = new THREE.Mesh(strut, oak);
        leg.position.set(side*.24,.37,-.11);
        leg.rotation.x = tilt;
        root.add(leg);
      }
    }
    const parchment = new THREE.Mesh(
      new THREE.BoxGeometry(0.62, 0.40, 0.032),
      new THREE.MeshStandardMaterial({ color: 0xe7c891, emissive: 0xe28b43, emissiveIntensity: 0.22, roughness: 0.92 }),
    );
    const seal = new THREE.Mesh(
      new THREE.CylinderGeometry(0.079, 0.079, 0.038, 8).rotateX(Math.PI / 2),
      new THREE.MeshStandardMaterial({ color: 0x9d252b, emissive: 0xb23228, emissiveIntensity: 0.35, roughness: 0.48 }),
    );
    seal.position.set(0.11, -0.065, 0.034);
    const lines = new THREE.MeshStandardMaterial({ color: 0x755146, roughness: 0.9, metalness: 0.02 });
    const lineGeometry = new THREE.PlaneGeometry(0.30, 0.018);
    for (const y of [0.105, 0.035, -0.035]) {
      const line = new THREE.Mesh(lineGeometry, lines);
      line.position.set(-0.08, y, 0.021);
      plate.add(line);
    }
    plate.add(parchment, seal);
    root.add(plate);
  }

  private makeMia(): void {
    this.mia.name = '米娅';
    this.mia.position.copy(MIA_START);
    this.mia.rotation.y = Math.PI;
    this.group.add(this.mia);
    this.loadMia();
  }

  private loadMia(): void {
    if (this.miaLoadStarted) return;
    this.miaLoadStarted = true;
    void tryLoadHdGlbActor('mia', 1.23).then((actor) => {
      if (!actor) return;
      if (this.disposed) {
        actor.dispose();
        return;
      }
      this.mia.add(actor.root);
      this.miaActor = actor;
      if (this.miaCrossing) actor.playPose('walk');
    });
  }

  setVisible(on: boolean): void {
    if (this.disposed) return;
    if (on) this.loadMia();
    this.playable = on;
    this.group.visible = this.playable || this.dressingVisible || this.battleVisible;
    this.hud.hidden = !on;
    this.chosen = false;
    this.setActive(null);
    for (const site of this.sites) {
      site.label.hidden = true;
      site.halo.visible = on;
    }
  }

  setDressingVisible(on: boolean): void {
    if (this.disposed) return;
    if (on) this.loadMia();
    this.dressingVisible = on;
    this.group.visible = this.playable || this.dressingVisible || this.battleVisible;
  }

  setBattleVisible(on: boolean): void {
    if (this.battleVisible === on) return;
    this.battleVisible = on;
    this.mia.visible = !on;
    for (const site of this.sites) site.root.visible = !on || site.route === 'rescue';
    this.group.visible = this.playable || this.dressingVisible || on;
  }

  resetMia(): void {
    this.miaCrossing = null;
    this.miaProgress = 0;
    this.mia.position.copy(MIA_START);
    this.mia.rotation.y = Math.PI;
    this.miaActor?.playPose('idle');
  }

  miaPosition(out: THREE.Vector3): THREE.Vector3 {
    return this.mia.getWorldPosition(out);
  }

  startMiaCrossing(route: PrologueRoute): void {
    if (this.disposed || this.miaCrossing || this.miaProgress >= 1) return;
    if (this.reducedMotion.matches) {
      this.finishMiaCrossing();
      return;
    }
    this.miaCrossing = route;
    this.miaActor?.playPose(route === 'orders' ? 'run' : 'walk');
  }

  finishMiaCrossing(): void {
    this.miaCrossing = null;
    this.miaProgress = 1;
    this.mia.position.set(-3.30, 0.08, MIA_LANDING_Z);
    this.mia.rotation.y = Math.PI * 0.78;
    this.miaActor?.playPose('idle');
  }

  updateDressing(dt: number): void {
    if (!this.group.visible || this.disposed) return;
    this.miaActor?.update(dt);
    if (!this.miaCrossing) return;

    const duration = this.miaCrossing === 'orders' ? 1.4 : MIA_CROSSING_SECONDS;
    this.miaProgress = Math.min(1, this.miaProgress + dt / duration);
    if (this.miaProgress === 1) {
      this.finishMiaCrossing();
      return;
    }
    const t = this.miaProgress;
    const x = t < 0.38
      ? THREE.MathUtils.lerp(MIA_START.x, -3.50, THREE.MathUtils.smoothstep(t, 0, 0.38))
      : THREE.MathUtils.lerp(-3.50, -3.30, THREE.MathUtils.smoothstep(t, 0.77, 1));
    const y = this.miaActor ? 0.13 : 0.13 + 0.036 * Math.abs(Math.sin(t * Math.PI * 10));
    this.mia.position.set(x, y, THREE.MathUtils.lerp(MIA_START.z, MIA_LANDING_Z, t));
  }

  update(camera: THREE.Camera, player: THREE.Vector3, time: number): void {
    if (!this.playable || this.chosen || this.disposed) return;
    let nearest: PrologueRoute | null = null;
    let nearestDistance = INTERACT_RADIUS * INTERACT_RADIUS;

    for (const { route, root, halo, label } of this.sites) {
      const distance = (player.x - root.position.x) ** 2 + (player.z - root.position.z) ** 2;
      if (distance <= nearestDistance) {
        nearest = route;
        nearestDistance = distance;
      }

      const pulse = this.reducedMotion.matches ? 0 : Math.sin(time * 2.5 + (route === 'rescue' ? 0 : Math.PI));
      halo.scale.setScalar(1 + pulse * 0.07);
      halo.material.opacity = (distance <= INTERACT_RADIUS ** 2 ? 0.80 : 0.49) + pulse * 0.12;

      this.projected.set(0, route === 'rescue' ? 2.02 : 1.42, -0.11);
      root.localToWorld(this.projected).project(camera);
      const { x, y, z } = this.projected;
      label.hidden = z < -1 || z > 1 || Math.abs(x) > 0.98 || Math.abs(y) > 0.95;
      if (!label.hidden) {
        label.style.left = `${(x + 1) * 50}%`;
        label.style.top = `${(1 - y) * 50}%`;
      }
    }
    this.setActive(nearest);
  }

  private setActive(route: PrologueRoute | null): void {
    if (route === this.active && this.button.hidden === (route === null)) return;
    this.active = route;
    this.button.hidden = route === null;
    this.button.dataset.route = route ?? '';
    this.buttonText.textContent = route ? CHOICES[route].title : '';
    this.reachHint.textContent = route ? `可交互，${CHOICES[route].title}` : '';
    for (const site of this.sites) site.label.classList.toggle('near', site.route === route);
  }

  interact(): void {
    if (!this.playable || !this.active || this.chosen || this.disposed) return;
    const route = this.active;
    this.chosen = true;
    this.setActive(null);
    this.hud.hidden = true;
    for (const site of this.sites) site.halo.visible = false;
    this.onChoose(route);
  }

  dispose(): void {
    if (this.disposed) return;
    this.disposed = true;
    this.hud.remove();
    this.miaActor?.root.removeFromParent();
    this.miaActor?.dispose();
    this.group.removeFromParent();
    const geometries = new Set<THREE.BufferGeometry>();
    const materials = new Set<THREE.Material>();
    this.group.traverse((object) => {
      if (object instanceof THREE.InstancedMesh) object.dispose();
      if (!(object instanceof THREE.Mesh)) return;
      geometries.add(object.geometry);
      for (const material of [object.material].flat()) materials.add(material);
    });
    for (const geometry of geometries) geometry.dispose();
    for (const material of materials) material.dispose();
    this.grainMap.dispose();
    this.postMap.dispose();
    this.group.clear();
  }
}
