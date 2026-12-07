import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';

const vec = (x, y, z) => new THREE.Vector3(x, y, z);
const tau = Math.PI * 2;

function mount(parent, geometry, material) {
  const mesh = new THREE.Mesh(geometry, material);
  mesh.castShadow = true;
  parent.add(mesh);
  return mesh;
}

function cape(chest) {
  const rows = 26,
    cols = 26,
    coords = [],
    tri = [],
    colors = [],
    v = vec(0, 0, 0);
  const red = new THREE.Color(0x801b30),
    dark = new THREE.Color(0x321628),
    trim = new THREE.Color(0x826138);
  for (let j = 0; j <= rows; j++)
    for (let i = 0; i <= cols; i++) {
      const u = i / cols,
        t = j / rows;
      const stripe = i === 1 || i === cols - 1 || j === rows - 1;
      const dye = stripe ? trim : red.clone().lerp(dark, 0.25 + 0.17 * Math.cos(u * tau * 3));
      coords.push(0, 0, 0);
      colors.push(dye.r, dye.g, dye.b);
      if (i < cols && j < rows) {
        const a = j * (cols + 1) + i,
          b = a + cols + 1;
        tri.push(a, a + 1, b, a + 1, b + 1, b);
      }
    }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(coords, 3));
  g.setAttribute('color', new THREE.Float32BufferAttribute(colors, 3));
  g.setIndex(tri);
  const m = mount(
    chest,
    g,
    new THREE.MeshStandardMaterial({
      side: THREE.DoubleSide,
      vertexColors: true,
      roughness: 0.76,
      metalness: 0.08,
    }),
  );
  m.frustumCulled = false;
  return (time, charge) => {
    const points = g.attributes.position;
    for (let j = 0; j <= rows; j++)
      for (let i = 0; i <= cols; i++) {
        const u = i / cols,
          t = j / rows,
          side = u * 2 - 1;
        const billow = t * t * (0.12 + 0.1 * Math.sin(2.4 * time - 5 * t + u * 2.5)) + t * charge * 0.18;
        const folds = (0.015 + 0.055 * t) * Math.cos(u * 6 * Math.PI - time * 0.72 + t * 1.5);
        v.set(
          side * (0.267 + 0.2 * t) + t * t * (0.6 + 0.13 * Math.sin(time * 1.5 - 3 * t) + charge * 0.2),
          0.19 - t * 0.94 + t * t * (0.07 * Math.sin(u * 4.9 + time * 1.6) + side * 0.115 + billow),
          -0.11 - t * 0.4 - 0.058 * (1 - side * side) + folds - billow,
        );
        points.setXYZ(j * (cols + 1) + i, v.x, v.y, v.z);
      }
    points.needsUpdate = true;
    g.computeVertexNormals();
  };
}

// Keep the full licensed source outside the distribution. Only these two clips
// need to be decoded by the offline renderer.
function loadKnight() {
  const clips = new Set(['idle_sword', 'victory_celebration_sword']);
  const loader = new GLTFLoader().register((parser) => ({
    name: 'DawnstarFilmClips',
    beforeRoot() {
      parser.json.animations = parser.json.animations.filter((clip) => clips.has(clip.name));
    },
  }));
  return loader.loadAsync('/input/knight.glb');
}

export async function buildHero(scene) {
  const [{ scene: model, animations }, { scene: face }] = await Promise.all([
    loadKnight(),
    new GLTFLoader().loadAsync('/film/assets/ash-head.glb'),
  ]);
  const root = new THREE.Group();
  root.name = 'Ash';
  const bone = (name) => model.getObjectByName(name);
  model.updateMatrixWorld(true);

  // Match the neck socket in the neutral pose before the authored animation rotates it.
  const neck = bone('neck_01').getWorldPosition(new THREE.Vector3());
  face.position.copy(neck);
  face.position.y -= 0.01;
  face.position.z += 0.025;
  face.scale.setScalar(0.299);
  model.add(face);
  bone('head').attach(face);
  bone('Knight_Helmet').visible = false;
  const fabric = new THREE.Group();
  fabric.position.set(0, 1.35, -0.022);
  model.add(fabric);
  bone('spine_03').attach(fabric);
  const animateCloth = cape(fabric);
  model.traverse((object) => {
    if (!object.isMesh) return;
    object.castShadow = true;
    object.receiveShadow = false;
    object.frustumCulled = false;
  });
  root.add(model);
  scene.add(root);
  root.position.set(1.5, 0, -6);
  root.rotation.y = -0.25;
  root.scale.setScalar(1.36);
  const mixer = new THREE.AnimationMixer(model);
  const idle = mixer.clipAction(THREE.AnimationClip.findByName(animations, 'idle_sword')).play();
  const lifting = mixer
    .clipAction(THREE.AnimationClip.findByName(animations, 'victory_celebration_sword'))
    .play();
  idle.setEffectiveWeight(1);
  lifting.setEffectiveWeight(0);
  mixer.update(0);
  root.updateMatrixWorld(true);

  const weapon = bone('Longsword_Equipped');
  const socket = bone('weapon_r');
  const wrist = bone('hand_r');
  const forearm = bone('lowerarm_r');
  const grip = socket.getWorldPosition(new THREE.Vector3());
  const bladePositions = weapon.geometry.getAttribute('position');
  const tip = new THREE.Object3D();
  let longest = 0;
  const point = new THREE.Vector3();
  for (let i = 0; i < bladePositions.count; i++) {
    point.fromBufferAttribute(bladePositions, i);
    const reach = weapon.localToWorld(point).distanceToSquared(grip);
    if (reach > longest) {
      longest = reach;
      tip.position.fromBufferAttribute(bladePositions, i);
    }
  }
  weapon.add(tip);
  const low = vec(-0.56, -0.57, 0.47).normalize(),
    high = vec(-0.16, 0.97, 0.11).normalize();
  const delta = new THREE.Quaternion(),
    frame = new THREE.Quaternion(),
    tweak = new THREE.Quaternion();
  const rawForearm = forearm.quaternion.clone(),
    rawWrist = wrist.quaternion.clone();
  const aimed = new THREE.Vector3(),
    from = new THREE.Vector3(),
    gripWorld = new THREE.Vector3();
  function turnJoint(joint, fraction) {
    socket.getWorldPosition(gripWorld);
    from.copy(tip.getWorldPosition(point)).sub(gripWorld).normalize();
    delta.setFromUnitVectors(from, aimed);
    tweak.identity().slerp(delta, fraction);
    joint.parent.getWorldQuaternion(frame);
    joint.quaternion.premultiply(frame.clone().invert().multiply(tweak).multiply(frame));
    joint.updateWorldMatrix(false, true);
  }
  function update(seconds, charge = 0) {
    const lift = THREE.MathUtils.smoothstep(seconds, 6.4, 10.5);
    const release = Math.sin(Math.PI * THREE.MathUtils.smoothstep(seconds, 12.16, 12.76));
    forearm.quaternion.copy(rawForearm);
    wrist.quaternion.copy(rawWrist);
    idle.time = (seconds * 0.64) % idle.getClip().duration;
    lifting.time = 0.04 + lift * 1.32 + Math.max(0, seconds - 10.5) * 0.12;
    idle.setEffectiveWeight(1 - lift);
    lifting.setEffectiveWeight(lift);
    mixer.update(0);
    rawForearm.copy(forearm.quaternion);
    rawWrist.copy(wrist.quaternion);
    root.updateMatrixWorld(true);
    aimed.lerpVectors(low, high, lift);
    aimed.z += Math.sin(Math.PI * lift) * 0.65 + 0.17 * release;
    aimed.normalize().applyQuaternion(root.quaternion);
    turnJoint(forearm, 0.27);
    turnJoint(wrist, 1);
    animateCloth(seconds, charge);
  }
  update(0, 0);
  return { root, tip, update };
}
