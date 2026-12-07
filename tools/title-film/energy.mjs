import * as T from 'three';

const launch = 10.75, impact = 12.43, fadeOut = 13.5;
const origin = new T.Vector3(.40, 4.10, -5.25);
const target = new T.Vector3(3, 9, -32);
const flight = new T.CubicBezierCurve3(origin, new T.Vector3(.8, 6.9, -9),
  new T.Vector3(6.1, 10.9, -22), target);
const clamp = T.MathUtils.clamp;

function light(color, opacity = 1) {
  return new T.MeshBasicMaterial({ color, opacity, transparent: true, depthWrite: false,
    side: T.DoubleSide, blending: T.AdditiveBlending, toneMapped: false });
}

function ribbon(steps, material) {
  const geometry = new T.BufferGeometry();
  geometry.setAttribute('position', new T.Float32BufferAttribute(new Float32Array((steps + 1) * 6), 3));
  const triangles = [];
  for (let i = 0; i < steps * 2; i += 2) triangles.push(i, i + 1, i + 2, i + 2, i + 1, i + 3);
  geometry.setIndex(triangles);
  const mesh = new T.Mesh(geometry, material);
  mesh.frustumCulled = false;
  return mesh;
}

export function buildEnergy(scene) {
  const effect = new T.Group();
  const head = new T.Group();
  const trail = ribbon(36, light(0xffbb57));
  effect.add(head, trail);
  scene.add(effect);
  effect.visible = false;

  // A swept-back crescent with a narrow ivory cutting edge, banked in the flight plane.
  for (const [color, width, offset] of [[0xffaa45, .18, 0], [0xffedd1, .044, .014]]) {
    const blade = ribbon(32, light(color));
    const pos = blade.geometry.attributes.position;
    for (let i = 0; i <= 32; i++) {
      const u = i / 16 - 1;
      const edge = offset - .39 * u * u + .33 * u;
      pos.setXYZ(2 * i, u * 1.7, edge, .92 * u * u);
      pos.setXYZ(2 * i + 1, u * 1.7, edge - width * (1 - u * u), .92 * u * u + .025);
    }
    head.add(blade);
  }

  const grains = new T.InstancedMesh(new T.OctahedronGeometry(.055), light(0xffcf86), 36);
  grains.frustumCulled = false;
  effect.add(grains);
  const wave = new T.Mesh(new T.RingGeometry(.964, 1, 100), light(0xffd494));
  wave.position.copy(target);
  effect.add(wave);

  const scratch = new T.Vector3(), direction = new T.Vector3(), tipOffset = new T.Vector3();
  const forward = new T.Vector3(0, 0, -1);
  const particle = new T.Object3D();
  // Only the first part of the trail follows the animated hand. The destination stays locked.
  function sample(u) {
    flight.getPoint(u, scratch);
    return scratch.addScaledVector(tipOffset, (1 - u) ** 5);
  }

  return (t, tip) => {
    effect.visible = t >= launch && t < fadeOut;
    if (!effect.visible) return;
    tipOffset.copy(tip ?? origin).sub(origin);
    const travel = clamp((t - launch) / (impact - launch), 0, 1);
    const after = clamp((t - impact) / (fadeOut - impact), 0, 1);
    const envelope = T.MathUtils.smoothstep(travel, 0, .09) * (1 - after);
    head.visible = t < impact;
    head.position.copy(sample(travel));
    head.quaternion.setFromUnitVectors(forward, flight.getTangent(travel, direction));
    head.scale.setScalar((.20 + 1.25 * Math.sin(travel * 1.57)) * envelope);

    const positions = trail.geometry.attributes.position;
    const tail = Math.max(0, travel - .26 * (1 - after));
    for (let i = 0; i <= 36; i++) {
      const u = i / 36;
      const p = sample(T.MathUtils.lerp(tail, travel, u));
      const width = (.014 + .10 * u ** 2) * envelope * Math.min(1, u * 5);
      positions.setXYZ(i * 2, p.x - width, p.y - width * .38, p.z);
      positions.setXYZ(i * 2 + 1, p.x + width, p.y + width * .38, p.z);
    }
    positions.needsUpdate = true;
    trail.material.opacity = envelope * .74;
    for (let i = 0; i < grains.count; i++) {
      const age = (i * .618034 + t * 1.6) % 1;
      const angle = i * 2.39996;
      const spread = age * (.24 + .99 * travel);
      particle.position.copy(sample(Math.max(0, travel - age * .23)));
      particle.position.x += Math.cos(angle) * spread;
      particle.position.y += Math.sin(angle) * spread - age * age * .18;
      particle.scale.setScalar(Math.sin(age * Math.PI) * envelope * (1 + (i % 4) * .4));
      particle.scale.z *= 2.4;
      particle.updateMatrix();
      grains.setMatrixAt(i, particle.matrix);
    }
    grains.instanceMatrix.needsUpdate = true;
    wave.visible = after > 0;
    wave.scale.setScalar(.32 + 4.5 * (1 - (1 - after) ** 2));
    wave.material.opacity = .80 * (1 - after) ** 2;
  };
}
